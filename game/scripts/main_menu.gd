extends Control

@onready var start_btn: Button = $Panel/Buttons/Start
@onready var causeway_btn: Button = $Panel/Buttons/Causeway
@onready var citadel_btn: Button = $Panel/Buttons/Citadel
@onready var sanctum_btn: Button = $Panel/Buttons/Sanctum
@onready var cathedral_btn: Button = $Panel/Buttons/Cathedral
@onready var garden_btn: Button = $Panel/Buttons/Garden
@onready var crypt_btn: Button = $Panel/Buttons/Crypt
@onready var trials_btn: Button = $Panel/Buttons/Trials
@onready var spire_btn: Button = $Panel/Buttons/Spire
@onready var abyss_btn: Button = $Panel/Buttons/Abyss
@onready var tide_btn: Button = $Panel/Buttons/Tide
@onready var maze_btn: Button = $Panel/Buttons/Maze
@onready var garden_trials_btn: Button = $Panel/Buttons/GardenTrials
@onready var foundry_btn: Button = $Panel/Buttons/Foundry
@onready var lift_spiral_btn: Button = $Panel/Buttons/LiftSpiral
@onready var crystal_garden_btn: Button = $Panel/Buttons/CrystalGarden
@onready var aerie_btn: Button = $Panel/Buttons/Aerie
@onready var forge_btn: Button = $Panel/Buttons/Forge
@onready var verdant_btn: Button = $Panel/Buttons/VerdantTrial
@onready var vault_btn: Button = $Panel/Buttons/Vault
@onready var steppe_btn: Button = $Panel/Buttons/Steppe
@onready var glasshouse_btn: Button = $Panel/Buttons/Glasshouse
@onready var conduit_btn: Button = $Panel/Buttons/Conduit
@onready var reliquary_btn: Button = $Panel/Buttons/Reliquary
@onready var cinder_btn: Button = $Panel/Buttons/Cinder
@onready var glacier_btn: Button = $Panel/Buttons/Glacier
@onready var tempest_btn: Button = $Panel/Buttons/Tempest
@onready var atrium_btn: Button = $Panel/Buttons/Atrium
@onready var drowned_btn: Button = $Panel/Buttons/Drowned
@onready var inversion_btn: Button = $Panel/Buttons/Inversion
@onready var hatchery_btn: Button = $Panel/Buttons/Hatchery
@onready var marsh_btn: Button = $Panel/Buttons/Marsh
@onready var aerial_btn: Button = $Panel/Buttons/Aerial
@onready var hollow_btn: Button = $Panel/Buttons/Hollow
@onready var sanctuary_btn: Button = $Panel/Buttons/Sanctuary
@onready var mirage_btn: Button = $Panel/Buttons/Mirage
@onready var echo_btn: Button = $Panel/Buttons/Echo
@onready var vortex_btn: Button = $Panel/Buttons/Vortex
@onready var crucible_btn: Button = $Panel/Buttons/Crucible
@onready var crown_btn: Button = $Panel/Buttons/Crown
@onready var caldera_btn: Button = $Panel/Buttons/Caldera
@onready var procession_btn: Button = $Panel/Buttons/Procession
@onready var vof_btn: Button = $Panel/Buttons/VaultOfFaces
@onready var refrain_btn: Button = $Panel/Buttons/LastRefrain
@onready var apex_btn: Button = $Panel/Buttons/Apex
@onready var antechamber_btn: Button = $Panel/Buttons/Antechamber
@onready var loom_btn: Button = $Panel/Buttons/Loom
@onready var tessera_btn: Button = $Panel/Buttons/Tessera
@onready var apotheosis_btn: Button = $Panel/Buttons/Apotheosis
@onready var threshold_btn: Button = $Panel/Buttons/Threshold
@onready var reset_btn: Button = $FooterRow/Reset
@onready var quit_btn: Button = $FooterRow/Quit
@onready var settings_btn: Button = $FooterRow/Settings
@onready var achievements_btn: Button = $FooterRow/Achievements
@onready var settings_menu: CanvasLayer = $SettingsMenu
@onready var achievements_panel: CanvasLayer = $AchievementsPanel

