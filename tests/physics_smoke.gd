extends Node

## Headless arcade physics checks: gap clears, stiff suspension, and air-flip timing.


func _ready() -> void:
	print("=== Arc physics smoke ===")
	var ok := true
	ok = await _test_air_flip() and ok
	var parkour_ok := await _test_suspension_and_gaps()
	if not parkour_ok:
		print("NOTE  retrying parkour smoke once")
		parkour_ok = await _test_suspension_and_gaps()
	ok = parkour_ok and ok
	print("=== Physics smoke %s ===" % ("OK" if ok else "FAILED"))
	get_tree().quit(0 if ok else 1)


func _starter_rig() -> VehicleRig:
	var def := ContentRegistry.get_vehicle("starter_dirt_bike")
	var tuned := UpgradeMath.apply_upgrades(def.get("physics", {}), "starter_dirt_bike", {
		"engine": 1, "suspension": 1, "grip": 1, "air_spin": 1, "landing_boost": 1
	})
	var rig := VehicleRig.new()
	add_child(rig)
	rig.setup(def, tuned, {"paint_color": "#3cf0ff", "glow_color": "#3cf0ff"})
	return rig


func _test_air_flip() -> bool:
	var rig := _starter_rig()
	rig.spawn_at(Vector2(0, -400))
	rig.crash_grace = 8.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	rig.set_throttle(1.0)
	var elapsed := 0.0
	var flipped := false
	var start_rot := rig.chassis.rotation
	while elapsed < 0.60:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		if rig.flips >= 1 or absf(rig.air_rotation) >= TAU * 0.98:
			flipped = true
			break
	print("AIRFLIP elapsed=%.3f flips=%d rot=%.3f air_rot=%.3f angvel=%.2f grounded=%s" % [
		elapsed, rig.flips, rig.chassis.rotation, rig.air_rotation, rig.chassis.angular_velocity, str(rig.grounded)
	])
	var ok := flipped and elapsed <= 0.60
	if not ok:
		print("FAIL  holding airborne did not complete a 360 backflip within 0.60s")
	else:
		print("PASS  airborne hold completes a 360 backflip within 0.60s")
	rig.queue_free()
	await get_tree().process_frame
	return ok


func _test_suspension_and_gaps() -> bool:
	GameState.current_mode = "infinite"
	GameState.current_level_id = ""
	GameState.ride_seed = 11
	var packed: PackedScene = load("res://scenes/ride.tscn")
	var ride: Node = packed.instantiate()
	add_child(ride)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	var vehicle: VehicleRig = ride.vehicle
	if vehicle == null or vehicle.chassis == null:
		print("FAIL  physics ride vehicle missing")
		return false
	if ride.ride_input:
		ride.ride_input.enabled = true
		ride.ride_input.pointer_held = true
		ride.ride_input.held = true

	var rest := float(vehicle.physics.get("suspension_rest", 20.0))
	var travel := float(vehicle.physics.get("suspension_travel", 3.2))
	var half := float(vehicle.physics.get("wheelbase", 78.0)) * 0.5
	var rest_gap := sqrt(half * half + rest * rest)
	# Diagonal rest gap stays tight so wheels cannot bury into the chassis.
	var min_allowed := rest_gap - travel - 6.0
	var max_allowed := rest_gap + travel + 14.0
	var min_gap := 999.0
	var max_gap := 0.0
	var min_speed_on_ramp := 9999.0
	var max_speed := 0.0
	var gaps_cleared := 0
	var was_in_gap := false
	var start_x := vehicle.get_follow_position().x
	var fell := false
	var was_grounded := true

	Input.action_press("accelerate")
	vehicle.set_throttle(1.0)
	var air_hold := 0.0
	for i in 720:
		await get_tree().physics_frame
		if vehicle == null or not is_instance_valid(vehicle) or vehicle.chassis == null:
			print("FAIL  vehicle disappeared during parkour smoke")
			Input.action_release("accelerate")
			return false
		var gap_now := vehicle.min_wheel_chassis_gap()
		var gap_far := vehicle.max_wheel_chassis_gap()
		min_gap = minf(min_gap, gap_now)
		max_gap = maxf(max_gap, gap_far)
		var speed := vehicle.get_follow_velocity().x
		max_speed = maxf(max_speed, speed)
		var pos := vehicle.get_follow_position()
		if ride.terrain and not ride.terrain.is_gap(pos.x):
			var slope: float = ride.terrain.slope_at(pos.x)
			if slope < -0.18 and vehicle.contact_grounded and speed > 0.0:
				min_speed_on_ramp = minf(min_speed_on_ramp, speed)
		if vehicle.contact_grounded:
			if ride.ride_input:
				ride.ride_input.pointer_held = true
				ride.ride_input.held = true
			vehicle.set_throttle(1.0)
			air_hold = 0.0
			was_grounded = true
		else:
			air_hold += get_physics_process_delta_time()
			# Hold throttle on the track; release in the air so drops and landings stay upright.
			if ride.ride_input:
				ride.ride_input.pointer_held = false
				ride.ride_input.held = false
			vehicle.set_throttle(0.0)
			was_grounded = false
		if ride.terrain and ride.terrain.is_gap(pos.x):
			was_in_gap = true
		elif was_in_gap:
			gaps_cleared += 1
			was_in_gap = false
		if pos.y > ride.terrain.kill_y() or not vehicle.alive:
			fell = true
			print("NOTE  ride ended at t=%d x=%.1f y=%.1f alive=%s gaps=%d rot=%.2f grounded=%s crashed=%s" % [
				i, pos.x, pos.y, str(vehicle.alive), gaps_cleared, vehicle.chassis.rotation, str(vehicle.grounded), str(ride.crashed)
			])
			break
		if gaps_cleared >= 3 and vehicle.alive and pos.x > start_x + 900.0:
			break
	Input.action_release("accelerate")

	var pos := vehicle.get_follow_position()
	print("PARKOUR x=%.1f dist=%.1f gaps=%d min_gap=%.2f max_gap=%.2f max_speed=%.1f ramp_speed=%.1f alive=%s" % [
		pos.x, vehicle.distance_m(), gaps_cleared, min_gap, max_gap, max_speed, min_speed_on_ramp, str(vehicle.alive)
	])

	var ok := true
	if min_gap < min_allowed:
		print("FAIL  wheel clipped toward chassis (min_gap=%.2f allowed=%.2f)" % [min_gap, min_allowed])
		ok = false
	else:
		print("PASS  wheel-to-chassis distance stays above clip threshold (min=%.2f)" % min_gap)
	if max_gap > max_allowed:
		print("FAIL  suspension travel too loose (max_gap=%.2f allowed=%.2f)" % [max_gap, max_allowed])
		ok = false
	else:
		print("PASS  wheel-to-chassis distance stays tightly bounded")
	if fell or not vehicle.alive:
		print("FAIL  stock starter bike fell short or crashed on early parkour gaps")
		ok = false
	elif gaps_cleared < 3:
		print("FAIL  stock starter bike cleared only %d gaps" % gaps_cleared)
		ok = false
	else:
		print("PASS  stock starter bike cleared %d parkour gaps" % gaps_cleared)
	if min_speed_on_ramp < 80.0:
		print("FAIL  ramp transition scrubbed speed (min ramp speed=%.1f)" % min_speed_on_ramp)
		ok = false
	else:
		print("PASS  ramp transitions keep arcade speed")
	if max_speed < 280.0:
		print("FAIL  starter bike never reached launch speed")
		ok = false

	ride.queue_free()
	await get_tree().process_frame
	return ok
