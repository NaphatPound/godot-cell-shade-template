extends Node3D
class_name TideWater

# A translucent water mesh that rises from `start_y` to `peak_y` over
# `rise_duration` seconds, then ping-pongs back. While the player's feet
# are below the water surface they take chip damage every `tick_interval`.

@export var start_y: float = -2.0
@export var peak_y: float = 4.5
@export var rise_duration: float = 38.0
@export var fall_duration: float = 22.0
@export var tick_interval: float = 0.7
@export var tick_damage: int = 5

@onready var mesh: MeshInstance3D = $Mesh

var _accum: float = 0.0

func _ready() -> void:
	position.y = start_y
	var tw := create_tween().set_loops()
	tw.tween_property(self, "position:y", peak_y, rise_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(1.0)
	tw.tween_property(self, "position:y", start_y, fall_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(1.5)

func _process(delta: float) -> void:
	_accum += delta
	if _accum < tick_interval:
		return
	_accum = 0.0
	var surface_y: float = position.y
	for p in get_tree().get_nodes_in_group("player"):
		if not (p is Node3D):
			continue
		# Use feet height (CharacterBody3D origin sits at ankle level).
		if p.global_position.y + 0.4 < surface_y:
			if p.has_method("take_damage"):
				p.take_damage(tick_damage)
