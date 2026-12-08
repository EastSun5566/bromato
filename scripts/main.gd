extends Node2D

enum State { MENU, PLAYING, PAUSED, WON, LOST, LEVEL_UP, SHOP }
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const DASHER_SCENE := preload("res://scenes/dasher.tscn")
const ANCHOR_SCENE := preload("res://scenes/anchor.tscn")
const BULLET_SCENE := preload("res://scenes/bullet.tscn")
const GEM_SCENE := preload("res://scenes/experience.tscn")
const GEM_LIMIT := 256
const ARENA := Rect2(32, 108, 1216, 580)
const WAVE_COUNT := 3
const DASHER_SCHEDULE := [[], [12.0, 30.0, 48.0], [8.0, 20.0]]
const ANCHOR_ARRIVAL := 30.0
const ANCHOR_TARGET_RANGE := 360.0
const ANCHOR_ADD_INTERVAL := 1.4
const ANCHOR_BAR_WIDTH := 320.0
const HEAL_ITEM := "heal"
const HEAL_COST := 6
const HEAL_AMOUNT := 2
const UPGRADE_COST := 12
const ARC_ITEM := "arc_ring"
const ARC_COST := 8
const ARC_INTERVAL := 1.25
const ARC_RADIUS := 96.0
const ARC_TARGET_LIMIT := 3
const ARC_FLASH_DURATION := 0.2

@export var wave_duration: float = 60.0
@export var shot_interval: float = 0.5
@export var initial_spawn_interval: float = 1.1
@export var spawn_interval_decrease: float = 0.14
@export var minimum_spawn_interval: float = 0.25
@export var difficulty_step: float = 30.0
@export var enemy_limit: int = 100

var state: State = State.MENU
var elapsed: float = 0.0
var wave: int = 1
var wave_elapsed: float = 0.0
var wave_complete: bool = false
var kills: int = 0
var coins: int = 0
var shop_stock: Array[String] = []
var shop_sold: Array[String] = []
var shot_cooldown: float = 0.0
var arc_equipped := false
var arc_cooldown := 0.0
var arc_flash_left := 0.0
var arc_flash: Line2D
var spawn_cooldown: float = 0.0
var next_dasher_index := 0
var enemies: Array[Chaser] = []
var anchor: Anchor
var anchor_spawned := false
var bullets: Array[Projectile] = []
var gems: Array[ExperienceGem] = []
var progression := RunProgression.new()
var base_player_speed: float
var base_max_health: int
var upgrade_overlay: Control
var upgrade_title: Label
var upgrade_buttons: Array[Button] = []
var shop_overlay: Control
var shop_title: Label
var shop_summary: Label
var shop_buttons: Array[Button] = []
var next_wave_button: Button
var hud_wave: Label
var hud_xp: Label
var xp_fill: ColorRect
var player: Survivor
var world: Node2D
var feedback: CombatFeedback
var rng := RandomNumberGenerator.new()
var hud_health: Label
var hud_time: Label
var hud_kills: Label
var hud_weapons: Label
var hud_anchor: Label
var anchor_track: ColorRect
var anchor_fill: ColorRect
var progress: ColorRect
var overlay: Control
var overlay_title: Label
var overlay_description: Label
var primary_button: Button
var secondary_button: Button
var sfx_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_input()
	rng.randomize()
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	feedback = CombatFeedback.new()
	world.add_child(feedback)
	arc_flash = Line2D.new()
	arc_flash.width = 3.0
	arc_flash.default_color = Color("99f2dc")
	arc_flash.antialiased = true
	arc_flash.closed = true
	arc_flash.z_index = 1
	for i in range(64):
		arc_flash.add_point(Vector2.from_angle(TAU * i / 64.0) * ARC_RADIUS)
	world.add_child(arc_flash)
	arc_flash.hide()
	player = PLAYER_SCENE.instantiate()
	world.add_child(player)
	player.visible = false
	base_player_speed = player.speed
	base_max_health = player.max_health
	_build_ui()
	_show_overlay("THREE WAVES", "Collect XP to upgrade as you fight.\nSpend coins in the shop between waves.", "BEGIN RUN")
	_update_hud()

