extends StaticBody3D
class_name ShrineRefresher

# Pay-to-refresh interactable. Player walks into the InteractArea, presses E.
# If they have at least SHRINE_REFRESH_COST runes AND there's at least one
# consumed shrine in this arena, deducts the runes and wipes the consumed
# list so all shrines re-spawn their glow + accept input again.
#
# Drop one in any arena that has RelicShrines you want to be refreshable.

signal interact_prompt_shown()
signal interact_prompt_hidden()
signal refreshed()

@onready var interact_area: Area3D = $InteractArea
@onready var glow_mesh: MeshInstance3D = $GlowMesh
@onready var stone_light: OmniLight3D = $StoneLight if has_node("StoneLight") else null

var _player_inside: Node = null

func _ready() -> void:
	add_to_group("shrine_refresher")
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)

func _process(_delta: float) -> void:
	if _player_inside == null:
		return
	if Input.is_action_just_pressed("interact"):
		_try_refresh()

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = body
		emit_signal("interact_prompt_shown")

func _on_body_exited(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
		emit_signal("interact_prompt_hidden")

func _try_refresh() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var sp: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	if sp == "":
		return
	if gs.refresh_shrines(sp):
		# Re-wake every shrine in the scene that was consumed-visual. Easiest
		# is to defer a scene reload, but that loses player progress this run.
		# Instead, walk the live shrine tree and reset their visuals if their
		# path is no longer in the consumed list.
		for s in get_tree().get_nodes_in_group("relic_shrine"):
			if "_spent" in s and bool(s._spent):
				if not gs.is_shrine_consumed(sp, String(s.get_path())):
					_revive_shrine(s)
		HitSpark.spawn(global_position + Vector3(0, 1.6, 0), get_tree().current_scene, Color(0.85, 0.65, 1.30))
		emit_signal("refreshed")
	else:
		gs.notify("REFRESH · need %d runes" % gs.SHRINE_REFRESH_COST, Color(1.45, 0.30, 1.40))

func _revive_shrine(s: Node) -> void:
	# Snap the shrine back to "ready" — clear _spent, restore glow modulate
	# and light. Mirror the inverse of `_mark_spent_visual` from RelicShrine.
	s._spent = false
	if "glow_mesh" in s and s.glow_mesh != null:
		s.glow_mesh.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if "stone_light" in s and s.stone_light != null:
		s.stone_light.light_energy = 1.8
