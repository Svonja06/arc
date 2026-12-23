class_name VehicleRig
extends Node2D

## 2D physics rig: chassis + two sprung wheels, Rider throttle/spin, flips, crash.

signal crashed(reason: String)
signal flipped(total_flips: int, combo: int)
signal landed_smooth(boost: float, combo: int)
signal pickup_collected(kind: String)

const LAYER_TERRAIN := 1
const LAYER_CHASSIS := 2
const LAYER_WHEELS := 4

var vehicle_def: Dictionary = {}
var physics: Dictionary = {}
var vehicle_type: String = "bike"

var chassis: RigidBody2D
var rear_wheel: RigidBody2D
var front_wheel: RigidBody2D
var rear_pin: PinJoint2D
var front_pin: PinJoint2D
var rear_spring: DampedSpringJoint2D
var front_spring: DampedSpringJoint2D
var head_sensor: Area2D
var visual: VehicleVisual

var throttle: float = 0.0
var alive: bool = true
var grounded: bool = false
var contact_grounded: bool = false
var flips: int = 0
var combo: int = 0
var air_rotation: float = 0.0
var air_flips: int = 0
var was_airborne: bool = false
var crash_grace: float = 0.9
var paint_color: Color = Color(0.24, 0.94, 1.0)
var glow_color: Color = Color(0.24, 0.94, 1.0)
var rim_style: Dictionary = {"spoke_count": 6, "rim_width": 3.0, "style": "spoke"}
var last_landing_combo: int = 0

var _head_hits: int = 0
var _built: bool = false
var _was_grounded: bool = false
var _air_time: float = 0.0
var _grounded_time: float = 0.0
var _prev_grounded_time: float = 0.0
var _last_ground_vy: float = 0.0
var _last_ground_rot: float = 0.0
var _climb_vy: float = 0.0
var _climb_rot: float = 0.0
var _climb_rise: float = 0.0
var _ground_y0: float = 0.0
var _coyote: float = 0.0


func setup(def: Dictionary, tuned_physics: Dictionary, cosmetics: Dictionary) -> void:
	vehicle_def = def
	physics = tuned_physics
	vehicle_type = str(def.get("type", "bike"))
	paint_color = Color.html(str(cosmetics.get("paint_color", def.get("visual", {}).get("body_color", "#3cf0ff"))))
	glow_color = Color.html(str(cosmetics.get("glow_color", "#3cf0ff")))
	rim_style = cosmetics.get("rim", {"spoke_count": 6, "rim_width": 3.0, "style": "spoke"})
	_build_rig()


func spawn_at(pos: Vector2) -> void:
	global_position = pos
	if chassis:
		chassis.position = Vector2.ZERO
		rear_wheel.position = Vector2(-_half_base(), _rest())
		front_wheel.position = Vector2(_half_base(), _rest())
		chassis.linear_velocity = Vector2.ZERO
		chassis.angular_velocity = 0.0
		rear_wheel.linear_velocity = Vector2.ZERO
		front_wheel.linear_velocity = Vector2.ZERO
		rear_wheel.angular_velocity = 0.0
		front_wheel.angular_velocity = 0.0
		chassis.rotation = 0.0
		rear_wheel.rotation = 0.0
		front_wheel.rotation = 0.0


func get_follow_position() -> Vector2:
	return chassis.global_position if chassis else global_position


func get_follow_velocity() -> Vector2:
	return chassis.linear_velocity if chassis else Vector2.ZERO


func speed_kph() -> float:
	return absf(get_follow_velocity().x) * 0.18


func distance_m() -> float:
	return maxf(get_follow_position().x / 10.0, 0.0)


func apply_boost(amount: float) -> void:
	if chassis:
		chassis.apply_central_impulse(Vector2(amount * chassis.mass * 0.42, 0.0))
		rear_wheel.apply_central_impulse(Vector2(amount * rear_wheel.mass * 0.28, 0.0))
		front_wheel.apply_central_impulse(Vector2(amount * front_wheel.mass * 0.22, 0.0))


