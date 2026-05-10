extends Node

# Player melee combat. Bone-attached Area3D hitbox driven by the animation
# clip's hand bone, time-windowed via `start_time_sec` / `end_time_sec` from
# character_config.hitboxes. On overlap with a zombie CharacterBody3D
# (collision layer 4 = bit3), deals damage and notifies the player so
# Resolve can build.

const BASE_DAMAGE := 22
const HEAVY_MULT := 1.7

@onready var data_loader: Node = get_parent().get_node("DataLoader")
@onready var player: Node = get_parent()

var hitbox_area: Area3D
var hitbox_shape: CollisionShape3D
var current_hitbox: Dictionary = {}
var attack_timer: float = 0.0
var attack_active: bool = false
var bone_attach: BoneAttachment3D = null
var _heavy: bool = false
var _combo_mult: float = 1.0  # extra damage scalar from combo chain (1.0 = first hit)
var _hit_zombies: Array = []  # per-swing dedup so one swing can't double-hit

func _ready() -> void:
	hitbox_area = Area3D.new()
	# Hitbox is on the player's damage-source layer and looks for zombie
	# bodies on layer 3 (bit2 = mask 4).
	hitbox_area.collision_layer = 8
	hitbox_area.collision_mask = 4
	hitbox_area.monitoring = false
	hitbox_area.monitorable = true
	hitbox_shape = CollisionShape3D.new()
	hitbox_shape.shape = BoxShape3D.new()
	hitbox_area.add_child(hitbox_shape)
	add_child(hitbox_area)
	hitbox_area.body_entered.connect(_on_body_entered)

func start_attack(animation_name: String, heavy: bool = false, combo_mult: float = 1.0) -> void:
	_heavy = heavy
	_combo_mult = combo_mult
	_hit_zombies.clear()
	current_hitbox = {}
	for hb in data_loader.get_hitboxes():
		if hb.get("animation_name", "") == animation_name:
			current_hitbox = hb
			break
	var anim_player: AnimationPlayer = data_loader.get_animation_player()
	if current_hitbox.is_empty():
		if anim_player and anim_player.has_animation(animation_name):
			anim_player.play(animation_name)
			anim_player.animation_finished.connect(_on_no_hitbox_anim_finished, CONNECT_ONE_SHOT)
		else:
			player.is_attacking = false
		return
	_apply_hitbox_shape(current_hitbox, heavy)
	_attach_to_bone(current_hitbox.get("bone_attachment", ""))
	attack_timer = 0.0
	attack_active = true
	if anim_player and anim_player.has_animation(animation_name):
		anim_player.play(animation_name)

func _on_no_hitbox_anim_finished(_anim_name: StringName) -> void:
	player.is_attacking = false

func _apply_hitbox_shape(hb: Dictionary, heavy: bool) -> void:
	var extents: Dictionary = hb.get("hitbox_data", {}).get("box_extents", {"x":0.3,"y":0.3,"z":0.3})
	var offset: Dictionary = hb.get("hitbox_data", {}).get("box_offset", {"x":0.0,"y":0.0,"z":0.0})
	var scale_factor := 1.2 if heavy else 1.0
	(hitbox_shape.shape as BoxShape3D).size = Vector3(extents.x * 2.0, extents.y * 2.0, extents.z * 2.0) * scale_factor
	hitbox_shape.position = Vector3(offset.x, offset.y, offset.z)

func _attach_to_bone(bone_name: String) -> void:
	if bone_name == "":
		return
	var skeleton: Skeleton3D = _find_skeleton(player)
	if skeleton == null:
		return
	var idx := skeleton.find_bone(bone_name)
	if idx < 0:
		# Bone not on this rig (e.g., character00.fbx uses non-Mixamo names).
		# Park the hitbox in front of the player at chest height so the
		# attack still lands instead of failing silently.
		_park_hitbox_in_front()
		return
	if hitbox_area.get_parent() != null:
		hitbox_area.get_parent().remove_child(hitbox_area)
	if bone_attach != null and is_instance_valid(bone_attach):
		bone_attach.queue_free()
	bone_attach = BoneAttachment3D.new()
	bone_attach.bone_name = bone_name
	skeleton.add_child(bone_attach)
	bone_attach.add_child(hitbox_area)

func _park_hitbox_in_front() -> void:
	if hitbox_area.get_parent() != null:
		hitbox_area.get_parent().remove_child(hitbox_area)
	# Re-parent to the player's ModelContainer so the hitbox follows the
	# model's facing yaw. Forward is local -Z for an unrotated child of a
	# Mixamo-derived rig (player_controller already rotates ModelContainer).
	var model_container: Node3D = player.get_node_or_null("ModelContainer")
	var anchor: Node3D = model_container if model_container != null else player
	anchor.add_child(hitbox_area)
	hitbox_area.transform = Transform3D.IDENTITY
	hitbox_area.position = Vector3(0, 1.0, -1.1)
	# Override hitbox shape with a sane, character-scale box; the Mixamo
	# extents are in cm and oversized when not bone-attached.
	(hitbox_shape.shape as BoxShape3D).size = Vector3(1.4, 1.2, 1.4)
	hitbox_shape.position = Vector3.ZERO

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null

