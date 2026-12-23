class_name VehicleRig
extends Node2D

## 2D physics rig: chassis + two sprung wheels, air pitch, fuel, flips, crash.

signal crashed(reason: String)
signal flipped(total_flips: int, combo: int)
signal landed_smooth(boost: float)
signal fuel_changed(current: float, capacity: float)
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
var visual: Node2D

var throttle: float = 0.0
var brake: float = 0.0
var fuel: float = 100.0
var fuel_capacity: float = 100.0
var alive: bool = true
var grounded: bool = false
var flips: int = 0
var combo: int = 0
var air_rotation: float = 0.0
var was_airborne: bool = false
var crash_grace: float = 0.85
var paint_color: Color = Color(0.24, 0.94, 1.0)
var glow_color: Color = Color(0.24, 0.94, 1.0)
var rim_style: Dictionary = {"spoke_count": 6, "rim_width": 3.0}

var _head_hits: int = 0
var _built: bool = false


func setup(def: Dictionary, tuned_physics: Dictionary, cosmetics: Dictionary) -> void:
	vehicle_def = def
	physics = tuned_physics
	vehicle_type = str(def.get("type", "bike"))
	fuel_capacity = float(physics.get("fuel_capacity", 100.0))
	fuel = fuel_capacity
	paint_color = Color.html(str(cosmetics.get("paint_color", def.get("visual", {}).get("body_color", "#3cf0ff"))))
	glow_color = Color.html(str(cosmetics.get("glow_color", "#3cf0ff")))
	rim_style = cosmetics.get("rim", {"spoke_count": 6, "rim_width": 3.0})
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


func add_fuel(amount: float) -> void:
	fuel = minf(fuel_capacity, fuel + amount)
	fuel_changed.emit(fuel, fuel_capacity)


func apply_boost(amount: float) -> void:
	if chassis:
		chassis.apply_central_impulse(Vector2(amount * chassis.mass * 0.35, 0.0))
		rear_wheel.apply_central_impulse(Vector2(amount * rear_wheel.mass * 0.2, 0.0))
		front_wheel.apply_central_impulse(Vector2(amount * front_wheel.mass * 0.2, 0.0))


