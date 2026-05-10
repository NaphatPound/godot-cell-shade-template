extends StaticBody3D
class_name RelicShrine

# Single-use random-buff shrine. Player walks into the InteractArea, presses
# E, and rolls one of the configured rewards (default: any of the 5 relics
# OR a small rune payout). Spent shrines fade their glow and stop responding.

signal interact_prompt_shown()
signal interact_prompt_hidden()
signal consumed()

@onready var interact_area: Area3D = $InteractArea
@onready var glow_mesh: MeshInstance3D = $GlowMesh
@onready var stone_light: OmniLight3D = $StoneLight if has_node("StoneLight") else null

@export var rune_reward: int = 25
@export var single_use: bool = true

var _player_inside: Node = null
var _spent: bool = false

func _ready() -> void:
	add_to_group("relic_shrine")
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)
	# Persistence: if this shrine was consumed in a prior visit to this scene,
	# mark spent immediately so the prompt never shows + the glow stays dim.
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("is_shrine_consumed"):
		var sp: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
		var np: String = String(get_path())
		if sp != "" and gs.is_shrine_consumed(sp, np):
			_mark_spent_visual()
	# Daily FAMINE modifier disables shrines for the duration of the run.
	if gs != null and gs.daily_active and gs.has_method("daily_modifier_id") and gs.daily_modifier_id() == "famine":
		_mark_spent_visual()

func _process(_delta: float) -> void:
	if _spent or _player_inside == null:
		return
	if Input.is_action_just_pressed("interact"):
		_roll()

func _on_body_entered(body: Node) -> void:
	if _spent:
		return
	if body.is_in_group("player"):
		_player_inside = body
		emit_signal("interact_prompt_shown")

func _on_body_exited(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
		emit_signal("interact_prompt_hidden")

func _roll() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	# Weighted random roll. Catalyst is rarest (most powerful — 2x runes for
	# 5 kills); Wrath is also strong; runes is the consolation. Total = 100.
	#   wrath: 18 · sync: 18 · veil: 18 · marrow: 18 · catalyst: 8 · runes: 20
	var weights := [
		["wrath", 18], ["sync", 18], ["veil", 18],
		["marrow", 18], ["catalyst", 8], ["runes", 20],
	]
	var total: int = 0
	for w in weights:
		total += int(w[1])
	var r: int = randi() % total
	var pick: String = "runes"
	var acc: int = 0
	for w in weights:
		acc += int(w[1])
		if r < acc:
			pick = String(w[0])
			break
	match pick:
		"wrath":    gs.grant_wrath()
		"sync":     gs.grant_sync()
		"veil":     gs.grant_veil()
		"marrow":   gs.grant_marrow()
		"catalyst": gs.grant_catalyst()
		"runes":
			gs.add_runes(rune_reward)
			gs.notify("SHRINE · +%d runes" % rune_reward, Color(1.0, 0.85, 0.40))
	# Burn the shrine if single_use — cosmetic dim + light fadeout, also stops
	# the prompt from re-showing on re-entry.
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("portal", 0.04, -2.0)
	HitSpark.spawn(global_position + Vector3(0, 1.6, 0), get_tree().current_scene, Color(0.85, 0.65, 1.30))
	if single_use:
		_spent = true
		emit_signal("interact_prompt_hidden")
		var fade := create_tween().set_parallel(true)
		if glow_mesh != null:
			fade.tween_property(glow_mesh, "modulate", Color(0.30, 0.30, 0.32, 1.0), 0.6)
		if stone_light != null:
			fade.tween_property(stone_light, "light_energy", 0.0, 0.6)
		# Persist consumption so re-entering the scene keeps this shrine spent.
		if gs.has_method("mark_shrine_consumed"):
			var sp: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
			if sp != "":
				gs.mark_shrine_consumed(sp, String(get_path()))
	emit_signal("consumed")

func _mark_spent_visual() -> void:
	# Snap to spent state without playing the consumption tween — used at
	# load time when the shrine is already spent from a prior visit.
	_spent = true
	if glow_mesh != null:
		glow_mesh.modulate = Color(0.30, 0.30, 0.32, 1.0)
	if stone_light != null:
		stone_light.light_energy = 0.0
