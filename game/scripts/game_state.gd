extends Node

# Process-wide save state. Registered as autoload "GameState" via project.godot
# so any scene can call `GameState.add_runes(n)` / `GameState.runes`.
# Persisted to user://save.cfg via Godot's ConfigFile.

signal runes_changed(runes: int)
signal upgrades_changed()
signal toast(text: String, color: Color)
signal best_time_updated(scene_path: String, seconds: float)

const SAVE_PATH := "user://save.cfg"

var runes: int = 0
# Flag the player controller checks to suppress input during a boss intro
# or other short cinematic. Doesn't pause physics — the world keeps moving.
var cinematic_active: bool = false

# Permanent upgrade levels — bought at Branches with runes. Each step is
# +25 max HP / +6 attack damage / +20 max stamina. Cost grows linearly so
# the player needs to keep clearing for the next tier.
var hp_level: int = 0
var dmg_level: int = 0
var sta_level: int = 0

const HP_PER_LEVEL := 25
const DMG_PER_LEVEL := 6
const STA_PER_LEVEL := 20.0
const COST_BASE := 30
const COST_STEP := 25  # cost(N) = COST_BASE + N * COST_STEP runes

# Set of scene paths the player has cleared at least once. Portals with
# `requires_clear = true` use this to stay unlocked across sessions.
var cleared_arenas: Dictionary = {}

# Per-arena fastest-clear time (in seconds). Keyed by scene path string.
# Updated by Arena/Portal logic when "all zombies dead" first happens.
var best_times: Dictionary = {}

# Top-5 board per arena. Keyed by scene path → sorted Array[float] (ascending).
var leaderboards: Dictionary = {}
const LEADERBOARD_LIMIT: int = 5

# Endless-mode high water mark per arena (which round the player reached).
var max_rounds: Dictionary = {}

# Endless-mode top-5 board per arena. `{path: Array[int]}` sorted descending.
# Distinct from `max_rounds` (single best) — the board records the player's
# RUN history so they can see five attempts, not just one PR.
var endless_boards: Dictionary = {}

# Per-arena consumed shrine paths. `{scene_path: Array[String]}` where the
# inner strings are NodePath strings on the scene tree. Used so a RelicShrine
# stays consumed across rest cycles within the same arena visit, AND across
# `change_scene_to_*` re-entries until reset_progress wipes them.
var consumed_shrines: Dictionary = {}

# Per-arena set of class_ids that have cleared this map. Used by the
# AchievementsPanel to show "drifter ✓ vanguard ✓ nimble ·" badges.
# Distinct from `cleared_arenas` (single-fire boolean per scene).
var class_clears: Dictionary = {}

# Set of scenes the player has cleared without taking ANY damage. Distinct
# from the per-arena `flawless` achievement (which awards runes but is also
# scene-scoped) — `nohit_clears` is the cosmetic-unlock-gating equivalent.
var nohit_clears: Dictionary = {}

func mark_nohit_cleared(scene_path: String) -> void:
	if scene_path == "":
		return
	if nohit_clears.has(scene_path):
		return
	nohit_clears[scene_path] = true
	save_now()

func is_arena_nohit_cleared(scene_path: String) -> bool:
	return nohit_clears.get(scene_path, false)

# Lifetime cumulative stats — surfaced as a header row in AchievementsPanel
# so the player can see total play history at a glance. None of these gate
# anything; they're pure flex / progress markers.
var lifetime_runes: int = 0   # sum of every rune ever awarded
var lifetime_kills: int = 0   # any zombie ever killed (incl. boss + spawnlings)
var lifetime_boss_kills: int = 0  # subset — only boss-group zombies
var lifetime_deaths: int = 0  # player deaths

# Set of milestone IDs the player has crossed — used to fire the celebratory
# toast exactly once per save. Format: "<stat>_<value>" (e.g. "kills_500").
var lifetime_milestones: Dictionary = {}

const KILL_MILESTONES: Array = [100, 500, 1000, 5000]
const RUNE_MILESTONES: Array = [1000, 5000, 10000, 50000, 100000]
const BOSS_MILESTONES: Array = [10, 50, 100]

func _check_milestone(prefix: String, value: int, thresholds: Array) -> void:
	for t in thresholds:
		var th: int = int(t)
		if value >= th:
			var key: String = "%s_%d" % [prefix, th]
			if not lifetime_milestones.has(key):
				lifetime_milestones[key] = true
				notify("MILESTONE · %s %s" % [prefix.to_upper(), _fmt_thousands(th)], Color(1.40, 0.95, 0.45))
				save_now()

func _fmt_thousands(n: int) -> String:
	# Mirrors AchievementsPanel._fmt_thousands so toast text reads matching.
	var s: String = str(n)
	var neg: bool = s.begins_with("-")
	if neg:
		s = s.substr(1)
	var out: String = ""
	var c: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c == 3 and i > 0:
			out = "," + out
			c = 0
	return ("-" + out) if neg else out

func record_kill(is_boss: bool) -> void:
	lifetime_kills += 1
	if is_boss:
		lifetime_boss_kills += 1
		_check_milestone("boss", lifetime_boss_kills, BOSS_MILESTONES)
	_check_milestone("kills", lifetime_kills, KILL_MILESTONES)
	# Save inline only every 25 kills to avoid disk thrash mid-fight.
	if lifetime_kills % 25 == 0:
		save_now()

func record_death() -> void:
	lifetime_deaths += 1
	save_now()

func mark_class_cleared(scene_path: String, cls_id: String) -> void:
	if scene_path == "" or cls_id == "":
		return
	var arr: Array = (class_clears.get(scene_path, []) as Array).duplicate()
	if not arr.has(cls_id):
		arr.append(cls_id)
		class_clears[scene_path] = arr
		save_now()

func classes_cleared_for(scene_path: String) -> Array:
	return class_clears.get(scene_path, []) as Array

func is_all_classes_cleared(scene_path: String) -> bool:
	# True when all keys of CLASSES are in this arena's class_clears entry.
	var done: Array = classes_cleared_for(scene_path)
	for cls_id in CLASSES.keys():
		if not done.has(String(cls_id)):
			return false
	return true

# Pay a fixed rune cost to wipe consumed_shrines for `scene_path` so they
# can be re-rolled. Returns true if paid+wiped, false if not enough runes.
const SHRINE_REFRESH_COST: int = 50

func refresh_shrines(scene_path: String) -> bool:
	if scene_path == "" or runes < SHRINE_REFRESH_COST:
		return false
	if not consumed_shrines.has(scene_path) or (consumed_shrines[scene_path] as Array).is_empty():
		return false  # nothing to refresh
	runes -= SHRINE_REFRESH_COST
	consumed_shrines.erase(scene_path)
	emit_signal("runes_changed", runes)
	save_now()
	notify("SHRINES REFRESHED · -%d runes" % SHRINE_REFRESH_COST, Color(0.85, 0.65, 1.30))
	return true

# Daily challenge — a date-seeded arena pick + modifier. Selected randomly
# from the candidate pools below using `daily_seed()` (Y*10000 + M*100 + D)
# so every player on the same calendar day gets the same challenge.
var daily_active: bool = false  # set true between MainMenu click and scene exit
var daily_completed: Dictionary = {}  # {"YYYY-MM-DD": "<arena_path>"}
var daily_streak: int = 0  # consecutive days the daily was cleared
var daily_streak_last_date: String = ""  # last date (str) that contributed to streak

