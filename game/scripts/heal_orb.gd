extends Node3D
class_name HealOrb

# Floating gold pickup. On player overlap, restores HP + stamina on the
# player and free itself with a small absorb-burst.

@export var heal_amount: int = 35
@export var stamina_amount: float = 30.0

@onready var area: Area3D = $Area
@onready var mesh: MeshInstance3D = $OrbMesh
@onready var light: OmniLight3D = $Light

var _consumed: bool = false

func _ready() -> void:
	area.body_entered.connect(_on_body_entered)
	# Slow vertical bob so the orb looks alive.
	var tw := create_tween().set_loops()
	tw.tween_property(mesh, "position:y", 1.45, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mesh, "position:y", 1.15, 1.4).set_trans(Tween.TRANS_SINE)

func _process(delta: float) -> void:
	mesh.rotate_y(delta * 1.2)

func _on_body_entered(body: Node) -> void:
	if _consumed or not body.is_in_group("player"):
		return
	_consumed = true
	if body.has_method("heal"):
		body.heal(heal_amount, stamina_amount)
	else:
		# Fallback: poke fields directly through reset_to_full-ish path.
		if "hp" in body and "MAX_HP" in body:
			body.hp = min(body.MAX_HP, body.hp + heal_amount)
			if body.has_signal("hp_changed"):
				body.emit_signal("hp_changed", body.hp, body.MAX_HP)
		if "stamina" in body and "MAX_STAMINA" in body:
			body.stamina = min(body.MAX_STAMINA, body.stamina + stamina_amount)
			if body.has_signal("stamina_changed"):
				body.emit_signal("stamina_changed", body.stamina, body.MAX_STAMINA)
	# Absorb spark — gold particle burst at the orb's position.
	HitSpark.spawn(global_position + Vector3(0, 1.2, 0), get_tree().current_scene, Color(1.4, 1.15, 0.55))
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("pickup")
	queue_free()
