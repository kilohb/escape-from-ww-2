extends "res://tests/range_check.gd"

const Battle := preload("res://ai/battle.gd")
const REACTION_SEED := 1976 # First three nearby soldiers notice at 0.29 s, 0.87 s, never.

class FiringLane extends "res://ai/battle.gd":
	var paths: Array[Vector3] = []
	var impact: Vector3

	func _suppress(side: int, start: Vector3, end: Vector3, weapon := 0, suppressed := {}) -> void:
		impact = end
		paths.append(start.direction_to(end))
		super._suppress(side, start, end, weapon, suppressed)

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
	game.start(map, 1939, null, duel)
	game.brains = [guess, Guess.new()]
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
		and state.squad[0].live_grenades.is_read_only() and state.covers.is_read_only() and state.last_seen.is_read_only(), "Nested read-only snapshot")
	game._decide(0)
	place(b, 29, -6) # Behind the eastern farmhouse, not a low parapet.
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
	game.start(map, 1942, null, duel)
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
	game.start(map, 1943)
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
	b.velocity = Vector3.RIGHT * 3.5
	expect(game._profile(b, true) == 0.45 and game._profile(b, false) == 0.45, "Brace and head-only count once")
	b.velocity.x = 3.51
	expect(is_equal_approx(game._profile(b, true), 0.45 * 0.72), "Running and cover penalties stack")
	b.inventory.rig = "rig_mobility_t3"
	b.normal_run = true
	expect(is_equal_approx(game._profile(b, false), 0.45 * 0.72), "Bracing excludes the mobility bonus")
	b.braced = false
	expect(is_equal_approx(game._profile(b, true), 0.45 * 0.72 * 0.94), "Running without a brace earns T3 mobility")
	b.inventory.rig = "rig_combat_t3"
	b.normal_run = false
	b.velocity.x = 3.1
	expect(game._profile(b, false) == 1.0, "Full-speed quiet walk earns no evasion")
	b.velocity.x = 5.4 * Battle.Guns.GUNS[5].speed
	expect(game._profile(b, false) == 0.72, "Even an MG 34 run earns evasion")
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
	expect(is_equal_approx(b.suppression, 0.34 * 0.7), "Seven pellets trigger just one near-shot suppression")
	pump.ammo = 0
	pump.reload_left = 0.01
	pump.follow(0.02, pump.position, false)
	expect(pump.ammo == 7 and pump.reserve == 3 and pump.inventory.pack[0].count == 3, "AI reload leaves the three real shotgun rounds it can drop")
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
	expect(b.condition == "ready" and b.vest_hits_left == 0 and pump.shots == 2, "One AI blast spends the light vest without extra pellet damage")
	b.vest = 3
	pump.tick(1.0)
	game.random.seed = 1939
	game._shoot(pump, b)
	expect(b.condition == "ready" and b.vest_hits_left == 2, "One AI pump volley removes at most two heavy layers")
	b.velocity.x = 3.51
	b.avatar.crawling = true
	b._pose(0.4)
	expect(is_equal_approx(game._profile(b, true), 0.30), "Posture, speed and cover combined cannot slip below 0.30")
	game.queue_free()
	await frames(2)
	game = Battle.new()
	root.add_child(game)
	game.start(map, 1943)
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
	await check_hazards(map)
	await check_warning(map)
	await check_dive(map)
	print("BATTLE CHECK  %d/%d" % [count - problems.size(), count])
	quit(int(not problems.is_empty()))

