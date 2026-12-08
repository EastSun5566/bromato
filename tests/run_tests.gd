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
	# The accelerated simulations run without waiting for the audio mixer.
	game.feedback.set_enabled(false)
	check(game.state == game.State.MENU and game.overlay.visible, "Starts at menu without running the simulation")
	check(InputMap.action_get_events("move_left").size() == 2, "WASD and arrow bindings registered")
	game.primary_button.pressed.emit()
	check(game.state == game.State.PLAYING and not game.overlay.visible, "Start button begins run")
	check(game.player.health == 5 and game.enemies.is_empty(), "Fresh run has five health and no enemies")
	check(is_equal_approx(game.shot_interval, 0.5) and is_equal_approx(game.wave_duration, 60.0) and game.WAVE_COUNT == 3, "Production timing defaults")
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
	game.wave = 3
	game.wave_elapsed = 59.99
	game.elapsed = 179.99
	var final_boss := _spawn_test_anchor(game.player.position + Vector2(70, 0))
	final_boss.hp = 1
	game.arc_equipped = true
	game.step(0.02, Vector2.ZERO)
	check(game.state == game.State.WON and game.elapsed == 180.0 and game.hud_time.text == "00:00", "A boss kill in the final step wins at zero countdown")
	game.primary_button.pressed.emit()
	check(game.state == game.State.PLAYING and game.elapsed == 0.0, "Victory can restart")
	fresh()
	game.wave = 3
	game.wave_elapsed = 59.99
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
	check(game.kills == 1 and game.coins == 1 and game.bullets.is_empty() and game.enemies.size() == 1, "Hit increments score and coins exactly once and cleans bullet")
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
	_test_full_run(false)
	_test_full_run(true)
	_test_progression()
	_test_shop()
	_test_arc_ring()
	_test_dasher_schedule()
	_test_dasher_combat()
	_test_anchor_arrival()
	_test_anchor_combat()
	_test_anchor_pulse()
	await _test_combat_feedback()
	game.free()
	# Let the audio server release stopped playback before shutting down.
	await create_timer(0.2).timeout
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func grant(id: String) -> void:
	# Fixture for testing each effect independent of random offer composition.
	game.progression.offers.assign([id])
	game.state = game.State.LEVEL_UP
	paused = true
	game.choose_upgrade(0)

