extends StaticBody3D
class_name Crystal

# Destructible gold crystal. Sits on the world layer so it blocks player +
# zombies as cover. Has its own Hurtbox (Area3D) on the zombie layer so the
# player's attack hitbox treats it like a zombie. After SHATTER_HP damage,
# emits a damage burst that hits everything (player + zombies) within
# `burst_radius` for `burst_damage`, then frees with a particle splash.

enum Variant { GOLD, GREEN, VIOLET }

@export var variant: Variant = Variant.GOLD
@export var hp: int = 35
@export var burst_radius: float = 3.5
@export var burst_damage: int = 18

@onready var mesh: MeshInstance3D = $Mesh
@onready var hurtbox: Area3D = $Hurtbox

var _broken: bool = false

func _ready() -> void:
	add_to_group("crystal")
	# Use the zombie layer so the player's combat_manager hitbox detects it.
	# (combat_manager looks for bodies in the "zombie" group and calls
	# take_damage on them.)
	add_to_group("zombie")
	collision_layer = 4
	collision_mask = 0  # static; doesn't move
	_apply_variant_tint()

func _apply_variant_tint() -> void:
	if not (mesh.material_override is StandardMaterial3D):
		return
	var mat: StandardMaterial3D = mesh.material_override.duplicate() as StandardMaterial3D
	match variant:
		Variant.GREEN:
			mat.albedo_color = Color(0.50, 1.50, 0.85, 1)
			mat.emission = Color(0.45, 1.45, 0.80, 1)
		Variant.VIOLET:
			mat.albedo_color = Color(1.20, 0.55, 1.55, 1)
			mat.emission = Color(1.15, 0.50, 1.55, 1)
		_:
			mat.albedo_color = Color(1.40, 1.05, 0.50, 1)
			mat.emission = Color(1.50, 1.05, 0.45, 1)
	mesh.material_override = mat

func take_damage(amount: int) -> void:
	if _broken:
		return
	hp -= amount
	if _broken_check():
		return
	# Subtle scale-down on each hit to telegraph fragility.
	var t := create_tween()
	t.tween_property(mesh, "scale", mesh.scale * 0.92, 0.06)
	t.tween_property(mesh, "scale", Vector3.ONE, 0.10)

func _broken_check() -> bool:
	if hp > 0:
		return false
	_broken = true
	var src := global_position
	# Variant behavior:
	#   GOLD   — symmetric AoE damage; hits zombies + player (chip)
	#   GREEN  — heals nearby player ~30 HP; no damage
	#   VIOLET — bigger AoE, only hits zombies (friendly), but bigger damage
	var enemy_dmg: int = burst_damage
	var player_dmg: int = int(burst_damage * 0.6)
	var radius: float = burst_radius
	var spark_color: Color = Color(1.5, 1.15, 0.55)
	match variant:
		Variant.GREEN:
			for p in get_tree().get_nodes_in_group("player"):
				if p.global_position.distance_to(src) <= burst_radius and p.has_method("heal"):
					p.heal(35, 25.0)
			spark_color = Color(0.55, 1.45, 0.80)
			HitSpark.spawn(src + Vector3(0, 0.6, 0), get_tree().current_scene, spark_color)
			var sfx_g := get_node_or_null("/root/SfxBank")
			if sfx_g != null:
				sfx_g.play("pickup")
			queue_free()
			return true
		Variant.VIOLET:
			enemy_dmg = int(burst_damage * 1.6)
			player_dmg = 0
			radius = burst_radius * 1.3
			spark_color = Color(1.20, 0.55, 1.55)
		_:
			pass
	for n in get_tree().get_nodes_in_group("zombie"):
		if n == self or not (n is Node3D):
			continue
		if n.global_position.distance_to(src) <= radius and n.has_method("take_damage"):
			n.take_damage(enemy_dmg)
	if player_dmg > 0:
		for p in get_tree().get_nodes_in_group("player"):
			if p.global_position.distance_to(src) <= radius and p.has_method("take_damage"):
				p.take_damage(player_dmg)
	HitSpark.spawn(src + Vector3(0, 0.6, 0), get_tree().current_scene, spark_color)
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("heavy_hit")
	queue_free()
	return true