func _register_input() -> void:
	var bindings := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"pause_run": [KEY_ESCAPE]
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_run") and not event.is_echo():
		if state == State.PLAYING or state == State.PAUSED:
			toggle_pause()
		if state == State.PLAYING or state == State.PAUSED or state == State.SHOP or state == State.LEVEL_UP:
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAYING:
		toggle_pause()

func _physics_process(delta: float) -> void:
	if state == State.PLAYING:
		step(delta, Input.get_vector("move_left", "move_right", "move_up", "move_down"))

# One simulation entrypoint keeps pause, restart and headless testing deterministic.
func step(delta: float, movement: Vector2) -> void:
	if state != State.PLAYING:
		return
	var remaining := maxf(0.0, wave_duration - wave_elapsed)
	delta = minf(delta, remaining)
	feedback.tick(delta)
	player.tick(delta, movement, ARENA)
	for enemy in enemies:
		enemy.tick(delta, player.position, ARENA)
	for bullet in bullets.duplicate():
		var hit: Chaser = bullet.tick(delta, enemies, ARENA)
		if hit != null:
			_hit_enemy(hit)
			feedback.request_cue(CombatFeedback.Cue.HIT)
		if bullet.spent:
			bullets.erase(bullet)
			bullet.free()
	_step_arc_ring(delta)
	if anchor != null and anchor.resolve_pulse(player.position):
		_hurt_player()
	for enemy in enemies:
		if enemy.touches_player(player.position, Survivor.RADIUS):
			_hurt_player()
	if player.health <= 0:
		finish(false)
		return
	wave_elapsed += delta
	elapsed = (wave - 1) * wave_duration + wave_elapsed
	if anchor_spawned and anchor == null:
		finish(true)
		return
	if wave_duration - wave_elapsed <= 0.0000001:
		wave_elapsed = wave_duration
		elapsed = wave * wave_duration
		if wave == WAVE_COUNT:
			finish(false, true)
		else:
			_complete_wave()
		return
	for gem: ExperienceGem in gems.duplicate():
		if gem.tick(delta, player.position, progression.pickup_radius()):
			progression.add_xp(gem.value)
			gems.erase(gem)
			gem.free()
	_spawn_due_dashers()
	var anchor_arrived := _spawn_due_anchor()
	if _begin_level_up():
		return
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	if shot_cooldown <= 0.0:
		var target := _pulse_target()
		if target != null:
			_fire(target)
			shot_cooldown = progression.firing_interval(shot_interval)
	if not anchor_arrived:
		spawn_cooldown -= delta
	if spawn_cooldown <= 0.0:
		if enemies.size() < enemy_limit:
			spawn_enemy()
		spawn_cooldown = current_spawn_interval()
	feedback.flush_audio()
	_update_hud()

func _hurt_player() -> void:
	if player.take_hit():
		feedback.request_cue(CombatFeedback.Cue.HURT)

func start_run() -> void:
	_clear_entities()
	anchor_spawned = false
	progression = RunProgression.new()
	player.speed = base_player_speed
	player.max_health = base_max_health
	wave = 1
	elapsed = 0.0
	kills = 0
	coins = 0
	arc_equipped = false
	player.reset(ARENA.get_center())
	_begin_wave()

func _begin_wave() -> void:
	wave_elapsed = 0.0
	wave_complete = false
	shop_stock.clear()
	shop_sold.clear()
	shop_overlay.hide()
	upgrade_overlay.hide()
	overlay.hide()
	state = State.PLAYING
	get_tree().paused = false
	player.position = ARENA.get_center()
	player.velocity = Vector2.ZERO
	player.invulnerability_left = 0.0
	player.queue_redraw()
	shot_cooldown = progression.firing_interval(shot_interval)
	arc_cooldown = progression.firing_interval(ARC_INTERVAL) if arc_equipped else 0.0
	spawn_cooldown = 0.5
	next_dasher_index = 0
	_update_hud()

func _complete_wave() -> void:
	wave_complete = true
	var recovered_xp := 0
	for gem in gems:
		recovered_xp += gem.value
	_clear_entities()
	progression.add_xp(recovered_xp)
	if not _begin_level_up():
		_open_shop()

func _clear_entities() -> void:
	anchor = null
	_clear_combat_feedback()
	for bullet in bullets:
		bullet.free()
	for enemy in enemies:
		enemy.free()
	for gem in gems:
		gem.free()
	gems.clear()
	bullets.clear()
	enemies.clear()