func _test_progression() -> void:
	var model := RunProgression.new()
	var random := RandomNumberGenerator.new()
	random.seed = 42
	model.add_xp(4)
	check(not model.begin_level_up(random), "Four XP cannot meet first threshold")
	model.add_xp(9)
	check(model.begin_level_up(random) and model.level == 2 and model.xp == 8 and model.required_xp() == 8, "First threshold consumes five XP and retains overflow")
	check(model.offers.size() == 3 and model.offers[0] != model.offers[1] and model.offers[1] != model.offers[2] and model.offers[0] != model.offers[2], "Three offers are distinct")
	check(not model.begin_level_up(random) and not model.choose("unknown"), "Pending choice blocks another level and rejects invalid ID")
	check(model.choose(model.offers[0]) and model.begin_level_up(random) and model.level == 3 and model.xp == 0 and model.required_xp() == 11, "Second threshold consumes eight XP without losing overflow")
	for id: String in RunProgression.UPGRADES:
		model.stacks[id] = RunProgression.UPGRADES[id].limit
	model.stacks["magnet"] = 4
	model.offers.clear()
	model.add_xp(100)
	check(model.begin_level_up(random) and model.offers == ["magnet"], "Only eligible option remains when others are capped")
	check(model.choose("magnet") and model.is_maxed() and not model.begin_level_up(random), "All capped abilities stop level prompts")
	check(not model.choose("magnet") and model.count("magnet") == 5, "Capped ability cannot be selected again")
	var xp_before := model.xp
	model.add_xp(100)
	check(model.xp == xp_before, "MAX progression ignores new XP")
	fresh()
	var outside: ExperienceGem = game.drop_experience(game.player.position + Vector2(81, 0))
	game.step(0.05, Vector2.ZERO)
	check(not outside.attracted and outside.position.distance_to(game.player.position) == 81.0, "Gem outside base 80px radius stays still")
	outside.position = game.player.position + Vector2(80, 0)
	game.step(0.05, Vector2.ZERO)
	check(outside.attracted and is_equal_approx(outside.position.distance_to(game.player.position), 56.0), "Gem at radius attracts at 480px/s")
	game.player.position -= Vector2(100, 0)
	game.step(0.05, Vector2.ZERO)
	check(is_equal_approx(outside.position.distance_to(game.player.position), 132.0), "Attracted gem keeps tracking after player leaves radius")
	game.step(1.0, Vector2.ZERO)
	check(game.gems.is_empty() and game.progression.xp == 1, "Collected gem disappears and awards XP once")
	game.step(1.0, Vector2.ZERO)
	check(game.progression.xp == 1, "Collected gem cannot award XP again")
	fresh()
	for i in range(256):
		game.drop_experience(Vector2(50 + i * 3, 120))
	var nearest: ExperienceGem = game.gems[120]
	var merged: ExperienceGem = game.drop_experience(nearest.position + Vector2(0, 1), 7)
	var total := 0
	for gem: ExperienceGem in game.gems:
		total += gem.value
	check(game.gems.size() == 256 and merged == nearest and nearest.value == 8 and total == 263, "Drop cap merges into nearest gem preserving all XP")
	fresh()
	game.drop_experience(game.player.position, 13)
	game.step(0.01, Vector2.ZERO)
	check(game.state == game.State.LEVEL_UP and paused and game.upgrade_overlay.visible and not game.overlay.visible, "Collected XP opens separate level-up overlay")
	check(game.progression.level == 2 and game.progression.xp == 8 and game.upgrade_buttons[0].has_focus(), "Level-up retains overflow and focuses first card")
	var frozen_gem: ExperienceGem = game.drop_experience(game.player.position + Vector2(50, 0))
	var enemy: Chaser = target(game.player.position + Vector2(200, 0))
	game._fire(enemy)
	var bullet: Projectile = game.bullets[0]
	var snapshot: Array = [game.elapsed, game.player.position, enemy.position, bullet.position, bullet.age, frozen_gem.position, game.shot_cooldown, game.spawn_cooldown, game.player.invulnerability_left]
	var escape := InputEventAction.new()
	escape.action = "pause_run"
	escape.pressed = true
	game._unhandled_input(escape)
	game.step(3.0, Vector2.ONE)
	check(game.state == game.State.LEVEL_UP and paused, "Escape cannot dismiss upgrade selection")
	check(snapshot == [game.elapsed, game.player.position, enemy.position, bullet.position, bullet.age, frozen_gem.position, game.shot_cooldown, game.spawn_cooldown, game.player.invulnerability_left], "Level-up freezes combat, drops, cooldowns and invulnerability")
	game.choose_upgrade(-1)
	game.choose_upgrade(3)
	check(game.progression.level == 2 and game.progression.stacks.is_empty(), "Invalid card indices do not apply an upgrade")
	game.upgrade_buttons[0].pressed.emit()
	check(game.state == game.State.LEVEL_UP and paused and game.progression.level == 3 and game.progression.xp == 0, "Overflow opens next selection without resuming battle")
	game.upgrade_buttons[0].pressed.emit()
	check(game.state == game.State.PLAYING and not paused and not game.upgrade_overlay.visible, "Last selection resumes battle")
	fresh()
	game.drop_experience(game.player.position)
	game.toggle_pause()
	game.step(1.0, Vector2.ZERO)
	check(game.gems.size() == 1 and game.progression.xp == 0, "Ordinary pause also blocks XP pickup")
	fresh()
	game.shot_cooldown = 0.5
	grant("rapid_fire")
	check(is_equal_approx(game.progression.firing_interval(game.shot_interval), 0.425) and is_equal_approx(game.shot_cooldown, 0.425) and game.bullets.is_empty(), "Rapid Fire clamps cooldown without an extra shot")
	for i in range(5):
		grant("rapid_fire")
	check(is_equal_approx(game.progression.firing_interval(game.shot_interval), 0.5 * pow(0.85, 6)), "Rapid Fire stacks multiplicatively")
	fresh()
	grant("fleet_feet")
	check(is_equal_approx(game.player.speed, 286.0), "Fleet Feet adds ten percent of base speed")
	grant("fleet_feet")
	check(is_equal_approx(game.player.speed, 312.0), "Fleet Feet adds base percentage rather than compounding")
	fresh()
	game.player.health = 2
	grant("vitality")
	check(game.player.max_health == 6 and game.player.health == 3, "Vitality adds one maximum health and heals exactly one")
	fresh()
	grant("vitality")
	check(game.player.health == 6 and game.player.max_health == 6, "Vitality also heals at previous full health")
	fresh()
	var magnet_gem: ExperienceGem = game.drop_experience(game.player.position + Vector2(100, 0))
	grant("magnet")
	game.step(0.01, Vector2.ZERO)
	check(game.progression.pickup_radius() == 110.0 and magnet_gem.attracted, "Magnet extends real pickup range by 30px")
	fresh()
	enemy = target(game.player.position + Vector2(300, 0))
	grant("split_shot")
	game._fire(enemy)
	check(game.bullets.size() == 2 and is_equal_approx(rad_to_deg(game.bullets[0].direction.angle()), -8.0) and is_equal_approx(rad_to_deg(game.bullets[1].direction.angle()), 8.0), "Split Shot creates symmetric +/-8 degree double shot")
	game._clear_entities()
	enemy = target(game.player.position + Vector2(300, 0))
	grant("split_shot")
	game._fire(enemy)
	check(game.bullets.size() == 3 and is_equal_approx(rad_to_deg(game.bullets[0].direction.angle()), -12.0) and is_zero_approx(game.bullets[1].direction.angle()) and is_equal_approx(rad_to_deg(game.bullets[2].direction.angle()), 12.0), "Second Split Shot creates -12/0/+12 degree triple shot")
	game._clear_entities()
	var origin: Vector2 = game.player.position
	for angle in [-12.0, 0.0, 12.0]:
		target(origin + Vector2.RIGHT.rotated(deg_to_rad(angle)) * 200)
	game._fire(game.enemies[1])
	game.shot_cooldown = 10.0
	game.step(0.4, Vector2.ZERO)
	check(game.kills == 3 and game.coins == 3 and game.enemies.is_empty() and game.bullets.is_empty() and game.gems.size() == 3, "Each triple-shot projectile independently kills and drops one XP")
	for id in ["rapid_fire", "fleet_feet", "vitality", "magnet"]:
		grant(id)
	game.start_run()
	check(game.progression.level == 1 and game.progression.xp == 0 and game.progression.stacks.is_empty() and game.progression.offers.is_empty(), "Restart resets all progression and pending choices")
	check(game.gems.is_empty() and game.bullets.is_empty() and game.enemies.is_empty() and game.player.speed == 260.0 and game.player.max_health == 5 and game.player.health == 5 and game.progression.pickup_radius() == 80 and game.progression.projectile_count() == 1 and game.shot_cooldown == 0.5 and not paused, "Restart restores all baseline stats, clears entities and unpauses")
	fresh()
	game.player.health = 1
	target(game.player.position)
	game.drop_experience(game.player.position, 13)
	game.wave = 3
	game.wave_elapsed = 59.99
	game.elapsed = 179.99
	game.step(0.02, Vector2.ZERO)
	check(game.state == game.State.LOST and game.progression.level == 1 and game.progression.xp == 0, "Death takes priority over victory and level-up")
	fresh()
	game.drop_experience(game.player.position, 13)
	game.wave = 3
	game.wave_elapsed = 59.99
	game.elapsed = 179.99
	game.step(0.02, Vector2.ZERO)
	check(game.state == game.State.LOST and game.overlay_title.text == "TIME UP" and game.progression.level == 1 and game.progression.xp == 0, "Timeout takes priority over XP collection and level-up")
	fresh()
	for id: String in RunProgression.UPGRADES:
		game.progression.stacks[id] = RunProgression.UPGRADES[id].limit
	game.drop_experience(game.player.position, 100)
	game.step(0.01, Vector2.ZERO)
	check(game.state == game.State.PLAYING and game.gems.is_empty() and game.hud_xp.text.ends_with("MAX"), "All-max HUD stays playable and collects gems without prompts")

