class_name VehicleVisual
extends Node2D

## Sharp neon-arcade silhouettes for bikes and cars, plus garage showcase drawing.

var rig: VehicleRig
var showcase_def: Dictionary = {}
var showcase_paint: Color = Color(0.24, 0.94, 1.0)
var showcase_glow: Color = Color(0.24, 0.94, 1.0)
var showcase_rim: Dictionary = {"spoke_count": 6, "rim_width": 3.0, "style": "spoke"}
var showcase_time: float = 0.0
var trail: Line2D
var _lean: float = 0.0


func _ready() -> void:
	trail = Line2D.new()
	trail.width = 7.0
	trail.default_color = Color(0.24, 0.94, 1.0, 0.0)
	trail.z_index = -1
	trail.top_level = true
	add_child(trail)


func _process(delta: float) -> void:
	showcase_time += delta
	if rig != null and rig.chassis != null:
		var target_lean := 0.0
		if rig.throttle > 0.05:
			target_lean = -0.12 if rig.grounded else -0.22
		_lean = lerpf(_lean, target_lean, 1.0 - exp(-8.0 * delta))
		_update_trail()
	queue_redraw()


func show_showcase(def: Dictionary, paint: Color, glow: Color, rim: Dictionary) -> void:
	showcase_def = def
	showcase_paint = paint
	showcase_glow = glow
	showcase_rim = rim
	queue_redraw()


func _update_trail() -> void:
	if trail == null or rig == null or rig.rear_wheel == null:
		return
	var glow := rig.glow_color
	trail.default_color = Color(glow.r, glow.g, glow.b, 0.55 if rig.throttle > 0.05 else 0.18)
	var tip := rig.rear_wheel.global_position + Vector2(-10, 6)
	trail.add_point(tip)
	while trail.get_point_count() > 18:
		trail.remove_point(0)
	if not rig.alive:
		trail.clear_points()


func _draw() -> void:
	if rig != null and rig.chassis != null:
		_draw_rig()
	elif not showcase_def.is_empty():
		_draw_showcase()


func _draw_rig() -> void:
	var rear := to_local(rig.rear_wheel.global_position)
	var front := to_local(rig.front_wheel.global_position)
	var body := to_local(rig.chassis.global_position)
	var rot := rig.chassis.global_rotation
	var radius := float(rig.physics.get("wheel_radius", 18.0))
	_draw_underglow(body, rot, rig.glow_color)
	_draw_wheel(rear, radius, rig.rear_wheel.global_rotation, rig.paint_color, rig.glow_color, rig.rim_style)
	_draw_wheel(front, radius, rig.front_wheel.global_rotation, rig.paint_color, rig.glow_color, rig.rim_style)
	_draw_vehicle(body, rot, rear, front, rig.vehicle_def, rig.paint_color, rig.glow_color, _lean, rig.throttle)


func _draw_showcase() -> void:
	var def := showcase_def
	var radius := float(def.get("physics", {}).get("wheel_radius", 18.0)) * 1.35
	var half := float(def.get("physics", {}).get("wheelbase", 76.0)) * 0.68
	var origin := Vector2.ZERO
	var rear := origin + Vector2(-half, 22)
	var front := origin + Vector2(half, 22)
	var spin := showcase_time * 4.2
	var pulse := 0.18 + 0.10 * sin(showcase_time * 3.4)
	draw_circle(origin + Vector2(0, 34), 54.0, Color(showcase_glow.r, showcase_glow.g, showcase_glow.b, pulse))
	_draw_wheel(rear, radius, spin, showcase_paint, showcase_glow, showcase_rim)
	_draw_wheel(front, radius, spin, showcase_paint, showcase_glow, showcase_rim)
	_draw_vehicle(origin, 0.0, rear, front, def, showcase_paint, showcase_glow, sin(showcase_time * 1.6) * 0.04, 0.35)


func _draw_underglow(center: Vector2, rot: float, glow: Color) -> void:
	var xf := Transform2D(rot, center)
	draw_circle(xf * Vector2(0, 16), 28.0, Color(glow.r, glow.g, glow.b, 0.10))


