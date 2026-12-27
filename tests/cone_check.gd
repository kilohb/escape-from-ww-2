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
	await check_smoke(scout)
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
	var roof := Vector3(16.6, 3.2, -6.5)
	var daylight := brightness(roof)
	aim_screen(root.get_visible_rect().size * Vector2(0.60, 0.5))
	await frames(24)
	expect(not scout.visible and game.sight_direction().dot(roof - game.player.position) < 0, "Roof behind player, sentry still hidden")
	if DisplayServer.get_name() != "headless":
		var dim := brightness(roof)
		print("Roof shaded / clear: ", dim, " / ", daylight)
		expect(dim > daylight * 0.90, "Roof retains daylight outside sight")
	game.player.position = Vector3(24,0,-10)
	await frames(4)
	await track(scout.avatar.body_center())
	expect(scout.visible, "Open side of the same house reveals sentry")
	await picture("house_side")
	if DisplayServer.get_name() != "headless":
		var lit := brightness(sample)
		print("House ground shaded / clear: ", shaded, " / ", lit)
		expect(shaded < lit * 0.80 and shaded > lit * 0.60, "Charcoal house shadow preserves ground detail")

func check_smoke(scout) -> void:
	var start := Vector3(-15, 0, -19)
	game.player.position = start
	scout.position = start + Vector3.RIGHT * 24
	aim_screen(root.get_visible_rect().size * Vector2(0.95, 0.5))
	await frames(75)
	await picture("smoke_clear")
	var behind := start + Vector3(21, 0, -2)
	var beside := start + Vector3(16, 0, 10)
	var clear := brightness(behind)
	var flank := brightness(beside)
	expect(scout.visible, "Open lane before smoke")
	game.field.thrower._smoke(start + Vector3(12, 0.11, 0))
	await frames(55)
	expect(scout.visible, "Bloom has no early shadow")
	await frames(12)
	var mask: PackedVector4Array = game.shade.get_shader_parameter("smokes")
	var cuts: PackedVector4Array = game.shade.get_shader_parameter("cuts")
	expect(not scout.visible and mask.size() == 8 and mask[0] == Vector4(-3, -19, 4.5, 0.11) and mask[1] == Vector4.ZERO
		and cuts.size() == 8 and cuts[0] == Vector4.ZERO,
		"One live cloud masks the same sector as player sight")
	await picture("smoke_sight")
	if DisplayServer.get_name() != "headless":
		var shaded := brightness(behind)
		print("Smoke ground shaded / clear: ", shaded, " / ", clear)
		expect(shaded < clear * 0.80 and shaded > clear * 0.60, "Smoke casts the same charcoal shade as solid cover")
		expect(absf(brightness(beside) - flank) < 0.025, "Outside the smoke fan, daylight stays unchanged")
	await frames(660)
	mask = game.shade.get_shader_parameter("smokes")
	expect(scout.visible and mask[0] == Vector4.ZERO, "Expired cloud clears the mask and restores sight")

func check_range_fade() -> void:
	# At fixed width only the sniper can show the far edge of the sight mask.
	tap(KEY_5)
	aim_screen(root.get_visible_rect().size * Vector2(0.01,0.5))
	await frames(325)
	var levels: Array[float] = []
	for x in [11.6, 13.1, 13.7]:
		# Sample sunlit road, not the dark conifer that the grey mask lightens.
		game.player.position = Vector3(x,0,-21.65)
		await frames(3)
		await picture("range_fade_%.1f" % x)
		levels.append(brightness(Vector3(-48,0,-21.65)))
	print("Ground at 59.6 / 61.1 / 61.7 m: ", levels)
	expect(levels[0] > levels[1] and levels[1] > levels[2] and levels[2] < levels[0] * 0.95, "Gradual dimming beyond the spotting boundary")

func brightness(at: Vector3) -> float:
	if DisplayServer.get_name() == "headless":
		return 0.0
	var pixel := Vector2i(root.get_final_transform() * game.camera.unproject_position(at))
	var image := root.get_texture().get_image()
	expect(Rect2i(Vector2i.ZERO, image.get_size()).grow(-4).has_point(pixel), "Ground sample inside viewport")
	var patch := image.get_region(Rect2i(pixel - Vector2i(4,4), Vector2i(9,9)))
	patch.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	return patch.get_pixel(0,0).get_luminance()
