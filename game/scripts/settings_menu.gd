extends CanvasLayer

@onready var sens_slider: HSlider = $Root/Panel/V/SensRow/Slider
@onready var sens_value: Label = $Root/Panel/V/SensRow/Value
@onready var vol_slider: HSlider = $Root/Panel/V/VolRow/Slider
@onready var vol_value: Label = $Root/Panel/V/VolRow/Value
@onready var music_toggle: CheckButton = $Root/Panel/V/MusicRow/Toggle
@onready var music_slider: HSlider = $Root/Panel/V/MusicRow/Slider
@onready var music_value: Label = $Root/Panel/V/MusicRow/Value
@onready var chime_slider: HSlider = $Root/Panel/V/ChimeRow/Slider
@onready var chime_value: Label = $Root/Panel/V/ChimeRow/Value
@onready var cb_toggle: CheckButton = $Root/Panel/V/ColorBlindRow/Toggle
@onready var diff_easy: Button = $Root/Panel/V/DifficultyRow/Easy
@onready var diff_std: Button = $Root/Panel/V/DifficultyRow/Standard
@onready var diff_cruel: Button = $Root/Panel/V/DifficultyRow/Cruel
@onready var outline_off: Button = $Root/Panel/V/OutlineRow/Off
@onready var outline_thin: Button = $Root/Panel/V/OutlineRow/Thin
@onready var outline_std: Button = $Root/Panel/V/OutlineRow/Standard
@onready var outline_bold: Button = $Root/Panel/V/OutlineRow/Bold
@onready var lighting_soft: Button = $Root/Panel/V/LightingRow/Soft
@onready var lighting_std: Button = $Root/Panel/V/LightingRow/Standard
@onready var lighting_hard: Button = $Root/Panel/V/LightingRow/Hard
@onready var preview_sphere: MeshInstance3D = $Root/Panel/V/PreviewRow/PreviewBox/SubViewport/PreviewSphere
@onready var preview_floor: MeshInstance3D = $Root/Panel/V/PreviewRow/PreviewBox/SubViewport/PreviewFloor
@onready var preview_viewport: SubViewport = $Root/Panel/V/PreviewRow/PreviewBox/SubViewport
@onready var test_sound_btn: Button = $Root/Panel/V/Buttons/TestSound
@onready var done_btn: Button = $Root/Panel/V/Buttons/Done

var _was_captured: bool = false
var _was_paused: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	sens_slider.min_value = 0.2
	sens_slider.max_value = 3.0
	sens_slider.step = 0.05
	vol_slider.min_value = -40.0
	vol_slider.max_value = 6.0
	vol_slider.step = 0.5
	sens_slider.value_changed.connect(_on_sens)
	vol_slider.value_changed.connect(_on_vol)
	music_slider.value_changed.connect(_on_music_vol)
	chime_slider.value_changed.connect(_on_chime_vol)
	music_toggle.toggled.connect(_on_music_toggle)
	cb_toggle.toggled.connect(_on_cb_toggle)
	diff_easy.pressed.connect(func(): _set_difficulty("easy"))
	diff_std.pressed.connect(func(): _set_difficulty("standard"))
	diff_cruel.pressed.connect(func(): _set_difficulty("cruel"))
	outline_off.pressed.connect(func(): _set_outline("off"))
	outline_thin.pressed.connect(func(): _set_outline("thin"))
	outline_std.pressed.connect(func(): _set_outline("standard"))
	outline_bold.pressed.connect(func(): _set_outline("bold"))
	lighting_soft.pressed.connect(func(): _set_lighting("soft"))
	lighting_std.pressed.connect(func(): _set_lighting("standard"))
	lighting_hard.pressed.connect(func(): _set_lighting("hard"))
	test_sound_btn.pressed.connect(_test_sound)
	done_btn.pressed.connect(close)
	# Cel-shade the preview meshes (sphere = main subject, floor = reads
	# shadow tone). Pale crimson palette so the player sees a clear color
	# difference vs the menu background.
	CelShadeApplier.apply(preview_sphere, {
		"shadow": Color(0.55, 0.32, 0.32, 1.0),
		"mid":    Color(0.85, 0.62, 0.55, 1.0),
		"lit":    Color(1.10, 0.95, 0.85, 1.0),
		"rim_color":   Color(1.30, 0.85, 0.55, 1.0),
		"rim_strength": 1.10,
		"outline_thickness": 0.025,
	})
	CelShadeApplier.apply(preview_floor, {
		"shadow": Color(0.18, 0.20, 0.30, 1.0),
		"mid":    Color(0.40, 0.42, 0.52, 1.0),
		"lit":    Color(0.65, 0.68, 0.78, 1.0),
		"rim_strength": 0.20,
		"outline_thickness": 0.025,
	})