func _clear_combat_feedback() -> void:
	feedback.reset()
	player.clear_hurt_flash()
	arc_flash_left = 0.0
	arc_flash.hide()

func nearest_enemy(radius: float = INF, excluded: Array[Chaser] = []) -> Chaser:
	var closest: Chaser = null
	var radius_squared := radius * radius
	var distance := INF
	for enemy in enemies:
		if not enemy.alive or enemy in excluded:
			continue
		var candidate := player.position.distance_squared_to(enemy.position)
		if candidate <= radius_squared and candidate < distance:
			distance = candidate
			closest = enemy
	return closest

func _pulse_target() -> Chaser:
	if anchor != null and player.position.distance_squared_to(anchor.position) <= ANCHOR_TARGET_RANGE * ANCHOR_TARGET_RANGE:
		return anchor
	return nearest_enemy()

func _step_arc_ring(delta: float) -> void:
	if arc_flash_left > 0.0:
		arc_flash_left = maxf(0.0, arc_flash_left - delta)
		if arc_flash_left == 0.0:
			arc_flash.hide()
	if not arc_equipped:
		return
	arc_cooldown = maxf(0.0, arc_cooldown - delta)
	if arc_cooldown > 0.0:
		return
	var targets: Array[Chaser] = []
	for i in range(ARC_TARGET_LIMIT):
		var target := nearest_enemy(ARC_RADIUS, targets)
		if target == null:
			break
		targets.append(target)
	for target in targets:
		_hit_enemy(target)
	if not targets.is_empty():
		feedback.request_cue(CombatFeedback.Cue.HIT)
		arc_cooldown = progression.firing_interval(ARC_INTERVAL)
		arc_flash_left = ARC_FLASH_DURATION
		arc_flash.position = player.position
		arc_flash.show()

func _fire(target: Chaser) -> void:
	var aim := player.position.direction_to(target.position)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var angles: Array[float] = [0.0]
	match progression.projectile_count():
		2: angles = [-8.0, 8.0]
		3: angles = [-12.0, 0.0, 12.0]
	for angle in angles:
		var bullet: Projectile = BULLET_SCENE.instantiate()
		bullet.position = player.position
		bullet.direction = aim.rotated(deg_to_rad(angle))
		world.add_child(bullet)
		bullets.append(bullet)

func drop_experience(at: Vector2, amount: int = 1) -> ExperienceGem:
	if gems.size() >= GEM_LIMIT:
		var closest: ExperienceGem = gems[0]
		for gem in gems:
			if gem.position.distance_squared_to(at) < closest.position.distance_squared_to(at):
				closest = gem
		closest.value += amount
		return closest
	var gem: ExperienceGem = GEM_SCENE.instantiate()
	gem.position = at
	gem.value = amount
	world.add_child(gem)
	gems.append(gem)
	return gem

func _begin_level_up() -> bool:
	if not progression.begin_level_up(rng):
		return false
	state = State.LEVEL_UP
	get_tree().paused = true
	feedback.stop_audio()
	overlay.hide()
	upgrade_title.text = "LEVEL %02d  /  CHOOSE YOUR EDGE" % progression.level
	for i in range(upgrade_buttons.size()):
		var button := upgrade_buttons[i]
		button.visible = i < progression.offers.size()
		if button.visible:
			var id := progression.offers[i]
			button.text = "%s\n\n%s\n\nSTACK %d / %d" % [RunProgression.UPGRADES[id].name, _upgrade_description(id), progression.count(id) + 1, RunProgression.UPGRADES[id].limit]
	upgrade_overlay.show()
	var visible_buttons: Array[Button] = []
	for i in range(progression.offers.size()):
		visible_buttons.append(upgrade_buttons[i])
	_link_focus(visible_buttons)
	upgrade_buttons[0].grab_focus()
	_update_hud()
	return true

func choose_upgrade(index: int) -> void:
	if state != State.LEVEL_UP or index < 0 or index >= progression.offers.size():
		return
	var id := progression.offers[index]
	if not progression.choose(id):
		return
	_apply_upgrade(id)
	if _begin_level_up():
		return
	upgrade_overlay.hide()
	if wave_complete:
		_open_shop()
	else:
		get_tree().paused = false
		state = State.PLAYING
		_update_hud()

