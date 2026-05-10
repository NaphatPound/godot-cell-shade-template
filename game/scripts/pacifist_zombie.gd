extends Zombie
class_name PacifistZombie

# Knockback-only enemy variant. Same chase/attack FSM as Zombie, but the
# attack hitbox does no damage — instead it shoves the player out of place
# via player.external_velocity. Useful for a tactical "move-the-player"
# puzzle map (Reliquary).

@export var knockback_strength: float = 9.0
@export var knockback_lift: float = 4.0   # small upward kick so the player feels lifted

func _ready() -> void:
	super._ready()
	damage = 0  # never harm — even if a child of this overlooks the override

func _on_attack_hitbox_body_entered(body: Node) -> void:
	if body == self:
		return
	if not body.is_in_group("player") or not "external_velocity" in body:
		return
	var to_p: Vector3 = body.global_position - global_position
	to_p.y = 0
	if to_p.length() > 0.01:
		var dir: Vector3 = to_p.normalized()
		body.external_velocity += dir * knockback_strength + Vector3(0, knockback_lift, 0)
	# Disable until next swing windup so a single attack can't shove twice.
	attack_hitbox.monitoring = false
