extends Zombie
class_name SplitterZombie

# On death, spawns N smaller "spawnling" zombies (vanilla Zombie scene with
# reduced HP/dmg/move). Spawnlings are NOT splitters — they inherit base
# Zombie behavior, so chain reactions can't recurse.
#
# Designed as the centerpiece of arenas like Hatchery: 6 splitters → 12
# spawnlings = a sustained mob fight that rewards combo + AOE play.

@export var spawnling_scene: PackedScene = preload("res://scenes/Zombie.tscn")
@export var spawnling_count: int = 2
@export var spawnling_hp: int = 24
@export var spawnling_damage: int = 8
@export var spawnling_speed: float = 3.6
@export var spawnling_palette: Dictionary = {
	"shadow": Color(0.55, 0.40, 0.50, 1.0),
	"mid": Color(0.85, 0.65, 0.78, 1.0),
	"lit": Color(1.05, 0.92, 1.00, 1.0),
	"rim_strength": 0.75,
}

var _has_split: bool = false

func _ready() -> void:
	super._ready()
	died.connect(_on_self_died)

func _on_self_died(_z: Zombie) -> void:
	if _has_split:
		return
	_has_split = true
	var scene_root: Node = get_tree().current_scene
	if scene_root == null or spawnling_scene == null:
		return
	for i in spawnling_count:
		var ang: float = (float(i) / float(spawnling_count)) * TAU + randf_range(-0.4, 0.4)
		var ofs: Vector3 = Vector3(cos(ang) * 1.4, 0.6, sin(ang) * 1.4)
		var z: Zombie = spawnling_scene.instantiate()
		# Configure BEFORE add_child so _ready (which snapshots _max_hp from
		# hp) sees the smaller stats. fbx_path inherited so the spawnling
		# uses the same model — the smaller move_speed makes them feel like
		# scuttling sharks rather than another full zombie.
		z.hp = spawnling_hp
		z.damage = spawnling_damage
		z.move_speed = spawnling_speed
		z.fbx_path = fbx_path
		z.palette = spawnling_palette
		var pos: Vector3 = global_position + ofs
		scene_root.call_deferred("add_child", z)
		z.set_deferred("global_position", pos)
	# Crack-open spark + SFX so the player gets a clear "it split" cue.
	HitSpark.spawn(global_position + Vector3(0, 1.0, 0), scene_root, Color(1.30, 0.65, 1.10))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("heavy_hit", 0.10, -2.0)
