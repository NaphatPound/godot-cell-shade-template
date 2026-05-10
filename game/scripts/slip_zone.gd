extends Area3D

# Set the player's slip_intensity while overlapping. 0.0 = normal ground,
# 1.0 = pure ice. Glacier uses ~0.82 so the player can still recover but
# every step glides. Drops the player back to 0 on exit (no stacking yet —
# fine until a map mixes overlapping ice patches with different intensities).

@export var intensity: float = 0.82

func _ready() -> void:
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and "slip_intensity" in body:
		body.slip_intensity = max(float(body.slip_intensity), intensity)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and "slip_intensity" in body:
		body.slip_intensity = 0.0
