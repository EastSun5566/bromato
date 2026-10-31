extends SceneTree

var checks: int = 0
var failures: int = 0
var game

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func fresh() -> void:
	game.start_run()
	game.spawn_cooldown = 10000.0
	game.rng.seed = 5566

func target(at: Vector2) -> Chaser:
	var enemy: Chaser = game.spawn_enemy()
	enemy.position = at
	enemy.speed = 0.0
	return enemy

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	check(game.state == game.State.MENU and game.overlay.visible, "Starts at menu without running the simulation")
	check(InputMap.action_get_events("move_left").size() == 2, "WASD and arrow bindings registered")
	game.primary_button.pressed.emit()
	check(game.state == game.State.PLAYING and not game.overlay.visible, "Start button begins run")
	check(game.player.health == 5 and game.enemies.is_empty(), "Fresh run has five health and no enemies")
	check(is_equal_approx(game.shot_interval, 0.5) and is_equal_approx(game.round_duration, 180.0), "Production timing defaults")
	fresh()
	var start: Vector2 = game.player.position
	game.step(0.1, Vector2.ONE)
	check(is_equal_approx(start.distance_to(game.player.position), 26.0), "Diagonal movement stays at 260 px/s")
	game.player.position = game.ARENA.position + Vector2(20, 20)
	game.step(1.0, Vector2(-1, -1))
	check(game.player.position == game.ARENA.position + Vector2.ONE * Survivor.RADIUS, "Player clamped at upper-left boundary")
	game.step(100.0, Vector2.ONE)
	check(game.player.position == game.ARENA.end - Vector2.ONE * Survivor.RADIUS, "Player clamped at lower-right boundary")
	fresh()
	game.step(1.0, Vector2.ZERO)
	check(game.bullets.is_empty(), "No target means no firing")
	var far: Chaser = target(game.player.position + Vector2(400, 0))
	var near: Chaser = target(game.player.position + Vector2(0, -200))
	check(game.nearest_enemy() == near, "Auto aim selects nearest enemy, independent of spawn order")
	game.step(0.01, Vector2.ZERO)
	check(game.bullets.size() == 1 and game.bullets[0].direction.is_equal_approx(Vector2.UP), "Auto shot aims toward nearest target")
	game.bullets[0].speed = 0.0
	game.step(0.49, Vector2.ZERO)
	check(game.bullets.size() == 1, "No second shot before 0.5 seconds")
	game.step(0.011, Vector2.ZERO)
	check(game.bullets.size() == 2, "Second shot after 0.5 seconds")
	check(is_instance_valid(far), "Non-target remains alive")
	fresh()
	var chaser: Chaser = target(game.player.position + Vector2(200, 0))
	chaser.speed = 88.0
	var old_distance: float = chaser.position.distance_to(game.player.position)
	game.step(0.1, Vector2.ZERO)
	check(is_equal_approx(old_distance - chaser.position.distance_to(game.player.position), 8.8), "Enemy pursues player at configured speed")
	fresh()
	target(game.player.position)
	target(game.player.position)
	game.shot_cooldown = 10000.0
	game.step(0.01, Vector2.ZERO)
	check(game.player.health == 4, "Overlapping enemies cause only one immediate hit")
	game.step(0.74, Vector2.ZERO)
	check(game.player.health == 4, "Contact cannot damage during 0.75-second immunity")
	game.step(0.011, Vector2.ZERO)
	check(game.player.health == 3, "Persistent contact damages again after immunity ends")
	for i in range(3):
		game.step(0.76, Vector2.ZERO)
	check(game.state == game.State.LOST and game.player.health == 0, "Five contact hits lead to defeat")
	var lost_elapsed: float = game.elapsed
	game.step(10.0, Vector2.ONE)
	check(game.elapsed == lost_elapsed and game.player.health == 0, "Defeat freezes simulation")
	game.primary_button.pressed.emit()
	check(game.state == game.State.PLAYING and game.enemies.is_empty() and game.bullets.is_empty(), "Retry clears all combat entities")
	check(game.elapsed == 0.0 and game.kills == 0 and game.player.health == 5 and game.player.invulnerability_left == 0.0, "Retry resets timer, score, health and immunity")
	fresh()
	var pause_enemy: Chaser = target(game.player.position + Vector2(200, 0))
	game._fire(pause_enemy)
	var pause_bullet: Projectile = game.bullets[0]
	var snapshot: Array = [game.elapsed, game.player.position, pause_enemy.position, pause_bullet.position, pause_bullet.age, game.spawn_cooldown, game.shot_cooldown, game.player.invulnerability_left]
	var escape := InputEventAction.new()
	escape.action = "pause_run"
	escape.pressed = true
	game._unhandled_input(escape)
	game.step(5.0, Vector2.ONE)
	check(paused and game.state == game.State.PAUSED and game.overlay.visible, "Escape pauses tree and shows menu")
	check(snapshot == [game.elapsed, game.player.position, pause_enemy.position, pause_bullet.position, pause_bullet.age, game.spawn_cooldown, game.shot_cooldown, game.player.invulnerability_left], "Pause freezes movement, timer, shots, spawns, lifetime and immunity")
	game.primary_button.pressed.emit()
	check(not paused and game.state == game.State.PLAYING and not game.overlay.visible, "Resume button restores gameplay")
	game.step(0.01, Vector2.RIGHT)
	check(game.elapsed > 0.0 and game.player.position != snapshot[1], "Simulation progresses after resume")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.state == game.State.PAUSED, "Losing window focus pauses active run")
	game.secondary_button.pressed.emit()
	check(not paused and game.enemies.is_empty() and game.bullets.is_empty() and game.elapsed == 0.0, "Restart from pause clears state and unpauses")
	fresh()
	game.elapsed = 179.99
	game.step(0.02, Vector2.ZERO)
	check(game.state == game.State.WON and game.elapsed == 180.0 and game.hud_time.text == "00:00", "Three-minute limit ends in victory with zero countdown")
	game.primary_button.pressed.emit()
	check(game.state == game.State.PLAYING and game.elapsed == 0.0, "Victory can restart")
	fresh()
	game.elapsed = 179.99
	game.player.health = 1
	target(game.player.position)
	game.step(0.02, Vector2.ZERO)
	check(game.state == game.State.LOST, "Lethal contact wins a tie with round expiry")
	fresh()
	var initial: float = game.current_spawn_interval()
	game.elapsed = 29.99
	check(is_equal_approx(game.current_spawn_interval(), initial), "Spawn frequency stable before 30 seconds")
	for tier in range(1, 6):
		game.elapsed = tier * 30.0
		check(game.current_spawn_interval() < initial, "Spawn frequency increases at tier %d" % tier)
		initial = game.current_spawn_interval()
	fresh()
	var edges_ok := true
	for i in range(105):
		var enemy: Chaser = game.spawn_enemy()
		if enemy != null:
			edges_ok = edges_ok and (enemy.position.x == game.ARENA.position.x or enemy.position.x == game.ARENA.end.x or enemy.position.y == game.ARENA.position.y or enemy.position.y == game.ARENA.end.y)
	check(game.enemies.size() == 100 and game.spawn_enemy() == null, "Enemy cap holds at 100")
	check(edges_ok, "Enemies spawn on arena edges")
	fresh()
	var first: Chaser = target(game.player.position + Vector2(100, 0))
	var second: Chaser = target(game.player.position + Vector2(200, 0))
	game._fire(second)
	game.shot_cooldown = 10000.0
	game.step(0.5, Vector2.ZERO)
	check(not is_instance_valid(first) and is_instance_valid(second), "Fast bullet hits first crossed enemy and cannot pierce")
	check(game.kills == 1 and game.bullets.is_empty() and game.enemies.size() == 1, "Hit increments score exactly once and cleans bullet")
	fresh()
	var expiration_target: Chaser = target(game.player.position + Vector2(400, 0))
	game._fire(expiration_target)
	game.shot_cooldown = 10000.0
	game.bullets[0].speed = 0.0
	game.step(1.99, Vector2.ZERO)
	check(game.bullets.size() == 1, "Bullet persists before two-second lifetime")
	game.step(0.02, Vector2.ZERO)
	check(game.bullets.is_empty(), "Bullet expires at two seconds")
	game._fire(expiration_target)
	game.bullets[0].position = game.ARENA.end + Vector2(20, 20)
	game.step(0.01, Vector2.ZERO)
	check(game.bullets.is_empty() and game.kills == 0, "Off-arena bullet is removed without awarding a kill")
	fresh()
	game.player.invulnerability_left = 200.0
	game.spawn_cooldown = 0.5
	for i in range(10801):
		var angle: float = float(i) / 60.0
		game.step(1.0 / 60.0, Vector2(cos(angle), sin(angle)))
	check(game.state == game.State.WON and game.elapsed == 180.0, "Full 10,801-step simulation reaches victory (synthetic immunity)")
	check(game.enemies.size() <= 100 and game.bullets.size() <= 5 and game.kills > 0, "Full simulation exercises spawning, kills and bounded entity cleanup")
	game.free()
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