func _apply_upgrade(id: String) -> void:
	player.speed = progression.movement_speed(base_player_speed)
	player.max_health = base_max_health + progression.count("vitality")
	if id == "vitality":
		player.health = mini(player.max_health, player.health + 1)
		player.health_changed.emit(player.health)
	shot_cooldown = minf(shot_cooldown, progression.firing_interval(shot_interval))
	if arc_equipped and id == "rapid_fire":
		arc_cooldown = minf(arc_cooldown, progression.firing_interval(ARC_INTERVAL))

func _open_shop() -> void:
	state = State.SHOP
	get_tree().paused = true
	shop_stock.assign([HEAL_ITEM, ARC_ITEM])
	shop_sold.clear()
	var candidates := progression.eligible()
	while shop_stock.size() < shop_buttons.size() and not candidates.is_empty():
		var index := rng.randi_range(0, candidates.size() - 1)
		shop_stock.append(candidates[index])
		candidates.remove_at(index)
	shop_title.text = "WAVE %d COMPLETE" % wave
	next_wave_button.text = "START NEXT WAVE"
	shop_overlay.show()
	_refresh_shop()

func buy_shop_item(slot: int) -> void:
	if state != State.SHOP or slot < 0 or slot >= shop_stock.size():
		return
	var id := shop_stock[slot]
	if not _shop_item_status(id).is_empty():
		return
	if id != HEAL_ITEM and id != ARC_ITEM and not progression.add_stack(id):
		return
	coins -= _shop_price(id)
	shop_sold.append(id)
	match id:
		HEAL_ITEM:
			player.health = mini(player.max_health, player.health + HEAL_AMOUNT)
			player.health_changed.emit(player.health)
		ARC_ITEM:
			arc_equipped = true
			arc_cooldown = progression.firing_interval(ARC_INTERVAL)
		_:
			_apply_upgrade(id)
	_refresh_shop()

func start_next_wave() -> void:
	if state != State.SHOP or wave >= WAVE_COUNT:
		return
	wave += 1
	_begin_wave()

func _shop_price(id: String) -> int:
	match id:
		HEAL_ITEM: return HEAL_COST
		ARC_ITEM: return ARC_COST
		_: return UPGRADE_COST

func _shop_item_status(id: String) -> String:
	if id == ARC_ITEM and arc_equipped:
		return "EQUIPPED"
	if shop_sold.has(id):
		return "SOLD OUT"
	if id == HEAL_ITEM and player.health >= player.max_health:
		return "FULL HEALTH"
	if RunProgression.UPGRADES.has(id) and progression.count(id) >= RunProgression.UPGRADES[id].limit:
		return "MAX STACKS"
	if coins < _shop_price(id):
		return "NOT ENOUGH COINS"
	return ""

func _refresh_shop() -> void:
	shop_summary.text = "%d COINS     /     INTEGRITY %d / %d" % [coins, player.health, player.max_health]
	var available: Array[Button] = []
	for slot in range(shop_buttons.size()):
		var button := shop_buttons[slot]
		button.visible = slot < shop_stock.size()
		if not button.visible:
			continue
		var id := shop_stock[slot]
		var status := _shop_item_status(id)
		var title: String
		var effect: String
		match id:
			HEAL_ITEM:
				title = "Repair"
				effect = "Restore up to %d health" % HEAL_AMOUNT
			ARC_ITEM:
				title = "Arc Ring"
				effect = "Hits up to %d nearby foes\n%.2fs cooldown" % [ARC_TARGET_LIMIT, progression.firing_interval(ARC_INTERVAL)]
			_:
				title = RunProgression.UPGRADES[id].name
				effect = _upgrade_description(id)
				if status == "SOLD OUT":
					effect = "Stack %d / %d" % [progression.count(id), RunProgression.UPGRADES[id].limit]
		button.text = "%s\n\n%s\n\n%d COINS" % [title, effect, _shop_price(id)]
		if not status.is_empty():
			button.text += "\n" + status
		button.disabled = not status.is_empty()
		if not button.disabled:
			available.append(button)
	available.append(next_wave_button)
	_link_focus(available)
	available[0].grab_focus()
	_update_hud()

