extends Area3D
class_name FrostPatch

# Damage + slip tile dropped by FrostTrailBoss. While the player overlaps:
# (1) sets `player.slip_intensity = max(current, intensity)` so movement
# becomes icy, and (2) ticks small chip damage every TICK_RATE seconds.
# Fades out over `lifetime`, restores slip_intensity to 0 on exit.
#
# Mirrors FirePatch but with the slip side-effect — frost is positional
# pressure (your strafing dodges break) on top of chip.

@export var damage: int = 3
@export var lifetime: float = 4.5
@export var slip_intensity: float = 0.45
const TICK_RATE: float = 0.55

var _player_inside: Node = null
var _tick_acc: float = 0.0
@onready var mesh: MeshInstance3D = $Mesh
@onready var light: OmniLight3D = $Light

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	body_entered.connect(_on_in)
	body_exited.connect(_on_out)
	var mat: StandardMaterial3D = mesh.material_override as StandardMaterial3D
	if mat != null:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(mat, "albedo_color", Color(0.65, 0.85, 1.10, 0.0), lifetime).set_delay(lifetime * 0.45)
		if light != null:
			tw.tween_property(light, "light_energy", 0.0, lifetime).set_delay(lifetime * 0.35)
	var killer := create_tween()
	killer.tween_interval(lifetime)
	killer.tween_callback(_self_destruct)

func _self_destruct() -> void:
	# Make sure we don't leave the player frozen in slip mode if we die mid-overlap.
	if _player_inside != null and is_instance_valid(_player_inside) and "slip_intensity" in _player_inside:
		_player_inside.slip_intensity = 0.0
	queue_free()

func _process(delta: float) -> void:
	if _player_inside == null:
		return
	_tick_acc += delta
	if _tick_acc >= TICK_RATE:
		_tick_acc -= TICK_RATE
		if _player_inside.has_method("take_damage"):
			_player_inside.take_damage(damage, global_position)

func _on_in(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = body
		_tick_acc = 0.0
		if "slip_intensity" in body:
			body.slip_intensity = max(float(body.slip_intensity), slip_intensity)

func _on_out(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
		if "slip_intensity" in body:
			body.slip_intensity = 0.0
