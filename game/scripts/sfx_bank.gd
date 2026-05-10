extends Node

# Procedural sound bank — synthesizes a handful of AudioStreamWAV samples
# at startup and exposes play_<name>() helpers backed by a small pool of
# AudioStreamPlayer nodes. Saves shipping any audio assets while still
# giving the game readable feedback on hits, jumps, pickups, etc.
#
# Registered as autoload "SfxBank" in project.godot.

const MIX_RATE: int = 22050
const POOL_SIZE: int = 8

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _music_player: AudioStreamPlayer = null

func _ready() -> void:
	# Build samples once at boot.
	_streams["hit"]        = _noise_burst(0.10, 5.0, 1.0)
	_streams["heavy_hit"]  = _noise_burst(0.18, 4.0, 1.0, 6500)
	_streams["hurt"]       = _sine_sweep(0.22, 320.0, 110.0, 0.85)
	_streams["jump"]       = _sine_sweep(0.16, 220.0, 460.0, 0.5)
	_streams["pickup"]     = _arpeggio([523, 784, 1046], 0.05, 0.55)
	_streams["rest"]       = _sine_sweep(0.55, 180.0, 280.0, 0.4)
	_streams["death"]      = _sine_sweep(0.55, 220.0, 60.0, 0.85)
	_streams["dodge"]      = _filtered_noise(0.12, 0.45)
	_streams["portal"]     = _arpeggio([392, 523, 659, 784], 0.07, 0.45)
	_streams["boss_roar"]  = _sine_sweep(0.85, 90.0, 60.0, 0.95, true)
	# Per-boss roar variants. HUD picks one based on the FBX path stem so
	# each boss type has a recognizable arrival sound on top of the sting.
	#   _low  — Warzombie / FireTrail (bass growl)
	#   _high — Skeletonzombie (whistling wail)
	#   _mid  — Pumpkinhulk / FrostTrail (gut grunt)
	_streams["boss_roar_low"]  = _sine_sweep(1.10, 70.0, 45.0, 1.05, true)
	_streams["boss_roar_high"] = _sine_sweep(0.70, 540.0, 280.0, 0.78, true)
	_streams["boss_roar_mid"]  = _sine_sweep(0.95, 130.0, 80.0, 0.95, true)
	_streams["step"]       = _noise_burst(0.07, 6.0, 0.5, 1200)
	_streams["parry"]      = _metallic_clang(0.32, 0.85)
	_streams["boss_sting"] = _boss_sting(1.4, 0.55)
	_streams["wrath_pop"]  = _noise_burst(0.06, 8.0, 0.45, 3200)
	# Player pool — round-robin so overlapping triggers don't cut each other.
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# Dedicated looping drone player.
	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)
	_music_player.stream = _drone(4.0, [110.0, 165.0, 220.0], 0.18)
	_music_player.volume_db = -16.0
	# Start music if GameState says so (autoload may not be ready yet —
	# defer one frame).
	call_deferred("_apply_music_state")

func _apply_music_state() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	_music_player.volume_db = gs.music_volume_db
	if gs.music_enabled and not _music_player.playing:
		_music_player.play()
	elif not gs.music_enabled and _music_player.playing:
		_music_player.stop()

func set_music_enabled(on: bool) -> void:
	if _music_player == null:
		return
	if on and not _music_player.playing:
		_music_player.play()
	elif not on and _music_player.playing:
		_music_player.stop()

func set_music_volume_db(db: float) -> void:
	if _music_player != null:
		_music_player.volume_db = db

func play(name: String, pitch_jitter: float = 0.06, volume_db: float = 0.0) -> void:
	if not _streams.has(name):
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[name]
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = volume_db
	p.play()

# -- generators ------------------------------------------------------------

func _make_stream() -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = MIX_RATE
	s.stereo = false
	return s

func _write_s16(data: PackedByteArray, idx: int, sample: float) -> void:
	var clamped: int = clamp(int(sample * 30000.0), -32768, 32767)
	data.encode_s16(idx * 2, clamped)

func _noise_burst(duration: float, decay_pow: float, gain: float, lowpass_hz: int = 0) -> AudioStreamWAV:
	# Quick noise burst with exp-shaped envelope. Optional 1-pole lowpass
	# softens the timbre for "thumpier" hits.
	var n := int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var alpha: float = 0.0
	if lowpass_hz > 0:
		var rc: float = 1.0 / (TAU * float(lowpass_hz))
		alpha = (1.0 / float(MIX_RATE)) / (rc + 1.0 / float(MIX_RATE))
	var prev: float = 0.0
	for i in n:
		var t: float = float(i) / float(n)
		var env: float = pow(1.0 - t, decay_pow)
		var s: float = rng.randf_range(-1.0, 1.0)
		if alpha > 0.0:
			prev = prev + alpha * (s - prev)
			s = prev
		_write_s16(data, i, s * env * gain)
	var stream := _make_stream()
	stream.data = data
	return stream

func _sine_sweep(duration: float, freq_a: float, freq_b: float, gain: float, vibrato: bool = false) -> AudioStreamWAV:
	# Pitch sweep from freq_a → freq_b with cosine envelope.
	var n := int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	for i in n:
		var t: float = float(i) / float(n)
		var f: float = lerp(freq_a, freq_b, t)
		if vibrato:
			f += sin(t * TAU * 8.0) * 18.0
		phase += TAU * f / float(MIX_RATE)
		var env: float = sin(t * PI)  # 0..1..0
		_write_s16(data, i, sin(phase) * env * gain)
	var stream := _make_stream()
	stream.data = data
	return stream

