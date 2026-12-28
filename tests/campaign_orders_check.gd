extends "res://tests/range_check.gd"

const Orders := preload("res://campaign/skirmish/orders.gd")


func run() -> void:
	game = preload("res://campaign/skirmish/match.gd").new()
	game.data = preload("res://campaign/map_db.gd").load_map("poland_1939")
	root.add_child(game)
	game.set_physics_process(false)
	await frames(2)
	verify(game,expect)
	var counts := [0,0,0,0]
	for frame in 60:
		var team: int = game.orders._batch
		game.elapsed += 1.0/60
		game.orders.tick(1.0/60)
		if game.orders._batch!=team:
			counts[team] += 1
	expect(counts==[5,5,5,5],"Staggered decisions: "+str(counts))
	print("CAMPAIGN ORDERS  %d/%d"%[count-problems.size(),count])
	game.queue_free()
	await process_frame
	quit(int(not problems.is_empty()))


static func verify(battle, check: Callable) -> void:
	# Isolate the command clock and sight reports from the live round.
	var previous: float = battle.elapsed
	battle.elapsed = 0.0
	var orders := Orders.new()
	orders.setup(battle)
	var reserve := orders.squads[1]
	var assault := orders.squads[0]
	_check_footprint(battle,orders,assault,check)
	_check_depots(battle,check)
	_check_relief(battle,orders,check)
	_check_support(battle,orders,check)
	battle.elapsed = 4.9
	orders._review(assault,2)
	check.call(assault.order=="ATTACK","No early change of command")
	battle.elapsed = 5.0
	orders._review(assault,2)
	check.call(assault.order=="RETREAT","Two remaining wait for relief")
	battle.elapsed = 10.1
	orders._review(assault,3)
	check.call(assault.order=="ATTACK","Replacement restores attack")
	battle.elapsed = 30.1
	orders._review(reserve,5)
	var bridge: Dictionary = battle.level.zone_combat_data.z_bridge
	check.call(reserve.order=="FLANK" and reserve.entry!=assault.entry
			and reserve.route==bridge.entries[reserve.entry].path,"Stall changes to a surveyed entrance")
	battle.sites[0].owner = 0
	battle.elapsed += 5.1
	orders._review(assault,5)
	var route: PackedVector3Array = bridge.routes.z_town
	check.call(assault.site==1 and assault.route.slice(0,route.size()-1)==route.slice(0,route.size()-1),
			"Town transfer reuses the bridge link")
	orders._issue(assault,"RETREAT",1,0)
	orders._issue(assault,"FLANK",1,2)
	check.call(assault.route.slice(0,route.size()-1)==route.slice(0,route.size()-1)
			and assault.route[assault.cursor]==battle.level.zone_combat_data.z_town.entries[2].pos,
			"Late replacements keep the link while the patrol changes town gates")
	# Walk the second leg too. A 60 s opening alone never crosses a 90 s flag.
	for entry in [0,2]:
		var gate := Orders.new()
		gate.setup(battle)
		var q := gate.squads[0]
		gate._issue(q,"FLANK" if entry else "ATTACK",1,entry)
		var town: Dictionary = battle.level.zone_combat_data.z_town
		var target: Vector3 = town.capture_points[town.entries[entry].capture_index]
		var u = battle.fighters[2]
		var start: Vector3 = u.position
		u.position = route[0]
		for step in 500:
			gate._advance(q,[u])
			var goal := gate._goal(q,u,target)
			battle.terrain.move(u,goal,5.4,0.1)
			if not battle.terrain.valid(u.position) or u.position.distance_to(target)<3: break
		check.call(u.position.distance_to(target)<3 and battle.terrain.valid(u.position),
				"Bridge to town entrance %d reached at %s"%[entry,u.position])
		u.position = start
		u.velocity = Vector3.ZERO
	battle.sites[0].owner = 1
	battle.elapsed = previous

	var brain = reserve.brain
	var a := {"id":10,"condition":"ready","position":Vector3.RIGHT*13,"inside":true}
	var b := {"id":11,"condition":"ready","position":Vector3.RIGHT*19,"inside":true}
	var shooter := {"position":Vector3.ZERO,"id":3,"contacts":[a,b],
			"suppressed_age":INF,"suppressed_from":Vector3.ZERO}
	var state := {}
	brain.committed[10] = 1
	check.call(brain._pick_target(shooter,state).id==10,"First pair may focus")
	brain.committed[10] = 2
	check.call(brain._pick_target(shooter,state).id==11,"Eight metre cost spreads the next shot")
	shooter.suppressed_from = a.position
	shooter.suppressed_age = 0.1
	check.call(brain._pick_target(shooter,state).id==10,"Immediate return fire")
	shooter.suppressed_age = INF
	shooter.position = Vector3.RIGHT*5
	check.call(brain._pick_target(shooter,state).id==10,"Eight metre self-defence")