@onready var runes_header: Label = $RunesHeader
@onready var outfit_default: Button = $Outfits/Default
@onready var outfit_crimson: Button = $Outfits/Crimson
@onready var outfit_frost: Button = $Outfits/Frost
@onready var outfit_eclipse: Button = $Outfits/Eclipse
@onready var outfit_aurora: Button = $Outfits/Aurora
@onready var outfit_bastion: Button = $Outfits/Bastion
@onready var class_drifter: Button = $Classes/Drifter
@onready var class_vanguard: Button = $Classes/Vanguard
@onready var class_nimble: Button = $Classes/Nimble
@onready var class_description: Label = $ClassDescription
@onready var daily_button: Button = $DailyButton
@onready var streak_medals: Label = $StreakMedals

var _reset_armed: bool = false
# Cached on _ready so tier badges + lock suffix can be rebuilt idempotently
# without their own appended text accumulating across calls.
var _button_base_text: Dictionary = {}

# Scene → required-cleared scene. Locked entries are greyed + non-clickable
# until the requirement is met.
const UNLOCK_REQUIREMENTS := {
	"res://scenes/Sanctum.tscn":   "res://scenes/Citadel.tscn",
	"res://scenes/Cathedral.tscn": "res://scenes/Causeway.tscn",
	"res://scenes/Spire.tscn":     "res://scenes/Cathedral.tscn",
	"res://scenes/Abyss.tscn":     "res://scenes/Crypt.tscn",
}

