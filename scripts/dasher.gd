class_name Dasher
extends Chaser

signal warning_started

enum Phase { CHASE, WINDUP, DASH, RECOVER }

const TRIGGER_RANGE := 230.0
const WINDUP_TIME := 0.65
const DASH_SPEED := 440.0
const DASH_TIME := 0.45
const RECOVER_TIME := 0.9
const ORANGE := Color("ff9c50")
const DIAMOND := [Vector2(0, -14), Vector2(14, 0), Vector2(0, 14), Vector2(-14, 0)]

var phase := Phase.CHASE
var phase_left := 0.0
var locked_direction := Vector2.RIGHT
var dash_end := Vector2.ZERO
var sweep_from := Vector2.ZERO
var sweep_to := Vector2.ZERO

func tick(delta: float, target: Vector2, arena: Rect2) -> void:
	sweep_from = position
	sweep_to = position
	if phase == Phase.CHASE:
		if position.distance_squared_to(target) > TRIGGER_RANGE * TRIGGER_RANGE:
			super.tick(delta, target, arena)
			return
		_begin_windup(target, arena)
		queue_redraw()
		return

	if phase == Phase.WINDUP:
		var windup_step := minf(delta, phase_left)
		phase_left -= windup_step
		delta -= windup_step
		queue_redraw()
		if phase_left > 0.0000001:
			return
		phase = Phase.DASH
		phase_left = position.distance_to(dash_end) / DASH_SPEED
		queue_redraw()

	if phase == Phase.DASH:
		var dash_step := minf(delta, phase_left)
		position = position.move_toward(dash_end, DASH_SPEED * dash_step)
		velocity = locked_direction * DASH_SPEED
		sweep_to = position
		phase_left -= dash_step
		delta -= dash_step
		if phase_left > 0.0000001:
			return
		phase = Phase.RECOVER
		phase_left = RECOVER_TIME
		velocity = Vector2.ZERO
		queue_redraw()

	if phase == Phase.RECOVER:
		phase_left = maxf(0.0, phase_left - delta)
		if phase_left <= 0.0000001:
			phase = Phase.CHASE
			queue_redraw()

func _begin_windup(target: Vector2, arena: Rect2) -> void:
	velocity = Vector2.ZERO
	if not position.is_equal_approx(target):
		locked_direction = position.direction_to(target)
	# Clip the straight path along the locked heading at the first wall.
	var distance := DASH_SPEED * DASH_TIME
	for axis in range(2):
		var direction := locked_direction[axis]
		if is_zero_approx(direction):
			continue
		var edge := arena.end[axis] if direction > 0.0 else arena.position[axis]
		distance = minf(distance, (edge - position[axis]) / direction)
	dash_end = position + locked_direction * maxf(0.0, distance)
	phase = Phase.WINDUP
	phase_left = WINDUP_TIME
	warning_started.emit()

func warning_progress() -> float:
	return clampf(1.0 - phase_left / WINDUP_TIME, 0.0, 1.0) if phase == Phase.WINDUP else 0.0

func clear_warning() -> void:
	if phase == Phase.WINDUP:
		phase = Phase.RECOVER
		queue_redraw()

func touches_player(at: Vector2, player_radius: float) -> bool:
	if super.touches_player(at, player_radius):
		return true
	if sweep_from == sweep_to:
		return false
	var closest := Geometry2D.get_closest_point_to_segment(at, sweep_from, sweep_to)
	var reach := RADIUS + player_radius
	return closest.distance_squared_to(at) <= reach * reach

func _draw() -> void:
	if phase == Phase.WINDUP:
		var path := dash_end - position
		if not path.is_zero_approx():
			var tip := path - locked_direction * 13.0
			var flank := locked_direction.orthogonal() * 8.0
			draw_line(Vector2.ZERO, path, Color(1.0, 0.48, 0.18, 0.24), 18.0, true)
			draw_line(Vector2.ZERO, path, ORANGE, 3.0, true)
			var front := path * warning_progress()
			if not front.is_zero_approx():
				draw_line(Vector2.ZERO, front, Color("ffe4b5"), 5.0, true)
			draw_circle(front, 4.0, Color("fff1d4"), true, -1.0, true)
			draw_polyline(PackedVector2Array([tip + flank, path, tip - flank]), ORANGE, 3.0, true)
	draw_colored_polygon(PackedVector2Array(DIAMOND), Color("b86542") if phase == Phase.RECOVER else ORANGE)
	draw_polyline(PackedVector2Array([DIAMOND[0], DIAMOND[1], DIAMOND[2], DIAMOND[3], DIAMOND[0]]), Color("ffe4b5"), 1.5, true)