func _link_focus(buttons: Array[Button]) -> void:
	for i in range(buttons.size()):
		var previous := buttons[posmod(i - 1, buttons.size())].get_path()
		var next := buttons[(i + 1) % buttons.size()].get_path()
		buttons[i].focus_neighbor_left = previous
		buttons[i].focus_neighbor_top = previous
		buttons[i].focus_previous = previous
		buttons[i].focus_neighbor_right = next
		buttons[i].focus_neighbor_bottom = next
		buttons[i].focus_next = next

func _upgrade_description(id: String) -> String:
	match id:
		"rapid_fire":
			var current := progression.firing_interval(shot_interval)
			var effect := "Faster weapon attacks\nPulse: %.3fs > %.3fs" % [current, current * 0.85]
			if arc_equipped:
				var arc_interval := progression.firing_interval(ARC_INTERVAL)
				effect += "\nArc: %.3fs > %.3fs" % [arc_interval, arc_interval * 0.85]
			return effect
		"split_shot":
			return "Projectiles per shot\n%d  >  %d" % [progression.projectile_count(), progression.projectile_count() + 1]
		"fleet_feet":
			return "Movement speed\n%.0f  >  %.0f px/s" % [player.speed, player.speed + base_player_speed * 0.1]
		"vitality":
			return "Max health  %d  >  %d\nRestore 1 health" % [player.max_health, player.max_health + 1]
		"magnet":
			return "Pickup radius\n%.0f  >  %.0f px" % [progression.pickup_radius(), progression.pickup_radius() + 30.0]
	return ""

func current_spawn_interval() -> float:
	if anchor_spawned:
		return ANCHOR_ADD_INTERVAL
	var tier := floori(elapsed / maxf(0.01, difficulty_step))
	return maxf(minimum_spawn_interval, initial_spawn_interval - tier * spawn_interval_decrease)

func _spawn_due_dashers() -> void:
	var schedule: Array = DASHER_SCHEDULE[wave - 1]
	while next_dasher_index < schedule.size() and wave_elapsed + 0.0000001 >= schedule[next_dasher_index]:
		# A full arena consumes this slot instead of delaying it.
		next_dasher_index += 1
		spawn_enemy(DASHER_SCENE)

func _spawn_due_anchor() -> bool:
	if wave != WAVE_COUNT or anchor_spawned or wave_elapsed + 0.0000001 < ANCHOR_ARRIVAL:
		return false
	if enemies.size() >= enemy_limit:
		var oldest := enemies[0]
		for enemy in enemies:
			if not enemy is Dasher:
				oldest = enemy
				break
		_remove_enemy(oldest)
	var middle := ARENA.get_center()
	var candidates := [
		Vector2(middle.x, ARENA.position.y), Vector2(ARENA.end.x, middle.y),
		Vector2(middle.x, ARENA.end.y), Vector2(ARENA.position.x, middle.y),
	]
	var spawn_at: Vector2 = candidates[0]
	for candidate: Vector2 in candidates:
		if candidate.distance_squared_to(player.position) > spawn_at.distance_squared_to(player.position):
			spawn_at = candidate
	anchor = ANCHOR_SCENE.instantiate()
	anchor.warning_started.connect(feedback.request_cue.bind(CombatFeedback.Cue.ANCHOR))
	anchor.position = spawn_at.move_toward(middle, Anchor.BODY_RADIUS)
	world.add_child(anchor)
	enemies.append(anchor)
	anchor_spawned = true
	spawn_cooldown = ANCHOR_ADD_INTERVAL
	return true

func spawn_enemy(scene: PackedScene = ENEMY_SCENE) -> Chaser:
	if enemies.size() >= enemy_limit:
		return null
	var enemy: Chaser = scene.instantiate()
	if enemy is Dasher:
		enemy.warning_started.connect(feedback.request_cue.bind(CombatFeedback.Cue.DASHER))
	match rng.randi_range(0, 3):
		0: enemy.position = Vector2(rng.randf_range(ARENA.position.x, ARENA.end.x), ARENA.position.y)
		1: enemy.position = Vector2(ARENA.end.x, rng.randf_range(ARENA.position.y, ARENA.end.y))
		2: enemy.position = Vector2(rng.randf_range(ARENA.position.x, ARENA.end.x), ARENA.end.y)
		3: enemy.position = Vector2(ARENA.position.x, rng.randf_range(ARENA.position.y, ARENA.end.y))
	world.add_child(enemy)
	enemies.append(enemy)
	return enemy

