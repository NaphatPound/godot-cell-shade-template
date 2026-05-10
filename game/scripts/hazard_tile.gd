extends Node3D
class_name HazardTile

# Periodic damaging floor patch. Cycles between dim/safe and bright/active
# states on a phase-offset clock. While active, ticks `tick_damage` to any
# player body inside `Area`.
#
# Place several with staggered `phase` values to make a readable rhythm
# the player has to thread through.

@export var on_duration: float = 1.4
@export var off_duration: float = 1.6
@export var phase: float = 0.0
@export var tick_interval: float = 0.40
@export var tick_damage: int = 6

@onready var mesh: MeshInstance3D = $Mesh
@onready var area: Area3D = $Area
var _t: float = 0.0
var _ticked_at: float = -1.0
var _is_active: bool = false

func _ready() -> void:
	_t = phase
	_apply_visual()

func _process(delta: float) -> void:
	_t += delta
	var period: float = on_duration + off_duration
	var local: float = fmod(_t, period)
	var active: bool = local < on_duration
	if active != _is_active:
		_is_active = active
		_ticked_at = -1.0
		_apply_visual()
	if _is_active:
		_ticked_at += delta
		if _ticked_at >= tick_interval:
			_ticked_at = 0.0
			for body in area.get_overlapping_bodies():
				if body.is_in_group("player") and body.has_method("take_damage"):
					body.take_damage(tick_damage)

func _apply_visual() -> void:
	if not (mesh.material_override is StandardMaterial3D):
		return
	var mat := mesh.material_override as StandardMaterial3D
	if _is_active:
		mat.albedo_color = Color(1.4, 0.40, 0.18, 1)
		mat.emission = Color(1.5, 0.40, 0.20, 1)
		mat.emission_energy_multiplier = 2.4
	else:
		mat.albedo_color = Color(0.18, 0.10, 0.08, 1)
		mat.emission = Color(0.20, 0.10, 0.08, 1)
		mat.emission_energy_multiplier = 0.4
