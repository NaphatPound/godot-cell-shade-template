extends Area3D
class_name FirePatch

# Damage tile dropped by FireTrailWarzombie. Ticks 1 damage every TICK_RATE
# seconds while the player overlaps, fades out over `lifetime` seconds, then
# queue_frees. Visual: shallow orange disc + small omni light, both bound to
# the lifetime tween for a clean burnout look.

@export var damage: int = 4
@export var lifetime: float = 4.0
const TICK_RATE: float = 0.5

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
	# Lifetime fade — material alpha + light energy down to zero, then free.
	var mat: StandardMaterial3D = mesh.material_override as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.4, 0.50, 0.18, 0.55)
		mat.emission_enabled = true
		mat.emission = Color(1.4, 0.45, 0.15)
		mat.emission_energy_multiplier = 1.6
		mesh.material_override = mat
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mat, "albedo_color", Color(1.0, 0.6, 0.3, 0.0), lifetime).set_delay(lifetime * 0.45)
	if light != null:
		tw.tween_property(light, "light_energy", 0.0, lifetime).set_delay(lifetime * 0.35)
	var killer := create_tween()
	killer.tween_interval(lifetime)
	killer.tween_callback(queue_free)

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

func _on_out(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