func _arpeggio(notes_hz: Array, note_duration: float, gain: float) -> AudioStreamWAV:
	# Sequential notes (sine each, AR envelope). Used for pickup/portal chimes.
	var per_n := int(note_duration * MIX_RATE)
	var n := per_n * notes_hz.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for ni in notes_hz.size():
		var f: float = float(notes_hz[ni])
		var phase: float = 0.0
		for i in per_n:
			var t: float = float(i) / float(per_n)
			var env: float = pow(1.0 - t, 2.5) * (1.0 - exp(-t * 18.0))
			phase += TAU * f / float(MIX_RATE)
			_write_s16(data, ni * per_n + i, sin(phase) * env * gain)
	var stream := _make_stream()
	stream.data = data
	return stream

func _drone(duration: float, base_hz: Array, gain: float) -> AudioStreamWAV:
	# Long looping drone built from a sum of detuned sines + slow amplitude
	# modulation. Looping is via AudioStreamWAV.LOOP_FORWARD so playback is
	# seamless. Designed to sit way under SFX so it never masks combat audio.
	var n := int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phases: Array = []
	for _f in base_hz:
		phases.append(0.0)
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		var amp: float = 0.55 + 0.45 * sin(t * TAU * 0.18)  # slow swell every ~5.5s
		var mix: float = 0.0
		for k in base_hz.size():
			var f: float = float(base_hz[k]) * (1.0 + 0.0015 * sin(t * TAU * (0.07 + k * 0.03)))
			phases[k] = float(phases[k]) + TAU * f / float(MIX_RATE)
			mix += sin(phases[k])
		mix /= float(base_hz.size())
		_write_s16(data, i, mix * amp * gain)
	var stream := _make_stream()
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = n
	return stream

func _metallic_clang(duration: float, gain: float) -> AudioStreamWAV:
	# Bright two-frequency pluck with fast pitch slide + sharp exp decay,
	# mixed with a touch of high-cutoff noise for the "ringing" tail. Reads
	# distinctly from the muted hit thud.
	var n := int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var p1: float = 0.0
	var p2: float = 0.0
	var lp_prev: float = 0.0
	var lp_alpha: float = 0.45
	for i in n:
		var t: float = float(i) / float(n)
		var f1: float = lerp(1450.0, 1180.0, t)
		var f2: float = lerp(2350.0, 1980.0, t)
		p1 += TAU * f1 / float(MIX_RATE)
		p2 += TAU * f2 / float(MIX_RATE)
		var env: float = pow(1.0 - t, 2.6) * (1.0 - exp(-t * 32.0))
		var ring: float = sin(p1) * 0.65 + sin(p2) * 0.35
		var n_in: float = rng.randf_range(-1.0, 1.0)
		lp_prev = lp_prev + lp_alpha * (n_in - lp_prev)
		var sample: float = (ring * 0.85 + lp_prev * 0.20) * env * gain
		_write_s16(data, i, sample)
	var stream := _make_stream()
	stream.data = data
	return stream

func _boss_sting(duration: float, gain: float) -> AudioStreamWAV:
	# Brass-style intro fanfare. Three stacked detuned saws at a power chord
	# (root, fifth, octave) on a low D2, slow attack, loud hold, soft release.
	# Reads as "something heavy is here" without resorting to a chord chart.
	var n := int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var roots := [73.0, 110.0, 146.0, 220.0]  # D2 / A2 / D3 / A3
	var phases: Array = [0.0, 0.0, 0.0, 0.0]
	for i in n:
		var t: float = float(i) / float(n)
		var atk: float = clamp(t / 0.18, 0.0, 1.0)
		var rel: float = clamp((1.0 - t) / 0.30, 0.0, 1.0)
		var env: float = atk * rel
		var mix: float = 0.0
		for k in roots.size():
			var f: float = float(roots[k]) * (1.0 + 0.004 * sin(t * TAU * (1.4 + k * 0.7)))
			phases[k] = float(phases[k]) + TAU * f / float(MIX_RATE)
			# Naive saw via wrapped phase → triangle-ish via 2*sin sum.
			var ph: float = fmod(float(phases[k]), TAU)
			var saw: float = (ph / PI) - 1.0
			mix += saw * (0.62 if k == 0 else (0.45 if k == 1 else (0.35 if k == 2 else 0.20)))
		mix /= 1.62
		# A subtle low-shelf rumble to seat it.
		var rumble: float = sin(t * TAU * 38.0) * 0.12 * env
		_write_s16(data, i, (mix * env + rumble) * gain)
	var stream := _make_stream()
	stream.data = data
	return stream

func _filtered_noise(duration: float, gain: float) -> AudioStreamWAV:
	# Whoosh — bandlimited noise with fast attack, soft decay.
	var n := int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var prev: float = 0.0
	var alpha: float = 0.18
	for i in n:
		var t: float = float(i) / float(n)
		var env: float = (1.0 - exp(-t * 26.0)) * pow(1.0 - t, 2.0)
		var s: float = rng.randf_range(-1.0, 1.0)
		prev = prev + alpha * (s - prev)
		_write_s16(data, i, prev * env * gain)
	var stream := _make_stream()
	stream.data = data
	return stream
