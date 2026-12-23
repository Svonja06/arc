class_name ParallaxBackdrop
extends Node2D

## Neon night sky, distant city, and horizon glow.

var camera: Camera2D
var _t: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var cam := camera.global_position if camera else Vector2.ZERO
	var view := Vector2(1800, 1100)
	var origin := cam - view * 0.5
	draw_rect(Rect2(origin, view), Color(0.02, 0.025, 0.05, 1.0), true)
	_draw_stars(cam)
	_draw_city(cam, 0.18, Color(0.05, 0.07, 0.13, 1.0), 70.0)
	_draw_city(cam, 0.34, Color(0.06, 0.09, 0.16, 1.0), 48.0)
	draw_rect(Rect2(origin.x, cam.y + 70.0, view.x, 22.0), Color(0.18, 0.7, 0.95, 0.07), true)
	draw_rect(Rect2(origin.x, cam.y + 86.0, view.x, 8.0), Color(1.0, 0.3, 0.85, 0.05), true)


func _draw_city(cam: Vector2, parallax: float, color: Color, height: float) -> void:
	var start_x := cam.x - 1000.0
	var x := start_x
	while x < cam.x + 1000.0:
		var w := 28.0 + fmod(absf(x) * 0.17, 36.0)
		var h := height + fmod(absf(x) * 0.31, 50.0)
		var px := cam.x + (x - cam.x) * parallax
		draw_rect(Rect2(px, cam.y + 40.0 - h, w, h + 80.0), color, true)
		if int(x) % 3 == 0:
			draw_rect(Rect2(px + 6.0, cam.y + 52.0 - h, 4.0, 6.0), Color(0.24, 0.94, 1.0, 0.18), true)
		x += w + 10.0


func _draw_stars(cam: Vector2) -> void:
	for i in 36:
		var sx := cam.x * 0.08 + float((i * 97) % 1400) - 700.0
		var sy := cam.y * 0.05 + float((i * 53) % 280) - 220.0
		var twinkle := 0.28 + 0.4 * sin(_t * 1.7 + float(i))
		draw_circle(Vector2(cam.x + sx * 0.2, cam.y - 190.0 + sy * 0.15), 1.5, Color(0.75, 0.92, 1.0, twinkle))
