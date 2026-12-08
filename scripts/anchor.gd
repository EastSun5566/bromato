class_name Anchor
extends Chaser

signal warning_started

const BODY_RADIUS := 28.0
const MAX_HP := 18
const PULSE_RADIUS := 80.0
const FIRST_PULSE := 2.5
const PULSE_INTERVAL := 3.5
const WARNING_TIME := 0.9
const FLASH_TIME := 0.18
const PURPLE := Color("ca92ff")

var hp := MAX_HP
var pulse_cooldown := FIRST_PULSE
var pulse_center := Vector2.ZERO
var warning_left := 0.0
var flash_left := 0.0
var pulse_ready := false

func tick(delta: float, target: Vector2, arena: Rect2) -> void:
	super.tick(delta, target, arena)
	var margin := Vector2.ONE * BODY_RADIUS
	position = position.clamp(arena.position + margin, arena.end - margin)
	flash_left = maxf(0.0, flash_left - delta)
	var warning_delta := delta
	pulse_cooldown -= delta
	if pulse_cooldown <= 0.0000001:
		warning_delta = maxf(0.0, -pulse_cooldown)
		pulse_cooldown += PULSE_INTERVAL
		pulse_center = target
		warning_left = WARNING_TIME
		warning_started.emit()
	if warning_left > 0.0:
		warning_left = maxf(0.0, warning_left - warning_delta)
		if warning_left <= 0.0000001:
			warning_left = 0.0
			flash_left = FLASH_TIME
			pulse_ready = true
	queue_redraw()

func hit_radius() -> float:
	return BODY_RADIUS

func take_weapon_hit() -> bool:
	hp -= 1
	return hp <= 0

func resolve_pulse(at: Vector2) -> bool:
	if not pulse_ready:
		return false
	pulse_ready = false
	return pulse_center.distance_squared_to(at) <= PULSE_RADIUS * PULSE_RADIUS

func clear_pulse() -> void:
	warning_left = 0.0
	flash_left = 0.0
	pulse_ready = false
	queue_redraw()

func warning_progress() -> float:
	return clampf(1.0 - warning_left / WARNING_TIME, 0.0, 1.0) if warning_left > 0.0 else 0.0

func _draw() -> void:
	var center := pulse_center - position
	if flash_left > 0.0:
		draw_circle(center, PULSE_RADIUS, Color(0.68, 0.37, 0.96, 0.65))
	if warning_left > 0.0 or flash_left > 0.0:
		draw_arc(center, PULSE_RADIUS, 0, TAU, 64, PURPLE, 3.0, true)
	if warning_left > 0.0:
		var start := -PI / 2.0
		var end := start + TAU * warning_progress()
		var radius := PULSE_RADIUS - 9.0
		if end > start:
			draw_arc(center, radius, start, end, 48, Color("f5dbff"), 5.0, true)
		draw_circle(center + Vector2.from_angle(end) * radius, 4.0, Color("f5dbff"), true, -1.0, true)
	var body := Rect2(-24.0, -24.0, 48.0, 48.0)
	draw_rect(body, Color("7643aa"))
	draw_rect(body, PURPLE, false, 3.0)
	draw_circle(Vector2.ZERO, 8.0, Color("ebc9ff"))
