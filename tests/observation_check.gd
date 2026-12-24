extends "res://tests/range_check.gd"

# Use actual screen input. Aiming at a world position changes the camera too,
# so track the visible target with small corrections the way a player does.
func aim_screen(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * pos
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func observe(held: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = root.get_final_transform() * game.mouse
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func track(pos: Vector3) -> void:
	for step in 70:
		var target: Vector2 = game.camera.unproject_position(pos)
		aim_screen(game.mouse.lerp(target, 0.16))
		await physics_frame
	expect(game.mouse.distance_to(game.camera.unproject_position(pos)) < 2.0, "Can settle reticle on %s" % pos)
	expect(root.get_visible_rect().has_point(game.mouse), "Target reachable inside viewport")

func picture(file: String) -> void:
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/" + file + ".png")

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	root.add_child(game)
	await frames(6)
	game._pause(false)
	game.rng.seed = 127
	var screen := root.get_visible_rect().size
	var home: Vector3 = game.camera.position
	var middle = game.field.units[7]
	var distant = game.field.units[8]
	aim_screen(screen * Vector2(0.5,0.16))
	await frames(3)
	expect(not middle.visible and not distant.visible, "Long sentries start hidden")
	tap(KEY_F6)
	await frames(2)
	expect(game.field.show_hitboxes and not distant.visible, "Debug outlines only on visible subjects")
	await picture("hitboxes")
	tap(KEY_F6)
	observe(true)
	await frames(47)
	expect(game.observing and middle.visible and not distant.visible, "Only mid-range sentry visible to basic rifle")
	expect(home.z - game.camera.position.z > 9, "Rifle looks ahead")
	var focus: Vector3 = game.camera.position
	await frames(30)
	expect(focus.distance_to(game.camera.position) < 0.003, "Fixed mouse has no camera drift")
	await track(middle.avatar.head_center())
	expect(game.shot_trace(0).collider == middle, "Rifle sight can reach 18 m")
	await picture("rifle_ads")
	tap(KEY_2)
	await frames(38)
	expect(not game.observing and home.distance_to(game.camera.position) < 0.02, "Switching weapon returns home")
	aim_screen(screen*Vector2(0.5,0.16))
	observe(true)
	await frames(44)
	expect(home.z - game.camera.position.z < 4 and not middle.visible, "Shorter SMG view")
	await picture("smg_ads")
	tap(KEY_F5)
	await frames(2)
	expect(game.weapon == 0 and game.scoped and not game.observing, "Scope goes in slot one")
	observe(true)
	await frames(45)
	expect(home.z - game.camera.position.z > 28 and distant.visible, "35m sentry becomes visible")
	await track(distant.avatar.head_center())
	expect(game.shot_trace(0).collider == distant, "Scoped head visible and reachable from spawn")
	await picture("scope_ads")
	observe(false)
	await frames(48)
	expect(not distant.visible and home.distance_to(game.camera.position) < 0.01, "Release recentres")
	for sign_x in [-1,1]:
		aim_screen(screen * Vector2(0.5 + sign_x * 0.34,0.5))
		observe(true)
		await frames(48)
		expect((game.camera.position.x - home.x) * sign_x > 26, "Sideways pan towards mouse")
	observe(false)
	observe(true)
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	expect(not game.observing, "Pause clears scope")
	observe(true)
	tap(KEY_3)
	expect(not game.observing and game.field.equipped, "Kit clears scope")
	tap(KEY_1)
	observe(true)
	game.field.me.down(false)
	await frames(2)
	expect(not game.observing, "Downed cannot scope")
	tap(KEY_T)
	await frames(4)
	tap(KEY_F5)
	# A hidden enemy must not shorten the grey preview or snap its height.
	# It's still possible to hit a target with unaimed fire.
	var guard = game.field.units[7]
	guard.position = game.SPAWN + Vector3(0,0,-14)
	await frames(3)
	point(guard.avatar.head_center())
	await frames(3)
	expect(not guard.visible and not game.on_target, "Hidden guard has no aiming hint")
	expect(game.aim.distance_to(guard.avatar.head_center()) > 0.15, "No hidden depth assist")
	var front = game.field.units[2]
	front.position = game.SPAWN + Vector3(0,0,-6)
	await frames(3)
	point(guard.avatar.body_center())
	await frames(3)
	expect(game.shot_trace(0).collider == front, "Closer soldier blocks a shot towards another one")
	# Solid barn between the eye and a sentry.
	game.player.position = Vector3(17.6,0,0)
	guard.position = Vector3(17.6,0,-12)
	await frames(38)
	aim_screen(screen * Vector2(0.5,0.1))
	observe(true)
	await frames(35)
	expect(not guard.visible and game.blocked and not game.on_target, "Barn blocks sight and barrel")
	observe(false)
	tap(KEY_F4)
	await frames(5)
	expect(game.long_range and not game.field and not game.veil.visible, "F4 loads long range")
	tap(KEY_F5)
	aim_screen(screen*Vector2(0.5,0.3))
	observe(true)
	for i in 5:
		var plate: Vector3 = game.props.plates[i].global_position
		var d := Vector2(plate.x,plate.z-game.SPAWN.z).length()
		expect(absf(d - game.props.LONG_DISTANCES[i]) < 0.01, "Lane length %d" % i)
		await track(plate)
		expect(game.shot_trace(0).collider == game.props.plates[i], "Long range target %d reachable" % i)
	await picture("plate35")
	shoot(true)
	await frames(76)
	shoot(false)
	expect(game.shots == 1 and game.ammo[0] == 4, "Held rifle trigger only fires once")
	expect(game.hits == 1, "Actual scoped bullet reaches 35m target")
	observe(false)
	tap(KEY_T)
	await frames(4)
	expect(game.long_range and game.hits == 0, "T preserves lane")
	tap(KEY_SPACE)
	await frames(4)
	expect(game.long_range and game.moving_targets, "Long moving targets")
	var target = game.props.plates[0]
	var start: Vector3 = target.global_position
	key(KEY_D,true)
	for tick in 21:
		point(target.global_position)
		await physics_frame
	expect(target.global_position.distance_to(start) > 0.2 and game.player.position.x > 1.0, "Shooter and target both moving")
	expect(game.shot_trace(0).collider == target, "Zero-spread preview follows a moving plate")
	key(KEY_D,false)
	tap(KEY_SPACE)
	tap(KEY_F4)
	tap(KEY_F5)
	await frames(3)
	expect(not game.long_range and not game.scoped and not game.props.signs[0].visible, "Return to original range")
	for gun in 2:
		tap(KEY_2 if gun else KEY_1)
		await frames(20)
		var base: float = game.spread
		key(KEY_D,true)
		await frames(12)
		var full_speed: float = game.player.velocity.length()
		expect(game.spread > base and full_speed > 4.5, "Walk and aim penalty")
		shoot(true)
		await frames(5)
		shoot(false)
		expect(game.player.velocity.length() < full_speed, "Movement slows while firing")
		key(KEY_D,false)
		await frames(3)
		expect(game.player.velocity.is_zero_approx() and game.stance_motion > 0, "No skating during recovery")
		await frames(11)
		expect((game.stance_motion <= 0) == (gun == 1), "SMG steadies sooner")
		await frames(19)
		expect(game.stance_motion == 0, "Stationary aim recovers")
	tap(KEY_F2)
	for level in 3:
		game.difficulty = level
		tap(KEY_T)
		await frames(4)
		var sentry = game.field.units[3]
		game.field.started = true
		game.field._alert(sentry)
		var ticks := 0
		while sentry.muzzle_kick == 0 and ticks < 120:
			await physics_frame
			ticks += 1
		print("Guard first shot, difficulty ",level," at ",ticks, " frames")
		expect(absi(ticks - [108,78,54][level]) <= 2, "First shot delay for level %d" % level)
	game.difficulty = 1
	tap(KEY_T)
	await frames(4)
	var alert = game.field.units[3]
	game.field.started = true
	game.field._alert(alert)
	await frames(27)
	key(KEY_CTRL,true)
	await frames(64)
	expect(alert.fire_delay == 0 and not alert.visible and game.field.me.vest == 1, "Reach low cover before first shot")
	key(KEY_CTRL,false)
	print("OBSERVATION CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	quit(int(not problems.is_empty()))
