extends "res://tests/observation_check.gd"

# Only the comparison fixture changes the angle between frames.
class Preview extends "res://range.gd":
	var angle := 80.0
	func sight_angle() -> float:
		return angle

func run() -> void:
	game = Preview.new()
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	await frames(5)
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.28))
	for degrees in [80,120,140]:
		game.angle = float(degrees)
		await frames(4)
		var f = game.field
		expect(f.units[11].visible and not game.observing, "Forward unassisted 30 m")
		expect(f.units[2].visible and not f.units[10].visible, "Near side visible, far rear hidden")
		expect(f.units[9].visible == (degrees >= 120), "Left approach 59 degrees")
		expect(not f.units[8].visible, "Grass remains concealed")
		await picture("angle_%d" % degrees)
		var sentry = f.units[9]
		var before: Vector3 = sentry.position
		sentry.position = game.SPAWN + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(65)) * 6
		await frames(2)
		expect(sentry.visible == (degrees == 140), "65 degree side approach")
		point(sentry.avatar.body_center())
		await frames(3)
		expect(sentry.visible, "Turn towards side approach")
		sentry.position = before
		aim_screen(root.get_visible_rect().size * Vector2(0.5,0.28))
	game.angle = 120.0
	await frames(52)
	await picture("local_sight")
	var scout = game.field.units[9]
	scout.position = game.SPAWN + Vector3.BACK * 3.75
	await frames(3)
	expect(scout.visible, "Within 3.8 m straight behind")
	scout.position.z += 0.1
	await frames(3)
	expect(not scout.visible, "Beyond 3.8 m straight behind")
	# Two points around one corner of the south house, within the close circle.
	var house := Transform3D(Basis(Vector3.UP, 0.09), Vector3(-2,0,12.9))
	game.player.position = house * Vector3(3.6,0,0)
	scout.position = house * Vector3(1.25,0,2.55)
	await frames(4)
	expect(not scout.visible and scout.position.distance_to(game.player.position) < 3.8, "No proximity reveal through a house")
	game.player.position = house * Vector3(3.6,0,2.6)
	await frames(4)
	expect(scout.visible, "Rounding a corner restores nearby sight")
	await check_shadow(scout)
	if DisplayServer.get_name() != "headless":
		await check_range_fade()
	print("CONE CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()

func check_shadow(scout) -> void:
	# Same patch of ground behind the rotated eastern house, then around its side.
	game.player.position = Vector3(17.6,0,-1.8)
	scout.position = Vector3(17.6,0,-12.5)
	await frames(48)
	await track(scout.avatar.body_center())
	expect(not scout.visible and game.blocked, "House hides sentry and blocks shot")
	await picture("house_shadow")
	var sample := Vector3(18.95,0,-14.1)
	var shaded := brightness(sample)
	game.player.position = Vector3(24,0,-10)
	await frames(4)
	await track(scout.avatar.body_center())
	expect(scout.visible, "Open side of the same house reveals sentry")
	await picture("house_side")
	if DisplayServer.get_name() != "headless":
		var lit := brightness(sample)
		print("House ground shaded / clear: ", shaded, " / ", lit)
		expect(shaded < lit * 0.75 and shaded > lit * 0.15, "Blind ground dimmed without a blackout")

func check_range_fade() -> void:
	# At fixed width only the sniper can show the far edge of the sight mask.
	tap(KEY_5)
	aim_screen(root.get_visible_rect().size * Vector2(0.01,0.5))
	await frames(325)
	var levels: Array[float] = []
	for x in [27.6, 29.1, 29.7]:
		game.player.position = Vector3(x,0,-19)
		await frames(3)
		await picture("range_fade_%.1f" % x)
		levels.append(brightness(Vector3(-52,0,-19)))
	print("Ground at 79.6 / 81.1 / 81.7 m: ", levels)
	expect(levels[0] > levels[1] and levels[1] > levels[2] and levels[2] < levels[0] * 0.75, "Gradual dimming beyond the spotting boundary")

func brightness(at: Vector3) -> float:
	if DisplayServer.get_name() == "headless":
		return 0.0
	var pixel := Vector2i(root.get_final_transform() * game.camera.unproject_position(at))
	var image := root.get_texture().get_image()
	expect(Rect2i(Vector2i.ZERO, image.get_size()).grow(-4).has_point(pixel), "Ground sample inside viewport")
	var patch := image.get_region(Rect2i(pixel - Vector2i(4,4), Vector2i(9,9)))
	patch.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	return patch.get_pixel(0,0).get_luminance()
