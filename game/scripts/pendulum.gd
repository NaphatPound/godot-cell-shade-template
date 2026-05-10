extends AnimatableBody3D
class_name Pendulum

# Wrecking-ball pendulum: an arm + ball that swings around a high pivot.
# The whole rigid pivots about the world `pivot` point with a sin-driven
# angle so motion feels physical (slow at the apex, fast at the bottom).
# Player gets shoved + damaged on contact via a Hurt Area3D set up in the
# scene (collision_mask = player layer = bit 2).

@export var pivot: Vector3 = Vector3(0, 8, 0)
@export var amplitude_deg: float = 60.0  # half the full sweep
@export var period: float = 2.6
@export var phase: float = 0.0
@export var damage: int = 18
@export var shove_strength: float = 12.0

var _t: float = 0.0
@onready var hurt_area: Area3D = $HurtArea

func _ready() -> void:
	sync_to_physics = true
	_t = phase
	_apply_pose()
	if hurt_area != null:
		hurt_area.body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	_t += delta
	_apply_pose()

func _apply_pose() -> void:
	# Sin-driven angle around z so the ball traces a planar arc through
	# +x / -x. The body's origin is the BALL center; we rotate about pivot
	# by re-deriving position from (pivot, angle, radius).
	var ang: float = sin((_t / period) * TAU) * deg_to_rad(amplitude_deg)
	var radius: float = pivot.y  # ball hangs `pivot.y` below the pivot at rest
	# Use pivot - up_offset so a 0 angle puts the ball directly under pivot.
	position = Vector3(pivot.x + sin(ang) * radius, pivot.y - cos(ang) * radius, pivot.z)
	rotation = Vector3(0, 0, ang)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if body.has_method("take_damage"):
		body.take_damage(damage, global_position)
	# Push the player away from the pivot along world-x in the ball's current
	# direction of travel so the hit shoves them, not pulls them in.
	if "external_velocity" in body:
		var dir_x: float = sign((position.x - pivot.x))
		if dir_x == 0.0:
			dir_x = 1.0
		body.external_velocity += Vector3(dir_x * shove_strength, 4.0, 0.0)
	HitSpark.spawn(body.global_position + Vector3(0, 1.0, 0), get_tree().current_scene, Color(1.45, 0.30, 0.30))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("heavy_hit", 0.05, -1.0)
