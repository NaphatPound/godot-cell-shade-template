extends CanvasLayer

# Lists every arena with three status checks: cleared, flawless (took no
# damage on a clear), speedrun (cleared under target time). Reads everything
# from GameState. Read-only — no buttons to spend or reset, just info.

@onready var list: VBoxContainer = $Root/Panel/V/Scroll/List
@onready var done_btn: Button = $Root/Panel/V/Buttons/Done

const ARENAS := [
	{ "name": "Bastion",          "path": "res://scenes/Main.tscn",          "enemies": "Zombiegirl, Yaku, Survivor, Pumpkinhulk" },
	{ "name": "Causeway",         "path": "res://scenes/Causeway.tscn",      "enemies": "Yaku, Survivor" },
	{ "name": "Crypt",            "path": "res://scenes/Crypt.tscn",         "enemies": "Skeletonzombie, Parasite" },
	{ "name": "Cathedral",        "path": "res://scenes/Cathedral.tscn",     "enemies": "Zombiegirl, Yaku, Survivor + Warzombie BOSS" },
	{ "name": "Citadel",          "path": "res://scenes/Citadel.tscn",       "enemies": "Warzombie, Survivor, Pumpkinhulk" },
	{ "name": "Sanctum",          "path": "res://scenes/Sanctum.tscn",       "enemies": "Pumpkinhulk BOSS" },
	{ "name": "Garden",           "path": "res://scenes/Garden.tscn",        "enemies": "Zombiegirl, Yaku, Survivor, Warzombie + Skeletonzombie BOSS" },
	{ "name": "Bridge of Trials", "path": "res://scenes/Trials.tscn",        "enemies": "Yaku, Skeletonzombie" },
	{ "name": "Spire",            "path": "res://scenes/Spire.tscn",         "enemies": "Yaku, Survivor" },
	{ "name": "Abyss",            "path": "res://scenes/Abyss.tscn",         "enemies": "ENDLESS · Zombiegirl → Yaku → Warzombie → Pumpkinhulk BOSS" },
	{ "name": "Tide",             "path": "res://scenes/Tide.tscn",          "enemies": "Yaku, Survivor" },
	{ "name": "Maze",             "path": "res://scenes/Maze.tscn",          "enemies": "Skeletonzombie, Parasite" },
	{ "name": "Garden of Trials", "path": "res://scenes/GardenTrials.tscn",  "enemies": "Zombiegirl → Survivor → Warzombie + Skeletonzombie BOSS" },
	{ "name": "Foundry",          "path": "res://scenes/Foundry.tscn",       "enemies": "Skeletonzombie TURRETS, Warzombie" },
	{ "name": "Lift Spiral",      "path": "res://scenes/LiftSpiral.tscn",    "enemies": "Yaku" },
	{ "name": "Crystal Garden",   "path": "res://scenes/CrystalGarden.tscn", "enemies": "Yaku, Survivor + breakable crystals" },
	{ "name": "Aerie",            "path": "res://scenes/Aerie.tscn",         "enemies": "Skeletonzombie TURRETS, Yaku" },
	{ "name": "Forge",            "path": "res://scenes/Forge.tscn",         "enemies": "Warzombie, Yaku + hazard tiles" },
	{ "name": "Verdant Trial",    "path": "res://scenes/VerdantTrial.tscn",  "enemies": "Yaku, Warzombie" },
	{ "name": "Vault",            "path": "res://scenes/Vault.tscn",         "enemies": "Pumpkinhulk MINI-BOSS (1v1)" },
	{ "name": "Steppe",           "path": "res://scenes/Steppe.tscn",        "enemies": "Yaku x6, Zombiegirl x2 (open horde)" },
	{ "name": "Glasshouse",       "path": "res://scenes/Glasshouse.tscn",    "enemies": "Yaku + breakable floor tiles" },
	{ "name": "Conduit",          "path": "res://scenes/Conduit.tscn",       "enemies": "Yaku, Survivor + crosswind zones" },
	{ "name": "Reliquary",        "path": "res://scenes/Reliquary.tscn",     "enemies": "PACIFIST guards (knockback only, no damage)" },
	{ "name": "Cinder",           "path": "res://scenes/Cinder.tscn",        "enemies": "Warzombie (mid-boss) + Yaku x4 across hazard channels (Y arms)" },
	{ "name": "Glacier",          "path": "res://scenes/Glacier.tscn",       "enemies": "Yaku x4 + Skeletonzombie x2 (ranged) on a low-friction ice floor" },
	{ "name": "Tempest",          "path": "res://scenes/Tempest.tscn",       "enemies": "Yaku x3 + LOBBER x2 (telegraphed AOE) under a storm (cyan bolts)" },
	{ "name": "Atrium",           "path": "res://scenes/Atrium.tscn",        "enemies": "Yaku x3 between 3 swinging wrecking-ball pendulums (timed crossings)" },
	{ "name": "Drowned",          "path": "res://scenes/Drowned.tscn",       "enemies": "FIRE-TRAIL BOSS Warzombie + 2 Skeletonzombie (ranged) on a flooding arena" },
	{ "name": "Inversion",        "path": "res://scenes/Inversion.tscn",     "enemies": "Yaku x3 (floor) + Skeletonzombie x2 (ceiling pillars) under cycling gravity" },
	{ "name": "Hatchery",         "path": "res://scenes/Hatchery.tscn",      "enemies": "SPLITTER x6 (Pumpkinhulk) → spawn 12 small zombies on death" },
	{ "name": "Marsh",            "path": "res://scenes/Marsh.tscn",         "enemies": "SPLITTER x3 + Yaku x2 across slip patches and chip-water pool" },
	{ "name": "Aerial",           "path": "res://scenes/Aerial.tscn",        "enemies": "Yaku x4 on stair-stacked platforms + 1 Skeletonzombie ground (slam playground)" },
	{ "name": "Hollow",           "path": "res://scenes/Hollow.tscn",        "enemies": "FROST-TRAIL BOSS Pumpkinhulk + Yaku x2 across 2 ice slip patches" },
	{ "name": "Sanctuary",        "path": "res://scenes/Sanctuary.tscn",     "enemies": "Yaku x3 light + 3 RELIC SHRINES (random buff) + 4 heal patches" },
	{ "name": "Mirage",           "path": "res://scenes/Mirage.tscn",        "enemies": "MIRROR x4 (only heavy/charged/slam damages) + Yaku x2 + center shrine" },
	{ "name": "Echo",             "path": "res://scenes/Echo.tscn",          "enemies": "MIRROR x2 + LOBBER x2 + SPLITTER x2 (every threat type at once)" },
	{ "name": "Vortex",           "path": "res://scenes/Vortex.tscn",        "enemies": "Yaku x4 under STORM strikes + 2.5s antigrav cycles (vertical chaos)" },
	{ "name": "Crucible",         "path": "res://scenes/Crucible.tscn",      "enemies": "Yaku + Warzombie + Survivor + MIRROR + LOBBER + SPLITTER (one of each)" },
	{ "name": "Crown",            "path": "res://scenes/Crown.tscn",         "enemies": "FIRE-TRAIL + FROST-TRAIL + STANDARD BOSS Pumpkinhulk (3 simultaneous)" },
	{ "name": "Caldera",          "path": "res://scenes/Caldera.tscn",       "enemies": "Warzombie x2 + Skeletonzombie x2 around lava core + 4 ice slip patches" },
	{ "name": "Procession",       "path": "res://scenes/Procession.tscn",    "enemies": "Yaku x3 corridor + LOBBER x2 east walkway + Skeleton x2 west walkway" },
	{ "name": "Vault of Faces",   "path": "res://scenes/VaultOfFaces.tscn",  "enemies": "MIRROR x6 in metallic-panel hall + center shrine + 2 heal patches" },
	{ "name": "Last Refrain",     "path": "res://scenes/LastRefrain.tscn",   "enemies": "FIRE-TRAIL + FROST-TRAIL bosses + 3 SPLITTER (with central branch)" },
	{ "name": "Apex",             "path": "res://scenes/Apex.tscn",          "enemies": "ULTIMATE Pumpkinhulk BOSS HP 800 in tight 28m disc + storm + 1.8s antigrav" },
	{ "name": "Antechamber",      "path": "res://scenes/Antechamber.tscn",   "enemies": "Yaku x4 around dais + RelicShrine + ShrineRefresher (recovery hub)" },
	{ "name": "Loom",             "path": "res://scenes/Loom.tscn",          "enemies": "SPLITTER x3 + LOBBER x1 + STORM strikes in tight 25m disc with 4 pillars" },
	{ "name": "Tessera",          "path": "res://scenes/Tessera.tscn",       "enemies": "Yaku x2 + Skeleton sniper x2 across 3x3 hazard tile grid + 2 safe lanes" },
	{ "name": "Apotheosis",       "path": "res://scenes/Apotheosis.tscn",    "enemies": "ULTIMATE Boss (HP 720) + 4 PERFECT MIRROR (heavy/full-charge only) + central shrine" },
	{ "name": "Threshold",        "path": "res://scenes/Threshold.tscn",     "enemies": "FINAL Pumpkinhulk BOSS (HP 600 / DMG 40 — gated by all 4 wardens)" },
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	done_btn.pressed.connect(close)

func open() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild()
	done_btn.grab_focus()

func close() -> void:
	visible = false
	get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

func _fmt_thousands(n: int) -> String:
	# 12345 → "12,345". Pure-Godot, no locale needed.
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

func _rebuild() -> void:
	for c in list.get_children():
		c.queue_free()
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	# Lifetime stats header — at-a-glance "this is everything you've ever done"
	# row. Comma-formatted runes so big numbers stay readable.
	var stats := Label.new()
	stats.text = "lifetime:   %s runes  ·  %d kills  ·  %d boss kills  ·  %d deaths" % [
		_fmt_thousands(gs.lifetime_runes),
		gs.lifetime_kills,
		gs.lifetime_boss_kills,
		gs.lifetime_deaths,
	]
	stats.modulate = Color(1.20, 0.95, 0.45)
	stats.add_theme_font_size_override("font_size", 14)
	list.add_child(stats)
	# Boss telegraph legend so the player can study the warning shapes.
	var legend := Label.new()
	legend.text = "telegraph legend:   SLAM red disc  ·  SWEEP amber slab  ·  CHARGE red stripe  ·  SUMMON teal ring"
	legend.modulate = Color(0.85, 0.78, 0.55)
	legend.add_theme_font_size_override("font_size", 13)
	list.add_child(legend)
	var crystal_legend := Label.new()
	crystal_legend.text = "crystal legend:   GOLD AOE damage (chips player)  ·  GREEN heal nearby  ·  VIOLET friendly bigger AOE"
	crystal_legend.modulate = Color(0.85, 0.78, 0.55)
	crystal_legend.add_theme_font_size_override("font_size", 13)
	list.add_child(crystal_legend)
	var gap := Label.new()
	gap.text = ""
	list.add_child(gap)
	for arena in ARENAS:
		var path: String = arena["path"]
		var cleared: bool = gs.is_arena_cleared(path)
		var ach: Dictionary = gs.arena_achievements.get(path, {})
		var flawless: bool = bool(ach.get("flawless", false))
		var speedrun: bool = bool(ach.get("speedrun", false))
		var time_str := ""
		if gs.best_times.has(path):
			time_str = gs._format_time(float(gs.best_times[path]))
		var target_str := ""
		var target: float = float(gs.SPEEDRUN_TARGETS.get(path, 0.0))
		if target > 0.0:
			target_str = " (target %s)" % gs._format_time(target)
		var row := Label.new()
		var glyph_cleared: String = "✓" if cleared else "·"
		var glyph_flawless: String = "✓" if flawless else "·"
		var glyph_speed: String = "✓" if speedrun else "·"
		row.text = "%s %-22s   cleared %s   flawless %s   speedrun %s   best %s%s" % [
			glyph_cleared if cleared else "·",
			arena["name"],
			glyph_cleared, glyph_flawless, glyph_speed,
			time_str if time_str != "" else "—",
			target_str,
		]
		row.modulate = Color(0.95, 0.95, 1.0) if cleared else Color(0.55, 0.55, 0.62)
		list.add_child(row)
		# Enemy roster line — always shown so the player can pre-read the threats.
		var enemies: String = String(arena.get("enemies", ""))
		if enemies != "":
			var en_row := Label.new()
			en_row.text = "        enemies: %s" % enemies
			en_row.modulate = Color(0.85, 0.78, 0.65)
			en_row.add_theme_font_size_override("font_size", 12)
			list.add_child(en_row)
		# Per-class clear badges — small line listing which player classes
		# have cleared this arena. "·" for not-yet, "✓" for cleared.
		# A gold "🏵 ALL-CLASS" suffix appears once every class has cleared it.
		if cleared:
			var classes_done: Array = gs.classes_cleared_for(path)
			var badge_drift: String = "✓" if classes_done.has("drifter") else "·"
			var badge_van: String = "✓" if classes_done.has("vanguard") else "·"
			var badge_nimble: String = "✓" if classes_done.has("nimble") else "·"
			var all_done: bool = gs.is_all_classes_cleared(path)
			var medal: String = "    🏵 ALL-CLASS" if all_done else ""
			var cl_row := Label.new()
			cl_row.text = "        classes:  drifter %s   vanguard %s   nimble %s%s" % [badge_drift, badge_van, badge_nimble, medal]
			cl_row.modulate = Color(1.20, 0.95, 0.45) if all_done else Color(0.85, 0.85, 1.10)
			cl_row.add_theme_font_size_override("font_size", 12)
			list.add_child(cl_row)
		# Endless top-5 board line, only for arenas that have one (Abyss).
		var ends: Array = gs.endless_boards.get(path, [])
		if ends.size() > 0:
			var ent: Array[String] = []
			for i in min(5, ends.size()):
				ent.append("R%d" % int(ends[i]))
			var er := Label.new()
			er.text = "        endless top: %s" % "  ".join(ent)
			er.modulate = Color(1.20, 0.78, 0.45)
			er.add_theme_font_size_override("font_size", 13)
			list.add_child(er)
		# Top-5 leaderboard line — split per difficulty since iter 30. Older
		# saves stored a flat Array; migrate on display by treating it as
		# the "standard" board.
		var raw = gs.leaderboards.get(path, {})
		var per_diff: Dictionary = {}
		if raw is Dictionary:
			per_diff = raw
		elif raw is Array and (raw as Array).size() > 0:
			per_diff = { "standard": raw }
		# Show one row per difficulty that has any entries, in canonical order.
		for diff_id in ["easy", "standard", "cruel"]:
			var board: Array = per_diff.get(diff_id, [])
			if board.size() == 0:
				continue
			var entries: Array[String] = []
			for i in min(5, board.size()):
				entries.append("%d. %s" % [i + 1, gs._format_time(float(board[i]))])
			var lb_row := Label.new()
			var diff_label: String = String(gs.DIFFICULTIES.get(diff_id, {}).get("label", diff_id))
			lb_row.text = "        %s: %s" % [diff_label, "   ".join(entries)]
			# Slight color tint per difficulty so they're distinguishable at a glance.
			match diff_id:
				"easy":     lb_row.modulate = Color(0.65, 1.05, 0.65)
				"standard": lb_row.modulate = Color(0.65, 0.85, 1.0)
				"cruel":    lb_row.modulate = Color(1.20, 0.55, 0.45)
			lb_row.add_theme_font_size_override("font_size", 13)
			list.add_child(lb_row)
