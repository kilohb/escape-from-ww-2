extends "res://tests/range_check.gd"

const Battle := preload("res://ai/battle.gd")
const Astra := preload("res://ai/brain_astra.gd")

class FiringLane extends "res://ai/battle.gd":
	var paths: Array[Vector3] = []

	func _suppress(side: int, start: Vector3, end: Vector3, weapon := 0) -> void:
		paths.append(start.direction_to(end))
		super._suppress(side, start, end, weapon)

class Guess extends "res://ai/brain_base.gd":
	var decisions := 0
	var toss: Variant
	var flash: Variant

	func decide(state: Dictionary) -> Dictionary:
		decisions += 1
		var u: Dictionary = state.squad[0]
		return {u.id: {"move_target": u.position, "fire_target": 1 - u.id, "throw_target": toss, "flash_target": flash}}

func place(unit: Battle.Fighter, x: float, z := 0.0) -> void:
	unit.position = Vector3(x, 0, z)
	unit.sync_pose()

func check_cone(a: Battle.Fighter, b: Battle.Fighter) -> void:
	place(a, 0)
	place(b, 5)
	for angle in [74, 76, -74, -76]:
		a.avatar.rotation.y = -PI / 2 + deg_to_rad(angle)
		expect(game._sees(a, b) == (absi(angle) < 75), "Forward cone at %d degrees" % angle)
	a.avatar.rotation.y = -PI / 2
	for age in [1.99, 2.0, INF]:
		a.suppressed_age = age
		var radius := 6.0 if age == 1.99 else 3.8
		place(b, -radius)
		expect(game._sees(a, b), "Rear awareness at %.1f m" % radius)
		place(b, -radius - 0.1)
		expect(not game._sees(a, b), "Blind behind beyond %.1f m" % radius)