func set_controls(gas: float, _brake_amount: float = 0.0) -> void:
	throttle = clampf(gas, 0.0, 1.0)


func set_throttle(gas: float) -> void:
	throttle = clampf(gas, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if not _built or chassis == null:
		return
	crash_grace = maxf(0.0, crash_grace - delta)
	_update_grounded()
	if contact_grounded:
		_coyote = 0.05
		_grounded_time += delta
		_last_ground_vy = chassis.linear_velocity.y
		_last_ground_rot = chassis.rotation
		_climb_vy = minf(_climb_vy, chassis.linear_velocity.y)
		_climb_rot = minf(_climb_rot, chassis.rotation)
		if _grounded_time <= delta * 1.5:
			_ground_y0 = chassis.global_position.y
			_climb_rise = 0.0
		_climb_rise = maxf(_climb_rise, _ground_y0 - chassis.global_position.y)
	else:
		_coyote = maxf(0.0, _coyote - delta)
		if _was_grounded:
			_prev_grounded_time = _grounded_time
		_grounded_time = 0.0
	if alive:
		_apply_drive(delta)
		_apply_ramp_launch()
		_apply_air_control(delta)
		_track_flips(delta)
		_check_crash()
	_was_grounded = contact_grounded
	if visual:
		visual.queue_redraw()


func _build_rig() -> void:
	if _built:
		return
	var radius := float(physics.get("wheel_radius", 18.0))
	var rest := _rest()
	var half := _half_base()

	var chassis_mask := 0 if vehicle_type == "bike" else LAYER_TERRAIN
	chassis = _make_body("Chassis", float(physics.get("chassis_mass", 8.0)), LAYER_CHASSIS, chassis_mask)
	chassis.angular_damp = 1.15
	chassis.linear_damp = 0.004
	chassis.gravity_scale = 1.0
	var chassis_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var geo: Dictionary = vehicle_def.get("geometry", {})
	rect.size = Vector2(float(geo.get("chassis_width", 70.0)), float(geo.get("chassis_height", 16.0)))
	chassis_shape.shape = rect
	chassis.add_child(chassis_shape)
	var chassis_mat := PhysicsMaterial.new()
	chassis_mat.friction = 0.35
	chassis_mat.bounce = 0.02
	chassis.physics_material_override = chassis_mat
	add_child(chassis)

	rear_wheel = _make_wheel("RearWheel", radius)
	front_wheel = _make_wheel("FrontWheel", radius)
	rear_wheel.position = Vector2(-half, rest)
	front_wheel.position = Vector2(half, rest)
	add_child(rear_wheel)
	add_child(front_wheel)

	rear_pin = _make_pin("RearPin", Vector2(-half, rest))
	front_pin = _make_pin("FrontPin", Vector2(half, rest))
	add_child(rear_pin)
	add_child(front_pin)
	rear_pin.node_a = rear_pin.get_path_to(chassis)
	rear_pin.node_b = rear_pin.get_path_to(rear_wheel)
	front_pin.node_a = front_pin.get_path_to(chassis)
	front_pin.node_b = front_pin.get_path_to(front_wheel)

	rear_spring = _make_spring("RearSpring", Vector2(-half, 0.0))
	front_spring = _make_spring("FrontSpring", Vector2(half, 0.0))
	add_child(rear_spring)
	add_child(front_spring)
	rear_spring.node_a = rear_spring.get_path_to(chassis)
	rear_spring.node_b = rear_spring.get_path_to(rear_wheel)
	front_spring.node_a = front_spring.get_path_to(chassis)
	front_spring.node_b = front_spring.get_path_to(front_wheel)
	var stiffness := float(physics.get("suspension_stiffness", 210.0))
	var damping := float(physics.get("suspension_damping", 18.0))
	rear_spring.stiffness = stiffness
	front_spring.stiffness = stiffness
	rear_spring.damping = damping
	front_spring.damping = damping

	head_sensor = Area2D.new()
	head_sensor.name = "HeadSensor"
	head_sensor.collision_layer = 16
	head_sensor.collision_mask = LAYER_TERRAIN
	head_sensor.monitoring = true
	var head_shape := CollisionShape2D.new()
	var head_circle := CircleShape2D.new()
	head_circle.radius = float(geo.get("head_radius", 9.0))
	head_shape.shape = head_circle
	head_sensor.add_child(head_shape)
	var head_off: Array = geo.get("head_offset", [16.0, -24.0])
	head_sensor.position = Vector2(float(head_off[0]), float(head_off[1]))
	chassis.add_child(head_sensor)
	head_sensor.body_entered.connect(_on_head_body_entered)
	head_sensor.body_exited.connect(_on_head_body_exited)

	visual = VehicleVisual.new()
	visual.rig = self
	add_child(visual)
	_built = true


func _make_body(body_name: String, mass: float, layer: int, mask: int) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.name = body_name
	body.mass = mass
	body.collision_layer = layer
	body.collision_mask = mask
	body.contact_monitor = true
	body.max_contacts_reported = 8
	body.can_sleep = false
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	return body


func _make_wheel(wheel_name: String, radius: float) -> RigidBody2D:
	var wheel := _make_body(wheel_name, float(physics.get("wheel_mass", 1.2)), LAYER_WHEELS, LAYER_TERRAIN)
	wheel.angular_damp = 0.08
	wheel.linear_damp = 0.01
	wheel.gravity_scale = 1.0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	wheel.add_child(shape)
	var mat := PhysicsMaterial.new()
	mat.friction = clampf(float(physics.get("grip", 1.0)) * 1.22, 0.85, 2.6)
	mat.bounce = 0.0
	wheel.physics_material_override = mat
	return wheel


func _make_pin(pin_name: String, local_pos: Vector2) -> PinJoint2D:
	var pin := PinJoint2D.new()
	pin.name = pin_name
	pin.position = local_pos
	pin.softness = 0.0
	return pin


func _make_spring(spring_name: String, local_pos: Vector2) -> DampedSpringJoint2D:
	var spring := DampedSpringJoint2D.new()
	spring.name = spring_name
	spring.position = local_pos
	var rest := _rest()
	var travel := float(physics.get("suspension_travel", 3.2))
	spring.rest_length = rest
	spring.length = rest + travel
	spring.stiffness = float(physics.get("suspension_stiffness", 210.0))
	spring.damping = float(physics.get("suspension_damping", 18.0))
	return spring


func _half_base() -> float:
	return float(physics.get("wheelbase", 76.0)) * 0.5


func _rest() -> float:
	return float(physics.get("suspension_rest", 20.0))


func _update_grounded() -> void:
	var rear_hit := rear_wheel.get_colliding_bodies().size() > 0
	var front_hit := front_wheel.get_colliding_bodies().size() > 0
	contact_grounded = rear_hit or front_hit
	grounded = contact_grounded or _coyote > 0.0


func _apply_drive(delta: float) -> void:
	var engine := float(physics.get("engine_torque", 42000.0))
	var max_speed := float(physics.get("max_speed", 860.0))
	var drive := str(physics.get("drive", "rwd"))
	var speed := chassis.linear_velocity.x
	if throttle > 0.0 and speed < max_speed:
		var torque := engine * throttle
		rear_wheel.apply_torque(torque)
		if drive == "awd":
			front_wheel.apply_torque(torque * 0.74)
		if grounded:
			# Slight wheelie lift while holding throttle on the track.
			chassis.apply_torque(-engine * 0.0025 * throttle)
			var drive_force := engine * 0.28 * throttle
			chassis.apply_central_force(Vector2(drive_force, 0.0))
			rear_wheel.apply_central_force(Vector2(drive_force * 0.34, 0.0))
			front_wheel.apply_central_force(Vector2(drive_force * 0.18, 0.0))
			var slope_assist := engine * 0.10 * throttle * float(physics.get("grip", 1.0))
			chassis.apply_central_force(Vector2(slope_assist, 0.0))
			if chassis.rotation < -0.08:
				# Convert speed into climb so ramp lips launch instead of bogging down.
				chassis.apply_central_force(Vector2(engine * 0.16 * throttle, -engine * 0.10 * throttle))
				rear_wheel.apply_central_force(Vector2(engine * 0.06 * throttle, -engine * 0.04 * throttle))
				if chassis.linear_velocity.x < 420.0:
					chassis.linear_velocity.x = maxf(chassis.linear_velocity.x, 420.0)
			# Keep arcade pace without the old ramp-transition bog-down.
			if speed < max_speed * 0.92:
				var target := minf(speed + 980.0 * throttle * delta, max_speed)
				chassis.linear_velocity.x = lerpf(chassis.linear_velocity.x, target, 0.22)
	if throttle > 0.05 and chassis.linear_velocity.x < 90.0:
		chassis.linear_velocity.x = maxf(chassis.linear_velocity.x, 90.0)
	if contact_grounded:
		var tilt := wrapf(chassis.rotation, -PI, PI)
		if absf(tilt) < 1.15:
			chassis.rotation = lerpf(chassis.rotation, tilt * 0.28, 0.28)
			chassis.angular_velocity *= 0.64
	if chassis.linear_velocity.x > max_speed * 1.28:
		chassis.linear_velocity.x = lerpf(chassis.linear_velocity.x, max_speed * 1.28, 0.18)
	AudioSynth.set_engine_intensity(0.16 + throttle * 0.72 + clampf(absf(speed) / max_speed, 0.0, 0.28))


func _apply_ramp_launch() -> void:
	if contact_grounded:
		_air_time = 0.0
		return
	_air_time += get_physics_process_delta_time()
	var climbing := _climb_rise > 16.0 or _climb_vy < -42.0 or _climb_rot < -0.14
	if _was_grounded and throttle > 0.05 and climbing and _prev_grounded_time > 0.10:
		var speed := maxf(chassis.linear_velocity.x, 0.0)
		var lift := clampf(speed * 0.38 + 180.0, 240.0, 480.0)
		if chassis.linear_velocity.y > -lift:
			chassis.linear_velocity.y = -lift
			rear_wheel.linear_velocity.y = minf(rear_wheel.linear_velocity.y, -lift * 0.92)
			front_wheel.linear_velocity.y = minf(front_wheel.linear_velocity.y, -lift * 0.92)
		chassis.linear_velocity.x = maxf(chassis.linear_velocity.x, speed * 1.04)
	if not contact_grounded and _air_time > 0.02:
		_climb_vy = 0.0
		_climb_rot = 0.0
		_climb_rise = 0.0


func _apply_air_control(delta: float) -> void:
	if grounded or contact_grounded:
		chassis.angular_damp = 1.15
		return
	var air := float(physics.get("air_torque", 24000.0))
	var spin_scale := clampf(air / 24000.0, 0.7, 2.1)
	# Base Air Spin completes a 360 in ~0.50s; upgrades shorten that window.
	var target_spin := -(TAU / 0.45) * spin_scale
	if throttle > 0.01:
		chassis.angular_damp = 0.02
		chassis.angular_velocity = move_toward(chassis.angular_velocity, target_spin * throttle, 140.0 * delta)
		chassis.apply_torque(-throttle * air * 0.2)
	else:
		# Releasing snaps the spin so landings can be lined up.
		chassis.angular_damp = lerpf(chassis.angular_damp, 8.5, 1.0 - exp(-14.0 * delta))
		chassis.angular_velocity = move_toward(chassis.angular_velocity, 0.0, 28.0 * delta)


func wheel_chassis_gap(wheel: RigidBody2D) -> float:
	if chassis == null or wheel == null:
		return 0.0
	return chassis.global_position.distance_to(wheel.global_position)


func max_wheel_chassis_gap() -> float:
	return maxf(wheel_chassis_gap(rear_wheel), wheel_chassis_gap(front_wheel))


func min_wheel_chassis_gap() -> float:
	return minf(wheel_chassis_gap(rear_wheel), wheel_chassis_gap(front_wheel))


func _constrain_wheels() -> void:
	if chassis == null or rear_wheel == null or front_wheel == null:
		return
	var rest := _rest()
	var travel := float(physics.get("suspension_travel", 3.2))
	var half := _half_base()
	var rest_gap := sqrt(half * half + rest * rest)
	var min_gap := rest_gap - travel - 1.0
	var max_gap := rest_gap + travel + 1.5
	_constrain_wheel(rear_wheel, min_gap, max_gap)
	_constrain_wheel(front_wheel, min_gap, max_gap)


func _constrain_wheel(wheel: RigidBody2D, min_gap: float, max_gap: float) -> void:
	var offset := wheel.global_position - chassis.global_position
	var dist := offset.length()
	if dist < 0.001:
		return
	var clamped := clampf(dist, min_gap, max_gap)
	if is_equal_approx(clamped, dist):
		return
	wheel.global_position = chassis.global_position + offset * (clamped / dist)
	var radial := offset / dist
	var rel := wheel.linear_velocity - chassis.linear_velocity
	var radial_speed := rel.dot(radial)
	if dist < min_gap and radial_speed < 0.0:
		wheel.linear_velocity -= radial * radial_speed
	elif dist > max_gap and radial_speed > 0.0:
		wheel.linear_velocity -= radial * radial_speed


func _track_flips(delta: float) -> void:
	if not grounded:
		was_airborne = true
		air_rotation += chassis.angular_velocity * delta
		if absf(air_rotation) >= TAU:
			var count := int(floor(absf(air_rotation) / TAU))
			flips += count
			combo += count
			air_flips += count
			air_rotation -= signf(air_rotation) * TAU * float(count)
			flipped.emit(flips, combo)
			AudioSynth.play_flip()
	elif was_airborne:
		var impact := absf(chassis.linear_velocity.y)
		var upside := absf(wrapf(chassis.rotation, -PI, PI)) > 1.72
		if upside:
			_die("Landed upside-down")
		elif Scoring.landing_is_smooth(chassis.rotation, impact) and air_flips > 0:
			var boost := Scoring.landing_boost(
				chassis.linear_velocity.length(),
				combo,
				float(physics.get("landing_boost", 1.0))
			)
			apply_boost(boost)
			last_landing_combo = combo
			landed_smooth.emit(boost, combo)
			AudioSynth.play_land()
		elif Scoring.landing_is_smooth(chassis.rotation, impact):
			combo = maxi(combo, 0)
			AudioSynth.play_land()
		else:
			combo = 0
		air_rotation = 0.0
		air_flips = 0
		was_airborne = false


func _check_crash() -> void:
	if crash_grace > 0.0 or not alive:
		return
	if _head_hits > 0:
		_die("Wrecked" if vehicle_type == "car" else "Wipeout")
		return
	if grounded:
		var tilt := absf(wrapf(chassis.rotation, -PI, PI))
		if tilt > 2.05:
			_die("Rolled" if vehicle_type == "car" else "Landed upside-down")


func _die(reason: String) -> void:
	if not alive:
		return
	alive = false
	throttle = 0.0
	AudioSynth.play_crash()
	crashed.emit(reason)


func _on_head_body_entered(body: Node) -> void:
	if body is StaticBody2D:
		_head_hits += 1


func _on_head_body_exited(body: Node) -> void:
	if body is StaticBody2D:
		_head_hits = maxi(_head_hits - 1, 0)


func collect_pickup(kind: String) -> void:
	if kind == "boost":
		apply_boost(70.0 * float(physics.get("landing_boost", 1.0)))
		AudioSynth.play_land()
	else:
		AudioSynth.play_crystal()
	pickup_collected.emit(kind)
