extends SceneTree

# Headless test: instantiate a Zombie, confirm it loads a FBX, then verify
# `take_damage(999)` transitions the FSM to DEAD and emits `died`.
# Run:
#   godot --path game --headless --script tests/test_zombie_fsm.gd

func _initialize() -> void:
	var ok := true
	var fails: Array[String] = []

	var packed: PackedScene = load("res://scenes/Zombie.tscn")
	if packed == null:
		fails.append("Zombie.tscn failed to load")
		ok = false
	else:
		var z: Zombie = packed.instantiate()
		root.add_child(z)
		# Let _ready + deferred children settle (model load, anim resolve).
		await process_frame
		await process_frame
		await process_frame

		if z.get_script() == null:
			fails.append("Zombie has no script attached")
			ok = false

		var died_signal_received: Array[bool] = [false]
		z.died.connect(func(_who: Zombie) -> void: died_signal_received[0] = true)

		z.take_damage(999)
		# State transitions are immediate inside take_damage.
		if z.state != Zombie.State.DEAD:
			fails.append("after take_damage(999), state is %s, expected DEAD" % str(z.state))
			ok = false

		# died is emitted synchronously inside _set_state(DEAD).
		if not died_signal_received[0]:
			fails.append("died signal not emitted")
			ok = false

		# AttackHitbox should be off.
		if z.attack_hitbox.monitoring:
			fails.append("attack_hitbox still monitoring after death")
			ok = false

		z.queue_free()

	if ok:
		print("PASS test_zombie_fsm")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL: %s" % f)
		quit(1)
