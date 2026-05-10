extends Area3D
class_name WindZone

# Sustained directional push applied to any overlapping player. The player
# accumulates `external_velocity` per physics frame (zeroed each tick by
# player_controller) and adds it to its own velocity before move_and_slide.

@export var direction: Vector3 = Vector3(1, 0, 0)
@export var strength: float = 4.0    # m/s steady push at the body's center

@onready var visualizer: MeshInstance3D = get_node_or_null("Visualizer")

func _physics_process(_delta: float) -> void:
	if direction.length() < 0.001:
		return
	var d: Vector3 = direction.normalized()
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and "external_velocity" in body:
			body.external_velocity += d * strength
