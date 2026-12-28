extends RefCounted

# A real match, paused only at the outer loop. Advance both weapon clocks
# and fuse timers explicitly so the exact boundaries also run under D3D12.
const STEP := 1.0/60.0
const Fighter := preload("res://ai/fighter.gd")


static func verify(battle,expect: Callable) -> void:
	var guns = battle.guns
	var mg: Dictionary
	var pit: Dictionary
	for g in guns.items:
		expect.call(battle.terrain.valid(g.seat_pos),g.id+" accessible")
		if g.site_id=="z_bridge":
			if g.kind=="mg_nest": mg = g
			else: pit = g
	expect.call(guns.items.size()==5 and mg and pit,"Both sectors have live positions")
	if not mg or not pit: return
	battle.join(-1)
	battle.rng.seed = 1939
	for u in battle.fighters:
		battle._deploy(u,true)
		guns.leave(u)
	guns.tick(0.51)
	expect.call(mg.crew and mg.crew.weapon==5 and pit.crew and pit.crew!=mg.crew,"Distinct automatic crews with MG priority")
	if not mg.crew or not pit.crew: return
	var target: Fighter = battle.fighters[0]
	target.position = battle.sites[0].points[0]
	target.equip_inventory(3)
	var gunner: Fighter = mg.crew
	gunner.position = mg.seat_pos
	battle.orders._index()
	await battle.get_tree().physics_frame
	var hits: int = battle.hits[1]
	guns.tick(STEP)
	expect.call(mg.gunner==gunner and mg.check>=0.25 and mg.check<=0.40 and mg.shots==0,
			"MG crew confirms before engaging")
	var center := target.position
	var lane := Vector3(-0.8,0,-0.6)
	target.position = battle.terrain.floor_at(mg.pos+lane*36.01)
	battle.orders._index()
	expect.call(battle.sight_range(gunner)==36 and not guns._direct(mg,gunner).is_finite(),"MG rejects 36.01 m")
	target.position = battle.terrain.floor_at(mg.pos+lane*35.99)
	expect.call(guns._direct(mg,gunner).is_finite(),"MG acquires inside 36 m on bridge")
	target.position = center
	battle.orders._index()
	guns.tick(mg.check-0.001)
	expect.call(mg.shots==0,"No early MG shot")
	guns.tick(STEP)
	expect.call(mg.gunner==gunner and mg.shots==1,"Defender mounts and engages across the bridge")
	expect.call(target.suppression>=0.67,"MG doubles near-miss suppression")
	expect.call(not battle.tracers.is_empty() and battle.tracers[-1].a.is_equal_approx(mg.muzzle_pos),"Live rounds start at moving muzzle")
	for i in 155: guns.tick(STEP)
	expect.call(battle.hits[1]>hits,"Defender's mounted shots hit")
	var player: Fighter = battle.fighters[14]
	battle.player = player
	player.position = mg.seat_pos+Vector3.RIGHT
	expect.call(guns.use(player) and mg.gunner==player and gunner.position.distance_to(player.position)>0.6,"Player relieves the defender")
	expect.call(battle.sight_range(player)==45,"Player MG sight independent of carried weapon")
	battle.aim = mg.pos+Vector3.BACK*25
	guns.tick(0.1)
	expect.call(is_equal_approx(absf(mg.facing.angle_to(mg.heading)),deg_to_rad(55)),"Limit traverse to 55 degrees")
	battle._deploy(target,true)
	target.position = battle.sites[0].points[0]
	target.equip_inventory(3)
	battle.aim = target.position
	await battle.get_tree().physics_frame
	guns.tick(STEP)
	_cover(battle,mg,target,expect)
	hits = battle.hits[1]
	battle.trigger = true
	for i in 320:
		guns.tick(STEP)
		if mg.reload>0: break
	expect.call(mg.shots==50 and mg.ammo==0 and is_equal_approx(mg.reload,3.6) and mg.heat>0,"Shared 50-round belt and hot barrel")
	expect.call(battle.hits[1]>hits and target.suppression>=0.67,"Player hits and suppresses")
	battle.trigger = false
	guns.tick(3.59)
	expect.call(mg.ammo==0,"Still reloading")
	guns.tick(0.01)
	expect.call(mg.ammo==50 and mg.heat==0,"Fresh belt after 3.6 seconds")
	battle.thrower._ignite(mg.seat_pos,false)
	guns.tick(STEP)
	expect.call(not mg.gunner and not guns.use(player),"Fire forces player out")
	battle.thrower.tick_fire(5.0,[])
	guns.tick(0.51)
	expect.call(mg.crew and mg.crew!=player,"Safe replacement dispatched")
	if mg.crew:
		mg.crew.position = mg.seat_pos
		guns.tick(STEP)
		battle.thrower.live_grenades.append(mg.seat_pos)
		battle.hazards(STEP)
		guns.tick(STEP)
		expect.call(not mg.gunner and not mg.crew,"Grenade forces AI off mount")
		battle.thrower.live_grenades.clear()
		battle.hazards(STEP)
		guns.tick(0.51)
		if mg.crew:
			var casualty: Fighter = mg.crew
			casualty.position = mg.seat_pos
			guns.tick(STEP)
			casualty.down(false)
			guns.release_casualties()
			expect.call(not mg.gunner and not mg.crew,"Wounded gunner releases seat the same frame")
			guns.tick(0.51)
			expect.call(mg.crew and mg.crew!=casualty,"Wounded gunner replaced")
			if mg.crew:
				var shots: int = mg.shots
				mg.crew.position = mg.seat_pos
				guns.tick(STEP)
				expect.call(mg.gunner and mg.check>=0.25 and mg.check<=0.40 and mg.shots==shots,
						"Replacement confirms the vacant MG seat")
				guns.leave(mg.gunner)
	await _mortars(battle,expect,pit,player)
	battle.join(-1)
	for u in battle.fighters:
		guns.leave(u)
		battle._deploy(u,true)
	battle.hazards(STEP)


