extends MirrorZombie
class_name PerfectMirrorZombie

# Strict mirror — only HEAVY attacks (RMB) or FULL-CHARGED releases (LMB
# held to CHARGE_FULL) deal damage. Light combos AND partial charges all
# reflect 100% of damage back at the player.
#
# Detection: combat_manager passes knockback_strength = 8.0 for both heavy
# and full-charged release; less for partial charges; 0.0 for light combos.
# Threshold here is 8.0 → only the perfect inputs land.
#
# Use sparingly — these break the spam-LMB rhythm hard.

@export var perfect_threshold: float = 8.0
@export var palette_perfect: Dictionary = {
	"shadow": Color(0.65, 0.78, 0.95, 1.0),
	"mid":    Color(0.92, 1.0, 1.10, 1.0),
	"lit":    Color(1.20, 1.25, 1.40, 1.0),
	"rim_color":   Color(1.10, 1.30, 1.50, 1.0),
	"rim_strength": 1.85,
	"outline_thickness": 0.038,
	"outline_color": Color(0.32, 0.55, 0.85, 1.0),
}

func _ready() -> void:
	# Override palette BEFORE super so the cel-shader picks up the bright
	# silver-blue that signals "this is a stricter mirror".
	palette = palette_perfect
	super._ready()

func take_damage(amount: int, knockback_dir: Vector3 = Vector3.ZERO, knockback_strength: float = 0.0) -> void:
	if state == State.DEAD:
		return
	# Anything below the perfect threshold reflects FULL damage at the player
	# (compare to MirrorZombie which only reflects 30% on light hits).
	if knockback_strength < perfect_threshold:
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			var p: Node = players[0]
			if p.has_method("take_damage"):
				p.take_damage(amount, global_position)
		HitSpark.spawn(global_position + Vector3(0, 1.2, 0), get_tree().current_scene, Color(0.85, 1.10, 1.50))
		var sfx := get_node_or_null("/root/SfxBank")
		if sfx != null:
			sfx.play("parry", 0.05, -1.5)
		return
	# Perfect hit (heavy or full charge) — pass through to MirrorZombie's
	# super, which itself passes the kb_str > 0 case straight to Zombie.
	# So this single super call walks PerfectMirror → MirrorZombie → Zombie.
	super.take_damage(amount, knockback_dir, knockback_strength)
