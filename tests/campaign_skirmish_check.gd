extends "res://tests/campaign_preview_check.gd"

const Fighter := preload("res://ai/fighter.gd")
const MATCH := "poland_skirmish"
var captures := false


func run() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		var blocked := preload("res://campaign/skirmish/match.gd").new()
		blocked.data = {"id":"poland_1939"}
		root.add_child(blocked)
		expect(not blocked._started and not blocked.level and blocked.get_child_count()==0,"Demo blocks direct combat entry")
		blocked.queue_free()
		await super.run()
		return
	captures = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	root.size = Vector2i(1366,768)
	game = Scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(4)
	var survey = game.world
	var saved = game.state
	expect(game.table.buttons.has(MATCH),"Poland action available")
	await _capture("table")
	var baseline := get_node_count()
	await button(MATCH)
	var battle = game.quay
	if not battle:
		push_error("Match not created")
		quit(1)
		return
	battle.set_physics_process(false)
	await frames(3)
	expect(battle.fighters.size()==20 and not battle.player and battle.strength==[10,10],"Spectating 10 v 10")
	expect(not survey.is_inside_tree() and root.get_camera_3d()==battle.camera,"Single active battlefield")
	expect(battle.sites[0].points.size()==1 and battle.sites[1].points.size()==2,"Bridge and both town route targets")
	await _areas(battle)
	expect(battle.sites[0].score==0 and battle.sites[0].inside[0]==0,"Attack starts outside the bridgehead")
	preload("res://tests/campaign_orders_check.gd").verify(battle,expect)
	_local(battle)
	_terrain(battle)
	await _score(battle)
	battle.orders = preload("res://campaign/skirmish/orders.gd").new()
	battle.orders.setup(battle)
	await preload("res://tests/campaign_guns_check.gd").verify(battle,expect)
	preload("res://tests/campaign_evasion_check.gd").verify(battle,expect)
	_roofs(battle)
	battle.orders = preload("res://campaign/skirmish/orders.gd").new()
	battle.orders.setup(battle)
	await _controls(battle)
	_victory(battle)
	await _back(baseline,survey,saved)
	for id in ["norway_1940","stalingrad_1942"]:
		await button(id)
		expect(not game.table.buttons.has(MATCH),id+" no combat action")
	await button("poland_1939")
	survey = game.world
	saved = game.state
	await frames(3)
	baseline = get_node_count()
	await button(MATCH)
	await _simulate(game.quay)
	await _back(baseline,survey,saved)
	print("CAMPAIGN SKIRMISH  %d/%d"%[count-problems.size(),count])
	game.queue_free()
	await process_frame
	quit(int(not problems.is_empty()))


func _capture(label: String) -> void:
	if not captures: return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	expect(image.get_size()==Vector2i(1366,768) and image.save_png("res://.godot/skirmish-"+label+".png")==OK,"Capture "+label)


func _back(baseline: int, survey, saved) -> void:
	var battle = game.quay
	var level = battle.level
	var unit = battle.fighters[0]
	await tap(KEY_F8)
	await frames(5)
	expect(not is_instance_valid(battle) and not is_instance_valid(level) and not is_instance_valid(unit),"Release match and all fighters")
	expect(game.world==survey and game.state==saved and game.table.visible and root.get_camera_3d()==game.camera,"Restore survey")
	expect(get_node_count()==baseline,"No orphaned map children, before %d now %d"%[baseline,get_node_count()])


