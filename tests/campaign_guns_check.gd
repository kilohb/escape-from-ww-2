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
	expect.call(mg.gunner==gunner and mg.shots==1,"Defender mounts and engages across the bridge")
	expect.call(target.suppression>=0.67,"MG doubles near-miss suppression")
	expect.call(not battle.tracers.is_empty() and battle.tracers[-1].a.is_equal_approx(mg.muzzle_pos),"Live rounds start at moving muzzle")
	for i in 155: guns.tick(STEP)
	expect.call(battle.hits[1]>hits,"Defender's mounted shots hit")
	var player: Fighter = battle.fighters[14]
	battle.player = player
	player.position = mg.seat_pos+Vector3.RIGHT
	expect.call(guns.use(player) and mg.gunner==player and gunner.position.distance_to(player.position)>0.6,"Player relieves the defender")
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
	inner.position = battle.sites[0].points[0]
	outer.position = inner.position+Vector3.RIGHT*2
	var observer: Fighter = pit.crew
	observer.position = pit.seat_pos
	battle.orders.report(observer,inner)
	battle.orders.report(observer,outer)
	player.position = inner.position+Vector3.RIGHT*4.8
	guns.tick(0.21)
	expect.call(pit.gunner==observer and guns.shells.is_empty(),"Friendly inside 5 m blocks fire")
	player.position = pit.seat_pos+Vector3.RIGHT
	guns.tick(0.21)
	expect.call(guns.shells.size()==1,"AI mortar fires on a reported group")
	if guns.shells.is_empty(): return
	var shell: Dictionary = guns.shells[0]
	expect.call(shell.duration>=2.4 and shell.duration<=3.5 and shell.point.distance_to(inner.position)<3.5,"Mortar travel and scatter")
	inner.position = shell.point
	outer.position = battle.terrain.floor_at(inner.position+Vector3.RIGHT*2.6)
	for u in [inner,outer]:
		u.equip_inventory(3)
	var layers := inner.vest_hits_left
	guns.tick(shell.left-2.01)
	battle.hazards(STEP)
	expect.call(not battle.danger(inner),"No early warning")
	guns.tick(0.01)
	battle.hazards(STEP)
	expect.call(battle.danger(inner) and not inner.live_grenades.is_empty(),"Two-second warning reaches evasive AI")
	await battle.get_tree().physics_frame
	guns.tick(2.0)
	battle.hazards(STEP)
	expect.call(inner.vest_hits_left==layers-2 and outer.vest_hits_left==layers-1,"P0 inner and outer layer damage")
	expect.call(inner.condition=="ready" and outer.condition=="ready","No armour penetration")
	expect.call(guns.use(player) and pit.gunner==player,"Player takes over mortar")
	battle.aim = pit.pos+Vector3.LEFT*40
	guns.tick(0.1,true)
	expect.call(guns.shells.is_empty(),"Player inherits 4 second cooldown")
	guns.tick(4.0)
	for d in [21.99,75.01,22.0,75.0]:
		battle.aim = pit.pos+Vector3.LEFT*d
		guns.tick(STEP,true)
		if d<22 or d>75:
			expect.call(guns.shells.is_empty(),"Reject "+str(d))
		else:
			expect.call(guns.shells.size()==1 and is_equal_approx(pit.cooldown,4.0),"Accept "+str(d))
			guns.tick(4.0)
	battle.player_move = Vector2.UP
	guns.tick(STEP)
	expect.call(not pit.gunner,"Movement releases mortar")
	battle.player_move = Vector2.ZERO
