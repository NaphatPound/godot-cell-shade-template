extends StaticBody3D
class_name Portal

# Stand inside the ring + press `interact` (E) to load the destination scene.
# Visual: a gold torus + an emissive disc inside, plus a soft point light.

@export_file("*.tscn") var destination_scene: String = ""
@export var prompt_text: String = "[ E ]  Travel"
@export var requires_clear: bool = false  # true = locked until all zombies dead
@export var locked_text: String = "SEALED · clear the area"

@onready var area: Area3D = $InteractArea
@onready var prompt_label: Label3D = $PromptLabel
@onready var ring: MeshInstance3D = $Ring
@onready var disc: MeshInstance3D = $Disc
@onready var portal_light: OmniLight3D = $PortalLight

var _player_inside: Node = null
var _is_unlocked: bool = true
var _ring_active_color: Color
var _disc_active_color: Color
var _light_active_energy: float

func _ready() -> void:
	add_to_group("portal")
	area.body_entered.connect(_on_enter)
	area.body_exited.connect(_on_exit)
	prompt_label.text = prompt_text
	prompt_label.visible = false
	# Cache the active visuals so we can dim/restore them when locked.
	if ring.material_override is StandardMaterial3D:
		_ring_active_color = (ring.material_override as StandardMaterial3D).albedo_color
	if disc.material_override is StandardMaterial3D:
		_disc_active_color = (disc.material_override as StandardMaterial3D).albedo_color
	_light_active_energy = portal_light.light_energy
	if requires_clear:
		# Persistent unlock: if this scene has been cleared in a prior
		# session, the gate stays open immediately on entry.
		var gs := get_node_or_null("/root/GameState")
		var scene_path: String = ""
		if get_tree().current_scene != null:
			scene_path = get_tree().current_scene.scene_file_path
		if gs != null and scene_path != "" and gs.is_arena_cleared(scene_path):
			_is_unlocked = true
		else:
			_apply_locked_visuals()
			_is_unlocked = false
			var t := Timer.new()
			t.wait_time = 0.5
			t.autostart = true
			t.timeout.connect(_check_clear)
			add_child(t)

func _process(_delta: float) -> void:
	if _player_inside != null and Input.is_action_just_pressed("interact"):
		if _is_unlocked:
			_travel()

func _on_enter(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = body
		prompt_label.text = prompt_text if _is_unlocked else locked_text
		prompt_label.visible = true

func _on_exit(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
		prompt_label.visible = false

func _check_clear() -> void:
	if _is_unlocked:
		return
	var live: int = 0
	for z in get_tree().get_nodes_in_group("zombie"):
		if z is Zombie and (z as Zombie).state != Zombie.State.DEAD:
			live += 1
	if live == 0:
		_unlock()

func _unlock() -> void:
	_is_unlocked = true
	_apply_unlocked_visuals()
	if _player_inside != null:
		prompt_label.text = prompt_text
	# Persist clear state so this portal stays unlocked on re-visit.
	var gs := get_node_or_null("/root/GameState")
	var scene_path: String = ""
	if get_tree().current_scene != null:
		scene_path = get_tree().current_scene.scene_file_path
	if gs != null and scene_path != "":
		gs.mark_arena_cleared(scene_path)

func _apply_locked_visuals() -> void:
	var dim := Color(0.18, 0.18, 0.22, 1.0)
	if ring.material_override is StandardMaterial3D:
		(ring.material_override as StandardMaterial3D).albedo_color = dim
		(ring.material_override as StandardMaterial3D).emission = dim
	if disc.material_override is StandardMaterial3D:
		var d2 := Color(dim.r, dim.g, dim.b, 0.35)
		(disc.material_override as StandardMaterial3D).albedo_color = d2
		(disc.material_override as StandardMaterial3D).emission = dim
	portal_light.light_energy = 0.4

func _apply_unlocked_visuals() -> void:
	if ring.material_override is StandardMaterial3D:
		(ring.material_override as StandardMaterial3D).albedo_color = _ring_active_color
		(ring.material_override as StandardMaterial3D).emission = _ring_active_color
	if disc.material_override is StandardMaterial3D:
		(disc.material_override as StandardMaterial3D).albedo_color = _disc_active_color
		(disc.material_override as StandardMaterial3D).emission = _disc_active_color
	portal_light.light_energy = _light_active_energy

func _travel() -> void:
	if destination_scene == "":
		push_warning("Portal: destination_scene unset")
		return
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("portal")
	get_tree().change_scene_to_file(destination_scene)
