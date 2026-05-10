extends Node3D
class_name HitSpark

# One-shot impact effect: brief particle burst + a flash of light.
# Free itself once the burst is done.

@export var lifetime: float = 0.55
@export var color: Color = Color(1.4, 1.05, 0.55, 1.0)

@onready var particles: GPUParticles3D = $Particles
@onready var flash: OmniLight3D = $Flash

func _ready() -> void:
	flash.light_color = color
	# Tint particles by setting the process material's color ramp tail.
	var pm: ParticleProcessMaterial = particles.process_material as ParticleProcessMaterial
	if pm != null:
		pm.color = color
	particles.restart()
	particles.emitting = true
	# Quick light-flash tween: peak then fade in 0.18 s.
	var start_energy: float = flash.light_energy
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.18).from(start_energy)
	# Auto-free after lifetime.
	var tw2 := create_tween()
	tw2.tween_interval(lifetime)
	tw2.tween_callback(queue_free)

static func spawn(at_world_pos: Vector3, parent_tree_root: Node, color: Color = Color(1.4, 1.05, 0.55)) -> void:
	# `current_scene` can be null during scene transitions or in headless
	# tests — fall back to the engine root in that case so we never crash
	# the caller for a cosmetic effect.
	if parent_tree_root == null:
		var loop := Engine.get_main_loop()
		if loop is SceneTree:
			parent_tree_root = (loop as SceneTree).root
		if parent_tree_root == null:
			return
	var packed: PackedScene = load("res://scenes/HitSpark.tscn")
	if packed == null:
		return
	var fx: Node3D = packed.instantiate()
	parent_tree_root.add_child(fx)
	fx.global_position = at_world_pos
	if fx is HitSpark:
		(fx as HitSpark).color = color
