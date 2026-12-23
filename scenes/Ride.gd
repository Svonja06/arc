extends Node2D

## Shared Infinite Ride and Challenge Level runner.

var terrain: TerrainGenerator
var vehicle: VehicleRig
var camera: FollowCamera
var backdrop: ParallaxBackdrop
var hud: RideHud
var ride_input: RideInput
var finish_line: Node2D
var shatter: Node2D

var mode: String = "infinite"
var level: Dictionary = {}
var elapsed: float = 0.0
var run_arc: int = 0
var crystal_count: int = 0
var crashed: bool = false
var finished: bool = false
var paused_run: bool = false
var collected: Dictionary = {}
var best_before: float = 0.0


func _ready() -> void:
	mode = GameState.current_mode if GameState.current_mode in ["infinite", "challenge"] else "infinite"
	if mode == "challenge":
		level = ChallengeLoader.load_level(GameState.current_level_id)
		if level.is_empty():
			GameState.go_to_menu()
			return
	best_before = float(SaveManager.data.get("best_distance", 0.0))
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
	terrain.difficulty_scale = 1.0 + clampf(pos.x / 7000.0, 0.0, 1.5) if mode == "infinite" else 1.0
	terrain.ensure_range(pos.x - 400.0, pos.x + 1600.0)
	_read_controls()
	_check_pickups()
	_update_hud()
	_check_end_conditions()
	if hud:
		ride_input.ignore_rect = hud.pause_rect()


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
			"seed": GameState.ride_seed if GameState.ride_seed > 0 else int(Time.get_unix_time_from_system()) % 100000,
			"profile": "parkour",
			"amplitude": 86.0,
			"base_y": 470.0,
			"length": -1.0,
		})
	terrain.ensure_range(0.0, 2200.0)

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

	ride_input = RideInput.new()
	add_child(ride_input)
	ride_input.retry_tapped.connect(_on_retry_tapped)

	if mode == "challenge":
		_add_finish_marker(float(level.get("terrain", {}).get("length", 7600.0)) - 80.0)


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
	var spawn_y := terrain.height_at(spawn_x) - float(tuned.get("suspension_rest", 20.0)) - float(tuned.get("wheel_radius", 18.0)) - 4.0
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
	var rim := {"spoke_count": 6, "rim_width": 3.0, "style": "spoke"}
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
	var gas := 1.0 if ride_input.held else 0.0
	if not vehicle.alive or paused_run:
		gas = 0.0
	vehicle.set_throttle(gas)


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
				if area.global_position.distance_to(pos) < 46.0:
					collected[id] = true
					var kind := str(area.get_meta("kind"))
					vehicle.collect_pickup(kind)
					if kind != "boost":
						var value := Scoring.crystal_value(kind)
						crystal_count += value
						run_arc += value
					else:
						camera.add_shake(0.18)
					area.queue_free()


func _update_hud() -> void:
	hud.update_stats(vehicle.distance_m(), run_arc)
	if mode == "challenge":
		var progress := ChallengeLoader.goal_progress(level, _stats())
		hud.set_goal("%s   %d / %d" % [progress["label"], int(progress["current"]), int(progress["target"])], float(progress["ratio"]))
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


func _check_end_conditions() -> void:
	if vehicle.get_follow_position().y > terrain.kill_y():
		_on_crash("Fell into the void")
		return

	if mode == "challenge":
		var progress := ChallengeLoader.goal_progress(level, _stats())
		if bool(progress["complete"]):
			_end_run("CLEARED", true)
		elif bool(progress["failed"]):
			_end_run("FAILED", false)


func _on_crash(reason: String) -> void:
	if finished:
		return
	crashed = true
	_spawn_shatter()
	camera.add_shake(0.42)
	_end_run(reason.to_upper(), false)


func _on_flip(_total: int, combo: int) -> void:
	var reward := Scoring.flip_reward(1, combo)
	run_arc += reward
	hud.flash_combo("BACKFLIP  +%d!" % reward)


