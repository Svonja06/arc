class_name TerrainGenerator
extends Node2D

## Rider-style parkour tracks: platforms, ramps, lethal gaps, boost pads, and air crystals.

signal chunk_built(chunk_index: int)

const CHUNK_WIDTH := 960.0
const SAMPLE_DX := 14.0
const PLATFORM_THICKNESS := 54.0
const SPAWN_PAD := 980.0
const KILL_DROP := 340.0

var terrain_seed: int = 1
var profile: String = "parkour"
var amplitude: float = 82.0
var base_y: float = 470.0
var finite_length: float = -1.0
var difficulty_scale: float = 1.0

var _chunks: Dictionary = {}
var _pieces: Array = []
var _piece_cursor: float = 0.0
var pickup_points: Array = []
var boost_pads: Array = []


func configure(config: Dictionary) -> void:
	terrain_seed = int(config.get("seed", 1))
	profile = str(config.get("profile", "parkour"))
	amplitude = float(config.get("amplitude", 82.0))
	base_y = float(config.get("base_y", 470.0))
	finite_length = float(config.get("length", -1.0))
	_reset_layout()


func _reset_layout() -> void:
	_pieces.clear()
	pickup_points.clear()
	boost_pads.clear()
	_piece_cursor = 0.0
	_append_piece({
		"kind": "flat",
		"x0": 0.0,
		"x1": SPAWN_PAD,
		"y0": base_y,
		"y1": base_y,
		"gap": false,
	})
	_piece_cursor = SPAWN_PAD


func height_at(x: float) -> float:
	var sample := sample_at(x)
	if bool(sample.get("gap", false)):
		return base_y + KILL_DROP + 80.0
	return float(sample.get("y", base_y))


func is_gap(x: float) -> bool:
	return bool(sample_at(x).get("gap", false))


func sample_at(x: float) -> Dictionary:
	_ensure_pieces_until(x + 8.0)
	if x < 0.0:
		return {"y": base_y, "gap": false, "boost": false, "slope": 0.0}
	for piece in _pieces:
		if x >= float(piece["x0"]) and x <= float(piece["x1"]) + 0.01:
			if bool(piece.get("gap", false)):
				return {"y": base_y + KILL_DROP + 80.0, "gap": true, "boost": false, "slope": 0.0}
			var span := maxf(float(piece["x1"]) - float(piece["x0"]), 0.001)
			var t := clampf((x - float(piece["x0"])) / span, 0.0, 1.0)
			var y := _piece_height(piece, t)
			var y2 := _piece_height(piece, clampf(t + 0.04, 0.0, 1.0))
			return {
				"y": y,
				"gap": false,
				"boost": bool(piece.get("boost", false)),
				"slope": (y2 - y) / maxf(span * 0.04, 1.0),
			}
	return {"y": base_y, "gap": true, "boost": false, "slope": 0.0}


func slope_at(x: float) -> float:
	return float(sample_at(x).get("slope", 0.0))


func kill_y() -> float:
	return base_y + KILL_DROP


func ensure_range(from_x: float, to_x: float) -> void:
	_ensure_pieces_until(to_x + CHUNK_WIDTH)
	var start_chunk := int(floor(from_x / CHUNK_WIDTH)) - 1
	var end_chunk := int(floor(to_x / CHUNK_WIDTH)) + 2
	if finite_length > 0.0:
		end_chunk = mini(end_chunk, int(ceil(finite_length / CHUNK_WIDTH)) + 1)
	start_chunk = maxi(start_chunk, -1)
	for i in range(start_chunk, end_chunk + 1):
		if not _chunks.has(i):
			_build_chunk(i)
	_cleanup_behind(from_x - CHUNK_WIDTH * 2.0)


func _ensure_pieces_until(x: float) -> void:
	var limit := x
	if finite_length > 0.0:
		limit = minf(limit, finite_length + 240.0)
	var guard := 0
	while _piece_cursor < limit and guard < 400:
		_append_generated_feature(_piece_cursor)
		guard += 1
	if finite_length > 0.0 and _piece_cursor < finite_length + 180.0:
		_append_piece({
			"kind": "flat",
			"x0": _piece_cursor,
			"x1": finite_length + 180.0,
			"y0": _last_surface_y(),
			"y1": _last_surface_y(),
			"gap": false,
		})
		_piece_cursor = finite_length + 180.0


