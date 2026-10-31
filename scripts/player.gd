class_name Survivor
extends CharacterBody2D

signal health_changed(value: int)

const RADIUS := 16.0
@export var speed: float = 260.0
@export var max_health: int = 5
@export var invulnerability_duration: float = 0.75
var health: int = 5
var invulnerability_left: float = 0.0

func reset(at: Vector2) -> void:
	position = at
	velocity = Vector2.ZERO
	health = max_health
	invulnerability_left = 0.0
	visible = true
	health_changed.emit(health)
	queue_redraw()

func tick(delta: float, direction: Vector2, arena: Rect2) -> void:
	invulnerability_left = maxf(0.0, invulnerability_left - delta)
	velocity = direction.limit_length() * speed
	position += velocity * delta
	position = position.clamp(arena.position + Vector2.ONE * RADIUS,
		arena.end - Vector2.ONE * RADIUS)
	queue_redraw()

func take_hit() -> bool:
	if health <= 0 or invulnerability_left > 0.0:
		return false
	health -= 1
	invulnerability_left = invulnerability_duration
	health_changed.emit(health)
	queue_redraw()
	return true

func _draw() -> void:
	var flashing := invulnerability_left > 0.0 and int(invulnerability_left * 16.0) % 2 == 0
	var tint := Color("d9f5ff") if flashing else Color("55baff")
	draw_circle(Vector2.ZERO, RADIUS + 5.0, Color(0.1, 0.55, 1.0, 0.12))
	draw_circle(Vector2.ZERO, RADIUS, tint)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 32, Color("c5eeff"), 2.0, true)
	draw_circle(Vector2(5, -4), 3.0, Color("142d50"))
