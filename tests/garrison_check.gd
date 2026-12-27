extends "res://tests/battle_check.gd"

func deploy(map: Battle.Village, approach: String) -> void:
	game = Battle.new()
	root.add_child(game)
	var options := Battle.formation_options(["--attack=6", "--approach=" + approach])
	game.start(map, 1939, null, options)
	game.set_physics_process(false)

func run() -> void:
	var map := Battle.Village.new()
	root.add_child(map)
	await frames(3)
	expect(Battle.formation_options(["--approach=east"]).is_empty(), "Reject unknown approaches")
	var full := Battle.formation_options(["--attack=12", "--attack_commander=6"])
	game = Battle.new()
	root.add_child(game)
	game.start(map, 1939, null, full)
	expect(game.snapshot(0).squad.map(func(u): return u.weapon) == [6, 2, 3, 5, 4, 0, 2, 1, 3, 0, 5, 4],
		"Twelve distinct slots follow the loadout with a custom P08 commander")
	for index in range(7, 12):
		var config := Battle.formation_options(["--defend_commander=%d" % index])
		expect(config.get("defend_commander") == index and Battle.Guns.GUNS[index].id == ["lee", "mosin", "scout", "sten", "stg"][index-7],
			"Accept playable commander gun %d" % index)
	expect(Battle.formation_options(["--defend_commander=12"]).is_empty(), "Reserve the rare precision G43 for later")
	expect(Battle.formation_options(["--defend_commander=13"]).is_empty(), "Reject unknown commander gun")
	game.free()
	deploy(map, "random")
	var lane := map.approach
	game.free()
	deploy(map, "random")
	expect(lane == map.approach and lane != "random", "The same seed repeats the same route")
	game.free()
	deploy(map, "split")
	var attack: Dictionary = game.snapshot(0)
	expect(attack.attack_axis == Vector3.LEFT and attack.squad[1].attack_axis == Vector3.FORWARD, "Split attack has two axes")
	for u in attack.squad:
		var support: bool = Battle.Guns.GUNS[u.weapon].role == "lmg"
		expect(u.smokes == int(u.slot < 3 or support) and u.flashes == int(u.slot < 3)
			and u.smoke_cd == 0 and not u.reloading, "Breacher and support loadout")
	var state: Dictionary = game.snapshot(1)
	expect(state.attack_axis == Vector3.ZERO and not state.alarm and state.alarm_age == INF and state.alarm_pos == Vector3.ZERO,
		"No leak of assault direction")
	expect(state.patrol_points.is_read_only() and state.squad.all(func(u): return u.smokes == 0 and u.flashes == 0), "Defence has patrols but no smoke or flashes")
	var watch: Battle.Fighter = game.fighters[10]
	var gunner: Battle.Fighter = game.fighters[9]
	var patrol: Battle.Fighter = game.fighters[7]
	var core: Battle.Fighter = game.fighters[8]
	expect(game.commanders[0].weapon == 1 and game.commanders[1].weapon == 1, "Both commanders default to G43")
	expect(watch.is_lookout and watch.position == map.lookout_pos and watch.avatar.is_crouched()
		and Battle.Guns.GUNS[watch.weapon].role == "sniper" and not game.commanders[1].is_lookout,
		"Sniper starts crouched on the tower")
	expect(gunner.position == map.ruin_pos and gunner.braced and Battle.Guns.GUNS[gunner.weapon].role == "lmg",
		"Machine gun starts braced on the ruin")
	expect(Battle.Fighter.lookout_slot(1, 4) == 0 and Battle.Fighter.lookout_slot(4, 12) == 0,
		"Commander covers small teams and takes the post when carrying a scoped rifle")
	game._decide(1)
	expect(watch.intent.stance == "crouch" and not watch.intent.has("fire_target"), "No shot from the tower at deployment")
	var guard: Battle.Fighter = game.commanders[1]
	expect(guard.intent.peek and guard.intent.watch_target.z > guard.position.z, "Commander faces out from the swapped southern post")
	expect(patrol.intent.move_target == map.patrol_points[0] and core.intent.peek and core.intent.move_target == core.position,
		"Patrol walks while garrison covers the square")
	patrol.position = map.patrol_points[0]
	game._decide(1)
	expect(patrol.intent.move_target == patrol.position and patrol.intent.watch_target != patrol.position, "Brief stationary scan")
	game.remaining -= 1.8
	game._decide(1)
	expect(watch.intent.move_target == map.lookout_pos and watch.intent.stance == "stand" and watch.intent.watch_target != watch.position, "Lookout resumes scanning")
	expect(patrol.intent.move_target == map.patrol_points[1], "Patrol moves on")
	var noise := patrol.position + Vector3(-21.9, 1, 0)
	game._suppress(0, noise, noise + Vector3.LEFT)
	game._suppress(0, noise + Vector3.LEFT * 0.2, noise + Vector3.LEFT)
	game._decide(1)
	expect(patrol.heard_age == 0 and patrol.intent.watch_target == Vector3(noise.x, 0, noise.z) and patrol.suppression == 0
		and watch.heard_age == INF and not game.alarm, "A shot inside 22 m draws local attention without an alarm")
	var a: Battle.Fighter = game.commanders[0]
	game.brains[0] = preload("res://ai/brain_base.gd").new()
	await check_posts(watch, gunner)
	watch.avatar.rotation.y = PI / 2
	var far := false
	for z in range(-31, 33):
		place(a, -46, z)
		if game._sees(watch, a):
			far = true
			break
	expect(far and not game._sees(a, watch), "Exposed lookout outranges ordinary soldiers")
	watch.crouched = true
	watch._pose(0.4)
	expect(not game._sees(watch, a), "Hiding removes lookout range")
	# Isolate first detection from village geometry on a clear 36 m lane.
	game.me = a
	a.inventory.rig = "rig_recon_t3"
	place(a, 136)
	place(patrol, 100)
	patrol.avatar.rotation.y = -PI / 2
	patrol.heard_age = INF
	patrol.suppressed_age = INF
	game.alarm = false
	await frames(2)
	expect(not game._sees(patrol, a), "Quiet recon stays outside the 34.2 m patrol threshold")
	a.inventory.recon_time = 6.0
	expect(game._sees(patrol, a), "Exposed recon visible at 36 m")
	a.inventory.tick(6.0)
	game.alarm = true
	expect(game._sees(patrol, a), "Alarm cancels the initial sight reduction")
	game.alarm = false
	place(a, 134)
	expect(game._sees(patrol, a), "Quiet recon remains detectable at 34 m")
	game.free()
	deploy(map, "west")
	game._decide(0)
	for slot in [3, 4]:
		var post: Vector3 = game.fighters[slot].intent.move_target
		var path := NavigationServer3D.map_get_path(map.region.get_navigation_map(), game.fighters[slot].position, post, true)
		var road := Vector3(-6, 1.35, 4 if slot == 3 else 8.5)
		expect(not path.is_empty() and path[-1].distance_to(post) < 0.3 and game._clear(post + Vector3.UP * 1.45, road),
			"West support has navigable ground and a clear lane from %s" % post)
	game.free()
	# Pre-stationed agents have never been given a ground navigation target.
	deploy(map, "north")
	game.brains[0] = preload("res://ai/brain_base.gd").new()
	watch = game.fighters[10]
	gunner = game.fighters[9]
	game.set_physics_process(true)
	await frames(330)
	expect(watch.position.z < map.lookout_pos.z - 0.45 and watch.nav.stalls == 0, "Tower patrol starts without a ground path")
	gunner.suppress(Vector3(7, 1, -24), 0.1)
	await frames(108)
	expect(gunner.position.distance_to(Vector3(9.63, 1.6, -2.45)) < 0.43 and gunner.nav.stalls == 0,
		"Pre-stationed gunner switches walls before a jam replan")
	game.free()
	for injured in [false, true]:
		deploy(map, "west")
		await relay(injured)
		game.free()
	deploy(map, "south")
	await smoke()
	game.free()
	for route in ["north", "south"]:
		deploy(map, route)
		game.set_physics_process(true)
		for tick in 720:
			await physics_frame
			if game.first_fire >= 0:
				break
		expect(game.first_fire > 3, "%s approach first fire at %.2f s" % [route, game.first_fire])
		game.free()
	map.free()
	var mirror := preload("res://ai/mirror_map.gd").new()
	root.add_child(mirror)
	deploy(mirror, "north")
	game.commanders[1].suppress(Vector3.LEFT, 0.5)
	expect(not game.alarm, "No village alarm on the mirror map")
	state = game.snapshot(1)
	expect(game.snapshot(0).attack_axis == Vector3.LEFT and state.lookout_pos == Vector3.ZERO and state.patrol_points.is_empty()
		and not state.squad.any(func(u): return u.is_lookout),
		"Mirror ignores the selected approach and disables sentry duties")
	print("GARRISON CHECK  %d/%d" % [count - problems.size(), count])
	quit(int(not problems.is_empty()))