static func _cover(battle,mg: Dictionary,target: Fighter,expect: Callable) -> void:
	# Replay a centre hit above and below the 0.74 cover threshold. The
	# lower roll also distinguishes a single cover factor from applying it twice.
	var saved: int = battle.rng.state
	var layers := target.vest_hits_left
	battle.rng.seed = 1939
	var rolls := {}
	for i in 64:
		var state: int = battle.rng.state
		battle.rng.randf() # spread
		var roll: float = battle.rng.randf()
		if roll>0.55 and roll<0.72: rolls.low = state
		if roll>0.76: rolls.high = state
		if rolls.size()==2: break
	expect.call(rolls.size()==2,"Deterministic rolls on both sides of cover")
	if rolls.size()==2:
		for trial in [[rolls.high,false,false,1],[rolls.high,true,false,0],
				[rolls.low,true,false,1],[rolls.low,true,true,0]]:
			target.vest_hits_left = layers
			target.braced = trial[1]
			target.velocity = Vector3.RIGHT*5.4 if trial[2] else Vector3.ZERO
			battle.rng.state = trial[0]
			battle.round_shot(mg.gunner,battle.guns.MG,mg.muzzle_pos,target.avatar.body_center(),1.0)
			expect.call(target.vest_hits_left==layers-trial[3],"Mounted MG impact, cover and mobility "+str(trial))
	target.braced = false
	target.velocity = Vector3.ZERO
	target.vest_hits_left = layers
	battle.rng.state = saved


