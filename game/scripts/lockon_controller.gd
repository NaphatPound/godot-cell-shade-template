extends Node

# Lock-on: on `lock_on` action, picks the nearest zombie within a forward
# cone, sets the player's lock_target. Releases on second press, target
# death, or distance > deaggro.

const ACQUIRE_RANGE := 14.0
const RELEASE_RANGE := 18.0
const FORWARD_CONE_DOT := 0.30  # cos(~72°) — generous lock-on cone

@onready var player: Node3D = get_parent()
var _current: Node3D = null

func _ready() -> void:
	# Wait one frame so the player is fully ready before scanning groups.
	await get_tree().process_frame

func get_current_target() -> Node3D:
	if _current != null and not is_instance_valid(_current):
		_current = null
	return _current

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("lock_on"):
		if _current == null or not is_instance_valid(_current):
			_acquire()
		else:
			_cycle()

func _process(_delta: float) -> void:
	if _current == null:
		return
	if not is_instance_valid(_current):
		_release()
		return
	var d: float = _current.global_position.distance_to(player.global_position)
	if d > RELEASE_RANGE:
		_release()
		return
	if _current is Zombie and (_current as Zombie).state == Zombie.State.DEAD:
		_release()

func _candidates() -> Array:
	# Returns valid lock-on candidates as `[zombie, score]` pairs sorted by
	# score descending. Used by both `_acquire` (pick top) and `_cycle`
	# (advance to the next one in the same ordering).
	var forward := -(player.global_transform.basis.z)
	var arr: Array = []
	for z in get_tree().get_nodes_in_group("zombie"):
		if z is Zombie and (z as Zombie).state == Zombie.State.DEAD:
			continue
		var to_z: Vector3 = z.global_position - player.global_position
		var d := to_z.length()
		if d > ACQUIRE_RANGE:
			continue
		to_z.y = 0
		var dn := to_z.normalized()
		var dot_fwd := forward.dot(dn)
		if dot_fwd < FORWARD_CONE_DOT:
			continue
		# Prefer in-cone & near. Score = (-distance) + bias for centered target.
		var score: float = -d + dot_fwd * 4.0
		arr.append([z, score])
	arr.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	return arr

func _set_target(z: Node3D) -> void:
	_current = z
	if "lock_target" in player:
		player.lock_target = z

func _acquire() -> void:
	var arr := _candidates()
	if arr.is_empty():
		return
	_set_target(arr[0][0])

# Second tap of `lock_on` while already locked: advance to the next valid
# target in the same scored ordering (wrap around). If only one candidate
# exists, release.
func _cycle() -> void:
	var arr := _candidates()
	if arr.is_empty():
		_release()
		return
	if arr.size() == 1:
		_release()
		return
	var idx: int = -1
	for i in arr.size():
		if arr[i][0] == _current:
			idx = i
			break
	if idx == -1:
		# Current target left the candidate list (e.g. moved out of cone) —
		# fall through to picking the new top instead of cycling.
		_set_target(arr[0][0])
		return
	_set_target(arr[(idx + 1) % arr.size()][0])

func _release() -> void:
	_current = null
	if "lock_target" in player:
		player.lock_target = null
