extends CanvasLayer

# Esc-toggled pause overlay. Owns the pause state — camera_rig is told to
# stop fighting for the mouse when this is up.

@onready var root: Control = $Root
@onready var resume_btn: Button = $Root/Panel/Buttons/Resume
@onready var restart_btn: Button = $Root/Panel/Buttons/Restart
@onready var quit_btn: Button = $Root/Panel/Buttons/Quit

var _was_captured: bool = true

func _ready() -> void:
	# CanvasLayer has its own process mode. Setting it to ALWAYS lets the
	# menu still receive _input + process when get_tree().paused = true.
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false
	resume_btn.pressed.connect(_resume)
	restart_btn.pressed.connect(_restart)
	quit_btn.pressed.connect(_quit)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		# Swallow the event so other handlers (camera_rig) don't also act.
		get_viewport().set_input_as_handled()
		if get_tree().paused:
			_resume()
		else:
			_pause()

func _pause() -> void:
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	get_tree().paused = true
	root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume_btn.grab_focus()

func _resume() -> void:
	get_tree().paused = false
	root.visible = false
	if _was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _restart() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().reload_current_scene()

func _quit() -> void:
	get_tree().quit()
