extends SceneTree

# Run with --headless --script res://tests/range_check.gd inside this project.
var game
var problems: Array[String] = []
var count := 0
const TEST_MOUSE := 73

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, why: String) -> void:
	count += 1
	if not ok:
		push_error(why)
		problems.append(why)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func finish_checks() -> void:
	# Fixed-FPS runs can finish before the real-time audio thread drains.
	game.set_physics_process(false)
	game.sounds.reset()
	await process_frame
	OS.delay_msec(85)
	await process_frame
	quit(int(not problems.is_empty()))

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func aim_screen(pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.device = TEST_MOUSE
	event.position = root.get_final_transform() * pos
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func point(p: Vector3) -> void:
	aim_screen(game.camera.unproject_position(p))

# Keep the pointer on a world target while the camera glides underneath it.
func track(pos: Vector3) -> void:
	var bounds := root.get_visible_rect()
	var stable := 0
	for step in (390 if game.scoped else 90):
		var target: Vector2 = game.camera.unproject_position(pos)
		var delta: Vector2 = target - game.reticle()
		stable = stable + 1 if delta.length() < 0.4 else 0
		if stable >= 5:
			break
		var cursor := target
		if game.scoped:
			# Steer until the target is in the parked zone, then aim directly at it.
			var offset := target - bounds.get_center()
			var edge := (offset * 2.0 / bounds.size).abs()
			var extent := maxf(edge.x, edge.y)
			if extent > 0.6:
				cursor = bounds.get_center() + offset * (0.98 / extent)
		aim_screen(cursor.clamp(Vector2.ONE, bounds.size - Vector2.ONE))
		await physics_frame
	expect(game.reticle().distance_to(game.camera.unproject_position(pos)) < 2.0, "Can settle reticle on %s" % pos)
	expect(bounds.has_point(game.mouse), "Target reachable inside viewport")

func shoot(held: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_final_transform() * game.mouse
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	game.start_in_field = false
	root.add_child(game)
	game.rng.seed = 1309
	await frames(4)
	var middle: Vector3 = game.props.plates[2].global_position
	point(middle)
	await frames(2)
	expect(game.on_target, "Initial aim should hit the centre steel plate")
	for i in 10:
		key(KEY_CTRL, true)
		await frames(8)
		expect(game.crouching and game.blocked and not game.on_target, "Half wall must block a crouching shot")
		key(KEY_CTRL, false)
		await frames(8)
		expect(game.on_target and not game.blocked, "Standing should clear the sandbags")
	key(KEY_CTRL, true)
	await track(game.props.plates[4].global_position)
	expect(game.shot_trace(0).collider == game.props.plates[4], "Crouched clear side shot should land where pointed")
	await track(middle)
	expect(game.blocked, "Aimed plate cannot bypass sandbags")
	shoot(true)
	shoot(false)
	await frames(3)
	expect(game.shots == 1 and game.hits == 0 and game.ammo[0] == 4, "Shot blocked by sandbags")
	key(KEY_W, true)
	await frames(80)
	key(KEY_W, false)
	expect(game.player.position.z >= 2.04 and game.player.position.z < 2.2, "Player stops at sandbags")
	expect(game.blocked and game.origin.distance_to(game.endpoint) < 1.2, "Muzzle cannot shoot through wall from point blank")
	key(KEY_CTRL, false)
	tap(KEY_T)
	await frames(3)
	for plate in game.props.plates:
		await track(plate.global_position)
		expect(game.shot_trace(0).collider == plate, "Preview over target " + str(plate.global_position))
		shoot(true)
		shoot(false)
		await frames(40)
	expect(game.hits == 5 and game.shots == 5 and game.best[0] > 0, "Five steel targets and time recorded")
	tap(KEY_SPACE)
	await frames(2)
	expect(game.moving_targets and game.hits == 0 and game.shots == 0, "Moving target reset")
	expect(game.props.rails[0].visible and is_equal_approx(game.props.rails[0].get_parent().get_child(0).shape.size.x, 3.6), "Moving rails have a fixed footprint")
	tap(KEY_3)
	await frames(13)
	var target_x: float = game.props.plates[0].global_position.x
	var spread_before: float = game.spread
	point(Vector3(10,1,5))
	shoot(true)
	await frames(60)
	shoot(false)
	expect(game.weapon == 2 and game.ammo[2] < 25 and game.spread > spread_before, "Automatic fire and increasing spread")
	expect(abs(game.props.plates[0].global_position.x - target_x) > 0.1, "Moving targets traverse")
	var spent: int = 32 - game.ammo[2]
	tap(KEY_R)
	await frames(3)
	expect(game.reload_time > 0, "Reload starts")
	tap(KEY_ESCAPE)
	await frames(2)
	var paused_time: float = game.elapsed
	await frames(5)
	expect(game.paused and game.elapsed == paused_time, "Pause freezes drill timer")
	tap(KEY_ESCAPE)
	await frames(110)
	expect(not game.paused and game.ammo[2] == 32 and game.heat == 0, "Resume, reload and spread recovery")
	expect(game.spare_rounds() == 64 - spent, "Only replace the rounds fired")
	shoot(true)
	await frames(370)
	shoot(false)
	shoot(true)
	shoot(false)
	await frames(6)
	expect(game.ammo[2] == 0 and game.reload_time == 0, "Dry trigger never initiates reload")
	tap(KEY_R)
	await frames(8)
	tap(KEY_1)
	await frames(105)
	expect(game.ammo[2] == 0 and game.drill_supply.reserve_count(2) == 64 - spent, "Cancelled reload costs nothing")
	tap(KEY_3)
	game.drill_supply.draw_ammo(2, game.spare_rounds() - 7)
	expect(game.drill_supply.reserve_count(6) == 7, "P08 and MP 40 share light ammo in the timed drill")
	tap(KEY_R)
	await frames(110)
	tap(KEY_R)
	expect(game.ammo[2] == 7 and game.spare_rounds() == 0 and game.reload_time == 0, "Last partial magazine")
	tap(KEY_SPACE)
	await frames(2)
	await track(Vector3(-7.6, 1.32, 3.3))
	expect(game.blocked, "Tank stops bullets")
	print("RANGE CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
