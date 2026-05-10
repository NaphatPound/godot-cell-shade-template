extends CharacterBody3D

signal hp_changed(hp: int, max_hp: int)
signal stamina_changed(stamina: float, max_stamina: float)
signal resolve_changed(resolve: int, max_resolve: int)
signal died()
# Fired whenever the player actually loses HP (after parry/iframe filtering).
# `from_pos` is the world position of the source; HUD uses it to draw a
# directional arrow toward off-screen damage. Pass Vector3.ZERO if unknown.
signal damage_taken(from_pos: Vector3, amount: int)

const SPEED_WALK := 3.0
const SPEED_RUN := 6.0
const JUMP_VELOCITY := 5.5
const GRAVITY := 18.0
const MOVEMENT_EPSILON := 0.05
const TURN_RATE := 12.0

# Upgrade-modifiable caps (var, not const). Bonuses are applied in _ready
# from GameState.hp_level / sta_level. Damage upgrades feed combat_manager
# via GameState directly.
var MAX_HP: int = 100
var MAX_STAMINA: float = 100.0
const MAX_RESOLVE := 5

const STAMINA_REGEN := 25.0
const STAMINA_REGEN_DELAY := 0.6

const ATTACK_STAMINA_COST := 25.0
const DODGE_STAMINA_COST := 30.0
const SPRINT_STAMINA_DRAIN := 20.0

const DODGE_SPEED := 8.0
const DODGE_DURATION := 0.20
const DODGE_IFRAMES := 0.16

# Combo: pressing attack again within COMBO_WINDOW after a swing ends
# chains a free, slightly-stronger 2nd / 3rd swing without paying stamina.
const COMBO_WINDOW := 0.45
const COMBO_MAX_CHAIN := 3
const COMBO_DAMAGE_STEP := 0.18  # +18% per chain step (2nd = 1.18x, 3rd = 1.36x)

@onready var data_loader: Node = $DataLoader
@onready var combat_manager: Node = $CombatManager
@onready var model_container: Node3D = $ModelContainer
@onready var hurtbox: Area3D = $Hurtbox
@onready var camera_rig: Node3D = $CameraRig

var hp: int = MAX_HP
var stamina: float = MAX_STAMINA
var resolve: int = 0
var _stamina_drain_grace: float = 0.0

var is_attacking: bool = false
var is_dodging: bool = false
var is_invincible: bool = false
var is_parrying: bool = false

const PARRY_DAMAGE_MULT: float = 0.30
const PARRY_STAMINA_DRAIN: float = 18.0  # /s while held
var _dodge_time: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _dodge_trail_emitted: int = 0
var _was_on_floor: bool = true
var _was_attacking: bool = false
var _combo_window: float = 0.0
var _combo_count: int = 0  # 1 after first swing, 2 after second, ..., reset after window
var _footstep_acc: float = 0.0
var _wrath_trail_acc: float = 0.0

# WindZone (and other external pushers) accumulate per-physics-frame here.
# Zeroed inside _physics_process after being added to velocity, so a body
# that left a wind zone immediately stops being pushed.
var external_velocity: Vector3 = Vector3.ZERO

# Slip intensity, set by SlipZone areas (Glacier ice etc.). 0.0 = normal
# arcade controls, 1.0 = pure ice (very slow accel + very long deceleration).
var slip_intensity: float = 0.0

# Chargeable attack: hold attack > CHARGE_START to begin charging; release
# fires with a damage scale lerped between 1.0 (just-past-start) and 2.0
# (held CHARGE_FULL after start). A pure tap (< CHARGE_START) is the
# normal/combo swing.
const CHARGE_START: float = 0.20
const CHARGE_FULL: float = 0.85
const CHARGE_MAX_MULT: float = 2.0
const CHARGE_STAMINA_BONUS: float = 12.0  # extra stamina cost on a full release
var _attack_held: bool = false
var _attack_held_t: float = 0.0
var is_charging: bool = false
var _charge_cue_acc: float = 0.0

var lock_target: Node3D = null

