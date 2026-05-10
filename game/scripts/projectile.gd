extends Area3D
class_name Projectile

# Slow, dodge-able projectile fired by ranged zombies. Travels in a straight
# line from spawn at `velocity_dir * SPEED`, deals fixed damage on the first
# player overlap, then frees. Auto-frees after `lifetime`.

@export var speed: float = 11.0
@export var damage: int = 14
@export var lifetime: float = 3.5

var _vel: Vector3 = Vector3.ZERO
var _spawned: bool = false

@onready var mesh: MeshInstance3D = $Mesh
@onready var light: OmniLight3D = $Light

func launch(start_pos: Vector3, dir: Vector3) -> void:
	global_position = start_pos
	_vel = dir.normalized() * speed
	_spawned = true

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # only the player layer
	monitoring = true
	body_entered.connect(_on_body_entered)
	# Auto-free fallback so misses don't accumulate.
	var t := create_tween()
	t.tween_interval(lifetime)
	t.tween_callback(queue_free)

func _physics_process(delta: float) -> void:
	if not _spawned:
		return
	global_position += _vel * delta

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	# Parried projectiles flip direction and become friendly to the player —
	# they now mask the zombie body layer instead of the player layer, deal
	# the same damage, and travel the other way.
	if "is_parrying" in body and body.is_parrying:
		_vel = -_vel
		collision_mask = 4   # zombie layer (bit3)
		var sfx := get_node_or_null("/root/SfxBank")
		if sfx != null:
			sfx.play("parry")
		HitSpark.spawn(global_position, get_tree().current_scene, Color(1.5, 1.15, 0.55))
		# Re-aim the visual so the player sees the deflect.
		look_at(global_position + _vel, Vector3.UP)
		return
	if body.has_method("take_damage"):
		body.take_damage(damage, global_position)
	HitSpark.spawn(global_position, get_tree().current_scene, Color(1.4, 0.45, 0.30))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("hit")
	queue_free()