static func _check_footprint(battle, orders: Orders, q: Dictionary, check: Callable) -> void:
	var u = battle.fighters[2]
	var start: Vector3 = u.position
	check.call(not battle.in_zone(battle.sites[0],start),"Attack starts outside the bridgehead")
	u.position = battle.terrain.nearest(Vector3(-12,0,24))
	var east: Vector3 = battle.terrain.nearest(Vector3(41,0,24))
	var ground := {"id":10,"condition":"ready","position":east}
	var upper := {"id":11,"condition":"ready","position":east+Vector3(-3,4,0)}
	orders._sensors[u.id] = [upper,ground]
	var own := orders._snapshot(q,u,{},battle.sites[0].points[0])
	check.call(own.inside and ground.inside and not upper.inside,"Squad recognises both banks, excluding elevated contacts")
	var state := {"attacking":true,"squad":[own],"enemies":[upper]}
	check.call(q.brain._order(state,false)=="defend","West bank counts despite distance from bridge centre")
	state.enemies.append(ground)
	check.call(q.brain._order(state,false)=="attack" and q.brain._pick_target(own,state)==ground,
			"Opposing bank contested and prioritised over a closer elevated target")
	var intents := []
	for i in Orders.COLUMN:
		orders._sensors[i] = []
		intents.append(battle.fighters[i].intent)
	orders._decide(q)
	check.call(u.intent.move_target.x>u.position.x,"Entering the west perimeter does not halt the bridge advance")
	for i in Orders.COLUMN:
		battle.fighters[i].intent = intents[i]
	orders._sensors.clear()
	u.position = start


static func _check_support(battle, orders: Orders, check: Callable) -> void:
	for g in battle.guns.items:
		if g.site!=0 or g.kind!="mortar_pit": continue
		var previous = g.crew
		var u = previous if previous else battle.fighters[10]
		var start: Vector3 = u.position
		g.crew = u
		u.position = g.seat_pos
		orders._sensors[u.id] = []
		var own := orders._snapshot(orders.squad(u),u,{},start)
		check.call(not own.inside and own.seat==g.seat_pos,"Bridge mortar retains its crew outside the scoring line")
		orders.report(u,battle.fighters[0])
		check.call(orders.sightings(u).is_empty(),"A gunner cannot correct his own fire")
		orders.report(battle.fighters[11 if u.id!=11 else 12],battle.fighters[0])
		check.call(orders.sightings(u).size()==1 and orders.sightings(battle.fighters[15]).is_empty(),
				"Bridge mortar reports stay in the bridge sector")
		u.position = start
		g.crew = previous
		orders._sensors.clear()