func set_controls(gas: float, brake_amount: float) -> void:
	throttle = clampf(gas, 0.0, 1.0)
	brake = clampf(brake_amount, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if not _built or chassis == null:
		return
	crash_grace = maxf(0.0, crash_grace - delta)
	_update_grounded()
	if alive:
		_apply_drive(delta)
		_apply_air_control()
		_drain_fuel(delta)
		_track_flips(delta)
		_check_crash()
	if visual:
		visual.queue_redraw()
	fuel_changed.emit(fuel, fuel_capacity)


func _build_rig() -> void:
	if _built:
		return
	var radius := float(physics.get("wheel_radius", 18.0))
	var rest := _rest()
	var half := _half_base()

	# Bikes keep the chassis from snagging on the contour; the rider head sensor handles crashes.
	var chassis_mask := 0 if vehicle_type == "bike" else LAYER_TERRAIN
	chassis = _make_body("Chassis", float(physics.get("chassis_mass", 8.0)), LAYER_CHASSIS, chassis_mask)
	chassis.angular_damp = 1.1
	chassis.linear_damp = 0.02
	var chassis_shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var geo: Dictionary = vehicle_def.get("geometry", {})
	rect.size = Vector2(float(geo.get("chassis_width", 70.0)), float(geo.get("chassis_height", 16.0)))
	chassis_shape.shape = rect
	chassis.add_child(chassis_shape)
	var chassis_mat := PhysicsMaterial.new()
	chassis_mat.friction = 0.4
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
	# Pins hold the axles; springs stay light so they add travel without fighting the pins.
	rear_spring.stiffness = 18.0
	front_spring.stiffness = 18.0
	rear_spring.damping = 2.4
	front_spring.damping = 2.4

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

	visual = VehicleDraw.new()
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
	wheel.angular_damp = 0.15
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	wheel.add_child(shape)
	var mat := PhysicsMaterial.new()
	mat.friction = clampf(float(physics.get("grip", 1.0)) * 1.15, 0.8, 2.4)
	mat.bounce = 0.0
	wheel.physics_material_override = mat
	return wheel


func _make_pin(pin_name: String, local_pos: Vector2) -> PinJoint2D:
	var pin := PinJoint2D.new()
	pin.name = pin_name
	pin.position = local_pos
	pin.softness = 0.8
	return pin


func _make_spring(spring_name: String, local_pos: Vector2) -> DampedSpringJoint2D:
	var spring := DampedSpringJoint2D.new()
	spring.name = spring_name
	spring.position = local_pos
	var rest := _rest()
	var travel := float(physics.get("suspension_travel", 14.0))
	spring.rest_length = rest
	spring.length = rest + travel
	spring.stiffness = float(physics.get("suspension_stiffness", 90.0))
	spring.damping = float(physics.get("suspension_damping", 7.0))
	return spring


func _half_base() -> float:
	return float(physics.get("wheelbase", 76.0)) * 0.5


func _rest() -> float:
	return float(physics.get("suspension_rest", 20.0))


func _update_grounded() -> void:
	var rear_hit := rear_wheel.get_colliding_bodies().size() > 0
	var front_hit := front_wheel.get_colliding_bodies().size() > 0
	grounded = rear_hit or front_hit


func _apply_drive(delta: float) -> void:
	var engine := float(physics.get("engine_torque", 20000.0))
	var brake_torque := float(physics.get("brake_torque", 12000.0))
	var max_speed := float(physics.get("max_speed", 540.0))
	var drive := str(physics.get("drive", "rwd"))
	var speed := chassis.linear_velocity.x
	if fuel <= 0.0:
		throttle = 0.0
	if throttle > 0.0 and speed < max_speed:
		var torque := engine * throttle
		rear_wheel.apply_torque(torque)
		if drive == "awd":
			front_wheel.apply_torque(torque * 0.72)
		if grounded:
			chassis.apply_torque(-engine * 0.012 * throttle)
			var drive_force := engine * 0.11 * throttle
			chassis.apply_central_force(Vector2(drive_force, 0.0))
			rear_wheel.apply_central_force(Vector2(drive_force * 0.25, 0.0))
			front_wheel.apply_central_force(Vector2(drive_force * 0.15, 0.0))
	if brake > 0.0:
		rear_wheel.apply_torque(-brake_torque * brake)
		front_wheel.apply_torque(-brake_torque * brake)
		if grounded:
			chassis.apply_torque(engine * 0.01 * brake)
		elif speed > 8.0:
			chassis.apply_central_force(Vector2(-brake_torque * 0.04 * brake, 0.0))
	# Soft speed clamp so upgrades feel faster without launching to infinity.
	if chassis.linear_velocity.x > max_speed * 1.15:
		chassis.linear_velocity.x = lerpf(chassis.linear_velocity.x, max_speed * 1.15, 0.2)
	AudioSynth.set_engine_intensity(0.12 + throttle * 0.7 + clampf(absf(speed) / max_speed, 0.0, 0.3))
	# Keep unused delta referenced for future damping tweaks.
	if delta < 0.0:
		pass


func _apply_air_control() -> void:
	if grounded:
		return
	var air := float(physics.get("air_torque", 10000.0))
	var pitch := throttle - brake
	if absf(pitch) > 0.01:
		chassis.apply_torque(-pitch * air)


func _drain_fuel(delta: float) -> void:
	if throttle > 0.0 and fuel > 0.0:
		fuel = maxf(0.0, fuel - float(physics.get("fuel_drain", 4.0)) * throttle * delta)


func _track_flips(delta: float) -> void:
	if not grounded:
		was_airborne = true
		air_rotation += chassis.angular_velocity * delta
		if absf(air_rotation) >= TAU:
			var count := int(floor(absf(air_rotation) / TAU))
			flips += count
			combo += count
			air_rotation -= signf(air_rotation) * TAU * float(count)
			flipped.emit(flips, combo)
			AudioSynth.play_flip()
	elif was_airborne:
		var impact := absf(chassis.linear_velocity.y)
		if Scoring.landing_is_smooth(chassis.rotation, impact):
			var boost := Scoring.landing_boost(chassis.linear_velocity.length())
			apply_boost(boost)
			landed_smooth.emit(boost)
			AudioSynth.play_land()
		else:
			combo = 0
		air_rotation = 0.0
		was_airborne = false


func _check_crash() -> void:
	if crash_grace > 0.0 or not alive:
		return
	if _head_hits > 0:
		_die("Wrecked" if vehicle_type == "car" else "Rider down")
		return
	if vehicle_type == "car":
		var upside := absf(wrapf(chassis.rotation, -PI, PI)) > 2.2
		if upside and chassis.get_colliding_bodies().size() > 0:
			_die("Rolled")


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
	if kind == "fuel":
		add_fuel(fuel_capacity * 0.28)
		AudioSynth.play_fuel()
	else:
		AudioSynth.play_crystal()
	pickup_collected.emit(kind)


class VehicleDraw:
	extends Node2D
	var rig: VehicleRig

	func _draw() -> void:
		if rig == null or rig.chassis == null:
			return
		var rear := to_local(rig.rear_wheel.global_position)
		var front := to_local(rig.front_wheel.global_position)
		var body := to_local(rig.chassis.global_position)
		var rot := rig.chassis.global_rotation
		var radius := float(rig.physics.get("wheel_radius", 18.0))
		_draw_suspension(body, rear, rig.glow_color)
		_draw_suspension(body, front, rig.glow_color)
		_draw_wheel(rear, radius, rig.rear_wheel.global_rotation)
		_draw_wheel(front, radius, rig.front_wheel.global_rotation)
		_draw_chassis(body, rot)

	func _draw_suspension(from: Vector2, to: Vector2, col: Color) -> void:
		draw_line(from, to, Color(col.r, col.g, col.b, 0.35), 5.0)
		draw_line(from, to, col, 2.0)

	func _draw_wheel(center: Vector2, radius: float, rot: float) -> void:
		draw_circle(center, radius + 3.0, Color(rig.glow_color.r, rig.glow_color.g, rig.glow_color.b, 0.16))
		draw_circle(center, radius, Color(0.08, 0.1, 0.14, 1.0))
		draw_arc(center, radius - 1.0, 0.0, TAU, 28, Color(0.75, 0.8, 0.88, 1.0), 2.4)
		var spokes := int(rig.rim_style.get("spoke_count", 6))
		var rim_w := float(rig.rim_style.get("rim_width", 3.0))
		draw_arc(center, radius * 0.55, 0.0, TAU, 24, rig.paint_color, rim_w)
		if spokes <= 0:
			draw_circle(center, radius * 0.42, rig.paint_color.darkened(0.25))
		else:
			for i in spokes:
				var a := rot + TAU * float(i) / float(spokes)
				var tip := center + Vector2(cos(a), sin(a)) * (radius * 0.72)
				draw_line(center, tip, rig.glow_color, 1.6)
		draw_circle(center, 3.2, Color(0.9, 0.95, 1.0, 1.0))

	func _draw_chassis(center: Vector2, rot: float) -> void:
		var geo: Dictionary = rig.vehicle_def.get("geometry", {})
		var w := float(geo.get("chassis_width", 70.0))
		var h := float(geo.get("chassis_height", 16.0))
		var xf := Transform2D(rot, center)
		if rig.vehicle_type == "bike":
			var pts := PackedVector2Array([
				xf * Vector2(-w * 0.48, h * 0.15),
				xf * Vector2(-w * 0.18, -h * 0.55),
				xf * Vector2(w * 0.22, -h * 0.7),
				xf * Vector2(w * 0.5, -h * 0.1),
				xf * Vector2(w * 0.28, h * 0.45),
				xf * Vector2(-w * 0.4, h * 0.4),
			])
			_draw_safe_polygon(pts, rig.paint_color)
			var head := xf * Vector2(float(geo.get("head_offset", [16, -24])[0]), float(geo.get("head_offset", [16, -24])[1]))
			draw_circle(head, float(geo.get("head_radius", 9.0)), Color(0.92, 0.95, 1.0, 1.0))
			draw_circle(head + Vector2(2, -1).rotated(rot), 2.2, Color(0.1, 0.12, 0.18, 1.0))
		else:
			var pts := PackedVector2Array([
				xf * Vector2(-w * 0.5, h * 0.35),
				xf * Vector2(-w * 0.42, -h * 0.15),
				xf * Vector2(-w * 0.18, -h * 0.85),
				xf * Vector2(w * 0.22, -h * 0.9),
				xf * Vector2(w * 0.48, -h * 0.2),
				xf * Vector2(w * 0.5, h * 0.4),
			])
			_draw_safe_polygon(pts, rig.paint_color)
			var cage_a := xf * Vector2(-w * 0.16, -h * 0.85)
			var cage_b := xf * Vector2(w * 0.2, -h * 0.9)
			draw_line(cage_a, cage_b, rig.glow_color, 3.0)
			draw_circle(xf * Vector2(0, -h * 0.35), 6.0, Color(0.9, 0.95, 1.0, 0.9))

	func _draw_safe_polygon(pts: PackedVector2Array, color: Color) -> void:
		if pts.size() < 3:
			return
		for p in pts:
			if not is_finite(p.x) or not is_finite(p.y):
				return
		draw_colored_polygon(pts, color)
