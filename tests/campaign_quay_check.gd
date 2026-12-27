extends "res://tests/range_check.gd"

# Standalone SceneTree. Reuse the same input path as verticality_check.
const Sites := preload("res://campaign/quay/sites.gd")

func run() -> void:
	game = preload("res://campaign/quay/tidegate.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	if "--demo" in OS.get_cmdline_user_args():
		current_scene = game
		expect(not game.can_process() and not game.field,"Direct Tidegate launch blocked")
		await frames(12)
		game = current_scene
		expect(game and game.scene_file_path=="res://village.tscn" and game.demo_mode,"Tidegate returns to village demo")
		print("QUAY DEMO  %d/%d" % [count-problems.size(),count])
		await finish_checks()
		return
	game.set_physics_process(false)
	var nav: RID = game.scenery.region.get_navigation_map()
	for i in 120:
		await physics_frame
		if NavigationServer3D.map_get_iteration_id(nav) > 0 and NavigationServer3D.map_get_closest_point_owner(nav, Vector3.ZERO).is_valid():
			break
	expect(game.spectating and game.field.units.size() == 10 and game.field.strength == [5, 5], "Spectator 5v5")
	_check_routes(nav)
	_check_capture()
	game.set_physics_process(true)
	for site in 2:
		game.rng.seed = 1943
		game.switch_mode(true)
		game.field.target_site = site
		var best := 0.0
		var closest := [100.0,100.0]
		for tick in 7350:
			await physics_frame
			var f = game.field
			best = maxf(best,f.site_time[site])
			if f.winner >= 0:
				break
			for u in f.fighters:
				if u.side == 0 and u.condition == "ready":
					var lane := int(u.slot in [2,4])
					closest[lane] = minf(closest[lane],u.position.distance_to(Sites.CENTRES[site]))
		expect(game.field.winner >= 0 and game.field.first_fire >= 0, "5v5 reaches a result after contact")
		print("TIDEGATE  %s   first shot %.2f   end %.2f   winner %d   ready %s   best hold %.2f   closest %s" %
				[Sites.NAMES[site],game.field.first_fire,120-game.field.remaining,game.field.winner,game.field.strength,best,closest])
	for side in 2:
		game._battle_action(game.hud.JOIN_ATTACK if side == 0 else game.hud.JOIN_DEFEND)
		await frames(2)
		expect(not game.spectating and game.field.me == game.field.commanders[side] and
				game.field.units.size() == 9 and game.field.strength == [5, 5], "Join side %d in place" % side)
		if side == 0:
			tap(KEY_C)
			expect(game.field.target_site == 1 and game.field.remaining < 120, "Call B without restarting")
			tap(KEY_Z)
			expect(game.field.target_site == 0, "Switch back to A")
	for i in 2:
		tap(KEY_TAB)
		await frames(2)
		var button: Rect2 = game.hud.battle_buttons()[i][1]
		aim_screen(button.get_center())
		shoot(true)
		shoot(false)
		await frames(3)
		expect(game.field.target_site == i and game.player_side == 0 and not game.spectating and game.shots == 0,
				"Choose attack lane with the mouse")
	game._battle_action(KEY_P)
	await frames(3)
	expect(game.touring and game.field.fighters == [game.field.me], "Tour alone after defending")
	for i in game.WALKS.size():
		var button: Rect2 = game.hud.battle_buttons()[i+1][1]
		aim_screen(button.get_center())
		shoot(true)
		shoot(false)
		await frames(3)
		expect(game.player.position.distance_to(game.WALKS[i][1]) < 0.01 and game.shots == 0,
				"Walk selection %d" % i)
	tap(KEY_G)
	expect(not game.plan_visible and game.hud.battle_buttons().size() == 1, "Hide plan and its buttons")
	await frames(16)
	expect(not game.scenery.lid.visible, "Reveal the inside from the mouth")
	game.player.position = Vector3(0, 0, 17)
	await frames(18)
	expect(not game.scenery.lid.visible, "Cut away the drain vault")
	expect(game.field._clear(Vector3(-16,1.55,17),Vector3(0,1.55,17)), "Horizontal fire through portal")
	expect(not game.field._clear(Vector3(0,9,17),Vector3(0,1.55,17)), "Cutaway does not remove overhead cover")
	expect(not game.field._clear(Vector3(9,1.55,17),Vector3(9,1.55,12)), "Retaining wall still blocks fire")
	await _hold(KEY_W, 95)
	await frames(18)
	expect(game.player.position.z < 9.9 and game.scenery.lid.visible, "Walk out of north opening and restore vault")
	await _check_ladders()
	tap(KEY_TAB)
	await frames(3)
	expect(not game.touring and game.spectating and game.field.units.size() == 10, "Leave tour to 5v5")
	print("CAMPAIGN QUAY  %d/%d" % [count - problems.size(), count])
	await finish_checks()


func _check_capture() -> void:
	var f = game.field
	expect(f.snapshot(1).posts == Sites.POSTS and f.snapshot(1).site == -1, "Both sites guarded before contact")
	var lead = f.fighters[0]
	lead.position = Vector3.ZERO
	f._score(16)
	expect(f.winner < 0 and f.held == 0, "No capture at mid")
	lead.position = Sites.CENTRES[0]
	f._score(9)
	expect(f.site_time == [9.0,0.0], "Only A advances")
	var orders: Dictionary = f.snapshot(1)
	expect(orders.site == 0 and orders.posts[0].distance_to(Sites.CENTRES[0]) < 4 and
			orders.posts[3].distance_to(Sites.CENTRES[0]) < 4 and orders.posts[4] == Sites.POSTS[4],
			"Reserve and one reinforcement rotate to A, leave a B guard")
	lead.position = Sites.CENTRES[1]
	f._score(7)
	expect(f.site_time == [0.0,7.0] and f.winner < 0, "No transfer from A to B")
	expect(f.snapshot(1).site == 1, "Reinforce B if attackers switch")
	f.fighters[5].position = Sites.CENTRES[1]
	f._score(1)
	expect(f.held == 0, "Tied site resets")
	for i in 2:
		game.switch_mode(true)
		f = game.field
		f.fighters[0].position = Sites.CENTRES[i]
		f._score(f.HOLD)
		expect(f.winner == 0 and f.captured == i, "Independent victory at %s" % Sites.NAMES[i])

func _check_routes(nav: RID) -> void:
	var eye := Vector3.UP * 1.65
	for unit in game.field.units:
		for centre in Sites.CENTRES:
			_route(nav,unit.position,centre)
		if unit.side == 0:
			for other in game.field.units:
				if other.side == 1:
					expect(not game.field._clear(unit.position + eye, other.position + eye),
							"Screen spawn sightline %d to %d" % [unit.id, other.id])
	for sign_x in [-1, 1]:
		_route(nav, Vector3(17 * sign_x, 0, 17), Vector3(0, 0, 10), 27)
	for site in 2:
		for lane in 2:
			var from: Vector3 = game.scenery.spawn(0,0)
			var length := 0.0
			for point in Sites.ROUTES[site][lane]+[Sites.CENTRES[site]]:
				length += _route(nav,from,point,from.distance_to(point)+10.0)
				from = point
			print("PATH site %d lane %d %.1fm" % [site,lane,length])
	_route(nav,Sites.CENTRES[0],Sites.CENTRES[1],56)
	for link in Sites.LINKS:
		var length := 0.0
		for i in range(1,link.size()):
			length += _route(nav,link[i-1],link[i],link[i-1].distance_to(link[i])+8)
		print("CROSSING %.1fm" % length)
	for post in Sites.POSTS:
		_route(nav,game.scenery.spawn(1,0),post)


func _route(nav: RID, a: Vector3, b: Vector3, limit := INF) -> float:
	var path := NavigationServer3D.map_get_path(nav, a, b, true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	expect(not path.is_empty() and path[0].distance_to(a) < 0.65 and path[-1].distance_to(b) < 0.65
			and length <= limit, "Route %s to %s (%.1f m)" % [a, b, length])
	return length


func _hold(code: Key, ticks: int) -> void:
	key(code, true)
	await frames(ticks)
	key(code, false)


func _ladder(code: Key, height: float) -> void:
	if not game.field.vaulting:
		tap(KEY_SPACE)
	key(code, true)
	for tick in 180:
		await physics_frame
		if not game.field.vaulting:
			break
	key(code, false)
	expect(not game.field.vaulting and not game.avatar.climbing and is_equal_approx(game.player.position.y, height),
			"Ladder to %.2f, reached %s" % [height, game.player.position])


func _check_ladders() -> void:
	game.player.position = Vector3(-19, 0, -4)
	await frames(2)
	tap(KEY_SPACE)
	await _hold(KEY_W, 52)
	var stop: Vector3 = game.player.position
	shoot(true)
	await frames(8)
	shoot(false)
	expect(stop.y > 0.5 and game.avatar.climbing and game.player.position == stop and game.shots == 0,
			"Hands stay on ladder when stopped")
	await _hold(KEY_S, 12)
	expect(game.player.position.y < stop.y - 0.2 and game.field.vaulting, "Reverse mid-ladder")
	await _ladder(KEY_W, 3.46)
	await _hold(KEY_W, 23)
	await _hold(KEY_A, 72)
	await _ladder(KEY_W, 6.22)
	await _hold(KEY_S, 16)
	expect(game.player.position.z < -9 and is_equal_approx(game.player.position.y, 6.22),
			"Cannot run off upper roof")
	await _ladder(KEY_S, 3.46)
	await _hold(KEY_D, 72)
	await _hold(KEY_S, 23)
	await _ladder(KEY_S, 0)