func _append_generated_feature(x: float) -> void:
	var dist_m := x / 10.0
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed * 7919 + int(x) * 104729
	var y := _last_surface_y()
	var difficulty := _difficulty_at(dist_m)
	var roll := rng.randf()
	match profile:
		"gap_run":
			if roll < 0.55:
				_feature_gap_jump(x, y, difficulty, rng)
			else:
				_feature_ramp_drop(x, y, difficulty, rng)
		"flip_chain":
			if roll < 0.62:
				_feature_gap_jump(x, y, difficulty + 0.15, rng)
			elif roll < 0.82:
				_feature_halfpipe(x, y, difficulty, rng)
			else:
				_feature_platform_steps(x, y, difficulty, rng)
		"crystal_air":
			if roll < 0.7:
				_feature_gap_jump(x, y, difficulty, rng, true)
			else:
				_feature_high_arc(x, y, difficulty, rng)
		"speed_boost":
			if roll < 0.4:
				_feature_boost_run(x, y, difficulty, rng)
			elif roll < 0.75:
				_feature_gap_jump(x, y, difficulty + 0.1, rng)
			else:
				_feature_high_arc(x, y, difficulty, rng)
		"clean_parkour":
			if roll < 0.34:
				_feature_platform_steps(x, y, difficulty, rng)
			elif roll < 0.68:
				_feature_gap_jump(x, y, maxf(difficulty - 0.08, 0.2), rng)
			else:
				_feature_ramp_drop(x, y, difficulty, rng)
		_:
			if dist_m < 150.0:
				if roll < 0.5:
					_feature_gap_jump(x, y, 0.22, rng)
				else:
					_feature_ramp_drop(x, y, 0.2, rng)
			elif roll < 0.28:
				_feature_gap_jump(x, y, difficulty, rng)
			elif roll < 0.48:
				_feature_platform_steps(x, y, difficulty, rng)
			elif roll < 0.64:
				_feature_halfpipe(x, y, difficulty, rng)
			elif roll < 0.80:
				_feature_boost_run(x, y, difficulty, rng)
			else:
				_feature_high_arc(x, y, difficulty, rng)


func _difficulty_at(dist_m: float) -> float:
	if profile != "parkour":
		return clampf(0.35 + difficulty_scale * 0.25, 0.25, 1.15)
	if dist_m < 150.0:
		return 0.22
	return clampf(0.34 + (dist_m - 150.0) / 900.0 + (difficulty_scale - 1.0) * 0.2, 0.34, 1.25)


func _feature_gap_jump(x: float, y: float, difficulty: float, rng: RandomNumberGenerator, crystals_high: bool = false) -> void:
	var approach := rng.randf_range(90.0, 150.0)
	var ramp := rng.randf_range(110.0, 160.0)
	var rise := lerpf(52.0, 118.0, difficulty) * (amplitude / 82.0)
	var gap := lerpf(118.0, 250.0, difficulty) + rng.randf_range(-12.0, 18.0)
	var land := rng.randf_range(150.0, 230.0)
	var drop := lerpf(8.0, 46.0, difficulty)
	_append_flat(x, approach, y)
	_append_piece({
		"kind": "ramp",
		"x0": _piece_cursor,
		"x1": _piece_cursor + ramp,
		"y0": y,
		"y1": y - rise,
		"gap": false,
	})
	_piece_cursor += ramp
	var gap_start := _piece_cursor
	_append_piece({
		"kind": "gap",
		"x0": gap_start,
		"x1": gap_start + gap,
		"y0": y - rise,
		"y1": y + drop,
		"gap": true,
	})
	_piece_cursor += gap
	_queue_air_crystal(gap_start + gap * 0.5, y - rise - (78.0 if crystals_high else 54.0), crystals_high)
	_append_piece({
		"kind": "landing",
		"x0": _piece_cursor,
		"x1": _piece_cursor + land,
		"y0": y + drop,
		"y1": y + drop * 0.15,
		"gap": false,
	})
	_piece_cursor += land


