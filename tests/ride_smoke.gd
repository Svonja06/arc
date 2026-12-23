extends Node

## Runs Infinite Ride with throttle held and reports whether the vehicle stays alive and moves.


func _ready() -> void:
	GameState.current_mode = "infinite"
	var packed: PackedScene = load("res://scenes/ride.tscn")
	var ride: Node = packed.instantiate()
	add_child(ride)
	await get_tree().process_frame
	await get_tree().physics_frame

	var vehicle: VehicleRig = ride.vehicle
	if vehicle == null or vehicle.chassis == null:
		print("FAIL  vehicle missing")
		get_tree().quit(1)
		return

	var start_x := vehicle.get_follow_position().x
	var start_y := vehicle.get_follow_position().y
	var max_speed := 0.0
	print("START pos=(%.1f, %.1f)" % [start_x, start_y])
	print("CHASSIS %s WHEELS rear=%s front=%s" % [
		str(vehicle.chassis.global_position),
		str(vehicle.rear_wheel.global_position),
		str(vehicle.front_wheel.global_position),
	])

	Input.action_press("accelerate")
	for i in 90:
		if i in [1, 10, 30, 60]:
			print("t=%d chassis=%s vel=%s hits=%d rear=%s front=%s alive=%s head=%d grounded=%s" % [
				i,
				str(vehicle.chassis.global_position),
				str(vehicle.chassis.linear_velocity),
				vehicle.chassis.get_colliding_bodies().size(),
				str(vehicle.rear_wheel.global_position),
				str(vehicle.front_wheel.global_position),
				str(vehicle.alive),
				vehicle._head_hits,
				str(vehicle.grounded),
			])
		max_speed = maxf(max_speed, vehicle.get_follow_velocity().length())
		await get_tree().physics_frame
	Input.action_release("accelerate")

	var pos := vehicle.get_follow_position()
	var speed := vehicle.get_follow_velocity().length()
	print("AFTER 1.5s pos=(%.1f, %.1f) speed=%.1f alive=%s grounded=%s dist=%.1f" % [
		pos.x, pos.y, speed, str(vehicle.alive), str(vehicle.grounded), vehicle.distance_m()
	])

	var ok := true
	if ride.hud != null and ride.hud.get("fuel_bar") != null:
		print("FAIL  fuel gauge still present")
		ok = false
	if ride.get("touch") != null:
		print("FAIL  pedal touch controls still present")
		ok = false
	if ride.ride_input == null:
		print("FAIL  RideInput missing")
		ok = false
	if not vehicle.alive:
		print("FAIL  vehicle crashed during smoke throttle")
		ok = false
	if pos.x < start_x + 140.0:
		print("FAIL  vehicle did not travel forward")
		ok = false
	if max_speed < 140.0:
		print("FAIL  vehicle never reached ride speed (max=%.1f end=%.1f)" % [max_speed, speed])
		ok = false
	var ground := 470.0
	if ride.terrain:
		if ride.terrain.is_gap(pos.x):
			ground = ride.terrain.base_y
		else:
			ground = ride.terrain.height_at(pos.x)
	if pos.y > ground + 40.0:
		print("FAIL  chassis sank into terrain (ground=%.1f)" % ground)
		ok = false
	if pos.y < ground - 520.0:
		print("FAIL  vehicle launched off the world")
		ok = false
	var rest := float(vehicle.physics.get("suspension_rest", 20.0))
	var travel := float(vehicle.physics.get("suspension_travel", 3.2))
	var half := float(vehicle.physics.get("wheelbase", 78.0)) * 0.5
	var rest_gap := sqrt(half * half + rest * rest)
	if vehicle.alive and vehicle.min_wheel_chassis_gap() < rest_gap - travel - 2.0:
		print("FAIL  wheel compressed into the chassis (gap=%.2f)" % vehicle.min_wheel_chassis_gap())
		ok = false
	if vehicle.alive and vehicle.max_wheel_chassis_gap() > rest_gap + travel + 3.0:
		print("FAIL  wheel-to-chassis distance exceeded stiff travel (gap=%.2f)" % vehicle.max_wheel_chassis_gap())
		ok = false
	if vehicle.get("fuel") != null:
		print("FAIL  vehicle still tracks fuel")
		ok = false

	print("=== Ride smoke %s ===" % ("OK" if ok else "FAILED"))
	get_tree().quit(0 if ok else 1)
