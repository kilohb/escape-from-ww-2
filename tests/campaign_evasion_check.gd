extends "res://tests/range_check.gd"

const STEP := 1.0/60
const Fighter := preload("res://ai/fighter.gd")


func run() -> void:
	game = preload("res://campaign/skirmish/match.gd").new()
	game.data = preload("res://campaign/map_db.gd").load_map("poland_1939")
	root.add_child(game)
	game.set_physics_process(false)
	await frames(2)
	verify(game,expect)
	print("CAMPAIGN EVASION  %d/%d"%[count-problems.size(),count])
	game.queue_free()
	await process_frame
	quit(int(not problems.is_empty()))


static func verify(battle, check: Callable) -> void:
	battle.join(-1)
	var saved: int = battle.rng.state
	battle.rng.seed = 1939
	var deck: Vector3 = battle.terrain.floor_at(Vector3(18,0,24))
	for u in battle.fighters:
		battle.guns.leave(u)
		battle._deploy(u,true)
		u.position = deck
	_clocks(battle,deck,check)
	for hz in [30,60,120]:
		_dive(battle,deck,hz,check)
	_crew(battle,check)
	for u in battle.fighters: battle._deploy(u,true)
	battle.hazards(STEP)
	battle.rng.state = saved


static func _clocks(battle, deck: Vector3, check: Callable) -> void:
	check.call(battle.reaction_delay(0,0)==0.25 and battle.reaction_delay(0.2499,1)==0.40
			and battle.reaction_delay(0.25,0)==0.80 and battle.reaction_delay(0.6499,1)==1.20
			and battle.reaction_delay(0.65,0)==INF,"Fast, slow and no-response thresholds")
	var shell := {"id":701,"point":deck,"left":1.6+STEP}
	battle.guns.shells.append(shell)
	battle.hazards(STEP)
	check.call(not shell.has("reactions") and not battle.danger_at(deck,true),"No advance knowledge of impact")
	var counts := [0,0,0]
	var consistent := true
	for tick in 96:
		shell.left = 1.6-tick*STEP
		battle.hazards(STEP)
		for u in battle.fighters:
			var key := Vector3i(shell.id,u.id,battle._life[u.id])
			var at: float = shell.reactions[key]
			if tick==0:
				var wait := 1.6-at
				counts[0 if wait<=0.4 else (1 if wait<=1.2 else 2)] += 1
				consistent = consistent and (wait>=0.25 and wait<=0.4 or wait>=0.8 and wait<=1.2 or wait==INF)
			consistent = consistent and battle.danger(u)==(shell.left<=at)
	check.call(consistent and counts.min()>0 and shell.reactions.size()==20,"Independent alert clocks "+str(counts))
	var first: Fighter = battle.fighters[0]
	var old: Dictionary = shell.reactions.duplicate()
	first.position.x += 10
	battle.hazards(STEP)
	first.position = deck
	battle.hazards(STEP)
	check.call(old==shell.reactions,"Leaving and re-entering never rerolls a live shell")
	battle.new_life(first)
	battle.hazards(STEP)
	check.call(shell.reactions.size()==21 and not battle.danger(first),"New life gets its own delay")
	battle.guns.shells.erase(shell)
	var second := {"id":702,"point":deck,"left":1.6}
	battle.guns.shells.append(second)
	first.position.x += 5.1
	battle.hazards(STEP)
	second.left = 0.2
	first.position = deck
	battle.hazards(STEP)
	var key := Vector3i(second.id,first.id,battle._life[first.id])
	check.call(second.reactions.size()==20 and second.reactions[key]<0 and not battle.danger(first),
			"Second shell gets fresh rolls, delayed entry cannot react instantly")
	battle.guns.shells.erase(second)
	battle.hazards(STEP)
	check.call(not battle.danger(first) and not battle.danger_at(deck,true),"Expired warnings leave no phantom impact")


static func _dive(battle, deck: Vector3, hz: int, check: Callable) -> void:
	var u: Fighter = battle.fighters[0]
	battle._deploy(u,true)
	u.position = deck
	var dt := 1.0/hz
	var shell := {"id":710+hz,"point":deck+Vector3.LEFT*0.75,"left":0.60,"reactions":{}}
	shell.reactions[Vector3i(shell.id,u.id,battle._life[u.id])] = 0.60
	battle.guns.shells.append(shell)
	battle.thrower.live_grenades.append(deck+Vector3.RIGHT*4.8)
	var grounded := true
	for i in roundi(0.60*hz):
		shell.left = 0.60-dt*i
		battle.hazards(dt)
		battle._infantry(u,dt)
		u._pose(dt)
		grounded = grounded and u.avatar.low_profile() and battle.terrain.valid(u.position) and u.position.is_equal_approx(battle.terrain.floor_at(u.position))
	check.call(deck.y>0.25 and grounded and absf(u.position.x-deck.x-2.2)<0.01,
			"%d Hz deck dive away from closer shell despite first grenade"%hz)
	battle.thrower.live_grenades.clear()
	battle._deploy(u,true)
	u.position = deck
	shell.point = deck+Vector3.LEFT*4.8
	shell.left = 1.0
	shell.reactions[Vector3i(shell.id,u.id,battle._life[u.id])] = 1.0
	battle.thrower.live_grenades.append(deck+Vector3.RIGHT*0.75)
	battle.hazards(dt)
	battle._infantry(u,dt)
	check.call(u.position.x<deck.x and u.avatar.dive_left==0,"%d Hz closer grenade takes priority"%hz)
	battle.thrower.live_grenades.clear()
	battle.guns.shells.erase(shell)


static func _crew(battle, check: Callable) -> void:
	var guns = battle.guns
	var saved: Array[Dictionary] = guns.items
	var delay: float = guns._assign_in
	var mg: Dictionary = saved.filter(func(g): return g.site==0 and g.kind=="mg_nest")[0].duplicate()
	var isolated: Array[Dictionary] = [mg]
	guns.items = isolated
	guns._assign_in = 3.0
	var u: Fighter = battle.fighters[10]
	guns._seat(mg,u)
	var shell := {"id":703,"point":mg.seat_pos,"left":1.60,"reactions":{}}
	shell.reactions[Vector3i(shell.id,u.id,battle._life[u.id])] = 1.35
	guns.shells.append(shell)
	battle.hazards(STEP)
	check.call(battle.danger_at(mg.seat_pos,true) and not battle.danger(u),"Block relief without alerting the current gunner early")
	mg.target = battle.sites[0].points[0]
	mg.check = 2.0
	mg.cooldown = 0
	mg.reload = 0
	var shots: int = mg.shots
	var wait := 0.0
	for tick in 40:
		wait = tick*STEP
		shell.left = 1.35-wait
		battle.hazards(STEP)
		guns.tick(STEP)
		if not mg.gunner: break
	check.call(not mg.gunner and wait>=0.4 and wait<=0.6+STEP and mg.shots==shots and u.position==mg.seat_pos,
			"MG stops at awareness and dismounts after %.3f s"%wait)
	guns.shells.erase(shell)
	guns.items = saved
	guns._assign_in = delay