static func _mortars(battle,expect: Callable,pit: Dictionary,player: Fighter) -> void:
	var guns = battle.guns
	expect.call(pit.crew!=null,"Mortar staffed")
	if not pit.crew: return
	var inner: Fighter = battle.fighters[0]
	var outer: Fighter = battle.fighters[1]
	battle._deploy(inner,true)
	battle._deploy(outer,true)
	inner.position = battle.sites[0].points[0]
	outer.position = inner.position+Vector3.RIGHT*2
	var gunner: Fighter = pit.crew
	gunner.position = pit.seat_pos
	player.position = pit.seat_pos+Vector3.RIGHT
	battle.orders.report(gunner,inner)
	battle.orders._index()
	guns.tick(0.21)
	expect.call(pit.gunner==gunner and guns.shells.is_empty() and guns.solution(pit,gunner,inner.position).blind,
			"Mortar cannot calibrate or fire from its own old report")
	var center := inner.position
	var contacts := [{"pos":center+Vector3.LEFT*12,"mg":false},{"pos":center,"mg":true}]
	expect.call(guns._priority(pit,gunner,contacts)==center,"Operating machine gun outranks isolated enemy")
	contacts[1].mg = false
	contacts.append({"pos":outer.position,"mg":false})
	expect.call(guns._priority(pit,gunner,contacts)==center,"Enemy group outranks isolated enemy")
	inner.position = battle.terrain.floor_at(pit.pos+Vector3.FORWARD*24)
	battle.orders._index()
	expect.call(guns._cluster(pit,gunner)==inner.position,"AI may use current direct sight without a report")
	inner.position = center
	player.position = battle.terrain.floor_at(center+Vector3.RIGHT*10)
	player.avatar.rotation.y = PI/2
	battle.orders._index()
	battle.orders._sense(player)
	var reports: Array = battle.orders.sightings(gunner)
	expect.call(reports.any(func(mark): return mark.observer_id==player.id and mark.target_id==inner.id),
			"Frontline sight transmits bridge contact "+str(reports))
	battle.elapsed += 2.0
	var edge: Dictionary = guns.solution(pit,gunner,center+Vector3.LEFT*3)
	expect.call(edge.calibrated and not edge.blind and is_equal_approx(edge.scatter,guns.scatter(edge.distance)),
			"Calibration includes 2 seconds and 3 metres")
	expect.call(guns.solution(pit,gunner,center+Vector3.LEFT*3.01).blind,"Reject calibration beyond 3 metres")
	battle.elapsed += 0.01
	guns.tick(0.21)
	expect.call(guns.solution(pit,gunner,center).blind and guns.shells.is_empty(),"Fading report cannot trigger fire")
	battle.orders._sense(player)
	player.position = inner.position+Vector3.RIGHT+Vector3.FORWARD*5.1
	guns.tick(0.21)
	expect.call(guns.shells.is_empty(),"Scatter safety extends beyond 5 metres")
	player.position = pit.seat_pos+Vector3.RIGHT
	guns.tick(0.21)
	expect.call(guns.shells.size()==1 and pit.cooldown==3.5,"AI mortar fires on a reported group")
	if guns.shells.is_empty(): return
	var shell: Dictionary = guns.shells[0]
	expect.call(shell.duration>=2.4 and shell.duration<=3.5 and shell.point.distance_to(inner.position)<3.5,"Mortar travel and scatter")
	var bearings: Array = guns.bearings(inner)
	expect.call(bearings.size()==1 and bearings[0].is_normalized() and guns.bearings(player).is_empty(),"Only enemy gets a bearing")
	battle.elapsed += 3.99
	expect.call(guns.bearings(inner).size()==1,"Bearing lasts four seconds")
	battle.elapsed += 0.02
	expect.call(guns.bearings(inner).is_empty(),"Mortar exposure expires")
	inner.position = shell.point
	outer.position = battle.terrain.floor_at(inner.position+Vector3.RIGHT*2.6)
	for u in [inner,outer]:
		u.equip_inventory(3)
	var layers := inner.vest_hits_left
	guns._flights(shell.left-1.61)
	expect.call(shell.left>guns.WARNING,"No early warning")
	guns._flights(0.01)
	expect.call(shell.left<=guns.WARNING and is_equal_approx(shell.left,1.6),"Warning at 1.6 seconds")
	await battle.get_tree().physics_frame
	guns._flights(1.6)
	battle.hazards(STEP)
	expect.call(inner.vest_hits_left==layers-2 and outer.vest_hits_left==layers-1,"P0 inner and outer layer damage")
	expect.call(inner.condition=="ready" and outer.condition=="ready","No armour penetration")
	expect.call(guns.use(player) and pit.gunner==player,"Player takes over mortar")
	battle.aim = pit.pos+Vector3.LEFT*38
	expect.call(battle.sight_range(player)==38 and not guns.solution(pit,player,battle.aim).blind,
			"Ordinary 38 m shot is not blind")
	guns.tick(3.49,true)
	expect.call(guns.shells.is_empty(),"Player inherits the 3.5 second reload")
	guns.tick(0.01)
	expect.call(pit.cooldown==0,"Ready exactly 3.5 seconds after the shot")
	expect.call(guns.scatter(22)==2 and is_equal_approx(guns.scatter(48.5),2.35)
			and is_equal_approx(guns.scatter(75),3.3),"Minimum and linear mortar spread")
	var blind := Vector2.ZERO
	var roll := 0
	for d in [21.99,75.01,22.0,75.0]:
		battle.aim = pit.pos+Vector3.LEFT*d
		roll = battle.rng.state
		guns.tick(STEP,true)
		if d<22 or d>75:
			expect.call(guns.shells.is_empty(),"Reject "+str(d))
		else:
			expect.call(guns.shells.size()==1 and pit.cooldown==3.5,"Accept "+str(d))
			if guns.shells.is_empty(): return
			expect.call(is_equal_approx(guns.shells[0].duration,2.4 if d==22 else 3.5),"Flight "+str(d))
			blind = guns._flat(guns.shells[0].point-battle.aim)
			guns._flights(3.5)
			guns.tick(3.5)
	# Repeat the maximum-range shot with the same random roll and a fresh spot.
	inner.position = battle.aim
	battle.orders.report(gunner,inner)
	battle.rng.state = roll
	guns.tick(STEP,true)
	expect.call(guns.shells.size()==1 and not blind.is_zero_approx() and
			blind.distance_to(guns._flat(guns.shells[0].point-battle.aim)*2)<0.0001,
			"Actual blind impact has double the calibrated scatter")
	guns._flights(3.5)
	battle.player_move = Vector2.UP
	guns.tick(STEP)
	expect.call(not pit.gunner,"Movement releases mortar")
	battle.player_move = Vector2.ZERO
