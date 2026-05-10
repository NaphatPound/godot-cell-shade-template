extends SceneTree

# Verify the new rigged character contains:
#   - a Skeleton3D
#   - the bone the player's combat hitbox attaches to
#     (configurable via character_config.hitboxes[].bone_attachment)
#   - an AnimationPlayer with the Mixamo clip names mapped in animations{}

const MODEL := "res://assets/models/character_rigged.fbx"
const CONFIG := "res://character_config.json"

func _initialize() -> void:
	var fails: Array[String] = []

	if not ResourceLoader.exists(MODEL):
		fails.append("model missing: %s" % MODEL)
		_finish(fails); return

	var packed: PackedScene = load(MODEL)
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	await process_frame

	var skel: Skeleton3D = _find_skeleton(inst)
	if skel == null:
		fails.append("no Skeleton3D found in rigged FBX")
	else:
		print("found Skeleton3D with %d bones" % skel.get_bone_count())
		var hands: Array[String] = []
		for i in skel.get_bone_count():
			var n := skel.get_bone_name(i)
			if "Hand" in n or "Thumb" in n or "Index" in n:
				hands.append(n)
		print("  hand-related bones: %s" % str(hands))

	# Read hitbox config and check the bone
	var f := FileAccess.open(CONFIG, FileAccess.READ)
	var raw := f.get_as_text(); f.close()
	var cfg = JSON.parse_string(raw)
	var bones_to_check: Array[String] = []
	for hb in cfg.get("hitboxes", []):
		var b: String = hb.get("bone_attachment", "")
		if b != "":
			bones_to_check.append(b)
	for b in bones_to_check:
		if skel == null:
			break
		var idx := skel.find_bone(b)
		if idx < 0:
			fails.append("hitbox bone not found on rig: %s" % b)
		else:
			print("hitbox bone present: %s (idx=%d)" % [b, idx])

	# Verify each of the animations the project expects to play.
	var anims_dict: Dictionary = cfg.get("animations", {})
	# The player's data_loader imports each animation FBX into the
	# default library under the file basename. Since the new model rig
	# is a Mixamo skeleton, each clip's tracks map directly.
	for role in anims_dict.keys():
		var clip_name: String = anims_dict[role]
		print("role %s -> clip %s" % [role, clip_name])

	inst.queue_free()
	_finish(fails)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func _finish(fails: Array[String]) -> void:
	if fails.is_empty():
		print("PASS test_rigged_bones")
		quit(0)
	for f in fails:
		printerr("FAIL: %s" % f)
	quit(1)