func finish_current_wave() -> void:
	game.wave_elapsed = game.wave_duration - 0.01
	game.step(0.02, Vector2.ZERO)

func _test_full_run(buy_ring: bool) -> void:
	fresh()
	game.player.invulnerability_left = 200.0
	game.spawn_cooldown = 0.5
	var bounded := true
	var shops := 0
	var spent := 0
	var ring_hits := 0
	for i in range(10801):
		while game.state == game.State.LEVEL_UP:
			game.choose_upgrade(0)
		if game.state == game.State.SHOP:
			shops += 1
			var before: int = game.coins
			game.buy_shop_item(1 if buy_ring and shops == 1 else 2)
			spent += before - game.coins
			game.start_next_wave()
			game.player.invulnerability_left = 200.0
		var angle := float(i) / 60.0
		var movement := Vector2(cos(angle), sin(angle))
		if game.anchor != null:
			var offset: Vector2 = game.anchor.position - game.player.position
			var heading := offset.normalized()
			var desired_range := 78.0 if buy_ring else 170.0
			var approach := clampf((offset.length() - desired_range) / 45.0, -1.0, 1.0)
			movement = (heading * approach + heading.orthogonal() * 0.45).limit_length()
		game.step(1.0 / 60.0, movement)
		if game.arc_flash.visible:
			ring_hits += 1
		bounded = bounded and game.enemies.size() <= 100 and game.gems.size() <= 256 and game.bullets.size() <= 35
	check(game.state == game.State.WON and game.elapsed >= 150.0 and game.elapsed <= 180.0 and game.wave == 3 and game.anchor_spawned and game.anchor == null, "Three-wave simulation defeats The Anchor (synthetic immunity)")
	check(shops == 2 and game.arc_equipped == buy_ring and spent == (20 if buy_ring else 24) and game.coins == game.kills - spent, "Full run buys gear with earned coins at both shops, Arc Ring route: %s" % buy_ring)
	check((ring_hits > 0) == buy_ring, "Arc Ring attacks only on the dual-weapon route")
	check(game.next_dasher_index == 2, "Full run consumes both Dasher slots before the boss")
	check(bounded and game.progression.level >= 3 and game.kills > 0, "Full run keeps entity counts bounded at every step and earns at least two levels")

