extends Area3D
class_name AntigravZone

# Periodic gravity-invert push. Cycles between OFF (off_period seconds, normal
# gravity) and ON (on_period seconds, lifts the player upward at lift_force
# m/s/frame so they overcome the GRAVITY=18 falldown and rise to ceiling).
# Adds to the player's `external_velocity.y` channel each physics frame
# while the player is overlapping AND the zone is currently ON.
#
# Use one big AntigravZone covering the whole arena interior. The toggle is
# global to the zone (not per-player), so on/off is the same for everyone.

@export var on_period: float = 3.0
@export var off_period: float = 4.0
@export var lift_force: float = 22.0  # > GRAVITY (18) so player rises
@export var fire_toast: bool = true

signal toggled(on: bool)

var _t: float = 0.0
var _is_on: bool = false
var _player: Node = null

func _ready() -> void:
	monitoring = true
	body_entered.connect(_on_in)
	body_exited.connect(_on_out)

func _process(delta: float) -> void:
	_t += delta
	var cycle: float = on_period + off_period
	# Phase: 0..on_period = ON, on_period..cycle = OFF.
	var local: float = fmod(_t, cycle)
	var target_on: bool = local < on_period
	if target_on != _is_on:
		_is_on = target_on
		emit_signal("toggled", _is_on)
		if fire_toast:
			var gs := get_node_or_null("/root/GameState")
			if gs != null:
				if _is_on:
					gs.notify("GRAVITY INVERTED · rise", Color(0.55, 0.95, 1.45))
				else:
					gs.notify("GRAVITY RESTORED · fall", Color(0.85, 0.85, 0.85))

func _physics_process(_delta: float) -> void:
	if not _is_on:
		return
	if _player == null or not is_instance_valid(_player):
		return
	if "external_velocity" in _player:
		# Push up; player's existing gravity tick subtracts GRAVITY each frame,
		# so net upward motion is (lift_force - GRAVITY) per second.
		_player.external_velocity.y += lift_force

func _on_in(body: Node) -> void:
	if body.is_in_group("player"):
		_player = body

func _on_out(body: Node) -> void:
	if body == _player:
		_player = null