func _on_smooth_land(_boost: float, combo: int) -> void:
	var bonus := Scoring.landing_arc_bonus(combo)
	run_arc += bonus
	camera.add_shake(0.22)
	_spawn_burst(vehicle.get_follow_position(), vehicle.glow_color)
	if combo >= 2:
		hud.flash_combo("PERFECT LANDING  x%d!" % combo)
	else:
		hud.flash_combo("LANDING BOOST  +%d!" % bonus)


func _end_run(title: String, victory: bool) -> void:
	if finished:
		return
	finished = true
	vehicle.set_throttle(0.0)
	AudioSynth.set_engine_intensity(0.0)
	var dist := vehicle.distance_m()
	var payout := run_arc + Scoring.distance_arc(dist)
	var new_best := false
	if mode == "infinite":
		new_best = dist > best_before + 0.5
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
	hud.show_summary(title if not victory else "VICTORY", {
		"distance": dist,
		"flips": vehicle.flips,
		"arc": payout,
		"new_best": new_best,
	})
	ride_input.enabled = false
	ride_input.retry_mode = true
	ride_input.pointer_held = false
	ride_input.held = false


func _toggle_pause() -> void:
	if finished:
		return
	if paused_run:
		_resume()
	else:
		paused_run = true
		get_tree().paused = true
		hud.show_pause(true)
		hud.process_mode = Node.PROCESS_MODE_ALWAYS
		ride_input.process_mode = Node.PROCESS_MODE_ALWAYS
		ride_input.enabled = false
		process_mode = Node.PROCESS_MODE_ALWAYS


func _resume() -> void:
	paused_run = false
	get_tree().paused = false
	hud.show_pause(false)
	ride_input.enabled = true


func _retry() -> void:
	get_tree().paused = false
	if mode == "challenge":
		GameState.start_challenge(GameState.current_level_id)
	else:
		GameState.start_infinite_ride()


func _on_retry_tapped() -> void:
	if finished:
		_retry()


func _add_finish_marker(x: float) -> void:
	finish_line = Node2D.new()
	var y := terrain.base_y
	if not terrain.is_gap(x):
		y = terrain.height_at(x)
	finish_line.position = Vector2(x, y - 70.0)
	add_child(finish_line)
	var pole := Line2D.new()
	pole.width = 4.0
	pole.default_color = Color(1.0, 0.42, 0.92, 0.95)
	pole.points = PackedVector2Array([Vector2(0, 70), Vector2(0, -20)])
	finish_line.add_child(pole)


func _spawn_shatter() -> void:
	if vehicle == null:
		return
	shatter = NeonShatter.new()
	shatter.position = vehicle.get_follow_position()
	shatter.color = vehicle.glow_color
	add_child(shatter)


func _spawn_burst(pos: Vector2, color: Color) -> void:
	var burst := NeonShatter.new()
	burst.position = pos
	burst.color = color
	burst.burst_only = true
	add_child(burst)


class NeonShatter:
	extends Node2D
	var color: Color = Color(0.24, 0.94, 1.0)
	var burst_only: bool = false
	var _t: float = 0.0
	var _bits: Array = []

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var count := 14 if burst_only else 28
		for i in count:
			_bits.append({
				"p": Vector2.ZERO,
				"v": Vector2(rng.randf_range(-220, 220), rng.randf_range(-260, 40)),
				"s": rng.randf_range(3.0, 9.0),
			})

	func _process(delta: float) -> void:
		_t += delta
		for bit in _bits:
			bit["p"] += bit["v"] * delta
			bit["v"].y += 520.0 * delta
		queue_redraw()
		if _t > (0.45 if burst_only else 0.85):
			queue_free()

	func _draw() -> void:
		var fade := 1.0 - clampf(_t / (0.45 if burst_only else 0.85), 0.0, 1.0)
		for bit in _bits:
			var p: Vector2 = bit["p"]
			var s: float = bit["s"]
			draw_rect(Rect2(p, Vector2(s, s * 0.45)), Color(color.r, color.g, color.b, fade), true)
			draw_circle(p, s * 0.35, Color(1, 1, 1, fade * 0.6))
