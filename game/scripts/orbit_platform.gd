extends AnimatableBody3D
class_name OrbitPlatform

# Orbits its starting position around a fixed pivot at constant radius +
# height. Player riding on top inherits the linear velocity (CharacterBody3D
# is carried by AnimatableBody3D).

@export var pivot: Vector3 = Vector3.ZERO
@export var radius: float = 5.0
@export var period: float = 6.0
@export var phase: float = 0.0
@export var direction: int = 1   # 1 = CCW, -1 = CW

var _t: float = 0.0
var _y: float = 0.0

func _ready() -> void:
	_y = position.y
	sync_to_physics = true
	# Snap to phase position immediately so design-time placement matches
	# what the player sees.
	_t = phase
	_apply_pose()

func _physics_process(delta: float) -> void:
	_t += delta * float(direction)
	_apply_pose()

func _apply_pose() -> void:
	var theta: float = (_t / period) * TAU
	position = Vector3(
		pivot.x + cos(theta) * radius,
		_y,
		pivot.z + sin(theta) * radius,
	)