const DAILY_ARENAS: Array = [
	"res://scenes/Citadel.tscn",
	"res://scenes/Garden.tscn",
	"res://scenes/Crypt.tscn",
	"res://scenes/Trials.tscn",
	"res://scenes/Tide.tscn",
	"res://scenes/Maze.tscn",
	"res://scenes/Steppe.tscn",
	"res://scenes/Forge.tscn",
	"res://scenes/Aerie.tscn",
	"res://scenes/CrystalGarden.tscn",
]

# Each modifier is `{id, label, hp_mult, dmg_mult, speed_mult, player_dmg_mult}`.
# Applied multiplicatively on top of difficulty + arena_mods at zombie spawn.
const DAILY_MODIFIERS: Array = [
	{ "id": "blood_oath", "label": "BLOOD OATH · +50% dmg both ways", "hp_mult": 1.0, "dmg_mult": 1.5, "speed_mult": 1.0, "player_dmg_mult": 1.5 },
	{ "id": "swift",      "label": "SWIFT · enemies +30% speed",       "hp_mult": 1.0, "dmg_mult": 1.0, "speed_mult": 1.3, "player_dmg_mult": 1.0 },
	{ "id": "titan",      "label": "TITAN · enemies +50% HP",          "hp_mult": 1.5, "dmg_mult": 1.0, "speed_mult": 0.85, "player_dmg_mult": 1.0 },
	{ "id": "famine",     "label": "FAMINE · no shrines / heal patches", "hp_mult": 1.0, "dmg_mult": 1.0, "speed_mult": 1.0, "player_dmg_mult": 1.0 },
	{ "id": "glass",      "label": "GLASS · 1 HP, +200% dmg",          "hp_mult": 1.0, "dmg_mult": 1.0, "speed_mult": 1.0, "player_dmg_mult": 3.0 },
	{ "id": "timer",      "label": "TIMER · +75 runes if under target", "hp_mult": 1.0, "dmg_mult": 1.0, "speed_mult": 1.0, "player_dmg_mult": 1.0 },
]

const DAILY_TIMER_BONUS: int = 75

func daily_seed() -> int:
	# Local-time YMD packed into a single int. Stable across saves so a save
	# loaded the same day gives the same challenge.
	var t: Dictionary = Time.get_date_dict_from_system()
	return int(t.get("year", 2026)) * 10000 + int(t.get("month", 1)) * 100 + int(t.get("day", 1))

func daily_date_str() -> String:
	var t: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(t.get("year", 2026)), int(t.get("month", 1)), int(t.get("day", 1))]

func daily_arena_path() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = daily_seed()
	return String(DAILY_ARENAS[rng.randi() % DAILY_ARENAS.size()])

func daily_modifier() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	# Different seed offset so arena and modifier aren't correlated.
	rng.seed = daily_seed() + 7919
	return DAILY_MODIFIERS[rng.randi() % DAILY_MODIFIERS.size()]

func daily_hp_mult() -> float:
	if not daily_active:
		return 1.0
	return float(daily_modifier().get("hp_mult", 1.0))

func daily_dmg_mult() -> float:
	if not daily_active:
		return 1.0
	return float(daily_modifier().get("dmg_mult", 1.0))

func daily_speed_mult() -> float:
	if not daily_active:
		return 1.0
	return float(daily_modifier().get("speed_mult", 1.0))

func daily_player_dmg_mult() -> float:
	if not daily_active:
		return 1.0
	return float(daily_modifier().get("player_dmg_mult", 1.0))

# Daily-streak rune incentive — every consecutive day completed adds 1% to
# all rune payouts, capped at +30% (so a 30+ day streak permanently boosts
# runs without ballooning). Applies on EVERY arena, not just the daily —
# the streak is the player's lifeline incentive to keep showing up.
const DAILY_STREAK_MULT_PER_DAY: float = 0.01
const DAILY_STREAK_MULT_CAP: int = 30

func daily_streak_rune_mult() -> float:
	return 1.0 + float(min(daily_streak, DAILY_STREAK_MULT_CAP)) * DAILY_STREAK_MULT_PER_DAY

const DAILY_NOHIT_BONUS: int = 50

func mark_daily_completed(took_damage: bool = false, clear_seconds: float = 0.0) -> void:
	if not daily_active:
		return
	var today: String = daily_date_str()
	# Skip if already completed today (avoid double-counting streak).
	if daily_completed.has(today):
		return
	daily_completed[today] = daily_arena_path()
	# Streak math: consecutive day → +1; same day → unchanged; gap → reset to 1.
	# `_yesterday_str` walks one day back from today using the local time API.
	var yest: String = _yesterday_str()
	if daily_streak_last_date == yest:
		daily_streak += 1
	elif daily_streak_last_date != today:
		daily_streak = 1
	daily_streak_last_date = today
	if daily_streak >= 2:
		notify("DAILY STREAK · %d days" % daily_streak, Color(1.20, 0.78, 0.45))
	# Milestone toasts at 7/30/100 days — louder + gold so they feel earned.
	if daily_streak == 7 or daily_streak == 30 or daily_streak == 100:
		notify("DAILY STREAK MILESTONE · %d days" % daily_streak, Color(1.45, 0.95, 0.30))
	# No-hit bonus — only awarded the FIRST time the daily is cleared today.
	if not took_damage:
		add_runes(DAILY_NOHIT_BONUS)
		notify("DAILY · NO HIT · +%d runes" % DAILY_NOHIT_BONUS, Color(0.55, 1.0, 0.62))
	# TIMER modifier — bonus runes if the player beat the per-arena speedrun
	# target. Stacks with no-hit + the regular SPEEDRUN_REWARD from the
	# arena's own achievement system.
	if daily_modifier_id() == "timer" and clear_seconds > 0.0:
		var arena_target: float = float(SPEEDRUN_TARGETS.get(daily_completed[today], 0.0))
		if arena_target > 0.0 and clear_seconds <= arena_target:
			add_runes(DAILY_TIMER_BONUS)
			notify("DAILY · TIMER MET · +%d runes" % DAILY_TIMER_BONUS, Color(1.20, 1.0, 0.45))
	save_now()

func _yesterday_str() -> String:
	# Compute yesterday by subtracting 86400s from the current Unix epoch and
	# reformatting via Time.get_date_dict_from_unix_time. Avoids any manual
	# month-length / year-rollover handling.
	var now_unix: int = int(Time.get_unix_time_from_system())
	var y: Dictionary = Time.get_date_dict_from_unix_time(now_unix - 86400)
	return "%04d-%02d-%02d" % [int(y.get("year", 2026)), int(y.get("month", 1)), int(y.get("day", 1))]

func daily_modifier_id() -> String:
	if not daily_active:
		return ""
	return String(daily_modifier().get("id", ""))

func is_daily_completed_today() -> bool:
	return daily_completed.has(daily_date_str())

func mark_shrine_consumed(scene_path: String, shrine_path: String) -> void:
	if scene_path == "" or shrine_path == "":
		return
	var arr: Array = (consumed_shrines.get(scene_path, []) as Array).duplicate()
	if not arr.has(shrine_path):
		arr.append(shrine_path)
		consumed_shrines[scene_path] = arr
		save_now()