func check_posts(watch: Battle.Fighter, gunner: Battle.Fighter) -> void:
	# Re-enter from the ground while a nearby shot competes for attention.
	for u in game.fighters:
		if u.side == 0:
			place(u, 44, 34 + u.slot * 1.5)
	place(watch, game.map.ladder.x, game.map.ladder.z + 1)
	place(gunner, game.map.ledge.x, game.map.ledge.z + 1)
	for u in [watch, gunner]:
		u.heard_age = 0
		u.heard_from = u.position + Vector3.LEFT * 6
	game._decide(1)
	expect(watch.intent.move_target == game.map.lookout_pos and gunner.intent.move_target == game.map.ruin_pos,
		"Gunfire does not interrupt the trip to either elevated post")
	var ladder := false
	var mantle := false
	game.set_physics_process(true)
	for i in 560:
		await physics_frame
		if watch.nav.climb:
			ladder = watch.avatar.climbing and not watch.can_shoot() and not watch.avatar._gun.visible
		if gunner.nav.climb:
			mantle = not gunner.avatar.climbing and not gunner.can_shoot() and not gunner.avatar._gun.visible
		if watch.position.distance_to(game.map.lookout_pos) < 0.43 and gunner.position.distance_to(game.map.ruin_pos) < 0.43:
			break
	game.set_physics_process(false)
	expect(ladder and mantle, "Both vertical approaches stow weapons during transit")
	for u in [watch, gunner]:
		var goal: Vector3 = game.map.lookout_pos if u == watch else game.map.ruin_pos
		expect(u.position.distance_to(goal) < 0.43 and u.nav.stalls == 0 and Battle.Guns.braced(u),
			"Braced at %s without stalling, actual %s, stalls %d" % [goal, u.position, u.nav.stalls])
	watch.suppression = 0.75
	watch.live_grenades.append(Vector3(watch.position.x, 0.11, watch.position.z))
	game._decide(1)
	expect(watch.intent.move_target == game.map.lookout_pos, "Duck behind the rail instead of descending toward a grenade below")
	watch.live_grenades.clear()
	watch.suppression = 0.0
	game.set_physics_process(true)
	for direction in [-1, 1]:
		await frames(270)
		var offset: Vector3 = watch.position - game.map.TOWER
		expect(offset.z * direction > 0.45 and offset.x < 0 and (direction < 0 or offset.x < -0.7)
			and watch.position.distance_to(game.map.lookout_pos) < 2.1 and watch.braced and watch.nav.stalls == 0,
			"Lookout steps along the rail clear of the ladder, offset %s" % offset)
	game.alarm = true
	for sector in [Vector3(5, 0, 8), Vector3(7, 0, -10), Vector3(-20, 0, 0)]:
		game.alarm_pos = sector
		game.alarm_age = 0
		game._decide(1)
		var old: Vector3 = gunner.position
		await frames(24)
		expect(gunner.position == old and gunner.crouched and not gunner.can_shoot(), "Pack MG under cover before moving")
		await frames(144)
		expect(not gunner.can_shoot(), "No MG fire after 2.8 s of changing walls")
		await frames(12)
		expect(gunner.can_shoot(), "MG redeployed by 3 s")
		var goal: Vector3 = game.map.ruin_pos
		if sector.z != 0:
			goal = Vector3(9.53, 1.6, 0.9) if sector.z > 0 else Vector3(9.63, 1.6, -2.45)
		expect(gunner.position.distance_to(goal) < 0.43 and gunner.braced and gunner.nav.stalls == 0
			and gunner.facing(sector) and watch.facing(sector), "Both posts turn to %s, gunner at %s" % [sector, gunner.position])
		if sector.z != 0:
			var bore: Vector3 = gunner.position + Vector3.UP * gunner.avatar.bore_height(gunner.crouched)
			expect(game._clear(bore, sector + Vector3.UP * 1.2), "Gunner has a clear shot from %s to %s" % [bore, sector])
	game.set_physics_process(false)

