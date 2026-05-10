extends CharacterBody3D
class_name Zombie

signal died(zombie: Zombie)
signal damage_dealt_to_player(amount: int)
signal hp_changed(hp: int, max_hp: int)

enum State { IDLE, CHASE, ATTACK, HIT, DEAD }

@export var fbx_path: String = "res://assets/zombies/Zombiegirl W Kurniawan.fbx"
@export var hp: int = 60
@export var damage: int = 15
@export var move_speed: float = 2.5
@export var aggro_range: float = 15.0
@export var deaggro_range: float = 22.0
@export var attack_range: float = 1.7
@export var attack_cooldown: float = 1.6
@export var attack_windup: float = 0.45
@export var attack_active_window: float = 0.2
@export var palette: Dictionary = {
	# Default zombie palette: NO tint so the FBX texture (Mixamo's bundled
	# zombie skin/clothing maps) shows through. The shadow/mid/lit ramp
	# below stays close to neutral with a small cool/sickly bias to read
	# as "undead" without overriding the texture's hue.
	"shadow": Color(0.45, 0.50, 0.48, 1.0),
	"mid": Color(0.78, 0.82, 0.78, 1.0),
	"lit": Color(1.0, 1.0, 0.98, 1.0),
	"rim_strength": 0.45,
}

const GRAVITY := 18.0
const TURN_RATE := 8.0

@onready var model_container: Node3D = $ModelContainer
@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var attack_hitbox: Area3D = $AttackHitbox
@onready var attack_hitbox_shape: CollisionShape3D = $AttackHitbox/CollisionShape3D

var state: State = State.IDLE
var _state_time: float = 0.0
var _attack_cd: float = 0.0
var _hit_stun: float = 0.0
var _player: Node3D = null
var _anim_player: AnimationPlayer = null
var _model_root: Node3D = null
var _max_hp: int = 0  # snapshot of starting hp; survives take_damage decrements
var _animation_roles := {
	"idle": "",
	"walk": "",
	"attack": "",
	"death": "",
}

const MAX_LIVE_NON_BOSS: int = 14

func _ready() -> void:
	# Live-zombie cap: bosses are exempt; everyone else gets dropped if the
	# scene already has too many. Prevents Abyss high rounds + Garden of
	# Trials + summons from compounding into stutters.
	if not is_in_group("boss"):
		var alive: int = 0
		for z in get_tree().get_nodes_in_group("zombie"):
			if z == self or z.is_in_group("boss"):
				continue
			if z is Zombie and (z as Zombie).state == Zombie.State.DEAD:
				continue
			alive += 1
		if alive >= MAX_LIVE_NON_BOSS:
			queue_free()
			return
	# Apply difficulty multiplier BEFORE we snapshot _max_hp so the boss bar
	# and all clamping use the actual modified value.
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		hp = int(round(hp * gs.difficulty_hp_mult() * gs.arena_hp_mult() * gs.daily_hp_mult()))
		damage = int(round(damage * gs.difficulty_dmg_mult() * gs.arena_dmg_mult() * gs.daily_dmg_mult()))
		# Daily SWIFT modifier shifts move_speed.
		if gs.daily_active and gs.daily_speed_mult() != 1.0:
			move_speed = move_speed * gs.daily_speed_mult()
	_max_hp = hp
	_load_model()
	_resolve_animation_player()
	_map_animation_roles()
	_play_role("idle")
	attack_hitbox.monitoring = false
	attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)
	emit_signal("hp_changed", hp, _max_hp)
	# Find the player by group; arena scenes register the player into "player".
	await get_tree().process_frame
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		_player = players[0]

func _load_model() -> void:
	if not ResourceLoader.exists(fbx_path):
		push_warning("Zombie FBX missing: %s" % fbx_path)
		return
	var packed := load(fbx_path)
	if not (packed is PackedScene):
		return
	_model_root = packed.instantiate()
	model_container.add_child(_model_root)
	# Scale-down: Mixamo FBX exports come in centimeters; Godot applies the
	# import preset's scale (default 0.01) automatically, so no further scale
	# is set here. If a specific zombie looks oversized at runtime we tune
	# its individual import preset rather than scaling at the scene root.
	CelShadeApplier.apply(_model_root, palette)

