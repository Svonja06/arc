extends Node

## Headless automated tests for content, saves, flags, upgrades, and scoring.

var failed: int = 0
var passed: int = 0


func _ready() -> void:
	print("=== Arc test suite ===")
	_boot_autoloads()
	_test_content_loads()
	_test_feature_flags()
	_test_save_migration()
	_test_upgrade_math()
	_test_scoring()
	_test_challenge_goals()
	print("=== Results: %d passed, %d failed ===" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _boot_autoloads() -> void:
	_assert(ContentRegistry != null, "ContentRegistry autoload present")
	_assert(SaveManager != null, "SaveManager autoload present")
	_assert(FeatureFlags != null, "FeatureFlags autoload present")


func _test_content_loads() -> void:
	_assert(ContentRegistry.load_all(), "ContentRegistry.load_all succeeds")
	_assert(ContentRegistry.validation_errors.is_empty(), "No content validation errors")
	_assert(ContentRegistry.vehicles.size() >= 4, "At least 4 vehicles")
	_assert(ContentRegistry.levels.size() >= 5, "At least 5 levels")
	_assert(ContentRegistry.upgrades.get("categories", []).size() == 5, "Five upgrade categories")
	_assert(ContentRegistry.customization.has("paint"), "Customization paint present")
	var bikes := 0
	var cars := 0
	for vehicle in ContentRegistry.vehicles:
		if str(vehicle.get("type", "")) == "bike":
			bikes += 1
		elif str(vehicle.get("type", "")) == "car":
			cars += 1
	_assert(bikes >= 2 and cars >= 2, "At least 2 bikes and 2 cars")
	var starter: Dictionary = ContentRegistry.get_vehicle("starter_dirt_bike")
	_assert(int(starter.get("unlock_cost", -1)) == 0, "Starter bike is free")


func _test_feature_flags() -> void:
	FeatureFlags.reload()
	_assert(FeatureFlags.is_enabled("infinite_ride"), "infinite_ride enabled")
	_assert(not FeatureFlags.is_enabled("upcoming_cyber_pack"), "cyber pack gated off")
	_assert(not FeatureFlags.is_enabled("online_leaderboards"), "online leaderboards gated off")
	var visible_levels := FeatureFlags.available_levels()
	var visible_ids: Array = []
	for level in visible_levels:
		visible_ids.append(str(level.get("id", "")))
	_assert("first_ridge" in visible_ids, "Starter challenge visible")
	_assert(not ("cyber_gauntlet" in visible_ids), "Gated cyber gauntlet hidden")
	_assert(not ("reactor_sprint" in visible_ids), "Gated reactor sprint hidden")
	var vehicles := FeatureFlags.available_vehicles()
	var vids: Array = []
	for vehicle in vehicles:
		vids.append(str(vehicle.get("id", "")))
	_assert(not ("cyber_hover_bike" in vids), "Gated cyber vehicle hidden")
	_assert(vids.size() >= 4, "Four playable vehicles visible")


func _test_save_migration() -> void:
	var storage := LocalSaveStorage.new()
	storage.delete_save()
	if FileAccess.file_exists(LocalSaveStorage.BACKUP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LocalSaveStorage.BACKUP_PATH))

	var v1 := {
		"schema_version": 1,
		"arc": 77,
		"unlocked_vehicles": ["starter_dirt_bike", "dune_buggy"],
		"upgrades": {
			"starter_dirt_bike": {"engine": 3, "suspension": 2, "tires": 1, "fuel": 4, "air_control": 2},
			"dune_buggy": {"engine": 2, "suspension": 1, "tires": 2, "fuel": 1, "air_control": 1},
		},
		"highscores": [{"distance": 432.5, "vehicle_id": "starter_dirt_bike", "flips": 2, "arc": 18}],
	}
	_assert(storage.write_save(v1), "Wrote legacy v1 save")
	ServiceInterfaces.set_save_storage(storage)
	var loaded: Dictionary = SaveManager.load_save()
	_assert(int(loaded.get("schema_version", 0)) == 2, "Migrated schema_version to 2")
	_assert(int(loaded.get("arc", 0)) == 77, "Arc preserved across migration")
	_assert("dune_buggy" in loaded.get("unlocked_vehicles", []), "Unlocks preserved")
	_assert(int(loaded.get("upgrades", {}).get("starter_dirt_bike", {}).get("engine", 0)) == 3, "Upgrades preserved")
	_assert(loaded.get("highscores", []).size() == 1, "Highscores preserved")
	_assert(loaded.has("customization"), "v2 customization defaults added")
	_assert(loaded.has("settings"), "v2 settings defaults added")
	_assert(loaded.has("challenge_progress"), "v2 challenge progress added")
	_assert(storage.backup_exists(), "Pre-migration backup created")
	var backup: Dictionary = storage.read_backup()
	_assert(int(backup.get("schema_version", 0)) == 1, "Backup remains schema v1")
	_assert(int(backup.get("arc", 0)) == 77, "Backup keeps original Arc")

	# Missing fields on a current save still get safe defaults.
	storage.write_save({"schema_version": 2, "arc": 5})
	var patched: Dictionary = SaveManager.load_save()
	_assert(int(patched.get("arc", 0)) == 5, "Partial save keeps Arc")
	_assert(patched.get("unlocked_vehicles", []).size() >= 1, "Partial save gets starter unlock")
	_assert(patched.has("customization"), "Partial save gets customization defaults")