func _process(delta: float) -> void:
	if not attack_active:
		return
	attack_timer += delta
	var hd: Dictionary = current_hitbox.get("hitbox_data", {})
	var start_t: float = hd.get("start_time_sec", 0.0)
	var end_t: float = hd.get("end_time_sec", 0.0)
	if attack_timer >= start_t and attack_timer <= end_t:
		hitbox_area.monitoring = true
	else:
		hitbox_area.monitoring = false
	if attack_timer > end_t + 0.5:
		attack_active = false
		hitbox_area.monitoring = false
		player.is_attacking = false

func _on_body_entered(body: Node) -> void:
	if not attack_active:
		return
	if not body.is_in_group("zombie"):
		return
	if _hit_zombies.has(body):
		return
	_hit_zombies.append(body)
	var base_dmg: int = BASE_DAMAGE
	var wrath: float = 1.0
	var class_dmg: float = 1.0
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		base_dmg += gs.dmg_level * gs.DMG_PER_LEVEL
		wrath = gs.wrath_mult()
		if gs.has_method("class_dmg_mult"):
			class_dmg = gs.class_dmg_mult()
	var daily_dmg: float = 1.0
	if gs != null and gs.has_method("daily_player_dmg_mult"):
		daily_dmg = gs.daily_player_dmg_mult()
	var dmg := int(base_dmg * (HEAVY_MULT if _heavy else 1.0) * _combo_mult * wrath * class_dmg * daily_dmg)
	# Stagger: heavy or strongly-charged swings push the zombie back along
	# the player→target vector. Combo_mult > 1.5 covers a fully charged release.
	var knockback_dir: Vector3 = Vector3.ZERO
	var knockback_str: float = 0.0
	if _heavy or _combo_mult >= 1.5:
		var to_target: Vector3 = body.global_position - player.global_position
		to_target.y = 0
		if to_target.length() > 0.01:
			knockback_dir = to_target.normalized()
			knockback_str = 8.0 if _heavy else 6.0 + (_combo_mult - 1.5) * 4.0
	if body.has_method("take_damage"):
		# Newer Zombie.take_damage takes optional knockback args; older
		# crystal/etc still accepts a single int — fall back gracefully.
		if body is Zombie:
			body.take_damage(dmg, knockback_dir, knockback_str)
		else:
			body.take_damage(dmg)
	# Resolve fill, hit feedback (spark + damage number + sfx + camera shake)
	# fire on EVERY landed hit — not just chain hits. (A previous edit
	# nested all of this inside the combo-floater block by mistake; that
	# silently broke first-swing audio/visual feedback.)
	if player.has_method("register_hit_landed"):
		player.register_hit_landed()
	var spark_pos: Vector3 = body.global_position + Vector3(0, 1.0, 0)
	if hitbox_area != null and hitbox_area.is_inside_tree():
		spark_pos = (hitbox_area.global_position + body.global_position + Vector3(0, 1.0, 0)) * 0.5
	var heavy_color := Color(1.6, 1.15, 0.65) if _heavy else Color(1.3, 1.0, 0.55)
	HitSpark.spawn(spark_pos, get_tree().current_scene, heavy_color)
	DamageNumber.spawn(dmg, spark_pos, get_tree().current_scene, _heavy)
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("heavy_hit" if _heavy else "hit")
	var rig: Node3D = player.get_node_or_null("CameraRig")
	if rig != null and rig.has_method("shake"):
		rig.shake(0.13 if _heavy else 0.07)
	if _heavy:
		_apply_hit_stop(0.085)
	# Combo counter floater + chime — only on chain hits (2nd / 3rd swing).
	var pc: Node = player
	if pc != null and "_combo_count" in pc and int(pc._combo_count) >= 2:
		var chain: int = int(pc._combo_count)
		var label := Label3D.new()
		label.text = "x%d!" % chain
		label.font_size = 56
		label.outline_size = 8
		label.outline_modulate = Color(0.04, 0.03, 0.02, 1)
		label.modulate = Color(1.45, 1.10, 0.55)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		get_tree().current_scene.add_child(label)
		label.global_position = body.global_position + Vector3(randf_range(-0.3, 0.3), 1.6, randf_range(-0.2, 0.2))
		var tw := create_tween().set_parallel(true)
		tw.tween_property(label, "global_position", label.global_position + Vector3(0, 1.0, 0), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.2)
		var kill := create_tween()
		kill.tween_interval(0.85)
		kill.tween_callback(label.queue_free)
		# Pitched chime per chain step. SfxBank.play applies a small jitter,
		# so we set the explicit pitch_scale on the most-recently-claimed
		# pool player after the call (it's a round-robin pool).
		if sfx != null:
			var chime_db: float = -2.0
			var gs_c := get_node_or_null("/root/GameState")
			if gs_c != null and "combo_chime_db" in gs_c:
				chime_db = float(gs_c.combo_chime_db)
			sfx.play("pickup", 0.0, chime_db)
			if "_players" in sfx and "_next_idx" in sfx:
				var prev_idx: int = (sfx._next_idx - 1 + sfx._players.size()) % sfx._players.size()
				var ap: AudioStreamPlayer = sfx._players[prev_idx]
				if ap != null:
					ap.pitch_scale = 1.0 + (chain - 2) * 0.40

func _apply_hit_stop(duration: float) -> void:
	# Slow time briefly so the heavy hit lands with weight. Engine.time_scale
	# affects everything inside SceneTree (animations, physics, tweens) but
	# not realtime-driven UI input — perfect for a one-frame hitch.
	Engine.time_scale = 0.18
	var t := get_tree().create_timer(duration, false, true)
	await t.timeout
	Engine.time_scale = 1.0
