extends "res://tests/observation_check.gd"

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	aim_screen(root.get_visible_rect().size * Vector2(0.62, 0.45))
	await frames(5)
	expect(game.ammo == [5, 10, 30, 5, 5, 60, 8], "Seven separate magazines on spawn")
	expect(game.reserve == [30, 50, 90, 25, 20, 120, 32], "Seven separate reserves")
	for slot in 7:
		tap(KEY_1 + slot)
		var role: String = ["rifle", "semi", "smg", "shotgun", "sniper", "lmg", "pistol"][slot]
		expect(game.weapon == slot and game.WeaponData.GUNS[game.weapon].role == role, "Select " + role)
	# Measure actual physics ticks. This lane is outside guard fire.
	game.player.position = Vector3(4.25, 0, 24)
	tap(KEY_6)
	key(KEY_D, true)
	await frames(5)
	expect(game.weapon == 5 and game.avatar._smg.visible and game.avatar._smg.scale.z > 1.3, "Distinct LMG model")
	expect(is_equal_approx(game.player.velocity.length(), 4.55 * 0.85), "LMG movement weight")
	key(KEY_D, false)
	await frames(44)
	expect(game.stance_motion > 0, "Standing LMG not settled early")
	await frames(1)
	expect(game.stance_motion == 0 and is_equal_approx(game.field.trial_chance(20, true), 0.08), "Standing LMG settles at tick 45")
	shoot(true)
	await frames(8)
	shoot(false)
	expect(not game.braced and game.ammo[5] == 60 and game.shots == 0 and game.support_hint > 0, "No unsupported shots in the open")
	expect(game.aim_chance() == 0 and game.heat == 0, "Unsupported LMG shows no chance and generates no heat")
	await picture("lmg_standing")
	key(KEY_CTRL, true)
	shoot(true)
	await frames(8)
	shoot(false)
	expect(game.crouching and game.shots == 0 and game.ammo[5] == 60, "Crouching alone cannot support an LMG")
	key(KEY_CTRL, false)
	await physics_frame
	tap(KEY_X)
	key(KEY_D, true)
	await frames(22)
	key(KEY_D, false)
	await frames(29)
	expect(game.avatar.low_profile() and game.stance_motion > 0, "Prone LMG does not settle early")
	await frames(1)
	expect(game.stance_motion == 0 and is_equal_approx(game.field.trial_chance(20, true), 0.16), "Prone LMG settles at tick 30")
	await picture("lmg_prone")
	await physics_frame
	shoot(true)
	await frames(57)
	expect(game.shots == 10, "LMG cannot fire the eleventh round before 0.95 s")
	await frames(1)
	shoot(false)
	expect(game.ammo[5] == 49 and game.shots == 11, "LMG fires 11 rounds over ten 0.095 s intervals")
	tap(KEY_R)
	await frames(215)
	expect(game.ammo[5] == 49 and game.reload_time > 0, "LMG reload does not finish early")
	await frames(1)
	expect(game.ammo[5] == 60 and game.reserve[5] == 109, "LMG reload at 3.6 s")
	tap(KEY_3)
	await frames(14)
	expect(game.avatar._smg.scale.z == 1.0, "Normal MP 40 restored")
	shoot(true)
	await frames(61)
	shoot(false)
	expect(game.ammo[2] == 19 and game.heat > 0.8, "MP 40 fires every six ticks and builds heat")
	expect(is_equal_approx(game.field.trial_chance(10, true), 0.45 * 0.97 * (1.0 - 0.35 * game.heat * game.heat)), "Prone MP 40 uses its stance and heat losses")
	tap(KEY_5)
	await frames(45)
	shoot(true)
	await frames(80)
	shoot(false)
	expect(game.scoped and game.ammo[4] == 4 and game.ammo[0] == 5, "Sniper is bolt action with its own rounds")
	tap(KEY_R)
	await frames(131)
	expect(game.ammo[4] == 4 and game.reload_time > 0, "Sniper reload not finished early")
	await frames(1)
	expect(game.ammo[4] == 5 and game.reserve[4] == 19, "Sniper reload at 2.2 s")
	tap(KEY_E)
	tap(KEY_6)
	expect(not game.field.equipped and game.weapon == 5 and not game.scoped, "Return from kit to LMG")
	tap(KEY_F2)
	game.player.position = Vector3(0,0,2.85)
	await frames(20)
	shoot(true)
	await frames(2)
	shoot(false)
	expect(not game.braced and game.shots == 0 and game.support_hint > 0, "Steel range also enforces the 1.2 m limit")
	game.player.position.z = 2.8
	await frames(2)
	shoot(true)
	await frames(2)
	shoot(false)
	expect(game.braced and not game.avatar.crawling and game.ammo[5] == 59 and game.support_hint == 0, "Sandbags support standing LMG within 1.2 m")
	tap(KEY_F2)
	game.player.position = Vector3(0, 0, 2.8)
	await frames(3)
	expect(game.braced and is_equal_approx(game.field.trial_chance(20, true), 0.16), "Braced LMG uses prone accuracy")
	tap(KEY_1)
	key(KEY_CTRL, true)
	await frames(26)
	expect(game.braced and is_equal_approx(game.field.trial_chance(20, true), 0.62 * 1.12), "Kar support supersedes crouch")
	game.player.position = Vector3(4.25, 0, 24)
	await frames(2)
	expect(not game.braced and is_equal_approx(game.field.trial_chance(20, true), 0.62 * 1.09), "Kar crouch in the open")
	key(KEY_CTRL, false)
	tap(KEY_3)
	tap(KEY_T)
	await check_range()
	await check_new_guns()
	print("WEAPON CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()

func check_new_guns() -> void:
	tap(KEY_T)
	await frames(3)
	game.player.position = Vector3(4.25, 0, 24)
	for slot in [1, 6]:
		tap(KEY_1 + slot)
		await frames(20)
		var gun: Dictionary = game.WeaponData.GUNS[slot]
		shoot(true)
		await frames(30)
		shoot(false)
		expect(game.ammo[slot] == gun.mag - 1 and game.sounds.cycle.is_stopped(), gun.name + " one tap, no bolt")
		tap(KEY_R)
		await frames(roundi(gun.reload * 60) + 1)
		expect(game.ammo[slot] == gun.mag and game.reserve[slot] == gun.reserve - 1, gun.name + " reload")
	tap(KEY_4)
	var enemy = game.field.units[7]
	enemy.position = game.player.position + Vector3.FORWARD * 4
	enemy.grace = 5
	await frames(16)
	point(enemy.avatar.body_center())
	await frames(3)
	expect(game.shot_trace(0).collider == enemy, "Shotgun test lane")
	game.rng.seed = 1939
	var before: int = game.shots
	game.fire()
	var fx = game.get_child(-1)
	expect(game.shots == before + 1 and game.ammo[3] == 4 and is_equal_approx(game.heat, 0.35),
		"One shell and one recoil cycle")
	expect(fx.show_muzzle and fx.ends.size() == 5, "Five pellet streaks from one muzzle")
	var hits := 0
	var directions := []
	for end: Vector3 in fx.ends:
		var dir: Vector3 = game.origin.direction_to(end)
		expect(dir not in directions and dir.angle_to(game.aim_dir) < 0.043, "Distinct pellet inside cone")
		directions.append(dir)
		hits += int(end.distance_to(enemy.position) < 2)
	expect(hits > 0 and hits < 5, "One shell can score both contacts and misses")
	await picture("shotgun")

func check_range() -> void:
	var f = game.field
	var enemy = f.units[7]
	var back = f.units[11]
	game.player.position = Vector3(4.25, 0, 25)
	enemy.position = game.player.position + Vector3.FORWARD * 45
	back.position = enemy.position + Vector3.FORWARD * 3
	var wall = game.props._body(game.player.position + Vector3.FORWARD * 51)
	game.props._box_collision(wall, Vector3(8, 6, 0.25))
	aim_screen(root.get_visible_rect().size * Vector2(0.5, 0.04))
	await frames(45)
	await aim_along_lane(enemy)
	print("45 m cursor ", game.reticle(), " projected ", game.camera.unproject_position(enemy.avatar.head_center()))
	var first: Dictionary = game.shot_trace(0)
	expect(enemy.visible and first.collider == enemy and game.on_target and game.aim_chance() == 0, "Detected 45 m contact, MP 40 has zero chance")
	var before: int = game.rng.state
	var result: Dictionary = f.trial_shot(first, game.origin, true)
	expect(result.collider == wall and game.rng.state == before, "No out-of-range roll and the wall behind both targets still takes the shot")
	f.difficulty = 0
	game.crouching = true
	expect(f.trial_chance(30.01, true) == 0, "Difficulty and crouch cannot bypass range")
	game.crouching = false
	f.difficulty = 1
	await picture("mp40_limit")
	enemy.position = game.player.position + Vector3.FORWARD * 20
	back.position = game.player.position + Vector3.FORWARD * 34 + Vector3.RIGHT * 0.66
	await frames(5)
	await aim_along_lane(enemy)
	first = game.shot_trace(0)
	expect(first.collider == enemy and is_equal_approx(game.aim_chance(), 0.12), "Reticle and 20 m MP 40 chance agree")
	game.rng.seed = 1939
	var misses := 0
	var grazes := 0
	for i in 200:
		result = f.trial_shot(first, game.origin, true)
		if result.collider == enemy:
			continue
		misses += 1
		var path: Vector3 = result.position - game.origin
		var pass_at: Vector3 = game.origin + path * ((enemy.position.z - game.origin.z) / path.z)
		var offset: float = absf(pass_at.x - enemy.position.x)
		if result.collider == wall and offset > 0.30 and offset < 0.55:
			grazes += 1
	expect(misses > 150 and grazes == misses, "Misses skim the silhouette and cannot wound a distant bystander")
	print("MP 40 grazes ", grazes, "/", misses, " misses")
