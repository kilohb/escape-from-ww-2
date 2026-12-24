extends "res://tests/observation_check.gd"

# Compare a fixed, exposed target with the expected sequence of one roll per shot.
func lane(metres: float, chance: float) -> void:
	var f = game.field
	var target = f.units[7]
	target.position = game.SPAWN + Vector3.FORWARD * metres
	await frames(4)
	var aim: Vector3 = target.avatar.body_center()
	game.aim_dir = game.origin.direction_to(aim)
	var centre: Dictionary = game.shot_trace(0)
	expect(centre.collider == target, "Clear lane at %d m" % metres)
	expect(is_equal_approx(f.trial_chance(metres, true), chance), "Rifle calibration %d m" % metres)
	var sample := RandomNumberGenerator.new()
	sample.seed = 1939
	game.rng.seed = sample.seed
	var contacts := 0
	var expected := 0
	var different := 0
	for i in 1000:
		var result: Dictionary = f.trial_shot(centre, game.origin, true)
		var landed: bool = result.collider == target
		var predicted := sample.randf() < chance
		contacts += int(landed)
		expected += int(predicted)
		different += int(landed != predicted)
	print("F8 rifle ", metres, " m  ", contacts, "/1000, predicted ", expected)
	expect(different == 0 and absf(contacts - chance * 1000) < 50, "One roll, no second scatter")
	expect(game.rng.state == sample.state, "No extra draws, no streak protection")
	var guard: Dictionary = {"position": f.me.avatar.body_center(), "collider": f.me, "shape": 1}
	var counter := 0
	for i in 1000:
		var reply: Dictionary = f.trial_shot(guard, target.avatar.head_center(), false)
		counter += int(reply.collider == f.me)
	expect(absf(counter - chance * 1000) < 50, "Same odds for sentries on normal")

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	await frames(6)
	tap(KEY_F8)
	tap(KEY_B)
	await frames(6)
	var f = game.field
	var guard = f.units[3]
	point(guard.avatar.body_center())
	key(KEY_CTRL, true)
	key(KEY_W, true)
	await frames(43)
	key(KEY_W, false)
	await frames(4)
	point(guard.avatar.body_center())
	await frames(3)
	expect(guard.visible and f.vault_hint.contains("Space") and game.blocked, "Crouch, see target, blocked muzzle, Space")
	var wall: Dictionary = game.shot_trace(0)
	var prior: int = game.rng.state
	expect(f.trial_shot(wall, game.origin, true).collider == wall.collider and prior == game.rng.state, "Wall takes priority over probability")
	await picture("peek")
	tap(KEY_SPACE)
	await frames(13)
	await picture("vault")
	await frames(21)
	key(KEY_CTRL,false)
	tap(KEY_T)
	await frames(4)
	f = game.field
	game.observing = true
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.24))
	await frames(30)
	await lane(10, 0.80)
	await lane(20, 0.50)
	expect(f.trial_chance(10, true) > f.trial_chance(20, true), "Distance matters")
	game.heat = 1
	expect(f.trial_chance(20, true) < 0.5, "Heat affects the one roll")
	tap(KEY_F2)
	await frames(8)
	game.rng.seed = 1309
	game.ammo[0] = 1
	point(game.props.plates[2].global_position)
	await frames(4)
	var settled: Vector2 = game.reticle()
	var bore: float = game.avatar.muzzle_position().y
	shoot(true)
	shoot(false)
	await frames(2)
	expect(game.hits == 1 and game.reticle().y < settled.y - 8, "Current round lands before recoil")
	expect(game.avatar.muzzle_position().y > bore + 0.12, "Visible muzzle climb")
	await picture("bullet")
	await frames(14)
	expect(game.reticle().is_equal_approx(settled) and game.ammo[0] == 0, "Recoil recovers and clip stays empty")
	await picture("dry")
	tap(KEY_R)
	await frames(4)
	expect(game.reload_time > 0, "R starts a manual reload")
	await picture("loading")
	tap(KEY_T)
	tap(KEY_F5)
	aim_screen(root.get_visible_rect().size * Vector2(0.5,0.35))
	observe(true)
	await frames(38)
	game.ammo[0] = 1
	shoot(true)
	shoot(false)
	await frames(2)
	var uv: Vector2 = game.glass.get_shader_parameter("aim_uv")
	expect(game.lens.visible and game.reticle().y < root.get_visible_rect().size.y * 0.5 - 12, "Scope kick")
	expect((uv * root.get_visible_rect().size).distance_to(game.reticle()) < 0.1, "Scope and reticle agree")
	await picture("scope_dry")
	game.reserve[0] = 0
	observe(false)
	await frames(18)
	aim_screen(root.get_visible_rect().size - Vector2(8,8))
	await frames(2)
	await picture("no_spare")
	tap(KEY_F2)
	await frames(4)
	expect(game.field.me.no_hp, "F2 retains the field trial")
	print("TRIAL CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