func _test_shop() -> void:
	fresh()
	game.start_next_wave()
	game.buy_shop_item(0)
	check(game.wave == 1 and game.coins == 0 and game.state == game.State.PLAYING, "Shop actions cannot affect an active wave")
	game.coins = 20
	game.kills = 20
	game.player.health = 2
	var survivor: Chaser = target(Vector2(1000, 500))
	game._fire(survivor)
	game.drop_experience(Vector2(1200, 600), 10)
	game.drop_experience(Vector2(1100, 620), 4)
	finish_current_wave()
	check(game.state == game.State.LEVEL_UP and paused and game.shop_stock.is_empty() and game.hud_time.text == "00:00", "Wave ends on time and processes XP before generating shop stock")
	check(game.enemies.is_empty() and game.bullets.is_empty() and game.gems.is_empty() and game.kills == 20 and game.coins == 20, "Wave cleanup removes entities without kill or coin rewards")
	check(game.progression.level == 2 and game.progression.xp == 9, "Wave-end recovery collects full gem values including merged XP")
	game.choose_upgrade(0)
	check(game.state == game.State.LEVEL_UP and paused and game.progression.level == 3 and game.shop_stock.is_empty(), "Consecutive wave-end level choices complete without exposing shop or combat")
	game.choose_upgrade(0)
	check(game.state == game.State.SHOP and paused and game.shop_overlay.visible and not game.upgrade_overlay.visible and game.progression.xp == 1, "After all XP choices, shop opens with correct overflow")
	check(game.shop_stock.size() == 4 and game.shop_stock[1] == game.ARC_ITEM and game.shop_stock[2] != game.shop_stock[3] and game.shop_buttons[0].has_focus(), "Shop stocks two distinct upgrades and focuses first affordable item")
	var stock: Array = game.shop_stock.duplicate()
	var before_health: int = game.player.health
	var before_coins: int = game.coins
	var choice: String = game.shop_stock[2]
	var before_stack: int = game.progression.count(choice)
	game.buy_shop_item(2)
	check(game.coins == before_coins - 12 and game.progression.count(choice) == before_stack + 1 and game.progression.level == 3 and game.progression.xp == 1, "Purchase charges 12 once and adds a shared stack without XP or level changes")
	check(game.shop_buttons[2].disabled and "SOLD OUT" in game.shop_buttons[2].text and game.shop_stock == stock, "Purchased item stays in place and is marked sold out")
	game.buy_shop_item(2)
	game.buy_shop_item(3)
	game.buy_shop_item(-1)
	check(game.coins == before_coins - 12 and game.progression.count(choice) == before_stack + 1 and game.shop_buttons[3].disabled, "Sold out, unaffordable and invalid purchases do not change state")
	before_health = game.player.health
	game.buy_shop_item(0)
	check(game.coins == 2 and game.player.health == mini(before_health + 2, game.player.max_health), "Repair charges six coins and restores up to two health")
	var escape := InputEventAction.new()
	escape.action = "pause_run"
	escape.pressed = true
	game._unhandled_input(escape)
	game.step(10.0, Vector2.RIGHT)
	check(game.state == game.State.SHOP and paused and game.elapsed == 60.0 and game.wave_elapsed == 60.0, "Escape and elapsed real time cannot leave the shop or advance combat")
	before_health = game.player.health
	game.player.position = Vector2(300, 300)
	game.player.velocity = Vector2.RIGHT
	game.player.invulnerability_left = 0.5
	game.next_wave_button.pressed.emit()
	check(game.state == game.State.PLAYING and not paused and game.wave == 2 and game.wave_elapsed == 0 and game.hud_time.text == "01:00", "Start Next Wave opens wave two with a fresh timer")
	check(game.elapsed == 60.0 and game.coins == 2 and game.kills == 20 and game.player.health == before_health and game.progression.level == 3 and game.progression.xp == 1 and game.progression.count(choice) == before_stack + 1, "Next wave retains health, banked coins, levels, XP, kills and ability stacks")
	check(game.player.position == game.ARENA.get_center() and game.player.velocity == Vector2.ZERO and game.player.invulnerability_left == 0 and game.spawn_cooldown == 0.5 and game.shot_cooldown == game.progression.firing_interval(game.shot_interval), "Next wave resets transient player state and cooldowns")
	game.step(0.49, Vector2.ZERO)
	check(game.enemies.is_empty(), "Next wave waits 0.5 seconds before first spawn")
	game.step(0.011, Vector2.ZERO)
	check(game.enemies.size() == 1 and is_equal_approx(game.spawn_cooldown, 0.82), "First spawn uses accumulated combat difficulty")
	finish_current_wave()
	check(game.state == game.State.SHOP and game.shop_sold.is_empty(), "Second shop generates fresh stock")
	game.start_next_wave()
	check(game.wave == 3 and game.coins == 2, "Shop can be skipped with money intact")
	finish_current_wave()
	check(game.state == game.State.LOST and game.elapsed == 180.0 and not game.shop_overlay.visible and "Wave 3/3" in game.overlay_description.text, "Third wave timeout goes directly to a result without opening another shop")
	game.primary_button.pressed.emit()
	check(game.wave == 1 and game.coins == 0 and game.shop_stock.is_empty() and game.shop_sold.is_empty() and not game.wave_complete, "Retry clears wave, wallet and shop bookkeeping")
	fresh()
	game.coins = 7
	for id: String in RunProgression.UPGRADES:
		game.progression.stacks[id] = RunProgression.UPGRADES[id].limit
	game.progression.stacks["magnet"] -= 1
	game.player.max_health = game.base_max_health + game.progression.count("vitality")
	game.player.health = game.player.max_health
	game.drop_experience(Vector2(1000, 500), 5)
	finish_current_wave()
	game.choose_upgrade(0)
	check(game.shop_stock == [game.HEAL_ITEM, game.ARC_ITEM] and not game.shop_buttons[2].visible and not game.shop_buttons[3].visible, "Stock is generated after the final eligible upgrade hits its cap")
	check(game.next_wave_button.has_focus() and game.shop_buttons[0].disabled and "FULL HEALTH" in game.shop_buttons[0].text, "Full-health repair is disabled and next wave receives focus")
	game.buy_shop_item(0)
	check(game.coins == 7 and game.shop_sold.is_empty(), "Full-health repair never charges coins")
	fresh()
	game.player.health = 1
	target(game.player.position)
	game.drop_experience(Vector2(1000, 500), 13)
	finish_current_wave()
	check(game.state == game.State.LOST and game.progression.level == 1 and not game.shop_overlay.visible, "Lethal damage on an early wave boundary prevents XP settlement and shopping")

