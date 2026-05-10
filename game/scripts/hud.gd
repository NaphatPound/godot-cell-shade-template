extends CanvasLayer

@onready var hp_bar: ProgressBar = $Root/HPBar
@onready var stamina_bar: ProgressBar = $Root/StaminaBar
@onready var resolve_label: Label = $Root/ResolveLabel
@onready var runes_label: Label = $Root/RunesLabel
@onready var loadout_label: Label = $Root/LoadoutLabel
@onready var wrath_label: Label = $Root/WrathLabel
@onready var streak_label: Label = $Root/StreakLabel
@onready var exhaust_vignette: ColorRect = $Root/ExhaustVignette
@onready var relic_row: HBoxContainer = $Root/RelicGlyphs
@onready var damage_arrow: Label = $Root/DamageArrow

var _damage_arrow_tween: Tween = null

var _exhausted: bool = false
var _exhaust_t: float = 0.0
@onready var interact_label: Label = $Root/InteractLabel
@onready var lock_label: Label = $Root/LockLabel
@onready var lock_reticle: Label = $Root/LockReticle
@onready var reprise_label: Label = $Root/RepriseLabel
@onready var slip_label: Label = $Root/SlipLabel
@onready var dead_label: Label = $Root/DeadLabel
@onready var boss_panel: Control = $Root/BossPanel
@onready var boss_name: Label = $Root/BossPanel/BossName
@onready var boss_bar: ProgressBar = $Root/BossPanel/BossBar
@onready var boss_intro: Label = $Root/BossIntro
@onready var tutorial_panel: Control = $Root/TutorialPanel
@onready var timer_label: Label = $Root/TimerLabel
@onready var best_label: Label = $Root/BestLabel
@onready var toast_label: Label = $Root/Toast

# Run timer & first-clear bookkeeping for the current scene.
var _run_seconds: float = 0.0
var _seen_any_zombie: bool = false
var _cleared_recorded: bool = false
var _took_damage_this_run: bool = false
var _toast_tween: Tween = null

var _current_boss: Node = null
var _tutorial_dismissed: bool = false

func _ready() -> void:
	interact_label.visible = false
	lock_label.visible = false
	dead_label.visible = false
	boss_panel.visible = false
	boss_intro.visible = false
	tutorial_panel.modulate.a = 1.0
	# Player hookup — late-bind so player can spawn after the HUD.
	await get_tree().process_frame
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		return
	var p: Node = ps[0]
	p.connect("hp_changed", _on_hp_changed)
	if p.has_signal("damage_taken"):
		p.connect("damage_taken", _on_damage_taken)
	# Track "any damage this run" — seed with the current HP so the very
	# first hp_changed (snapshot during _ready) doesn't count as damage.
	var _hp_baseline: int = p.hp
	p.connect("hp_changed", func(new_hp: int, _max: int):
		if new_hp < _hp_baseline:
			_took_damage_this_run = true
			_hp_baseline = new_hp
		elif new_hp > _hp_baseline:
			_hp_baseline = new_hp)
	p.connect("stamina_changed", _on_stamina_changed)
	p.connect("resolve_changed", _on_resolve_changed)
	p.connect("died", _on_player_died)
	# Branch.
	var branches := get_tree().get_nodes_in_group("branch")
	if not branches.is_empty():
		var b: Node = branches[0]
		b.connect("interact_prompt_shown", _on_interact_show)
		b.connect("interact_prompt_hidden", _on_interact_hide)
		b.connect("rested", _on_rested)
	# Boss — there's at most one per arena. Bind if present, otherwise hide.
	_bind_boss()
	# Snapshot initial values.
	_on_hp_changed(p.hp, p.MAX_HP)
	_on_stamina_changed(p.stamina, p.MAX_STAMINA)
	_on_resolve_changed(p.resolve, p.MAX_RESOLVE)
	# Runes (autoload). Connect for live updates and pull current count.
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		if gs.has_signal("runes_changed"):
			gs.connect("runes_changed", _on_runes_changed)
		if gs.has_signal("toast"):
			gs.connect("toast", _show_toast)
		_on_runes_changed(gs.runes)
		_refresh_loadout()
		if gs.has_signal("wrath_changed"):
			gs.connect("wrath_changed", _on_wrath_changed)
		if gs.has_signal("boss_streak_changed"):
			gs.connect("boss_streak_changed", _on_streak_changed)
		_on_wrath_changed(gs.wrath_seconds_left)
		_on_streak_changed(gs.boss_streak)
		# Build the relic glyph row + connect every relic signal so we can
		# refresh visibility/text in one place.
		_build_relic_row(gs)
		for sig in ["wrath_changed", "sync_changed", "veil_changed", "marrow_changed", "catalyst_changed"]:
			if gs.has_signal(sig):
				gs.connect(sig, _refresh_relics.unbind(1))
		_refresh_relics()
		# Show the existing best for this scene if any, so the player knows
		# what they're racing against.
		var path := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
		if path != "" and gs.best_times.has(path):
			best_label.text = "BEST  %s" % gs._format_time(float(gs.best_times[path]))
	# Tutorial: fade in for the first 6 s of any run, then auto-fade out.
	# Earlier dismissal happens on first attack input.
	var tw := create_tween()
	tw.tween_interval(6.0)
	tw.tween_callback(_dismiss_tutorial)

