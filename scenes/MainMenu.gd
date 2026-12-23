extends Control

var _bg: MenuBackdrop


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	_bg = MenuBackdrop.new()
	_bg.set_anchors_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_build()
	get_viewport().size_changed.connect(_rebuild)


func _rebuild() -> void:
	for child in get_children():
		if child == _bg:
			continue
		remove_child(child)
		child.free()
	_build()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(PRESET_FULL_RECT)
	add_child(root)

	var portrait := UiKit.is_portrait()
	var scale := UiKit.ui_scale()
	var title := UiKit.title("ARC", 72 if portrait else 86)
	title.set_anchors_preset(PRESET_CENTER_TOP)
	title.anchor_left = 0.5
	title.anchor_right = 0.5
	title.offset_left = -200
	title.offset_right = 200
	title.offset_top = 36.0 * scale
	title.offset_bottom = 128.0 * scale
	root.add_child(title)

	var subtitle := UiKit.body("NEON STUNT  ·  PARKOUR RIDE", 16)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", UiKit.MUTED)
	subtitle.set_anchors_preset(PRESET_CENTER_TOP)
	subtitle.anchor_left = 0.5
	subtitle.anchor_right = 0.5
	subtitle.offset_left = -240
	subtitle.offset_right = 240
	subtitle.offset_top = 124.0 * scale
	subtitle.offset_bottom = 156.0 * scale
	root.add_child(subtitle)

	var stats := UiKit.body("ARC  %d      BEST  %d m" % [SaveManager.get_arc(), int(SaveManager.data.get("best_distance", 0.0))], 16)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_color_override("font_color", UiKit.CYAN)
	stats.set_anchors_preset(PRESET_CENTER_TOP)
	stats.anchor_left = 0.5
	stats.anchor_right = 0.5
	stats.offset_left = -220
	stats.offset_right = 220
	stats.offset_top = 156.0 * scale
	stats.offset_bottom = 188.0 * scale
	root.add_child(stats)

	var play := UiKit.primary_button("PLAY", Vector2(280, 68))
	play.set_anchors_preset(PRESET_CENTER)
	play.offset_left = -150
	play.offset_right = 150
	play.offset_top = 70.0 if not portrait else 40.0
	play.offset_bottom = 148.0 if not portrait else 124.0
	play.pressed.connect(GameState.start_infinite_ride)
	root.add_child(play)

	var nav: BoxContainer = VBoxContainer.new() if portrait else HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 12)
	nav.set_anchors_preset(PRESET_CENTER_BOTTOM)
	nav.anchor_left = 0.08 if portrait else 0.5
	nav.anchor_right = 0.92 if portrait else 0.5
	nav.offset_left = 0.0 if portrait else -340.0
	nav.offset_right = 0.0 if portrait else 340.0
	nav.offset_top = -280.0 if portrait else -92.0
	nav.offset_bottom = -48.0 if portrait else -40.0
	root.add_child(nav)

	if FeatureFlags.is_enabled("challenge_levels", true):
		var challenges := UiKit.pill_button("CHALLENGES")
		challenges.pressed.connect(GameState.open_challenge_select)
		nav.add_child(challenges)
	if FeatureFlags.is_enabled("garage_customization", true):
		var garage := UiKit.pill_button("GARAGE")
		garage.pressed.connect(GameState.open_garage)
		nav.add_child(garage)
	if FeatureFlags.is_enabled("local_highscores", true):
		var scores := UiKit.pill_button("SCORES")
		scores.pressed.connect(GameState.open_highscores)
		nav.add_child(scores)
	var settings := UiKit.pill_button("SETTINGS")
	settings.pressed.connect(GameState.open_settings)
	nav.add_child(settings)

	var hint := UiKit.body("Hold anywhere  ·  gas on the track, backflip in the air", 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	hint.set_anchors_preset(PRESET_CENTER_BOTTOM)
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.offset_left = -300
	hint.offset_right = 300
	hint.offset_top = -40
	hint.offset_bottom = -10
	root.add_child(hint)


class MenuBackdrop:
	extends Control
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.024, 0.045, 1), true)
		for i in 24:
			var sx := fmod(float(i * 97) + _t * 12.0, size.x)
			var sy := 40.0 + float((i * 53) % 180)
			draw_circle(Vector2(sx, sy), 1.4, Color(0.7, 0.9, 1.0, 0.35 + 0.25 * sin(_t + float(i))))
		var base := size.y * 0.72
		var pts := PackedVector2Array()
		pts.append(Vector2(0, size.y))
		var x := 0.0
		while x <= size.x:
			var y := base + sin(x * 0.012 + _t * 0.6) * 18.0
			if fmod(x + _t * 80.0, 280.0) < 70.0:
				y -= 46.0
			pts.append(Vector2(x, y))
			x += 16.0
		pts.append(Vector2(size.x, size.y))
		draw_colored_polygon(pts, Color(0.04, 0.06, 0.11, 1))
		var line := PackedVector2Array()
		for p in pts:
			if p.y < size.y - 1.0:
				line.append(p)
		if line.size() >= 2:
			draw_polyline(line, Color(0.24, 0.94, 1.0, 0.85), 3.0)
		_draw_bike(Vector2(size.x * 0.5 + sin(_t * 0.7) * 40.0, base - 28.0), _t)


	func _draw_bike(pos: Vector2, t: float) -> void:
		var glow := Color(0.24, 0.94, 1.0, 0.95)
		var paint := Color(0.35, 0.95, 1.0, 1)
		var spin := t * 6.0
		_wheel(pos + Vector2(-34, 18), 16, spin, glow, paint)
		_wheel(pos + Vector2(36, 18), 16, spin, glow, paint)
		draw_colored_polygon(PackedVector2Array([
			pos + Vector2(-26, 4), pos + Vector2(-16, -12), pos + Vector2(8, -16),
			pos + Vector2(28, -6), pos + Vector2(18, 8), pos + Vector2(-18, 8)
		]), paint)
		draw_circle(pos + Vector2(8, -28), 7.0, Color(0.1, 0.12, 0.18))
		draw_circle(pos + Vector2(10, -29), 2.4, glow)
		draw_line(pos + Vector2(-40, 16), pos + Vector2(-78, 22), Color(glow.r, glow.g, glow.b, 0.45), 4.0)

	func _wheel(c: Vector2, r: float, rot: float, glow: Color, paint: Color) -> void:
		draw_circle(c, r + 3.0, Color(glow.r, glow.g, glow.b, 0.16))
		draw_circle(c, r, Color(0.06, 0.07, 0.1))
		draw_arc(c, r - 1.0, 0.0, TAU, 24, glow, 2.0)
		for i in 6:
			var a := rot + TAU * float(i) / 6.0
			draw_line(c, c + Vector2(cos(a), sin(a)) * (r * 0.7), paint, 1.4)
