extends "res://tests/observation_check.gd"

func issue(model: int) -> void:
	expect(game.field.me.inventory.trial_gun("primary", model), "Trial issue " + str(model))
	game.apply_loadout()

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	aim_screen(root.get_visible_rect().size * Vector2(0.62, 0.45))
	await frames(5)
	expect(game.ammo[0] == 5 and game.ammo[6] == 8 and game.ammo.reduce(func(a,b): return a+b) == 13, "Two magazines only")
	expect(game.reserve.is_empty() and game.spare_rounds() == 30, "Only the medium stack supplies Kar")
	var guns: Array = game.WeaponData.GUNS
	expect(guns.size() == 13 and guns.all(func(g): return not g.has("reserve")), "No hidden reserve on any development gun")
	expect(guns[12].rp == -1 and not game.field.me.inventory.trial_gun("primary",12), "Rare G43 is data only")
	tap(KEY_2)
	expect(game.weapon == 6 and game.spare_rounds() == 64, "Second slot uses the light stack")
	shoot(true)
	await frames(59)
	shoot(false)
	expect(game.switch_time > 0 and game.ammo[6] == 8, "Trigger cannot bypass the switch lock")
	await frames(1)
	shoot(true)
	shoot(false)
	await frames(1)
	expect(game.shots == 1 and game.ammo[6] == 7, "P08 available at one second")
	tap(KEY_R)
	await frames(10)
	expect(game.reload_time > 0, "P08 reload started")
	tap(KEY_1)
	expect(game.reload_time == 0 and game.ammo[6] == 7 and game.weapon == 0, "Switch cancels reload without moving ammunition")
	tap(KEY_T)
	for slot in game.WeaponData.PLAYABLE:
		issue(slot)
		expect(game.weapon == slot and game.ammo[slot] == guns[slot].mag, "Equipped " + guns[slot].name)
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
	await frames(10)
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
	expect(game.ammo[5] == 50 and game.spare_rounds() == 14, "LMG reload takes 11 heavy rounds at 3.6 s")
	tap(KEY_3)
	await frames(60)
	expect(game.avatar._smg.scale.z == 1.0, "Normal MP 40 restored")
	shoot(true)
	await frames(57)
	expect(game.ammo[2] == 22, "MP 40 cannot fire the eleventh round before 0.95 s")
	await frames(1)
	shoot(false)
	expect(game.ammo[2] == 21 and game.heat > 0.8, "MP 40 fires every 0.095 s and builds heat")
	expect(is_equal_approx(game.field.trial_chance(10, true), 0.46 * 0.97 * (1.0 - 0.35 * game.heat * game.heat)), "Prone MP 40 uses its stance and heat losses")
	tap(KEY_5)
	await frames(60)
	shoot(true)
	await frames(80)
	shoot(false)
	expect(game.scoped and game.ammo[4] == 4 and game.ammo[0] == 0, "Scoped bolt action, no unmounted rounds")
	tap(KEY_R)
	await frames(137)
	expect(game.ammo[4] == 4 and game.reload_time > 0, "Sniper reload not finished early")
	await frames(1)
	expect(game.ammo[4] == 5 and game.spare_rounds() == 13, "Sniper reload at 2.3 s uses the same heavy stack")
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
	issue(0)
	tap(KEY_6)
	await frames(29)
	expect(game.braced and game.stance_motion > 0, "Braced LMG does not settle early")
	await frames(1)
	expect(game.stance_motion == 0 and is_equal_approx(game.field.trial_chance(20, true), 0.32), "Braced LMG matches prone accuracy at tick 30")
	issue(0)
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
	await check_field_kit()
	await check_new_guns()
	print("WEAPON CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()

func check_field_kit() -> void:
	tap(KEY_T)
	var f = game.field
	var inv = f.me.inventory
	game.player.position = Vector3(3, 0, 24)
	issue(5)
	expect(inv.change_rig("rig_mobility_t3"), "T3 mobility accepts the light vest")
	tap(KEY_E)
	key(KEY_D, true)
	await frames(5)
	expect(f.equipped and is_equal_approx(game.player.velocity.length(), 5.4 * 0.85 * 0.96 * 1.16), "Holding a kit cannot evade the MG burden")
	key(KEY_SHIFT, true)
	await frames(3)
	expect(not f.me.normal_run and is_equal_approx(game.player.velocity.length(), 3.1 * 0.85 * 0.96), "Walking gains no mobility bonus")
	key(KEY_SHIFT, false)
	key(KEY_D, false)
	tap(KEY_E)
	expect(inv.change_rig("rig_recon_t3"), "Recon T3")
	await frames(365)
	expect(is_equal_approx(f.me.recon_factor(), 0.9), "Six quiet seconds restore recon")
	key(KEY_D, true)
	await frames(4)
	key(KEY_D, false)
	expect(f.me.recon_factor() == 1 and inv.recon_time > 5.9, "Running exposes recon")
	game.player.position = Vector3(0, 0, 2.8)
	inv.recon_time = 0.0
	key(KEY_D, true)
	await frames(4)
	key(KEY_D, false)
	expect(game.braced and not f.me.normal_run and game.player.velocity.length() > 3.5
		and inv.recon_time > 5.9, "Running along a fence still exposes recon for six seconds")
	var tank
	for prop in game.props.get_children():
		if prop.has_meta("vehicle_damage"):
			tank = prop
	expect(tank != null, "Instrumented tank present")
	game.player.position = Vector3(-7.6, 0, 18.2)
	await frames(40)
	for id in ["faust", "at3_disp"]:
		expect(inv.trial_kit(0, id), "Issue " + id)
		f.quick_index = 0
		f.sync_quick()
		tap(KEY_E)
		await frames(12)
		var count_before: int = f.stock[id]
		var hp: int = tank.get_meta("vehicle_damage")
		var span := [8, 25] if id == "faust" else [12, 38]
		for metres in [span[0] - 0.1, span[0], span[1], span[1] + 0.1]:
			f.target_point = f.me.position + Vector3.RIGHT * metres
			expect(f._in_range() == (metres in span), "Range gate %s at %s" % [id, metres])
		point(game.player.position + Vector3.FORWARD * 5)
		shoot(true)
		shoot(false)
		await frames(2)
		expect(f._rockets.is_empty() and f.stock[id] == count_before, "Too close, keep " + id)
		point(tank.position)
		shoot(true)
		shoot(false)
		await frames(2)
		expect(f.stock[id] == count_before - 1 and f._rockets.size() == (1 if id == "faust" else 3), "One disposable launch " + id)
		await frames(40)
		expect(f._rockets.is_empty() and tank.get_meta("vehicle_damage") == hp + (10 if id == "faust" else 15), "Swept tank hits " + id)
		expect(inv.recon_time > 5 and inv.weapon == 5, "Rocket exposes shooter without replacing the MG")
		if f.equipped:
			tap(KEY_E)
	inv.trial_kit(0, "at3_disp")
	f.quick_index = 0
	tap(KEY_E)
	aim_screen(root.get_visible_rect().size * Vector2(0.5, 0.02))
	await frames(50)
	expect(f._in_range() and f.target_point.distance_to(game.player.position) > 37, "A player can aim beyond 37 m with the triple launcher")

func check_new_guns() -> void:
	tap(KEY_T)
	await frames(3)
	game.player.position = Vector3(4.25, 0, 24)
	for slot in [1, 6]:
		issue(slot)
		await frames(60)
		var gun: Dictionary = game.WeaponData.GUNS[slot]
		var spare: int = game.spare_rounds()
		shoot(true)
		await frames(30)
		shoot(false)
		expect(game.ammo[slot] == gun.mag - 1 and game.sounds.cycle.is_stopped(), gun.name + " one tap, no bolt")
		tap(KEY_R)
		await frames(roundi(gun.reload * 60) + 1)
		expect(game.ammo[slot] == gun.mag and game.spare_rounds() == spare - 1, gun.name + " reload")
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
	await frames(60)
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
	enemy.grace = 0
	enemy.vest = 3
	for cap in [2, 1, 2]:
		var before: int = enemy.inventory.layers
		var volley := {}
		for pellet in 7:
			enemy.collect_pellet(volley, false)
		game.field.resolve_volley(volley, {"layer_cap": cap}, true, game.origin)
		expect(enemy.inventory.layers == maxi(0, before-cap) and enemy.condition == "ready", "One shell spends at most %d layers, no spill" % cap)
	game.field._pose(enemy, 0.0)
	game.origin = game.player.position + Vector3.UP * game.avatar.STANDING_BORE
	game.field.me.position = game.player.position
	enemy.position = game.player.position + Vector3.BACK * 4
	enemy.alert = false
	game.field.resolve_volley({}, {"suppressed": true}, true, game.origin)
	expect(not enemy.alert, "Suppressed volley does not alert a nearby guard")
	game.aim_dir = Vector3.FORWARD
	game.fire()
	expect(enemy.alert, "A shotgun fired away from all targets alerts a nearby guard")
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
				hits += int(enemy.condition != "ready" or enemy.vest != vest)
				kills += int(enemy.condition == "dead")
			var rate := float(kills) / N
			print("M1897 %dm vest%d %d/%d hit, %d/%d dead" % [metres, vest, hits, N, kills, N])
			expect(game.field.exp - xp == kills * 100, "One credit per kill")
			expect(hits < previous[vest], "Wider cone reduces contacts at %d m, vest %d" % [metres, vest])
			previous[vest] = hits
			if metres == 5:
				expect(hits > N*0.9 and (rate < 0.35 if vest else rate > 0.60), "Close shell connects but armour protects the torso")
			elif metres <= 12:
				expect(hits >= N * 0.5, "A centred shot usually connects within 12 m")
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
