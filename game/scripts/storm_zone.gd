extends Node3D

# Periodically casts a telegraphed lightning strike at a random point inside
# `radius` from this node's position. Same telegraph→strike pattern as the
# Lobber, but drawn in cyan-white and using a tall vertical bolt instead of
# a flat disc. Fires only while the player is alive AND within `radius * 1.4`
# so empty arenas don't burn cycles.

@export var strike_interval: float = 4.5
@export var radius: float = 16.0
@export var damage: int = 22
@export var bolt_radius: float = 2.2
@export var telegraph_duration: float = 1.1

var _cd: float = 1.5  # short delay before first strike so player gets oriented

func _process(delta: float) -> void:
	_cd -= delta
	if _cd > 0.0:
		return
	_cd = strike_interval
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Node3D = players[0]
	if p.global_position.distance_to(global_position) > radius * 1.4:
		return
	var ang: float = randf() * TAU
	var dist: float = sqrt(randf()) * radius
	var strike := global_position + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	_spawn_bolt_telegraph(strike)

func _spawn_bolt_telegraph(at: Vector3) -> void:
	# Cyan disc that scales up over windup, plus a tall thin column that
	# brightens as it fills. On strike: flash white + damage check + thunder.
	var disc := MeshInstance3D.new()
	var dmesh := CylinderMesh.new()
	dmesh.top_radius = bolt_radius
	dmesh.bottom_radius = bolt_radius
	dmesh.height = 0.04
	disc.mesh = dmesh
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = Color(0.55, 0.85, 1.40, 0.20)
	dmat.emission_enabled = true
	dmat.emission = Color(0.45, 0.80, 1.45)
	dmat.emission_energy_multiplier = 1.8
	disc.material_override = dmat
	get_tree().current_scene.add_child(disc)
	disc.global_position = at + Vector3(0, 0.05, 0)
	disc.scale = Vector3(0.10, 1.0, 0.10)
	var grow := create_tween()
	grow.tween_property(disc, "scale", Vector3.ONE, telegraph_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Tall thin pillar telegraph too, growing in height to mark the strike line.
	var col := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 0.10
	cmesh.bottom_radius = 0.10
	cmesh.height = 14.0
	col.mesh = cmesh
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.albedo_color = Color(0.65, 0.92, 1.50, 0.40)
	cmat.emission_enabled = true
	cmat.emission = Color(0.55, 0.85, 1.50)
	cmat.emission_energy_multiplier = 2.4
	col.material_override = cmat
	get_tree().current_scene.add_child(col)
	col.global_position = at + Vector3(0, 7.0, 0)
	col.scale = Vector3(1.0, 0.05, 1.0)
	var col_grow := create_tween()
	col_grow.tween_property(col, "scale", Vector3(1.0, 1.0, 1.0), telegraph_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var t := get_tree().create_timer(telegraph_duration, false)
	t.timeout.connect(func():
		if is_instance_valid(disc):
			dmat.albedo_color = Color(1.4, 1.40, 1.20, 0.55)
			var fade := create_tween()
			fade.tween_property(disc, "scale", Vector3(1.0, 1.0, 1.0) * 1.25, 0.16)
			fade.parallel().tween_property(dmat, "albedo_color", Color(1.0, 1.0, 1.0, 0.0), 0.40)
			fade.tween_callback(disc.queue_free)
		if is_instance_valid(col):
			cmat.albedo_color = Color(1.4, 1.40, 1.20, 0.85)
			var cfade := create_tween()
			cfade.tween_property(cmat, "albedo_color", Color(1.0, 1.0, 1.0, 0.0), 0.30)
			cfade.tween_callback(col.queue_free)
		_resolve_strike(at)
	)

func _resolve_strike(center: Vector3) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Node3D = players[0]
	if Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(center.x, center.z)) <= bolt_radius:
		if p.has_method("take_damage"):
			p.take_damage(damage, center)
		HitSpark.spawn(p.global_position + Vector3(0, 1.0, 0), get_tree().current_scene, Color(0.85, 1.05, 1.45))
	HitSpark.spawn(center + Vector3(0, 0.5, 0), get_tree().current_scene, Color(0.65, 0.95, 1.50))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("heavy_hit", 0.10, -1.0)