func run() -> void:
	var map := Battle.Village.new()
	root.add_child(map)
	await frames(3)
	var reserve := Battle.Fighter.new()
	root.add_child(reserve)
	reserve.slot = 1 + Battle.Fighter.LOADOUT.size()
	reserve.deploy(1, RandomNumberGenerator.new())
	expect(reserve.weapon == Battle.Fighter.LOADOUT[0], "First extra soldier wraps the loadout")
	reserve.free()
	game = Battle.new()
	root.add_child(game)
	var guess := Guess.new()
	var duel := Battle.formation_options(["--attack=1", "--defend=1", "--attack_commander=0", "--defend_commander=0", "--approach=west"])
	game.start(map, [guess, Guess.new()], 1939, null, duel)
	var a: Battle.Fighter = game.fighters[0]
	var b: Battle.Fighter = game.fighters[1]
	place(a, -17)
	place(b, -7)
	await frames(60)
	expect(guess.decisions == 5, "Decide every 0.2 s")
	var state: Dictionary = game.snapshot(0)
	expect(state.enemies.is_empty() and a.shots + b.shots == 0, "Guessing IDs cannot shoot through house")
	expect(state.last_seen_age.is_empty() and state.safe_covers.is_empty(), "No shelter inferred from hidden enemies")
	b.fire_delay = 0.2
	game._noise(a.position, 11.0)
	expect(b.alert and b.fire_delay == 0.2, "Gun noise cannot postpone an AI shot")
	game.set_physics_process(false)
	check_cone(a, b)
	place(a, -5)
	place(b, 5)
	state = game.snapshot(0)
	expect(state.squad[0].contacts.size() == 1 and state.squad[0].contacts[0].is_read_only()
		and state.enemies.is_empty() and state.last_seen.is_empty() and state.safe_covers.is_empty(), "Attacker sees before sharing")
	game.advance(1, false)
	state = game.snapshot(0)
	expect(state.squad[0].visible == [1] and state.enemies.size() == 1, "Own sight and shared contacts")
	var shelter := Vector3(-7, 0, 2.5)
	expect(state.covers == map.covers and shelter in state.safe_covers and Vector3(-5, 0, 2.5) not in state.safe_covers,
		"Only the sheltered side of a garden wall is safe")
	expect(state.is_read_only() and state.squad.is_read_only() and state.squad[0].is_read_only()
		and state.squad[0].visible.is_read_only() and state.enemies[0].is_read_only()
		and state.safe_covers.is_read_only() and state.last_seen_age.is_read_only()
		and state.live_grenades.is_read_only() and state.covers.is_read_only() and state.last_seen.is_read_only(), "Nested read-only snapshot")
	game._decide(0)
	place(b, 17)
	game.act(1.0 / 60.0)
	state = game.snapshot(0)
	expect(a.shots == 0 and state.enemies.is_empty(), "Recheck line of sight before shot")
	expect(state.last_seen[1] == Vector3(5, 0, 0), "Hidden enemy cannot update last seen")
	game.advance(0.5, false)
	state = game.snapshot(0)
	expect(is_equal_approx(state.last_seen_age[1], 0.5) and shelter in state.safe_covers, "Recent sighting protects the same flank")
	game.advance(3, false)
	state = game.snapshot(0)
	expect(state.safe_covers.is_empty() and state.last_seen[1] == Vector3(5, 0, 0), "Stale contact retains position but stops guiding cover")
	place(a, -19.01, 30.0)
	place(b, 19.01, 30.0)
	expect(game.snapshot(0).squad[0].contacts.is_empty(), "No contact past 38 m")
	place(a, -19, 30.0)
	place(b, 19, 30.0)
	game.snapshot(0)
	game.advance(1, false)
	state = game.snapshot(0)
	expect(state.enemies.size() == 1 and state.last_seen_age[1] == 0, "Contact at 38 m resets sighting age")
	place(a, -4)
	place(b, 0, 2.4)
	var start := Vector3(-4, 1.1, 0)
	var end := Vector3(4, 1.1, 0)
	game.alarm = false
	game._suppress(0, start, end)
	expect(b.suppression == 0 and not game.alarm, "Distant shot does not suppress or raise the alarm")
	place(a, -17) # Keep the house between them while the hearing timer expires.
	var listener: Dictionary = game.snapshot(1).squad[0]
	expect(listener.suppressed_from == Vector3.ZERO and listener.suppressed_age == INF, "No source before first near pass")
	game.advance(3.5, false)
	place(b, 0, 1.6)
	for i in 5:
		game._suppress(0, start, end)
	expect(b.suppression == 1 and a.suppression == 0, "Near passes cap at one")
	expect(game.alarm and game.alarm_pos == start and game.alarm_age == 0, "Suppression immediately reports the muzzle")
	state = game.snapshot(1)
	expect(state.squad[0].suppressed_from == start and state.squad[0].suppressed_age == 0, "Near pass records muzzle position and time")
	expect(state.enemies.is_empty() and shelter in state.safe_covers, "Near pass alone gives a direction for shelter")
	game.advance(0.5, false)
	expect(game.snapshot(1).squad[0].suppressed_age == 0.5 and state.squad[0].suppressed_age == 0, "Age advances without mutating earlier snapshots")
	expect(b.suppression > 0 and b.suppression < 1, "Suppression decays")
	game._suppress(0, end, start)
	expect(game.alarm_pos == start and game.alarm_age == 0.5, "Later fire cannot reset the first alarm")
	listener = game.snapshot(1).squad[0]
	expect(listener.suppressed_from == end and listener.suppressed_age == 0, "Latest near pass replaces source and resets age")
	game.advance(6.0, false)
	expect(b.suppression == 0, "Suppression clears")
	expect(game.snapshot(1).safe_covers.is_empty(), "A stale shot no longer guides cover")
	guess.toss = map.lookout_pos
	game._decide(0)
	expect(a.intent.get("throw_target") == map.lookout_pos, "AI throw intent preserves the tower deck height")
	place(a, -5)
	place(b, 5)
	await frames(2)
	guess.toss = null
	guess.flash = b.position
	b.fire_delay = 2.0
	game._throw(a, a.position + Vector3.RIGHT * 13.51, "flash")
	expect(a.flashes == 1 and game.flash_throws == 0, "Flash range capped at 13.5 m")
	a.grenade_cd = 4.0
	game._decide(0)
	game.act(1.0 / 60)
	var armed: Dictionary = game.snapshot(0).squad[0]
	expect(armed.flashes == 0 and game.flash_throws == 1 and armed.flash_cd == 6 and armed.grenade_cd < 4 and armed.grenades == 2,
		"AI flash works during frag cooldown and starts its own timer")
	await frames(60)
	expect(b.condition == "ready" and game.thrower.live_grenades.size() == 1, "Landed flash gives time to react")
	await frames(30)
	expect(b.condition == "stun" and not b.can_shoot() and b.time_left == 2.5, "Fused flash stuns AI for 2.5 s")
	state = game.snapshot(1)
	expect(state.squad[0].casualty_age == INF, "A flash is not a casualty")
	game.advance(2.5, false)
	expect(b.condition == "ready", "Flash wears off")
	game.alarm = false
	b.vest_hits_left = 3
	b.hit(false, false, false, 1.0, false, true, start)
	expect(b.condition == "ready" and game.alarm and game.alarm_pos == start, "Even without suppression, an armour hit reports the muzzle")
	b.down(false)
	game.advance(1.0, false)
	expect(game.snapshot(1).squad[0].casualty_age == 1.0, "Squad sees elapsed time since a buddy fell")
	b.revive()
	expect(game.snapshot(1).squad[0].casualty_age == INF, "Rescue clears casualty age")
	b.down(false)
	game.advance(2, false)
	b._die()
	expect(game.snapshot(1).squad[0].casualty_age == 2.0, "Finishing a downed unit does not count as another loss")
	game.queue_free()
	await frames(2)

	game = Battle.new()
	root.add_child(game)
	game.start(map, [Astra.new(), Astra.new()], 1942, null, duel)
	a = game.fighters[0]
	b = game.fighters[1]
	place(a, -5)
	place(b, 5)
	# Keep both alive long enough to observe the first exchange, regardless of aim rolls.
	a.grenades = 0
	a.flashes = 0
	b.grenades = 0
	a.grace = 0.8
	b.grace = 0.8
	await frames(13)
	expect(a.shots + b.shots == 0, "No shot before either soldier has reacted")
	await frames(39)
	expect(a.shots > 0 and b.shots > 0 and game.first_fire >= 0, "1v1 autonomous crossfire")
	expect(a.ammo == 4 and b.ammo == 4, "Shared Kar magazine and cycle")
	await frames(900)
	expect(a.condition != "ready" or b.condition != "ready", "Physical hit causes a casualty")
	game.queue_free()
	await frames(2)

	game = FiringLane.new()
	root.add_child(game)
	game.start(map, [Astra.new(), Astra.new()], 1943)
	game.set_physics_process(false)
	for u in game.fighters:
		expect(u.nav.avoidance_enabled, "Navigation avoidance for %d" % u.id)
	a = game.fighters[0]
	b = game.fighters[5]
	for u in game.fighters:
		if u.side == 1 and u != b:
			place(u, 18, 8 + u.slot)
	place(b, 3)
	b.grace = 2
	expect(game._profile(b, false) == 1.0 and game._profile(b, true) == 0.45, "Head-only profile over a wall")
	b.braced = true
	b.velocity = Vector3.RIGHT * 2.5
	expect(game._profile(b, true) == 0.45 and game._profile(b, false) == 0.45, "Brace and head-only count once")
	b.velocity.x = 2.51
	expect(is_equal_approx(game._profile(b, true), 0.45 * 0.72), "Running and cover penalties stack")
	b.braced = false
	expect(game._profile(b, false) == 0.72, "Running in the open")
	b.velocity = Vector3.ZERO
	await frames(2) # Sync hitboxes after moving the garrison out of the firing lane.
	var pump: Battle.Fighter = game.fighters[2]
	pump.avatar.rotation.y = -PI / 2
	place(pump, -3)
	expect(game.snapshot(0).last_seen.is_empty(), "Unreported contact before first shot")
	game._shoot(pump, b)
	expect(game.snapshot(0).last_seen.get(b.id) == b.position, "Firing shares the target without waiting one second")
	game._shoot(pump, b)
	expect(pump.shots == 1 and pump.ammo == 6 and is_equal_approx(pump.fire_delay, 0.72), "M1897 fires one shell per cycle")
	expect(game.paths.size() == 7 and game.paths.all(func(dir): return game.paths.count(dir) == 1),
		"One AI shotgun shell produces seven distinct pellet paths")
	expect(b.condition == "ready" and b.grace == 2, "Pellets respect pre-existing protection")
	place(pump, -20)
	for slot in [1, 3]:
		var shooter: Battle.Fighter = game.fighters[slot]
		place(shooter, -3)
		if slot == 3:
			game._shoot(shooter, b)
			expect(shooter.shots == 0, "LMG cannot fire unsupported")
			shooter.avatar.crawling = true
			shooter._pose(0.4)
		for frame in 60:
			shooter.tick(1.0 / 60.0)
			if shooter.fire_delay <= 0:
				game._shoot(shooter, b)
		expect(shooter.shots == (11 if slot == 1 else 13), "Automatic rate over one second, slot %d" % slot)
		place(shooter, -20)
	place(a, 0)
	place(b, 1)
	place(game.fighters[6], -7, 0.4)
	a.avatar.rotation.y = PI / 2
	game.snapshot(0)
	game.advance(1, false)
	state = game.snapshot(0)
	expect(5 in state.squad[0].visible and 6 in state.squad[0].visible and shelter not in state.safe_covers,
		"A second angle exposes the first gun's blind side")
	game._score(3)
	expect(game.held == 0 and game.winner == -1, "Contested objective gives no control")
	place(b, 6)
	game._score(14.9)
	expect(game.winner == -1, "Short visit cannot win")
	place(b, 1)
	game._score(0.1)
	expect(game.held == 0, "Contested objective resets timer")
	place(b, 6)
	game._score(15)
	expect(game.winner == 0, "Fifteen uninterrupted seconds break through")
	place(pump, 1)
	pump.tick(1.0)
	pump.motion = 0
	b.grace = 0
	game.random.seed = 1939
	expect(b.vest == 1, "Target still has its light vest")
	game._shoot(pump, b)
	expect(b.condition == "dead" and pump.shots == 2, "One AI blast defeats a light vest")
	game.queue_free()
	await frames(2)
	game = Battle.new()
	root.add_child(game)
	game.start(map, [Astra.new(), Astra.new()], 1943)
	game.set_physics_process(false)
	game._score(119.9)
	expect(game.winner == -1, "Full two minutes to attack")
	game._score(0.1)
	expect(game.winner == 1, "Defence wins at 120 seconds even without contact")
	b = game.commanders[1]
	b.hit(false, true, true)
	expect(b.condition == "dead" and b.player_credit and not game.alarm, "Silent takedown keeps kill credit without alerting the garrison")
	game.fighters[6]._die()
	expect(game.alarm, "Ordinary casualty still alerts the garrison")
	await check_dive(map)
	print("BATTLE CHECK  %d/%d" % [count - problems.size(), count])
	quit(int(not problems.is_empty()))