func _input(event: InputEvent) -> void:
	if not _tutorial_dismissed and event.is_pressed():
		_dismiss_tutorial()

func _dismiss_tutorial() -> void:
	if _tutorial_dismissed:
		return
	_tutorial_dismissed = true
	var tw := create_tween()
	tw.tween_property(tutorial_panel, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func(): tutorial_panel.visible = false)

func _bind_boss() -> void:
	# Bosses are spawned by ZombieSpawner with deferred call — wait a frame
	# so they're in the tree before we scan.
	await get_tree().process_frame
	await get_tree().process_frame
	var bosses := get_tree().get_nodes_in_group("boss")
	if bosses.is_empty():
		return
	_current_boss = bosses[0]
	if _current_boss == null:
		return
	if _current_boss.has_signal("hp_changed"):
		_current_boss.connect("hp_changed", _on_boss_hp_changed)
	if _current_boss.has_signal("died"):
		_current_boss.connect("died", _on_boss_died)
	# Friendly name from the FBX path stem; falls back to "Warden".
	var fbx_path: String = _current_boss.get("fbx_path") if "fbx_path" in _current_boss else ""
	var name_str := "Warden"
	if fbx_path != "":
		var stem := fbx_path.get_file().get_basename()
		name_str = stem
		boss_name.text = "%s · Warden of the Sanctum" % stem
	# Boss intro cinematic: freeze player input for ~2.5s while a centered
	# banner fades in/holds/fades out. The HP bar comes in afterwards.
	boss_intro.text = name_str.to_upper()
	boss_intro.visible = true
	boss_intro.modulate.a = 0.0
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.cinematic_active = true
	# Boss intro — plays the music sting AND a boss-type-specific roar
	# selected from the FBX stem so each boss has a recognizable arrival.
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("boss_sting", 0.02, -2.0)
		var roar: String = "boss_roar"
		var stem_lc: String = fbx_path.get_file().get_basename().to_lower()
		if "warzombie" in stem_lc:
			roar = "boss_roar_low"
		elif "skeletonzombie" in stem_lc:
			roar = "boss_roar_high"
		elif "pumpkinhulk" in stem_lc:
			roar = "boss_roar_mid"
		sfx.play(roar, 0.04, -2.0)
	var intro := create_tween()
	intro.tween_property(boss_intro, "modulate:a", 1.0, 0.45)
	intro.tween_interval(1.6)
	intro.tween_property(boss_intro, "modulate:a", 0.0, 0.5)
	intro.tween_callback(func():
		boss_intro.visible = false
		if gs != null:
			gs.cinematic_active = false
		boss_panel.visible = true
		boss_panel.modulate.a = 0.0
		var tw2 := create_tween()
		tw2.tween_property(boss_panel, "modulate:a", 1.0, 0.5)
	)

func _on_boss_hp_changed(hp: int, max_hp: int) -> void:
	boss_bar.max_value = max_hp
	boss_bar.value = hp

