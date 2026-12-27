extends "res://tests/range_check.gd"

const DB := preload("res://campaign/map_db.gd")
const Terrain := preload("res://campaign/terrain.gd")
const Builder := preload("res://campaign/map_builder.gd")
const EXPECTED := {
	"poland_1939":{"mg_nest":17,"mortar_pit":5,"bunker_mg":9,"aa_flak":1,"howitzer":1},
	"norway_1940":{"mg_nest":23,"mortar_pit":8,"bunker_mg":15,"aa_flak":1,"coastal_gun":1},
	"stalingrad_1942":{"mg_nest":26,"mortar_pit":9,"bunker_mg":16,"aa_flak":1,"howitzer":1},
}


func run() -> void:
	game = preload("res://campaign_preview.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for id in DB.IDS:
		game.switch_map(id)
		game.toggle_table()
		await frames(3)
		expect(game.scout.mounted.is_empty(),id+" clean map change")
		var level: Builder = game.world
		var counts := {}
		var ids := {}
		var samples := {}
		for gun in level.emplacements:
			var label: String = id+" "+gun.id
			expect(not gun.site_id.is_empty() and not ids.has(gun.id),label+" unique ID")
			ids[gun.id] = true
			counts[gun.kind] = counts.get(gun.kind,0)+1
			_check_pivot(gun,label)
			var seat := Vector2(gun.seat_pos.x,gun.seat_pos.z)
			if gun.has("deck"):
				var clear := level.walkable(gun.deck.foot)
				for step in 21:
					clear = clear and level.deck_clear(gun.deck,gun.deck.top.lerp(seat,step/20.0))
				expect(clear and is_equal_approx(gun.seat_pos.y,gun.deck.base_y+gun.deck.height),label+" roof access")
				continue
			var open := level.walkable(seat) and level.swim_depth(seat)<=0
			expect(open and is_equal_approx(gun.seat_pos.y,level.ground.height_at(seat)),label+" stand "+str(seat))
			var start := _approach(level,seat,gun.facing)
			expect(start.is_finite(),label+" approach "+str(seat))
			if not open or not start.is_finite() or gun.kind not in ["mg_nest","mortar_pit"]:
				continue
			game.scout.land(level,start)
			game.scout._ground_step(level,start)
			expect(game.scout.nearby_mount(level).get("id")==gun.id,label+" reachable from approach")
			if not samples.has(gun.kind):
				samples[gun.kind] = [gun,start]
		expect(counts==EXPECTED[id],id+" complete inventory "+str(counts))
		for facility in game.data.facilities:
			if not facility.has("arc_deg"):
				continue
			var guns := level.emplacements.filter(func(g): return g.site_id==facility.id and g.has("variant"))
			expect(guns.size()==1 and guns[0].arc_deg==facility.arc_deg and guns[0].variant==facility.variant,facility.id+" configured gun")
			if guns.size()==1:
				var faction: String = game.data.factions.defend
				level.landmarks.set_facility(facility.id,"destroyed",faction)
				expect(not guns[0].turret.is_visible_in_tree(),facility.id+" no floating weapon on ruins")
				game._sync()
				expect(guns[0].turret.is_visible_in_tree(),facility.id+" restored gun")
		for kind in ["mg_nest","mortar_pit"]:
			expect(samples.has(kind),id+" "+kind+" sample")
			if samples.has(kind):
				await _operate(samples[kind][0],samples[kind][1],id==DB.IDS[0])
	print("CAMPAIGN EMPLACEMENTS  %d/%d" % [count-problems.size(),count])
	game.queue_free()
	await process_frame
	quit(int(not problems.is_empty()))


func _check_pivot(gun: Dictionary, label: String) -> void:
	var pivot: Node3D = gun.turret
	expect(is_instance_valid(pivot) and pivot.get_child_count()>0 and pivot.is_visible_in_tree()
			and pivot.global_position.is_equal_approx(gun.pos),label+" active visual pivot")
	expect(gun.facing.is_normalized() and gun.arc_deg>0 and gun.arc_deg<=180,label+" arc")
	var tip: Vector3 = gun.muzzle_pos - gun.pos
	var angle := deg_to_rad(minf(141,gun.arc_deg+18))
	var stop := minf(angle,deg_to_rad(gun.arc_deg))
	for side in [-1.0,1.0]:
		gun.turret.aim(gun.facing.rotated(angle*side))
		var expected: Vector3 = gun.pos + tip.rotated(Vector3.UP,-stop*side)
		expect(is_equal_approx(pivot.rotation.y,-stop*side) and gun.muzzle_pos.distance_to(expected)<0.001
				and gun.heading.distance_to(gun.facing.rotated(stop*side))<0.001,label+" traverse and muzzle")
	gun.turret.aim(gun.facing)


func _approach(level: Builder, seat: Vector2, front: Vector2) -> Vector2:
	for i in 12:
		var p := seat-front.rotated(i*TAU/12)*1.4
		if level.walkable(p) and level.swim_depth(p)<=0 and level.clear_span(p,seat,Rect2()):
			return p
	return Vector2.INF


func _operate(gun: Dictionary, start: Vector2, first: bool) -> void:
	var scout = game.scout
	game.inspect(start)
	game.land()
	scout._ground_step(game.world,start)
	await frames(2)
	expect(game.overlay._command.begins_with("E   操作"),gun.id+" E prompt")
	tap(KEY_E)
	await frames(3)
	expect(scout.mounted.get("id")==gun.id and scout.position.distance_to(gun.seat_pos)<0.01,gun.id+" E seats player")
	if not scout.mounted:
		return
	var mg: bool = gun.kind=="mg_nest"
	var desired: Vector2 = gun.facing.rotated(deg_to_rad(85 if mg else 123))
	var mouse: Vector2 = game.camera.unproject_position(gun.pos+Terrain.world(desired*8))
	aim_screen(mouse)
	await frames(5)
	var theta := deg_to_rad(55 if mg else 123)
	expect(gun.heading.distance_to(gun.facing.rotated(theta))<0.01,gun.id+" mouse and limits")
	expect(game.overlay._arc.size()>2 and game.overlay._full_circle!=mg,gun.id+" projected arc")
	var grip: Vector3 = gun.pos+gun.turret.basis*gun.grip if mg else gun.controls
	var gaze: Vector3 = -scout.avatar.basis.z
	expect(gaze.dot((grip-scout.position)*Vector3(1,0,1))>0 and not scout.avatar._arms.visible,gun.id+" faces controls")
	for i in 2:
		var hand: Vector3 = scout.avatar._vault_arms[i].get_child(2).global_position
		expect(hand.distance_to(grip)<0.39,gun.id+" hand on control "+str(hand.distance_to(grip)))
	if first and "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var file := "res://.godot/trackb-%s.png" % ("mg" if mg else "mortar")
		expect(root.get_texture().get_image().save_png(file)==OK,"Save "+file)
	tap(KEY_E)
	await frames(2)
	expect(not scout.mounted and game.overlay._arc.is_empty(),gun.id+" E releases")
	tap(KEY_E)
	await frames(2)
	scout.step(game.world,1.0/60.0,(start-scout.feet()).normalized(),Vector2.ZERO)
	expect(not scout.mounted and scout.avatar._rifle.is_visible_in_tree(),gun.id+" walking releases")
	tap(KEY_E)
	await frames(2)
	expect(not scout.mounted.is_empty(),gun.id+" re-seat before leaving map")
