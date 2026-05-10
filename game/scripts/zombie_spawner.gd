extends Node3D
class_name ZombieSpawner

# Spawns one or more zombies at this node's children Marker3D positions.
# Listens to a Branch's `rested` signal (set via inspector or `bind_branch`)
# to respawn the wave on player rest.

@export var zombie_scene: PackedScene
@export var fbx_path: String = "res://assets/zombies/Zombiegirl W Kurniawan.fbx"
@export var zombie_palette: Dictionary = {}
@export var hp: int = 60
@export var damage: int = 15
@export var move_speed: float = 2.5

var _live: Array[Node] = []

func _ready() -> void:
	# Defer one frame: when we're a child of the Main scene root and Main
	# is still setting up siblings, get_parent().add_child() is rejected
	# with "parent is busy". Spawning on the next idle frame resolves it.
	call_deferred("spawn_all")

func bind_branch(branch: Node) -> void:
	if branch.has_signal("rested"):
		branch.rested.connect(respawn_all)

func spawn_all() -> void:
	if zombie_scene == null:
		push_warning("ZombieSpawner: zombie_scene unset")
		return
	for child in get_children():
		if child is Marker3D:
			_spawn_at(child as Marker3D)

func _spawn_at(marker: Marker3D) -> void:
	var z: Zombie = zombie_scene.instantiate()
	z.fbx_path = fbx_path
	z.hp = hp
	z.damage = damage
	z.move_speed = move_speed
	# Merge spawner palette into the zombie's default palette so callers
	# can override individual keys (e.g., "outline_thickness" for the Hulk)
	# without having to restate the whole shadow/mid/lit ramp.
	if not zombie_palette.is_empty():
		var merged: Dictionary = z.palette.duplicate()
		for k in zombie_palette.keys():
			merged[k] = zombie_palette[k]
		z.palette = merged
	# Cache the global position before re-parenting; once added to the
	# tree we'll set it from the marker's world transform sample.
	var spawn_pos: Vector3 = marker.global_position
	get_parent().add_child(z)
	z.global_position = spawn_pos
	z.add_to_group("zombie")
	_live.append(z)
	z.tree_exited.connect(_on_zombie_freed.bind(z))

func _on_zombie_freed(z: Node) -> void:
	_live.erase(z)

func respawn_all() -> void:
	for z in _live:
		if is_instance_valid(z):
			z.queue_free()
	_live.clear()
	# Defer one frame so freed zombies leave the tree before new ones spawn,
	# avoiding a brief overlap that the lock-on group scan would see twice.
	await get_tree().process_frame
	spawn_all()
