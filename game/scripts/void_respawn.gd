extends Area3D
class_name VoidRespawn

# Wide kill-floor under platforming arenas. When the player falls in, teleport
# back to the configured spawn marker (and optionally chip damage so falling
# isn't free).

@export_node_path("Marker3D") var respawn_marker_path: NodePath
@export var fall_damage: int = 12

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	var marker: Marker3D = get_node_or_null(respawn_marker_path) as Marker3D
	if marker == null:
		return
	body.global_position = marker.global_position
	body.velocity = Vector3.ZERO
	if fall_damage > 0 and body.has_method("take_damage"):
		body.take_damage(fall_damage)