# Mid-air slam: while airborne, pressing attack triggers a downward dive
# that ends in an AOE thump on landing. Costs stamina, gives brief i-frames
# during the descent, deals 60% of base damage in a 3 m radius on impact.
const SLAM_DOWN_SPEED := 28.0
const SLAM_RADIUS := 3.0
const SLAM_DAMAGE_RATIO := 0.60
const SLAM_STAMINA_COST := 35.0
var is_slamming: bool = false
# Slam-jump combo: a successful slam (any zombie killed in the AOE) refunds
# one mid-air jump for the next ~0.7s. Lets a skilled player chain
# slam → kill → re-launch → slam again across a clustered map.
var _free_jump_charges: int = 0
var _free_jump_time: float = 0.0
const FREE_JUMP_WINDOW: float = 0.7

func _ready() -> void:
	add_to_group("player")
	# Apply persistent upgrades from GameState before signaling the HUD.
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		# Class mult applies AFTER the rune-bought level bonus so a Vanguard
		# with HP+50 doesn't end up smaller than the additive math suggests.
		MAX_HP = int(round((100 + gs.hp_level * gs.HP_PER_LEVEL) * gs.class_hp_mult()))
		MAX_STAMINA = (100.0 + gs.sta_level * gs.STA_PER_LEVEL) * gs.class_sta_mult()
		# Daily GLASS — overrides MAX_HP to 1 regardless of upgrades/class.
		# Player-side dmg mult comes from daily_player_dmg_mult() in combat_manager.
		if gs.daily_active and gs.has_method("daily_modifier_id") and gs.daily_modifier_id() == "glass":
			MAX_HP = 1
	hp = MAX_HP
	stamina = MAX_STAMINA
	emit_signal("hp_changed", hp, MAX_HP)
	emit_signal("stamina_changed", stamina, MAX_STAMINA)
	emit_signal("resolve_changed", resolve, MAX_RESOLVE)

