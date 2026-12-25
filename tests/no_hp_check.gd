extends "res://tests/range_check.gd"

# Repeat clear contacts, resetting only the target between independent hits.
func sample_mp40(contact: Dictionary) -> void:
	var f = game.field
	var bare = contact.collider
	game.rng.seed = 1939
	var downs := 0
	var deaths := 0
	for i in 1000:
		bare._state("ready")
		bare.grace = 0
		f.gunshot(contact)
		downs += int(bare.condition == "down")
		deaths += int(bare.condition == "dead")
	expect(downs + deaths == 1000 and absi(downs - 300) <= 45, "Unarmored body hits split 30/70")
	expect(f.exp == deaths * 100, "Only deaths award EXP")
	var heavy = f.units[4]
	var prior: int = game.rng.state
	f.gunshot({"collider": heavy, "shape": 1})
	expect(heavy.vest_hits_left == 2 and game.rng.state == prior, "MP 40 removes one layer without rolling")
	print("MP 40 seed=1939  bare/1000 down=", downs, " dead=", deaths)

# Aligned torso throughout a moving burst, including follow-up shots after a down.
func moving_burst(metres: int, tier: int) -> void:
	var f = game.field
	var target = f.units[2 + tier]
	var gun: Dictionary = game.WeaponData.GUNS[game.weapon]
	game.rng.seed = 1939
	game.stance_motion = 1.0
	var kills := 0
	for trial in 1000:
		target._state("ready")
		target.vest = tier
		target.grace = 0
		game.heat = 0
		for shot in 20:
			if game.rng.randf() < f.trial_chance(metres, true):
				f.gunshot({"collider": target, "shape": 1})
				if target.condition == "dead":
					kills += 1
					break
			target.tick(gun.rate)
			game.heat = move_toward(minf(1, game.heat + gun.heat), 0, gun.rate * game.WeaponData.COOLING)
	print("Moving MP 40 ", metres, " m tier ", tier, " kills within 20 rounds ", kills, "/1000")
	expect(kills >= 900, "Moving MP 40 kills at %d m, tier %d" % [metres, tier])

# Feed the same collision through both damage modes, independent of spread.
func run() -> void:
	game = preload("res://range.tscn").instantiate()
	root.add_child(game)
	await frames(5)
	var f = game.field
	expect(f.me.no_hp and f.units.all(func(u): return u.no_hp), "Default drill uses no HP for both teams")
	tap(KEY_2)
	var bare = f.units[2]
	point(bare.avatar.body_center())
	await frames(3)
	var contact: Dictionary = game.shot_trace(0)
	expect(contact.collider == bare and contact.shape == 1, "Clear MP 40 torso shot")
	sample_mp40(contact)
	for metres in [8, 10]:
		for tier in [0, 1]:
			moving_burst(metres, tier)
	tap(KEY_T)
	await frames(4)
	f = game.field
	bare = f.units[2]
	f.gunshot({"collider": bare, "shape": 0})
	expect(bare.condition == "dead" and f.exp == 100, "Unprotected head hit kills")
	bare.hit(34, false, true)
	expect(f.exp == 100, "Repeated collision cannot award EXP again")
	var light = f.units[3]
	tap(KEY_1)
	f.gunshot({"collider": light, "shape": 1})
	expect(light.condition == "down" and light.vest == 0 and light.helmet == 1 and f.exp == 100, "Light vest trades for a down")
	light.hit(100, false, true)
	expect(light.condition == "down", "Initial down grace")
	expect(light.revive() and not light.player_credit and light.vest == 0 and light.hp == 0, "Rescue without new vest or HP")
	tap(KEY_4)
	var prior: int = game.rng.state
	f.gunshot({"collider": light, "shape": 1})
	expect(light.condition == "dead" and f.exp == 200 and game.rng.state == prior, "Bare sniper hit kills without rolling")
	var heavy = f.units[4]
	expect(heavy.vest_hits_left == 3, "Heavy vest starts with three stops")
	for i in 3:
		tap(KEY_5 if i == 1 else KEY_1)
		f.gunshot({"collider": heavy, "shape": 1})
		expect(heavy.condition == "ready" and heavy.vest_hits_left == 2 - i and heavy.helmet == 2, "Blocked hit %d" % (i + 1))
	heavy.hit(100, false, true)
	expect(heavy.condition == "down" and heavy.vest == 0 and f.exp == 200, "Fourth hit downs without kill credit")
	heavy.tick(30.1)
	expect(heavy.condition == "dead" and f.exp == 300, "Bleeding out awards once")
	tap(KEY_T)
	await frames(4)
	f = game.field
	tap(KEY_4)
	heavy = f.units[4]
	f.gunshot({"collider": f.units[3], "shape": 1})
	expect(f.units[3].condition == "dead" and f.units[3].vest == 0, "Sniper penetrates light vest")
	f.gunshot({"collider": heavy, "shape": 1})
	expect(heavy.vest_hits_left == 1 and heavy.helmet == 2, "Sniper removes two vest layers")
	f.gunshot({"collider": heavy, "shape": 1})
	expect(heavy.vest == 0 and heavy.condition == "down", "Last two layers spent together prevent penetration")
	f.units[8].hit(125, false, true, true)
	expect(f.units[8].condition == "dead" and f.units[8].vest == 1, "Silent kill bypasses vest")
	prior = game.rng.state
	f._burst(f.units[7].position + Vector3.UP, "grenade")
	expect(f.units[7].condition == "dead" and game.rng.state == prior, "Explosion kills bare target without rolling")
	tap(KEY_B)
	await frames(4)
	var me = game.field.me
	me.hit(150, true, false)
	expect(me.condition == "stun" and me.helmet == 1 and me.vest_hits_left == 3, "Helmet stun preserves vest")
	me.tick(2.1)
	expect(me.condition == "ready", "Stun expires")
	me.hit(105, true, false)
	expect(me.condition == "down" and me.helmet == 0, "Second head hit downs")
	expect(me.revive() and me.vest_hits_left == 3, "Unspent vest stays after rescue")
	me.hit(105, true, false)
	expect(me.condition == "dead", "No helmet means lethal head hit despite vest")
	tap(KEY_T)
	await frames(4)
	f = game.field
	expect(f.me.no_hp and f.me.vest_hits_left == 3, "Restart retains mode and resets protection")
	tap(KEY_3)
	shoot(true)
	await frames(95)
	shoot(false)
	expect(f.units[0].condition == "ready" and f.units[6].condition == "ready" and f.stock.medkit == 2 and f.exp == 100, "One kit still rescues two")
	tap(KEY_B)
	tap(KEY_F3)
	tap(KEY_F3)
	await frames(4)
	f = game.field
	f.me.hit(100 * f._incoming(), false, false)
	expect(f.difficulty == 0 and f.me.vest == 0 and f.me.condition in ["down", "dead"], "Easy does not absorb an unarmored hit")
	tap(KEY_F8)
	await frames(4)
	f = game.field
	expect(not f.me.no_hp and f.me.hp == 100 and not f.units[2].no_hp and f.exp == 0, "F8 restores original drill")
	f.me.hit(100 * f._incoming(), false, false)
	expect(f.me.condition == "ready" and f.me.hp == 40, "Easy HP reduction restored")
	tap(KEY_2)
	f.gunshot({"collider": f.units[2], "shape": 1})
	expect(f.units[2].condition == "ready" and f.units[2].hp == 66, "Original MP 40 damage restored")
	tap(KEY_F8)
	await frames(4)
	expect(game.field.me.no_hp and game.field.me.hp == 0, "F8 switches back to no HP")
	print("NO HP CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
