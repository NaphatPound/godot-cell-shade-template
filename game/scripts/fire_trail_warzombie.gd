extends Zombie
class_name FireTrailWarzombie

# Warzombie variant that drops a FirePatch behind it as it moves. Distance-
# based dropping (every TRAIL_STEP meters) so a still zombie doesn't litter,
# and a fast-moving boss leaves a continuous burning ribbon.
#
# Designed as a mini-boss for fire arenas: positions the player into either
# fighting on the trail (chip damage) or kiting around it.

@export var trail_step: float = 1.8
@export var fire_patch_scene: PackedScene = preload("res://scenes/FirePatch.tscn")
@export var patch_damage: int = 5
@export var patch_lifetime: float = 4.5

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
	if fire_patch_scene == null:
		return
	var fp: Node = fire_patch_scene.instantiate()
	if "damage" in fp:
		fp.damage = patch_damage
	if "lifetime" in fp:
		fp.lifetime = patch_lifetime
	get_tree().current_scene.add_child(fp)
	fp.global_position = Vector3(global_position.x, 0.0, global_position.z)