func _local(battle) -> void:
	# Run sight and sound clocks independently of the gun trials. Feeding
	# this fire mission to the mortar crew would give them a second valid target.
	var orders := preload("res://campaign/skirmish/orders.gd").new()
	orders.setup(battle)
	var local: Fighter = battle.fighters[10]
	var far: Fighter = battle.fighters[15]
	var shooter: Fighter = battle.fighters[1]
	var origin := shooter.position
	shooter.position = Vector3(25,0.55,24)
	local.position = Vector3(35,0.55,24)
	orders._index()
	orders.gunshot(shooter)
	orders.report(local,shooter)
	var receiver: Fighter = battle.fighters[11]
	expect(orders.sightings(local).is_empty(),"A gunner cannot report to himself")
	var mark: Dictionary = orders.sightings(receiver)[0]
	expect(mark.observer_id==local.id and mark.target_id==shooter.id and mark.age==0 and mark.pos==shooter.position,
			"Front-line spot contains witness, target, last observed position and age")
	expect(local.heard_age==0 and orders.squad(local).seen.has(shooter.id),"Bridge hears and sees local attacker")
	expect(far.heard_from==Vector3.ZERO and far.heard_age==INF and orders.squad(far).seen.is_empty() and orders.sightings(far).is_empty(),"No cross-town coordinates")
	shooter.position = origin
	battle.elapsed += 1.0
	orders.report(receiver,shooter)
	battle.elapsed += 3.01
	orders.tick(3.01)
	expect(not orders.squad(local).seen.has(shooter.id) and local.heard_age==INF and local.heard_from==Vector3.ZERO,"Clear stale sight and sound")
	var stale: Dictionary = orders.sightings(receiver)[0]
	expect(is_equal_approx(stale.age,4.01) and stale.pos==mark.pos,"Self observation did not refresh or move allied fix")
	battle.elapsed += 2
	orders.tick(2)
	expect(orders.sightings(receiver).is_empty(),"Expire mortar spot")
	orders = preload("res://campaign/skirmish/orders.gd").new()
	orders.setup(battle)
	var counts := [0,0,0,0]
	for i in 60:
		var before: int = orders._batch
		battle.elapsed += 1.0/60
		orders.tick(1.0/60)
		if before!=orders._batch: counts[before]+=1
	expect(counts==[5,5,5,5],"Decisions staggered at 5 Hz "+str(counts))
	expect(far.intent.get("stance","stand")!="prone" and far.heard_age==INF,"Distant reserve not pinned by bridge fire")


func _terrain(battle) -> void:
	var terrain = battle.terrain
	var a: Vector3 = terrain.floor_at(Vector3(-21.5,0,57))
	var b: Vector3 = terrain.floor_at(a+Vector3(-0.847998,0,0.529999)*7)+Vector3.UP*1.33
	expect(terrain.clear(a+Vector3.UP*1.35,b) and not terrain.clear(a+Vector3.UP*0.78,b),"Standing eye and crouched bore at trench lip")
	var u: Fighter = battle.fighters[0]
	var pos := u.position
	u.position = Vector3(16,0.55,24)
	for i in 160:
		terrain.steer(u,Vector3.FORWARD,5.4,1.0/60)
	expect(u.position.z>17 and terrain.valid(u.position),"Bridge edge excludes deep water")
	u.position = pos