func is_shrine_consumed(scene_path: String, shrine_path: String) -> bool:
	if not consumed_shrines.has(scene_path):
		return false
	return (consumed_shrines[scene_path] as Array).has(shrine_path)

# Consecutive boss kills without dying. Each boss kill at streak N pays
# (1 + N * 0.25)x runes. Player death resets to 0.
var boss_streak: int = 0
# Lifetime PR — never reset by death, only by reset_progress. Surfaced on
# the MainMenu so the player can see their personal record across saves.
var best_boss_streak: int = 0
const BOSS_STREAK_MULT: float = 0.25
signal boss_streak_changed(streak: int)
signal best_boss_streak_changed(streak: int)

func boss_streak_mult() -> float:
	return 1.0 + float(boss_streak) * BOSS_STREAK_MULT

func register_boss_kill() -> void:
	boss_streak += 1
	emit_signal("boss_streak_changed", boss_streak)
	if boss_streak >= 2:
		notify("BOSS STREAK x%d  ·  +%d%%  rune bonus" % [boss_streak, int(boss_streak * BOSS_STREAK_MULT * 100.0)], Color(1.0, 0.78, 0.32))
	# PR check — only on actual increase so we don't spam the toast.
	if boss_streak > best_boss_streak:
		best_boss_streak = boss_streak
		emit_signal("best_boss_streak_changed", best_boss_streak)
		if best_boss_streak >= 3:
			notify("NEW BOSS STREAK PR · x%d" % best_boss_streak, Color(1.30, 0.95, 0.45))
		save_now()

func reset_boss_streak() -> void:
	if boss_streak > 0:
		boss_streak = 0
		emit_signal("boss_streak_changed", boss_streak)

# Ember of Wrath: temporary +damage buff bought at the trader. Ticks down
# in _process; combat_manager multiplies BASE_DAMAGE by `wrath_mult()` each
# hit while active.
const WRATH_DURATION: float = 60.0
const WRATH_DAMAGE_MULT: float = 1.35
var wrath_seconds_left: float = 0.0
signal wrath_changed(seconds_left: float)

const SYNC_DURATION: float = 60.0
const SYNC_RESOLVE_MULT: int = 2
var sync_seconds_left: float = 0.0
signal sync_changed(seconds_left: float)

const VEIL_DURATION: float = 60.0
const VEIL_IFRAME_MULT: float = 2.0
var veil_seconds_left: float = 0.0
signal veil_changed(seconds_left: float)

const MARROW_DURATION: float = 60.0
const MARROW_STAMINA_MULT: float = 0.60
var marrow_seconds_left: float = 0.0
signal marrow_changed(seconds_left: float)

# Rune Catalyst: kill-counted (not time-counted) consumable. Doubles rune
# award for the next CATALYST_KILLS kills.
const CATALYST_KILLS: int = 5
const CATALYST_RUNE_MULT: float = 2.0
var catalyst_kills_left: int = 0
signal catalyst_changed(kills_left: int)

func wrath_mult() -> float:
	return WRATH_DAMAGE_MULT if wrath_seconds_left > 0.0 else 1.0

func sync_resolve_mult() -> int:
	return SYNC_RESOLVE_MULT if sync_seconds_left > 0.0 else 1

func grant_wrath() -> void:
	wrath_seconds_left = WRATH_DURATION
	emit_signal("wrath_changed", wrath_seconds_left)
	notify("EMBER OF WRATH · +35%% DMG · 60s", Color(1.4, 0.55, 0.30))

func grant_sync() -> void:
	sync_seconds_left = SYNC_DURATION
	emit_signal("sync_changed", sync_seconds_left)
	notify("FRAGMENT OF SYNC · 2x RESOLVE · 60s", Color(0.55, 0.95, 1.0))

func veil_iframe_mult() -> float:
	return VEIL_IFRAME_MULT if veil_seconds_left > 0.0 else 1.0

func grant_veil() -> void:
	veil_seconds_left = VEIL_DURATION
	emit_signal("veil_changed", veil_seconds_left)
	notify("AETHER VEIL · 2x i-frames · 60s", Color(0.85, 0.65, 1.0))

func marrow_stamina_mult() -> float:
	return MARROW_STAMINA_MULT if marrow_seconds_left > 0.0 else 1.0

func grant_marrow() -> void:
	marrow_seconds_left = MARROW_DURATION
	emit_signal("marrow_changed", marrow_seconds_left)
	notify("MARROW DRAUGHT · -40%% stamina · 60s", Color(0.95, 0.78, 0.55))

func catalyst_rune_mult() -> float:
	return CATALYST_RUNE_MULT if catalyst_kills_left > 0 else 1.0

func consume_catalyst_charge() -> void:
	if catalyst_kills_left <= 0:
		return
	catalyst_kills_left -= 1
	emit_signal("catalyst_changed", catalyst_kills_left)
	if catalyst_kills_left == 0:
		notify("CATALYST EXHAUSTED", Color(0.85, 0.78, 0.65))

func grant_catalyst() -> void:
	catalyst_kills_left = CATALYST_KILLS
	emit_signal("catalyst_changed", catalyst_kills_left)
	notify("RUNE CATALYST · 2x runes for next %d kills" % CATALYST_KILLS, Color(1.4, 1.05, 0.45))

func record_round(scene_path: String, round_num: int) -> void:
	if scene_path == "":
		return
	var prev: int = int(max_rounds.get(scene_path, 0))
	if round_num > prev:
		max_rounds[scene_path] = round_num
		emit_signal("toast", "NEW HIGH ROUND · %s · R%d" % [_scene_label(scene_path), round_num], Color(1.0, 0.78, 0.32))
		save_now()
	# Top-5 endless board (separate from `max_rounds` so the player sees a
	# history, not just their best). Sorted descending, capped at 5.
	var board: Array = (endless_boards.get(scene_path, []) as Array).duplicate()
	board.append(round_num)
	board.sort_custom(func(a, b): return int(a) > int(b))
	if board.size() > LEADERBOARD_LIMIT:
		board.resize(LEADERBOARD_LIMIT)
	endless_boards[scene_path] = board
	save_now()

# Per-arena bonus achievements:
#   "flawless"  — cleared without taking any damage
#   "speedrun"  — cleared under SPEEDRUN_TARGETS[scene] seconds
# Stored as `{scene_path: {flawless: bool, speedrun: bool}}`.
var arena_achievements: Dictionary = {}