func _draw_wheel(center: Vector2, radius: float, rot: float, paint: Color, glow: Color, rim: Dictionary) -> void:
	draw_circle(center, radius + 5.0, Color(glow.r, glow.g, glow.b, 0.16))
	draw_circle(center, radius, Color(0.05, 0.06, 0.09, 1.0))
	draw_arc(center, radius - 1.2, 0.0, TAU, 32, Color(0.18, 0.2, 0.26, 1.0), 4.0)
	draw_arc(center, radius - 1.0, 0.0, TAU, 32, glow, 2.4)
	var style := str(rim.get("style", "spoke"))
	var spokes := int(rim.get("spoke_count", 6))
	var rim_w := float(rim.get("rim_width", 3.0))
	draw_arc(center, radius * 0.62, 0.0, TAU, 28, paint, rim_w)
	if style == "hubless":
		draw_arc(center, radius * 0.38, 0.0, TAU, 24, glow, 3.0)
		draw_arc(center, radius * 0.22, rot, rot + PI * 1.4, 16, paint.lightened(0.2), 2.0)
	elif style == "disc" or spokes <= 0:
		draw_circle(center, radius * 0.42, paint.darkened(0.2))
		draw_circle(center, radius * 0.18, glow)
	else:
		var count := spokes if style != "star" else 5
		for i in count:
			var a := rot + TAU * float(i) / float(count)
			var inner := center + Vector2(cos(a), sin(a)) * (radius * 0.16)
			var tip := center + Vector2(cos(a), sin(a)) * (radius * 0.74)
			draw_line(inner, tip, glow if style != "mesh" else paint.lightened(0.15), 1.7 if style != "mesh" else 1.2)
		draw_circle(center, 3.4, Color(0.92, 0.96, 1.0, 1.0))


func _draw_vehicle(center: Vector2, rot: float, rear: Vector2, front: Vector2, def: Dictionary, paint: Color, glow: Color, lean: float, throttle: float) -> void:
	var silhouette := str(def.get("silhouette", "street_bike" if str(def.get("type", "bike")) == "bike" else "buggy"))
	match silhouette:
		"stunt_bike":
			_draw_bike(center, rot, rear, front, paint, glow, lean, throttle, true)
		"buggy":
			_draw_car(center, rot, rear, front, paint, glow, throttle, false)
		"monster":
			_draw_car(center, rot, rear, front, paint, glow, throttle, true)
		_:
			_draw_bike(center, rot, rear, front, paint, glow, lean, throttle, false)


func _draw_bike(center: Vector2, rot: float, rear: Vector2, front: Vector2, paint: Color, glow: Color, lean: float, throttle: float, aggressive: bool) -> void:
	var xf := Transform2D(rot, center)
	var dark := Color(0.07, 0.09, 0.13, 1.0)
	# Swingarm and forks
	draw_line(rear, xf * Vector2(-8, 2), glow.darkened(0.1), 3.0)
	draw_line(xf * Vector2(18, -2), front, glow, 3.2)
	draw_line(xf * Vector2(16, -10), xf * Vector2(28, -22), paint.lightened(0.1), 2.4)
	# Engine block + Arc core
	_poly(xf, [
		Vector2(-10, -2), Vector2(12, -4), Vector2(14, 10), Vector2(-12, 11)
	], dark)
	draw_circle(xf * Vector2(1, 4), 6.5, Color(glow.r, glow.g, glow.b, 0.28))
	draw_circle(xf * Vector2(1, 4), 3.6, glow)
	# Tank / fairing / tail
	var nose := 30.0 if aggressive else 26.0
	_poly(xf, [
		Vector2(-28, 2),
		Vector2(-22, -10),
		Vector2(-6, -16),
		Vector2(10, -15),
		Vector2(nose, -8),
		Vector2(24, 2),
		Vector2(8, 8),
		Vector2(-18, 8),
	], paint)
	_poly(xf, [
		Vector2(-8, -15),
		Vector2(12, -14),
		Vector2(10, -8),
		Vector2(-6, -8),
	], paint.lightened(0.18))
	_poly(xf, [
		Vector2(-30, 0),
		Vector2(-18, -12),
		Vector2(-12, -6),
		Vector2(-24, 6),
	], paint.darkened(0.12))
	# Seat
	draw_line(xf * Vector2(-18, -8), xf * Vector2(-4, -9), Color(0.08, 0.1, 0.14), 4.0)
	# Handlebars
	draw_line(xf * Vector2(20, -20), xf * Vector2(30, -24), glow, 2.2)
	# Exhaust flame
	if throttle > 0.05:
		var flame := 10.0 + throttle * 10.0
		draw_colored_polygon(PackedVector2Array([
			xf * Vector2(-30, 4),
			xf * Vector2(-30 - flame, 1),
			xf * Vector2(-30, 8),
		]), Color(glow.r, glow.g, glow.b, 0.7))
	_draw_rider(xf, glow, lean, aggressive)