# Threshold needs ALL four boss arenas cleared. Handled separately from
# the single-prereq table above.
const THRESHOLD_REQUIREMENTS: Array = [
	"res://scenes/Sanctum.tscn",
	"res://scenes/Cathedral.tscn",
	"res://scenes/Garden.tscn",
	"res://scenes/Abyss.tscn",
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Coming back to MainMenu always cancels any in-progress daily — the
	# clear-credit only applies if the player completes the chosen arena.
	var gs0 := get_node_or_null("/root/GameState")
	if gs0 != null:
		gs0.daily_active = false
	start_btn.pressed.connect(func(): _go("res://scenes/Main.tscn"))
	causeway_btn.pressed.connect(func(): _go("res://scenes/Causeway.tscn"))
	citadel_btn.pressed.connect(func(): _go("res://scenes/Citadel.tscn"))
	sanctum_btn.pressed.connect(func(): _go("res://scenes/Sanctum.tscn"))
	cathedral_btn.pressed.connect(func(): _go("res://scenes/Cathedral.tscn"))
	garden_btn.pressed.connect(func(): _go("res://scenes/Garden.tscn"))
	crypt_btn.pressed.connect(func(): _go("res://scenes/Crypt.tscn"))
	trials_btn.pressed.connect(func(): _go("res://scenes/Trials.tscn"))
	spire_btn.pressed.connect(func(): _go("res://scenes/Spire.tscn"))
	abyss_btn.pressed.connect(func(): _go("res://scenes/Abyss.tscn"))
	tide_btn.pressed.connect(func(): _go("res://scenes/Tide.tscn"))
	maze_btn.pressed.connect(func(): _go("res://scenes/Maze.tscn"))
	garden_trials_btn.pressed.connect(func(): _go("res://scenes/GardenTrials.tscn"))
	foundry_btn.pressed.connect(func(): _go("res://scenes/Foundry.tscn"))
	lift_spiral_btn.pressed.connect(func(): _go("res://scenes/LiftSpiral.tscn"))
	crystal_garden_btn.pressed.connect(func(): _go("res://scenes/CrystalGarden.tscn"))
	aerie_btn.pressed.connect(func(): _go("res://scenes/Aerie.tscn"))
	forge_btn.pressed.connect(func(): _go("res://scenes/Forge.tscn"))
	verdant_btn.pressed.connect(func(): _go("res://scenes/VerdantTrial.tscn"))
	vault_btn.pressed.connect(func(): _go("res://scenes/Vault.tscn"))
	steppe_btn.pressed.connect(func(): _go("res://scenes/Steppe.tscn"))
	glasshouse_btn.pressed.connect(func(): _go("res://scenes/Glasshouse.tscn"))
	conduit_btn.pressed.connect(func(): _go("res://scenes/Conduit.tscn"))
	reliquary_btn.pressed.connect(func(): _go("res://scenes/Reliquary.tscn"))
	cinder_btn.pressed.connect(func(): _go("res://scenes/Cinder.tscn"))
	glacier_btn.pressed.connect(func(): _go("res://scenes/Glacier.tscn"))
	tempest_btn.pressed.connect(func(): _go("res://scenes/Tempest.tscn"))
	atrium_btn.pressed.connect(func(): _go("res://scenes/Atrium.tscn"))
	drowned_btn.pressed.connect(func(): _go("res://scenes/Drowned.tscn"))
	inversion_btn.pressed.connect(func(): _go("res://scenes/Inversion.tscn"))
	hatchery_btn.pressed.connect(func(): _go("res://scenes/Hatchery.tscn"))
	marsh_btn.pressed.connect(func(): _go("res://scenes/Marsh.tscn"))
	aerial_btn.pressed.connect(func(): _go("res://scenes/Aerial.tscn"))
	hollow_btn.pressed.connect(func(): _go("res://scenes/Hollow.tscn"))
	sanctuary_btn.pressed.connect(func(): _go("res://scenes/Sanctuary.tscn"))
	mirage_btn.pressed.connect(func(): _go("res://scenes/Mirage.tscn"))
	echo_btn.pressed.connect(func(): _go("res://scenes/Echo.tscn"))
	vortex_btn.pressed.connect(func(): _go("res://scenes/Vortex.tscn"))
	crucible_btn.pressed.connect(func(): _go("res://scenes/Crucible.tscn"))
	crown_btn.pressed.connect(func(): _go("res://scenes/Crown.tscn"))
	caldera_btn.pressed.connect(func(): _go("res://scenes/Caldera.tscn"))
	procession_btn.pressed.connect(func(): _go("res://scenes/Procession.tscn"))
	vof_btn.pressed.connect(func(): _go("res://scenes/VaultOfFaces.tscn"))
	refrain_btn.pressed.connect(func(): _go("res://scenes/LastRefrain.tscn"))
	apex_btn.pressed.connect(func(): _go("res://scenes/Apex.tscn"))
	antechamber_btn.pressed.connect(func(): _go("res://scenes/Antechamber.tscn"))
	loom_btn.pressed.connect(func(): _go("res://scenes/Loom.tscn"))
	tessera_btn.pressed.connect(func(): _go("res://scenes/Tessera.tscn"))
	apotheosis_btn.pressed.connect(func(): _go("res://scenes/Apotheosis.tscn"))
	threshold_btn.pressed.connect(func(): _go("res://scenes/Threshold.tscn"))
	quit_btn.pressed.connect(func(): get_tree().quit())
	reset_btn.pressed.connect(_reset_pressed)
	settings_btn.pressed.connect(func(): settings_menu.open())
	achievements_btn.pressed.connect(func(): achievements_panel.open())
	outfit_default.pressed.connect(func(): _set_outfit("default"))
	outfit_crimson.pressed.connect(func(): _set_outfit("crimson"))
	outfit_frost.pressed.connect(func(): _set_outfit("frost"))
	outfit_eclipse.pressed.connect(func(): _set_outfit("eclipse"))
	outfit_aurora.pressed.connect(func(): _set_outfit("aurora"))
	outfit_bastion.pressed.connect(func(): _set_outfit("bastion"))
	class_drifter.pressed.connect(func(): _set_class("drifter"))
	class_vanguard.pressed.connect(func(): _set_class("vanguard"))
	class_nimble.pressed.connect(func(): _set_class("nimble"))
	daily_button.pressed.connect(_on_daily_pressed)
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		# Both handlers take no required args (defaults handle the case),
		# and `upgrades_changed` is a no-arg signal — bind/unbind isn't
		# needed and was triggering Callable errors at connect time.
		gs.connect("runes_changed", _refresh_runes)
		gs.connect("upgrades_changed", _refresh_runes)
		gs.connect("upgrades_changed", _apply_unlock_gates)
		_refresh_runes(gs.runes)
		_refresh_outfits()
		_refresh_classes()
		_refresh_daily_button()
		_refresh_streak_medals()
		# Refresh medals whenever a fresh PR fires while sitting on the menu
		# (rare, but cheap to wire — covers the cron-tick loop scenario).
		if gs.has_signal("best_boss_streak_changed"):
			gs.connect("best_boss_streak_changed", func(_n): _refresh_streak_medals())
		if gs.has_signal("class_changed"):
			gs.connect("class_changed", func(_id): _refresh_classes())
	# Snapshot every level button's original text BEFORE we start mutating it
	# with tier badges + lock suffix. This makes _apply_unlock_gates fully
	# idempotent regardless of the order things get rebuilt in.
	for path in _all_level_buttons().keys():
		var b: Button = _all_level_buttons()[path]
		if b != null:
			_button_base_text[path] = b.text
	_apply_unlock_gates()
	start_btn.grab_focus()

# Map every level button to its scene path so the tier-badge sweep can run
# uniformly across all 26 entries instead of picking a few out by hand.
func _all_level_buttons() -> Dictionary:
	return {
		"res://scenes/Main.tscn":          start_btn,
		"res://scenes/Causeway.tscn":      causeway_btn,
		"res://scenes/Citadel.tscn":       citadel_btn,
		"res://scenes/Sanctum.tscn":       sanctum_btn,
		"res://scenes/Cathedral.tscn":     cathedral_btn,
		"res://scenes/Garden.tscn":        garden_btn,
		"res://scenes/Crypt.tscn":         crypt_btn,
		"res://scenes/Trials.tscn":        trials_btn,
		"res://scenes/Spire.tscn":         spire_btn,
		"res://scenes/Abyss.tscn":         abyss_btn,
		"res://scenes/Tide.tscn":          tide_btn,
		"res://scenes/Maze.tscn":          maze_btn,
		"res://scenes/GardenTrials.tscn":  garden_trials_btn,
		"res://scenes/Foundry.tscn":       foundry_btn,
		"res://scenes/LiftSpiral.tscn":    lift_spiral_btn,
		"res://scenes/CrystalGarden.tscn": crystal_garden_btn,
		"res://scenes/Aerie.tscn":         aerie_btn,
		"res://scenes/Forge.tscn":         forge_btn,
		"res://scenes/VerdantTrial.tscn":  verdant_btn,
		"res://scenes/Vault.tscn":         vault_btn,
		"res://scenes/Steppe.tscn":        steppe_btn,
		"res://scenes/Glasshouse.tscn":    glasshouse_btn,
		"res://scenes/Conduit.tscn":       conduit_btn,
		"res://scenes/Reliquary.tscn":     reliquary_btn,
		"res://scenes/Cinder.tscn":        cinder_btn,
		"res://scenes/Glacier.tscn":       glacier_btn,
		"res://scenes/Tempest.tscn":       tempest_btn,
		"res://scenes/Atrium.tscn":        atrium_btn,
		"res://scenes/Drowned.tscn":       drowned_btn,
		"res://scenes/Inversion.tscn":     inversion_btn,
		"res://scenes/Hatchery.tscn":      hatchery_btn,
		"res://scenes/Marsh.tscn":         marsh_btn,
		"res://scenes/Aerial.tscn":        aerial_btn,
		"res://scenes/Hollow.tscn":        hollow_btn,
		"res://scenes/Sanctuary.tscn":     sanctuary_btn,
		"res://scenes/Mirage.tscn":        mirage_btn,
		"res://scenes/Echo.tscn":          echo_btn,
		"res://scenes/Vortex.tscn":        vortex_btn,
		"res://scenes/Crucible.tscn":      crucible_btn,
		"res://scenes/Crown.tscn":         crown_btn,
		"res://scenes/Caldera.tscn":       caldera_btn,
		"res://scenes/Procession.tscn":    procession_btn,
		"res://scenes/VaultOfFaces.tscn":  vof_btn,
		"res://scenes/LastRefrain.tscn":   refrain_btn,
		"res://scenes/Apex.tscn":          apex_btn,
		"res://scenes/Antechamber.tscn":   antechamber_btn,
		"res://scenes/Loom.tscn":          loom_btn,
		"res://scenes/Tessera.tscn":       tessera_btn,
		"res://scenes/Apotheosis.tscn":    apotheosis_btn,
		"res://scenes/Threshold.tscn":     threshold_btn,
	}

# ARENA_MODS labels look like "Bastion · novice" — we want just the tier word
# for the small badge (in lowercase). Returns "" if the scene isn't tiered.
func _tier_word(scene_path: String) -> String:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return ""
	var mods: Dictionary = gs.ARENA_MODS.get(scene_path, {})
	var label: String = String(mods.get("label", ""))
	if not "·" in label:
		return ""
	return label.split("·")[1].strip_edges()

# Tier → small color tint (multiplicative on the button's white modulate).
func _tier_color(tier: String) -> Color:
	match tier:
		"novice":   return Color(0.65, 0.95, 0.65)
		"standard": return Color(0.85, 0.85, 0.85)
		"veteran":  return Color(0.95, 0.85, 0.55)
		"expert":   return Color(1.05, 0.55, 0.40)
		"ultimate": return Color(1.20, 0.45, 0.85)
	return Color(0.85, 0.85, 0.85)

func _apply_unlock_gates() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var per_scene := {
		"res://scenes/Sanctum.tscn":   sanctum_btn,
		"res://scenes/Cathedral.tscn": cathedral_btn,
		"res://scenes/Spire.tscn":     spire_btn,
		"res://scenes/Abyss.tscn":     abyss_btn,
	}
	# Track which buttons need a "locked" lockout (single-prereq) so we can
	# rebuild ALL labels at the end with tier badges in one consistent pass.
	var lock_reason: Dictionary = {}  # scene_path → "clear X" string, or absent
	for scene_path in UNLOCK_REQUIREMENTS.keys():
		var req: String = UNLOCK_REQUIREMENTS[scene_path]
		if not gs.is_arena_cleared(req):
			lock_reason[scene_path] = "clear " + req.get_file().get_basename()
	# Threshold: all 4 boss arenas required.
	var missing: Array[String] = []
	for r in THRESHOLD_REQUIREMENTS:
		if not gs.is_arena_cleared(r):
			missing.append(r.get_file().get_basename())
	var threshold_unlocked: bool = missing.is_empty()
	if not threshold_unlocked:
		lock_reason["res://scenes/Threshold.tscn"] = "clear " + ", ".join(missing)
	# Apply lock + tier badge + tint to every level button uniformly.
	for path in _all_level_buttons().keys():
		var b: Button = _all_level_buttons()[path]
		if b == null:
			continue
		var base: String = String(_button_base_text.get(path, b.text))
		var tier: String = _tier_word(path)
		var badge: String = "  «%s»" % tier if tier != "" else ""
		var locked: bool = lock_reason.has(path)
		var suffix: String = "  ·  locked (%s)" % lock_reason[path] if locked else ""
		b.text = base + badge + suffix
		b.disabled = locked
		if locked:
			b.modulate = Color(0.55, 0.55, 0.62)
		elif path == "res://scenes/Threshold.tscn":
			b.modulate = Color(1.30, 0.62, 1.05)  # ultimate-tier glow
		else:
			b.modulate = _tier_color(tier)
	# All-bosses unlock toast — fires once per save the moment Threshold opens.
	if threshold_unlocked and not gs.cleared_arenas.has("__threshold_unlocked"):
		gs.cleared_arenas["__threshold_unlocked"] = true
		gs.save_now()
		gs.notify("THRESHOLD UNSEALED · all four wardens fall silent", Color(1.4, 0.78, 0.32))

func _go(scene_path: String) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().change_scene_to_file(scene_path)

func _refresh_runes(_n: int = 0) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	runes_header.text = "✦  RUNES  %d   ·   HP +%d   DMG +%d   STA +%d" % [
		gs.runes,
		gs.hp_level * gs.HP_PER_LEVEL,
		gs.dmg_level * gs.DMG_PER_LEVEL,
		int(gs.sta_level * gs.STA_PER_LEVEL),
	]

func _set_outfit(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.set_outfit(id)
	_refresh_outfits()

func _refresh_outfits() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	# Highlight the selected outfit by tinting the others' modulate down.
	# Locked outfits get a darker grey tint AND a "(locked)" suffix on their
	# button text so the player knows what's gated.
	var dim := Color(0.55, 0.55, 0.62, 1.0)
	var locked := Color(0.32, 0.32, 0.38, 1.0)
	var lit := Color(1.0, 0.85, 0.4, 1.0)
	for d in [
		{"id": "default",  "btn": outfit_default,  "base": "Default"},
		{"id": "crimson",  "btn": outfit_crimson,  "base": "Crimson"},
		{"id": "frost",    "btn": outfit_frost,    "base": "Frost"},
		{"id": "eclipse",  "btn": outfit_eclipse,  "base": "Eclipse"},
		{"id": "aurora",   "btn": outfit_aurora,   "base": "Aurora"},
		{"id": "bastion",  "btn": outfit_bastion,  "base": "Bastion"},
	]:
		var b: Button = d["btn"]
		var unlocked: bool = gs.is_outfit_unlocked(String(d["id"]))
		if unlocked:
			b.text = String(d["base"])
			b.modulate = lit if gs.outfit_id == String(d["id"]) else dim
		else:
			b.text = "%s  (locked · %s)" % [d["base"], gs.outfit_lock_hint(String(d["id"]))]
			b.modulate = locked

func _refresh_streak_medals() -> void:
	# Two PRs side by side: lifetime boss-kill streak + lifetime daily streak.
	# Hidden when both are 0 so a fresh save doesn't show empty medals.
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var parts: Array[String] = []
	if gs.best_boss_streak > 0:
		parts.append("BOSS STREAK PR · x%d" % gs.best_boss_streak)
	if gs.daily_streak > 0:
		parts.append("DAILY STREAK · %d days" % gs.daily_streak)
	streak_medals.text = "  ·  ".join(parts) if not parts.is_empty() else ""

func _on_daily_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.daily_active = true
	_go(gs.daily_arena_path())

func _refresh_daily_button() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var arena_name: String = gs.daily_arena_path().get_file().get_basename()
	var mod_label: String = String(gs.daily_modifier().get("label", ""))
	var done: String = "  ·  ✓ done" if gs.is_daily_completed_today() else ""
	var streak: String = "  ·  streak %d" % gs.daily_streak if gs.daily_streak > 0 else ""
	daily_button.text = "DAILY  ·  %s  ·  %s%s%s" % [arena_name, mod_label, done, streak]
	if gs.is_daily_completed_today():
		daily_button.modulate = Color(0.55, 1.0, 0.62, 1)

func _set_class(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_class(id)

func _refresh_classes() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var dim := Color(0.55, 0.55, 0.62, 1.0)
	var lit := Color(0.65, 0.95, 1.0, 1.0)
	class_drifter.modulate  = lit if gs.class_id == "drifter"  else dim
	class_vanguard.modulate = lit if gs.class_id == "vanguard" else dim
	class_nimble.modulate   = lit if gs.class_id == "nimble"   else dim
	class_description.text = String(gs.CLASSES.get(gs.class_id, gs.CLASSES["drifter"]).get("description", ""))

func _reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		reset_btn.text = "Confirm Reset?"
		reset_btn.modulate = Color(1, 0.45, 0.4)
		# Auto-disarm after 3 seconds.
		var t := create_tween()
		t.tween_interval(3.0)
		t.tween_callback(_disarm_reset)
		return
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.reset_progress()
	_refresh_runes()
	_refresh_outfits()
	_disarm_reset()

func _disarm_reset() -> void:
	_reset_armed = false
	reset_btn.text = "Reset Progress"
	reset_btn.modulate = Color(1, 1, 1)
