extends Node

## Headless automated tests for content, saves, flags, upgrades, scoring, controls, and parkour.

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
	_test_controls()
	_test_parkour_generation()
	_test_fuel_removed()
	_test_arcade_tuning()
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
		_assert(not vehicle.get("physics", {}).has("fuel_capacity"), "Vehicle %s has no fuel_capacity" % vehicle.get("id", "?"))
		_assert(str(vehicle.get("silhouette", "")) != "", "Vehicle %s has a silhouette" % vehicle.get("id", "?"))
	_assert(bikes >= 2 and cars >= 2, "At least 2 bikes and 2 cars")
	var starter: Dictionary = ContentRegistry.get_vehicle("starter_dirt_bike")
	_assert(int(starter.get("unlock_cost", -1)) == 0, "Starter bike is free")
	_assert(float(starter.get("physics", {}).get("max_speed", 0.0)) >= 800.0, "Starter top speed is Rider-fast")
	var ids: Array = []
	for category in ContentRegistry.upgrades.get("categories", []):
		ids.append(str(category.get("id", "")))
	_assert("landing_boost" in ids, "Landing Boost upgrade present")
	_assert("air_spin" in ids, "Air Spin upgrade present")
	_assert("grip" in ids, "Grip upgrade present")
	_assert(not ("fuel" in ids), "Fuel upgrade removed")
	for level in ContentRegistry.levels:
		var profile := str(level.get("terrain", {}).get("profile", ""))
		_assert(profile in ["gap_run", "flip_chain", "crystal_air", "speed_boost", "clean_parkour", "parkour"], "Level %s uses parkour profile" % level.get("id", "?"))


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
	_assert(int(loaded.get("schema_version", 0)) == 3, "Migrated schema_version to 3")
	_assert(int(loaded.get("arc", 0)) == 77 + 206, "Fuel level 4 refunds 206 Arc")
	_assert("dune_buggy" in loaded.get("unlocked_vehicles", []), "Unlocks preserved")
	_assert(int(loaded.get("upgrades", {}).get("starter_dirt_bike", {}).get("engine", 0)) == 3, "Engine upgrades preserved")
	_assert(int(loaded.get("upgrades", {}).get("starter_dirt_bike", {}).get("grip", 0)) == 1, "Tires mapped to grip")
	_assert(int(loaded.get("upgrades", {}).get("starter_dirt_bike", {}).get("air_spin", 0)) == 2, "Air control mapped to air spin")
	_assert(int(loaded.get("upgrades", {}).get("starter_dirt_bike", {}).get("landing_boost", 0)) == 1, "Landing boost defaulted")
	_assert(not loaded.get("upgrades", {}).get("starter_dirt_bike", {}).has("fuel"), "Fuel key stripped")
	_assert(loaded.get("highscores", []).size() == 1, "Highscores preserved")
	_assert(loaded.has("customization"), "customization defaults added")
	_assert(loaded.has("settings"), "settings defaults added")
	_assert(loaded.has("challenge_progress"), "challenge progress added")
	_assert(storage.backup_exists(), "Pre-migration backup created")
	var backup: Dictionary = storage.read_backup()
	_assert(int(backup.get("schema_version", 0)) == 1, "Backup remains schema v1")
	_assert(int(backup.get("arc", 0)) == 77, "Backup keeps original Arc")

	storage.write_save({
		"schema_version": 2,
		"arc": 40,
		"unlocked_vehicles": ["starter_dirt_bike"],
		"upgrades": {
			"starter_dirt_bike": {"engine": 2, "suspension": 1, "tires": 3, "fuel": 5, "air_control": 4},
		},
		"settings": {"audio_enabled": true, "touch_controls": true},
	})
	var v3: Dictionary = SaveManager.load_save()
	_assert(int(v3.get("schema_version", 0)) == 3, "v2 save migrates to v3")
	_assert(int(v3.get("arc", 0)) == 40 + 381, "Fuel level 5 refunds 381 Arc")
	_assert(int(v3.get("upgrades", {}).get("starter_dirt_bike", {}).get("grip", 0)) == 3, "v2 tires become grip")
	_assert(int(v3.get("upgrades", {}).get("starter_dirt_bike", {}).get("air_spin", 0)) == 4, "v2 air_control becomes air_spin")
	_assert(not v3.get("upgrades", {}).get("starter_dirt_bike", {}).has("fuel"), "v2 fuel key removed")
	_assert(not v3.get("settings", {}).has("touch_controls"), "Legacy touch pedal setting removed")

	storage.write_save({"schema_version": 3, "arc": 5})
	var patched: Dictionary = SaveManager.load_save()
	_assert(int(patched.get("arc", 0)) == 5, "Partial save keeps Arc")
	_assert(patched.get("unlocked_vehicles", []).size() >= 1, "Partial save gets starter unlock")
	_assert(patched.has("customization"), "Partial save gets customization defaults")
	_assert(int(patched.get("upgrades", {}).get(str(patched.get("unlocked_vehicles", ["starter_dirt_bike"])[0]), {}).get("landing_boost", 0)) == 1, "Partial save gets landing boost default")


