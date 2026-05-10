extends NavigationRegion3D
class_name NavBaker

# Drop one of these into a scene with collision geometry under it (or in the
# `navmesh_source` group anywhere in the tree). On _ready, builds a fresh
# NavigationMesh and bakes it from those static colliders so spawned zombies
# can pathfind around walls.
#
# Bake happens AFTER one process frame so deferred-spawned obstacles (like
# the zombies themselves) settle first — but they should be excluded from
# the nav source via the group filter. To stay safe we use static-collider
# parsing, which already ignores CharacterBody3D zombies.

@export var cell_size: float = 0.25  # match the default NavigationServer map
@export var cell_height: float = 0.25
@export var agent_radius: float = 0.5
@export var agent_height: float = 1.8
@export var agent_max_climb: float = 0.4
@export var agent_max_slope: float = 50.0
@export var collision_mask: int = 1  # bit0 — world geometry layer

func _ready() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = cell_size
	nm.cell_height = cell_height
	nm.agent_radius = agent_radius
	nm.agent_height = agent_height
	nm.agent_max_climb = agent_max_climb
	nm.agent_max_slope = agent_max_slope
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = collision_mask
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	navigation_mesh = nm
	# Defer one frame so the rest of the scene (including spawners that
	# add child markers) settles before baking.
	call_deferred("_bake_when_ready")

func _bake_when_ready() -> void:
	await get_tree().process_frame
	bake_navigation_mesh()