func _areas(battle) -> void:
	var bridge: Dictionary = battle.sites[0]
	var town: Dictionary = battle.sites[1]
	expect(not bridge.bounds.intersects(town.bounds),"Separate rectangular sectors")
	for p in [Vector2(-7,10),Vector2(-7,38),Vector2(18,24),Vector2(44,10),Vector2(44,34)]:
		expect(bridge.bounds.has_point(p),"Both approaches, parapets, bunker and wreck "+str(p))
	for p in [Vector2(-18,24),Vector2(57,24),Vector2(-5,0),Vector2(41,50),Vector2(-21.5,57),Vector2(24,123)]:
		expect(not bridge.bounds.has_point(p),"Approach roads, riverside trenches and ford outside "+str(p))
	for g in battle.guns.items:
		var rear: bool = g.site==0 and g.kind=="mortar_pit"
		expect(battle.terrain.valid(g.seat_pos) and battle.in_zone(battle.sites[g.site],g.seat_pos)!=rear,
				"Only close defence counts "+g.id)
	for p in [Vector2(141,-60),Vector2(186,40),Vector2(125,21),Vector2(195,-40)]:
		expect(town.bounds.has_point(p),"Cemetery, inn and town blocks "+str(p))
	for site in battle.sites:
		var r: Rect2 = site.bounds
		expect(battle.terrain.LAND.encloses(r) and site.border.mesh.get_surface_count()==4,
				site.id+" playable on all sides")
		for edge in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var p: Vector2 = r.get_center()+r.size*edge*0.5
			# Find an open section to isolate crossing the line from obstructions.
			var tested := false
			for j in 32:
				var q: Vector2 = p+edge.orthogonal()*r.size*((j+0.5)/32.0-0.5)
				var a: Vector3 = battle.terrain.floor_at(Vector3(q.x,0,q.y))
				var d: Vector3 = Vector3(edge.x,0,edge.y)*0.05
				if not battle.terrain.valid(a-d) or not battle.terrain.valid(a+d): continue
				tested = battle.in_zone(site,a-d) and not battle.in_zone(site,a+d)
				break
			expect(tested,site.id+" boundary "+str(edge))
		await tap(KEY_1 if site==bridge else KEY_2)
		battle._view(0)
		var frame := Rect2(0,82,battle.hud.size.x,battle.hud.size.y-151)
		for i in 4:
			var strip: PackedVector3Array = site.border.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			expect(frame.has_point(battle.camera.unproject_position(strip[0])),site.id+" overview clears HUD")
			for p in [strip[0],strip[strip.size()/2],strip[-1]]:
				var y: float = battle.terrain.floor_at(p).y
				expect(absf(p.y-maxf(0.04,y)-0.105)<0.01,"Border follows terrain")
		await _capture("zone-"+("bridge" if site==bridge else "town"))
	var river: Vector3 = battle.terrain.floor_at(Vector3(18,0,10))
	expect(bridge.bounds.has_point(Vector2(18,10)) and not battle.in_zone(bridge,river),"Deep water excluded")


func _score(battle) -> void:
	var a: Fighter = battle.fighters[0]
	var d: Fighter = battle.fighters[10]
	var bridge: Dictionary = battle.sites[0]
	var town: Dictionary = battle.sites[1]
	var saved: float = battle.remaining
	for u in battle.fighters:
		if u!=a and u!=d: u._state("dead")
	a.position = battle.terrain.floor_at(Vector3(-12,0,24))
	d.position = a.position+Vector3.UP*3
	battle._score(4)
	expect(bridge.score==4 and bridge.inside==[1,0] and town.score==0,"West bank +1/sec, no cross-storey capture")
	d.position = battle.terrain.floor_at(Vector3(41,0,24))
	battle._score(4)
	expect(bridge.score==4 and bridge.inside==[1,1] and bridge.border._state==2,"Opposite banks tie, disputed border")
	a.position = town.points[1]
	battle._score(4)
	expect(bridge.score==3 and town.score==4,"East bank -0.25/sec, simultaneous east-town capture")
	d.position = battle.terrain.floor_at(Vector3(96,0,-10))
	a.position = battle.terrain.floor_at(Vector3(41,0,24))
	battle._score(1)
	expect(bridge.score==4 and bridge.inside==[1,0],"East bank attack +1/sec")
	bridge.score = 0
	town.score = 0
	battle.fighters[1]._state("ready")
	battle.fighters[1].position = town.points[0]
	for i in 5:
		battle._score(0 if i==0 else 22.5)
		for site in battle.sites:
			if i==4 and site.id=="z_town": continue # Its soldier is down until the victory trial.
			var pole: Node3D = site.pole
			var flag: Node3D = pole.get_node("allies" if i<2 else "axis")
			var other: Node3D = pole.get_node("axis" if i<2 else "allies")
			var height: float = [5.56,3.46,1.36,3.46,5.56][i]
			expect(site.score==22.5*i and flag.is_visible_in_tree() and not other.visible
					and is_equal_approx(flag.position.y,height),site.id+" actual flag at "+str(site.score))
		if captures:
			battle.focus = bridge.pole.global_position+Vector3(1,2,0)
			battle.width = 48
			battle._view(0)
			await _capture("flag-"+str(i))
			if i==3:
				battle.focus = town.pole.global_position+Vector3(1,2,0)
				battle._view(0)
				await _capture("town-flag")
		if i==3:
			a.position = battle.terrain.floor_at(Vector3(-44,0,24))
			d.position = bridge.points[0]
			battle.fighters[1]._state("down")
			battle._score(100)
			expect(bridge.score==42.5 and bridge.pole.get_node("allies").visible
					and bridge.pole.get_node("allies").position.y>1.36 and town.score==67.5,"Reverse through neutral, wounded do not score")
			d._state("dead")
			a.position = bridge.points[0]
			battle._score(25)
	expect(bridge.owner==0 and bridge.border._state==0 and town.owner==1 and battle.winner==-1,"Only bridge flips at 90")
	d._state("ready")
	d.position = a.position
	a._state("down")
	battle._score(1)
	expect(bridge.score==90 and bridge.owner==0,"Completed capture locks")
	for site in battle.sites:
		site.owner = 1
		site.score = 0
	for u in battle.fighters:
		battle._deploy(u,true)
	battle.remaining = saved
	battle._score(0)


