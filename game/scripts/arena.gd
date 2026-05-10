extends Node3D

# Arena root: cel-shades static world geometry on load and binds spawners
# to the Branch so resting respawns the wave.
#
# Tag any environment node with one of the groups below to give it a
# dedicated cel-shade palette. Untagged meshes under "World" use the
# DEFAULT_ENV palette (white/cool).

const PALETTES := {
	"env_dark": {
		"tint": Color(0.05, 0.06, 0.09, 1.0),
		"shadow": Color(0.02, 0.025, 0.04, 1.0),
		"mid": Color(0.08, 0.09, 0.12, 1.0),
		"lit": Color(0.16, 0.18, 0.22, 1.0),
		"rim_color": Color(1.0, 0.78, 0.32, 1.0),
		"rim_strength": 1.4,
		"outline_color": Color(1.0, 0.78, 0.32, 1.0),
		"outline_thickness": 0.018,
	},
	"env_light": {
		"tint": Color(0.94, 0.95, 0.98, 1.0),
		"shadow": Color(0.55, 0.58, 0.68, 1.0),
		"mid": Color(0.82, 0.85, 0.90, 1.0),
		"lit": Color(1.0, 1.0, 1.0, 1.0),
		"rim_color": Color(1.0, 0.78, 0.32, 1.0),
		"rim_strength": 0.9,
		"outline_color": Color(0.04, 0.05, 0.08, 1.0),
		"outline_thickness": 0.014,
	},
	"env_gold": {
		"tint": Color(1.05, 0.78, 0.32, 1.0),
		"shadow": Color(0.45, 0.30, 0.10, 1.0),
		"mid": Color(0.85, 0.62, 0.22, 1.0),
		"lit": Color(1.30, 1.05, 0.55, 1.0),
		"rim_color": Color(1.4, 1.1, 0.7, 1.0),
		"rim_strength": 1.7,
		"outline_color": Color(0.35, 0.20, 0.05, 1.0),
		"outline_thickness": 0.02,
	},
	"env_neon": {
		# Floating accent cubes: emissive-feeling cool white with strong rim
		"tint": Color(1.4, 1.45, 1.6, 1.0),
		"shadow": Color(0.55, 0.65, 0.85, 1.0),
		"mid": Color(0.95, 1.0, 1.15, 1.0),
		"lit": Color(1.6, 1.65, 1.9, 1.0),
		"rim_color": Color(0.6, 0.85, 1.0, 1.0),
		"rim_strength": 2.0,
		"outline_color": Color(0.05, 0.10, 0.20, 1.0),
		"outline_thickness": 0.012,
	},
}

const DEFAULT_ENV := "env_light"

func _ready() -> void:
	# Apply per-group palettes first; everything left over under World gets DEFAULT_ENV.
	for group_name in PALETTES.keys():
		for node in get_tree().get_nodes_in_group(group_name):
			CelShadeApplier.apply(node, PALETTES[group_name])
	var world := get_node_or_null("World")
	if world != null:
		CelShadeApplier.apply(world, PALETTES[DEFAULT_ENV])
	# Connect every spawner to the Branch so rest = full wipe + respawn.
	var branch: Node = get_node_or_null("Branch")
	if branch != null:
		for child in get_children():
			if child is ZombieSpawner:
				(child as ZombieSpawner).bind_branch(branch)