func _test_arc_ring() -> void:
	fresh()
	game.coins = 7
	grant("rapid_fire")
	finish_current_wave()
	game.buy_shop_item(1)
	check(game.coins == 7 and not game.arc_equipped and game.shop_buttons[1].disabled, "Arc Ring cannot be bought with seven coins")
	game.coins = 8
	game.buy_shop_item(1)
	check(game.coins == 0 and game.arc_equipped and game.shop_buttons[1].disabled and "EQUIPPED" in game.shop_buttons[1].text and "Arc Ring" in game.hud_weapons.text, "Eight coins equips Arc Ring and updates the shop and HUD")
	check(is_equal_approx(game.arc_cooldown, 1.25 * 0.85), "Arc Ring uses Rapid Fire stacks already owned at purchase")
	game.coins = 10
	game.buy_shop_item(1)
	check(game.coins == 10, "Duplicate purchase in the same shop takes no coins")
	game.start_next_wave()
	check(game.arc_equipped and is_equal_approx(game.arc_cooldown, 1.25 * 0.85) and is_equal_approx(game.shot_cooldown, 0.5 * 0.85), "Both weapons carry into the next wave with full independent cooldowns")
	finish_current_wave()
	game.buy_shop_item(1)
	check(game.coins == 10 and game.arc_equipped and "EQUIPPED" in game.shop_buttons[1].text, "Second shop cannot sell another ring")
	game.start_run()
	check(not game.arc_equipped and game.arc_cooldown == 0.0 and not game.arc_flash.visible and game.hud_weapons.text == "Pulse Blaster", "Replay restores the starting weapon and clears the ring")

	fresh()
	game.arc_equipped = true
	game.arc_cooldown = 0.2
	game.shot_cooldown = 2.0
	var center: Vector2 = game.player.position
	var out_of_range := target(center + Vector2(97, 0))
	game.step(0.3, Vector2.ZERO)
	check(game.arc_cooldown == 0.0 and not game.arc_flash.visible and game.kills == 0, "No target within 96 pixels keeps Arc Ring ready without flashing")
	var boundary := target(center + Vector2(96, 0))
	var tie_first := target(center + Vector2(0, 60))
	var tie_second := target(center + Vector2(0, -60))
	var nearest := target(center + Vector2(50, 0))
	var tie_last := target(center + Vector2(-60, 0))
	game.step(0.01, Vector2.ZERO)
	check(not is_instance_valid(nearest) and not is_instance_valid(tie_first) and not is_instance_valid(tie_second) and is_instance_valid(tie_last), "Arc hits the nearest three and breaks distance ties by spawn order")
	check(is_instance_valid(out_of_range) and is_instance_valid(boundary) and game.kills == 3 and game.coins == 3 and game.gems.size() == 3, "Arc awards exactly one kill, coin and gem per hit")
	check(game.arc_flash.visible and game.arc_flash.position == center and game.arc_flash_left == 0.2 and is_equal_approx(game.arc_cooldown, 1.25) and game.shot_cooldown > 1.5, "Arc renders a pulse at the hit position without resetting Pulse Blaster")
	game.toggle_pause()
	game.step(0.5, Vector2.RIGHT)
	check(game.arc_flash.visible and game.arc_flash_left == 0.2 and is_equal_approx(game.arc_cooldown, 1.25), "Pause freezes Arc flash and cooldown")
	game.toggle_pause()
	game.step(0.21, Vector2.ZERO)
	check(not game.arc_flash.visible and is_instance_valid(boundary), "Flash expires while the weapon is still cooling down")
	game.step(1.05, Vector2.ZERO)
	check(not is_instance_valid(boundary) and is_instance_valid(out_of_range) and game.kills == 5, "Arc includes exactly 96 pixels and excludes 97 pixels")
	finish_current_wave()
	check(not game.arc_flash.visible and game.arc_flash_left == 0.0, "Wave transition removes Arc flash")

	fresh()
	game.arc_equipped = true
	game.arc_cooldown = 1.25
	game.shot_cooldown = 0.5
	grant("rapid_fire")
	check(is_equal_approx(game.shot_cooldown, 0.425) and is_equal_approx(game.arc_cooldown, 1.0625), "Rapid Fire clamps both remaining cooldowns")
	grant("split_shot")
	check(game.progression.projectile_count() == 2 and is_equal_approx(game.arc_cooldown, 1.0625) and game.ARC_TARGET_LIMIT == 3, "Split Shot leaves Arc Ring targeting and cooldown intact")
	game.arc_cooldown = 0.0
	game.shot_cooldown = 0.0
	var distant := target(game.player.position + Vector2(200, 0))
	game.step(0.01, Vector2.ZERO)
	check(is_instance_valid(distant) and game.bullets.size() == 2 and game.arc_cooldown == 0.0, "Pulse fires its split volley independently while Arc waits")

	fresh()
	game.arc_equipped = true
	game.player.health = 1
	var shared_target := target(game.player.position + Vector2(25, 0))
	var contact := target(game.player.position + Vector2(-25, 0))
	game._fire(shared_target)
	game.step(0.02, Vector2.ZERO)
	check(not is_instance_valid(shared_target) and not is_instance_valid(contact) and game.kills == 2 and game.coins == 2, "Bullet resolves first and Arc cannot reward the same enemy twice")
	check(game.player.health == 1 and game.state == game.State.PLAYING, "Arc can save the player before lethal contact")
	target(game.player.position)
	game.step(0.01, Vector2.ZERO)
	check(game.state == game.State.LOST, "An exhausted Arc does not prevent contact damage")

func _dashers_alive() -> int:
	var count := 0
	for enemy in game.enemies:
		if enemy is Dasher:
			count += 1
	return count

func _test_dasher_schedule() -> void:
	fresh()
	game.step(59.0, Vector2.ZERO)
	check(_dashers_alive() == 0 and game.next_dasher_index == 0, "Wave one has no Dasher slots")
	finish_current_wave()
	game.start_next_wave()
	game.spawn_cooldown = 10000.0
	game.shot_cooldown = 10000.0
	for time in [12.0, 30.0, 48.0]:
		var before: int = _dashers_alive()
		game.wave_elapsed = time - 0.02
		game.step(0.01, Vector2.ZERO)
		check(_dashers_alive() == before, "Wave two has no early spawn at %ss" % time)
		game.step(0.011, Vector2.ZERO)
		check(_dashers_alive() == before + 1, "Wave two spawns a Dasher at %ss" % time)
		var enemy: Dasher = game.enemies.back()
		check(enemy.position.x == game.ARENA.position.x or enemy.position.x == game.ARENA.end.x or enemy.position.y == game.ARENA.position.y or enemy.position.y == game.ARENA.end.y, "Dasher spawns on the arena edge")
	finish_current_wave()
	check(game.enemies.is_empty() and game.kills == 0 and game.coins == 0, "Wave cleanup removes Dashers without rewards")
	game.start_next_wave()
	check(game.next_dasher_index == 0, "Wave transition resets the spawn schedule")
	game.spawn_cooldown = 10000.0
	game.shot_cooldown = 10000.0
	for time in [8.0, 20.0]:
		var before: int = _dashers_alive()
		game.wave_elapsed = time - 0.02
		game.step(0.01, Vector2.ZERO)
		check(_dashers_alive() == before, "Wave three has no early spawn at %ss" % time)
		game.step(0.011, Vector2.ZERO)
		check(_dashers_alive() == before + 1, "Wave three spawns a Dasher at %ss" % time)
	fresh()
	game.wave = 2
	for i in range(99):
		target(game.player.position + Vector2(500, 0))
	game.wave_elapsed = 11.99
	game.spawn_cooldown = 0.0
	game.step(0.02, Vector2.ZERO)
	check(game.enemies.size() == 100 and _dashers_alive() == 1, "Dasher takes the final slot before a normal spawn")
	game.wave_elapsed = 29.99
	game.step(0.02, Vector2.ZERO)
	check(game.enemies.size() == 100 and game.next_dasher_index == 2, "Full arena consumes the scheduled spawn without exceeding the cap")
	game._defeat_enemy(game.enemies[0])
	game.step(0.02, Vector2.ZERO)
	check(_dashers_alive() == 1, "Skipped Dasher does not spawn when a slot opens")
	game.start_run()
	check(game.next_dasher_index == 0 and game.enemies.is_empty(), "Retry clears Dashers and their schedule")

func _place_dasher(at: Vector2) -> Dasher:
	var enemy: Dasher = game.spawn_enemy(game.DASHER_SCENE)
	enemy.position = at
	return enemy

