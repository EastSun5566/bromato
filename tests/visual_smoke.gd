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
		var angle: float = float(i) / 140.0
		game.step(1.0 / 60.0, Vector2(cos(angle), sin(angle)))
	await capture("gameplay.png")
	game.toggle_pause()
	await capture("pause.png")
	game.toggle_pause()
	game.elapsed = game.round_duration
	game.finish(true)
	await capture("victory.png")
	game.start_run()
	game.player.health = 0
	game.finish(false)
	await capture("defeat.png")
	game.free()
	quit()
