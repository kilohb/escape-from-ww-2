extends "res://tests/accuracy_probe.gd"

# Compare first shots with a visible dummy and a fixed, centred camera. Velocity
# feeds spread only. This isolates gun accuracy from tracking and sight range.
const AXES := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

func run() -> void:
	prepare()
	guard.avatar.rotation.y = PI / 2
	print("axis,metres,view,motion,weapon,aim,shots,contacts,heads")
	var heads: Array[int] = []
	for i in AXES.size():
		var offset := Vector3.FORWARD.rotated(Vector3.UP, -i * TAU / 8.0) * 8.0
		await _place(Vector3(0, 0, -22), offset)
		var label := "%s,8,normal,still" % AXES[i]
		_centres(label, "Kar98k")
		heads.append(guard.heads)
		_disk(label)
		_require(guard.heads < heads.back(), label + " offset shots as accurate as centred shots")
	_require(heads.max() - heads.min() <= N * 0.1, "Directional difference over 10 percentage points")

	for gun in ["Kar98k", "MP40", "scope"]:
		game.select_weapon(["Kar98k", "MP40", "scope"].find(gun))
		game.observing = true # Hold the legacy aimed spread constant after each switch.
		for metres in ([20, 35, 40] if game.scoped else [5, 10, 15, 20]):
			await _place(Vector3(0, 0, -1), Vector3.FORWARD * metres)
			var standing_spread := 0.0
			for moving in [false, true]:
				game.player.velocity = Vector3.RIGHT * 4.55 if moving else Vector3.ZERO
				game.stance_motion = float(moving)
				_centres("N,%d,ADS,%s" % [metres, "speed" if moving else "still"], gun)
				if moving:
					_require(game.spread > standing_spread, gun + " no movement penalty")
				else:
					standing_spread = game.spread
	print("AIM PROBE  N=", N, " seed=", SEED, " failures=", failures)
	quit(int(failures > 0))

func _place(start: Vector3, offset: Vector3) -> void:
	game.player.position = start
	player.position = start
	guard.position = start + offset
	field._pose(guard, 0.0)
	game.camera.size = maxf(27.5, offset.length() * root.get_visible_rect().size.aspect())
	game.camera.position = start + offset * 0.5 + Vector3.UP + game.camera.basis.z * 32.0
	await physics_frame

func _centres(label: String, gun: String) -> void:
	for part in ["body", "head"]:
		var target: Vector3 = guard.avatar.head_center() if part == "head" else guard.avatar.body_center()
		_sample_player(label, gun, part + "_center", target, 0.0)
		var ray := game.shot_trace(0)
		_require(ray.collider == guard and ray.get("shape") == int(part == "body"),
			label + " incorrect direct hit on " + part)
		if part == "head":
			_require(game.aim.distance_to(target) < 0.001, label + " wrong head depth")
		elif not game.observing:
			_require(guard.heads <= N * 0.05, label + " excessive headshots on torso")

func _disk(label: String) -> void:
	_reset_counts(guard)
	var cursor := RandomNumberGenerator.new()
	cursor.seed = 42
	var center := game.camera.unproject_position(guard.avatar.head_center())
	var radius := 0.45 * root.get_visible_rect().size.x / game.camera.size
	var drift := 0.0
	for i in N:
		var click := center + Vector2.RIGHT.rotated(cursor.randf() * TAU) * sqrt(cursor.randf()) * radius
		game.mouse = click
		game.ammo[0] = 1
		game.heat = 0
		game.kick = 0
		game._aim_at_cursor(0.0)
		drift = maxf(drift, game.camera.unproject_position(game.aim).distance_to(click))
		game.fire()
	_require(drift < 0.01, label + " aim moved off cursor by %.3f px" % drift)
	_report(label, "Kar98k", "disk", guard)

func _require(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