func _test_dasher_combat() -> void:
	fresh()
	game.shot_cooldown = 10000.0
	var center: Vector2 = game.player.position
	var enemy := _place_dasher(center - Vector2(241, 0))
	game.step(0.1, Vector2.ZERO)
	check(enemy.phase == Dasher.Phase.CHASE and is_equal_approx(enemy.position.distance_to(center), 230.0), "Dasher approaches at 110 px/s before the trigger")
	game.step(0.01, Vector2.ZERO)
	var start := enemy.position
	var aim := enemy.dash_end
	check(enemy.phase == Dasher.Phase.WINDUP and enemy.locked_direction == Vector2.RIGHT and is_equal_approx(enemy.phase_left, 0.65), "At 230px Dasher locks a straight path and starts a full 0.65s warning")
	game.toggle_pause()
	game.step(1.0, Vector2.ZERO)
	check(enemy.phase == Dasher.Phase.WINDUP and is_equal_approx(enemy.phase_left, 0.65), "Pause freezes the Dasher warning")
	game.toggle_pause()
	game.step(0.3, Vector2.DOWN)
	check(enemy.position == start and enemy.dash_end == aim and game.player.position.y > center.y, "Moving across the warning does not redirect it")
	game.step(0.35, Vector2.ZERO)
	check(enemy.phase == Dasher.Phase.DASH and enemy.position == start, "Dasher stays still until the warning has elapsed")
	game.step(0.2, Vector2.ZERO)
	check(enemy.phase == Dasher.Phase.DASH and is_equal_approx(enemy.position.distance_to(start), 88.0), "Dasher moves at 440 px/s along the locked path")
	game.step(0.25, Vector2.ZERO)
	check(enemy.position.is_equal_approx(aim) and enemy.phase == Dasher.Phase.RECOVER and game.player.health == 5, "Sidestep avoids the full straight dash")
	game.step(0.89, Vector2.ZERO)
	check(enemy.phase == Dasher.Phase.RECOVER and enemy.position.is_equal_approx(aim), "Dasher is stationary during recovery")
	game.step(0.011, Vector2.ZERO)
	check(enemy.phase == Dasher.Phase.CHASE, "Dasher resumes pursuit after 0.9s recovery")

	fresh()
	game.shot_cooldown = 10000.0
	game.player.position = Vector2(48, 250)
	enemy = _place_dasher(Vector2(85, 250))
	game.step(0.01, Vector2.ZERO)
	check(enemy.dash_end.x == game.ARENA.position.x and enemy.dash_end.y == 250.0, "Warning ends at the first arena wall")
	game.player.position.y += 120.0
	game.step(0.8, Vector2.ZERO)
	check(enemy.phase == Dasher.Phase.RECOVER and enemy.position.x == game.ARENA.position.x, "Wall ends the dash early without crossing the boundary")

	for attack in ["none", "pulse", "arc"]:
		fresh()
		game.shot_cooldown = 10000.0
		center = game.player.position
		enemy = _place_dasher(center - Vector2(80, 0))
		game.step(0.01, Vector2.ZERO)
		game.step(0.65, Vector2.ZERO)
		if attack == "pulse":
			var bullet: Projectile
			game._fire(enemy)
			bullet = game.bullets.back()
			bullet.position = center + Vector2(100, 0)
			bullet.direction = Vector2.LEFT
		elif attack == "arc":
			game.arc_equipped = true
		game.step(0.32, Vector2.ZERO)
		if attack == "none":
			check(enemy.position.distance_to(center) > 30.0 and game.player.health == 4 and is_equal_approx(game.player.invulnerability_left, 0.75), "Swept dash hits once even when its endpoint has passed the player")
		else:
			var awarded_xp: int = game.progression.xp
			for gem in game.gems:
				awarded_xp += gem.value
			check(not is_instance_valid(enemy) and game.kills == 1 and game.coins == 1 and awarded_xp == 1 and game.player.health == 5, "%s defeats Dasher in one hit before contact and rewards exactly once" % attack)

func _spawn_test_anchor(at: Vector2) -> Anchor:
	game.wave = 3
	game.wave_elapsed = maxf(game.wave_elapsed, 30.0)
	game._spawn_due_anchor()
	var boss: Anchor = game.anchor
	boss.position = at
	boss.speed = 0.0
	return boss

func _test_anchor_arrival() -> void:
	fresh()
	game.wave = 2
	game.wave_elapsed = 29.99
	game.step(0.01, Vector2.ZERO)
	check(not game.anchor_spawned, "Anchor does not appear in wave two")
	fresh()
	game.wave = 3
	game.wave_elapsed = 29.98
	game.player.position = Vector2(300, 220)
	game.shot_cooldown = 10000.0
	game.next_dasher_index = 2
	var earliest_dasher := _place_dasher(Vector2(1200, 500))
	earliest_dasher.speed = 0.0
	var earliest_chaser := target(Vector2(1200, 500))
	for i in range(98):
		target(Vector2(1200, 500))
	game.step(0.01, Vector2.ZERO)
	check(not game.anchor_spawned and game.enemies.size() == 100 and not game.hud_anchor.visible, "No early Anchor or HUD")
	game.step(0.01, Vector2.ZERO)
	var boss: Anchor = game.anchor
	check(boss != null and boss.hp == 18 and boss.speed == 80.0 and boss.hit_radius() == 28.0 and boss.position == Vector2(1220, 398), "At 30 seconds Anchor spawns 28px inside the farthest edge midpoint")
	check(game.enemies.size() == 100 and is_instance_valid(earliest_dasher) and not is_instance_valid(earliest_chaser) and game.kills == 0 and game.coins == 0 and game.gems.is_empty(), "Full arena makes room by removing the oldest ordinary enemy without rewards")
	check(game.hud_anchor.visible and game.hud_anchor.text == "THE ANCHOR  18 / 18" and is_equal_approx(game.spawn_cooldown, 1.4), "Boss HUD appears and ordinary spawn timer resets")
	game._defeat_enemy(game.enemies[1])
	game.step(1.39, Vector2.ZERO)
	check(game.anchor == boss and game.enemies.size() == 99, "Boss spawns once and adds wait 1.4 seconds")
	game.step(0.011, Vector2.ZERO)
	check(game.enemies.size() == 100 and not game.enemies.back() is Dasher and is_equal_approx(game.current_spawn_interval(), 1.4), "Boss phase restores one ordinary spawn at the slower interval")
	game.wave_elapsed = 55.99
	game.step(0.02, Vector2.ZERO)
	check(_dashers_alive() == 1 and game.next_dasher_index == 2, "Late Dasher spawns are disabled and existing Dashers remain")
	fresh()
	game.enemy_limit = 2
	var oldest := _place_dasher(Vector2(100, 500))
	var newer := _place_dasher(Vector2(100, 520))
	game.wave = 3
	game.wave_elapsed = 29.99
	game.next_dasher_index = 2
	game.step(0.02, Vector2.ZERO)
	check(game.enemies.size() == 2 and not is_instance_valid(oldest) and is_instance_valid(newer) and game.anchor != null and game.kills == 0, "When only Dashers fill the arena, the oldest Dasher makes room")
	game.enemy_limit = 100

