extends Control

# Top-left mini-map. Each frame finds the live player and draws colored
# circles for everything we want indicated (zombies, branches, portals).
# World XZ → local 2D with the player centered and a configurable zoom.
# Pure _draw call — no SubViewport, so it stays cheap.

@export var radius_px: float = 80.0
@export var world_units_per_pixel: float = 0.32

var _player: Node3D = null

const PLAYER_COLOR := Color(1.0, 0.85, 0.4, 1.0)
const ZOMBIE_COLOR := Color(0.95, 0.35, 0.32, 1.0)
const BOSS_COLOR := Color(1.0, 0.45, 0.25, 1.0)
const BRANCH_COLOR := Color(0.55, 0.95, 0.85, 1.0)
const PORTAL_COLOR := Color(0.55, 0.78, 1.0, 1.0)
const RING_COLOR := Color(0.95, 0.85, 0.45, 0.55)

func _ready() -> void:
	custom_minimum_size = Vector2(radius_px * 2.0 + 12.0, radius_px * 2.0 + 12.0)
	# Late-bind player.
	await get_tree().process_frame
	_resolve_player()

func _resolve_player() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		_player = p
		return

func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_resolve_player()
	queue_redraw()

func _draw() -> void:
	var center := Vector2(radius_px + 6.0, radius_px + 6.0)
	# Background disc + outer ring.
	draw_circle(center, radius_px + 4.0, Color(0.04, 0.04, 0.08, 0.65))
	draw_arc(center, radius_px, 0.0, TAU, 64, RING_COLOR, 1.5, true)
	if _player == null or not is_instance_valid(_player):
		return
	var px: float = _player.global_position.x
	var pz: float = _player.global_position.z
	# Helper to project a world XZ to local 2D, returning Vector2.INF if
	# outside the radar disc.
	for node in get_tree().get_nodes_in_group("zombie"):
		if not (node is Node3D):
			continue
		var p := _project(center, px, pz, node.global_position.x, node.global_position.z)
		if p != Vector2.INF:
			var col := BOSS_COLOR if node.is_in_group("boss") else ZOMBIE_COLOR
			draw_circle(p, 4.0 if node.is_in_group("boss") else 2.5, col)
	for node in get_tree().get_nodes_in_group("branch"):
		if not (node is Node3D):
			continue
		var p := _project(center, px, pz, node.global_position.x, node.global_position.z)
		if p != Vector2.INF:
			draw_circle(p, 3.5, BRANCH_COLOR)
	for node in get_tree().get_nodes_in_group("portal"):
		if not (node is Node3D):
			continue
		var p := _project(center, px, pz, node.global_position.x, node.global_position.z)
		if p != Vector2.INF:
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), PORTAL_COLOR, true)
	# Player marker — small triangle pointing along facing yaw.
	draw_circle(center, 3.5, PLAYER_COLOR)
	var rig: Node3D = _player.get_node_or_null("CameraRig") as Node3D
	if rig != null:
		var yaw: float = rig.rotation.y
		var dir := Vector2(-sin(yaw), -cos(yaw)) * 12.0
		draw_line(center, center + dir, PLAYER_COLOR, 2.0, true)

func _project(center: Vector2, px: float, pz: float, wx: float, wz: float) -> Vector2:
	var dx := (wx - px) / world_units_per_pixel
	var dz := (wz - pz) / world_units_per_pixel
	var p := center + Vector2(dx, dz)
	if (p - center).length() > radius_px:
		return Vector2.INF
	return p
