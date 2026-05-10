extends Zombie
class_name BossZombie

# Boss zombie: alternates a basic strike with a long-windup AOE slam.
# Slam telegraph: a flat red disc on the ground that scales up to its hit
# radius over the windup, giving the player time to dodge out of the area.

const SLAM_WINDUP: float = 1.2
const SLAM_ACTIVE: float = 0.30
const SLAM_RADIUS: float = 4.0

const SWEEP_WINDUP: float = 0.55
const SWEEP_ACTIVE: float = 0.22
const SWEEP_FORWARD_SIZE: Vector3 = Vector3(5.0, 1.4, 6.0)
const SWEEP_FORWARD_OFFSET: Vector3 = Vector3(0.0, 0.7, -2.0)

const CHARGE_WINDUP: float = 0.65
const CHARGE_ACTIVE: float = 0.45
const CHARGE_SPEED: float = 14.0
const CHARGE_HITBOX_SIZE: Vector3 = Vector3(1.6, 1.6, 2.0)

const SUMMON_WINDUP: float = 1.0   # boss stays still & telegraphs while summoning
const SUMMON_COUNT: int = 2
const SUMMON_FBX: String = "res://assets/zombies/Yaku J Ignite.fbx"
const SUMMON_HP: int = 35
const SUMMON_DMG: int = 10
const SUMMON_SPEED: float = 3.4
const SUMMON_OFFSET: float = 2.4    # metres to each side of the boss

@export var slam_damage_mult: float = 1.6
@export var sweep_damage_mult: float = 1.35
@export var charge_damage_mult: float = 1.3
@export var summon_zombie_scene: PackedScene = preload("res://scenes/Zombie.tscn")
@export var phase1_slam_interval: int = 3   # every Nth basic attack is a slam in P1
@export var phase2_slam_interval: int = 2   # bumped up in P2 for more pressure
@export var phase2_speed_mult: float = 1.35
@export var phase2_damage_mult: float = 1.20

var _attack_count: int = 0
var _attack_kind: String = "basic"  # "basic" | "slam" | "sweep"
var _is_slam: bool = false
var _phase: int = 1
var _slam_interval: int = 3
var _telegraph: MeshInstance3D = null
var _saved_hitbox_size: Vector3 = Vector3.ZERO
var _saved_hitbox_pos: Vector3 = Vector3.ZERO
var _saved_windup: float = 0.0
var _saved_active: float = 0.0
var _saved_damage: int = 0

func _ready() -> void:
	super._ready()
	_saved_windup = attack_windup
	_saved_active = attack_active_window
	_saved_damage = damage
	_slam_interval = phase1_slam_interval
	var box: BoxShape3D = attack_hitbox_shape.shape as BoxShape3D
	if box != null:
		_saved_hitbox_size = box.size
	_saved_hitbox_pos = attack_hitbox.position
	# Phase trigger: own hp_changed signal (declared on parent Zombie).
	hp_changed.connect(_check_phase)

func _check_phase(current_hp: int, max_hp: int) -> void:
	if _phase == 2 or max_hp <= 0:
		return
	if current_hp <= max_hp / 2:
		_enter_phase_2()

func _enter_phase_2() -> void:
	_phase = 2
	_slam_interval = phase2_slam_interval
	move_speed *= phase2_speed_mult
	_saved_damage = int(_saved_damage * phase2_damage_mult)
	damage = _saved_damage
	# Brief gold shockwave so the player FEELS the phase shift even without
	# a dedicated VFX — reuse HitSpark with a hot color at boss chest height.
	HitSpark.spawn(global_position + Vector3(0, 1.5, 0), get_tree().current_scene, Color(1.6, 1.2, 0.7))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("boss_roar")

func _set_state(new_state: int) -> void:
	# Decide attack flavor on the way INTO ATTACK; restore on the way OUT.
	# Pattern: basic / basic / slam / sweep / basic / charge / basic / summon
	# (every 8th). Slam interval shrinks in phase 2 for more pressure.
	if new_state == State.ATTACK and state != State.ATTACK:
		_attack_count += 1
		if _attack_count % 8 == 0:
			_begin_summon()
		elif _attack_count % _slam_interval == 0:
			_begin_slam()
		elif _attack_count % 6 == 0:
			_begin_charge()
		elif _attack_count % 4 == 0:
			_begin_sweep()
		else:
			_begin_basic()
	elif state == State.ATTACK and new_state != State.ATTACK:
		_end_attack()
	super._set_state(new_state)