func _test_anchor_combat() -> void:
	fresh()
	var center: Vector2 = game.player.position
	var boss := _spawn_test_anchor(center + Vector2(360, 0))
	var closer := target(center + Vector2(60, 0))
	check(game._pulse_target() == boss, "Pulse prioritizes Anchor at the inclusive 360px boundary")
	boss.position.x += 1
	check(game._pulse_target() == closer, "Pulse targets the nearest enemy when Anchor is outside 360px")
	game._remove_enemy(closer)
	boss.position = center + Vector2(55, 0)
	game._fire(boss)
	var bullet: Projectile = game.bullets[0]
	bullet.position = boss.position + Vector2(30, 0)
	bullet.speed = 0.0
	game.step(0.01, Vector2.ZERO)
	check(boss.hp == 17 and game.kills == 0 and game.anchor_fill.size.x < game.ANCHOR_BAR_WIDTH, "One Pulse projectile clips the wider boss hitbox and updates HP without kill rewards")
	game.arc_equipped = true
	game.step(0.01, Vector2.ZERO)
	check(boss.hp == 16 and game.kills == 0, "One Arc pulse hits the boss only once even with spare target slots")
	game.arc_cooldown = 0.0
	target(center + Vector2(60, 0))
	target(center + Vector2(65, 0))
	var fourth := target(center + Vector2(70, 0))
	game.step(0.01, Vector2.ZERO)
	check(boss.hp == 15 and game.kills == 2 and is_instance_valid(fourth), "Arc chooses three distinct closest foes and damages the boss once")
	var gem_count: int = game.gems.size()
	boss.hp = 1
	boss.warning_left = 0.01
	boss.pulse_center = center
	game.arc_cooldown = 0.0
	game.step(0.01, Vector2.ZERO)
	check(game.state == game.State.WON and game.player.health == 5 and game.kills == 4 and game.coins == 4 and game.gems.size() == gem_count + 2, "Killing the boss cancels a pulse due that step and counts one kill and reward")
	check(not game.hud_anchor.visible, "Boss HUD hides at the result")
	game.primary_button.pressed.emit()
	check(game.state == game.State.PLAYING and game.wave == 1 and not game.anchor_spawned and game.anchor == null and not game.hud_anchor.visible, "Replay resets the boss, HUD and arrival state")

	fresh()
	boss = _spawn_test_anchor(game.player.position + Vector2(70, 0))
	boss.hp = 1
	game.arc_equipped = true
	game.player.health = 1
	game.arc_cooldown = 1.0
	game._fire(boss)
	game.bullets[0].position = boss.position
	target(game.player.position)
	game.step(0.01, Vector2.ZERO)
	check(game.state == game.State.LOST and game.kills == 1, "Lethal contact from another enemy overrides a same-step boss kill")

func _test_anchor_pulse() -> void:
	fresh()
	var center: Vector2 = game.player.position
	var boss := _spawn_test_anchor(center + Vector2(300, 0))
	game.shot_cooldown = 10000.0
	game.spawn_cooldown = 10000.0
	game.step(2.49, Vector2.ZERO)
	check(boss.warning_left == 0.0, "No circle before 2.5 seconds after arrival")
	game.step(0.01, Vector2.ZERO)
	check(boss.pulse_center == center and is_equal_approx(boss.warning_left, 0.9), "First circle locks the player's initial position and gives a 0.9s warning")
	game.toggle_pause()
	game.step(0.5, Vector2.ZERO)
	check(is_equal_approx(boss.warning_left, 0.9), "Pause freezes the pulse warning")
	game.toggle_pause()
	game.progression.add_xp(5)
	game.step(0.1, Vector2.ZERO)
	var remaining: float = boss.warning_left
	game.step(0.5, Vector2.ZERO)
	check(game.state == game.State.LEVEL_UP and boss.warning_left == remaining, "An upgrade menu freezes the same pulse")
	game.choose_upgrade(0)
	game.player.position = center + Vector2(81, 0)
	game.step(0.8, Vector2.ZERO)
	check(game.player.health == game.player.max_health and boss.pulse_center == center and boss.flash_left > 0.0, "At 81px the locked circle bursts with no damage")
	game.step(2.6, Vector2.ZERO)
	check(boss.warning_left > 0.0 and boss.pulse_center == game.player.position, "Next warning starts 3.5 seconds after the first")
	game.player.position = boss.pulse_center + Vector2(0, 80)
	var health_before: int = game.player.health
	game.step(0.9, Vector2.ZERO)
	check(game.player.health == health_before - 1 and is_equal_approx(game.player.invulnerability_left, 0.75), "At 80px the circle deals one damage and starts shared immunity")
	game.step(0.2, Vector2.ZERO)
	check(game.player.health == health_before - 1, "An expired pulse never deals damage twice")
	boss.warning_left = 0.5
	game.wave_elapsed = 59.99
	game.step(0.02, Vector2.ZERO)
	check(game.state == game.State.LOST and game.overlay_title.text == "TIME UP" and boss.warning_left == 0.0 and boss.flash_left == 0.0 and not game.hud_anchor.visible, "Timeout while Anchor lives clears the pulse and shows TIME UP")