func check_dive(map: Battle.Village) -> void:
	game.free()
	game = Battle.new()
	root.add_child(game)
	game.start(map, [Guess.new(), Guess.new()], 1939, null, Battle.formation_options(["--attack=1", "--defend=1"]))
	game.set_physics_process(false)
	var u: Battle.Fighter = game.commanders[0]
	place(u, 1, 30)
	var bomb := Vector3(0, 0.08, 30)
	game.thrower.live_grenades.append(bomb)
	game.thrower.landed.emit(bomb)
	game.advance(0.24, false)
	expect(game.dives == 0 and game.snapshot(0).live_grenades.is_empty(), "No dive or early brain dodge before 0.25 s")
	var roll := RandomNumberGenerator.new()
	roll.seed = 1939
	while roll.randf() >= 0.65:
		roll.seed += 1
	game.random.seed = roll.seed
	game.advance(0.01, false)
	expect(game.dives == 1 and u.avatar.low_profile() and not u.can_shoot(), "Dive starts on the first eligible tick")
	for i in 21:
		await physics_frame
		u.follow(1.0 / 60, u.position, false)
	expect(u.position.distance_to(Vector3(3.2, 0, 30)) < 0.01 and u.avatar.crawling, "AI dives 2.2 m away in 0.35 s")
	game._dodge_blast(bomb)
	expect(game.dives == 1, "No second dive during recovery")
	u.avatar.stop_dive()
	u.avatar.crawling = false
	u.avatar.dive_cd = 0
	u.position.y = 1.6
	expect(not u.avatar.can_dive(u), "Never dive off a parapet")
	place(u, 4.51, 30)
	for i in 20:
		game._dodge_blast(bomb)
	expect(game.dives == 1, "Ignore bombs beyond 4.5 m")
	place(u, 2, 30)
	game.random.seed = 1940
	for i in 1000:
		game._dodge_blast(bomb)
		u.avatar.stop_dive()
		u.avatar.crawling = false
		u.avatar.dive_cd = 0
	expect(absi(game.dives - 651) < 45, "65 percent dive chance per eligible landing")
