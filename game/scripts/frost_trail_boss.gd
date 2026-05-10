extends Zombie
class_name FrostTrailBoss

# Mini-boss that drops a FrostPatch behind it as it moves. Same distance-
# based drop pattern as FireTrailWarzombie but with the chill-slip patch.
# Pair with a cold-themed arena.

@export var trail_step: float = 1.6
@export var frost_patch_scene: PackedScene = preload("res://scenes/FrostPatch.tscn")
@export var patch_damage: int = 4
@export var patch_lifetime: float = 5.0
@export var patch_slip: float = 0.45

var _last_trail_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	super._ready()
	_last_trail_pos = global_position

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.DEAD:
		return
	if global_position.distance_to(_last_trail_pos) >= trail_step:
		_drop_patch()
		_last_trail_pos = global_position

func _drop_patch() -> void:
	if frost_patch_scene == null:
		return
	var fp: Node = frost_patch_scene.instantiate()
	if "damage" in fp:
		fp.damage = patch_damage
	if "lifetime" in fp:
		fp.lifetime = patch_lifetime
	if "slip_intensity" in fp:
		fp.slip_intensity = patch_slip
	get_tree().current_scene.add_child(fp)
	fp.global_position = Vector3(global_position.x, 0.0, global_position.z)
