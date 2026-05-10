extends Zombie
class_name MirrorZombie

# Reflective-armor zombie. Light hits (no knockback strength) bounce 30% of
# the damage back at the player as chip + parry SFX, and deal nothing to the
# zombie. Heavy/charged swings AND mid-air slams still go through.
#
# Combat-manager convention: `knockback_strength == 0` means a light/combo
# hit (no stagger), `>= 6.0` means heavy or fully-charged release. The
# slam-attack on Player passes 6.0 too so slams count as heavy here.

@export var reflect_ratio: float = 0.30
@export var palette_mirror: Dictionary = {
	"shadow": Color(0.55, 0.65, 0.78, 1.0),
	"mid":    Color(0.85, 0.92, 1.05, 1.0),
	"lit":    Color(1.10, 1.15, 1.30, 1.0),
	"rim_color":   Color(0.85, 0.95, 1.30, 1.0),
	"rim_strength": 1.45,
	"outline_thickness": 0.030,
	"outline_color": Color(0.55, 0.78, 1.0, 1.0),
}

func _ready() -> void:
	# Override the inherited palette BEFORE super so the cel-shader picks it up.
	palette = palette_mirror
	super._ready()

func take_damage(amount: int, knockback_dir: Vector3 = Vector3.ZERO, knockback_strength: float = 0.0) -> void:
	if state == State.DEAD:
		return
	# Light hit: reflect a fraction of the damage back at the player and
	# eat the swing entirely. Reflected damage uses our position so the
	# damage-direction arrow on the HUD points at the mirror — making
	# clear "the thing you just swung at hit you back".
	if knockback_strength <= 0.0:
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			var p: Node = players[0]
			if p.has_method("take_damage"):
				p.take_damage(int(round(float(amount) * reflect_ratio)), global_position)
		HitSpark.spawn(global_position + Vector3(0, 1.2, 0), get_tree().current_scene, Color(0.65, 0.95, 1.45))
		var sfx := get_node_or_null("/root/SfxBank")
		if sfx != null:
			sfx.play("parry", 0.05, -2.0)
		return
	# Heavy / charged / slam: pass through to base.
	super.take_damage(amount, knockback_dir, knockback_strength)
