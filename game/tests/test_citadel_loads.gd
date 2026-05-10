extends SceneTree

func _initialize() -> void:
	var paths := [
		"res://scenes/MainMenu.tscn",
		"res://scenes/Main.tscn",
		"res://scenes/Causeway.tscn",
		"res://scenes/Citadel.tscn",
		"res://scenes/Sanctum.tscn",
		"res://scenes/Cathedral.tscn",
		"res://scenes/Garden.tscn",
		"res://scenes/Crypt.tscn",
		"res://scenes/Trials.tscn",
		"res://scenes/Spire.tscn",
		"res://scenes/Abyss.tscn",
		"res://scenes/Tide.tscn",
		"res://scenes/Maze.tscn",
		"res://scenes/GardenTrials.tscn",
		"res://scenes/Foundry.tscn",
		"res://scenes/LiftSpiral.tscn",
		"res://scenes/CrystalGarden.tscn",
		"res://scenes/Crystal.tscn",
		"res://scenes/Aerie.tscn",
		"res://scenes/Forge.tscn",
		"res://scenes/HazardTile.tscn",
		"res://scenes/VerdantTrial.tscn",
		"res://scenes/Vault.tscn",
		"res://scenes/Steppe.tscn",
		"res://scenes/Glasshouse.tscn",
		"res://scenes/FragileTile.tscn",
		"res://scenes/Conduit.tscn",
		"res://scenes/Reliquary.tscn",
		"res://scenes/PacifistZombie.tscn",
		"res://scenes/Cinder.tscn",
		"res://scenes/Glacier.tscn",
		"res://scenes/Tempest.tscn",
		"res://scenes/Lobber.tscn",
		"res://scenes/Atrium.tscn",
		"res://scenes/Pendulum.tscn",
		"res://scenes/Drowned.tscn",
		"res://scenes/FirePatch.tscn",
		"res://scenes/FireTrailBoss.tscn",
		"res://scenes/Inversion.tscn",
		"res://scenes/Hatchery.tscn",
		"res://scenes/SplitterZombie.tscn",
		"res://scenes/Marsh.tscn",
		"res://scenes/Aerial.tscn",
		"res://scenes/Hollow.tscn",
		"res://scenes/FrostPatch.tscn",
		"res://scenes/FrostTrailBoss.tscn",
		"res://scenes/Sanctuary.tscn",
		"res://scenes/RelicShrine.tscn",
		"res://scenes/HealPatch.tscn",
		"res://scenes/Mirage.tscn",
		"res://scenes/MirrorZombie.tscn",
		"res://scenes/Echo.tscn",
		"res://scenes/Vortex.tscn",
		"res://scenes/Crucible.tscn",
		"res://scenes/Crown.tscn",
		"res://scenes/Caldera.tscn",
		"res://scenes/ShrineRefresher.tscn",
		"res://scenes/Procession.tscn",
		"res://scenes/VaultOfFaces.tscn",
		"res://scenes/LastRefrain.tscn",
		"res://scenes/Apex.tscn",
		"res://scenes/Antechamber.tscn",
		"res://scenes/Loom.tscn",
		"res://scenes/Tessera.tscn",
		"res://scenes/Apotheosis.tscn",
		"res://scenes/PerfectMirrorZombie.tscn",
		"res://scenes/Threshold.tscn",
		"res://scenes/RangedZombie.tscn",
		"res://scenes/Projectile.tscn",
		"res://scenes/AchievementsPanel.tscn",
		"res://scenes/SettingsMenu.tscn",
		"res://scenes/GameOver.tscn",
		"res://scenes/HealOrb.tscn",
		"res://scenes/Boss.tscn",
		"res://scenes/UpgradeMenu.tscn",
	]
	var failed := false
	for p in paths:
		if not ResourceLoader.exists(p):
			printerr("FAIL: missing %s" % p); failed = true; continue
		var packed: PackedScene = load(p)
		if packed == null:
			printerr("FAIL: load returned null for %s" % p); failed = true; continue
		var inst: Node = packed.instantiate()
		if inst == null:
			printerr("FAIL: instantiate failed for %s" % p); failed = true; continue
		root.add_child(inst)
		await process_frame
		await process_frame
		print("OK: %s with %d nodes" % [p, inst.get_child_count()])
		inst.queue_free()
		await process_frame
	if failed:
		quit(1)
	else:
		print("PASS test_citadel_loads")
		quit(0)