func _resolve_animation_player() -> void:
	if _model_root == null:
		return
	var found := _model_root.find_child("AnimationPlayer", true, false)
	if found is AnimationPlayer:
		_anim_player = found

func _map_animation_roles() -> void:
	if _anim_player == null:
		return
	# Heuristic: pick the first animation whose name contains the role keyword.
	# Mixamo zombie FBX clip names include "Zombie Idle", "Zombie Walk",
	# "Zombie Attack", "Zombie Death" / "Dying" — case-insensitive match.
	var all_names: Array = []
	for lib_name in _anim_player.get_animation_library_list():
		var lib: AnimationLibrary = _anim_player.get_animation_library(lib_name)
		for anim_name in lib.get_animation_list():
			var qualified: String = String(anim_name) if String(lib_name) == "" else "%s/%s" % [String(lib_name), String(anim_name)]
			all_names.append(qualified)
	for role in _animation_roles.keys():
		_animation_roles[role] = _find_anim_for(all_names, role)
	# Last-resort: if attack didn't match any keyword, reuse idle to at least
	# keep the rig from snapping back to bind during the attack window.
	if _animation_roles["attack"] == "":
		_animation_roles["attack"] = _animation_roles["idle"]

func _find_anim_for(names: Array, role: String) -> String:
	var keywords := {
		"idle": ["idle"],
		"walk": ["walk", "run"],
		"attack": ["attack", "punch", "swing", "bite"],
		"death": ["death", "dying", "die"],
	}
	for kw in keywords.get(role, [role]):
		for n in names:
			if String(n).to_lower().contains(kw):
				return n
	return ""

func _play_role(role: String, blend: float = 0.15) -> bool:
	if _anim_player == null:
		return false
	var name: String = _animation_roles.get(role, "")
	if name == "":
		return false
	if not _anim_player.has_animation(name):
		return false
	if _anim_player.current_animation == name and _anim_player.is_playing():
		return true
	_anim_player.play(name, blend)
	return true

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	_attack_cd = max(_attack_cd - delta, 0.0)
	_hit_stun = max(_hit_stun - delta, 0.0)
	_state_time += delta

	match state:
		State.IDLE:
			_idle_tick()
		State.CHASE:
			_chase_tick(delta)
		State.ATTACK:
			_attack_tick(delta)
		State.HIT:
			velocity.x = move_toward(velocity.x, 0, 5.0)
			velocity.z = move_toward(velocity.z, 0, 5.0)
			if _hit_stun <= 0.0:
				_set_state(State.CHASE)

	move_and_slide()

func _idle_tick() -> void:
	if _player == null:
		return
	var d := global_position.distance_to(_player.global_position)
	if d < aggro_range:
		_set_state(State.CHASE)

func _chase_tick(delta: float) -> void:
	if _player == null:
		return
	var d := global_position.distance_to(_player.global_position)
	if d > deaggro_range:
		_set_state(State.IDLE)
		return
	if d <= attack_range and _attack_cd <= 0.0:
		_set_state(State.ATTACK)
		return
	# Pathing — fall back to direct vector if NavigationAgent3D has no map yet.
	nav.target_position = _player.global_position
	var next_pos: Vector3 = nav.get_next_path_position()
	var to_next := next_pos - global_position
	to_next.y = 0.0
	if to_next.length() < 0.01:
		to_next = _player.global_position - global_position
		to_next.y = 0.0
	var dir := to_next.normalized()
	velocity.x = dir.x * move_speed
	velocity.z = dir.z * move_speed
	_face(dir, delta)
	_play_role("walk")

