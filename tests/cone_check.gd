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
	game.zoom = game.MAX_VIEW
	await frames(56)
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.28))
	for degrees in [80,120,140]:
		game.angle = float(degrees)
		await frames(4)
		var f = game.field
		expect(f.units[11].visible and not game.observing, "Forward unassisted 30 m")
		expect(not f.units[2].visible and not f.units[10].visible, "Neither side nor behind")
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
	print("CONE CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