func _physics_process(delta: float) -> void:
	if hp <= 0:
		velocity = Vector3.ZERO
		move_and_slide()
		return

	# Cinematic freeze (boss intro etc.): keep gravity + sliding so we don't
	# float, but suppress every input-driven action.
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.cinematic_active:
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		velocity.x = move_toward(velocity.x, 0, SPEED_WALK)
		velocity.z = move_toward(velocity.z, 0, SPEED_WALK)
		move_and_slide()
		data_loader.play_role("idle")
		return

	_tick_stamina(delta)

	var pre_on_floor := is_on_floor()
	if not pre_on_floor:
		velocity.y -= GRAVITY * delta

	if is_dodging:
		_tick_dodge(delta)
		move_and_slide()
		# End dodge early on wall contact — without this, _tick_dodge re-applies
		# full dodge velocity into the wall each frame and pins the player there
		# for the rest of DODGE_DURATION.
		if is_dodging and is_on_wall():
			is_dodging = false
			velocity.x = 0
			velocity.z = 0
			_dodge_trail_emitted = 0
			if is_invincible:
				is_invincible = false
				hurtbox.set_deferred("monitoring", true)
		return

	# Mid-air slam: trigger when attack is pressed while airborne and not
	# already slamming. Sets a fast downward velocity and i-frames; resolves
	# on next floor contact.
	if not pre_on_floor and not is_slamming and not is_attacking and Input.is_action_just_pressed("attack") and stamina >= SLAM_STAMINA_COST:
		_start_slam()
	if is_slamming:
		_tick_slam(delta)
		move_and_slide()
		# is_on_floor() reads NEXT-frame state so we have to recheck here
		# rather than reuse pre_on_floor.
		if is_on_floor():
			_resolve_slam()
		return

	# Tick down the free-jump refund window from a slam kill.
	if _free_jump_time > 0.0:
		_free_jump_time = max(0.0, _free_jump_time - delta)
		if _free_jump_time <= 0.0:
			_free_jump_charges = 0

	var jumped := false
	if Input.is_action_just_pressed("jump") and (pre_on_floor or _free_jump_charges > 0):
		velocity.y = JUMP_VELOCITY
		jumped = true
		_sfx("jump")
		if not pre_on_floor:
			_free_jump_charges -= 1
			# Cyan puff under feet so the reprise jump reads as airborne, not
			# as a normal floor jump.
			HitSpark.spawn(global_position + Vector3(0, 0.2, 0), get_tree().current_scene, Color(0.55, 1.0, 0.65))

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Camera-relative movement: rotate the WASD vector by the camera rig's
	# yaw so W = "the direction the camera is looking", D = "to the camera's
	# right", etc. The Player CharacterBody3D itself never rotates — only
	# the camera rig does — so using `transform.basis` here would always
	# move along world axes and feel disconnected from the camera.
	var move_basis := Basis(Vector3.UP, camera_rig.rotation.y)
	var direction := (move_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var wants_run := Input.is_action_pressed("run") and stamina > 0.5
	var is_running := wants_run and direction.length() > 0.0
	var speed := SPEED_RUN if is_running else SPEED_WALK

	if Input.is_action_just_pressed("dodge") and pre_on_floor and stamina >= DODGE_STAMINA_COST:
		_start_dodge(direction)
	elif direction:
		# On ice (slip_intensity > 0) replace the snap velocity-set with an
		# acceleration-based ramp so the player can't pivot on a dime.
		if slip_intensity > 0.0:
			var accel: float = lerp(40.0, 5.0, slip_intensity)
			velocity.x = move_toward(velocity.x, direction.x * speed, accel * delta)
			velocity.z = move_toward(velocity.z, direction.z * speed, accel * delta)
		else:
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
		var target_yaw := atan2(direction.x, direction.z)
		# Turn rate also slows on ice so spinning doesn't escape the inertia.
		var turn_mult: float = lerp(1.0, 0.45, slip_intensity)
		model_container.rotation.y = lerp_angle(model_container.rotation.y, target_yaw, TURN_RATE * turn_mult * delta)
		if is_running:
			_drain_stamina(SPRINT_STAMINA_DRAIN * delta)
	else:
		# Decel step shrinks on ice — releasing input means a long glide.
		var decel: float = SPEED_WALK * lerp(1.0, 0.18, slip_intensity)
		velocity.x = move_toward(velocity.x, 0, decel)
		velocity.z = move_toward(velocity.z, 0, decel)

	# Lock-on faces the player toward the target on top of input rotation.
	if lock_target != null and is_instance_valid(lock_target):
		var to_t := lock_target.global_position - global_position
		to_t.y = 0.0
		if to_t.length() > 0.05:
			var t_yaw := atan2(to_t.x, to_t.z)
			model_container.rotation.y = lerp_angle(model_container.rotation.y, t_yaw, TURN_RATE * 0.6 * delta)

	# Tick combo window down; reset chain when it expires (and we're not still
	# in an attack — `is_attacking` keeps the window from auto-resetting
	# during the swing itself).
	if _was_attacking and not is_attacking:
		_combo_window = COMBO_WINDOW
	_was_attacking = is_attacking
	_combo_window = max(0.0, _combo_window - delta)
	if not is_attacking and _combo_window <= 0.0:
		_combo_count = 0

	# Parry: hold heavy_attack to enter a defensive stance. Drains stamina,
	# reduces incoming damage 70%, reflects projectiles back. Cancelled by
	# attack/dodge or out of stamina.
	var wants_parry := Input.is_action_pressed("heavy_attack") and stamina > 0.0 and not is_attacking and not is_dodging and pre_on_floor
	if wants_parry:
		if not is_parrying:
			is_parrying = true
			# Slight backwards lean so the stance reads visually.
			var lean := create_tween()
			lean.tween_property(model_container, "rotation:x", 0.18, 0.12)
		_drain_stamina(PARRY_STAMINA_DRAIN * delta)
	elif is_parrying:
		is_parrying = false
		var unlean := create_tween()
		unlean.tween_property(model_container, "rotation:x", 0.0, 0.18)

	# Track attack hold state for the charge mechanic.
	if Input.is_action_just_pressed("attack") and not is_attacking and not is_parrying:
		_attack_held = true
		_attack_held_t = 0.0
		is_charging = false
	if _attack_held:
		_attack_held_t += delta
		if _attack_held_t >= CHARGE_START and not is_charging:
			is_charging = true
	# Charge cue: gold particle puff at chest, cadence shrinks as charge fills.
	if is_charging:
		_charge_cue_acc += delta
		var ct: float = clamp((_attack_held_t - CHARGE_START) / (CHARGE_FULL - CHARGE_START), 0.0, 1.0)
		var interval: float = lerp(0.20, 0.06, ct)
		if _charge_cue_acc >= interval:
			_charge_cue_acc = 0.0
			# Hotter color as charge fills.
			var hot: Color = Color(1.2 + ct * 0.6, 1.0 + ct * 0.25, 0.45 + ct * 0.30)
			HitSpark.spawn(global_position + Vector3(0, 1.1, 0), get_tree().current_scene, hot)
	else:
		_charge_cue_acc = 0.0

	# Wrath trailing ember — small orange spark behind player while the
	# Wrath buff is active. Tied to movement so a runner leaves a thicker trail.
	if gs != null and gs.wrath_seconds_left > 0.0:
		_wrath_trail_acc += delta * (1.0 + Vector2(velocity.x, velocity.z).length() * 0.18)
		if _wrath_trail_acc >= 0.08:
			_wrath_trail_acc = 0.0
			var foot := global_position + Vector3(randf_range(-0.25, 0.25), 0.15, randf_range(-0.25, 0.25))
			HitSpark.spawn(foot, get_tree().current_scene, Color(1.45, 0.55, 0.18))
	else:
		_wrath_trail_acc = 0.0
	if _attack_held and Input.is_action_just_released("attack") and not is_attacking:
		var attack_anim: String = data_loader.get_animation_for_role("attack_1")
		if attack_anim != "":
			var charge_factor: float = 1.0
			if is_charging:
				var ct: float = clamp((_attack_held_t - CHARGE_START) / (CHARGE_FULL - CHARGE_START), 0.0, 1.0)
				charge_factor = lerp(1.0, CHARGE_MAX_MULT, ct)
			# Charged release breaks combo (it IS a heavy single hit).
			var is_combo := (not is_charging) and _combo_window > 0.0 and _combo_count < COMBO_MAX_CHAIN
			var stamina_cost: float = ATTACK_STAMINA_COST + (CHARGE_STAMINA_BONUS if is_charging else 0.0)
			if is_combo or stamina >= stamina_cost:
				is_attacking = true
				if is_combo:
					_combo_count += 1
				else:
					_combo_count = 1
					_drain_stamina(stamina_cost)
				_combo_window = 0.0
				var heavy := (not is_combo) and (resolve >= MAX_RESOLVE)
				var combo_mult: float = 1.0 + (_combo_count - 1) * COMBO_DAMAGE_STEP
				combat_manager.start_attack(attack_anim, heavy, combo_mult * charge_factor)
				# Charge release lunge: a strong forward push so the heavy
				# hit lands in motion. Scales with charge_factor over 1.0.
				if is_charging and charge_factor > 1.05:
					var fwd := -model_container.global_transform.basis.z
					fwd.y = 0
					fwd = fwd.normalized()
					var lunge: float = lerp(3.0, 7.0, clamp((charge_factor - 1.0) / (CHARGE_MAX_MULT - 1.0), 0.0, 1.0))
					velocity.x = fwd.x * lunge
					velocity.z = fwd.z * lunge
				if heavy:
					resolve = 0
					emit_signal("resolve_changed", resolve, MAX_RESOLVE)
		_attack_held = false
		is_charging = false

	# External pushes (wind zones, antigrav, etc.) layer on top of input
	# velocity. Y is included so AntigravZone can lift the player upward
	# faster than gravity pulls them down.
	velocity.x += external_velocity.x
	velocity.z += external_velocity.z
	velocity.y += external_velocity.y
	external_velocity = Vector3.ZERO
	move_and_slide()
	var post_on_floor := is_on_floor()
	_update_animation_state(post_on_floor, direction, is_running, jumped)
	_was_on_floor = post_on_floor
	# Footsteps — interval scales with planar speed; only on floor + moving.
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	if post_on_floor and planar_speed > 0.5 and not is_attacking:
		_footstep_acc += delta
		var step_interval: float = 0.36 if is_running else 0.52
		if _footstep_acc >= step_interval:
			_footstep_acc = 0.0
			_sfx("step")
	else:
		_footstep_acc = 0.0

func _tick_stamina(delta: float) -> void:
	_stamina_drain_grace = max(_stamina_drain_grace - delta, 0.0)
	if _stamina_drain_grace <= 0.0 and stamina < MAX_STAMINA:
		stamina = min(MAX_STAMINA, stamina + STAMINA_REGEN * delta)
		emit_signal("stamina_changed", stamina, MAX_STAMINA)

func _drain_stamina(amount: float) -> void:
	# Marrow Draught relic discounts every stamina cost while active.
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("marrow_stamina_mult"):
		amount *= gs.marrow_stamina_mult()
	stamina = max(0.0, stamina - amount)
	_stamina_drain_grace = STAMINA_REGEN_DELAY
	emit_signal("stamina_changed", stamina, MAX_STAMINA)

func _start_dodge(direction: Vector3) -> void:
	if direction.length() < 0.01:
		direction = -model_container.global_transform.basis.z
		direction.y = 0
		direction = direction.normalized()
	is_dodging = true
	is_invincible = true
	_dodge_time = 0.0
	_dodge_dir = direction
	_drain_stamina(DODGE_STAMINA_COST)
	hurtbox.set_deferred("monitoring", false)
	_sfx("dodge")
	# Snap-face the model toward the dodge direction so the roll tracks the
	# travel axis (otherwise lerp_angle catches up too late and the roll
	# looks sideways).
	model_container.rotation.y = atan2(direction.x, direction.z)
	# Procedural roll — pitch the model_container around its local X axis
	# through a full 360° during the dodge. player_controller's yaw lerp
	# only touches rotation.y, so this rotation.x tween doesn't fight it.
	var roll := create_tween()
	roll.tween_property(model_container, "rotation:x", -TAU, DODGE_DURATION).from(0.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	roll.tween_callback(func(): model_container.rotation.x = 0.0)

func _tick_dodge(delta: float) -> void:
	_dodge_time += delta
	velocity.x = _dodge_dir.x * DODGE_SPEED
	velocity.z = _dodge_dir.z * DODGE_SPEED
	var k: int = int(_dodge_time / 0.085)
	if k > _dodge_trail_emitted:
		_dodge_trail_emitted = k
		# Dodge trail color encodes the cardinal direction the player rolled
		# in CAMERA-LOCAL space: forward = cyan, back = magenta, right = amber,
		# left = teal. Helps replays read the dodge direction at a glance.
		HitSpark.spawn(global_position + Vector3(0, 0.4, 0), get_tree().current_scene, _dodge_trail_color())
	# Aether Veil consumable extends the i-frame window (default 0.25s).
	var iframe_window: float = DODGE_IFRAMES
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("veil_iframe_mult"):
		iframe_window *= gs.veil_iframe_mult()
	if gs != null and gs.has_method("class_dodge_iframe_mult"):
		iframe_window *= gs.class_dodge_iframe_mult()
	if _dodge_time >= iframe_window and is_invincible:
		is_invincible = false
		hurtbox.set_deferred("monitoring", true)
	if _dodge_time >= DODGE_DURATION:
		is_dodging = false
		velocity.x = 0
		velocity.z = 0
		_dodge_trail_emitted = 0

func _dodge_trail_color() -> Color:
	# Project _dodge_dir onto the camera-rig basis to figure out which
	# cardinal axis dominates. Falls back to cyan if the dodge had no
	# horizontal component (shouldn't happen, but safe).
	if camera_rig == null or _dodge_dir.length() < 0.01:
		return Color(0.55, 0.95, 1.0)
	var basis := Basis(Vector3.UP, camera_rig.rotation.y)
	var local := basis.inverse() * _dodge_dir
	if abs(local.z) > abs(local.x):
		# Camera-forward is -Z, so negative local.z = forward dodge.
		return Color(0.55, 0.95, 1.0) if local.z < 0.0 else Color(1.30, 0.50, 1.30)
	return Color(1.30, 0.92, 0.42) if local.x > 0.0 else Color(0.45, 1.10, 0.85)

func _update_animation_state(on_floor: bool, direction: Vector3, is_running: bool, jumped: bool) -> void:
	if is_attacking:
		return
	if not on_floor:
		if jumped or not _was_on_floor:
			data_loader.play_role("jump")
		return
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var moving := direction.length() > 0.0 and planar_speed > MOVEMENT_EPSILON
	if moving:
		var role := "run" if is_running else "walk"
		if not data_loader.play_role(role):
			var fallback := "walk" if role == "run" else "run"
			if not data_loader.play_role(fallback):
				data_loader.play_role("idle")
	else:
		data_loader.play_role("idle")

func _start_slam() -> void:
	is_slamming = true
	is_invincible = true
	hurtbox.set_deferred("monitoring", false)
	_drain_stamina(SLAM_STAMINA_COST)
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = -SLAM_DOWN_SPEED
	# Cyan trail as the player streaks down — distinct from gold charge cue.
	HitSpark.spawn(global_position + Vector3(0, 1.0, 0), get_tree().current_scene, Color(0.55, 0.95, 1.45))
	_sfx("dodge")

func _tick_slam(_delta: float) -> void:
	# Maintain dive speed regardless of gravity so the slam feels committed.
	velocity.y = -SLAM_DOWN_SPEED
	# Subtle particle trail every few frames during the dive.
	if randf() < 0.35:
		HitSpark.spawn(global_position + Vector3(randf_range(-0.2, 0.2), 0.6, randf_range(-0.2, 0.2)), get_tree().current_scene, Color(0.55, 0.95, 1.45))

func _resolve_slam() -> void:
	is_slamming = false
	is_invincible = false
	hurtbox.set_deferred("monitoring", true)
	# AOE damage check around the player's foot.
	var gs := get_node_or_null("/root/GameState")
	var base_dmg: int = 22 + (gs.dmg_level * gs.DMG_PER_LEVEL if gs != null else 0)
	var class_dmg: float = gs.class_dmg_mult() if gs != null and gs.has_method("class_dmg_mult") else 1.0
	var dmg: int = int(round(float(base_dmg) * SLAM_DAMAGE_RATIO * class_dmg))
	var killed_count: int = 0
	for z in get_tree().get_nodes_in_group("zombie"):
		if not (z is Zombie):
			continue
		var zz := z as Zombie
		if zz.state == Zombie.State.DEAD:
			continue
		if zz.global_position.distance_to(global_position) <= SLAM_RADIUS:
			var kb_dir: Vector3 = (zz.global_position - global_position)
			kb_dir.y = 0.0
			if kb_dir.length() > 0.01:
				kb_dir = kb_dir.normalized()
			var hp_before: int = zz.hp
			zz.take_damage(dmg, kb_dir, 6.0)
			# `take_damage` flips state to DEAD when hp drops to 0 — counting
			# the actual transition is more accurate than just "had hp before"
			# (zombies hit while already in HIT may not enter DEAD this frame).
			if hp_before > 0 and (zz.state == Zombie.State.DEAD or zz.hp <= 0):
				killed_count += 1
	# Slam-jump refund: any kills within the radius give the player one mid-
	# air jump for the next 0.7s, encouraging chained slam plays.
	if killed_count > 0:
		_free_jump_charges = 1
		_free_jump_time = FREE_JUMP_WINDOW
		var gs2 := get_node_or_null("/root/GameState")
		if gs2 != null:
			gs2.notify("REPRISE · free jump", Color(0.55, 1.0, 0.65))
	# Visual + audio impact ring.
	for i in 8:
		var ang: float = (float(i) / 8.0) * TAU
		var p := global_position + Vector3(cos(ang) * SLAM_RADIUS, 0.3, sin(ang) * SLAM_RADIUS)
		HitSpark.spawn(p, get_tree().current_scene, Color(1.40, 0.85, 0.45))
	_sfx("heavy_hit")
	# Camera shake — rig owns the shake helper, same hook combat_manager uses.
	if camera_rig != null and camera_rig.has_method("shake"):
		camera_rig.shake(0.22)

func take_damage(amount: int, from_pos: Vector3 = Vector3.ZERO) -> void:
	if hp <= 0:
		return
	# Perfect-dodge: an attack landed on us while dodge i-frames were
	# active. Reward +1 Resolve and play the parry SFX so the player feels
	# the timing payoff. Then bail before any damage applies.
	if is_invincible:
		if is_dodging and resolve < MAX_RESOLVE:
			resolve += 1
			emit_signal("resolve_changed", resolve, MAX_RESOLVE)
			HitSpark.spawn(global_position + Vector3(0, 1.2, 0), get_tree().current_scene, Color(1.5, 1.15, 0.55))
			_sfx("parry")
		return
	# Parry mitigates 70% AND fires a quick gold spark + a metallic clang so
	# the player can hear the timing landed. Stamina cost paid per-frame.
	if is_parrying:
		amount = int(round(float(amount) * PARRY_DAMAGE_MULT))
		HitSpark.spawn(global_position + Vector3(0, 1.2, 0), get_tree().current_scene, Color(1.5, 1.15, 0.55))
		_sfx("parry")
	hp = max(0, hp - amount)
	emit_signal("hp_changed", hp, MAX_HP)
	if from_pos != Vector3.ZERO:
		emit_signal("damage_taken", from_pos, amount)
	# Damage flash on every cel-shaded mesh in the model.
	for child in model_container.get_children():
		CelShadeApplier.set_damage_flash(child, 0.7)
		var tw := create_tween()
		tw.tween_method(_apply_flash.bind(child), 0.7, 0.0, 0.25)
	# Danger spark at chest height — color flips to magenta in colorblind mode.
	var dc: Color = Color(1.6, 0.4, 0.35)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("danger_color"):
		dc = gs.danger_color()
	HitSpark.spawn(global_position + Vector3(0, 1.1, 0), get_tree().current_scene, dc)
	_sfx("hurt")
	if hp <= 0:
		_sfx("death")
		# Death resets the boss kill streak. (gs declared above this block.)
		if gs != null and gs.has_method("reset_boss_streak"):
			gs.reset_boss_streak()
		if gs != null and gs.has_method("record_death"):
			gs.record_death()
		emit_signal("died")

func _apply_flash(v: float, root: Node) -> void:
	if is_instance_valid(root):
		CelShadeApplier.set_damage_flash(root, v)

func _sfx(name: String) -> void:
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null and sfx.has_method("play"):
		sfx.play(name)

func register_hit_landed() -> void:
	# Called by combat_manager when a swing connects with a zombie.
	# Sync relic doubles the per-hit fill while active.
	var add: int = 1
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("sync_resolve_mult"):
		add = gs.sync_resolve_mult()
	resolve = min(MAX_RESOLVE, resolve + add)
	emit_signal("resolve_changed", resolve, MAX_RESOLVE)

func heal(hp_amount: int, stamina_amount: float) -> void:
	# Called by HealOrb on pickup.
	hp = min(MAX_HP, hp + hp_amount)
	stamina = min(MAX_STAMINA, stamina + stamina_amount)
	emit_signal("hp_changed", hp, MAX_HP)
	emit_signal("stamina_changed", stamina, MAX_STAMINA)

func reset_to_full() -> void:
	hp = MAX_HP
	stamina = MAX_STAMINA
	resolve = 0
	emit_signal("hp_changed", hp, MAX_HP)
	emit_signal("stamina_changed", stamina, MAX_STAMINA)
	emit_signal("resolve_changed", resolve, MAX_RESOLVE)
