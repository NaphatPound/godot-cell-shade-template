extends StaticBody3D
class_name Branch

# AI LIMIT-style respawn point: HP/stamina restored, all zombies respawn.

signal interact_prompt_shown()
signal interact_prompt_hidden()
signal rested()

@onready var interact_area: Area3D = $InteractArea
@onready var glow_mesh: MeshInstance3D = $GlowMesh

var _player_inside: Node = null

func _ready() -> void:
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)
	# Cel-shade the glow with bright gold lit & cool teal shadow.
	CelShadeApplier.apply(glow_mesh, {
		"tint": Color(1.4, 1.1, 0.55, 1.0),
		"shadow": Color(0.18, 0.55, 0.55, 1.0),
		"mid": Color(0.85, 0.7, 0.45, 1.0),
		"lit": Color(1.5, 1.3, 0.7, 1.0),
		"rim_strength": 1.6,
		"outline_thickness": 0.018,
	})

func _process(_delta: float) -> void:
	if _player_inside != null and Input.is_action_just_pressed("interact"):
		_rest()

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_inside = body
		emit_signal("interact_prompt_shown")

func _on_body_exited(body: Node) -> void:
	if body == _player_inside:
		_player_inside = null
		emit_signal("interact_prompt_hidden")

func _rest() -> void:
	if _player_inside == null:
		return
	if _player_inside.has_method("reset_to_full"):
		_player_inside.reset_to_full()
	emit_signal("rested")
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("rest")
	# Open the upgrade overlay if one is in this scene tree (search deferred
	# so freshly-spawned scenes finish wiring up first).
	call_deferred("_open_upgrade_menu")

func _open_upgrade_menu() -> void:
	# Search by group rather than by node path — the menu can be instanced
	# anywhere in the scene tree.
	for n in get_tree().get_nodes_in_group("upgrade_menu"):
		if n.has_method("open"):
			n.open()
			return
