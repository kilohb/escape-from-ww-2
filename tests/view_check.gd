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
		expect(game.sight_range() == 13.0 and not game.field.units[8].visible, "No additional spotting range")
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
	print("VIEW CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
