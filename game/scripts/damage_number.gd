extends Label3D
class_name DamageNumber

# Floating damage indicator. Floats up + fades out, then frees itself.
# Heavy hits use a hotter color and slightly bigger font.

@export var lifetime: float = 0.85
@export var rise_height: float = 1.4

func _ready() -> void:
	var initial_modulate := modulate
	var start := global_position
	var end := start + Vector3(0, rise_height, 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "global_position", end, lifetime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate", Color(initial_modulate.r, initial_modulate.g, initial_modulate.b, 0.0), lifetime).set_delay(0.25)
	var kill := create_tween()
	kill.tween_interval(lifetime + 0.05)
	kill.tween_callback(queue_free)

static func spawn(amount: int, at_pos: Vector3, parent: Node, heavy: bool = false) -> void:
	var d := DamageNumber.new()
	d.text = str(amount)
	d.font_size = 60 if heavy else 44
	d.outline_size = 8
	d.outline_modulate = Color(0.04, 0.03, 0.02, 1.0)
	d.modulate = Color(1.5, 1.1, 0.55, 1.0) if heavy else Color(1.3, 1.0, 0.7, 1.0)
	d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	d.no_depth_test = true
	d.fixed_size = false
	parent.add_child(d)
	# Spawn slightly off-center so successive numbers stack legibly.
	d.global_position = at_pos + Vector3(randf_range(-0.25, 0.25), 0.3, randf_range(-0.15, 0.15))