func _test_upgrade_math() -> void:
	var starter_vehicle: Dictionary = ContentRegistry.get_vehicle("starter_dirt_bike")
	var base: Dictionary = starter_vehicle.get("physics", {})
	var lv1: Dictionary = UpgradeMath.apply_upgrades(base, "starter_dirt_bike", {
		"engine": 1, "suspension": 1, "grip": 1, "air_spin": 1, "landing_boost": 1
	})
	var lv5: Dictionary = UpgradeMath.apply_upgrades(base, "starter_dirt_bike", {
		"engine": 5, "suspension": 5, "grip": 5, "air_spin": 5, "landing_boost": 5
	})
	_assert(is_equal_approx(float(lv1.get("engine_torque", 0.0)), float(base.get("engine_torque", 0.0))), "Level 1 keeps base engine")
	_assert(float(lv5.get("engine_torque", 0.0)) > float(lv1.get("engine_torque", 0.0)), "Engine upgrade increases torque")
	_assert(float(lv5.get("grip", 0.0)) > float(lv1.get("grip", 0.0)), "Grip upgrade increases traction")
	_assert(float(lv5.get("air_torque", 0.0)) > float(lv1.get("air_torque", 0.0)), "Air spin upgrade increases torque")
	_assert(float(lv5.get("landing_boost", 0.0)) > float(lv1.get("landing_boost", 0.0)), "Landing boost upgrade increases surge")
	_assert(not lv5.has("fuel_capacity"), "Tuned physics has no fuel")
	var again: Dictionary = UpgradeMath.apply_upgrades(base, "starter_dirt_bike", {
		"engine": 5, "suspension": 5, "grip": 5, "air_spin": 5, "landing_boost": 5
	})
	_assert(is_equal_approx(float(again.get("engine_torque", 0.0)), float(lv5.get("engine_torque", 0.0))), "Upgrade math is deterministic")


func _test_scoring() -> void:
	_assert(Scoring.flip_reward(1, 1) == 25, "Single flip awards 25 Arc")
	_assert(Scoring.flip_reward(1, 3) == 75, "Combo multiplies flip reward")
	_assert(Scoring.crystal_value("arc") == 1, "Arc crystal value")
	_assert(Scoring.crystal_value("arc_big") == 3, "Big Arc crystal value")
	_assert(Scoring.distance_arc(160.0) == 2, "Distance Arc is deterministic")
	_assert(Scoring.landing_is_smooth(0.1, 100.0), "Upright slow landing is smooth")
	_assert(not Scoring.landing_is_smooth(1.4, 100.0), "Sideways landing is not smooth")
	_assert(Scoring.landing_boost(400.0, 3, 1.2) > Scoring.landing_boost(400.0, 1, 1.0), "Combo and upgrade raise landing surge")
	_assert(Scoring.run_payout(160.0, 2, 3, 0) == 2 + 3 + 50, "Run payout combines distance, crystals, flips")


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