const SPEEDRUN_TARGETS := {
	"res://scenes/Main.tscn":      45.0,
	"res://scenes/Causeway.tscn":  35.0,
	"res://scenes/Citadel.tscn":   55.0,
	"res://scenes/Sanctum.tscn":   90.0,
	"res://scenes/Cathedral.tscn": 75.0,
	"res://scenes/Garden.tscn":    65.0,
	"res://scenes/Crypt.tscn":     50.0,
	"res://scenes/Trials.tscn":    40.0,
	"res://scenes/Spire.tscn":     55.0,
	"res://scenes/Abyss.tscn":     150.0,
	"res://scenes/Tide.tscn":      55.0,
	"res://scenes/Maze.tscn":      55.0,
	"res://scenes/Cinder.tscn":    80.0,
	"res://scenes/Glacier.tscn":   75.0,
	"res://scenes/Tempest.tscn":   90.0,
	"res://scenes/Atrium.tscn":    65.0,
	"res://scenes/Drowned.tscn":   110.0,
	"res://scenes/Inversion.tscn": 85.0,
	"res://scenes/Hatchery.tscn":  120.0,
	"res://scenes/Marsh.tscn":     90.0,
	"res://scenes/Aerial.tscn":    75.0,
	"res://scenes/Hollow.tscn":    100.0,
	"res://scenes/Sanctuary.tscn": 60.0,
	"res://scenes/Mirage.tscn":    100.0,
	"res://scenes/Echo.tscn":      120.0,
	"res://scenes/Vortex.tscn":    105.0,
	"res://scenes/Crucible.tscn":  130.0,
	"res://scenes/Crown.tscn":     180.0,
	"res://scenes/Caldera.tscn":   95.0,
	"res://scenes/Procession.tscn": 70.0,
	"res://scenes/VaultOfFaces.tscn": 130.0,
	"res://scenes/LastRefrain.tscn": 170.0,
	"res://scenes/Apex.tscn":      150.0,
	"res://scenes/Antechamber.tscn": 50.0,
	"res://scenes/Loom.tscn":      105.0,
	"res://scenes/Tessera.tscn":   85.0,
	"res://scenes/Apotheosis.tscn": 200.0,
}

const FLAWLESS_REWARD: int = 80
const SPEEDRUN_REWARD: int = 50

# Cosmetic outfit — keyed in OUTFITS below. Selected from the MainMenu and
# applied to the player's cel-shade material on _ready.
var outfit_id: String = "default"

# Settings — mouse sensitivity multiplier (1.0 = camera_rig.MOUSE_SENS as-is)
# and master volume in dB (0 = unity, -80 = silent).
var mouse_sens_mult: float = 1.0
var master_volume_db: float = -6.0
var music_volume_db: float = -16.0
var music_enabled: bool = true
# Per-effect volume offset (added to the per-call base) so the player can
# tone down combat chimes specifically without lowering all SFX. Range
# matches the master vol slider (−40 dB silent, +6 dB hot).
var combo_chime_db: float = -2.0
# Cel-shade visual presets — applied at apply time AND retroactively when
# the player tweaks them via Settings (see CelShadeApplier.update_global).
#   outline: "off" / "thin" / "standard" / "bold"
#   lighting: "soft" / "standard" / "hard" — controls shadow/lit contrast
var cel_outline_preset: String = "standard"
var cel_lighting_preset: String = "standard"

const CEL_OUTLINE_MULTS := {
	# Lowered across the board after user feedback that even Standard felt
	# thick. Standard is now ~half what it was; Thin is barely a hair line;
	# Bold is closer to the previous Standard. Off remains true 0.
	"off": 0.0, "thin": 0.18, "standard": 0.55, "bold": 1.30,
}
const CEL_OUTLINE_LABELS: Array = ["off", "thin", "standard", "bold"]

# Lighting presets affect shadow-band and lit-band brightness multipliers.
# "soft" = compressed range (less stylized), "hard" = exaggerated (more anime).
const CEL_LIGHTING_PRESETS := {
	"soft":     { "shadow_mult": 1.20, "lit_mult": 0.92 },
	"standard": { "shadow_mult": 1.00, "lit_mult": 1.00 },
	"hard":     { "shadow_mult": 0.72, "lit_mult": 1.18 },
}
const CEL_LIGHTING_LABELS: Array = ["soft", "standard", "hard"]

func cel_outline_mult() -> float:
	return float(CEL_OUTLINE_MULTS.get(cel_outline_preset, 1.0))

func cel_shadow_mult() -> float:
	return float(CEL_LIGHTING_PRESETS.get(cel_lighting_preset, CEL_LIGHTING_PRESETS["standard"]).get("shadow_mult", 1.0))

func cel_lit_mult() -> float:
	return float(CEL_LIGHTING_PRESETS.get(cel_lighting_preset, CEL_LIGHTING_PRESETS["standard"]).get("lit_mult", 1.0))

func set_cel_outline_preset(id: String) -> void:
	if not CEL_OUTLINE_MULTS.has(id):
		return
	cel_outline_preset = id
	save_now()
	# Sweep the WHOLE viewport tree so even autoload-attached or pause-menu
	# meshes get the new thickness — passing get_tree().root reaches everything.
	# Re-clicking the same preset is allowed (no early return) so the player
	# can force a refresh if anything in the scene cached an old value.
	CelShadeApplier.update_global_settings(get_tree().root)
	notify("OUTLINE · %s" % id, Color(0.85, 0.85, 1.0))

func set_cel_lighting_preset(id: String) -> void:
	if not CEL_LIGHTING_PRESETS.has(id):
		return
	cel_lighting_preset = id
	save_now()
	CelShadeApplier.update_global_settings(get_tree().root)
	notify("LIGHTING · %s" % id, Color(0.85, 0.85, 1.0))

# Difficulty multiplier on every freshly spawned zombie's HP and damage.
# 0.7 = Easy, 1.0 = Standard, 1.4 = Cruel.
var difficulty_id: String = "standard"

# Color-blind safe palette: swaps the "danger red" + "boss telegraph red"
# tones to magenta/amber, which stay distinguishable from greens for both
# deuteranopia and protanopia. Keeps the gold/blue identity colors as-is
# since those are already on the safe diagonal.
var colorblind_mode: bool = false

func danger_color() -> Color:
	# Used for player-hit sparks, "you took damage" cues, the HP bar accent.
	return Color(1.45, 0.30, 1.40) if colorblind_mode else Color(1.6, 0.4, 0.35)

func telegraph_color() -> Color:
	# Used for boss slam ground discs and other AOE warnings.
	return Color(1.60, 0.85, 0.20) if colorblind_mode else Color(1.5, 0.30, 0.20)

func set_colorblind(on: bool) -> void:
	colorblind_mode = on
	save_now()
	notify("COLORBLIND PALETTE · %s" % ("on" if on else "off"), Color(0.65, 0.95, 1.0))

