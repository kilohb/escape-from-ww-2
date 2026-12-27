extends "res://tests/range_check.gd"

# Filter unrelated desktop motion inside this offscreen test window only.
class TestPointer extends Node:
	func _input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.device != TEST_MOUSE:
			get_viewport().set_input_as_handled()

func observe(held: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = root.get_final_transform() * game.mouse
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()

# Keep the cursor on screen. A level shot from the offset shoulder can
# continue along the same line towards a detected, offscreen contact.
func aim_along_lane(unit) -> void:
	var start: Vector3 = game.player.position + Vector3.UP * game.avatar.STANDING_BORE
	var end: Vector3 = unit.position + Vector3.UP * game.avatar.STANDING_BORE
	start += start.direction_to(end).cross(Vector3.UP) * 0.13
	await track(start.move_toward(end, 11.0))
	expect(root.get_visible_rect().has_point(game.mouse), "Aim down lane inside viewport")

func picture(file: String) -> void:
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/" + file + ".png")

# Expected full lead on the vertical axis, including the HUD margin.
func vertical_lead() -> float:
	var size := root.get_visible_rect().size
	var metres := 45.0 / size.x / sin(deg_to_rad(52.0))
	return minf(33.0 - size.y * 0.5 * metres, (size.y * 0.5 - 64.0) * metres)

func scope_limit(reach: float) -> float:
	return reach - 0.5 * minf(22.5, 22.5 / root.get_visible_rect().size.aspect() / sin(deg_to_rad(52.0)))

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	# Offscreen GPU runs must not pause when another desktop window gains focus.
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	await frames(6)
	game._pause(false)
	game.rng.seed = 127
	var screen := root.get_visible_rect().size
	var home: Vector3 = game.camera.position
	var width: float = game.camera.size
	var middle = game.field.units[7]
	var distant = game.field.units[8]
	aim_screen(screen * Vector2(0.55,0.35))
	await frames(12)
	expect(not game.observing and game.pan.x > 0 and game.pan.z < 0 and game.pan.length() < 5, "Gentle lead inside the ordinary field of view")
	expect(middle.visible and not distant.visible, "Open ground visible, grass conceals")
	tap(KEY_F6)
	await frames(2)
	expect(game.field.show_hitboxes and not distant.visible, "Debug outlines only on visible subjects")
	await picture("hitboxes")
	tap(KEY_F6)
	aim_screen(screen * Vector2(0.5,0.02))
	await frames(2)
	expect(home.z > game.camera.position.z and game.pan.length() < vertical_lead() * 0.75, "Rifle eases toward the screen edge")
	await frames(60)
	expect(game.observing and middle.visible and not distant.visible, "Rifle aim reveals no hidden subjects")
	expect(game.camera.size == width, "Rifle preserves scale")
	expect(absf(game.pan.length() - 0.96 * vertical_lead()) < 0.02 and not game.extended, "Rifle lead matches cursor distance without optics")
	var focus: Vector3 = game.camera.position
	await frames(30)
	expect(focus.distance_to(game.camera.position) < 0.003, "Fixed mouse has no camera drift")
	observe(true)
	await frames(3)
	expect(game.observing and focus.distance_to(game.camera.position) < 0.003, "Right click does not change aim")
	observe(false)
	await frames(3)
	expect(game.observing and focus.distance_to(game.camera.position) < 0.003, "Right release does not reset the view")
	await aim_along_lane(middle)
	expect(game.shot_trace(0).collider == middle, "Rifle sight can reach 18 m")
	await picture("rifle_ads")
	tap(KEY_3)
	aim_screen(screen * Vector2(0.5,0.02))
	await frames(44)
	expect(game.camera.position.distance_to(focus) < 0.02 and middle.visible, "SMG uses the same lookout as the rifle")
	await aim_along_lane(game.field.units[11])
	expect(game.field.units[11].visible and game.shot_trace(0).collider == game.field.units[11], "SMG reaches exposed 30 m sentry")
	await picture("smg_ads")
	aim_screen(screen * Vector2(0.5,0.01))
	await frames(35)
	tap(KEY_F5)
	await frames(2)
	expect(game.weapon == 4 and game.scoped and not game.extended, "Independent sniper needs time to settle")
	await frames(39)
	var lead: float = game.pan.length()
	expect(not game.extended and game.camera.size == width and absf(lead - 0.98 * vertical_lead()) < 0.02 and not distant.visible, "Ordinary lead without sniper reach at tick 41")
	await frames(1)
	expect(game.extended and game.sight_range() == 60 and game.camera.size == width and game.camera.position.z < home.z, "4× starts panning at fixed width on tick 42")
	await frames(4)
	expect(game.extended and game.sight_angle() == 60 and distant.visible, "Still sniper narrows view and sees through grass")
	var speed := 22.0 * smoothstep(0.65, 1.0, 0.98)
	expect(absf(game.pan.length() - lead - speed * 5 / 60) < 0.01, "Five ticks of steering from ordinary lead")
	# The shot uses the last rendered view. Sample after physics, before the next camera step.
	await process_frame
	var aim_error: Vector2 = game.camera.unproject_position(game.aim) - game.reticle()
	print("Pan cursor error in viewport pixels: ", aim_error)
	# Fractional viewport scaling can round the project/unproject round trip.
	expect(aim_error.length() < 0.5, "Cursor and shot agree within half a pixel during pan")
	await frames(310)
	focus = game.camera.position
	await frames(24)
	expect(game.camera.position.distance_to(focus) < 0.01 and absf(game.pan.length() - scope_limit(60)) < 0.01,
		"4× stops with 60 m inside the parked zone")
	await track(distant.avatar.head_center())
	expect(distant.visible and game.shot_trace(0).collider == distant, "Grass target visible and reachable from spawn")
	await picture("scope_ads")
	await physics_frame
	var held: Vector3 = game.pan
	aim_screen(screen * 0.5)
	await frames(155)
	expect(game.extended and game.reticle() == game.mouse and game.observing, "Parked centre keeps optics and aimed spread")
	expect(distant.visible and game.pan == held and game.camera.size == width, "Centre cursor holds exact camera position and width")
	for sign_x in [-1,1]:
		aim_screen(screen * Vector2(0.5 + sign_x * 0.49,0.5))
		var before: Vector3 = game.pan
		await frames(2)
		var shift: Vector3 = Vector3.RIGHT * sign_x * speed * 2 / 60
		expect(game.pan.distance_to(before + shift) < 0.01, "Sideways correction preserves forward distance")
		await frames(88 if sign_x < 0 else 178)
		expect((game.camera.position.x - home.x) * sign_x > 26, "Sideways pan towards mouse")
	held = game.pan
	tap(KEY_ESCAPE)
	tap(KEY_C)
	await frames(2)
	expect(game.paused and game.hud.credits and game.pan == held, "Credits accessible and camera frozen while paused")
	await picture("credits")
	await physics_frame
	tap(KEY_C)
	expect(game.paused and not game.hud.credits, "Credits return to control guide")
	tap(KEY_ESCAPE)
	expect(not game.observing, "Pause stops panning")
	tap(KEY_E)
	await frames(2)
	expect(not game.observing and not game.extended and game.field.equipped and game.pan.length() < held.length()
		and game.pan.distance_to(held * exp(-16.0 * 2 / 60)) < 0.01, "Kit clears observation and starts fast return")
	await frames(60)
	expect(game.pan.is_zero_approx() and game.camera.position.is_equal_approx(home), "Equipped kit recentres despite held edge")
	tap(KEY_1)
	game.field.me.down(false)
	await frames(2)
	expect(not game.observing, "Downed cannot pan")
	aim_screen(screen * 0.5)
	tap(KEY_T)
	await frames(4)
	# A hidden enemy must not shorten the grey preview or snap its height.
	# It's still possible to hit a target with unaimed fire.
	var guard = game.field.units[7]
	game.player.position = game.field.BRUSH + Vector3(2,0,11.8)
	guard.position = game.field.BRUSH + Vector3(-0.95,0,0)
	await frames(3)
	await track(guard.avatar.head_center())
	expect(not guard.visible and not game.on_target, "Hidden guard has no aiming hint")
	expect(game.aim.distance_to(guard.avatar.head_center()) > 0.15, "No hidden depth assist")
	game.player.position = game.SPAWN
	guard.position = game.SPAWN + Vector3(0,0,-12)
	var front = game.field.units[2]
	front.position = game.SPAWN + Vector3(0,0,-6)
	await frames(3)
	await track(guard.avatar.body_center())
	expect(game.shot_trace(0).collider == front, "Closer soldier blocks a shot towards another one")
	# Solid barn between the eye and a sentry.
	game.player.position = Vector3(17.6,0,0)
	guard.position = Vector3(17.6,0,-12)
	await frames(38)
	aim_screen(screen * Vector2(0.5,0.1))
	await frames(35)
	expect(not guard.visible and game.blocked and not game.on_target, "Barn blocks sight and barrel")
	aim_screen(screen * 0.5)
	tap(KEY_F4)
	await frames(5)
	expect(game.long_range and not game.field and not game.veil.visible, "F4 loads long range")
	tap(KEY_F5)
	aim_screen(screen*Vector2(0.5,0.3))
	await frames(45)
	for i in 5:
		var plate: Vector3 = game.props.plates[i].global_position
		var d := Vector2(plate.x,plate.z-game.SPAWN.z).length()
		expect(absf(d - game.props.LONG_DISTANCES[i]) < 0.01, "Lane length %d" % i)
		await track(plate)
		expect(game.shot_trace(0).collider == game.props.plates[i], "Long range target %d reachable" % i)
	await picture("plate35")
	expect(game.extended and not game.veil.visible, "Steel lane also has sniper reach without field fog")
	game.rng.seed = 127
	shoot(true)
	await frames(76)
	shoot(false)
	expect(game.shots == 1 and game.ammo[4] == 4, "Held sniper trigger only fires once")
	expect(game.hits == 1, "Actual sniper bullet reaches 35m target")
	aim_screen(screen * 0.5)
	tap(KEY_T)
	await frames(4)
	expect(game.long_range and game.hits == 0, "T preserves lane")
	expect(not game.extended and not game.observing, "Restart in dead zone clears pan")
	tap(KEY_SPACE)
	await frames(4)
	expect(game.long_range and game.moving_targets, "Long moving targets")
	var target = game.props.plates[0]
	var start: Vector3 = target.global_position
	key(KEY_D,true)
	for tick in 48:
		aim_screen(game.mouse.lerp(game.camera.unproject_position(target.global_position), 0.15))
		await physics_frame
	expect(target.global_position.distance_to(start) > 0.2 and game.player.position.x > 1.0, "Shooter and target both moving")
	expect(game.shot_trace(0).collider == target, "Zero-spread preview follows a moving plate")
	key(KEY_D,false)
	tap(KEY_SPACE)
	tap(KEY_F4)
	tap(KEY_1)
	aim_screen(screen * 0.5)
	await frames(3)
	expect(not game.long_range and not game.scoped and not game.props.signs[0].visible, "Return to original range")
	for gun in [0, 2]:
		tap(KEY_3 if gun else KEY_1)
		await frames(20)
		var base: float = game.spread
		key(KEY_D,true)
		await frames(12)
		var full_speed: float = game.player.velocity.length()
		expect(game.spread > base and is_equal_approx(full_speed, 5.4 * game.WeaponData.GUNS[gun].speed), "Run and aim penalty")
		shoot(true)
		await frames(5)
		shoot(false)
		expect(game.player.velocity.length() < full_speed, "Movement slows while firing")
		key(KEY_D,false)
		await frames(3)
		expect(game.player.velocity.is_zero_approx() and game.stance_motion > 0, "No skating during recovery")
		await frames(11)
		expect((game.stance_motion <= 0) == (gun == 2), "SMG steadies sooner")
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
	await track(alert.avatar.body_center())
	game.field.started = true
	game.field._alert(alert)
	await frames(27)
	key(KEY_CTRL,true)
	await frames(64)
	expect(alert.fire_delay == 0 and alert.visible and game.field.me.vest == 1, "Crouch behind sandbags, spot the guard and stay protected")
	key(KEY_CTRL,false)
	print("OBSERVATION CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
