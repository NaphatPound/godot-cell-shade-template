extends CanvasLayer

# Activates when the local player emits `died`. Pauses the tree, captures
# the mouse to VISIBLE, offers Restart Arena / Main Menu.

@onready var root: Control = $Root
@onready var restart_btn: Button = $Root/Panel/Buttons/Restart
@onready var menu_btn: Button = $Root/Panel/Buttons/Menu

var _restart_scene: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false
	restart_btn.pressed.connect(_restart)
	menu_btn.pressed.connect(_menu)
	# Hook the player by group, late-bind so player can spawn after us.
	await get_tree().process_frame
	for p in get_tree().get_nodes_in_group("player"):
		p.connect("died", _on_player_died)

func _on_player_died() -> void:
	_restart_scene = get_tree().current_scene.scene_file_path
	# Small delay so the death anim/red flash reads before the screen pops.
	await get_tree().create_timer(0.9, false).timeout
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.visible = true
	restart_btn.grab_focus()

func _restart() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _restart_scene != "":
		get_tree().change_scene_to_file(_restart_scene)
	else:
		get_tree().reload_current_scene()

func _menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
