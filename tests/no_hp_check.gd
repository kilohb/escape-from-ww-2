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

# Exercise armour, casualties and credit independently of the aim roll.
func run() -> void:
	game = preload("res://range.tscn").instantiate()
	root.add_child(game)
	await frames(5)
	var f = game.field
	tap(KEY_3)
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
	bare.hit(false, true)
	expect(f.exp == 100, "Repeated collision cannot award EXP again")
	var light = f.units[3]
	tap(KEY_1)
	f.gunshot({"collider": light, "shape": 1})
	expect(light.condition == "ready" and light.inventory.broken() and light.helmet == 1 and f.exp == 100, "Light vest blocks one torso shot")
	light.hit(true, true)
	expect(light.condition == "down" and light.helmet == 1 and light.helmet_layers == 0, "Helmet I breaks on first headshot")
	light.hit(false, true)
	expect(light.condition == "down", "Initial down grace")
	expect(light.revive() and not light.player_credit and light.vest == 0 and light.helmet_layers == 0, "Rescue never replaces armour")
	tap(KEY_5)
	var prior: int = game.rng.state
	f.gunshot({"collider": light, "shape": 1})
	expect(light.condition == "dead" and f.exp == 200 and game.rng.state == prior, "Bare sniper hit kills without rolling")
	var heavy = f.units[4]
	expect(heavy.vest_hits_left == 3, "Standard vest starts with three stops")
	for i in 3:
		tap(KEY_6 if i == 1 else KEY_3)
		f.gunshot({"collider": heavy, "shape": 1})
		expect(heavy.condition == "ready" and heavy.vest_hits_left == 2 - i and heavy.helmet == 2, "Blocked hit %d" % (i + 1))
	game.rng.seed = 1939
	heavy.hit(false, true)
	expect(heavy.condition == "down" and heavy.vest == 0 and f.exp == 200, "Fourth hit downs without kill credit")
	heavy.tick(30.1)
	expect(heavy.condition == "dead" and f.exp == 300, "Bleeding out awards once")
	tap(KEY_T)
	await frames(4)
	f = game.field
	tap(KEY_5)
	heavy = f.units[4]
	f.gunshot({"collider": f.units[3], "shape": 1})
	expect(f.units[3].condition == "ready" and f.units[3].inventory.broken(), "One light layer absorbs sniper excess power")
	f.gunshot({"collider": heavy, "shape": 1})
	expect(heavy.vest_hits_left == 1 and heavy.helmet == 2, "Sniper removes two vest layers")
	f.gunshot({"collider": heavy, "shape": 1})
	expect(heavy.inventory.broken() and heavy.condition == "ready", "Last layer absorbs sniper excess power")
	for variant in [3, 4]:
		heavy.inventory.set_vest(variant)
		expect(heavy.vest_hits_left == 4, "T3 variant %d starts with four layers" % variant)
		for left in [2, 0]:
			f.gunshot({"collider": heavy, "shape": 1})
			expect(heavy.vest_hits_left == left and heavy.condition == "ready", "T3 stops two sniper rounds")
	f.units[8].hit(false, true, true)
	expect(f.units[8].condition == "dead" and f.units[8].vest == 1, "Silent kill bypasses vest")
	prior = game.rng.state
	f._burst(f.units[7].position + Vector3.UP, "grenade")
	expect(f.units[7].condition == "dead" and game.rng.state == prior, "Explosion kills bare target without rolling")
	tap(KEY_B)
	await frames(4)
	var me = game.field.me
	me.hit(true, false)
	expect(me.condition == "stun" and is_equal_approx(me.time_left, 1.8) and me.helmet == 2
		and me.helmet_layers == 1 and me.vest_hits_left == 3, "Helmet II keeps its shell, stuns for 1.8 s and preserves vest")
	me.tick(1.81)
	expect(me.condition == "ready", "Stun expires")
	me.hit(true, false)
	expect(me.condition == "down" and me.helmet == 2 and me.helmet_layers == 0, "Second head hit breaks helmet II and downs")
	expect(me.revive() and me.helmet_layers == 0 and me.vest_hits_left == 3, "Rescue keeps broken helmet and unspent vest")
	me.hit(true, false)
	expect(me.condition == "dead", "Spent helmet means lethal head hit despite vest")
	var light_enemy = game.field.units[3]
	light_enemy.hit(true, true)
	light_enemy.revive()
	light_enemy.hit(true, true)
	expect(light_enemy.condition == "dead" and light_enemy.helmet == 1 and light_enemy.helmet_layers == 0,
		"Rescued helmet I casualty dies on next headshot")
	tap(KEY_T)
	await frames(4)
	f = game.field
	expect(f.me.helmet == 2 and f.me.helmet_layers == 2 and f.me.vest_hits_left == 3, "Restart resets protection")
	tap(KEY_E)
	shoot(true)
	await frames(95)
	shoot(false)
	expect(f.units[0].condition == "ready" and f.units[6].condition == "ready" and f.stock.medkit == 1 and f.exp == 100, "One kit still rescues two")
	tap(KEY_B)
	tap(KEY_F3)
	tap(KEY_F3)
	await frames(4)
	f = game.field
	f.me.hit(false, false)
	expect(f.difficulty == 0 and f.me.vest == 0 and f.me.condition in ["down", "dead"], "Easy does not absorb an unarmored hit")
	for target in [f.me, f.units[2]]:
		game.rng.seed = 1939
		var downs := 0
		for i in 1000:
			target._state("ready")
			target.grace = 0
			target.hit(false, false, false, 1.0, false, true)
			downs += int(target.condition == "down")
		var expected := 500 if target == f.me else 550
		expect(absi(downs - expected) <= 45, "AI torso shots on bare %s down %d/1000" % [target.team, downs])
	# The demo equips soldiers without inventories.
	var legacy = f._spawn("ally", Vector3.ZERO, 2, 0.0)
	legacy.hit(true, false)
	expect(legacy.helmet == 1 and legacy.condition == "stun" and legacy.time_left == 2.0, "Demo keeps the original helmet downgrade")
	legacy.hit(true, false)
	expect(legacy.helmet == 0 and legacy.condition == "down", "Demo keeps the original second headshot")
	print("NO HP CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