func _begin_basic() -> void:
	_is_slam = false
	_attack_kind = "basic"
	attack_windup = _saved_windup
	attack_active_window = _saved_active
	damage = _saved_damage
	var box: BoxShape3D = attack_hitbox_shape.shape as BoxShape3D
	if box != null:
		box.size = _saved_hitbox_size
	attack_hitbox.position = _saved_hitbox_pos

func _begin_sweep() -> void:
	_is_slam = false
	_attack_kind = "sweep"
	attack_windup = SWEEP_WINDUP
	attack_active_window = SWEEP_ACTIVE
	damage = int(_saved_damage * sweep_damage_mult)
	var box: BoxShape3D = attack_hitbox_shape.shape as BoxShape3D
	if box != null:
		box.size = SWEEP_FORWARD_SIZE
	attack_hitbox.position = SWEEP_FORWARD_OFFSET
	_spawn_sweep_telegraph()

func _begin_charge() -> void:
	_is_slam = false
	_attack_kind = "charge"
	attack_windup = CHARGE_WINDUP
	attack_active_window = CHARGE_ACTIVE
	damage = int(_saved_damage * charge_damage_mult)
	var box: BoxShape3D = attack_hitbox_shape.shape as BoxShape3D
	if box != null:
		box.size = CHARGE_HITBOX_SIZE
	attack_hitbox.position = Vector3(0, 0.7, -1.0)
	_spawn_charge_telegraph()

func _begin_summon() -> void:
	_is_slam = false
	_attack_kind = "summon"
	# No hitbox for the summon itself — boss is busy spawning. Use slam-like
	# windup to read as a "big move", but no active damage from the boss.
	attack_windup = SUMMON_WINDUP
	attack_active_window = 0.05
	damage = _saved_damage  # restore in case prior attack stomped it
	var box: BoxShape3D = attack_hitbox_shape.shape as BoxShape3D
	if box != null:
		box.size = _saved_hitbox_size
	attack_hitbox.position = _saved_hitbox_pos
	# Telegraph: a teal ring on the ground (different color from the danger
	# slam) so the player knows it's not damaging — just a "back off" cue.
	_spawn_summon_telegraph()

