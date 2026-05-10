extends RangedZombie
class_name LobberZombie

# Lobs a telegraphed AOE instead of a straight projectile. The strike pattern
# is the same shape as the boss SLAM telegraph: red disc at the predicted
# impact point, ~1.2s windup, then a damage check on the player. Player can
# walk out of the disc to dodge — no parry, no projectile to deflect.
#
# Designed for open arenas where ranged zombies should pressure positioning
# rather than just spam dodge-able orbs.

@export var aoe_radius: float = 2.5
@export var telegraph_duration: float = 1.20
@export var lob_arc_height: float = 4.0  # purely visual — the puck arcs

# Active strike state — tracked so a player hit during windup CANCELS the
# strike. (Hitting a casting lobber should feel like an interrupt, not just
# trade-damage chip.) Cleared on each fresh _spawn_telegraph.
var _active_strike_disc: MeshInstance3D = null
var _active_strike_puck: MeshInstance3D = null
var _active_strike_callable: Callable = Callable()
var _active_strike_timer: SceneTreeTimer = null

func _ready() -> void:
	super._ready()
	# Lobbers fire a touch slower than the straight-line ranged variant since
	# each strike is much harder to dodge if you're caught flat-footed.
	fire_interval = 2.4
	# Sit further back than RangedZombie since they shouldn't tickle melee.
	aggro_range = 26.0
	deaggro_range = 30.0

func _fire_at(target_pos: Vector3) -> void:
	# Snap the strike to the player's CURRENT ground position so the player
	# has a fair chance to walk out — no leading.
	var strike: Vector3 = Vector3(target_pos.x, target_pos.y - 0.95, target_pos.z)
	_spawn_telegraph(strike)
	_spawn_lob_visual(global_position + Vector3(0, 1.4, 0), strike)
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("dodge", 0.06, -3.0)

# Override Zombie.take_damage so any landed hit cancels an in-progress
# strike. Calls the parent for the actual HP/knockback handling.
func take_damage(amount: int, knockback_dir: Vector3 = Vector3.ZERO, knockback_strength: float = 0.0) -> void:
	if _active_strike_disc != null or _active_strike_puck != null:
		_cancel_strike()
	super.take_damage(amount, knockback_dir, knockback_strength)

func _cancel_strike() -> void:
	# Disconnect the timer's pending callback so the strike doesn't fire,
	# then fade the disc + puck cleanly so the player gets visual confirmation.
	if _active_strike_timer != null and _active_strike_callable.is_valid():
		if _active_strike_timer.timeout.is_connected(_active_strike_callable):
			_active_strike_timer.timeout.disconnect(_active_strike_callable)
	_active_strike_timer = null
	_active_strike_callable = Callable()
	if is_instance_valid(_active_strike_disc):
		var d := _active_strike_disc
		var fade := create_tween()
		fade.tween_property(d, "modulate:a", 0.0, 0.20)
		fade.tween_callback(d.queue_free)
	_active_strike_disc = null
	if is_instance_valid(_active_strike_puck):
		var p := _active_strike_puck
		var pf := create_tween()
		pf.tween_property(p, "modulate:a", 0.0, 0.18)
		pf.tween_callback(p.queue_free)
	_active_strike_puck = null
	# Cyan interrupt spark at the lobber so the player reads "I cancelled it".
	HitSpark.spawn(global_position + Vector3(0, 1.4, 0), get_tree().current_scene, Color(0.55, 1.05, 1.45))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("parry", 0.05, -3.0)

func _spawn_telegraph(at: Vector3) -> void:
	# Flat amber disc on the ground that scales from 0 → full over the windup,
	# then either flashes white + does damage, or fades out cleanly if the
	# zombie was killed mid-cast.
	var gs := get_node_or_null("/root/GameState")
	var color: Color = gs.telegraph_color() if gs != null else Color(1.5, 0.30, 0.20)
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = aoe_radius
	mesh.bottom_radius = aoe_radius
	mesh.height = 0.04
	disc.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.18)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.4
	disc.material_override = mat
	get_tree().current_scene.add_child(disc)
	disc.global_position = at + Vector3(0, 0.05, 0)
	disc.scale = Vector3(0.05, 1.0, 0.05)
	_active_strike_disc = disc
	var grow := create_tween()
	grow.tween_property(disc, "scale", Vector3.ONE, telegraph_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Strike at end of windup. Capture by value (`at`) so a moving zombie's
	# position doesn't shift the AOE.
	var t := get_tree().create_timer(telegraph_duration, false)
	var resolve := func():
		_active_strike_timer = null
		_active_strike_callable = Callable()
		if not is_instance_valid(disc):
			return
		_active_strike_disc = null
		_resolve_strike(at)
		# Flash white + fade.
		mat.albedo_color = Color(1.4, 1.20, 0.85, 0.45)
		var fade := create_tween()
		fade.tween_property(disc, "scale", Vector3(1.0, 1.0, 1.0) * 1.2, 0.18)
		fade.parallel().tween_property(mat, "albedo_color", Color(1.0, 1.0, 1.0, 0.0), 0.4)
		fade.tween_callback(disc.queue_free)
	t.timeout.connect(resolve)
	_active_strike_timer = t
	_active_strike_callable = resolve

func _resolve_strike(center: Vector3) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Node3D = players[0]
	if Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(center.x, center.z)) <= aoe_radius:
		if p.has_method("take_damage"):
			# Pass the center as the source so the HUD arrow points at the
			# AOE not at the lobber (the player needs to know where to NOT stand).
			p.take_damage(projectile_damage, center)
		HitSpark.spawn(p.global_position + Vector3(0, 1.0, 0), get_tree().current_scene, Color(1.45, 0.30, 0.30))
	HitSpark.spawn(center + Vector3(0, 0.5, 0), get_tree().current_scene, Color(1.5, 0.45, 0.18))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("heavy_hit", 0.05, -2.0)

func _spawn_lob_visual(from: Vector3, to: Vector3) -> void:
	# Tiny glowing puck that arcs through the air to sell the cast — purely
	# visual, doesn't deal damage. Lands roughly when the telegraph triggers.
	var puck := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	sm.radial_segments = 10
	sm.rings = 5
	puck.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.5, 0.55, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.5, 0.45, 0.15)
	mat.emission_energy_multiplier = 2.2
	puck.material_override = mat
	get_tree().current_scene.add_child(puck)
	puck.global_position = from
	_active_strike_puck = puck
	# Arc via parallel x/z linear + y parabolic tweens, lasting telegraph_duration.
	var t_arc := create_tween().set_parallel(true)
	t_arc.tween_property(puck, "global_position:x", to.x, telegraph_duration).set_trans(Tween.TRANS_LINEAR)
	t_arc.tween_property(puck, "global_position:z", to.z, telegraph_duration).set_trans(Tween.TRANS_LINEAR)
	# Up then down.
	var apex := (from + to) * 0.5 + Vector3(0, lob_arc_height, 0)
	var t_up := create_tween()
	t_up.tween_property(puck, "global_position:y", apex.y, telegraph_duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t_up.tween_property(puck, "global_position:y", to.y + 0.1, telegraph_duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t_up.tween_callback(puck.queue_free)