func _test_upgrade_math() -> void:
	var starter_vehicle: Dictionary = ContentRegistry.get_vehicle("starter_dirt_bike")
	var base: Dictionary = starter_vehicle.get("physics", {})
	var lv1: Dictionary = UpgradeMath.apply_upgrades(base, "starter_dirt_bike", {
		"engine": 1, "suspension": 1, "tires": 1, "fuel": 1, "air_control": 1
	})
	var lv5: Dictionary = UpgradeMath.apply_upgrades(base, "starter_dirt_bike", {
		"engine": 5, "suspension": 5, "tires": 5, "fuel": 5, "air_control": 5
	})
	_assert(is_equal_approx(float(lv1.get("engine_torque", 0.0)), float(base.get("engine_torque", 0.0))), "Level 1 keeps base engine")
	_assert(float(lv5.get("engine_torque", 0.0)) > float(lv1.get("engine_torque", 0.0)), "Engine upgrade increases torque")
	_assert(float(lv5.get("fuel_capacity", 0.0)) > float(lv1.get("fuel_capacity", 0.0)), "Fuel upgrade increases capacity")
	_assert(float(lv5.get("fuel_drain", 99.0)) < float(lv1.get("fuel_drain", 0.0)), "Fuel upgrade reduces drain")
	_assert(float(lv5.get("air_torque", 0.0)) > float(lv1.get("air_torque", 0.0)), "Air control upgrade increases torque")
	var again: Dictionary = UpgradeMath.apply_upgrades(base, "starter_dirt_bike", {
		"engine": 5, "suspension": 5, "tires": 5, "fuel": 5, "air_control": 5
	})
	_assert(is_equal_approx(float(again.get("engine_torque", 0.0)), float(lv5.get("engine_torque", 0.0))), "Upgrade math is deterministic")


func _test_scoring() -> void:
	_assert(Scoring.flip_reward(1, 1) == 5, "Single flip awards 5 Arc")
	_assert(Scoring.flip_reward(1, 3) == 9, "Combo increases flip reward")
	_assert(Scoring.crystal_value("arc") == 1, "Arc crystal value")
	_assert(Scoring.crystal_value("arc_big") == 3, "Big Arc crystal value")
	_assert(Scoring.crystal_value("fuel") == 0, "Fuel pickup is not Arc")
	_assert(Scoring.distance_arc(160.0) == 2, "Distance Arc is deterministic")
	_assert(Scoring.landing_is_smooth(0.1, 100.0), "Upright slow landing is smooth")
	_assert(not Scoring.landing_is_smooth(1.4, 100.0), "Sideways landing is not smooth")
	_assert(Scoring.run_payout(160.0, 2, 3, 0) == 2 + 3 + 10, "Run payout combines distance, crystals, flips")


func _test_challenge_goals() -> void:
	var level: Dictionary = ContentRegistry.get_level("first_ridge")
	var mid: Dictionary = ChallengeLoader.goal_progress(level, {"distance": 100.0, "flips": 0, "arc_pickups": 0, "elapsed": 5.0, "crashed": false})
	_assert(not bool(mid.get("complete", true)), "Distance goal incomplete mid-run")
	var done: Dictionary = ChallengeLoader.goal_progress(level, {"distance": 950.0, "flips": 0, "arc_pickups": 0, "elapsed": 20.0, "crashed": false})
	_assert(bool(done.get("complete", false)), "Distance goal completes at target")
	var trial: Dictionary = ContentRegistry.get_level("night_trial")
	var late: Dictionary = ChallengeLoader.goal_progress(trial, {"distance": 200.0, "flips": 0, "arc_pickups": 0, "elapsed": 50.0, "crashed": false})
	_assert(bool(late.get("failed", false)), "Time trial fails after limit")
	var clean: Dictionary = ContentRegistry.get_level("clean_line")
	var wreck: Dictionary = ChallengeLoader.goal_progress(clean, {"distance": 400.0, "flips": 0, "arc_pickups": 0, "elapsed": 12.0, "crashed": true})
	_assert(bool(wreck.get("failed", false)), "No-crash goal fails on crash")


func _assert(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("PASS  %s" % label)
	else:
		failed += 1
		print("FAIL  %s" % label)


func _fail(label: String) -> void:
	failed += 1
	print("FAIL  %s" % label)