func _defeat_enemy(enemy: Chaser) -> void:
	drop_experience(enemy.position)
	kills += 1
	coins += 1
	if enemy == anchor:
		anchor = null
	_remove_enemy(enemy)

func _hit_enemy(enemy: Chaser) -> void:
	feedback.mark_hit(enemy.position)
	if enemy.take_weapon_hit():
		_defeat_enemy(enemy)

func _remove_enemy(enemy: Chaser) -> void:
	enemy.alive = false
	enemies.erase(enemy)
	enemy.free()

func toggle_pause() -> void:
	if state == State.PLAYING:
		state = State.PAUSED
		get_tree().paused = true
		feedback.stop_audio()
		_show_overlay("TAKE A BREATH", "The arena can wait.\nYour run will continue exactly where you left it.", "RESUME")
	elif state == State.PAUSED:
		get_tree().paused = false
		state = State.PLAYING
		overlay.hide()

func finish(won: bool, timed_out: bool = false) -> void:
	state = State.WON if won else State.LOST
	_clear_combat_feedback()
	if anchor != null:
		anchor.clear_pulse()
	for enemy in enemies:
		if enemy is Dasher:
			enemy.clear_warning()
	get_tree().paused = false
	upgrade_overlay.hide()
	shop_overlay.hide()
	progression.offers.clear()
	_update_hud()
	var title := "SIGNAL SURVIVED" if won else "SIGNAL LOST"
	if timed_out:
		title = "TIME UP"
	var detail := "Wave %d/%d  /  %d cleared  /  Level %d\nSurvived %s" % [wave, WAVE_COUNT, kills, progression.level, _format_time(elapsed)]
	_show_overlay(title, detail, "PLAY AGAIN")

func _primary_pressed() -> void:
	if state == State.PAUSED:
		toggle_pause()
	elif state == State.MENU or state == State.WON or state == State.LOST:
		start_run()

func _show_overlay(title: String, description: String, action: String) -> void:
	overlay_title.text = title
	overlay_description.text = description
	primary_button.text = action
	secondary_button.visible = state == State.PAUSED
	sfx_button.visible = state == State.MENU or state == State.PAUSED
	overlay.show()
	var menu_buttons: Array[Button] = [primary_button]
	if secondary_button.visible:
		menu_buttons.append(secondary_button)
	if sfx_button.visible:
		menu_buttons.append(sfx_button)
	_link_focus(menu_buttons)
	primary_button.grab_focus()

func _toggle_sfx() -> void:
	feedback.set_enabled(not feedback.enabled)
	sfx_button.text = "SFX: ON" if feedback.enabled else "SFX: OFF"

func _format_time(seconds: float) -> String:
	var whole := maxi(0, ceili(seconds))
	return "%02d:%02d" % [whole / 60, whole % 60]

func _update_hud() -> void:
	hud_health.text = "INTEGRITY   %d / %d" % [player.health, player.max_health]
	hud_health.add_theme_color_override("font_color", Survivor.HURT_COLOR if player.hurt_flash_left > 0.0 else Color("77caff"))
	hud_wave.text = "WAVE %d / %d" % [wave, WAVE_COUNT]
	hud_time.text = _format_time(wave_duration - wave_elapsed)
	hud_kills.text = "%d COINS   /   %d CLEARED" % [coins, kills]
	hud_weapons.text = "Pulse Blaster  /  Arc Ring" if arc_equipped else "Pulse Blaster"
	var showing_anchor := anchor != null and state != State.WON and state != State.LOST
	hud_anchor.visible = showing_anchor
	anchor_track.visible = showing_anchor
	anchor_fill.visible = showing_anchor
	if showing_anchor:
		hud_anchor.text = "THE ANCHOR  %d / %d" % [anchor.hp, Anchor.MAX_HP]
		anchor_fill.size.x = ANCHOR_BAR_WIDTH * float(anchor.hp) / Anchor.MAX_HP
	hud_xp.text = "LEVEL %02d  /  %s" % [progression.level, "MAX" if progression.is_maxed() else "%d / %d XP" % [progression.xp, progression.required_xp()]]
	xp_fill.size.x = 430.0 * (1.0 if progression.is_maxed() else clampf(float(progression.xp) / progression.required_xp(), 0.0, 1.0))
	progress.size.x = 1216.0 * wave_elapsed / maxf(0.01, wave_duration)

