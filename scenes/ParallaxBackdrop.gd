class_name ParallaxBackdrop
extends Node2D

## Dark horizon parallax drawn procedurally.

var camera: Camera2D
var _t: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var cam := camera.global_position if camera else Vector2.ZERO
	var view := Vector2(1600, 1000)
	var origin := cam - view * 0.5
	draw_rect(Rect2(origin, view), Color(0.03, 0.045, 0.08, 1.0), true)
	_draw_hills(cam, 0.15, 0.22, Color(0.06, 0.09, 0.16, 1.0), 90.0, 0.004)
	_draw_hills(cam, 0.32, 0.38, Color(0.07, 0.12, 0.20, 1.0), 70.0, 0.007)
	_draw_stars(cam)
	# Horizon glow
	draw_rect(Rect2(origin.x, cam.y + 40.0, view.x, 18.0), Color(0.18, 0.7, 0.9, 0.08), true)


func _draw_hills(cam: Vector2, parallax: float, y_factor: float, color: Color, amp: float, freq: float) -> void:
	var pts := PackedVector2Array()
	var start_x := cam.x - 900.0
	var base := cam.y * y_factor + 280.0
	pts.append(Vector2(start_x, cam.y + 700.0))
	var x := start_x
	while x < cam.x + 900.0:
		var y := base + sin((x * parallax) * freq * 40.0 + _t * 0.05) * amp
		pts.append(Vector2(x, y))
		x += 24.0
	pts.append(Vector2(cam.x + 900.0, cam.y + 700.0))
	if pts.size() >= 3:
		draw_colored_polygon(pts, color)


func _draw_stars(cam: Vector2) -> void:
	for i in 28:
		var sx := cam.x * 0.08 + float((i * 97) % 1400) - 700.0
		var sy := cam.y * 0.05 + float((i * 53) % 280) - 220.0
		var twinkle := 0.35 + 0.35 * sin(_t * 1.7 + float(i))
		draw_circle(Vector2(cam.x + sx * 0.2, cam.y - 180.0 + sy * 0.15), 1.4, Color(0.7, 0.9, 1.0, twinkle))
