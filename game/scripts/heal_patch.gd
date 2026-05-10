extends Area3D
class_name HealPatch

# Inverse of FirePatch — restores HP every TICK_RATE seconds while the
# player overlaps. Lifetime fade to encourage moving on rather than camping.
# Use sparingly: a Sanctuary-like recovery arena, or a mid-fight reward
# zone the player has to stand in despite enemy pressure.

@export var heal_amount: int = 6
@export var lifetime: float = 6.0
const TICK_RATE: float = 0.6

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
	# Daily FAMINE — patches still spawn for visual continuity but never heal.
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.daily_active and gs.has_method("daily_modifier_id") and gs.daily_modifier_id() == "famine":
		heal_amount = 0
	var mat: StandardMaterial3D = mesh.material_override as StandardMaterial3D
	if mat != null:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(mat, "albedo_color", Color(0.55, 1.10, 0.65, 0.0), lifetime).set_delay(lifetime * 0.45)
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
		# Heal via the player's `heal` API if available, fall back to setting
		# hp directly if not. Cap at MAX_HP.
		if _player_inside.has_method("heal_partial"):
			_player_inside.heal_partial(heal_amount, 0.0)
		elif "hp" in _player_inside and "MAX_HP" in _player_inside:
			var ph: int = int(_player_inside.hp)
			var mh: int = int(_player_inside.MAX_HP)
			if ph < mh:
				_player_inside.hp = min(mh, ph + heal_amount)
				if _player_inside.has_signal("hp_changed"):
					_player_inside.emit_signal("hp_changed", _player_inside.hp, mh)
		HitSpark.spawn(_player_inside.global_position + Vector3(0, 1.0, 0), get_tree().current_scene, Color(0.55, 1.10, 0.65))

func _on_in(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = body
		_tick_acc = 0.0

func _on_out(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
