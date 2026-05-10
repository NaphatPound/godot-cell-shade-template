extends Node3D
class_name FloodZone

# Periodically rising/falling water. A horizontal water plane (visual)
# animates between `low_y` and `high_y`. A child Area3D sized to cover
# everything below the plane damages the player at TICK_RATE if their
# y-position is below the current water level.
#
# Use a single FloodZone per arena, sized to the floor footprint via the
# Area3D's BoxShape3D in the scene.

@export var low_y: float = -0.4
@export var high_y: float = 1.6
@export var period: float = 8.0
@export var damage: int = 8
@export var phase: float = 0.0
const TICK_RATE: float = 0.6

@onready var plane: MeshInstance3D = $Plane
@onready var area: Area3D = $Area

var _t: float = 0.0
var _tick_acc: float = 0.0
var _player_inside: Node = null

func _ready() -> void:
	_t = phase
	if area != null:
		area.body_entered.connect(_on_in)
		area.body_exited.connect(_on_out)
	_apply_pose()

func _process(delta: float) -> void:
	_t += delta
	_apply_pose()
	if _player_inside == null or plane == null:
		return
	# Damage tick only while the player's y is BELOW the current plane y.
	# This means even a tall player on a raised pad inside the area is safe
	# until the water rises past their feet.
	if _player_inside.global_position.y < plane.global_position.y - 0.2:
		_tick_acc += delta
		if _tick_acc >= TICK_RATE:
			_tick_acc -= TICK_RATE
			if _player_inside.has_method("take_damage"):
				_player_inside.take_damage(damage, plane.global_position)

func _apply_pose() -> void:
	if plane == null:
		return
	# Smooth ease via cosine — slow at the apex, fast crossing the middle.
	var k: float = (1.0 - cos((_t / period) * TAU)) * 0.5  # 0..1
	plane.global_position.y = lerp(low_y, high_y, k)

func _on_in(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = body
		_tick_acc = 0.0

func _on_out(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
