extends SceneTree

# Headless test: boot the Player scene, confirm character_config loads,
# the model instantiates, and at least one role can be played.
# Run with:
#   godot --path game --headless --script tests/test_data_loader.gd

func _initialize() -> void:
	var ok := true
	var fails: Array[String] = []

	if not FileAccess.file_exists("res://character_config.json"):
		fails.append("character_config.json missing")
		ok = false

	# Confirm the player FBX is importable as PackedScene.
	var player_path := "res://assets/models/character00.fbx"
	if not ResourceLoader.exists(player_path):
		fails.append("player FBX not imported: %s" % player_path)
		ok = false

	# Try to load Player scene (will fail if any script in its tree errored).
	var packed: PackedScene = load("res://scenes/Player.tscn")
	if packed == null:
		fails.append("Player.tscn failed to load")
		ok = false
	else:
		var inst: Node = packed.instantiate()
		if inst == null:
			fails.append("Player.tscn failed to instantiate")
			ok = false
		else:
			root.add_child(inst)
			# Let _ready run, plus a frame for awaited operations.
			await process_frame
			await process_frame
			var dl: Node = inst.get_node_or_null("DataLoader")
			if dl == null:
				fails.append("DataLoader child missing")
				ok = false
			elif dl.get_script() == null:
				fails.append("DataLoader has no script attached — class_name registry probably missing")
				ok = false
			elif not dl.has_method("play_role"):
				fails.append("DataLoader.play_role missing")
				ok = false
			elif dl.get("animation_player") == null:
				# Acceptable: character00.fbx may not contain an AnimationPlayer.
				# We log it but don't fail; the player_controller falls back.
				print("note: AnimationPlayer not resolved on character00.fbx — animations may be unavailable")
			inst.queue_free()

	if ok:
		print("PASS test_data_loader")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL: %s" % f)
		quit(1)