# Per-arena difficulty modifier — multiplied ON TOP of the global difficulty.
# Lets a "warmup" map feel a touch easier than a "final" map even on Standard.
# Missing scenes default to {1.0, 1.0, 1.0}. Rune mult applies only at kill
# payout; HP/DMG mults apply at zombie._ready spawn time.
const ARENA_MODS := {
	"res://scenes/Main.tscn":          { "label": "Bastion · novice",     "hp_mult": 0.90, "dmg_mult": 0.90, "rune_mult": 0.90 },
	"res://scenes/Causeway.tscn":      { "label": "Causeway · novice",    "hp_mult": 0.90, "dmg_mult": 0.95, "rune_mult": 0.95 },
	"res://scenes/Crypt.tscn":         { "label": "Crypt · standard",     "hp_mult": 1.00, "dmg_mult": 1.00, "rune_mult": 1.00 },
	"res://scenes/Trials.tscn":        { "label": "Bridge · standard",    "hp_mult": 1.05, "dmg_mult": 1.00, "rune_mult": 1.05 },
	"res://scenes/Spire.tscn":         { "label": "Spire · standard",     "hp_mult": 1.05, "dmg_mult": 1.00, "rune_mult": 1.05 },
	"res://scenes/Garden.tscn":        { "label": "Garden · veteran",     "hp_mult": 1.10, "dmg_mult": 1.05, "rune_mult": 1.15 },
	"res://scenes/Cathedral.tscn":     { "label": "Cathedral · veteran",  "hp_mult": 1.10, "dmg_mult": 1.05, "rune_mult": 1.15 },
	"res://scenes/Sanctum.tscn":       { "label": "Sanctum · veteran",    "hp_mult": 1.15, "dmg_mult": 1.10, "rune_mult": 1.25 },
	"res://scenes/Abyss.tscn":         { "label": "Abyss · expert",       "hp_mult": 1.20, "dmg_mult": 1.10, "rune_mult": 1.35 },
	"res://scenes/Cinder.tscn":        { "label": "Cinder · expert",      "hp_mult": 1.20, "dmg_mult": 1.15, "rune_mult": 1.30 },
	"res://scenes/Glacier.tscn":       { "label": "Glacier · veteran",    "hp_mult": 1.10, "dmg_mult": 1.05, "rune_mult": 1.20 },
	"res://scenes/Tempest.tscn":       { "label": "Tempest · expert",     "hp_mult": 1.15, "dmg_mult": 1.10, "rune_mult": 1.30 },
	"res://scenes/Atrium.tscn":        { "label": "Atrium · veteran",     "hp_mult": 1.05, "dmg_mult": 1.05, "rune_mult": 1.20 },
	"res://scenes/Drowned.tscn":       { "label": "Drowned · expert",     "hp_mult": 1.20, "dmg_mult": 1.10, "rune_mult": 1.35 },
	"res://scenes/Inversion.tscn":     { "label": "Inversion · expert",   "hp_mult": 1.15, "dmg_mult": 1.10, "rune_mult": 1.30 },
	"res://scenes/Hatchery.tscn":      { "label": "Hatchery · expert",    "hp_mult": 1.10, "dmg_mult": 1.10, "rune_mult": 1.40 },
	"res://scenes/Marsh.tscn":         { "label": "Marsh · veteran",      "hp_mult": 1.05, "dmg_mult": 1.05, "rune_mult": 1.20 },
	"res://scenes/Aerial.tscn":        { "label": "Aerial · veteran",     "hp_mult": 1.00, "dmg_mult": 1.00, "rune_mult": 1.20 },
	"res://scenes/Hollow.tscn":        { "label": "Hollow · expert",      "hp_mult": 1.20, "dmg_mult": 1.10, "rune_mult": 1.35 },
	"res://scenes/Sanctuary.tscn":     { "label": "Sanctuary · novice",   "hp_mult": 0.85, "dmg_mult": 0.85, "rune_mult": 0.85 },
	"res://scenes/Mirage.tscn":        { "label": "Mirage · expert",      "hp_mult": 1.10, "dmg_mult": 1.10, "rune_mult": 1.30 },
	"res://scenes/Echo.tscn":          { "label": "Echo · expert",        "hp_mult": 1.20, "dmg_mult": 1.15, "rune_mult": 1.40 },
	"res://scenes/Vortex.tscn":        { "label": "Vortex · expert",      "hp_mult": 1.10, "dmg_mult": 1.10, "rune_mult": 1.35 },
	"res://scenes/Crucible.tscn":      { "label": "Crucible · expert",    "hp_mult": 1.15, "dmg_mult": 1.10, "rune_mult": 1.40 },
	"res://scenes/Crown.tscn":         { "label": "Crown · ultimate",     "hp_mult": 1.25, "dmg_mult": 1.20, "rune_mult": 1.60 },
	"res://scenes/Caldera.tscn":       { "label": "Caldera · expert",     "hp_mult": 1.15, "dmg_mult": 1.10, "rune_mult": 1.30 },
	"res://scenes/Procession.tscn":    { "label": "Procession · veteran", "hp_mult": 1.05, "dmg_mult": 1.05, "rune_mult": 1.20 },
	"res://scenes/VaultOfFaces.tscn":  { "label": "Vault of Faces · expert", "hp_mult": 1.20, "dmg_mult": 1.10, "rune_mult": 1.40 },
	"res://scenes/LastRefrain.tscn":   { "label": "Last Refrain · ultimate", "hp_mult": 1.20, "dmg_mult": 1.15, "rune_mult": 1.55 },
	"res://scenes/Apex.tscn":          { "label": "Apex · ultimate",      "hp_mult": 1.30, "dmg_mult": 1.25, "rune_mult": 1.65 },
	"res://scenes/Antechamber.tscn":   { "label": "Antechamber · novice", "hp_mult": 0.95, "dmg_mult": 0.95, "rune_mult": 1.00 },
	"res://scenes/Loom.tscn":          { "label": "Loom · expert",        "hp_mult": 1.15, "dmg_mult": 1.10, "rune_mult": 1.35 },
	"res://scenes/Tessera.tscn":       { "label": "Tessera · veteran",    "hp_mult": 1.05, "dmg_mult": 1.05, "rune_mult": 1.20 },
	"res://scenes/Apotheosis.tscn":    { "label": "Apotheosis · ultimate", "hp_mult": 1.30, "dmg_mult": 1.25, "rune_mult": 1.70 },
	"res://scenes/Threshold.tscn":     { "label": "Threshold · ultimate", "hp_mult": 1.30, "dmg_mult": 1.20, "rune_mult": 1.50 },
}

func arena_mods() -> Dictionary:
	# Look up the modifier dict for the CURRENTLY loaded scene. Returns the
	# inert {1.0, 1.0, 1.0} default if the scene isn't in ARENA_MODS or if
	# called before the scene tree is set (headless tool runs etc.).
	var tree := Engine.get_main_loop()
	if tree == null or not (tree is SceneTree):
		return { "hp_mult": 1.0, "dmg_mult": 1.0, "rune_mult": 1.0 }
	var sc: Node = (tree as SceneTree).current_scene
	var path: String = sc.scene_file_path if sc != null else ""
	return ARENA_MODS.get(path, { "hp_mult": 1.0, "dmg_mult": 1.0, "rune_mult": 1.0 })

func arena_hp_mult() -> float:
	return float(arena_mods().get("hp_mult", 1.0))

func arena_dmg_mult() -> float:
	return float(arena_mods().get("dmg_mult", 1.0))

func arena_rune_mult() -> float:
	return float(arena_mods().get("rune_mult", 1.0))

const DIFFICULTIES := {
	"easy":     { "label": "Easy",     "hp_mult": 0.70, "dmg_mult": 0.75, "rune_mult": 0.70 },
	"standard": { "label": "Standard", "hp_mult": 1.00, "dmg_mult": 1.00, "rune_mult": 1.00 },
	"cruel":    { "label": "Cruel",    "hp_mult": 1.40, "dmg_mult": 1.30, "rune_mult": 1.60 },
}

func difficulty_rune_mult() -> float:
	return float(DIFFICULTIES.get(difficulty_id, DIFFICULTIES["standard"]).get("rune_mult", 1.0))

func difficulty_hp_mult() -> float:
	return float(DIFFICULTIES.get(difficulty_id, DIFFICULTIES["standard"]).get("hp_mult", 1.0))

func difficulty_dmg_mult() -> float:
	return float(DIFFICULTIES.get(difficulty_id, DIFFICULTIES["standard"]).get("dmg_mult", 1.0))

func set_difficulty(id: String) -> void:
	if not DIFFICULTIES.has(id):
		return
	difficulty_id = id
	save_now()
	notify("DIFFICULTY · %s" % DIFFICULTIES[id]["label"], Color(1, 0.78, 0.4))