func open() -> void:
	if visible:
		return
	visible = true
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_was_paused = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		sens_slider.set_value_no_signal(gs.mouse_sens_mult)
		vol_slider.set_value_no_signal(gs.master_volume_db)
		music_slider.set_value_no_signal(gs.music_volume_db)
		chime_slider.set_value_no_signal(gs.combo_chime_db)
		music_toggle.set_pressed_no_signal(gs.music_enabled)
		cb_toggle.set_pressed_no_signal(gs.colorblind_mode)
		_refresh_difficulty_buttons()
		_refresh_cel_buttons()
	_refresh_labels()
	done_btn.grab_focus()

func _set_difficulty(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if id == "cruel" and not gs.is_arena_cleared("res://scenes/Sanctum.tscn"):
		gs.notify("CRUEL · clear the Sanctum first", Color(1.45, 0.30, 1.40))
		return
	gs.set_difficulty(id)
	_refresh_difficulty_buttons()

func _refresh_difficulty_buttons() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var on := Color(1.0, 0.85, 0.4)
	var off := Color(0.55, 0.55, 0.62)
	var locked := Color(0.35, 0.35, 0.40)
	diff_easy.modulate  = on if gs.difficulty_id == "easy" else off
	diff_std.modulate   = on if gs.difficulty_id == "standard" else off
	# Cruel only unlocks once the player has actually beaten Sanctum.
	var cruel_unlocked: bool = gs.is_arena_cleared("res://scenes/Sanctum.tscn")
	if not cruel_unlocked:
		diff_cruel.modulate = locked
		diff_cruel.text = "Cruel  (locked)"
	else:
		diff_cruel.modulate = on if gs.difficulty_id == "cruel" else off
		diff_cruel.text = "Cruel"

func _set_outline(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_cel_outline_preset(id)
		# `set_cel_outline_preset` already sweeps current_scene, but the
		# SubViewport for the preview lives under SettingsMenu — current_scene
		# walker reaches it (since SettingsMenu is its child), but render
		# happens in a separate world. Force-tick here for safety.
		CelShadeApplier.update_global_settings(preview_viewport)
	_refresh_cel_buttons()

func _set_lighting(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_cel_lighting_preset(id)
		CelShadeApplier.update_global_settings(preview_viewport)
	_refresh_cel_buttons()

func _refresh_cel_buttons() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var on := Color(1.0, 0.85, 0.4)
	var off := Color(0.55, 0.55, 0.62)
	outline_off.modulate  = on if gs.cel_outline_preset == "off"      else off
	outline_thin.modulate = on if gs.cel_outline_preset == "thin"     else off
	outline_std.modulate  = on if gs.cel_outline_preset == "standard" else off
	outline_bold.modulate = on if gs.cel_outline_preset == "bold"     else off
	lighting_soft.modulate = on if gs.cel_lighting_preset == "soft"     else off
	lighting_std.modulate  = on if gs.cel_lighting_preset == "standard" else off
	lighting_hard.modulate = on if gs.cel_lighting_preset == "hard"     else off

func _on_music_vol(db: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_music_volume_db(db)
	_refresh_labels()

func _on_chime_vol(db: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_combo_chime_db(db)
	_refresh_labels()
	# Audible preview at the new level so the player can dial it in.
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("pickup", 0.0, db)

func _on_music_toggle(on: bool) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_music_enabled(on)

func _on_cb_toggle(on: bool) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_colorblind(on)

func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = _was_paused
	if _was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

func _on_sens(v: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_mouse_sens(v)
	_refresh_labels()

func _on_vol(db: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set_master_volume_db(db)
	_refresh_labels()

func _test_sound() -> void:
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("pickup")

func _refresh_labels() -> void:
	sens_value.text = "%.2fx" % sens_slider.value
	vol_value.text = "%+.1f dB" % vol_slider.value
	music_value.text = "%+.1f dB" % music_slider.value
	chime_value.text = "%+.1f dB" % chime_slider.value