func _test_combat_feedback() -> void:
	fresh()
	var effects: CombatFeedback = game.feedback
	var center: Vector2 = game.player.position
	game.shot_cooldown = 10000.0
	target(center)
	game.step(0.01, Vector2.ZERO)
	check(game.player.health == 4 and game.player.hurt_flash_left == 0.18 and game.hud_health.get_theme_color("font_color") == Survivor.HURT_COLOR, "Effective damage starts the player and HUD hurt feedback")
	game.step(0.1, Vector2.ZERO)
	check(is_equal_approx(game.player.hurt_flash_left, 0.08) and game.player.health == 4, "Invulnerability prevents feedback from retriggering")
	game.step(0.081, Vector2.ZERO)
	check(game.player.hurt_flash_left == 0.0 and game.hud_health.get_theme_color("font_color") == Color("77caff"), "Health tint returns to normal while invulnerability remains")
	finish_current_wave()
	game.coins = 6
	game.buy_shop_item(0)
	check(game.player.health == 5 and game.player.hurt_flash_left == 0.0 and effects.pending == CombatFeedback.Cue.NONE, "Shop repair does not trigger damage feedback")

	fresh()
	effects.set_enabled(true)
	var foe := target(center + Vector2(70, 0))
	game._fire(foe)
	game.step(0.1, Vector2.ZERO)
	check(game.kills == 1 and effects.marks.size() == 1 and effects.marks[0].position == center + Vector2(70, 0) and effects.marks[0].time_left == 0.12, "A weapon hit leaves a 120ms mark at the defeated enemy")
	check(is_equal_approx(effects.hit_gap_left, 0.08), "A hit sound starts an 80ms rate limit")
	await process_frame
	effects.stop_audio()
	effects.request_cue(CombatFeedback.Cue.HIT)
	effects.flush_audio()
	check(effects.playing == CombatFeedback.Cue.NONE, "A second hit sound within 80ms is dropped")
	game.toggle_pause()
	game.step(1.0, Vector2.ZERO)
	check(effects.marks.size() == 1 and effects.marks[0].time_left == 0.12 and effects.pending == CombatFeedback.Cue.NONE, "Pause freezes hit marks and stops audio")
	game.toggle_pause()
	game.step(0.121, Vector2.ZERO)
	check(effects.marks.is_empty(), "Resuming allows the hit mark to expire")

	fresh()
	effects.set_enabled(false)
	var dasher := _place_dasher(center - Vector2(180, 0))
	var dasher_warnings: Array[bool] = []
	dasher.warning_started.connect(func() -> void: dasher_warnings.append(true))
	game.step(0.01, Vector2.ZERO)
	game.step(Dasher.WINDUP_TIME / 2.0, Vector2.DOWN)
	check(dasher_warnings.size() == 1 and is_equal_approx(dasher.warning_progress(), 0.5), "Dasher emits one onset and shows half progress midway")
	game.progression.add_xp(5)
	game.step(0.01, Vector2.ZERO)
	var progress_before_upgrade := dasher.warning_progress()
	game.step(1.0, Vector2.ZERO)
	check(game.state == game.State.LEVEL_UP and effects.playing == CombatFeedback.Cue.NONE and dasher.warning_progress() == progress_before_upgrade, "Upgrade menu freezes the warning and stops the cue")
	game.choose_upgrade(0)
	game.step(Dasher.WINDUP_TIME / 2.0, Vector2.ZERO)
	check(dasher.warning_progress() == 0.0 and dasher.phase != Dasher.Phase.WINDUP and dasher_warnings.size() == 1, "Dash removes the warning without replaying its cue")

	fresh()
	var boss := _spawn_test_anchor(center + Vector2(230, 0))
	game.shot_cooldown = 10000.0
	var anchor_warnings: Array[bool] = []
	boss.warning_started.connect(func() -> void: anchor_warnings.append(true))
	game.step(Anchor.FIRST_PULSE, Vector2.ZERO)
	game.step(Anchor.WARNING_TIME / 2.0, Vector2.DOWN)
	check(anchor_warnings.size() == 1 and is_equal_approx(boss.warning_progress(), 0.5) and boss.pulse_center == center, "Anchor warning advances around its original center and only cues once")
	game.finish(false)
	check(boss.warning_progress() == 0.0 and effects.marks.is_empty() and game.player.hurt_flash_left == 0.0 and effects.playing == CombatFeedback.Cue.NONE, "Results clear warning and transient feedback")

	fresh()
	effects.set_enabled(true)
	effects.request_cue(CombatFeedback.Cue.HIT)
	effects.request_cue(CombatFeedback.Cue.DASHER)
	effects.request_cue(CombatFeedback.Cue.HURT)
	check(effects.pending == CombatFeedback.Cue.HURT, "Hurt and warning cues take precedence over weapon hits")
	effects.flush_audio()
	await process_frame
	game.toggle_pause()
	game.sfx_button.pressed.emit()
	check(not effects.enabled and not effects.player.playing and effects.pending == CombatFeedback.Cue.NONE and game.sfx_button.text == "SFX: OFF", "Mute immediately stops playback")
	game.secondary_button.pressed.emit()
	check(not effects.enabled and effects.marks.is_empty() and game.player.hurt_flash_left == 0.0, "Restart retains mute and clears transient effects")
	foe = target(center + Vector2(70, 0))
	game._fire(foe)
	game.step(0.1, Vector2.ZERO)
	check(effects.marks.size() == 1 and not effects.player.playing, "Silent mode preserves visible hit feedback")
	game.toggle_pause()
	game.sfx_button.pressed.emit()
	check(effects.enabled and game.sfx_button.text == "SFX: ON", "SFX can be turned back on during the same session")
