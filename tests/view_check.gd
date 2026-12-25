extends "res://tests/observation_check.gd"

# Compare real F7 views at one spawn without changing the target or its hitbox.
func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	await frames(6)
	var enemy = game.field.units[3]
	var spawn: Vector3 = enemy.position
	var head: Vector3 = enemy.avatar.head_center()
	var radius: float = enemy._head.shape.radius
	var original: float = game.camera.size
	var base_scale := 0.0
	for i in 3:
		if i:
			tap(KEY_F7)
		else:
			game.view_notice = 2.5
		await frames(48)
		await track(head)
		var span: float = game.camera.unproject_position(head).distance_to(game.camera.unproject_position(head + Vector3.RIGHT))
		if i == 0:
			base_scale = span
		var ratio: float = 29.0 / [29.0, 35.0, 42.0][i]
		expect(game.view_preset == i and absf(game.camera.size - original / ratio) < 0.01, "F7 field width %d" % i)
		expect(absf(span / base_scale - ratio) < 0.001, "F7 screen scale %d" % i)
		expect(game.player.position == game.SPAWN and enemy.position == spawn, "No actor moves")
		var hit: Dictionary = game.shot_trace(0)
		expect(is_equal_approx(enemy._head.shape.radius, radius) and hit.get("collider") == enemy and hit.shape == 0, "Same head and clear shot")
		expect(game.field.units[11].visible and not game.field.units[8].visible, "F7 preserves open sight and concealment")
		print("View ", "ABC"[i], " screen scale ", span / base_scale, " camera width ", game.camera.size)
		if DisplayServer.get_name() != "headless":
			await process_frame
			await RenderingServer.frame_post_draw
			var file: String = "res://.godot/View%s.jpg" % "ABC"[i]
			if root.get_texture().get_image().save_jpg(file, 0.92) != OK:
				push_error("Could not save " + file)
				quit(1)
				return
		tap(KEY_F5)
		aim_screen(root.get_visible_rect().size * Vector2(0.5, 0.16))
		await frames(50)
		expect(game.extended and absf(game.camera.size - original / ratio) < 0.01, "Sniper keeps selected F7 width")
		await track(game.field.units[8].avatar.head_center())
		hit = game.shot_trace(0)
		expect(hit.get("collider") == game.field.units[8] and hit.shape == 0, "35 metre head reachable from each view")
		var before: Vector3 = game.camera.position
		tap(KEY_1)
		await frames(1)
		expect(not game.extended and before.distance_to(game.camera.position) < 2, "Switching weapon resets spotting before the camera eases back")
		aim_screen(root.get_visible_rect().size * 0.5)
		await frames(42)
		expect(not game.observing and absf(game.camera.size - original / ratio) < 0.01, "Zoom preserved on return")
	tap(KEY_T)
	await frames(4)
	expect(game.view_preset == 2 and game.zoom == 42, "T retains C view")
	tap(KEY_F4)
	await frames(4)
	expect(game.long_range and game.zoom == 42, "C view on long range")
	tap(KEY_F7)
	await frames(48)
	expect(game.view_preset == 0 and game.zoom == 27.5, "F7 returns to original steel lane view")
	tap(KEY_F2)
	await frames(5)
	expect(game.zoom == 29.0, "Original field width restored")
	await zoom_to_limit(MOUSE_BUTTON_WHEEL_DOWN)
	var far = game.field.units[11]
	var concealed = game.field.units[8]
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.28))
	await frames(4)
	expect(game.zoom == game.MAX_VIEW and not game.observing and game.sight_angle() == 120, "120 degree view at full zoom out without aiming")
	expect(far.visible and root.get_visible_rect().has_point(game.camera.unproject_position(far.avatar.head_center())), "30 m exposed silhouette on screen without aiming")
	expect(not concealed.visible, "Grass conceals from ordinary view")
	var beside = game.field.units[2]
	expect(beside.visible and not game.field.units[1].visible, "Only the close side contact is inside the local circle")
	expect(not game.field.units[10].visible, "No far rear contacts")
	await picture("wide_open")
	point(beside.avatar.body_center())
	await frames(4)
	expect(beside.visible and not far.visible, "Turning reveals the side sentry and loses the forward one")
	await track(far.avatar.body_center())
	expect(beside.visible and far.visible, "Turning back keeps the near contact and restores the distant one")
	var hits := [0, 0]
	for slot in 2:
		tap(KEY_2 if slot else KEY_1)
		await track(far.avatar.body_center())
		expect(game.observing and far.visible and game.shot_trace(0).collider == far, "Auto-pan to 30 m line of fire")
		observe(true)
		await frames(4)
		expect(game.shot_trace(0).collider == far, "Right button leaves 30 m line of fire unchanged")
		game.rng.seed = 1939
		var s: float = game.spread
		for n in 1000:
			var ray: Dictionary = game.shot_trace(game.rng.randf_range(-s,s), game.rng.randf_range(-s,s))
			hits[slot] += int(ray.collider == far)
		observe(false)
		await frames(20)
	print("30 m first rounds with angular spread: rifle ", hits[0], "/1000, SMG ", hits[1], "/1000")
	expect(hits[0] > hits[1] * 2 and hits[1] > 0, "SMG can reach 30 m but is less accurate")
	# Same distance as the camouflaged guard, a clear spot to the side.
	concealed.position.x += 3
	await frames(4)
	expect(concealed.visible, "Exposed ground within 45 m")
	concealed.position = game.field.BRUSH
	game.player.position = game.field.BRUSH + Vector3.BACK * 9
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.12))
	await frames(6)
	expect(concealed.visible, "Can detect a nearby sentry in grass without optics")
	await check_limits()
	print("VIEW CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()

func zoom_to_limit(button: MouseButton) -> void:
	for i in 30:
		var scroll := InputEventMouseButton.new()
		scroll.button_index = button
		scroll.pressed = true
		scroll.position = root.get_final_transform() * game.mouse
		Input.parse_input_event(scroll)
		Input.flush_buffered_events()
	await frames(65)

func check_limits() -> void:
	var screen := root.get_visible_rect().size
	aim_screen(screen * Vector2(0.5, 0.02))
	tap(KEY_1)
	tap(KEY_T)
	game.player.position = Vector3(4.25,0,25)
	var near_guard = game.field.units[7]
	var far_guard = game.field.units[11]
	near_guard.position = game.player.position + Vector3.FORWARD * 44
	far_guard.position = game.player.position + Vector3.FORWARD * 46
	for keycode in [KEY_1, KEY_2, KEY_5]:
		tap(keycode)
		await frames(50)
		expect(near_guard.visible and not far_guard.visible and game.sight_range() == 45, "F7 and ordinary weapons keep 44/46 m boundary")
		expect(root.get_visible_rect().has_point(game.camera.unproject_position(near_guard.avatar.head_center())), "44 m target on screen")
		tap(KEY_F7)
	await zoom_to_limit(MOUSE_BUTTON_WHEEL_DOWN)
	expect(game.zoom == game.MAX_VIEW and near_guard.visible and not far_guard.visible, "Zoom out does not extend 45 m")
	await zoom_to_limit(MOUSE_BUTTON_WHEEL_UP)
	expect(game.zoom == 12 and near_guard.visible and not far_guard.visible, "Zoom in does not shorten 45 m")
	near_guard.position.z -= 1
	far_guard.position.z += 0.99
	await frames(2)
	expect(near_guard.visible and not far_guard.visible, "45.00 m included, 45.01 m excluded")
	tap(KEY_T)
	game.player.position = Vector3(4.25,0,25)
	var distant = game.field.units[11]
	distant.position = game.player.position + Vector3.FORWARD * 65
	tap(KEY_4)
	await frames(38)
	expect(not game.extended and not distant.visible, "Sniper cannot immediately reveal 65 m")
	await frames(70)
	expect(game.extended and game.sight_range() == 80 and distant.visible, "Settled sniper reveals 65 m")
	expect(game.player.position.z - game.aim.z > 79.5, "Top edge can aim out to 80 m")
	await track(distant.avatar.head_center())
	expect(game.shot_trace(0).collider == distant and distant.visible, "65 m enemy reachable from the muzzle")
	await picture("sniper65")
	# Resume on the physics tick after the screenshot, before injecting movement.
	await physics_frame
	key(KEY_D, true)
	await frames(1)
	expect(not distant.visible and not game.extended and game.sight_angle() == 120 and game.sight_range() == 45, "First moving frame hides 65 m")
	key(KEY_D, false)
	key(KEY_CTRL, true)
	await frames(38)
	expect(not distant.visible, "Crouching also needs time to settle")
	await frames(8)
	expect(game.extended and distant.visible, "Stationary crouch regains sniper range")
	key(KEY_CTRL, false)
	tap(KEY_X)
	key(KEY_D, true)
	await frames(2)
	expect(game.avatar.crawling and not game.extended, "Crawling immediately cancels long view")
	key(KEY_D, false)
	await frames(45)
	expect(game.extended, "Stationary prone stance can settle")
