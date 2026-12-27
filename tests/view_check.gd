extends "res://tests/observation_check.gd"

# Exercise the actual input path. Even a wheel event at the edge must not initiate a pan.
func check_locked() -> void:
	var focus: Vector3 = game.camera.position
	var pointer: Vector2 = game.mouse
	for button in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		var scroll := InputEventMouseButton.new()
		scroll.button_index = button
		scroll.pressed = true
		scroll.position = root.get_final_transform() * Vector2.ONE
		Input.parse_input_event(scroll)
		Input.flush_buffered_events()
		await frames(3)
		expect(game.mouse == pointer and game.camera.size == 45, "Wheel %d ignored" % button)
	tap(KEY_F7)
	await frames(20)
	expect(game.camera.size == 45 and game.camera.position.distance_to(focus) < 0.01, "F7 cannot alter framing")

func check_render_pan(screen: Vector2) -> void:
	aim_screen(screen * Vector2(1, 0.5))
	# One fifth of a second of render frames with no intervening physics tick.
	for hz in [60, 120, 240]:
		game.pan = Vector3.ZERO
		for i in hz / 5:
			game._process(1.0 / hz)
		expect(absf(game.pan.x - 10.5 * (1 - exp(-2.2))) < 0.001, "Same exponential lead at %d Hz" % hz)
		game.select_weapon(4)
		game.stance_motion = 0
		var initial: float = game.pan.x
		for i in 3 * hz / 5:
			game._process(1.0 / hz)
		expect(absf(game.pan.x - initial - 22 * 0.6) < 0.001, "Scope capped at 22 m/s at %d Hz" % hz)
		initial = game.pan.x
		game.stance_motion = 1
		for i in 3 * hz / 20:
			game._process(1.0 / hz)
		expect(absf(game.pan.x - initial * exp(-2.4)) < 0.001, "Scope recentres at %d Hz" % hz)
		game.select_weapon(0)
	game.pan = Vector3.ZERO
	game._move_camera(1.0)
	expect(absf(game.pan.x + 22.5 - 33.0) < 0.001, "Side reach is 33 m")
	aim_screen(screen * Vector2(0.60, 0.0))
	game._move_camera(1.0)
	var feet: Vector2 = game.camera.unproject_position(game.marker.position)
	expect(feet.y < screen.y - 70, "Off-centre lead keeps the boots above the item and armour text")
	aim_screen(screen * 0.5)
	game._move_camera(1.0)

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	var screen := root.get_visible_rect().size
	var home: Vector3 = game.camera.position
	check_render_pan(screen)
	aim_screen(screen * Vector2(0.5,0.28))
	await frames(48)
	print("Framing ", root.size, " viewport ", screen, " camera width ", game.camera.size)
	expect(game.camera.size == 45 and root.get_visible_rect().has_point(game.camera.unproject_position(game.player.position)), "Fixed width with player in main view")
	expect(absf(game.pan.length() - 0.44 * vertical_lead()) < 0.01, "44 percent mouse travel gives 44 percent lead")
	await check_locked()
	var enemy = game.field.units[3]
	var spawn: Vector3 = enemy.position
	var radius: float = enemy._head.shape.radius
	await track(enemy.avatar.head_center())
	expect(game.player.position == game.SPAWN and enemy.position == spawn, "No actor moves")
	var hit: Dictionary = game.shot_trace(0)
	expect(is_equal_approx(enemy._head.shape.radius, radius) and hit.get("collider") == enemy and hit.shape == 0, "Same head and clear shot")
	expect(game.field.units[11].visible and not game.field.units[8].visible, "Open sight and concealment")
	tap(KEY_F5)
	aim_screen(screen * Vector2(0.5, 0.176))
	await frames(60)
	expect(not game.extended and game.sight_range() == 38 and absf(game.pan.z + 0.648 * vertical_lead()) < 0.01, "Ordinary lead inside the steering band")
	aim_screen(screen * Vector2(0.5, 0.175))
	await frames(30)
	var lead: float = game.pan.length()
	expect(not game.extended and absf(lead - 0.65 * vertical_lead()) < 0.01, "Extent 0.65 still uses ordinary lead")
	aim_screen(screen * Vector2(0.5, 0.125))
	await frames(30)
	var trim := 22.0 * smoothstep(0.65, 1.0, 0.75) * 0.5
	expect(game.extended and absf(game.pan.length() - lead - trim) < 0.01, "Gentle steering moves about two metres in half a second")
	var sentry = game.field.units[11]
	var original: Vector3 = sentry.position
	sentry.position = game.SPAWN + Vector3.FORWARD * 40
	await track(sentry.avatar.head_center())
	expect(game.player.position == game.SPAWN and game.camera.size == 45 and game.shot_trace(0).collider == sentry,
		"Aim at 40 m directly from spawn without moving or zooming")
	sentry.position = original
	await track(game.field.units[8].avatar.head_center())
	hit = game.shot_trace(0)
	expect(hit.get("collider") == game.field.units[8] and hit.shape == 0, "35 metre head reachable")
	var before_switch: Vector3 = game.pan
	aim_screen(screen * 0.5)
	tap(KEY_2)
	await frames(1)
	expect(game.weapon == 6 and not game.extended and game.sight_range() == 38
		and game.pan.distance_to(before_switch * exp(-11.0/60)) < 0.001, "Switch drops long sight and starts an exponential return")
	await frames(230)
	expect(not game.observing and game.camera.size == 45 and game.camera.position.is_equal_approx(home), "Return to fixed centre and width")
	game.select_weapon(0)
	tap(KEY_T)
	await frames(4)
	expect(game.camera.size == 45, "T retains fixed width")
	tap(KEY_F4)
	await frames(4)
	expect(game.long_range and game.camera.size == 45, "Long steel lane uses fixed width")
	await check_locked()
	tap(KEY_F2)
	await frames(5)
	var far = game.field.units[11]
	var concealed = game.field.units[8]
	aim_screen(screen * Vector2(0.5,0.28))
	await frames(4)
	expect(game.camera.size == 45 and not game.observing and game.sight_angle() == 120, "Field uses fixed width and normal sight")
	expect(far.visible, "30 m exposed silhouette detected even outside the main view")
	expect(not concealed.visible, "Grass conceals from ordinary view")
	var beside = game.field.units[2]
	expect(beside.visible and not game.field.units[1].visible, "Only the close side contact is inside the local circle")
	expect(not game.field.units[10].visible, "No far rear contacts")
	await picture("wide_open")
	point(beside.avatar.body_center())
	await frames(4)
	expect(beside.visible and not far.visible, "Turning reveals the side sentry and loses the forward one")
	await aim_along_lane(far)
	expect(beside.visible and far.visible, "Turning back keeps the near contact and restores the distant one")
	var hits := [0, 0]
	for slot in 2:
		tap(KEY_3 if slot else KEY_1)
		await aim_along_lane(far)
		await frames(28)
		expect(not game.extended and far.visible and game.shot_trace(0).collider == far, "Level shot reaches 30 m with ordinary lead")
		observe(true)
		await frames(4)
		expect(game.shot_trace(0).collider == far, "Right button leaves 30 m line of fire unchanged")
		game.rng.seed = 1939
		var contact: Dictionary = game.shot_trace(0)
		for n in 1000:
			var ray: Dictionary = game.field.trial_shot(contact, game.origin, true)
			hits[slot] += int(ray.collider == far)
		observe(false)
		await frames(20)
	print("30 m first rounds: rifle ", hits[0], "/1000, SMG ", hits[1], "/1000")
	expect(hits[0] > hits[1] * 2 and hits[1] > 0, "SMG can reach 30 m but is less accurate")
	# Same distance as the camouflaged guard, a clear spot to the side.
	concealed.position.x += 3
	await frames(4)
	expect(concealed.visible, "Exposed ground within 38 m")
	concealed.position = game.field.BRUSH
	game.player.position = game.field.BRUSH + Vector3.BACK * 9
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.12))
	await frames(6)
	expect(concealed.visible, "Can detect a nearby sentry in grass without optics")
	await check_limits()
	print("VIEW CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()

func hold_at_limit(guard, direction: Vector3) -> void:
	var screen := root.get_visible_rect().size
	var start: Vector3 = game.player.position
	guard.position = start + direction * 38
	aim_screen(screen * (Vector2(0.5, 0.5) + Vector2(direction.x, direction.z) * 0.49))
	await frames(110)
	var focus: Vector3 = game.camera.position
	var player_pixel: Vector2 = game.camera.unproject_position(start)
	var head: Vector2 = game.camera.unproject_position(guard.avatar.head_center())
	# Headless square viewports show more ground vertically than 16:9.
	expect(guard.visible and (screen.aspect() < 1.5 or not root.get_visible_rect().has_point(head)), "Spotting at 38 m is independent of framing")
	var reach := 10.5 if direction.x else vertical_lead()
	expect(root.get_visible_rect().grow(-36).has_point(player_pixel) and absf(game.pan.dot(direction) - 0.98 * reach) < 0.01, "Player fits at every edge")
	expect(game.hud.find_children("*", "SubViewport", true, false).is_empty(), "No player picture-in-picture while looking away")
	await frames(30)
	expect(game.player.position == start and game.marker.position == start, "Held cursor cannot move player or ring")
	expect(game.camera.size == 45 and focus == game.camera.position, "Held aim stays at 45 m without drift")
	aim_screen(screen * (Vector2(0.5, 0.5) + Vector2(direction.x, direction.z) * 0.46))
	await frames(42)
	expect(absf(game.pan.dot(direction) - 0.92 * reach) < 0.01, "Small cursor corrections give proportional lead")
	await picture("limit_%d_%d" % [direction.x, direction.z])

func check_limits() -> void:
	var screen := root.get_visible_rect().size
	aim_screen(screen * Vector2(0.5, 0.02))
	game.select_weapon(0)
	tap(KEY_T)
	game.player.position = Vector3(4.25,0,25)
	var near_guard = game.field.units[7]
	var far_guard = game.field.units[11]
	near_guard.position = game.player.position + Vector3.FORWARD * 37
	far_guard.position = game.player.position + Vector3.FORWARD * 39
	for gun in [0, 1, 2, 3, 5, 6, 7, 8, 10, 11]:
		game.select_weapon(gun)
		await frames(65)
		expect(game.weapon == gun and near_guard.visible and not far_guard.visible and game.sight_range() == 38, "Gun %d keeps 37/39 m boundary" % gun)
		var centre: Vector2 = game.camera.unproject_position(game.player.position + Vector3.UP * game.avatar.STANDING_BORE)
		expect(not game.extended and absf(game.pan.z + vertical_lead() * 0.96) < 0.01 and centre.y > screen.y * 0.5, "Ordinary weapons look ahead at fixed zoom")
		await check_locked()
	near_guard.position.z -= 1
	far_guard.position.z += 0.99
	await frames(2)
	expect(near_guard.visible and not far_guard.visible, "38.00 m included, 38.01 m excluded")
	await hold_at_limit(near_guard, Vector3.FORWARD)
	# Use a separate lane so the shooter cannot overlap the previous 38 m guard.
	game.player.position = Vector3(7,0,-20)
	await hold_at_limit(near_guard, Vector3.BACK)
	for dir in [Vector3.RIGHT, Vector3.LEFT]:
		game.player.position = Vector3(0,0,-19) - dir * 23.0
		await hold_at_limit(near_guard, dir)
	var start_pan: Vector3 = game.pan
	aim_screen(screen * Vector2(0.01, 0.99))
	await frames(1)
	expect(game.pan.distance_to(start_pan) < 2.0, "Diagonal input starts smoothly")
	await frames(85)
	var corner := Vector3(-22.5, 0, 22.5 / (screen.aspect() * sin(deg_to_rad(52.0))))
	var extra := maxf(0, 33 - corner.length())
	expect(game.pan.distance_to(corner.normalized() * extra * 0.98) < 0.001, "No excess diagonal reach even on square viewports")
	var pan: Vector3 = game.pan
	aim_screen(screen * Vector2(0.90, 0.5))
	shoot(true)
	shoot(false)
	await frames(1)
	expect(game.kick > 0 and game.pan == pan, "Click holds the view even when the cursor moves")
	await frames(85)
	pan = game.pan
	var start: Vector3 = game.player.position
	key(KEY_A, true)
	await frames(12)
	key(KEY_A, false)
	expect(game.player.position.x < start.x and game.pan.is_equal_approx(pan), "Camera follows moving player without drifting")
	expect(game.marker.position.distance_to(game.player.position) < 0.1 and game.player.is_physics_interpolated_and_enabled(), "Player and ring stay within one physics step")
	aim_screen(screen * 0.5)
	await frames(90)
	expect(root.get_visible_rect().grow(-110).has_point(game.camera.unproject_position(game.player.position)) and game.pan.is_zero_approx(), "Player returns clear of the edges")
	aim_screen(screen * Vector2(0.5, 0.01))
	tap(KEY_T)
	game.player.position = Vector3(4.25,0,25)
	var distant = game.field.units[11]
	distant.position = game.player.position + Vector3.FORWARD * 50
	game.select_weapon(9)
	await frames(32)
	expect(game.weapon == 9 and not game.extended and not distant.visible, "2× takes 0.55 s to settle")
	await frames(1)
	expect(game.extended and game.sight_range() == 50 and game.switch_time > 0, "2× sight settles before the draw lock expires")
	await frames(180)
	expect(distant.visible and absf(game.pan.length() - scope_limit(50)) < 0.01, "2× spots 50 m at maximum pan")
	distant.position.z -= 0.01
	await frames(2)
	expect(not distant.visible, "2× excludes 50.01 m")
	distant.position = game.player.position + Vector3.FORWARD * 60
	tap(KEY_5)
	await frames(41)
	expect(not game.extended and not distant.visible, "4× cannot immediately reveal 60 m")
	for tick in 150:
		await frames(1)
		if game.pan.length() >= 48.0:
			break
	var over: Vector3 = game.pan
	aim_screen(screen * Vector2(0.5, 0.875))
	await frames(12)
	var parked: Vector3 = game.pan
	expect(absf(parked.z - over.z - 22.0 * smoothstep(0.65, 1.0, 0.75) * 0.2) < 0.01, "Reverse gently after overshooting without touching the edge")
	expect(parked.length() >= 47 and parked.length() < 48, "Sniper parks between the two targets")
	for metres in [40, 55, 40]:
		distant.position = game.player.position + Vector3.FORWARD * metres
		point(distant.avatar.head_center())
		await frames(55)
		expect(game.pan == parked and game.extended and game.sight_range() == 60 and game.sight_angle() == 60,
			"Camera stays parked with long sight while aiming at %d m" % metres)
		expect(distant.visible and game.shot_trace(0).collider == distant, "Aim inward at %d m without losing the target" % metres)
		await picture("sniper_parked_%d" % metres)
	distant.position = game.player.position + Vector3.FORWARD * 60
	aim_screen(screen * Vector2(0.5, 0.01))
	await frames(115)
	expect(game.extended and game.sight_range() == 60 and distant.visible, "Settled sniper reveals 60 m")
	expect(game.hud.find_children("*", "SubViewport", true, false).is_empty(), "No player picture-in-picture in sniper view")
	expect(game.camera.size == 45, "Settled scope keeps fixed width")
	expect(game.player.position.z - game.aim.z > 59.5, "Top edge can aim out to 60 m")
	await track(distant.avatar.head_center())
	expect(game.shot_trace(0).collider == distant and distant.visible, "60 m enemy reachable from the muzzle")
	await picture("sniper60")
	# A sidestep puts a target at exactly 60 m out of range. Leave room
	# to isolate movement and crouch from the radial range check above.
	distant.position.z += 1
	# Resume on the physics tick after the screenshot, before injecting movement.
	await physics_frame
	var held: Vector3 = game.pan
	key(KEY_D, true)
	await frames(1)
	expect(not distant.visible and not game.extended and game.sight_angle() == 120 and game.sight_range() == 38, "First moving frame hides 59 m")
	expect(game.camera.size == 45 and game.pan.distance_to(held * exp(-16.0/60)) < 0.001, "First step begins fast return")
	await frames(8)
	expect(game.pan.distance_to(held * exp(-2.4)) < 0.001 and game.pan.length() < held.length() * 0.1, "Moving closes over 90 percent of scope travel in 0.15 s")
	key(KEY_D, false)
	key(KEY_CTRL, true)
	await frames(38)
	expect(not distant.visible and game.camera.size == 45, "Crouching also needs time to settle")
	aim_screen(screen * 0.5)
	await frames(190)
	expect(not game.extended and game.pan.is_zero_approx(), "Settling after movement does not restore the previous lock")
	aim_screen(screen * Vector2(0.5, 0.01))
	await frames(2)
	expect(game.extended and distant.visible, "Stationary crouch regains sniper range")
	key(KEY_CTRL, false)
	tap(KEY_X)
	key(KEY_D, true)
	await frames(2)
	expect(game.avatar.crawling and not game.extended, "Crawling immediately cancels long view")
	key(KEY_D, false)
	await frames(45)
	expect(game.extended, "Stationary prone stance can settle")
	tap(KEY_T)
	game.player.position = Vector3(-20,0,25)
	distant = game.field.units[11]
	distant.position = game.player.position + Vector3(36,0,-48)
	await frames(60)
	await track(distant.avatar.head_center())
	expect(game.extended and distant.visible and game.shot_trace(0).collider == distant, "60 m diagonal contact visible and reachable")
	expect(Rect2(screen * 0.175, screen * 0.65).has_point(game.mouse), "60 m reticle inside the parked zone")
	await picture("sniper60_diagonal")
	distant.position.z -= 0.02
	await frames(3)
	expect(not distant.visible, "Just beyond 60 m hidden")
	held = game.pan
	aim_screen(screen * Vector2(0.03, 0.5))
	shoot(true)
	shoot(false)
	await frames(1)
	expect(game.kick > 0 and game.pan == held, "Sniper tap locks the shot even in the steering band")
