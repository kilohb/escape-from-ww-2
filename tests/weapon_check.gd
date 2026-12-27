extends "res://tests/observation_check.gd"

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	aim_screen(root.get_visible_rect().size * Vector2(0.62, 0.45))
	await frames(5)
	expect(game.ammo == [5, 10, 32, 7, 5, 50, 8], "Seven separate magazines on spawn")
	expect(game.reserve == [30, 50, 90, 25, 20, 120, 32], "Seven separate reserves")
	for slot in 7:
		tap(KEY_1 + slot)
		var role: String = ["rifle", "semi", "smg", "shotgun", "sniper", "lmg", "pistol"][slot]
		expect(game.weapon == slot and game.WeaponData.GUNS[game.weapon].role == role, "Select " + role)
	# Measure actual physics ticks. This lane is outside guard fire.
	game.field.me.inventory.set_vest(0) # Isolate the MG 34 weight.
	game.apply_loadout()
	game.player.position = Vector3(4.25, 0, 24)
	tap(KEY_6)
	key(KEY_D, true)
	await frames(5)
	expect(game.weapon == 5 and game.avatar._smg.visible and game.avatar._smg.scale.z > 1.3, "Distinct LMG model")
	expect(is_equal_approx(game.player.velocity.length(), 5.4 * 0.85), "LMG movement weight")
	key(KEY_D, false)
	await frames(44)
	expect(game.stance_motion > 0, "Standing LMG not settled early")
	await frames(1)
	expect(game.stance_motion == 0 and is_equal_approx(game.field.trial_chance(20, true), 0.08), "Standing LMG settles at tick 45")
	await picture("lmg_standing")
	await physics_frame
	shoot(true)
	await frames(29)
	expect(not game.braced and game.avatar.low_profile() and game.ammo[5] == 50 and game.shots == 0, "Held trigger drops prone before firing")
	expect(game.aim_chance() == 0 and game.heat == 0, "Deploying LMG has no chance and generates no heat")
	await frames(1)
	expect(game.stance_motion == 0 and game.shots == 1, "Auto deployment fires at 0.50 s")
	shoot(false)
	await frames(20)
	expect(game.avatar.crawling and game.shots == 1, "Short burst pause stays prone")
	shoot(true)
	await frames(1)
	expect(game.shots == 2, "Resume firing without redeployment")
	key(KEY_D, true)
	await frames(12)
	expect(not game.avatar.crawling and game.shots == 2 and game.player.velocity.length() > 3.0, "Movement cancels auto deployment under held trigger")
	key(KEY_D, false)
	await frames(30)
	shoot(false)
	await frames(20)
	expect(game.avatar.crawling and game.shots == 3, "Stopping redeploys and restarts release grace")
	await frames(1)
	expect(not game.avatar.crawling, "Release stands up at 0.35 s")
	shoot(true)
	await frames(30)
	tap(KEY_X)
	shoot(false)
	await frames(22)
	expect(game.avatar.crawling, "X keeps an automatic deployment prone")
	tap(KEY_X)
	expect(not game.avatar.crawling, "Second X stands up")
	tap(KEY_T)
	game.player.position = Vector3(4.25, 0, 24)
	key(KEY_CTRL, true)
	await frames(8)
	expect(game.crouching and game.shots == 0 and game.aim_chance() == 0, "Crouching alone cannot support an LMG")
	shoot(true)
	await frames(8)
	shoot(false)
	expect(game.avatar.crawling and not game.crouching and game.ammo[5] == 50, "Holding fire from a crouch still requires deployment")
	await frames(22)
	expect(game.crouching and not game.avatar.crawling, "Holding Ctrl resumes crouch after automatic release")
	key(KEY_CTRL, false)
	await physics_frame
	tap(KEY_X)
	key(KEY_D, true)
	await frames(22)
	key(KEY_D, false)
	await frames(29)
	expect(game.avatar.low_profile() and game.stance_motion > 0, "Prone LMG does not settle early")
	await frames(1)
	expect(game.stance_motion == 0 and is_equal_approx(game.field.trial_chance(20, true), 0.32), "Prone LMG settles at tick 30")
	await picture("lmg_prone")
	await physics_frame
	shoot(true)
	await frames(48)
	expect(game.shots == 10, "LMG cannot fire the eleventh round before 0.80 s")
	await frames(1)
	shoot(false)
	expect(game.ammo[5] == 39 and game.shots == 11, "LMG fires 11 rounds over ten 0.080 s intervals")
	expect(is_equal_approx(game.field.trial_chance(20, true), 0.32 * (1.0 - 0.45 * game.heat * game.heat)), "MG 34 sustained fire loses accuracy")
	tap(KEY_R)
	await frames(215)
	expect(game.avatar.crawling, "Explicit X stays prone after trigger release")
	expect(game.ammo[5] == 39 and game.reload_time > 0, "LMG reload does not finish early")
	await frames(1)
	expect(game.ammo[5] == 50 and game.reserve[5] == 109, "LMG reload at 3.6 s")
	tap(KEY_3)
	await frames(14)
	expect(game.avatar._smg.scale.z == 1.0, "Normal MP 40 restored")
	shoot(true)
	await frames(57)
	expect(game.ammo[2] == 22, "MP 40 cannot fire the eleventh round before 0.95 s")
	await frames(1)
	shoot(false)
	expect(game.ammo[2] == 21 and game.heat > 0.8, "MP 40 fires every 0.095 s and builds heat")
	expect(is_equal_approx(game.field.trial_chance(10, true), 0.46 * 0.97 * (1.0 - 0.35 * game.heat * game.heat)), "Prone MP 40 uses its stance and heat losses")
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
	expect(not game.braced and game.shots == 0 and game.avatar.crawling, "Steel range deploys outside the 1.2 m limit")
	game.player.position.z = 2.8
	await frames(2)
	shoot(true)
	await frames(2)
	shoot(false)
	expect(game.braced and not game.avatar.crawling and game.ammo[5] == 49, "Sandbags support standing LMG within 1.2 m")
	tap(KEY_F2)
	game.player.position = Vector3(0, 0, 2.8)
	tap(KEY_1)
	tap(KEY_6)
	await frames(29)
	expect(game.braced and game.stance_motion > 0, "Braced LMG does not settle early")
	await frames(1)
	expect(game.stance_motion == 0 and is_equal_approx(game.field.trial_chance(20, true), 0.32), "Braced LMG matches prone accuracy at tick 30")
	tap(KEY_1)
	key(KEY_CTRL, true)
	await frames(26)
	expect(game.braced and is_equal_approx(game.field.trial_chance(20, true), 0.72 * 1.12), "Kar support supersedes crouch")
	game.player.position = Vector3(4.25, 0, 24)
	await frames(2)
	expect(not game.braced and is_equal_approx(game.field.trial_chance(20, true), 0.72 * 1.09), "Kar crouch in the open")
	var bare = game.field.units[2]
	var before: int = game.rng.state
	game.field.gunshot({"collider": bare, "shape": 1})
	expect(bare.condition == "dead" and game.rng.state == before, "Kar kills an unarmoured torso without a wound roll")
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
		if gun.role == "semi":
			# At 60 Hz the first legal tap after a 0.275 s cooldown is 17 ticks later.
			var gain: float = gun.heat - 17 * game.WeaponData.COOLING / 60
			for i in 5:
				shoot(true)
				shoot(false)
				await frames(1)
				expect(is_equal_approx(game.heat, 0.36 + i * gain), "G43 consecutive taps accumulate heat")
				await frames(16)
			expect(game.ammo[slot] == 5 and game.field.trial_chance(20, true) < 0.45, "Hot G43 loses midrange precision")
	tap(KEY_4)
	var enemy = game.field.units[7]
	enemy.position = game.player.position + Vector3.FORWARD * 4
	enemy.grace = 5
	await frames(16)
	await track(enemy.avatar.body_center())
	expect(game.shot_trace(0).collider == enemy, "Shotgun test lane")
	game.rng.seed = 1939
	var before: int = game.shots
	game.fire()
	var fx = game.get_child(-1)
	expect(game.shots == before + 1 and game.ammo[3] == 6 and is_equal_approx(game.heat, 0.35),
		"One shell and one recoil cycle")
	expect(fx.show_muzzle and fx.ends.size() == 7, "Seven pellet streaks from one muzzle")
	var hits := 0
	var directions := []
	for end: Vector3 in fx.ends:
		var dir: Vector3 = game.origin.direction_to(end)
		expect(dir not in directions and dir.angle_to(game.aim_dir) < 0.0801, "Distinct pellet inside cone")
		directions.append(dir)
		hits += int(end.distance_to(enemy.position) < 2)
	expect(hits > 0 and hits < 7, "One shell can score both contacts and misses")
	expect(enemy.condition == "ready" and enemy.grace > 0, "Pellets cannot cancel prior grace")
	await picture("shotgun")
	await check_blast(enemy)

