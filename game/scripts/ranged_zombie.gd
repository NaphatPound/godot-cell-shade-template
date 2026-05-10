extends Zombie
class_name RangedZombie

# Stationary turret variant. When the player is in `aggro_range`, faces them
# and fires a projectile every `fire_interval`. Doesn't chase. Existing
# Zombie state machine is reused, but `_chase_tick` and `_attack_tick` are
# overridden so we never close to melee.

@export var fire_interval: float = 1.6
@export var projectile_scene: PackedScene = preload("res://scenes/Projectile.tscn")
@export var projectile_damage: int = 14

var _fire_cd: float = 0.0

func _ready() -> void:
	super._ready()
	# Stay put.
	move_speed = 0.0

func _chase_tick(delta: float) -> void:
	# Override: don't move; just face & fire when in line of sight range.
	if _player == null:
		_set_state(State.IDLE)
		return
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	if dist > deaggro_range:
		_set_state(State.IDLE)
		return
	velocity.x = move_toward(velocity.x, 0, 8.0)
	velocity.z = move_toward(velocity.z, 0, 8.0)
	if dist > 0.01:
		_face(to_player.normalized(), delta)
	_fire_cd = max(_fire_cd - delta, 0.0)
	if _fire_cd <= 0.0:
		_fire_at(_player.global_position)
		_fire_cd = fire_interval

func _attack_tick(delta: float) -> void:
	# Ranged zombies never enter the parent's melee ATTACK state in the
	# normal flow (we never set range close enough), but if something forces
	# it (e.g. push) just bounce back to chase.
	_set_state(State.CHASE)

func _fire_at(target_pos: Vector3) -> void:
	if projectile_scene == null:
		return
	var p: Projectile = projectile_scene.instantiate()
	p.damage = projectile_damage
	# Spawn at chest height; aim at target chest height for a flat trajectory.
	var muzzle: Vector3 = global_position + Vector3(0, 1.2, 0)
	var aim_to: Vector3 = target_pos + Vector3(0, 1.0, 0)
	get_tree().current_scene.add_child(p)
	p.launch(muzzle, aim_to - muzzle)
	HitSpark.spawn(muzzle, get_tree().current_scene, Color(1.5, 0.55, 0.35))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("dodge")  # whoosh — same noise asset works for muzzle puff