static func _check_depots(battle,check: Callable) -> void:
	var orders := Orders.new()
	orders.setup(battle)
	var west = battle.fighters[2]
	var east = battle.fighters[12]
	var town: Dictionary = battle.sites[1]
	var bridge: Dictionary = battle.sites[0]
	var origin: Vector3 = west.position
	check.call(orders.rear_spawn(west).x < -40,"Attack from west HQ before capture")
	check.call(battle.in_zone(town,orders.rear_spawn(east)),"Bridge relief comes from quiet rear of town")
	west.position = town.points[0]
	check.call(orders.rear_spawn(east).x>town.bounds.end.x,"Enemy in town blocks forward reserve")
	west.position = origin
	town.moving = true
	check.call(orders.rear_spawn(east).x>town.bounds.end.x,"Changing capture bar blocks relief")
	town.moving = false
	orders.gunshot(battle.fighters[15])
	battle.elapsed = 9.99
	check.call(orders.rear_spawn(east).x>town.bounds.end.x,"Recent fire excludes rear of town")
	battle.elapsed = 10.0
	check.call(battle.in_zone(town,orders.rear_spawn(east)),"Town clear after ten quiet seconds")
	bridge.owner = 0
	check.call(orders.rear_spawn(west).x < -40,"Bridge still occupied by defenders")
	for i in range(10,15):
		battle.fighters[i].position = town.points[0]
	var post := orders.rear_spawn(west)
	check.call(post.x > -30 and post.x < bridge.bounds.position.x,"Only a secured bridge unlocks its west approach")
	orders.engagement(bridge.points[0])
	check.call(orders.rear_spawn(west).x < -40,"Incoming impact closes bridge depot")
	# All three HQ lanes under incoming fire. Dispatch must wait.
	for dz in [0,18,-18]:
		battle.guns.shells.append({"point":battle.terrain.nearest(Orders.HQ[0]+Vector3.BACK*dz),"left":2.3})
	check.call(not orders.rear_spawn(west).is_finite(),"Never place replacements under incoming shells")
	battle.guns.shells.resize(battle.guns.shells.size()-3)
	bridge.owner = 1
	for i in range(10,15):
		battle._deploy(battle.fighters[i],true)
	battle.elapsed = 0


static func _check_relief(battle, orders: Orders, check: Callable) -> void:
	var previous = battle.orders
	battle.orders = orders
	for id in [10,12,14,15,19,0,2,4,5,7,9]:
		var u = battle.fighters[id]
		var flank: bool = id>=5 and id<10
		if id<10:
			# The flag flipped but a firefight still blocks bridge deployment.
			battle.sites[0].owner = 0
			battle.orders = Orders.new()
			battle.orders.setup(battle)
			battle.orders.engagement(battle.sites[0].points[0])
		var q: Dictionary = battle.orders.squad(u)
		if id<10:
			battle.orders._issue(q,"FLANK" if flank else "ATTACK",1,2 if flank else 0)
			q.cursor = q.route.size()-1 # Rest of squad already reached the objective.
		var site: Dictionary = battle.sites[q.site]
		var pin: Vector3 = site.points[1 if flank or id==19 else 0]
		check.call(battle._deploy(u,false),"Legal rear spawn for reserve "+str(id))
		if id==10:
			# No current contact. A fresh reserve runs past stale reports.
			var saved := []
			for i in range(10,15):
				orders._sensors[i] = []
				saved.append(battle.fighters[i].intent)
			u.heard_age = 3.1
			u.heard_from = site.points[0]
			orders._decide(q)
			check.call(u.intent.stance=="stand" and u.intent.move_target.x<u.position.x,
					"Reserve marches unpinned from rear of town")
			for i in range(10,15):
				battle.fighters[i].intent = saved[i-10]
			orders._sensors.clear()
		var valid: bool = not battle.in_zone(site,u.position)
		var longest := 0.0
		var leg := ""
		for step in 510:
			var goal: Vector3 = battle.orders._goal(q,u,site.points[int(flank)])
			if u.position.distance_to(goal)>longest:
				longest = u.position.distance_to(goal)
				leg = str(u.position," -> ",goal)
			battle.terrain.move(u,goal,5.4,0.1)
			if not battle.terrain.valid(u.position):
				valid = false
				break
			if u.position.distance_to(pin)<4: break
		check.call(valid and longest<=40 and battle.in_zone(site,u.position) and u.position.distance_to(pin)<4,
				"Reserve %d reaches %s in local legs, longest %.1fm %s, end %s"%[id,site.id,longest,leg,u.position])
		battle._deploy(u,true)
	battle.sites[0].owner = 1
	battle.orders = previous