func _on_boss_died(z) -> void:
	var tw := create_tween()
	tw.tween_property(boss_panel, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func(): boss_panel.visible = false)
	# Slow-mo death cinematic — drops time scale to 0.35 for ~1.0s and pulses
	# the camera FOV inward, so the kill blow has room to read. Uses an
	# unpaused realtime timer so time_scale doesn't stretch the recovery.
	Engine.time_scale = 0.35
	# Camera zoom: walk up to the player's CameraRig, find the inner Camera3D,
	# and tween its fov down then back. Skip silently if the rig isn't present.
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var rig: Node = players[0].get_node_or_null("CameraRig")
		var cam: Camera3D = null
		if rig != null:
			# The Camera3D may live under a Yaw/Pitch hierarchy; recurse to find it.
			cam = _find_camera3d(rig)
		if cam != null:
			var base_fov: float = cam.fov
			var zoom := create_tween()
			zoom.tween_property(cam, "fov", max(40.0, base_fov - 18.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			zoom.tween_interval(0.45)
			zoom.tween_property(cam, "fov", base_fov, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	# Scale-back-up timer is realtime so it doesn't drag with time_scale.
	# Args: (time, process_always, process_in_physics, ignore_time_scale).
	var t := get_tree().create_timer(1.0, true, false, true)
	t.timeout.connect(func(): Engine.time_scale = 1.0)
	# Boss roar SFX — sells the kill.
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("boss_roar", 0.05, 0.0)
	_current_boss = null

func _on_damage_taken(from_pos: Vector3, _amount: int) -> void:
	# Project the source's direction relative to the camera's facing into a
	# 2D screen-edge angle, position the arrow on a circle ~radius 220px from
	# screen center pointing toward the source, and fade in→out over 0.6s.
	# Camera is the active 3D camera; if there isn't one (boss intro etc.)
	# bail silently.
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var to_src: Vector3 = from_pos - cam.global_position
	var basis := cam.global_transform.basis
	# Project onto camera-local right + forward so we get a 2D angle in screen
	# space. Forward in Godot is -Z; right is +X.
	var right: float = to_src.dot(basis.x)
	var fwd: float = -to_src.dot(basis.z)
	# atan2(right, forward): 0 = directly ahead, +π/2 = right of camera.
	# Convert to screen-space angle where 0 = up; rotate 90° CCW.
	var ang: float = atan2(right, fwd) - PI * 0.5
	var radius: float = 220.0
	var ofs := Vector2(cos(ang), sin(ang)) * radius
	# DamageArrow has anchor center, offsets ±16 around (0,0). Shifting by ofs
	# moves the icon along a circle around screen center.
	damage_arrow.offset_left = -16.0 + ofs.x
	damage_arrow.offset_top = -16.0 + ofs.y
	damage_arrow.offset_right = 16.0 + ofs.x
	damage_arrow.offset_bottom = 16.0 + ofs.y
	# Rotate the arrow so its tip points toward the source (▲ default points up).
	damage_arrow.pivot_offset = Vector2(16, 16)
	damage_arrow.rotation = ang + PI * 0.5
	if _damage_arrow_tween != null and _damage_arrow_tween.is_valid():
		_damage_arrow_tween.kill()
	var gs := get_node_or_null("/root/GameState")
	var c: Color = gs.danger_color() if gs != null else Color(1.4, 0.30, 0.30)
	damage_arrow.modulate = Color(c.r, c.g, c.b, 0.0)
	_damage_arrow_tween = create_tween()
	_damage_arrow_tween.tween_property(damage_arrow, "modulate:a", 0.85, 0.10)
	_damage_arrow_tween.tween_interval(0.30)
	_damage_arrow_tween.tween_property(damage_arrow, "modulate:a", 0.0, 0.30)

func _find_camera3d(node: Node) -> Camera3D:
	if node is Camera3D:
		return node
	for c in node.get_children():
		var found := _find_camera3d(c)
		if found != null:
			return found
	return null

func _on_hp_changed(hp: int, max_hp: int) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp

func _on_stamina_changed(stamina: float, max_stamina: float) -> void:
	stamina_bar.max_value = max_stamina
	stamina_bar.value = stamina
	# Hit empty: enter exhausted state. Recover above 25% to leave it.
	if stamina <= 0.5:
		_exhausted = true
	elif stamina > max_stamina * 0.25:
		_exhausted = false
		stamina_bar.modulate = Color(0.4, 0.85, 0.55, 1)
		exhaust_vignette.color.a = 0.0

func _on_resolve_changed(resolve: int, max_resolve: int) -> void:
	resolve_label.text = "RESOLVE  %s/%d" % ["▰".repeat(resolve) + "▱".repeat(max_resolve - resolve), max_resolve]

func _on_runes_changed(runes: int) -> void:
	runes_label.text = "✦  RUNES  %d" % runes

var _relic_labels: Dictionary = {}

func _build_relic_row(gs: Node) -> void:
	# Five compact glyphs — each shown only while its buff is active.
	var defs := [
		{ "key": "W", "name": "wrath",    "color": Color(1.4, 0.55, 0.30) },
		{ "key": "S", "name": "sync",     "color": Color(0.55, 0.95, 1.0) },
		{ "key": "V", "name": "veil",     "color": Color(0.85, 0.65, 1.0) },
		{ "key": "M", "name": "marrow",   "color": Color(0.95, 0.78, 0.55) },
		{ "key": "C", "name": "catalyst", "color": Color(1.4, 1.05, 0.45) },
	]
	for d in defs:
		var lbl := Label.new()
		lbl.text = ""
		lbl.modulate = d["color"]
		lbl.add_theme_font_size_override("font_size", 16)
		relic_row.add_child(lbl)
		_relic_labels[d["name"]] = lbl

func _refresh_relics() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	_set_relic("wrath",    gs.wrath_seconds_left,  "W %ds")
	_set_relic("sync",     gs.sync_seconds_left,   "S %ds")
	_set_relic("veil",     gs.veil_seconds_left,   "V %ds")
	_set_relic("marrow",   gs.marrow_seconds_left, "M %ds")
	# Catalyst is kill-counted, not time-counted.
	var lbl: Label = _relic_labels.get("catalyst")
	if lbl != null:
		if gs.catalyst_kills_left > 0:
			lbl.text = "C x%d" % gs.catalyst_kills_left
			lbl.visible = true
		else:
			lbl.text = ""
			lbl.visible = false

func _set_relic(name: String, seconds_left: float, fmt: String) -> void:
	var lbl: Label = _relic_labels.get(name)
	if lbl == null:
		return
	if seconds_left > 0.0:
		lbl.text = fmt % int(ceil(seconds_left))
		lbl.visible = true
	else:
		lbl.text = ""
		lbl.visible = false

func _refresh_loadout() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var diff: String = String(gs.DIFFICULTIES.get(gs.difficulty_id, gs.DIFFICULTIES["standard"]).get("label", "Standard"))
	var outfit: String = String(gs.OUTFITS.get(gs.outfit_id, gs.OUTFITS["default"]).get("label", "Arrisa")).split("  ·  ")[0]
	var cls: String = String(gs.CLASSES.get(gs.class_id, gs.CLASSES["drifter"]).get("label", "Drifter")).split("  ·  ")[0]
	loadout_label.text = "%s  ·  %s  ·  %s" % [diff, outfit, cls]

func _on_wrath_changed(seconds_left: float) -> void:
	if seconds_left > 0.0:
		wrath_label.text = "WRATH  %ds" % int(ceil(seconds_left))
		wrath_label.visible = true
	else:
		wrath_label.text = ""
		wrath_label.visible = false

func _on_streak_changed(streak: int) -> void:
	if streak > 0:
		streak_label.text = "BOSS STREAK  x%d" % streak
		streak_label.visible = true
	else:
		streak_label.text = ""
		streak_label.visible = false
	# Visual reward — thicken the player's cel-shade outline as the streak
	# grows. At streak 0 we leave the outline alone so the data_loader's
	# baseline (thin) shows through; only positive streaks pump it up.
	if streak <= 0:
		return
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		return
	var p: Node = ps[0]
	var mc: Node = p.get_node_or_null("ModelContainer")
	if mc == null:
		return
	var thickness: float = clamp(0.012 + float(streak) * 0.006, 0.012, 0.048)
	for child in mc.get_children():
		CelShadeApplier.set_outline_thickness(child, thickness)

func _process_slip() -> void:
	# Surface the player's slip_intensity (set by SlipZone / FrostPatch).
	# Visible while > 0; intensity scales the alpha so weak frost reads
	# as a soft tint and a Glacier full-ice patch reads as bright.
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		slip_label.modulate.a = lerp(slip_label.modulate.a, 0.0, 0.30)
		return
	var p: Node = ps[0]
	var s: float = float(p.get("slip_intensity")) if "slip_intensity" in p else 0.0
	if s > 0.0:
		slip_label.modulate = Color(0.55, 0.95, 1.30, 0.40 + s * 0.55)
	else:
		slip_label.modulate.a = lerp(slip_label.modulate.a, 0.0, 0.30)

func _process_reprise() -> void:
	# Surface the slam-jump refund window: visible while the player has a
	# free-jump charge. Shows the numeric charge count and remaining seconds
	# of the refund window so the player can read the timing precisely.
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		reprise_label.modulate.a = lerp(reprise_label.modulate.a, 0.0, 0.30)
		return
	var p: Node = ps[0]
	var charges: int = int(p.get("_free_jump_charges")) if "_free_jump_charges" in p else 0
	var window: float = float(p.get("_free_jump_time")) if "_free_jump_time" in p else 0.0
	if charges > 0:
		reprise_label.text = "REPRISE  ↑ × %d  ·  %.1fs" % [charges, window]
		reprise_label.modulate = Color(0.55, 1.0, 0.65, 0.92)
	else:
		reprise_label.modulate.a = lerp(reprise_label.modulate.a, 0.0, 0.30)

func _process_lock_reticle() -> void:
	# Track the player's `lock_target` (set by LockonController) and reproject
	# its world position to screen coords each frame. Hidden when there's no
	# target or the active 3D camera is missing (boss intro etc.).
	var ps := get_tree().get_nodes_in_group("player")
	if ps.is_empty():
		lock_reticle.modulate.a = 0.0
		return
	var p: Node = ps[0]
	var t: Node = null
	if "lock_target" in p:
		t = p.lock_target
	if t == null or not is_instance_valid(t):
		lock_reticle.modulate.a = lerp(lock_reticle.modulate.a, 0.0, 0.30)
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		lock_reticle.modulate.a = 0.0
		return
	# Skip if behind the camera — unproject_position can otherwise return a
	# valid-looking point on the wrong side.
	var to_t: Vector3 = (t.global_position + Vector3(0, 1.0, 0)) - cam.global_position
	if to_t.dot(-cam.global_transform.basis.z) <= 0.05:
		lock_reticle.modulate.a = lerp(lock_reticle.modulate.a, 0.0, 0.30)
		return
	var sp: Vector2 = cam.unproject_position(t.global_position + Vector3(0, 1.0, 0))
	lock_reticle.offset_left = sp.x - 16
	lock_reticle.offset_top = sp.y - 16
	lock_reticle.offset_right = sp.x + 16
	lock_reticle.offset_bottom = sp.y + 16
	# Soft pulse so the reticle reads as an active lock instead of a static dot.
	var pulse: float = 0.65 + 0.20 * sin(Time.get_ticks_msec() * 0.012)
	lock_reticle.modulate = Color(1.4, 0.40, 0.40, pulse)

func _process(delta: float) -> void:
	_process_lock_reticle()
	_process_reprise()
	_process_slip()
	# Stamina-exhausted pulse: oscillate the bar tint between green and red
	# while exhausted, AND fade a faint red edge vignette in.
	if _exhausted:
		_exhaust_t += delta
		var pulse: float = (sin(_exhaust_t * 8.0) * 0.5 + 0.5)
		stamina_bar.modulate = Color(0.4, 0.85, 0.55, 1).lerp(Color(1.4, 0.30, 0.30, 1), pulse)
		exhaust_vignette.color.a = lerp(exhaust_vignette.color.a, 0.16 + 0.10 * pulse, 0.25)
	else:
		_exhaust_t = 0.0
	# Timer ticks once at least one zombie has spawned, freezes when all are
	# dead. We wait for first-spawn so headless tests/menus don't tick.
	var live: int = 0
	for z in get_tree().get_nodes_in_group("zombie"):
		if z is Zombie and (z as Zombie).state != Zombie.State.DEAD:
			live += 1
	if live > 0:
		_seen_any_zombie = true
		_run_seconds += delta
		timer_label.text = _format_time(_run_seconds)
	elif _seen_any_zombie and not _cleared_recorded:
		# All zombies dead — record the time once.
		_cleared_recorded = true
		var gs := get_node_or_null("/root/GameState")
		var path := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
		if gs != null and path != "":
			gs.record_clear_time(path, _run_seconds, _took_damage_this_run)
			if gs.best_times.has(path):
				best_label.text = "BEST  %s" % gs._format_time(float(gs.best_times[path]))
			# If this clear came from the daily challenge, mark it complete.
			# Pass took_damage so the no-hit bonus only awards on flawless runs.
			if gs.has_method("mark_daily_completed") and gs.daily_active:
				gs.mark_daily_completed(_took_damage_this_run, _run_seconds)
				gs.notify("DAILY CHALLENGE · CLEARED", Color(1.20, 0.78, 0.45))

func _format_time(seconds: float) -> String:
	var s: int = int(seconds)
	var frac: int = int((seconds - s) * 100)
	return "%02d:%02d.%02d" % [s / 60, s % 60, frac]

func _show_toast(text: String, color: Color) -> void:
	toast_label.text = text
	toast_label.modulate = Color(color.r, color.g, color.b, 0.0)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast_label, "modulate:a", 1.0, 0.25)
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.5)

func _on_interact_show() -> void:
	interact_label.visible = true

func _on_interact_hide() -> void:
	interact_label.visible = false

func _on_player_died() -> void:
	dead_label.visible = true

func _on_rested() -> void:
	dead_label.visible = false