func relay(injured: bool) -> void:
	var a: Battle.Fighter = game.commanders[0]
	var b: Battle.Fighter = game.commanders[1]
	var c: Battle.Fighter = game.fighters[7]
	var flank: Battle.Fighter = game.fighters[1]
	for u in game.fighters:
		if u not in [a, b, c, flank]:
			place(u, 40 if u.side else -40, 12 + u.slot * 2)
	place(flank, -46)
	place(a, -5, -1)
	place(b, 5)
	place(c, 29, -6) # Eastern farmhouse screens the second witness.
	await frames(2)
	var state: Dictionary = game.snapshot(1)
	expect(state.squad[0].contacts[0].id == a.id and state.squad[1].contacts.is_empty()
		and state.enemies.is_empty() and state.last_seen.is_empty(), "One witness, no shared target")
	game.advance(0.9, false)
	if injured:
		b.down(false)
		expect(game.alarm and game.alarm_age == 0, "A downed defender raises the alarm immediately")
		game.advance(0.2, false)
		expect(game.snapshot(1).last_seen.is_empty(), "Downed spotter cannot finish a relay")
		b.revive()
		game.snapshot(1)
		game.advance(0.3, false)
		place(c, 3)
		game.snapshot(1)
		b._die()
		game.advance(0.99, false)
		expect(game.snapshot(1).last_seen.is_empty(), "Dead witness cannot finish a second observer's relay")
		return
	place(a, -17)
	game.advance(0.2, false)
	expect(not game.alarm and game.snapshot(1).safe_covers.is_empty(), "Losing sight between decisions interrupts a relay")
	place(b, 29, -6)
	place(c, 3)
	place(a, -5, -1)
	game.snapshot(1)
	game.advance(0.99, false)
	expect(not game.alarm and game.snapshot(1).last_seen.is_empty(), "Reacquisition starts a fresh second")
	game.advance(0.01, false)
	state = game.snapshot(1)
	expect(state.alarm and state.alarm_age == 0 and state.alarm_pos == a.position and state.enemies.size() == 1
		and state.attack_axis.is_equal_approx(a.position.normalized()), "Alarm reports observed bearing, not spawn lane")
	place(a, -17)
	state = game.snapshot(1)
	expect(state.enemies.is_empty() and state.last_seen.get(a.id) == state.alarm_pos, "No tracking through walls")
	game._decide(1)
	expect(c.intent.watch_target == state.alarm_pos and c.intent.move_target.x < 0, "Garrison turns toward reported contact")
	game.advance(0.5, false)
	expect(game.snapshot(1).alarm_age == 0.5 and not game.snapshot(0).alarm, "Only the defence receives its alarm")
	place(flank, -5)
	state = game.snapshot(1)
	expect(state.squad[c.slot].visible == [flank.id] and state.squad[c.slot].contacts.size() == 1
		and state.enemies.is_empty() and not state.last_seen.has(flank.id), "Post-alarm contact stays personal")
	game.advance(0.9, false)
	c._die()
	game.advance(0.2, false)
	expect(not game.snapshot(1).last_seen.has(flank.id), "Silencing the last witness keeps the flank secret")