func _attack_tick(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 8.0)
	velocity.z = move_toward(velocity.z, 0, 8.0)
	if _player != null:
		var to_player := _player.global_position - global_position
		to_player.y = 0.0
		if to_player.length() > 0.01:
			_face(to_player.normalized(), delta)
	# Time-windowed hitbox: enable monitoring during the active slice only.
	if _state_time >= attack_windup and _state_time <= attack_windup + attack_active_window:
		attack_hitbox.monitoring = true
	else:
		attack_hitbox.monitoring = false
	if _state_time > attack_windup + attack_active_window + 0.4:
		_attack_cd = attack_cooldown
		_set_state(State.CHASE)

func _face(dir: Vector3, delta: float) -> void:
	var target_yaw := atan2(dir.x, dir.z)
	model_container.rotation.y = lerp_angle(model_container.rotation.y, target_yaw, TURN_RATE * delta)

func _set_state(new_state: State) -> void:
	if new_state == state:
		return
	state = new_state
	_state_time = 0.0
	match new_state:
		State.IDLE: _play_role("idle")
		State.CHASE: _play_role("walk")
		State.ATTACK: _play_role("attack")
		State.HIT: _play_role("idle")
		State.DEAD:
			_play_role("death")
			attack_hitbox.monitoring = false
			set_collision_layer_value(3, false)
			emit_signal("died", self)
			# Drop runes proportional to the zombie's max HP, with a small
			# floor so even fragile mobs are worth a sliver of progress.
			# Bosses (group "boss") get a 5x bonus.
			var rune_award: int = max(4, int(_max_hp / 6))
			var is_boss: bool = is_in_group("boss")
			if is_boss:
				rune_award *= 5
			var gs := get_node_or_null("/root/GameState")
			if gs != null:
				rune_award = int(round(rune_award * gs.difficulty_rune_mult() * gs.arena_rune_mult() * gs.daily_streak_rune_mult()))
				if is_boss:
					# Multiply by streak BEFORE registering so the new
					# streak's bonus applies to the NEXT kill, not this one.
					rune_award = int(round(rune_award * gs.boss_streak_mult()))
					gs.register_boss_kill()
				# Lifetime kill tally for the AchievementsPanel header.
				if gs.has_method("record_kill"):
					gs.record_kill(is_boss)
				# Catalyst doubles the per-kill payout for the next N kills.
				if gs.catalyst_kills_left > 0:
					rune_award = int(round(rune_award * gs.catalyst_rune_mult()))
					gs.consume_catalyst_charge()
				gs.add_runes(rune_award)
			# Fade out & free.
			var tween := create_tween()
			tween.tween_interval(2.5)
			tween.tween_callback(queue_free)

func take_damage(amount: int, knockback_dir: Vector3 = Vector3.ZERO, knockback_strength: float = 0.0) -> void:
	if state == State.DEAD:
		return
	hp -= amount
	emit_signal("hp_changed", max(0, hp), _max_hp)
	if _model_root != null:
		CelShadeApplier.set_damage_flash(_model_root, 0.6)
		var tw := create_tween()
		tw.tween_method(_apply_flash, 0.6, 0.0, 0.18)
	# Knockback impulse — only the heavy/charged player swings pass it.
	# Bosses are too heavy to push around (~half effect).
	if knockback_strength > 0.0 and knockback_dir.length() > 0.01:
		var dir: Vector3 = knockback_dir.normalized()
		var resist: float = 0.5 if is_in_group("boss") else 1.0
		velocity.x = dir.x * knockback_strength * resist
		velocity.z = dir.z * knockback_strength * resist
	if hp <= 0:
		_set_state(State.DEAD)
	else:
		_hit_stun = 0.25
		_set_state(State.HIT)

func _apply_flash(v: float) -> void:
	if _model_root != null:
		CelShadeApplier.set_damage_flash(_model_root, v)

func _on_attack_hitbox_body_entered(body: Node) -> void:
	# Only damage things on the player layer (mask 2). Hitbox monitor mask
	# is configured in Zombie.tscn.
	if body == self:
		return
	if body.has_method("take_damage") and body.is_in_group("player"):
		body.take_damage(damage, global_position)
		emit_signal("damage_dealt_to_player", damage)
		# Disable the hitbox immediately so the same swing can't double-hit.
		attack_hitbox.monitoring = false