func _label(text: String, at: Vector2, dimensions: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = dimensions
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _style(color: Color, border: Color, radius: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style

func _button(text: String, at: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = at
	button.size = Vector2(344, 50)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color("071b23"))
	button.add_theme_color_override("font_hover_color", Color("071b23"))
	button.add_theme_color_override("font_pressed_color", Color("071b23"))
	button.add_theme_color_override("font_focus_color", Color("071b23"))
	button.add_theme_stylebox_override("normal", _style(Color("a7edc7"), Color("a7edc7"), 8))
	button.add_theme_stylebox_override("hover", _style(Color("cdfce2"), Color("cdfce2"), 8))
	button.add_theme_stylebox_override("pressed", _style(Color("80c9a5"), Color("80c9a5"), 8))
	button.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color("ffffff"), 8))
	button.pressed.connect(callback)
	return button

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var ui := Control.new()
	ui.size = Vector2(1280, 720)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui)
	ui.add_child(_label("B R O M A T O", Vector2(32, 17), Vector2(280, 30), 24, Color("e4f1ff")))
	hud_weapons = _label("", Vector2(32, 51), Vector2(280, 24), 16, Color("a7b9cf"))
	ui.add_child(hud_weapons)
	hud_health = _label("", Vector2(330, 29), Vector2(240, 35), 17, Color("77caff"))
	ui.add_child(hud_health)
	hud_time = _label("", Vector2(562, 9), Vector2(156, 50), 36, Color("f3f6eb"))
	hud_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(hud_time)
	hud_wave = _label("", Vector2(562, 57), Vector2(156, 18), 12, Color("a7b9cf"))
	hud_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(hud_wave)
	hud_anchor = _label("", Vector2(480, 111), Vector2(ANCHOR_BAR_WIDTH, 22), 15, Color("ebc9ff"))
	hud_anchor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(hud_anchor)
	anchor_track = ColorRect.new()
	anchor_track.position = Vector2(480, 137)
	anchor_track.size = Vector2(ANCHOR_BAR_WIDTH, 5)
	anchor_track.color = Color("352349")
	anchor_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(anchor_track)
	anchor_fill = ColorRect.new()
	anchor_fill.position = anchor_track.position
	anchor_fill.size = anchor_track.size
	anchor_fill.color = Anchor.PURPLE
	anchor_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(anchor_fill)
	hud_kills = _label("", Vector2(900, 30), Vector2(348, 30), 17, Color("f3d38b"))
	hud_kills.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui.add_child(hud_kills)
	var track := ColorRect.new()
	track.position = Vector2(32, 84)
	track.size = Vector2(1216, 4)
	track.color = Color("15273a")
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(track)
	progress = ColorRect.new()
	progress.position = Vector2(32, 84)
	progress.size = Vector2(0, 4)
	progress.color = Color("a7edc7")
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(progress)
	ui.add_child(_label("WASD / ARROWS  move", Vector2(32, 692), Vector2(280, 24), 12, Color("71859f")))
	var hint := _label("AUTO FIRE   /   ESC pause", Vector2(860, 692), Vector2(388, 24), 12, Color("71859f"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui.add_child(hint)
	hud_xp = _label("", Vector2(400, 687), Vector2(480, 22), 12, Color("a7edc7"))
	hud_xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(hud_xp)
	var xp_track := ColorRect.new()
	xp_track.position = Vector2(425, 713)
	xp_track.size = Vector2(430, 3)
	xp_track.color = Color("203b36")
	xp_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(xp_track)
	xp_fill = ColorRect.new()
	xp_fill.position = xp_track.position
	xp_fill.size = Vector2(0, 3)
	xp_fill.color = Color("9cf2bb")
	xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(xp_fill)
	_build_upgrade_ui(ui)
	_build_shop_ui(ui)
	overlay = Control.new()
	overlay.size = Vector2(1280, 720)
	ui.add_child(overlay)
	var dim := ColorRect.new()
	dim.size = overlay.size
	dim.color = Color(0.015, 0.025, 0.045, 0.83)
	overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(340, 142)
	panel.size = Vector2(600, 454)
	panel.add_theme_stylebox_override("panel", _style(Color("0d1b2d"), Color("2d4660"), 20))
	overlay.add_child(panel)
	overlay_title = _label("", Vector2(44, 76), Vector2(512, 60), 38, Color("eef6ff"))
	panel.add_child(overlay_title)
	overlay_description = _label("", Vector2(44, 147), Vector2(512, 65), 17, Color("a7b9cf"))
	overlay_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(overlay_description)
	primary_button = _button("", Vector2(128, 290), _primary_pressed)
	panel.add_child(primary_button)
	secondary_button = _button("RESTART RUN", Vector2(128, 352), start_run)
	panel.add_child(secondary_button)
	sfx_button = _button("SFX: ON", Vector2(418, 28), _toggle_sfx)
	sfx_button.size = Vector2(138, 42)
	panel.add_child(sfx_button)

func _build_upgrade_ui(ui: Control) -> void:
	upgrade_overlay = Control.new()
	upgrade_overlay.size = Vector2(1280, 720)
	ui.add_child(upgrade_overlay)
	var dim := ColorRect.new()
	dim.size = upgrade_overlay.size
	dim.color = Color(0.015, 0.025, 0.045, 0.94)
	upgrade_overlay.add_child(dim)
	upgrade_title = _label("", Vector2(120, 155), Vector2(1040, 60), 32, Color("eef6ff"))
	upgrade_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upgrade_overlay.add_child(upgrade_title)
	var hint := _label("Choose one. Every upgrade lasts for this run.\nARROWS + ENTER  /  CLICK TO SELECT", Vector2(120, 225), Vector2(1040, 60), 17, Color("a7b9cf"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upgrade_overlay.add_child(hint)
	for i in range(3):
		var button := _button("", Vector2(154 + i * 332, 324), choose_upgrade.bind(i))
		button.size = Vector2(308, 220)
		upgrade_overlay.add_child(button)
		upgrade_buttons.append(button)
	upgrade_overlay.hide()

func _build_shop_ui(ui: Control) -> void:
	shop_overlay = Control.new()
	shop_overlay.size = Vector2(1280, 720)
	ui.add_child(shop_overlay)
	var dim := ColorRect.new()
	dim.size = shop_overlay.size
	dim.color = Color(0.015, 0.025, 0.045, 0.91)
	shop_overlay.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(110, 112)
	panel.size = Vector2(1060, 492)
	panel.add_theme_stylebox_override("panel", _style(Color("0d1b2d"), Color("2d4660"), 20))
	shop_overlay.add_child(panel)
	shop_title = _label("", Vector2(48, 35), Vector2(964, 47), 32, Color("eef6ff"))
	panel.add_child(shop_title)
	shop_summary = _label("", Vector2(48, 88), Vector2(964, 28), 17, Color("f3d38b"))
	panel.add_child(shop_summary)
	for slot in range(4):
		var button := _button("", Vector2(48 + slot * 244, 145), buy_shop_item.bind(slot))
		button.size = Vector2(232, 188)
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_color_override("font_disabled_color", Color("99a9bc"))
		button.add_theme_stylebox_override("disabled", _style(Color("16283d"), Color("34506a"), 8))
		panel.add_child(button)
		shop_buttons.append(button)
	next_wave_button = _button("START NEXT WAVE", Vector2(668, 384), start_next_wave)
	panel.add_child(next_wave_button)
	var hint := _label("ARROWS + ENTER  /  CLICK TO SELECT", Vector2(48, 394), Vector2(520, 30), 13, Color("a7b9cf"))
	panel.add_child(hint)
	shop_overlay.hide()

func _draw() -> void:
	draw_style_box(_style(Color("0b1424"), Color("26374d"), 14), ARENA)
	for x in range(64, 1248, 48):
		draw_line(Vector2(x, 110), Vector2(x, 686), Color(0.2, 0.33, 0.48, 0.13))
	for y in range(132, 688, 48):
		draw_line(Vector2(34, y), Vector2(1246, y), Color(0.2, 0.33, 0.48, 0.13))
	draw_circle(ARENA.get_center(), 130.0, Color(0.08, 0.2, 0.32, 0.12))
