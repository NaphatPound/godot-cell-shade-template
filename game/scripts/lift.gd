extends AnimatableBody3D
class_name Lift

# Vertical platform that ping-pongs between its start position and start + Y.
# AnimatableBody3D is the right pick (vs StaticBody/CharacterBody) so the
# CharacterBody3D player riding on top inherits the velocity correctly.

@export var travel: float = 8.0       # vertical distance in metres
@export var period: float = 4.0       # seconds for one full up-or-down trip
@export var hold: float = 0.6         # seconds to wait at each end

var _start_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	_start_pos = position
	sync_to_physics = true
	_loop()

func _loop() -> void:
	var top: Vector3 = _start_pos + Vector3(0, travel, 0)
	var tw := create_tween().set_loops()
	tw.tween_property(self, "position", top, period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(hold)
	tw.tween_property(self, "position", _start_pos, period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(hold)