# Player classes — picked from MainMenu, applied at Player._ready time.
# Each class shifts the HP/Stamina/Damage/dodge-iframe balance differently
# so the same maps reward different play styles. Persisted to save.cfg.
const CLASSES := {
	"drifter": {
		"label": "Drifter  ·  balanced",
		"description": "Standard kit. No tradeoffs.",
		"hp_mult": 1.00,
		"sta_mult": 1.00,
		"dmg_mult": 1.00,
		"dodge_iframe_mult": 1.00,
	},
	"vanguard": {
		"label": "Vanguard  ·  heavy",
		"description": "+25% HP, +15% DMG, −20% stamina, −15% i-frames.",
		"hp_mult": 1.25,
		"sta_mult": 0.80,
		"dmg_mult": 1.15,
		"dodge_iframe_mult": 0.85,
	},
	"nimble": {
		"label": "Nimble  ·  fragile",
		"description": "−25% HP, +25% stamina, +60% i-frames, −10% DMG.",
		"hp_mult": 0.75,
		"sta_mult": 1.25,
		"dmg_mult": 0.90,
		"dodge_iframe_mult": 1.60,
	},
}

var class_id: String = "drifter"
signal class_changed(id: String)

func class_hp_mult() -> float:
	return float(CLASSES.get(class_id, CLASSES["drifter"]).get("hp_mult", 1.0))

func class_sta_mult() -> float:
	return float(CLASSES.get(class_id, CLASSES["drifter"]).get("sta_mult", 1.0))

func class_dmg_mult() -> float:
	return float(CLASSES.get(class_id, CLASSES["drifter"]).get("dmg_mult", 1.0))

func class_dodge_iframe_mult() -> float:
	return float(CLASSES.get(class_id, CLASSES["drifter"]).get("dodge_iframe_mult", 1.0))

func set_class(id: String) -> void:
	if not CLASSES.has(id) or id == class_id:
		return
	class_id = id
	emit_signal("class_changed", id)
	save_now()
	notify("CLASS · %s" % CLASSES[id]["label"], Color(0.65, 0.95, 1.0))

const OUTFITS := {
	"default": {
		"label": "Arrisa  ·  default",
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"shadow": Color(0.62, 0.60, 0.66, 1.0),
		"mid": Color(0.86, 0.86, 0.88, 1.0),
		"lit": Color(1.0, 1.0, 1.0, 1.0),
		"rim_color": Color(1.0, 0.95, 0.78, 1.0),
		"rim_strength": 0.6,
	},
	"crimson": {
		"label": "Crimson  ·  blood-edge",
		"tint": Color(1.10, 0.78, 0.78, 1.0),
		"shadow": Color(0.40, 0.18, 0.20, 1.0),
		"mid": Color(0.78, 0.40, 0.42, 1.0),
		"lit": Color(1.10, 0.85, 0.78, 1.0),
		"rim_color": Color(1.5, 0.55, 0.38, 1.0),
		"rim_strength": 0.95,
	},
	"frost": {
		"label": "Frost  ·  pale moon",
		"tint": Color(0.90, 0.96, 1.10, 1.0),
		"shadow": Color(0.32, 0.42, 0.58, 1.0),
		"mid": Color(0.70, 0.80, 0.95, 1.0),
		"lit": Color(1.10, 1.15, 1.20, 1.0),
		"rim_color": Color(0.62, 0.85, 1.20, 1.0),
		"rim_strength": 1.05,
	},
	"eclipse": {
		"label": "Eclipse  ·  void crowned",
		"tint": Color(0.45, 0.42, 0.55, 1.0),
		"shadow": Color(0.10, 0.08, 0.14, 1.0),
		"mid": Color(0.32, 0.30, 0.42, 1.0),
		"lit": Color(0.92, 0.88, 1.10, 1.0),
		"rim_color": Color(1.40, 1.10, 0.45, 1.0),
		"rim_strength": 1.65,
	},
	"aurora": {
		"label": "Aurora  ·  apex prism",
		"tint": Color(1.05, 1.10, 1.05, 1.0),
		"shadow": Color(0.30, 0.45, 0.55, 1.0),
		"mid": Color(0.62, 0.85, 0.78, 1.0),
		"lit": Color(1.20, 1.15, 1.05, 1.0),
		"rim_color": Color(0.55, 1.20, 1.45, 1.0),
		"rim_strength": 1.85,
	},
	"bastion": {
		"label": "Bastion  ·  triple apex",
		"tint": Color(1.10, 1.0, 0.78, 1.0),
		"shadow": Color(0.40, 0.30, 0.18, 1.0),
		"mid": Color(0.85, 0.65, 0.40, 1.0),
		"lit": Color(1.30, 1.15, 0.92, 1.0),
		"rim_color": Color(1.50, 0.92, 0.38, 1.0),
		"rim_strength": 2.10,
	},
	"aether": {
		"label": "Aether  ·  no-hit halo",
		"tint": Color(1.0, 1.0, 1.05, 1.0),
		"shadow": Color(0.55, 0.55, 0.78, 1.0),
		"mid": Color(0.92, 0.92, 1.05, 1.0),
		"lit": Color(1.35, 1.32, 1.45, 1.0),
		"rim_color": Color(1.45, 1.40, 1.55, 1.0),
		"rim_strength": 2.40,
	},
}

func get_outfit_palette() -> Dictionary:
	return OUTFITS.get(outfit_id, OUTFITS["default"]).duplicate()

# Outfit unlock requirements:
#   default — always available
#   crimson — clear any 3 boss arenas (Sanctum/Cathedral/Garden/Abyss)
#   frost   — clear Threshold (the final boss)
func is_outfit_unlocked(id: String) -> bool:
	match id:
		"default":
			return true
		"crimson":
			var bosses := ["res://scenes/Sanctum.tscn", "res://scenes/Cathedral.tscn", "res://scenes/Garden.tscn", "res://scenes/Abyss.tscn"]
			var n: int = 0
			for b in bosses:
				if is_arena_cleared(b):
					n += 1
			return n >= 3
		"frost":
			return is_arena_cleared("res://scenes/Threshold.tscn")
		"eclipse":
			return is_all_classes_cleared("res://scenes/Crown.tscn")
		"aurora":
			return is_arena_cleared("res://scenes/Apex.tscn")
		"bastion":
			return is_all_classes_cleared("res://scenes/Apex.tscn")
		"aether":
			return is_arena_nohit_cleared("res://scenes/Apotheosis.tscn")
	return false

func outfit_lock_hint(id: String) -> String:
	match id:
		"crimson":
			return "clear 3 boss arenas"
		"frost":
			return "clear Threshold"
		"eclipse":
			return "clear Crown with all 3 classes"
		"aurora":
			return "clear Apex"
		"bastion":
			return "clear Apex with all 3 classes"
		"aether":
			return "no-hit clear of Apotheosis"
	return ""

func set_outfit(id: String) -> void:
	if not OUTFITS.has(id):
		return
	if not is_outfit_unlocked(id):
		notify("OUTFIT LOCKED · %s" % outfit_lock_hint(id), Color(1.45, 0.30, 1.40))
		return
	outfit_id = id
	save_now()

