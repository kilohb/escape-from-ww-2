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
	var a := {"id":10,"condition":"ready","position":Vector3.RIGHT*13}
	var b := {"id":11,"condition":"ready","position":Vector3.RIGHT*19}
	var shooter := {"position":Vector3.ZERO,"id":3,"contacts":[a,b],
			"suppressed_age":INF,"suppressed_from":Vector3.ZERO}
	var state := {"radius":8.0,"objective":Vector3.LEFT*12}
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
