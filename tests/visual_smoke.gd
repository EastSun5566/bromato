extends SceneTree

var game

func _initialize() -> void:
	_run.call_deferred()

func capture(filename: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("BROMATO_CAPTURE_DIR")
	if folder.is_empty():
		folder = "res://builds/screenshots"
	DirAccess.make_dir_recursive_absolute(folder)
	var error := root.get_texture().get_image().save_png(folder.path_join(filename))
	if error != OK:
		push_error("Screenshot failed: " + error_string(error))
		quit(1)

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await capture("menu.png")
	game.start_run()
	game.rng.seed = 5566
	for i in range(1500):
		while game.state == game.State.LEVEL_UP:
			game.choose_upgrade(0)
		var angle: float = float(i) / 140.0
		game.step(1.0 / 60.0, Vector2(cos(angle), sin(angle)))
	while game.state == game.State.LEVEL_UP:
		game.choose_upgrade(0)
	await capture("gameplay.png")
	game.drop_experience(game.player.position, game.progression.required_xp())
	game.step(0.01, Vector2.ZERO)
	assert(game.state == game.State.LEVEL_UP)
	await capture("upgrade.png")
	await tap(KEY_RIGHT)
	if not game.upgrade_buttons[1].has_focus():
		push_error("Keyboard right did not focus next upgrade card")
		quit(1)
		return
	var selected: String = game.progression.offers[1]
	var before: int = game.progression.count(selected)
	await tap(KEY_ENTER)
	if game.progression.count(selected) != before + 1 or game.state != game.State.PLAYING:
		push_error("Enter did not select the focused upgrade")
		quit(1)
		return
	print("PASS: rendered upgrade menu supports arrow focus and Enter selection")
	await capture("upgraded-gameplay.png")
	game.toggle_pause()
	await capture("pause.png")
	game.toggle_pause()
	game.coins = 30
	game.player.health = 3
	game.wave_elapsed = game.wave_duration - 0.01
	game.step(0.02, Vector2.ZERO)
	while game.state == game.State.LEVEL_UP:
		game.choose_upgrade(0)
	await capture("shop.png")
	if not game.shop_buttons[0].has_focus():
		push_error("Shop did not focus available repair")
		quit(1)
		return
	await tap(KEY_RIGHT)
	if not game.shop_buttons[1].has_focus():
		push_error("Keyboard right did not focus Arc Ring")
		quit(1)
		return
	await tap(KEY_ENTER)
	if game.coins != 22 or not game.arc_equipped or not game.shop_buttons[1].disabled:
		push_error("Enter did not buy the focused shop item")
		quit(1)
		return
	await capture("shop-after-purchase.png")
	await tap(KEY_LEFT)
	if not game.next_wave_button.has_focus():
		push_error("Keyboard did not navigate to Start Next Wave")
		quit(1)
		return
	await tap(KEY_ENTER)
	if game.state != game.State.PLAYING or game.wave != 2 or game.shop_overlay.visible:
		push_error("Enter did not start the next wave")
		quit(1)
		return
	print("PASS: rendered shop supports keyboard purchase and starting the next wave")
	await capture("wave-two.png")
	game.wave = 3
	game.wave_elapsed = 30.0
	game._spawn_due_anchor()
	game.anchor.position = game.player.position + Vector2(180, 0)
	game.anchor.speed = 0.0
	game.anchor.pulse_cooldown = 0.0
	game.step(0.01, Vector2.ZERO)
	await capture("anchor-warning.png")
	game.anchor.hp = 1
	game._fire(game.anchor)
	game.bullets.back().position = game.anchor.position
	game.wave_elapsed = game.wave_duration - 0.01
	game.step(0.02, Vector2.ZERO)
	await capture("victory.png")
	game.start_run()
	game.player.health = 0
	game.finish(false)
	await capture("defeat.png")
	game.free()
	quit()

func tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await process_frame
