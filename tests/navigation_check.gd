extends "res://tests/range_check.gd"

const Village := preload("res://ai/village_map.gd")
const Nav := preload("res://ai/navigation.gd")
const Soldier := preload("res://field_unit.gd")


func soldier(p: Vector3) -> Nav:
	var unit := Soldier.new()
	game.add_child(unit)
	unit.position = p
	unit.setup("ally", 0)
	unit.avatar.update_pose(0.2, Vector3.ZERO, false, false, 0.0)
	unit.sync_pose()
	var nav := Nav.new()
	unit.add_child(nav)
	nav.terrain = game
	return nav


func reachable(map: RID, point: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(map, Vector3.ZERO, point, true)
	return not path.is_empty() and path[-1].distance_to(point) < 0.4


func concealed(attackers: Array[Vector3]) -> bool:
	var eye := Vector3.UP * 1.65
	for post in [game.spawn(1, 4), game.spawn(1, 1), game.spawn(1, 2), game.ruin_pos, game.lookout_pos]:
		for p in attackers:
			var ray := PhysicsRayQueryParameters3D.create(p + eye, post + eye, 1)
			if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				return false
	return true


func run() -> void:
	game = Village.new()
	root.add_child(game)
	await frames(4)
	expect(game.region.navigation_mesh.get_polygon_count() > 0, "Baked village navmesh")
	var map: RID = game.region.get_navigation_map()
	for i in 120:
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point_owner(map, Vector3.ZERO).is_valid():
			break
		await physics_frame
	var bounds: AABB = game.region.navigation_mesh.filter_baking_aabb
	expect(bounds.position.x == -48 and bounds.end.x == 48 and bounds.position.z == -47 and bounds.end.z == 47,
		"96 by 94 m village centres on the well square")
	expect(range(5).any(func(i): return game.spawn(1, i).length() < Village.RADIUS), "Garrison starts on the objective")
	var space := root.world_3d.direct_space_state
	for z in [-14.5, -16.0]:
		var ray := PhysicsRayQueryParameters3D.create(game.lookout_pos + Vector3.UP * 1.65, Vector3(-30, 1.65, z), 1)
		expect(not space.intersect_ray(ray).is_empty(), "Western trees screen the lead runner at z=%s" % z)
	var body := PhysicsShapeQueryParameters3D.new()
	var hull := CapsuleShape3D.new()
	hull.radius = Soldier.BODY_RADIUS
	hull.height = 1.7
	body.shape = hull
	body.collision_mask = 1 | 4
	for route in ["north", "south", "split", "west", "garrison"]:
		var side := int(route == "garrison")
		if side == 0:
			game.approach = route
		for size in range(1, 13):
			var positions: Array[Vector3] = []
			for i in size:
				var spawn: Vector3 = game.spawn(side, i, size)
				var distance_ok := spawn.length() < 14 if side else spawn.dot(game.attack_axis(i)) >= 44
				expect(distance_ok and reachable(map, spawn) and positions.all(func(p): return p.distance_to(spawn) > 1),
					"%s squad of %d has separate navigable spawn %d" % [route, size, i])
				positions.append(spawn)
				if side == 0 and size in [6, 8, 10]:
					body.transform.origin = spawn + Vector3.UP * 0.9
					expect(space.intersect_shape(body, 1).is_empty(), "%s %dv5 slot %d clear of solids" % [route, size, i])
			if side == 0 and size in [5, 6, 8, 10]:
				expect(concealed(positions), "%s %dv5 spawns out of garrison sight" % [route, size])
	for p in game.covers + game.patrol_points:
		expect(reachable(map, p), "Reachable cover or patrol point %s" % p)
	var runner := preload("res://ai/fighter.gd").new()
	game.add_child(runner)
	runner.position = Vector3(-7, 0, -12)
	runner.deploy(6, RandomNumberGenerator.new()) # P08 has no speed penalty.
	var speeds := {"stand": 5.4, "crouch": 2.3, "prone": 1.15}
	for stance in speeds:
		runner.intent = {"move_target": Vector3.ZERO, "stance": stance}
		for step in 4:
			runner.follow(1.0 / 60, Vector3.ZERO, false)
			await physics_frame
		expect(is_equal_approx(runner.velocity.length(), speeds[stance]),
			"AI %s speed %.2f" % [stance, runner.velocity.length()])
	runner.queue_free()
	await physics_frame
	for post: Vector3 in [game.lookout_pos, game.ruin_pos]:
		var watch := soldier(Vector3(-5, 0, -12) if post == game.lookout_pos else Vector3(6, 0, 3))
		for goal: Vector3 in [post, watch.unit.position]:
			var climbed := false
			for i in 420:
				watch.steer(goal, 3.6)
				await physics_frame
				climbed = climbed or (watch.climb != null and watch.unit.position.y > 0.2 and watch.unit.position.y < post.y - 0.2)
				if watch.unit.position.distance_to(goal) < 0.43:
					break
			expect(climbed and watch.unit.position.distance_to(goal) < 0.43 and watch.stalls == 0,
				"Reach %s via climb, ended at %s with %d stalls" % [goal, watch.unit.position, watch.stalls])
		watch.unit.queue_free()
		await physics_frame
	var scout := soldier(Vector3(-18, 0, 0))
	var destination := Vector3(-6, 0, 0)
	var detour := 0.0
	for i in 540:
		scout.steer(destination, 3.6)
		await physics_frame
		detour = maxf(detour, absf(scout.unit.position.z))
		if scout.unit.position.distance_to(destination) < 0.42:
			break
	expect(detour > 2.2, "Scout detours around farmhouse")
	expect(scout.unit.position.distance_to(destination) < 0.5 and scout.stalls == 0, "Scout arrives without stall")
	scout.unit.queue_free()
	await physics_frame
	var squad: Array[Nav] = []
	var goals: Array[Vector3] = []
	for i in 4:
		squad.append(soldier(Village.GATE + Vector3(-3 - i % 2, 0, i - 1.5)))
		goals.append(Village.GATE + Vector3(2.5, 0, (i - 1.5) * 1.5))
	var crossed := {}
	var closest := INF
	for frame in 540:
		var arrived := true
		for i in 4:
			var nav := squad[i]
			nav.steer(goals[i], 3.6)
			var p := nav.unit.position
			arrived = arrived and p.distance_to(goals[i]) < 0.42
			if absf(p.x - Village.GATE.x) < 0.1 and absf(p.z - Village.GATE.z) < 0.7:
				crossed[i] = true
			for j in i:
				closest = minf(closest, p.distance_to(squad[j].unit.position))
		if arrived:
			break
		await physics_frame
	expect(crossed.size() == 4, "All four use the 2 m gate")
	expect(closest > 2 * Soldier.BODY_RADIUS, "No stacked soldiers during passage")
	print("Detour %.2f m, minimum separation %.2f m" % [detour, closest])
	for i in 4:
		expect(squad[i].unit.position.distance_to(goals[i]) < 0.5 and squad[i].stalls == 0, "Disperse to slot %d" % i)
		squad[i].unit.queue_free()
	await physics_frame
	var approach: Array[Nav] = []
	for side in 2:
		for i in 2:
			var spawn: Vector3 = game.spawn(side, i, 2)
			approach.append(soldier(spawn))
	var contact := INF
	var eye := Vector3.UP * 1.65
	for tick in 720:
		for i in 2:
			approach[i].steer(Vector3(0, 0, -2 if i % 2 == 0 else 2), Soldier.RUN_SPEED)
		await physics_frame
		for i in 2:
			for j in [2, 3]:
				var ray := PhysicsRayQueryParameters3D.create(approach[i].unit.position + eye, approach[j].unit.position + eye, 1)
				if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					contact = (tick + 1) / 60.0
		if is_finite(contact):
			break
	print("First unobstructed sightline at full run %.2f s" % contact)
	expect(contact > 3 and contact < 12, "Terrain delays sight of the garrison without a timer")
	for scout_nav in approach:
		scout_nav.unit.queue_free()
	await physics_frame
	for side in 2:
		squad.clear()
		for i in 5:
			var origin: Vector3 = game.spawn(side, i) if side == 0 else Vector3(5, 0, (i - 2) * 1.25)
			squad.append(soldier(origin))
		for step in 900:
			for i in 5:
				squad[i].steer(Vector3(0, 0, (i - 2) * 1.4), Soldier.RUN_SPEED)
			await physics_frame
			if squad.all(func(n): return n.unit.position.length() < Village.RADIUS):
				break
		for nav in squad:
			expect(nav.unit.position.length() < Village.RADIUS and nav.stalls == 0, "Full squad reaches village centre")
			nav.unit.queue_free()
		await physics_frame
	# A temporary roadblock after baking is absent from the path but solid to the body.
	game._solid(Vector3(-2, 1, 0), Vector3(0.3, 2, 5))
	var blocked := soldier(Vector3(-4, 0, 0))
	for i in 280:
		blocked.steer(Vector3.ZERO, 3.6)
		await physics_frame
	expect(blocked.stalls == 1 and blocked.unit.position.x < -2, "One continuous jam counts once")
	blocked.steer(Vector3(-4, 0, 0), 0)
	expect(blocked.avoidance_priority == 1, "Moving soldiers give way to a stationary one")
	var stopped := blocked.unit.position
	await frames(5)
	expect(stopped == blocked.unit.position and blocked.unit.velocity == Vector3.ZERO, "Stop order brakes movement")
	blocked.unit.down(false)
	blocked.steer(Vector3(-4, 0, 0), 3.6)
	await frames(5)
	expect(stopped == blocked.unit.position and not blocked.avoidance_enabled, "Down stops steering and releases lane")
	print("Navigation checks: %d/%d" % [count - problems.size(), count])
	quit(int(not problems.is_empty()))