func _spawn_summon_telegraph() -> void:
	if _telegraph != null and is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 2.6
	mesh.outer_radius = 3.0
	_telegraph.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 0.95, 0.85, 0.6)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 1.05, 0.95, 1)
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph.material_override = mat
	add_child(_telegraph)
	_telegraph.position = Vector3(0, 0.06, 0)
	_telegraph.scale = Vector3(0.2, 1, 0.2)
	var tw := create_tween()
	tw.tween_property(_telegraph, "scale", Vector3(1.0, 1, 1.0), SUMMON_WINDUP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _spawn_summons_now() -> void:
	if summon_zombie_scene == null:
		return
	var fwd := -model_container.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var positions := [
		global_position + right * SUMMON_OFFSET + fwd * 0.6,
		global_position - right * SUMMON_OFFSET + fwd * 0.6,
	]
	for pos in positions:
		var z: Node = summon_zombie_scene.instantiate()
		if z == null:
			continue
		z.set("fbx_path", SUMMON_FBX)
		z.set("hp", SUMMON_HP)
		z.set("damage", SUMMON_DMG)
		z.set("move_speed", SUMMON_SPEED)
		get_tree().current_scene.add_child(z)
		z.global_position = pos
		z.add_to_group("zombie")
		HitSpark.spawn(pos + Vector3(0, 1.0, 0), get_tree().current_scene, Color(0.55, 1.05, 0.95))

func _attack_tick(delta: float) -> void:
	# Special-case charge (forward dash) and summon (spawn adds at end of
	# windup). Everything else uses parent's generic windup→active→cool flow.
	if _attack_kind == "summon":
		velocity.x = move_toward(velocity.x, 0, 14.0)
		velocity.z = move_toward(velocity.z, 0, 14.0)
		attack_hitbox.monitoring = false
		# Ensure summons fire exactly once at the end of the windup.
		if _state_time >= attack_windup and not has_meta("_summons_done"):
			set_meta("_summons_done", true)
			_spawn_summons_now()
		if _state_time > attack_windup + 0.6:
			remove_meta("_summons_done")
			_attack_cd = attack_cooldown
			_set_state(State.CHASE)
		return
	if _attack_kind != "charge":
		super._attack_tick(delta)
		return
	# Face player throughout the windup so the charge tracks them.
	if _player != null and _state_time < attack_windup:
		var to_p := _player.global_position - global_position
		to_p.y = 0.0
		if to_p.length() > 0.01:
			_face(to_p.normalized(), delta)
	if _state_time < attack_windup:
		velocity.x = move_toward(velocity.x, 0, 14.0)
		velocity.z = move_toward(velocity.z, 0, 14.0)
		attack_hitbox.monitoring = false
	elif _state_time < attack_windup + attack_active_window:
		# Lunge along the model's locked-in facing direction.
		var fwd := -model_container.global_transform.basis.z
		fwd.y = 0
		fwd = fwd.normalized()
		velocity.x = fwd.x * CHARGE_SPEED
		velocity.z = fwd.z * CHARGE_SPEED
		attack_hitbox.monitoring = true
	else:
		velocity.x = move_toward(velocity.x, 0, 22.0)
		velocity.z = move_toward(velocity.z, 0, 22.0)
		attack_hitbox.monitoring = false
	if _state_time > attack_windup + attack_active_window + 0.4:
		_attack_cd = attack_cooldown
		_set_state(State.CHASE)

func _spawn_charge_telegraph() -> void:
	# Long forward stripe that scales out from the boss along its facing
	# axis. Indicates the dash corridor.
	if _telegraph != null and is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1.4, 7.0)
	_telegraph.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tc: Color = Color(1.5, 0.30, 0.20)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("telegraph_color"):
		tc = gs.telegraph_color()
	mat.albedo_color = Color(tc.r, tc.g, tc.b, 0.55)
	mat.emission_enabled = true
	mat.emission = tc
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph.material_override = mat
	add_child(_telegraph)
	_telegraph.position = Vector3(0, 0.06, -3.5)
	_telegraph.scale = Vector3(0.1, 1, 0.1)
	var tw := create_tween()
	tw.tween_property(_telegraph, "scale", Vector3(1.0, 1, 1.0), CHARGE_WINDUP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _begin_slam() -> void:
	_is_slam = true
	_attack_kind = "slam"
	attack_windup = SLAM_WINDUP
	attack_active_window = SLAM_ACTIVE
	damage = int(_saved_damage * slam_damage_mult)
	var box: BoxShape3D = attack_hitbox_shape.shape as BoxShape3D
	if box != null:
		box.size = Vector3(SLAM_RADIUS * 2.0, 1.6, SLAM_RADIUS * 2.0)
	attack_hitbox.position = Vector3(0, 0.6, 0)
	_spawn_telegraph()

func _end_attack() -> void:
	# Always tear down the telegraph + restore the basic hitbox so the next
	# CHASE/ATTACK cycle starts from a clean slate (also covers HIT/DEAD
	# interrupting a slam mid-windup).
	if _telegraph != null and is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = null
	_begin_basic()

func _spawn_telegraph() -> void:
	if _telegraph != null and is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = SLAM_RADIUS
	mesh.bottom_radius = SLAM_RADIUS
	mesh.height = 0.04
	_telegraph.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tc: Color = Color(1.5, 0.30, 0.20)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("telegraph_color"):
		tc = gs.telegraph_color()
	mat.albedo_color = Color(tc.r, tc.g, tc.b, 0.55)
	mat.emission_enabled = true
	mat.emission = tc
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph.material_override = mat
	add_child(_telegraph)
	_telegraph.position = Vector3(0, 0.06, 0)
	_telegraph.scale = Vector3(0.05, 1, 0.05)
	var tw := create_tween()
	tw.tween_property(_telegraph, "scale", Vector3(1.0, 1, 1.0), SLAM_WINDUP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _spawn_sweep_telegraph() -> void:
	# Forward rectangular slab in front of the boss — gold tint vs the
	# slam's red so the player can pattern-match the danger zone shape.
	if _telegraph != null and is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(SWEEP_FORWARD_SIZE.x, SWEEP_FORWARD_SIZE.z)
	_telegraph.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.78, 0.18, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(1.5, 1.05, 0.35, 1.0)
	mat.emission_energy_multiplier = 1.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph.material_override = mat
	add_child(_telegraph)
	# Plane is centered at the slab's midpoint relative to the boss.
	_telegraph.position = Vector3(SWEEP_FORWARD_OFFSET.x, 0.06, SWEEP_FORWARD_OFFSET.z)
	_telegraph.scale = Vector3(0.1, 1, 0.1)
	var tw := create_tween()
	tw.tween_property(_telegraph, "scale", Vector3(1.0, 1, 1.0), SWEEP_WINDUP).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