func reset_progress() -> void:
	runes = 0
	hp_level = 0
	dmg_level = 0
	sta_level = 0
	cleared_arenas.clear()
	best_times.clear()
	arena_achievements.clear()
	leaderboards.clear()
	max_rounds.clear()
	endless_boards.clear()
	consumed_shrines.clear()
	class_clears.clear()
	nohit_clears.clear()
	lifetime_runes = 0
	lifetime_kills = 0
	lifetime_boss_kills = 0
	lifetime_deaths = 0
	lifetime_milestones.clear()
	daily_completed.clear()
	daily_active = false
	daily_streak = 0
	daily_streak_last_date = ""
	best_boss_streak = 0
	outfit_id = "default"
	class_id = "drifter"
	emit_signal("runes_changed", runes)
	emit_signal("class_changed", class_id)
	emit_signal("upgrades_changed")
	save_now()

func _ready() -> void:
	load_save()
	_apply_volume()
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if wrath_seconds_left > 0.0:
		var prev: float = wrath_seconds_left
		wrath_seconds_left = max(0.0, wrath_seconds_left - delta)
		if int(prev) != int(wrath_seconds_left) or wrath_seconds_left == 0.0:
			emit_signal("wrath_changed", wrath_seconds_left)
	if sync_seconds_left > 0.0:
		var prev_s: float = sync_seconds_left
		sync_seconds_left = max(0.0, sync_seconds_left - delta)
		if int(prev_s) != int(sync_seconds_left) or sync_seconds_left == 0.0:
			emit_signal("sync_changed", sync_seconds_left)
	if veil_seconds_left > 0.0:
		var prev_v: float = veil_seconds_left
		veil_seconds_left = max(0.0, veil_seconds_left - delta)
		if int(prev_v) != int(veil_seconds_left) or veil_seconds_left == 0.0:
			emit_signal("veil_changed", veil_seconds_left)
	if marrow_seconds_left > 0.0:
		var prev_m: float = marrow_seconds_left
		marrow_seconds_left = max(0.0, marrow_seconds_left - delta)
		if int(prev_m) != int(marrow_seconds_left) or marrow_seconds_left == 0.0:
			emit_signal("marrow_changed", marrow_seconds_left)

func set_mouse_sens(v: float) -> void:
	mouse_sens_mult = clamp(v, 0.2, 3.0)
	save_now()

func set_combo_chime_db(db: float) -> void:
	combo_chime_db = clamp(db, -40.0, 6.0)
	save_now()

func set_master_volume_db(db: float) -> void:
	master_volume_db = clamp(db, -40.0, 6.0)
	_apply_volume()
	save_now()

func set_music_volume_db(db: float) -> void:
	music_volume_db = clamp(db, -40.0, 6.0)
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null and sfx.has_method("set_music_volume_db"):
		sfx.set_music_volume_db(music_volume_db)
	save_now()

func set_music_enabled(on: bool) -> void:
	music_enabled = on
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null and sfx.has_method("set_music_enabled"):
		sfx.set_music_enabled(on)
	save_now()

func _apply_volume() -> void:
	# Bus 0 is "Master" by default in Godot.
	AudioServer.set_bus_volume_db(0, master_volume_db)

func add_runes(amount: int) -> void:
	if amount <= 0:
		return
	runes += amount
	lifetime_runes += amount
	_check_milestone("runes", lifetime_runes, RUNE_MILESTONES)
	emit_signal("runes_changed", runes)
	save_now()

func reset_runes() -> void:
	runes = 0
	emit_signal("runes_changed", runes)
	save_now()

func cost_for_next(level: int) -> int:
	return COST_BASE + level * COST_STEP

func can_afford(level: int) -> bool:
	return runes >= cost_for_next(level)

func buy_hp() -> bool:
	var cost := cost_for_next(hp_level)
	if runes < cost:
		return false
	runes -= cost
	hp_level += 1
	emit_signal("runes_changed", runes)
	emit_signal("upgrades_changed")
	save_now()
	return true

func buy_dmg() -> bool:
	var cost := cost_for_next(dmg_level)
	if runes < cost:
		return false
	runes -= cost
	dmg_level += 1
	emit_signal("runes_changed", runes)
	emit_signal("upgrades_changed")
	save_now()
	return true

func buy_sta() -> bool:
	var cost := cost_for_next(sta_level)
	if runes < cost:
		return false
	runes -= cost
	sta_level += 1
	emit_signal("runes_changed", runes)
	emit_signal("upgrades_changed")
	save_now()
	return true

func mark_arena_cleared(scene_path: String) -> void:
	if scene_path == "":
		return
	var first_clear := not cleared_arenas.has(scene_path)
	cleared_arenas[scene_path] = true
	if first_clear:
		emit_signal("toast", "ARENA CLEARED · %s" % _scene_label(scene_path), Color(1, 0.85, 0.4, 1))
	save_now()

func record_clear_time(scene_path: String, seconds: float, took_damage: bool = false) -> void:
	if scene_path == "" or seconds <= 0.0:
		return
	# Tag this arena as cleared by the player's CURRENT class.
	mark_class_cleared(scene_path, class_id)
	# Tag a no-hit clear if the player took zero damage. Used for outfit
	# unlock gates (e.g. Aether requires Apotheosis no-hit).
	if not took_damage:
		mark_nohit_cleared(scene_path)
	var prev: float = float(best_times.get(scene_path, 99999.0))
	if seconds < prev:
		best_times[scene_path] = seconds
		emit_signal("best_time_updated", scene_path, seconds)
		emit_signal("toast", "NEW BEST · %s · %s" % [_scene_label(scene_path), _format_time(seconds)], Color(0.55, 1.0, 0.62, 1))
	# Update top-5 leaderboard, keyed PER DIFFICULTY so an easy run doesn't
	# pollute the cruel board. The dict is `{path: {difficulty_id: Array}}`.
	# Legacy saves store `{path: Array}` — migrate on read into "standard".
	var per_diff_raw = leaderboards.get(scene_path, {})
	var per_diff: Dictionary = {}
	if per_diff_raw is Dictionary:
		per_diff = per_diff_raw.duplicate()
	elif per_diff_raw is Array:
		per_diff = { "standard": (per_diff_raw as Array).duplicate() }
	var board: Array = (per_diff.get(difficulty_id, []) as Array).duplicate()
	board.append(seconds)
	board.sort()
	if board.size() > LEADERBOARD_LIMIT:
		board.resize(LEADERBOARD_LIMIT)
	per_diff[difficulty_id] = board
	leaderboards[scene_path] = per_diff
	# Bonus objectives — each only awards once.
	var ach: Dictionary = arena_achievements.get(scene_path, {"flawless": false, "speedrun": false})
	var changed := false
	if not took_damage and not ach.get("flawless", false):
		ach["flawless"] = true
		add_runes(FLAWLESS_REWARD)
		emit_signal("toast", "FLAWLESS · +%d runes" % FLAWLESS_REWARD, Color(0.65, 0.95, 1.0))
		changed = true
	var target: float = float(SPEEDRUN_TARGETS.get(scene_path, 0.0))
	if target > 0.0 and seconds <= target and not ach.get("speedrun", false):
		ach["speedrun"] = true
		add_runes(SPEEDRUN_REWARD)
		emit_signal("toast", "SPEEDRUN · under %s · +%d runes" % [_format_time(target), SPEEDRUN_REWARD], Color(1.0, 0.85, 0.55))
		changed = true
	if changed:
		arena_achievements[scene_path] = ach
		save_now()
	elif best_times.get(scene_path, 99999.0) == seconds:
		save_now()

