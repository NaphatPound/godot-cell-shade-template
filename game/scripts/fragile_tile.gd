extends StaticBody3D
class_name FragileTile

# Floor tile that fades + drops out from under the player after they've
# stood on it for `crack_time` seconds. Refreshes if vacated. Static —
# zombies don't trigger it (mask = player layer only).

@export var crack_time: float = 1.5
@export var fall_distance: float = 8.0

@onready var area: Area3D = $Area
@onready var mesh: MeshInstance3D = $Mesh

var _occupied: float = 0.0
var _falling: bool = false

func _ready() -> void:
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

var _player_count: int = 0
func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_count += 1

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_count = max(0, _player_count - 1)

func _process(delta: float) -> void:
	if _falling:
		return
	if _player_count > 0:
		_occupied += delta
		# Tint mesh redder as it cracks (linear blend with red).
		if mesh.material_override is StandardMaterial3D:
			var mat := mesh.material_override as StandardMaterial3D
			var t: float = clamp(_occupied / crack_time, 0.0, 1.0)
			mat.albedo_color = Color(0.85, 0.85, 0.92).lerp(Color(1.4, 0.45, 0.30), t)
			mat.emission = Color(0.0, 0.0, 0.0).lerp(Color(0.8, 0.18, 0.10), t)
			mat.emission_energy_multiplier = 0.0 if t < 0.05 else 1.6 * t
		if _occupied >= crack_time:
			_drop()
	else:
		# Cool back down when vacated.
		_occupied = max(0.0, _occupied - delta * 1.5)
		if mesh.material_override is StandardMaterial3D:
			var mat := mesh.material_override as StandardMaterial3D
			var t: float = clamp(_occupied / crack_time, 0.0, 1.0)
			mat.albedo_color = Color(0.85, 0.85, 0.92).lerp(Color(1.4, 0.45, 0.30), t)
			mat.emission_energy_multiplier = 1.6 * t

func _drop() -> void:
	_falling = true
	# Disable collision so player and zombies fall through.
	for c in get_children():
		if c is CollisionShape3D:
			c.disabled = true
	area.set_deferred("monitoring", false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y - fall_distance, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mesh, "transparency", 1.0, 0.6) if false else null
	# Free after the fall — keep it for VoidRespawn pickup if any
	var kill := create_tween()
	kill.tween_interval(0.7)
	kill.tween_callback(queue_free)