func _feature_ramp_drop(x: float, y: float, difficulty: float, rng: RandomNumberGenerator) -> void:
	var run := rng.randf_range(120.0, 180.0)
	var drop_len := rng.randf_range(90.0, 140.0)
	var drop := lerpf(36.0, 92.0, difficulty)
	_append_flat(x, run, y)
	_append_piece({
		"kind": "drop",
		"x0": _piece_cursor,
		"x1": _piece_cursor + drop_len,
		"y0": y,
		"y1": y + drop,
		"gap": false,
	})
	_piece_cursor += drop_len
	_append_flat(_piece_cursor, rng.randf_range(80.0, 130.0), y + drop)


func _feature_platform_steps(x: float, y: float, difficulty: float, rng: RandomNumberGenerator) -> void:
	_append_flat(x, rng.randf_range(70.0, 110.0), y)
	var tiers := 2 if difficulty < 0.7 else 3
	var cursor_y := y
	for i in tiers:
		var step_up := lerpf(34.0, 70.0, difficulty)
		var gap := lerpf(70.0, 130.0, difficulty)
		var plat := rng.randf_range(110.0, 170.0)
		_append_piece({
			"kind": "gap",
			"x0": _piece_cursor,
			"x1": _piece_cursor + gap,
			"y0": cursor_y,
			"y1": cursor_y - step_up,
			"gap": true,
		})
		_queue_air_crystal(_piece_cursor + gap * 0.5, cursor_y - step_up - 48.0, false)
		_piece_cursor += gap
		cursor_y -= step_up
		_append_flat(_piece_cursor, plat, cursor_y)
	var down_gap := lerpf(80.0, 140.0, difficulty)
	_append_piece({
		"kind": "gap",
		"x0": _piece_cursor,
		"x1": _piece_cursor + down_gap,
		"y0": cursor_y,
		"y1": y,
		"gap": true,
	})
	_piece_cursor += down_gap
	_append_flat(_piece_cursor, 140.0, y)


func _feature_halfpipe(x: float, y: float, difficulty: float, rng: RandomNumberGenerator) -> void:
	_append_flat(x, 80.0, y)
	var width := rng.randf_range(180.0, 250.0)
	var depth := lerpf(48.0, 96.0, difficulty)
	_append_piece({
		"kind": "halfpipe",
		"x0": _piece_cursor,
		"x1": _piece_cursor + width,
		"y0": y,
		"y1": y,
		"depth": depth,
		"gap": false,
	})
	_piece_cursor += width
	_append_flat(_piece_cursor, 90.0, y)


func _feature_high_arc(x: float, y: float, difficulty: float, rng: RandomNumberGenerator) -> void:
	_append_flat(x, 70.0, y)
	var width := rng.randf_range(200.0, 280.0)
	var rise := lerpf(70.0, 140.0, difficulty)
	_append_piece({
		"kind": "arc",
		"x0": _piece_cursor,
		"x1": _piece_cursor + width,
		"y0": y,
		"y1": y,
		"rise": rise,
		"gap": false,
	})
	_queue_air_crystal(_piece_cursor + width * 0.5, y - rise - 36.0, true)
	_piece_cursor += width
	var gap := lerpf(90.0, 170.0, difficulty)
	_append_piece({
		"kind": "gap",
		"x0": _piece_cursor,
		"x1": _piece_cursor + gap,
		"y0": y,
		"y1": y + 18.0,
		"gap": true,
	})
	_piece_cursor += gap
	_append_piece({
		"kind": "landing",
		"x0": _piece_cursor,
		"x1": _piece_cursor + 160.0,
		"y0": y + 18.0,
		"y1": y,
		"gap": false,
	})
	_piece_cursor += 160.0


func _feature_boost_run(x: float, y: float, difficulty: float, rng: RandomNumberGenerator) -> void:
	var run := rng.randf_range(160.0, 240.0)
	_append_piece({
		"kind": "flat",
		"x0": x,
		"x1": x + run,
		"y0": y,
		"y1": y,
		"gap": false,
		"boost": true,
	})
	_piece_cursor = x + run
	boost_pads.append({"x0": x + 24.0, "x1": x + run - 24.0, "y": y})
	_feature_gap_jump(_piece_cursor, y, difficulty + 0.12, rng)