func _test_controls() -> void:
	_assert(InputMap.has_action("accelerate"), "Accelerate action exists")
	_assert(not InputMap.has_action("brake"), "Brake action removed")
	_assert(InputMap.has_action("restart"), "Restart action exists")
	_assert(InputMap.has_action("pause"), "Pause action exists")
	var keys := RideInput.action_keys()
	_assert("Space" in keys and "W" in keys and "D" in keys, "Single-key Rider bindings documented")
	var ride_input := RideInput.new()
	add_child(ride_input)
	_assert(ride_input.held == false, "Ride starts without hold")
	ride_input.ignore_rect = Rect2(1200, 0, 80, 80)
	_assert(ride_input._blocked(Vector2(1240, 20)), "Pause corner is ignored for throttle")
	_assert(not ride_input._blocked(Vector2(200, 200)), "Center screen counts as throttle")
	ride_input.queue_free()


func _test_parkour_generation() -> void:
	var terrain := TerrainGenerator.new()
	add_child(terrain)
	terrain.configure({
		"seed": 11,
		"profile": "parkour",
		"amplitude": 86.0,
		"base_y": 470.0,
		"length": -1.0,
	})
	terrain.ensure_range(0.0, 2400.0)
	_assert(not terrain.is_gap(140.0), "Spawn pad is solid")
	_assert(not terrain.is_gap(400.0), "Early spawn stretch stays rideable")
	var found_gap := false
	var found_solid_after := false
	var x := 1500.0
	while x < 4200.0:
		if terrain.is_gap(x):
			found_gap = true
		elif found_gap:
			found_solid_after = true
		x += 16.0
	_assert(found_gap, "Infinite parkour generates lethal gaps")
	_assert(found_solid_after, "Gaps are followed by landing platforms")
	var challenge := TerrainGenerator.new()
	add_child(challenge)
	challenge.configure(ChallengeLoader.terrain_config(ContentRegistry.get_level("flip_school")))
	challenge.ensure_range(0.0, 3000.0)
	var challenge_gap := false
	x = 700.0
	while x < 2800.0:
		if challenge.is_gap(x):
			challenge_gap = true
			break
		x += 16.0
	_assert(challenge_gap, "Challenge flip school includes gaps")
	terrain.queue_free()
	challenge.queue_free()


func _test_arcade_tuning() -> void:
	_assert(is_equal_approx(float(ProjectSettings.get_setting("physics/2d/default_gravity")), 620.0), "Arcade gravity is light and floaty")
	_assert(str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items", "Stretch mode is canvas_items")
	_assert(str(ProjectSettings.get_setting("display/window/stretch/aspect")) == "expand", "Stretch aspect expands for portrait and landscape")
	var starter: Dictionary = ContentRegistry.get_vehicle("starter_dirt_bike")
	var physics: Dictionary = starter.get("physics", {})
	_assert(float(physics.get("suspension_travel", 99.0)) <= 4.0, "Starter suspension travel is tight")
	_assert(float(physics.get("suspension_stiffness", 0.0)) >= 180.0, "Starter suspension is stiff")
	_assert(float(physics.get("engine_torque", 0.0)) >= 52000.0, "Starter acceleration is arcade-snappy")
	var hud_src := FileAccess.get_file_as_string("res://scenes/RideHud.gd")
	_assert(hud_src.find("WIPEOUT") != -1, "Crash overlay uses WIPEOUT branding")
	var rig_src := FileAccess.get_file_as_string("res://systems/VehicleRig.gd")
	_assert(rig_src.find("Wipeout") != -1, "Bike crash reason is Wipeout")
	_assert(rig_src.find("Rider down") == -1, "Legacy Rider down crash copy is gone")
	_assert(rig_src.find("rear_spring.stiffness = 18.0") == -1, "Soft suspension override is gone")


func _test_fuel_removed() -> void:
	var ride_hud := RideHud.new()
	add_child(ride_hud)
	_assert(ride_hud.distance_label != null, "HUD builds without a fuel gauge")
	_assert(ride_hud.get("fuel_bar") == null, "HUD has no fuel bar property")
	ride_hud.queue_free()
	var src := FileAccess.get_file_as_string("res://scenes/RideHud.gd")
	_assert(src.find("FUEL") == -1 and src.find("fuel_bar") == -1, "HUD source has no fuel gauge")
	var ride_src := FileAccess.get_file_as_string("res://scenes/Ride.gd")
	_assert(ride_src.find("fuel") == -1, "Ride loop has no fuel logic")
	_assert(not FileAccess.file_exists("res://scenes/TouchControls.gd"), "On-screen pedal controls removed")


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
