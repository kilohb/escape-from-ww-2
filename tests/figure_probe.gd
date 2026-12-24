extends "res://tests/accuracy_probe.gd"

# Test just the proposed target silhouettes. Shooting code and shooter are unchanged.
const Study := preload("res://tests/figure_study.gd")
const CURSOR_RADIUS := 0.45

func run() -> void:
	prepare()
	print("variant,direction,aim,shots,contacts,heads")
	for index in 3:
		if index != 0:
			field.units.clear()
			guard.free()
			guard = Target.new()
			field.add_child(guard)
			guard.setup("enemy", 1)
			field.units.append(guard)
		guard.avatar.rotation.y = PI / 2
		field._pose(guard, 0.0)
		Study._shape(guard.avatar, Study.HEAD[index], Study.WIDTH[index])
		guard._head.shape.radius = 0.345 * Study.HEAD[index]
		for direction in [Vector3.FORWARD, Vector3.RIGHT]:
			game.player.position = Vector3(9, 0, 5.5) if direction == Vector3.FORWARD else Vector3(-6, 0, -8)
			player.position = game.player.position
			game._move_camera(1.0)
			guard.position = player.position + direction * 8.0
			guard.sync_pose()
			await physics_frame
			var variant := ["A","B","C"][index] as String
			var axis := "up" if direction == Vector3.FORWARD else "right"
			for precise in [true, false]:
				_test_aim(variant, axis, precise)
	print("FIGURE PROBE  N=", N, " seed=", SEED, " failures=", failures)
	quit(0 if failures == 0 else 1)

func _test_aim(variant: String, axis: String, precise: bool) -> void:
	_reset_counts(guard)
	var cursor := RandomNumberGenerator.new()
	cursor.seed = 42
	var center := game.camera.unproject_position(guard.avatar.head_center())
	var pixels := root.get_visible_rect().size.x / game.camera.size
	for i in N:
		var offset := Vector2.RIGHT.rotated(cursor.randf() * TAU) * sqrt(cursor.randf())
		game.mouse = center if precise else center + offset * pixels * CURSOR_RADIUS
		game.ammo[0] = 1
		game.kick = 0
		game.heat = 0
		game._aim_at_cursor(0.0)
		game.fire()
	_report(variant, axis, "center" if precise else "disk", guard)