func check_hazards(map: Battle.Village) -> void:
	game.free()
	game = Battle.new()
	root.add_child(game)
	game.start(map, 1939, null, Battle.formation_options(["--attack=1", "--defend=2"]))
	game.set_physics_process(false)
	var a: Battle.Fighter = game.commanders[0]
	var b: Battle.Fighter = game.commanders[1]
	var medic: Battle.Fighter = game.fighters[2]
	place(a, -7)
	place(b, 7)
	place(medic, 8)
	a.avatar.rotation.y = -PI / 2
	await frames(2)
	game._suppress(0, a.position + Vector3.UP, b.position + Vector3.UP, 10)
	expect(b.heard_age == INF and b.suppression > 0, "Suppressed Sten keeps near-shot pressure without sound contact")
	game._share(a, b)
	game.thrower._smoke(Vector3.ZERO)
	await frames(62)
	var s: Dictionary = game.snapshot(0)
	var order: Dictionary = Battle.Brain.new().decide(s)[a.id]
	expect(not game._sees(a, b) and order.throw_target == Vector3.ZERO, "AI targets smoke on the line to recent contact")
	a.grenades = 0
	order = Battle.Brain.new().decide(game.snapshot(0))[a.id]
	expect(order.get("suppress_id") == b.id and order.fire_target == -1, "Fallback suppresses the saved position without a live ID lock")
	game._decide(0)
	game._next_decision = 0.2
	b.grace = 2.0
	game.act(1.0 / 60.0)
	expect(a.shots == 1 and game.last_seen_age[0][b.id] == 0 and not game._sees(a, b), "Blind order fires through smoke without a visible target")
	b.grace = 0.0
	game.last_seen_age[0][b.id] = 3.0
	order = Battle.Brain.new().decide(game.snapshot(0))[a.id]
	expect(not order.has("suppress_id"), "Three-second-old sightings cannot trigger blind suppression")
	game.thrower.cut_smoke(Vector3.ZERO, Vector3.RIGHT)
	expect(game._sees(a, b) and game._sees(b, a), "AI can see through the same opening in both directions")
	b.down(false)
	medic.avatar.treating = true
	medic.treatment = 1.0
	medic.braced = true
	game.thrower._ignite(b.position, false)
	game.act(1.0 / 60)
	expect(medic.intent.has("evacuate") and medic.intent.move_target.distance_to(b.position) >= 3.1
		and not medic.braced and not medic.avatar.treating and medic.treatment == 0, "AI leaves fire immediately and cancels treatment")
	expect(game.snapshot(1).squad[0].aid_pos == null, "AI never sends a medic into fire")

func check_warning(map: Battle.Village) -> void:
	game.free()
	game = FiringLane.new()
	root.add_child(game)
	game.start(map, 1939, null, Battle.formation_options(["--attack=1", "--defend=1"]))
	game.set_physics_process(false)
	var player: Battle.Fighter = game.commanders[0]
	var guard: Battle.Fighter = game.commanders[1]
	game.me = player
	player.collision_layer = Battle.Soldier.PLAYER
	player.vest = 2
	place(player, -11, 30)
	place(guard, 11.01, 30)
	await frames(2)
	# Replay an accurate body shot so a miss cannot hide a failed exemption.
	var roll := RandomNumberGenerator.new()
	roll.seed = 1939
	while roll.randf() < 0.12 or roll.randf() >= 0.04:
		roll.seed += 1
	var hits := func() -> bool:
		guard.motion = 0
		guard.heat = 0
		guard.fire_delay = 0
		player.vest_hits_left = 3
		player.suppression = 0
		game.random.seed = roll.seed
		game._shoot(guard, player)
		return player.vest_hits_left < 3
	expect(not hits.call() and player.suppression > 0 and game.impact.y == 0
		and game.impact.distance_to(player.position) > 0.8, "Warning hits dirt and suppresses without injury at 22.01 m")
	game.remaining -= 1.49
	expect(not hits.call() and player.suppression > 0, "Still protected after 1.49 s")
	guard.weapon = 4
	expect(hits.call(), "Sniper bypasses warning")
	guard.weapon = 1
	place(guard, 11, 30)
	expect(hits.call(), "No warning at exactly 22 m")
	place(guard, 11.01, 30)
	game.remaining -= 0.01
	expect(hits.call(), "First shot clock expires after 1.50 s without renewal")
	game._warning_until.clear()
	game.me = null
	player.collision_layer = Battle.Soldier.NPC
	expect(hits.call(), "No protection for AI targets")
	game.me = player
	player.collision_layer = Battle.Soldier.PLAYER
	guard.position = map.lookout_pos
	place(player, -25, guard.position.z)
	await frames(2)
	expect(hits.call(), "Tower gunner bypasses warning even with a G43")
	expect(guard.shots == 7 and guard.ammo == 3, "Warning rounds consume ammo as usual")