func _draw_rider(xf: Transform2D, glow: Color, lean: float, aggressive: bool) -> void:
	var body := Color(0.08, 0.1, 0.16, 0.96)
	var hip := xf * Vector2(-8, -12)
	var shoulder := xf * (Vector2(4, -28) + Vector2(lean * 18.0, 0))
	var head := xf * (Vector2(10, -40) + Vector2(lean * 22.0, lean * 6.0))
	var hands := xf * Vector2(26, -22)
	# Torso
	draw_line(hip, shoulder, body, 7.0)
	draw_line(hip, shoulder, glow.darkened(0.35), 2.0)
	# Arms
	draw_line(shoulder, hands, body, 4.0)
	draw_line(shoulder, hands, glow, 1.4)
	# Helmet
	draw_circle(head, 8.2 if aggressive else 7.6, Color(0.12, 0.14, 0.2, 1.0))
	draw_arc(head, 8.0, -0.4, 2.4, 12, glow, 1.6)
	var visor_a := head + Vector2(2.2, -1.2).rotated(xf.get_rotation())
	draw_circle(visor_a, 3.1, glow)
	draw_circle(visor_a + Vector2(0.8, -0.4), 1.2, Color(1, 1, 1, 0.7))


func _draw_car(center: Vector2, rot: float, rear: Vector2, front: Vector2, paint: Color, glow: Color, throttle: float, monster: bool) -> void:
	var xf := Transform2D(rot, center)
	var dark := Color(0.07, 0.09, 0.13, 1.0)
	# Suspension struts
	draw_line(xf * Vector2(-28, 6), rear, glow, 2.6)
	draw_line(xf * Vector2(30, 6), front, glow, 2.6)
	draw_line(xf * Vector2(-18, 2), rear + Vector2(8, -10).rotated(rot), paint.darkened(0.1), 2.0)
	draw_line(xf * Vector2(20, 2), front + Vector2(-8, -10).rotated(rot), paint.darkened(0.1), 2.0)
	if monster:
		_poly(xf, [
			Vector2(-48, 8), Vector2(-44, -10), Vector2(-28, -22), Vector2(18, -24),
			Vector2(42, -12), Vector2(50, 6), Vector2(36, 14), Vector2(-36, 14),
		], paint)
		_poly(xf, [
			Vector2(-18, -22), Vector2(16, -23), Vector2(14, -10), Vector2(-16, -9),
		], Color(0.08, 0.16, 0.22, 0.92))
		draw_line(xf * Vector2(-46, -8), xf * Vector2(-58, -18), glow, 3.0)
		draw_line(xf * Vector2(-58, -18), xf * Vector2(-40, -20), glow, 3.0)
	else:
		_poly(xf, [
			Vector2(-46, 6), Vector2(-40, -8), Vector2(-18, -20), Vector2(16, -22),
			Vector2(40, -8), Vector2(48, 4), Vector2(30, 12), Vector2(-34, 12),
		], paint)
		_poly(xf, [
			Vector2(-12, -20), Vector2(18, -21), Vector2(16, -8), Vector2(-10, -8),
		], Color(0.07, 0.14, 0.2, 0.9))
		draw_line(xf * Vector2(-40, -6), xf * Vector2(-54, -16), glow, 2.6)
		draw_line(xf * Vector2(-54, -16), xf * Vector2(-36, -18), glow, 2.6)
	# Roll cage
	draw_line(xf * Vector2(-16, -20), xf * Vector2(14, -21), glow, 2.4)
	draw_line(xf * Vector2(-16, -20), xf * Vector2(-20, -6), glow, 2.0)
	draw_line(xf * Vector2(14, -21), xf * Vector2(18, -6), glow, 2.0)
	# Arc core, lights
	draw_circle(xf * Vector2(0, -2), 5.0, Color(glow.r, glow.g, glow.b, 0.3))
	draw_circle(xf * Vector2(0, -2), 2.8, glow)
	draw_circle(xf * Vector2(44, -2), 3.2, Color(0.85, 0.98, 1.0, 0.95))
	draw_circle(xf * Vector2(-44, 0), 2.8, Color(1.0, 0.28, 0.42, 0.95))
	if throttle > 0.05:
		draw_colored_polygon(PackedVector2Array([
			xf * Vector2(-48, 4),
			xf * Vector2(-62 - throttle * 8.0, 2),
			xf * Vector2(-48, 9),
		]), Color(glow.r, glow.g, glow.b, 0.65))
	# Tiny driver helmet in canopy
	draw_circle(xf * Vector2(2, -13), 4.4, dark)
	draw_circle(xf * Vector2(3.4, -13.4), 1.8, glow)


func _poly(xf: Transform2D, local_pts: Array, color: Color) -> void:
	var pts := PackedVector2Array()
	for p in local_pts:
		pts.append(xf * p)
	if pts.size() < 3:
		return
	draw_colored_polygon(pts, color)
	for i in pts.size():
		draw_line(pts[i], pts[(i + 1) % pts.size()], color.lightened(0.18), 1.2)
