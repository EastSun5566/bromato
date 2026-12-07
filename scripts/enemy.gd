class_name Chaser
extends CharacterBody2D

const RADIUS := 14.0
@export var speed: float = 88.0
var alive: bool = true

func tick(delta: float, target: Vector2, _arena: Rect2) -> void:
	velocity = position.direction_to(target) * speed
	position += velocity * delta

func touches_player(at: Vector2, player_radius: float) -> bool:
	var reach := hit_radius() + player_radius
	return position.distance_squared_to(at) <= reach * reach

func hit_radius() -> float:
	return RADIUS

# Return true when this hit defeats the enemy.
func take_weapon_hit() -> bool:
	return true

func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS + 4.0, Color(1.0, 0.15, 0.25, 0.10))
	draw_circle(Vector2.ZERO, RADIUS, Color("f16879"))
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 24, Color("ffa3a9"), 1.5, true)
	draw_line(Vector2(-5, -3), Vector2(-1, 1), Color("5a1a32"), 2.0)
	draw_line(Vector2(5, -3), Vector2(1, 1), Color("5a1a32"), 2.0)