func _roofs(battle) -> void:
	var u: Fighter = battle.fighters[0]
	var old := u.position
	u.position = battle.terrain.nearest(Vector3(44,0,10))
	var room: Dictionary = battle.roof_at(u.position)
	expect(not room.is_empty(),"Bunker has an intact roof")
	if room:
		var layers := u.vest_hits_left
		battle.blast(u.position,false)
		expect(u.condition=="ready" and u.vest_hits_left==layers and u.suppression==0,
				"Roof absorbs mortar, including when visually cut away")
		var door: Vector2 = room.door
		u.position = battle.terrain.floor_at(Vector3(door.x,0,door.y-1.5))
		battle.blast(battle.terrain.floor_at(Vector3(door.x,0,door.y)),false)
		expect(battle.roof_at(u.position) and u.condition=="ready" and u.vest_hits_left==layers,
				"Outside mortar blast does not penetrate bunker")
	u.position = old


func _mouse(p: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = p
	root.push_input(move,true)


func _pan(battle,g: Dictionary,point: Vector3) -> void:
	var size: Vector2 = battle.hud.size
	var center := size*0.5
	var delta := Vector2(point.x-g.pos.x,point.z-g.pos.z)
	var screen := delta*Vector2(1,sin(-battle.camera.rotation.x))
	var extent := (screen/center).abs()
	_mouse(center+screen/maxf(extent.x,extent.y))
	battle._view(1.0/60)
	expect(battle._look.length()>0 and battle._look.length()<0.4 and battle.width==45,
			"Mortar starts gliding without zooming out")
	for i in 140: battle._view(1.0/60)
	var previous: Vector2 = battle._look
	var pixel: Vector2 = battle.camera.unproject_position(point)
	_mouse(pixel)
	battle._view(0.2)
	battle.aim = battle._cursor_point()
	expect(previous==battle._look and battle.aim.distance_to(point)<0.15,
			"Scope holds while refining aim on the bridge "+str(battle.aim))
	_mouse(Vector2(0,center.y))
	for i in 200: battle._view(1.0/60)
	expect(is_equal_approx(battle._look.length(),75.0),"Scope centre capped at 75 m")
	battle._look = previous
	_mouse(pixel)
	battle._view(0)
	battle.aim = battle._cursor_point()


func _spotting(battle,g: Dictionary,point: Vector3) -> void:
	var front: Fighter = battle.fighters[11]
	var enemy: Fighter = battle.fighters[0]
	var old := front.position
	var start := enemy.position
	var rot: Vector3 = front.avatar.rotation
	enemy.position = point
	front.position = battle.terrain.floor_at(point+Vector3.RIGHT*11)
	front.avatar.rotation.y = PI/2.0
	battle.orders._index()
	battle.orders._sense(front)
	battle._view(0)
	var fix: Dictionary = battle.guns.solution(g,battle.player,battle.aim)
	expect(fix.calibrated and not enemy.visible and battle.visible_enemy(front,enemy),
			"Ally sees enemy, mortar sees only the fix beyond 38 m")
	await _capture("mortar-calibrated")
	battle.elapsed += 2.01
	var blind: Dictionary = battle.guns.solution(g,battle.player,battle.aim)
	expect(blind.blind and is_equal_approx(blind.scatter,fix.scatter*2.0) and
			not battle.orders.sightings(battle.player).is_empty(),"Only a fading spot remains after two seconds")
	battle.elapsed += 3.0
	battle._view(0)
	expect(battle.orders.sightings(battle.player).is_empty() and not enemy.visible,"No target or mark at 5.01 s")
	await _capture("mortar-blind")
	front.position = old
	front.avatar.rotation = rot
	enemy.position = start
	battle.orders._sensors.clear()


func _controls(battle) -> void:
	await tap(KEY_Z)
	expect(battle.player and battle.player.side==0 and battle.fighters.has(battle.player) and battle.player.grace==0,"Take existing attack slot")
	expect(not battle.fighters[15].visible,"Joining an active slot hides distant enemies")
	await tap(KEY_TAB)
	expect(not battle.player and battle.fighters[15].visible,"Back to spectator")
	await tap(KEY_C)
	expect(battle.player and battle.player.side==1 and battle.fighters.size()==20,"Take existing defence slot")
	var u: Fighter = battle.player
	u._state("ready")
	battle.trigger = false
	battle.tracers.clear()
	battle._score(0)
	battle.guns.leave(u)
	battle._grenades.clear()
	battle.player_move = Vector2.ZERO
	for g in battle.guns.items:
		if g.site_id!="z_bridge": continue
		if g.crew: battle.guns.leave(g.crew)
		u.position = g.seat_pos
		u.toss_left = 0
		await tap(KEY_E)
		expect(g.gunner==u,g.id+" physical E")
		if g.gunner!=u: continue
		g.cooldown = 0
		g.reload = 0
		_mouse(battle.hud.size*0.5)
		battle._view(0.2)
		battle.tracers.clear()
		if g.kind=="mortar_pit":
			var target: Vector3 = battle.terrain.floor_at(Vector3(14,0,24))
			_pan(battle,g,target)
			await _spotting(battle,g,target)
		else:
			var point: Vector3 = battle.sites[0].points[0]
			g.turret.aim(Vector2(point.x-g.pos.x,point.z-g.pos.z))
			battle._view(0.5)
			var edge: Vector3 = battle.terrain.floor_at(g.pos+Vector3(g.heading.x,0,g.heading.y)*45)
			var frame := Rect2(0,82,battle.hud.size.x,battle.hud.size.y-151)
			expect(frame.has_point(battle.camera.unproject_position(point)) and frame.has_point(battle.camera.unproject_position(edge)),
					"MG sees bridge centre and full 45 m line within play area")
			_mouse(battle.camera.unproject_position(point))
			battle.aim = battle._cursor_point()
		var before: int = g.shots
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = battle.cursor
		click.pressed = true
		root.push_input(click,true)
		battle.guns.tick(1.0/60)
		expect(g.shots>before,g.id+" left click fires")
		click.pressed = false
		root.push_input(click,true)
		battle._single = false
		if g.kind=="mg_nest":
			var fixed: Vector3 = battle.aim
			for i in 30:
				battle._view(1.0/60)
				battle.aim = battle._cursor_point()
			expect(battle.aim==fixed,"Stationary pointer keeps its ground target as the MG camera settles")
		u._pose(0.2)
		u.avatar.operate(g)
		battle._view(0.1)
		await frames(3)
		if g.kind=="mortar_pit" and battle.guns.shells:
			battle.guns._flights(battle.guns.shells[0].left-battle.guns.WARNING)
			battle.hud.queue_redraw()
		await _capture(g.kind)
		await tap(KEY_E)
		expect(not battle.guns.mounted(u),g.id+" E to leave")


func _victory(battle) -> void:
	var u: Fighter = battle.fighters[0]
	battle.join(-1)
	u._die()
	battle._physics_process(1.0/60)
	expect(battle.reserves[0]==30 and u.condition=="dead","No instant replacement")
	battle.elapsed += battle.REPLACE
	battle._physics_process(1.0/60)
	expect(battle.reserves[0]==29 and u.condition=="ready" and u.grace==0 and battle.fighters.size()==20,"One reserve rejoins the vacated slot")
	battle.remaining = 0.5
	battle._score(1)
	expect(battle.winner==1 and battle.remaining==0,"Defence wins on timeout")
	battle.winner = -1
	battle.remaining = 2
	for site in battle.sites:
		site.score = 89
		battle.fighters[battle.sites.find(site)].position = site.points[0]
	for v in battle.fighters:
		if v.side==1: v.position = battle.terrain.floor_at(Vector3(96,0,-10))
		else: v._state("ready")
	battle._score(1)
	expect(battle.winner==0 and battle.sites[1].owner==0 and battle.sites[0].owner==0,"Both flags decide the match")
	var town_flag: Node3D = battle.sites[1].pole.get_node("axis")
	expect(town_flag.is_visible_in_tree() and is_equal_approx(town_flag.position.y,5.56),"Town flag fully raised at 90")
	battle.sites[1].owner = 1
	battle.sites[1].score = 0
	for side in 2:
		battle.winner = -1
		battle.reserves = [1,1]
		battle.reserves[side] = 0
		for v in battle.fighters:
			v._state("dead" if v.side==side else "ready")
		battle._score(0)
		expect(battle.winner==1-side,"Exhausted pool side "+str(side))


func _simulate(battle) -> void:
	var staffed := {}
	var samples := [[],[],[],[]]
	var origins := {}
	var stalled := {}
	var invalid := {}
	var stuck := {}
	var orders := {}
	for i in 3600:
		await physics_frame
		samples[0].append(battle.ai_usec)
		samples[1].append(battle.decision_usec)
		samples[2].append(battle.action_usec)
		samples[3].append(battle.tick_usec)
		if i==240 or i==2100:
			await _capture("bridge" if i==240 else "reinforcements")
		if i%6: continue
		for g in battle.guns.items:
			if g.gunner: staffed[g.id] = true
		for u: Fighter in battle.fighters:
			if u.condition=="dead": continue
			var p := u.position
			if not battle.terrain.valid(p) or absf(p.y-battle.terrain.floor_at(p).y)>0.02 or battle.level.swim_depth(Vector2(p.x,p.z))>0.6:
				invalid[u.id] = p
			var goal: Vector3 = u.intent.get("move_target",p)
			if u.condition!="ready" or u.avatar.treating or battle.guns.mounted(u) or goal.distance_to(p)<1.5 or p.distance_to(origins.get(u.id,Vector3.INF))>0.45:
				origins[u.id] = p
				stalled[u.id] = i
			elif i-stalled.get(u.id,i)>480:
				stuck[u.id] = [p,goal]
		for q in battle.orders.squads:
			orders[q.order] = true
	expect(invalid.is_empty(),"No clipping / deep water "+str(invalid))
	expect(staffed.has("z_bridge_mg_nest_1") and staffed.has("z_bridge_mortar_pit_1"),
			"Both bridge positions manned in live play "+str(staffed.keys()))
	expect(stuck.is_empty(),"No 8s stationary march "+str(stuck))
	expect(battle.first_fire.min()>=0 and battle.first_fire.max()<60 and battle.hits.min()>0,"Both teams engage within one minute")
	expect(battle.elapsed>=60 and battle.fighters.size()==20,"60 seconds, 20 slots")
	var report := FileAccess.open("res://.godot/skirmish-"+DisplayServer.get_name()+"-perf.txt",FileAccess.WRITE)
	var shots := {}
	for g in battle.guns.items: shots[g.id] = g.shots
	var summary := "60s · 20 slots · first shot %s hits %s score %.2f · commands %s · seats %s"%[battle.first_fire,battle.hits,battle.sites[0].score,orders.keys(),shots]
	print(summary)
	report.store_line(summary)
	for index in 4:
		var values: Array = samples[index]
		values.sort()
		var result := "%s P95 %.3f ms P99 %.3f ms"%[["AI","orders","action","simulation"][index],values[3419]/1000.0,values[3563]/1000.0]
		print(result)
		report.store_line(result)
	report.close()
