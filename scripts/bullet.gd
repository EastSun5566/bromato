class_name Projectile
extends Area2D

const RADIUS := 5.0
@export var speed: float = 680.0
@export var lifetime: float = 2.0
var direction: Vector2 = Vector2.RIGHT
var age: float = 0.0
var spent: bool = false

# Sweep the full movement segment, so fast bullets cannot skip small enemies.
# Main owns stepping and removal; no deferred physics signals can double-count kills.
func tick(delta: float, enemies: Array[Chaser], arena: Rect2) -> Chaser:
	if spent:
		return null
	var travel_time := minf(delta, maxf(0.0, lifetime - age))
	var next := position + direction * speed * travel_time
	var hit: Chaser = null
	var earliest := INF
	var segment := next - position
	var length_squared := segment.length_squared()
	for enemy in enemies:
		if not enemy.alive:
			continue
		var offset := position - enemy.position
		var radius := RADIUS + enemy.hit_radius()
		var c := offset.length_squared() - radius * radius
		var impact := 0.0
		if c > 0.0:
			if length_squared <= 0.0:
				continue
			var b := offset.dot(segment)
			var discriminant := b * b - length_squared * c
			if discriminant < 0.0:
				continue
			impact = (-b - sqrt(discriminant)) / length_squared
			if impact < 0.0 or impact > 1.0:
				continue
		if impact < earliest:
			earliest = impact
			hit = enemy
	position = next
	age += delta
	spent = hit != null or age >= lifetime or not arena.grow(RADIUS).has_point(position)
	return hit

func _draw() -> void:
	draw_line(-direction * 13.0, Vector2.ZERO, Color("8abfa0"), 3.0, true)
	draw_circle(Vector2.ZERO, RADIUS, Color("e5ffb0"))