func _append_flat(x: float, length: float, y: float) -> void:
	_append_piece({
		"kind": "flat",
		"x0": x,
		"x1": x + length,
		"y0": y,
		"y1": y,
		"gap": false,
	})
	_piece_cursor = x + length


func _append_piece(piece: Dictionary) -> void:
	_pieces.append(piece)
	_piece_cursor = maxf(_piece_cursor, float(piece["x1"]))


func _last_surface_y() -> float:
	for i in range(_pieces.size() - 1, -1, -1):
		if not bool(_pieces[i].get("gap", false)):
			return float(_pieces[i].get("y1", base_y))
	return base_y


func _piece_height(piece: Dictionary, t: float) -> float:
	var kind := str(piece.get("kind", "flat"))
	var y0 := float(piece.get("y0", base_y))
	var y1 := float(piece.get("y1", base_y))
	match kind:
		"ramp", "landing", "drop":
			var s := t * t * (3.0 - 2.0 * t)
			return lerpf(y0, y1, s)
		"halfpipe":
			var depth := float(piece.get("depth", 60.0))
			return y0 + sin(t * PI) * depth
		"arc":
			var rise := float(piece.get("rise", 80.0))
			return y0 - sin(t * PI) * rise
		_:
			return lerpf(y0, y1, t)


func _queue_air_crystal(x: float, y: float, big: bool) -> void:
	pickup_points.append({
		"kind": "arc_big" if big else "arc",
		"position": Vector2(x, y),
		"air": true,
	})


func _build_chunk(index: int) -> void:
	var start_x := float(index) * CHUNK_WIDTH
	var end_x := start_x + CHUNK_WIDTH
	if finite_length > 0.0:
		end_x = minf(end_x, finite_length + 80.0)
	_ensure_pieces_until(end_x + 40.0)
	var body := StaticBody2D.new()
	body.name = "Chunk_%d" % index
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)

	for piece in _pieces:
		var x0 := float(piece["x0"])
		var x1 := float(piece["x1"])
		if x1 < start_x or x0 > end_x:
			continue
		if bool(piece.get("gap", false)):
			continue
		_build_platform(body, piece, start_x, end_x)

	_spawn_pickups_for_chunk(index, start_x, end_x, body)
	_spawn_boosts_for_chunk(start_x, end_x, body)
	_chunks[index] = body
	chunk_built.emit(index)


func _build_platform(parent: Node, piece: Dictionary, clip_x0: float, clip_x1: float) -> void:
	var x0 := maxf(float(piece["x0"]), clip_x0)
	var x1 := minf(float(piece["x1"]), clip_x1)
	if x1 - x0 < 8.0:
		return
	var surface: PackedVector2Array = PackedVector2Array()
	var x := x0
	while x <= x1 + 0.1:
		surface.append(Vector2(x, height_at(x)))
		x += SAMPLE_DX
	if surface.size() < 2:
		surface.append(Vector2(x0, height_at(x0)))
		surface.append(Vector2(x1, height_at(x1)))

	var poly_points: PackedVector2Array = surface.duplicate()
	for i in range(surface.size() - 1, -1, -1):
		poly_points.append(Vector2(surface[i].x, surface[i].y + PLATFORM_THICKNESS))

	var collision := CollisionPolygon2D.new()
	collision.polygon = poly_points
	parent.add_child(collision)

	var fill := Polygon2D.new()
	fill.polygon = poly_points
	fill.color = Color(0.035, 0.05, 0.09, 1.0)
	parent.add_child(fill)

	var glow := Line2D.new()
	glow.width = 12.0
	glow.default_color = Color(0.23, 0.94, 1.0, 0.20)
	glow.points = surface
	glow.joint_mode = Line2D.LINE_JOINT_ROUND
	glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
	glow.end_cap_mode = Line2D.LINE_CAP_ROUND
	parent.add_child(glow)

	var line := Line2D.new()
	line.width = 3.2
	line.default_color = Color(0.42, 0.97, 1.0, 0.98)
	line.points = surface
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	parent.add_child(line)

	if bool(piece.get("boost", false)):
		var chevrons := BoostVisual.new()
		chevrons.points = surface
		parent.add_child(chevrons)


