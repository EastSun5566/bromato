class_name ExperienceGem
extends Node2D

const RADIUS := 5.0
@export var attraction_speed: float = 480.0
var value: int = 1
var attracted: bool = false

func tick(delta: float, target: Vector2, pickup_radius: float) -> bool:
	if position.distance_squared_to(target) <= pickup_radius * pickup_radius:
		attracted = true
	if attracted:
		position = position.move_toward(target, attraction_speed * delta)
	return position.distance_squared_to(target) <= pow(Survivor.RADIUS + RADIUS, 2)

func _draw() -> void:
	draw_circle(Vector2.ZERO, 10, Color(0.3, 1.0, 0.6, 0.1))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -6), Vector2(5, 0), Vector2(0, 6), Vector2(-5, 0)]), Color("9cf2bb"))
