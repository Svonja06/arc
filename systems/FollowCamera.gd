class_name FollowCamera
extends Camera2D

## Smooth follow camera with speed-based lookahead, zoom, and landing shake.

@export var follow_lerp: float = 7.2
@export var lookahead_factor: float = 0.32
@export var min_zoom: float = 0.62
@export var max_zoom: float = 1.05

var target: Node2D
var _look: Vector2 = Vector2.ZERO
var _shake: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	enabled = true
	position_smoothing_enabled = false
	make_current()
	_rng.randomize()
	_apply_zoom_limits()
	var start := _target_zoom(0.0)
	zoom = Vector2(start, start)


func set_target(node: Node2D) -> void:
	target = node
	if target:
		global_position = target.global_position + Vector2(80, -40)


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	_apply_zoom_limits()
	var speed := 0.0
	var vel := Vector2.ZERO
	if target.has_method("get_follow_velocity"):
		vel = target.get_follow_velocity()
		speed = vel.length()
	elif target is RigidBody2D:
		vel = (target as RigidBody2D).linear_velocity
		speed = vel.length()
	var portrait := _is_portrait()
	var look_x := clampf(vel.x * lookahead_factor * (1.18 if portrait else 1.0), -40.0, 340.0 if portrait else 280.0)
	var lookahead := Vector2(look_x, -42.0 if not portrait else -18.0)
	_look = _look.lerp(lookahead, 1.0 - exp(-follow_lerp * delta))
	var desired := target.global_position + _look
	if _shake > 0.0:
		desired += Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * (_shake * 18.0)
		_shake = maxf(0.0, _shake - delta * 1.8)
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_lerp * delta))
	var z := _target_zoom(speed)
	zoom = zoom.lerp(Vector2(z, z), 1.0 - exp(-3.0 * delta))


func _target_zoom(speed: float) -> float:
	var z := clampf(max_zoom - speed / 1800.0, min_zoom, max_zoom)
	if _is_portrait():
		# Portrait expand makes the view tall and narrow; zoom out so upcoming ramps stay visible.
		z *= 0.74
	return z


func _apply_zoom_limits() -> void:
	if _is_portrait():
		min_zoom = 0.48
		max_zoom = 0.82
	else:
		min_zoom = 0.68
		max_zoom = 1.05


func _is_portrait() -> bool:
	var view := get_viewport_rect().size
	return view.y > view.x * 1.05