func _spawn_pickups_for_chunk(index: int, start_x: float, end_x: float, parent: Node) -> void:
	for point in pickup_points:
		var pos: Vector2 = point["position"]
		if pos.x < start_x or pos.x >= end_x:
			continue
		if point.get("spawned", false):
			continue
		point["spawned"] = true
		parent.add_child(_make_pickup(str(point.get("kind", "arc")), pos))

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed * 1009 + index * 9176
	var x := start_x + 180.0
	while x < end_x - 40.0:
		if x < SPAWN_PAD + 40.0 or is_gap(x):
			x += 90.0
			continue
		if rng.randf() > 0.55:
			var kind := "arc_big" if rng.randf() > 0.78 else "arc"
			var pos := Vector2(x, height_at(x) - 46.0 - rng.randf() * 16.0)
			parent.add_child(_make_pickup(kind, pos))
			pickup_points.append({"kind": kind, "position": pos})
		x += rng.randf_range(150.0, 240.0)


func _spawn_boosts_for_chunk(start_x: float, end_x: float, parent: Node) -> void:
	for pad in boost_pads:
		var x0 := float(pad.get("x0", 0.0))
		if x0 < start_x or x0 >= end_x:
			continue
		if pad.get("spawned", false):
			continue
		pad["spawned"] = true
		var area := Area2D.new()
		area.position = Vector2((float(pad["x0"]) + float(pad["x1"])) * 0.5, float(pad["y"]) - 10.0)
		area.collision_layer = 8
		area.collision_mask = 2 | 4
		area.monitoring = true
		area.set_meta("kind", "boost")
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(maxf(float(pad["x1"]) - float(pad["x0"]), 40.0), 28.0)
		shape.shape = rect
		area.add_child(shape)
		parent.add_child(area)


func _make_pickup(kind: String, pos: Vector2) -> Area2D:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 8
	area.collision_mask = 2 | 4
	area.monitoring = true
	area.monitorable = true
	area.set_meta("kind", kind)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0 if kind != "arc_big" else 18.0
	shape.shape = circle
	area.add_child(shape)
	var vis := PickupVisual.new()
	vis.kind = kind
	area.add_child(vis)
	return area


func _cleanup_behind(min_x: float) -> void:
	if finite_length > 0.0:
		return
	var remove: Array = []
	for index in _chunks.keys():
		var end_x := float(int(index) + 1) * CHUNK_WIDTH
		if end_x < min_x:
			remove.append(index)
	for index in remove:
		var node: Node = _chunks[index]
		node.queue_free()
		_chunks.erase(index)


class PickupVisual:
	extends Node2D
	var kind: String = "arc"
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var bob := sin(_t * 3.4) * 5.0
		var radius := 9.0 if kind == "arc" else 12.0
		var col := Color(0.24, 0.94, 1.0, 0.95) if kind == "arc" else Color(1.0, 0.42, 0.92, 0.96)
		draw_circle(Vector2(0, bob), radius + 10.0, Color(col.r, col.g, col.b, 0.16))
		draw_circle(Vector2(0, bob), radius, col)
		draw_circle(Vector2(-2, -2 + bob), radius * 0.35, Color(1, 1, 1, 0.75))


class BoostVisual:
	extends Node2D
	var points: PackedVector2Array = PackedVector2Array()
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if points.size() < 2:
			return
		var pulse := 0.45 + 0.35 * sin(_t * 8.0)
		for i in range(0, points.size() - 1, 2):
			var p: Vector2 = points[i]
			var col := Color(1.0, 0.35, 0.92, pulse)
			draw_line(p + Vector2(-8, -10), p + Vector2(0, -18), col, 2.4)
			draw_line(p + Vector2(0, -18), p + Vector2(8, -10), col, 2.4)