func _scene_label(scene_path: String) -> String:
	return scene_path.get_file().get_basename()

func _format_time(seconds: float) -> String:
	var s: int = int(seconds)
	var frac: int = int((seconds - s) * 100)
	return "%02d:%02d.%02d" % [s / 60, s % 60, frac]

func notify(text: String, color: Color = Color(1, 0.85, 0.4, 1)) -> void:
	emit_signal("toast", text, color)

func is_arena_cleared(scene_path: String) -> bool:
	return cleared_arenas.has(scene_path)

func save_now() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "runes", runes)
	cfg.set_value("upgrades", "hp_level", hp_level)
	cfg.set_value("upgrades", "dmg_level", dmg_level)
	cfg.set_value("upgrades", "sta_level", sta_level)
	cfg.set_value("progress", "cleared_arenas", cleared_arenas.keys())
	cfg.set_value("cosmetic", "outfit_id", outfit_id)
	# Persist best times as parallel arrays of paths + seconds (ConfigFile
	# can store arrays/dicts of primitives but a flat dict-of-floats keeps
	# the save file readable).
	cfg.set_value("times", "best_times", best_times)
	cfg.set_value("achievements", "arena_achievements", arena_achievements)
	cfg.set_value("times", "leaderboards", leaderboards)
	cfg.set_value("times", "max_rounds", max_rounds)
	cfg.set_value("times", "endless_boards", endless_boards)
	cfg.set_value("progress", "consumed_shrines", consumed_shrines)
	cfg.set_value("progress", "class_clears", class_clears)
	cfg.set_value("progress", "nohit_clears", nohit_clears)
	cfg.set_value("lifetime", "runes",       lifetime_runes)
	cfg.set_value("lifetime", "kills",       lifetime_kills)
	cfg.set_value("lifetime", "boss_kills",  lifetime_boss_kills)
	cfg.set_value("lifetime", "deaths",      lifetime_deaths)
	cfg.set_value("lifetime", "milestones",  lifetime_milestones)
	cfg.set_value("progress", "daily_completed", daily_completed)
	cfg.set_value("progress", "daily_streak", daily_streak)
	cfg.set_value("progress", "daily_streak_last_date", daily_streak_last_date)
	cfg.set_value("progress", "best_boss_streak", best_boss_streak)
	cfg.set_value("settings", "mouse_sens_mult", mouse_sens_mult)
	cfg.set_value("settings", "master_volume_db", master_volume_db)
	cfg.set_value("settings", "music_volume_db", music_volume_db)
	cfg.set_value("settings", "music_enabled", music_enabled)
	cfg.set_value("settings", "difficulty_id", difficulty_id)
	cfg.set_value("settings", "colorblind_mode", colorblind_mode)
	cfg.set_value("settings", "combo_chime_db", combo_chime_db)
	cfg.set_value("settings", "cel_outline_preset", cel_outline_preset)
	cfg.set_value("settings", "cel_lighting_preset", cel_lighting_preset)
	cfg.set_value("cosmetic", "class_id", class_id)
	# Best-effort save; ignore errors so a sandboxed/no-write env doesn't crash gameplay.
	cfg.save(SAVE_PATH)

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	runes = int(cfg.get_value("progress", "runes", 0))
	hp_level = int(cfg.get_value("upgrades", "hp_level", 0))
	dmg_level = int(cfg.get_value("upgrades", "dmg_level", 0))
	sta_level = int(cfg.get_value("upgrades", "sta_level", 0))
	var arr: Array = cfg.get_value("progress", "cleared_arenas", [])
	for p in arr:
		cleared_arenas[String(p)] = true
	outfit_id = String(cfg.get_value("cosmetic", "outfit_id", "default"))
	var bt = cfg.get_value("times", "best_times", {})
	if typeof(bt) == TYPE_DICTIONARY:
		for k in bt.keys():
			best_times[String(k)] = float(bt[k])
	var ach = cfg.get_value("achievements", "arena_achievements", {})
	if typeof(ach) == TYPE_DICTIONARY:
		for k in ach.keys():
			arena_achievements[String(k)] = ach[k]
	var lb = cfg.get_value("times", "leaderboards", {})
	if typeof(lb) == TYPE_DICTIONARY:
		for k in lb.keys():
			leaderboards[String(k)] = lb[k]
	var mr = cfg.get_value("times", "max_rounds", {})
	if typeof(mr) == TYPE_DICTIONARY:
		for k in mr.keys():
			max_rounds[String(k)] = int(mr[k])
	var eb = cfg.get_value("times", "endless_boards", {})
	if typeof(eb) == TYPE_DICTIONARY:
		for k in eb.keys():
			endless_boards[String(k)] = eb[k]
	var cs = cfg.get_value("progress", "consumed_shrines", {})
	if typeof(cs) == TYPE_DICTIONARY:
		for k in cs.keys():
			consumed_shrines[String(k)] = cs[k]
	var cc = cfg.get_value("progress", "class_clears", {})
	if typeof(cc) == TYPE_DICTIONARY:
		for k in cc.keys():
			class_clears[String(k)] = cc[k]
	var nc = cfg.get_value("progress", "nohit_clears", {})
	if typeof(nc) == TYPE_DICTIONARY:
		for k in nc.keys():
			nohit_clears[String(k)] = bool(nc[k])
	lifetime_runes      = int(cfg.get_value("lifetime", "runes",      0))
	lifetime_kills      = int(cfg.get_value("lifetime", "kills",      0))
	lifetime_boss_kills = int(cfg.get_value("lifetime", "boss_kills", 0))
	lifetime_deaths     = int(cfg.get_value("lifetime", "deaths",     0))
	var lm = cfg.get_value("lifetime", "milestones", {})
	if typeof(lm) == TYPE_DICTIONARY:
		for k in lm.keys():
			lifetime_milestones[String(k)] = bool(lm[k])
	var dc = cfg.get_value("progress", "daily_completed", {})
	if typeof(dc) == TYPE_DICTIONARY:
		for k in dc.keys():
			daily_completed[String(k)] = String(dc[k])
	daily_streak = int(cfg.get_value("progress", "daily_streak", 0))
	daily_streak_last_date = String(cfg.get_value("progress", "daily_streak_last_date", ""))
	best_boss_streak = int(cfg.get_value("progress", "best_boss_streak", 0))
	mouse_sens_mult = float(cfg.get_value("settings", "mouse_sens_mult", 1.0))
	master_volume_db = float(cfg.get_value("settings", "master_volume_db", -6.0))
	music_volume_db = float(cfg.get_value("settings", "music_volume_db", -16.0))
	music_enabled = bool(cfg.get_value("settings", "music_enabled", true))
	difficulty_id = String(cfg.get_value("settings", "difficulty_id", "standard"))
	colorblind_mode = bool(cfg.get_value("settings", "colorblind_mode", false))
	combo_chime_db = float(cfg.get_value("settings", "combo_chime_db", -2.0))
	cel_outline_preset = String(cfg.get_value("settings", "cel_outline_preset", "standard"))
	cel_lighting_preset = String(cfg.get_value("settings", "cel_lighting_preset", "standard"))
	class_id = String(cfg.get_value("cosmetic", "class_id", "drifter"))
	emit_signal("runes_changed", runes)
	emit_signal("upgrades_changed")