func check_dive(map: Battle.Village) -> void:
	game.free()
	game = Battle.new()
	root.add_child(game)
	game.start(map, 1939, null, Battle.formation_options(["--attack=4", "--defend=1"]))
	game.set_physics_process(false)
	var fast := 0
	var slow := 0
	var missed := 0
	for i in 3000:
		var wait: float = game._reaction_delay()
		if wait >= 0.25 and wait <= 0.40:
			fast += 1
		elif wait >= 0.65 and wait <= 0.90:
			slow += 1
		elif wait == INF:
			missed += 1
	print("Grenade responses fast/slow/none ", [fast, slow, missed])
	expect(fast + slow + missed == 3000 and absi(fast - 900) < 90 and absi(slow - 1350) < 90
		and absi(missed - 750) < 90, "Independent 30/45/25 reaction windows")
	var first: Battle.Fighter = game.fighters[0]
	var second: Battle.Fighter = game.fighters[1]
	var distracted: Battle.Fighter = game.fighters[2]
	place(first, 1.4, 30)
	place(second, -1.4, 30)
	place(distracted, 0, 31.4)
	place(game.fighters[3], 4.71, 30)
	var point := Vector3(0, 0, 30)
	game.random.seed = REACTION_SEED
	game.thrower.launch(point + Vector3(-8, 1.35, 0), point, "grenade", false)
	await game.thrower.landed
	await frames(14)
	var before: Dictionary = game.snapshot(0)
	expect(game.dives == 0 and not before.has("live_grenades") and before.squad.all(func(u): return u.live_grenades.is_empty()),
		"No grenade in team or personal intel before noticing")
	for tick in 62:
		await physics_frame
		for u in [first, second]:
			if u.avatar.dive_left > 0:
				u.follow(1.0 / 60, u.position, false)
		if tick == 12:
			var squad: Array = game.snapshot(0).squad
			expect(game.dives == 1 and not first.can_shoot() and first.avatar.low_profile(), "Fast responder dives first")
			expect(squad[0].live_grenades.size() == 1 and squad[1].live_grenades.is_empty()
				and squad[2].live_grenades.is_empty() and before.squad[0].live_grenades.is_empty(), "No early or retroactive warning")
		if tick == 32:
			expect(first.position.distance_to(Vector3(3.6, 0, 30)) < 0.01 and first.avatar.crawling and game.dives == 1,
				"First soldier dives 2.2 m while the second still has no warning")
		if tick == 47:
			expect(game.dives == 2 and second.avatar.low_profile() and distracted.live_grenades.is_empty()
				and game.fighters[3].live_grenades.is_empty(), "Late dive, no response from distracted or distant soldiers")
	expect(first.condition == "ready" and distracted.condition in ["dead", "down"], "One frag leaves a survivor and a casualty")
	expect(game.fighters.all(func(u): return u.live_grenades.is_empty()), "Personal warnings expire on detonation")
	first.avatar.stop_dive()
	first.avatar.crawling = false
	first.avatar.dive_cd = 0
	first.position.y = 1.6
	expect(not first.avatar.can_dive(first), "Never dive off a parapet")
	# A late reaction bound to the flash shell expires with its 0.5 s fuse.
	place(first, 1.4, 30)
	place(second, -1.4, 30)
	game.random.seed = REACTION_SEED
	game.thrower.launch(point + Vector3(-8, 1.35, 0), point, "flash", false)
	await game.thrower.landed
	await frames(60)
	expect(game.dives == 3 and second.condition == "stun" and second.live_grenades.is_empty(), "No late dodge after a flash")