func check_blast(enemy) -> void:
	# Keep the real hit shapes, rolls and armour, outside the scenery and guard lanes.
	const N := 512
	game.set_physics_process(false)
	game.sounds.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.position = Vector3(100, 0, 0)
	# Fix both bearings so cursor tracking in the previous drill cannot tilt the pellet cone.
	game.avatar.rotation.y = 0
	enemy.avatar.rotation.y = PI
	enemy.helmet = 0
	game.field._pose(enemy, 0.0)
	game.origin = game.player.position + Vector3.UP * game.avatar.STANDING_BORE
	game.rng.seed = 1939
	var previous := [N + 1, N + 1]
	for metres in [5, 10, 12, 16, 20]:
		enemy.position = game.player.position + Vector3.FORWARD * metres
		await frames(2)
		game.aim_dir = game.origin.direction_to(enemy.avatar.body_center())
		for vest in [0, 1]:
			var hits := 0
			var kills := 0
			var xp: int = game.field.exp
			for trial in N:
				enemy._state("ready")
				enemy.grace = 0
				enemy.vest = vest
				game.heat = 0
				game.ammo[3] = 7
				game.fire()
				game.get_child(-1).free() # Discard the tracer between trials.
				hits += int(enemy.condition != "ready")
				kills += int(enemy.condition == "dead")
			var rate := float(kills) / N
			print("M1897 %dm vest%d %d/%d hit, %d/%d dead" % [metres, vest, hits, N, kills, N])
			expect(game.field.exp - xp == kills * 100, "One credit per kill")
			expect(kills < previous[vest], "Wider cone reduces lethality at %d m, vest %d" % [metres, vest])
			previous[vest] = kills
			if metres == 5:
				expect(rate >= (0.75 if vest else 0.90), "Close quarters one-shot kill rate")
			elif metres <= 12:
				expect(hits >= N * 0.5, "A centred shot usually kills or downs within 12 m")
			elif metres == 16:
				expect(rate < (0.20 if vest else 0.35), "Shotgun fades at its range limit")
			else:
				expect(hits == 0, "No shotgun damage beyond 16 m")

func check_range() -> void:
	var f = game.field
	var enemy = f.units[7]
	var back = f.units[11]
	game.player.position = Vector3(4.25, 0, 25)
	enemy.position = game.player.position + Vector3.FORWARD * 38
	back.position = enemy.position + Vector3.FORWARD * 3
	var wall = game.props._body(game.player.position + Vector3.FORWARD * 51)
	game.props._box_collision(wall, Vector3(8, 6, 0.25))
	aim_screen(root.get_visible_rect().size * Vector2(0.5, 0.04))
	await frames(45)
	await aim_along_lane(enemy)
	print("38 m cursor ", game.reticle(), " projected ", game.camera.unproject_position(enemy.avatar.head_center()))
	var first: Dictionary = game.shot_trace(0)
	expect(enemy.visible and first.collider == enemy and game.on_target and game.aim_chance() == 0, "Detected 38 m contact, MP 40 has zero chance")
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
	expect(first.collider == enemy and is_equal_approx(game.aim_chance(), 0.18), "Reticle and 20 m MP 40 chance agree")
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
