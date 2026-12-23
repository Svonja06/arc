class_name TerrainGenerator
extends Node2D

## Seeded procedural terrain with a glowing contour, collision, and pickup anchors.

signal chunk_built(chunk_index: int)

const CHUNK_WIDTH := 960.0
const SAMPLE_DX := 16.0
const GROUND_DEPTH := 520.0

var terrain_seed: int = 1
var profile: String = "rolling"
var amplitude: float = 52.0
var base_y: float = 460.0
var finite_length: float = -1.0
var difficulty_scale: float = 1.0

var _chunks: Dictionary = {}
var _height_cache: Dictionary = {}
var pickup_points: Array = []


func configure(config: Dictionary) -> void:
	terrain_seed = int(config.get("seed", 1))
	profile = str(config.get("profile", "rolling"))
	amplitude = float(config.get("amplitude", 52.0))
	base_y = float(config.get("base_y", 460.0))
	finite_length = float(config.get("length", -1.0))
	_height_cache.clear()
	pickup_points.clear()


func height_at(x: float) -> float:
	var key := int(round(x))
	if _height_cache.has(key):
		return float(_height_cache[key])
	var y := _compute_height(x)
	_height_cache[key] = y
	return y


func ensure_range(from_x: float, to_x: float) -> void:
	var start_chunk := int(floor(from_x / CHUNK_WIDTH)) - 1
	var end_chunk := int(floor(to_x / CHUNK_WIDTH)) + 2
	if finite_length > 0.0:
		end_chunk = mini(end_chunk, int(ceil(finite_length / CHUNK_WIDTH)) + 1)
	start_chunk = maxi(start_chunk, -1)
	for i in range(start_chunk, end_chunk + 1):
		if not _chunks.has(i):
			_build_chunk(i)
	_cleanup_behind(from_x - CHUNK_WIDTH * 2.0)


func slope_at(x: float) -> float:
	var y1 := height_at(x - 8.0)
	var y2 := height_at(x + 8.0)
	return (y2 - y1) / 16.0


func _compute_height(x: float) -> float:
	if x < 0.0:
		x = 0.0
	if finite_length > 0.0 and x > finite_length:
		x = finite_length
	var n := _hash_noise(x * 0.012)
	var n2 := _hash_noise(x * 0.027 + 19.7)
	var wave := sin(x * 0.010 + float(terrain_seed) * 0.17)
	var wave2 := sin(x * 0.023 + float(terrain_seed) * 0.41)
	var y := base_y
	var amp := amplitude * difficulty_scale
	match profile:
		"ramps":
			y += wave * amp * 0.45 + n * amp * 0.25
			y -= _ramp_pulse(x, 280.0, 90.0) * amp * 1.15
		"valleys":
			y += wave * amp * 0.7 + wave2 * amp * 0.35 + n2 * amp * 0.2
		"jumps":
			y += wave * amp * 0.4 + n * amp * 0.2
			y -= _ramp_pulse(x, 340.0, 70.0) * amp * 1.35
			y += _ramp_pulse(x + 160.0, 340.0, 50.0) * amp * 0.45
		_:
			y += wave * amp * 0.55 + wave2 * amp * 0.28 + n * amp * 0.22
	# Flatten the spawn pad so the vehicle settles cleanly.
	if x < 220.0:
		var t := clampf(x / 220.0, 0.0, 1.0)
		y = lerpf(base_y, y, t * t)
	return y


func _ramp_pulse(x: float, period: float, width: float) -> float:
	var local := fmod(x + float(terrain_seed) * 13.0, period)
	if local < 0.0:
		local += period
	if local > width:
		return 0.0
	var t := local / width
	return sin(t * PI)


func _hash_noise(x: float) -> float:
	var i := int(floor(x))
	var f := x - float(i)
	var a := _hash01(i)
	var b := _hash01(i + 1)
	var u := f * f * (3.0 - 2.0 * f)
	return lerpf(a, b, u) * 2.0 - 1.0


func _hash01(i: int) -> float:
	var n := i * 374761393 + terrain_seed * 668265263
	n = (n << 13) ^ n
	var nn := (n * (n * n * 15731 + 789221) + 1376312589) & 0x7fffffff
	return float(nn) / 2147483647.0


func _build_chunk(index: int) -> void:
	var start_x := float(index) * CHUNK_WIDTH
	var end_x := start_x + CHUNK_WIDTH
	if finite_length > 0.0:
		end_x = minf(end_x, finite_length + 80.0)
	var body := StaticBody2D.new()
	body.name = "Chunk_%d" % index
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)

	var surface: PackedVector2Array = PackedVector2Array()
	var x := start_x
	while x <= end_x + 0.1:
		surface.append(Vector2(x, height_at(x)))
		x += SAMPLE_DX
	if surface.size() < 2:
		surface.append(Vector2(start_x, base_y))
		surface.append(Vector2(end_x, base_y))

	var poly_points: PackedVector2Array = surface.duplicate()
	poly_points.append(Vector2(surface[surface.size() - 1].x, base_y + GROUND_DEPTH))
	poly_points.append(Vector2(surface[0].x, base_y + GROUND_DEPTH))

	var collision := CollisionPolygon2D.new()
	collision.polygon = poly_points
	body.add_child(collision)

	var fill := Polygon2D.new()
	fill.polygon = poly_points
	fill.color = Color(0.05, 0.08, 0.14, 1.0)
	body.add_child(fill)

	var glow := Line2D.new()
	glow.width = 10.0
	glow.default_color = Color(0.23, 0.94, 1.0, 0.18)
	glow.points = surface
	glow.joint_mode = Line2D.LINE_JOINT_ROUND
	glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
	glow.end_cap_mode = Line2D.LINE_CAP_ROUND
	body.add_child(glow)

	var line := Line2D.new()
	line.width = 3.0
	line.default_color = Color(0.35, 0.95, 1.0, 0.95)
	line.points = surface
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	body.add_child(line)

	_spawn_pickups_for_chunk(index, start_x, end_x, body)
	_chunks[index] = body
	chunk_built.emit(index)


func _spawn_pickups_for_chunk(index: int, start_x: float, end_x: float, parent: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed * 1009 + index * 9176
	var x := start_x + 180.0
	while x < end_x - 40.0:
		if x < 260.0:
			x += 140.0
			continue
		var roll := rng.randf()
		var kind := "arc"
		if roll > 0.82:
			kind = "fuel"
		elif roll > 0.70:
			kind = "arc_big"
		var pos := Vector2(x, height_at(x) - 46.0 - rng.randf() * 18.0)
		var pickup := _make_pickup(kind, pos)
		parent.add_child(pickup)
		pickup_points.append({"kind": kind, "position": pos})
		x += rng.randf_range(150.0, 240.0)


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
		var bob := sin(_t * 3.2) * 4.0
		if kind == "fuel":
			var col := Color(1.0, 0.72, 0.22, 0.95)
			draw_circle(Vector2(0, bob), 11.0, Color(col.r, col.g, col.b, 0.18))
			draw_rect(Rect2(-7, -10 + bob, 14, 20), col, true)
			draw_rect(Rect2(-4, -14 + bob, 8, 5), col.lightened(0.2), true)
		else:
			var radius := 9.0 if kind == "arc" else 12.0
			var col := Color(0.24, 0.94, 1.0, 0.95)
			draw_circle(Vector2(0, bob), radius + 8.0, Color(col.r, col.g, col.b, 0.16))
			draw_circle(Vector2(0, bob), radius, col)
			draw_circle(Vector2(-2, -2 + bob), radius * 0.35, Color(1, 1, 1, 0.7))
