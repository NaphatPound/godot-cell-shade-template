extends Node3D
class_name WaveDirector

# Sequential wave spawner. Each wave entry is a Dictionary like
#   { "count": 4, "fbx_path": "res://...", "hp": 60, "damage": 14, "move_speed": 2.7 }
# Spawns at random angles around `spawn_center_path` on a circle of
# `spawn_radius`. When all zombies are dead, advances to the next wave
# after `inter_wave_delay`. After the last wave, optionally spawns one boss.

@export var zombie_scene: PackedScene
@export var boss_scene: PackedScene
@export_node_path("Node3D") var spawn_center_path: NodePath
@export var spawn_radius: float = 11.0
@export var inter_wave_delay: float = 2.0
@export var waves: Array[Dictionary] = []
@export var boss_config: Dictionary = {}
# Endless mode: after the boss dies, restart at "round N" with HP×1.4^N
# and DMG×1.2^N. Each wave's count also +1 every round.
@export var endless: bool = false

var _wave_idx: int = 0
var _phase: String = "idle"  # idle | alive | between | boss | done
var _live: Array[Node] = []
var _spawn_center: Node3D = null
var _round: int = 1

func _ready() -> void:
	_spawn_center = get_node_or_null(spawn_center_path) as Node3D
	var t := Timer.new()
	t.wait_time = 0.6
	t.autostart = true
	t.timeout.connect(_tick)
	add_child(t)
	# Start the first wave one frame deferred so the rest of the scene
	# (player, HUD) finishes wiring up before we begin.
	call_deferred("_start_wave")

func _start_wave() -> void:
	if zombie_scene == null or _spawn_center == null:
		return
	if _wave_idx >= waves.size():
		_spawn_boss()
		return
	var w: Dictionary = waves[_wave_idx]
	var count: int = int(w.get("count", 4)) + (_round - 1)  # +1 each loop
	var hp_scale: float = pow(1.4, float(_round - 1))
	var dmg_scale: float = pow(1.2, float(_round - 1))
	for i in count:
		var z: Node = zombie_scene.instantiate()
		if z == null:
			continue
		z.set("fbx_path", w.get("fbx_path", "res://assets/zombies/Zombiegirl W Kurniawan.fbx"))
		z.set("hp", int(round(float(w.get("hp", 60)) * hp_scale)))
		z.set("damage", int(round(float(w.get("damage", 14)) * dmg_scale)))
		z.set("move_speed", float(w.get("move_speed", 2.7)))
		var ang: float = (float(i) / float(max(count, 1))) * TAU + randf() * 0.5
		var spawn_pos: Vector3 = _spawn_center.global_position + Vector3(cos(ang) * spawn_radius, 0.4, sin(ang) * spawn_radius)
		get_parent().add_child(z)
		z.global_position = spawn_pos
		z.add_to_group("zombie")
		_live.append(z)
	_phase = "alive"
	if _round == 1:
		_notify("WAVE %d / %d" % [_wave_idx + 1, waves.size()])
	else:
		_notify("ROUND %d · WAVE %d / %d" % [_round, _wave_idx + 1, waves.size()])

func _spawn_boss() -> void:
	if boss_scene == null or _spawn_center == null:
		_phase = "done"
		_notify("CLEARED")
		return
	var b: Node = boss_scene.instantiate()
	if b == null:
		_phase = "done"
		return
	var hp_scale: float = pow(1.4, float(_round - 1))
	var dmg_scale: float = pow(1.2, float(_round - 1))
	b.set("fbx_path", boss_config.get("fbx_path", "res://assets/zombies/Pumpkinhulk L Shaw.fbx"))
	b.set("hp", int(round(float(boss_config.get("hp", 280)) * hp_scale)))
	b.set("damage", int(round(float(boss_config.get("damage", 26)) * dmg_scale)))
	b.set("move_speed", float(boss_config.get("move_speed", 1.8)))
	get_parent().add_child(b)
	b.global_position = _spawn_center.global_position + Vector3(0, 0.4, 0)
	b.add_to_group("zombie")
	_live = [b]
	_phase = "boss"
	if _round == 1:
		_notify("FINAL · the Warden descends")
	else:
		_notify("ROUND %d FINAL · the Warden returns" % _round)

func _tick() -> void:
	_live = _live.filter(func(n): return is_instance_valid(n) and (not (n is Zombie) or (n as Zombie).state != Zombie.State.DEAD))
	if (_phase == "alive" or _phase == "boss") and _live.is_empty():
		if _phase == "alive":
			_phase = "between"
			await get_tree().create_timer(inter_wave_delay).timeout
			_wave_idx += 1
			_start_wave()
		else:
			# Boss down. Persist round high-water mark; in endless mode loop.
			var gs := get_node_or_null("/root/GameState")
			if gs != null and get_tree().current_scene != null:
				var path: String = get_tree().current_scene.scene_file_path
				if gs.has_method("record_round"):
					gs.record_round(path, _round)
			if endless:
				_round += 1
				_wave_idx = 0
				_phase = "between"
				await get_tree().create_timer(inter_wave_delay + 1.0).timeout
				_start_wave()
			else:
				_phase = "done"
				_notify("CLEARED · ascend through the portal")

func _notify(text: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("notify"):
		gs.notify(text, Color(1, 0.85, 0.4, 1))