func smoke() -> void:
	var a: Battle.Fighter = game.commanders[0]
	var b: Battle.Fighter = game.commanders[1]
	place(a, -19, 9)
	game._decide(0)
	expect(a.intent.has("smoke_target") and a.intent.smoke_target.distance_to(a.position) <= 18, "Attacker screens the approach")
	expect(game.fighters.filter(func(u): return u.intent.has("smoke_target")).size() == 1, "Smoke is staggered across the squad")
	place(a, -5)
	place(b, 5)
	a.avatar.rotation.y = -PI / 2
	await frames(2)
	expect(game._sees(a, b) and game._sees(b, a), "Open lane before smoke")
	game._throw(a, Vector3(13.1, 0, 0), "smoke")
	expect(a.smokes == 1, "Smoke range capped at 18 m")
	game._throw(a, Vector3.ZERO, "smoke")
	expect(a.smokes == 0 and a.smoke_cd == 6 and game.smoke_throws == 1 and a.grenades == 2, "Smoke uses its own stock and timer")
	await frames(110)
	var state: Dictionary = game.snapshot(0)
	expect(state.smokes.size() == 1 and state.smokes[0].is_read_only() and state.smokes[0].radius == 4.5,
		"Active smoke has immutable position, radius and lifetime")
	expect(not game._sees(a, b) and not game._sees(b, a), "Smoke stops spotting both ways")
	# Bypass target selection to exercise a stray round hitting someone nearer.
	var nearer: Battle.Fighter = game.fighters[7]
	place(nearer, 2)
	await physics_frame
	a.toss_left = 0
	a.motion = 0
	var rolls := RandomNumberGenerator.new()
	var passed := 0
	var blocked := 0
	var chance := Battle.Guns.chance(a.weapon, a.position.distance_to(b.position), false, 0, 0)
	expect(is_equal_approx(chance, 0.75) and Battle.AI_ACCURACY == 0.50, "10 m G43 stays 75% for players, 37.5% for AI")
	for seed_value in 100:
		rolls.seed = seed_value
		if rolls.randf() < 0.12:
			continue # Only torso shots.
		var expected := rolls.randf() < chance * Battle.AI_ACCURACY and rolls.randf() < 0.25
		game.random.seed = seed_value
		a.fire_delay = 0
		a.heat = 0
		a.ammo = Battle.Guns.GUNS[a.weapon].mag
		nearer.vest = 2
		nearer.vest_hits_left = 3
		game._shoot(a, b)
		if expected:
			passed += int(nearer.vest_hits_left == 2)
		else:
			blocked += int(nearer.vest_hits_left == 3)
	expect(passed > 0 and blocked > 0 and passed + blocked == a.shots,
		"Stray hits get one AI and one smoke penalty (%d hits + %d misses of %d)" % [passed, blocked, a.shots])
	await frames(5)
	expect(game.snapshot(1).smokes[0].remaining < state.smokes[0].remaining, "Snapshots never freeze live smoke")
	await frames(670)
	expect(game._sees(a, b) and game.thrower.smokes.is_empty(), "Line of sight returns when smoke clears")
