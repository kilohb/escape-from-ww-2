extends "res://tests/observation_check.gd"

# Capture real F7 views at one spawn. Keep the world, target and zoomed optic fixed.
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
	var optical_width := 0.0
	var original: float = game.camera.size
	var base_scale := 0.0
	for i in 3:
		if i:
			tap(KEY_F7)
		else:
			game.view_notice = 2.5
		await frames(48)
		point(head)
		await frames(4)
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
			var file: String = "res://art/View%s.jpg" % "ABC"[i]
			if root.get_texture().get_image().save_jpg(file, 0.92) != OK:
				push_error("Could not save " + file)
				quit(1)
				return
		tap(KEY_F5)
		aim_screen(root.get_visible_rect().size * Vector2(0.5, 0.16))
		observe(true)
		await frames(41)
		if i == 0:
			optical_width = game.camera.size
		expect(is_equal_approx(game.camera.size, optical_width), "Same magnification at full scope")
		await track(game.field.units[8].avatar.head_center())
		hit = game.shot_trace(0)
		expect(hit.get("collider") == game.field.units[8] and hit.shape == 0, "35 metre head reachable from each view")
		if i == 0:
			observe(false)
		else:
			tap(KEY_F5 if i == 1 else KEY_2)
		await frames(1)
		expect(game.camera.size > optical_width and game.camera.size - optical_width < 0.5, "No snap on release, removal or switch")
		await frames(17)
		expect(not game.lens.visible and absf(game.camera.size - original / ratio) < 0.01, "View restored after lowering scope")
		if game.scoped:
			tap(KEY_F5)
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
	for i in 20:
		var scroll := InputEventMouseButton.new()
		scroll.button_index = MOUSE_BUTTON_WHEEL_DOWN
		scroll.pressed = true
		scroll.position = root.get_final_transform() * root.get_visible_rect().size * 0.5
		Input.parse_input_event(scroll)
		Input.flush_buffered_events()
	await frames(55)
	var far = game.field.units[11]
	var concealed = game.field.units[8]
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.25))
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
	point(far.avatar.body_center())
	await frames(4)
	expect(beside.visible and far.visible, "Turning back keeps the near contact and restores the distant one")
	var hits := [0, 0]
	for slot in 2:
		tap(KEY_2 if slot else KEY_1)
		point(far.avatar.body_center())
		await frames(4)
		expect(not game.observing and far.visible and game.shot_trace(0).collider == far, "Unaimed 30 m line of fire")
		observe(true)
		await frames(30)
		await track(far.avatar.body_center())
		expect(game.shot_trace(0).collider == far, "30 m aimed line of fire")
		game.rng.seed = 1939
		var s: float = game.spread
		for n in 1000:
			var ray: Dictionary = game.shot_trace(game.rng.randf_range(-s,s), game.rng.randf_range(-s,s))
			hits[slot] += int(ray.collider == far)
		observe(false)
		await frames(20)
	print("30 m first rounds ADS: rifle ", hits[0], "/1000, SMG ", hits[1], "/1000")
	expect(hits[0] > hits[1] * 2 and hits[1] > 0, "SMG can reach 30 m but is less accurate")
	# Same distance as the camouflaged guard, a clear spot to the side.
	concealed.position.x += 3
	await frames(4)
	expect(concealed.visible, "No fixed spotting distance on exposed ground")
	concealed.position = game.field.BRUSH
	game.player.position = game.field.BRUSH + Vector3.BACK * 9
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.12))
	await frames(6)
	expect(concealed.visible, "Can detect a nearby sentry in grass without optics")
	print("VIEW CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
