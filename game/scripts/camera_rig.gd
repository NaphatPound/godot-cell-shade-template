extends Node3D

# Third-person orbit camera. Pitch/yaw via mouse; player movement is
# camera-relative (player_controller reads camera_rig.basis).
# Also exposes shake() — a noise-based per-frame offset on the inner Camera3D.

const MOUSE_SENS := 0.0024
const PITCH_MIN := -1.0  # ~ -57°
const PITCH_MAX := 0.6   # ~ +34°
const LOCK_LERP := 6.0
const STICK_SENS := 2.6     # rad/s at full deflection
const STICK_DEAD := 0.18    # ignore tiny deflection (drift)

var _yaw: float = 0.0
var _pitch: float = -0.15
var _player: Node3D = null
var _lock: Node = null

# Camera shake — magnitude in metres, decays exponentially. The shake is
# applied as a translation on the Camera3D node (NOT the rig) so it doesn't
# affect player input mapping.
var _shake_amp: float = 0.0
var _shake_decay: float = 6.0
var _shake_seed: float = 0.0

@onready var _cam: Camera3D = $Camera3D
var _cam_rest_pos: Vector3

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_player = get_parent()
	_lock = get_parent().get_node_or_null("LockOn")
	rotation = Vector3(_pitch, _yaw, 0.0)
	_cam_rest_pos = _cam.position

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = MOUSE_SENS
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			sens *= gs.mouse_sens_mult
		_yaw -= event.relative.x * sens
		_pitch = clamp(_pitch - event.relative.y * sens, PITCH_MIN, PITCH_MAX)

func _process(delta: float) -> void:
	if not get_tree().paused:
		# Right-stick polling for camera look. Axes 2 (X) and 3 (Y) on the
		# standard Xbox/PlayStation mapping.
		var rx: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if abs(rx) > STICK_DEAD or abs(ry) > STICK_DEAD:
			var sens: float = STICK_SENS
			var gs := get_node_or_null("/root/GameState")
			if gs != null:
				sens *= gs.mouse_sens_mult
			_yaw -= rx * sens * delta
			_pitch = clamp(_pitch - ry * sens * delta, PITCH_MIN, PITCH_MAX)
	if _lock != null and _lock.has_method("get_current_target"):
		var t: Node3D = _lock.get_current_target()
		if t != null and is_instance_valid(t) and _player != null:
			var to_t := t.global_position - _player.global_position
			to_t.y = 0.0
			if to_t.length() > 0.05:
				var target_yaw := atan2(-to_t.x, -to_t.z)
				_yaw = lerp_angle(_yaw, target_yaw, LOCK_LERP * delta)
	rotation = Vector3(_pitch, _yaw, 0.0)
	_apply_shake(delta)

func _apply_shake(delta: float) -> void:
	if _shake_amp > 0.001:
		_shake_seed += delta * 47.0
		var ox := sin(_shake_seed * 1.7) * _shake_amp
		var oy := cos(_shake_seed * 2.3 + 1.7) * _shake_amp
		_cam.position = _cam_rest_pos + Vector3(ox, oy, 0)
		_shake_amp = max(0.0, _shake_amp - _shake_decay * delta * _shake_amp)
	else:
		_shake_amp = 0.0
		_cam.position = _cam_rest_pos

func shake(amplitude: float = 0.08, decay: float = 6.0) -> void:
	# Set the new shake strength (or pick the larger if a previous shake is
	# still active so successive hits don't reset to a smaller value).
	_shake_amp = max(_shake_amp, amplitude)
	_shake_decay = decay
	_shake_seed = randf() * TAU
