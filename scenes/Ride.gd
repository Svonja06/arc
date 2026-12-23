extends Node2D

## Shared Infinite Ride and Challenge Level runner.

var terrain: TerrainGenerator
var vehicle: VehicleRig
var camera: FollowCamera
var backdrop: ParallaxBackdrop
var hud: RideHud
var touch: TouchControls
var finish_line: Node2D

var mode: String = "infinite"
var level: Dictionary = {}
var elapsed: float = 0.0
var run_arc: int = 0
var crystal_count: int = 0
var distance_arc_awarded: int = 0
var crashed: bool = false
var finished: bool = false
var paused_run: bool = false
var out_of_fuel_timer: float = 0.0
var collected: Dictionary = {}


func _ready() -> void:
	mode = GameState.current_mode if GameState.current_mode in ["infinite", "challenge"] else "infinite"
	if mode == "challenge":
		level = ChallengeLoader.load_level(GameState.current_level_id)
		if level.is_empty():
			GameState.go_to_menu()
			return
	_build_world()
	_spawn_vehicle()
	hud.hide_overlays()


func _physics_process(delta: float) -> void:
	if vehicle == null or finished:
		return
	if paused_run:
		return
	elapsed += delta
	var pos := vehicle.get_follow_position()
	terrain.difficulty_scale = 1.0 + clampf(pos.x / 8000.0, 0.0, 1.4) if mode == "infinite" else 1.0
	terrain.ensure_range(pos.x - 400.0, pos.x + 1400.0)
	_read_controls()
	_check_pickups()
	_update_hud()
	_check_end_conditions(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()
	elif event.is_action_pressed("restart"):
		_retry()


func _build_world() -> void:
	backdrop = ParallaxBackdrop.new()
	backdrop.z_index = -20
	add_child(backdrop)

	terrain = TerrainGenerator.new()
	add_child(terrain)
	if mode == "challenge":
		terrain.configure(ChallengeLoader.terrain_config(level))
	else:
		terrain.configure({
			"seed": int(Time.get_unix_time_from_system()) % 100000,
			"profile": "rolling",
			"amplitude": 54.0,
			"base_y": 470.0,
			"length": -1.0,
		})
	terrain.ensure_range(0.0, 1800.0)

	camera = FollowCamera.new()
	add_child(camera)
	backdrop.camera = camera

	hud = RideHud.new()
	add_child(hud)
	hud.pause_pressed.connect(_toggle_pause)
	hud.retry_pressed.connect(_retry)
	hud.garage_pressed.connect(GameState.open_garage)
	hud.menu_pressed.connect(GameState.go_to_menu)
	hud.resume_pressed.connect(_resume)

	touch = TouchControls.new()
	add_child(touch)

	if mode == "challenge":
		_add_finish_marker(float(level.get("terrain", {}).get("length", 2800.0)) - 80.0)


func _spawn_vehicle() -> void:
	var vehicle_id := SaveManager.selected_vehicle_id()
	var def := ContentRegistry.get_vehicle(vehicle_id)
	if def.is_empty() or not FeatureFlags.is_content_available(def):
		vehicle_id = ContentRegistry.starter_vehicle_id()
		def = ContentRegistry.get_vehicle(vehicle_id)
	var tuned := UpgradeMath.apply_upgrades(def.get("physics", {}), vehicle_id, UpgradeMath.upgrade_levels_for(vehicle_id))
	var cosmetics := _cosmetics_for(def)
	vehicle = VehicleRig.new()
	add_child(vehicle)
	vehicle.setup(def, tuned, cosmetics)
	var spawn_x := 140.0
	var spawn_y := terrain.height_at(spawn_x) - float(tuned.get("suspension_rest", 20.0)) - float(tuned.get("wheel_radius", 18.0)) - 18.0
	vehicle.spawn_at(Vector2(spawn_x, spawn_y))
	vehicle.crashed.connect(_on_crash)
	vehicle.flipped.connect(_on_flip)
	vehicle.landed_smooth.connect(_on_smooth_land)
	camera.set_target(vehicle.chassis)


func _cosmetics_for(def: Dictionary) -> Dictionary:
	var custom := SaveManager.customization()
	var paint_id := str(custom.get("paint", "stock"))
	var glow_id := str(custom.get("glow", "cyan"))
	var rim_id := str(custom.get("rim", "spoke"))
	var paint_color := str(def.get("visual", {}).get("body_color", "#3cf0ff"))
	var glow_color := "#3cf0ff"
	var rim := {"spoke_count": 6, "rim_width": 3.0}
	for item in ContentRegistry.customization.get("paint", []):
		if str(item.get("id", "")) == paint_id:
			paint_color = str(item.get("color", paint_color))
	if paint_id == "stock":
		paint_color = str(def.get("visual", {}).get("body_color", paint_color))
	for item in ContentRegistry.customization.get("glow", []):
		if str(item.get("id", "")) == glow_id:
			glow_color = str(item.get("color", glow_color))
	for item in ContentRegistry.customization.get("rims", []):
		if str(item.get("id", "")) == rim_id:
			rim = item
	return {"paint_color": paint_color, "glow_color": glow_color, "rim": rim}


func _read_controls() -> void:
	var gas := 1.0 if Input.is_action_pressed("accelerate") else 0.0
	var brake := 1.0 if Input.is_action_pressed("brake") else 0.0
	gas = maxf(gas, touch.gas)
	brake = maxf(brake, touch.brake)
	if not vehicle.alive:
		gas = 0.0
		brake = 0.0
	vehicle.set_controls(gas, brake)


func _check_pickups() -> void:
	if vehicle == null or not vehicle.alive:
		return
	var pos := vehicle.get_follow_position()
	for chunk in terrain.get_children():
		for child in chunk.get_children():
			if child is Area2D and child.has_meta("kind"):
				var area := child as Area2D
				var id := area.get_instance_id()
				if collected.has(id):
					continue
				if area.global_position.distance_to(pos) < 42.0:
					collected[id] = true
					var kind := str(area.get_meta("kind"))
					vehicle.collect_pickup(kind)
					if kind != "fuel":
						var value := Scoring.crystal_value(kind)
						crystal_count += value
						run_arc += value
					area.queue_free()


func _update_hud() -> void:
	hud.update_stats(
		vehicle.distance_m(),
		vehicle.speed_kph(),
		run_arc,
		vehicle.fuel,
		vehicle.fuel_capacity,
		vehicle.combo,
		vehicle.flips
	)
	if mode == "challenge":
		var progress := ChallengeLoader.goal_progress(level, _stats())
		hud.set_goal("%s  %d / %d" % [progress["label"], int(progress["current"]), int(progress["target"])], float(progress["ratio"]))
	else:
		hud.set_goal("", 0.0)


func _stats() -> Dictionary:
	return {
		"distance": vehicle.distance_m(),
		"flips": vehicle.flips,
		"arc_pickups": crystal_count,
		"elapsed": elapsed,
		"crashed": crashed,
	}


func _check_end_conditions(delta: float) -> void:
	if vehicle.fuel <= 0.0 and vehicle.get_follow_velocity().length() < 18.0:
		out_of_fuel_timer += delta
		if out_of_fuel_timer > 1.1:
			_end_run("Out of fuel", false)
			return
	else:
		out_of_fuel_timer = 0.0

	if vehicle.get_follow_position().y > terrain.base_y + 520.0:
		_on_crash("Fell off the ridge")
		return

	if mode == "challenge":
		var progress := ChallengeLoader.goal_progress(level, _stats())
		if bool(progress["complete"]):
			_end_run("Challenge Complete", true)
		elif bool(progress["failed"]):
			_end_run("Challenge Failed", false)


func _on_crash(reason: String) -> void:
	if finished:
		return
	crashed = true
	if mode == "challenge" and str(level.get("goal", {}).get("type", "")) == "no_crash":
		_end_run(reason, false)
	else:
		_end_run(reason, false)


func _on_flip(total: int, combo: int) -> void:
	var reward := Scoring.flip_reward(1, combo)
	run_arc += reward
	hud.combo_label.text = "FLIP! +%d Arc   combo x%d   total %d" % [reward, combo, total]


func _on_smooth_land(_boost: float) -> void:
	pass


func _end_run(title: String, victory: bool) -> void:
	if finished:
		return
	finished = true
	vehicle.set_controls(0.0, 0.0)
	AudioSynth.set_engine_intensity(0.0)
	var dist := vehicle.distance_m()
	var payout := run_arc + Scoring.distance_arc(dist)
	if mode == "infinite":
		SaveManager.add_arc(payout)
		SaveManager.record_highscore(dist, SaveManager.selected_vehicle_id(), vehicle.flips, payout)
	elif victory:
		var reward := int(level.get("reward_arc", 0))
		var first := SaveManager.mark_challenge_complete(str(level.get("id", "")), reward)
		payout += reward if first else 0
		SaveManager.add_arc(run_arc)
	else:
		SaveManager.add_arc(run_arc)
	GameState.last_run = {"distance": dist, "arc": payout, "flips": vehicle.flips, "victory": victory}
	var body := "Distance %d m\nFlips %d\nArc earned %d" % [int(dist), vehicle.flips, payout]
	if mode == "challenge":
		body += "\n%s" % str(level.get("goal", {}).get("label", ""))
	hud.show_summary(title if not victory else "Victory", body)


func _toggle_pause() -> void:
	if finished:
		return
	if paused_run:
		_resume()
	else:
		paused_run = true
		get_tree().paused = true
		hud.show_pause(true)
		# HUD must keep processing while the tree is paused.
		hud.process_mode = Node.PROCESS_MODE_ALWAYS
		touch.process_mode = Node.PROCESS_MODE_ALWAYS
		process_mode = Node.PROCESS_MODE_ALWAYS


func _resume() -> void:
	paused_run = false
	get_tree().paused = false
	hud.show_pause(false)


func _retry() -> void:
	get_tree().paused = false
	if mode == "challenge":
		GameState.start_challenge(GameState.current_level_id)
	else:
		GameState.start_infinite_ride()


func _add_finish_marker(x: float) -> void:
	finish_line = Node2D.new()
	finish_line.position = Vector2(x, terrain.height_at(x) - 70.0)
	add_child(finish_line)
	var pole := Line2D.new()
	pole.width = 4.0
	pole.default_color = Color(1.0, 0.82, 0.35, 0.95)
	pole.points = PackedVector2Array([Vector2(0, 70), Vector2(0, -20)])
	finish_line.add_child(pole)
