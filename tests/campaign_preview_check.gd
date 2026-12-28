extends "res://tests/range_check.gd"

const DB := preload("res://campaign/map_db.gd")
const Terrain := preload("res://campaign/terrain.gd")
const Scene := preload("res://campaign_preview.tscn")


func tap(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)
	await frames(2)


func press(pos: Vector2, index := MOUSE_BUTTON_LEFT, double := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.pressed = down
		event.position = pos
		event.double_click = double
		event.button_index = index
		root.push_input(event,true)
	await frames(2)


func button(key: String) -> void:
	expect(game.table.visible and game.table.buttons.has(key),"Reachable command " + key)
	if game.table.buttons.has(key):
		await press(game.table.buttons[key].get_center())


func run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	current_scene = game
	if "--demo" in OS.get_cmdline_user_args():
		expect(not game.world and not game.table,"No campaign constructed by demo")
		await frames(12)
		game = current_scene
		expect(game != null and game.scene_file_path == "res://range.tscn" and game.demo_mode,
				"Direct scene URL returns to the demo")
		print("CAMPAIGN DEMO  %d/%d" % [count-problems.size(), count])
		if problems.is_empty():
			await finish_checks()
		else:
			quit(1)
		return
	await frames(5)
	var cap := Engine.max_fps
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	expect(Engine.max_fps==15 if cap==0 else Engine.max_fps==mini(cap,15),"Reduce background GPU usage")
	game.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	expect(Engine.max_fps==cap,"Restore foreground FPS limit")
	var table = game.table
	var chart = table.chart
	for id in DB.IDS:
		if game.data.id != id:
			await button(id)
		var data: Dictionary = game.data
		expect(data.id == id and table.visible and table.briefing and not game.world.visible,"Open " + id)
		var state = game.state
		var world = game.world
		var clickable := 0
		for deck in world.city.terraces:
			var item: Dictionary = chart.item_at(chart._plan_rect(deck.rim).get_center())
			# A label over a building silently turns its ladder shortcut into a zone.
			if item.get("id","").begins_with("roof_"):
				expect(Vector2(item.pos[0],item.pos[1]).is_equal_approx(deck.foot),id+" double ladder pin")
				var angle: float = game.street_yaw
				table._choose(item)
				var forward := Vector2(sin(game.yaw),cos(game.yaw))
				expect(game.focus.is_equal_approx(deck.foot) and game.street_yaw == game.yaw and
						deck.face.dot(forward)>0.5 and deck.upper.face.dot(forward)>0.5,id+" both ladder faces visible")
				game.street_yaw = angle
				game.toggle_table()
				clickable += 1
		expect(clickable==world.city.terraces.size(),id+" discoverable rooftops at briefing scale")
		var marker_pos: Vector2 = chart.project(data.zones[0].pos)
		chart._hover(data.zones[0],marker_pos)
		expect(chart.measure.contains("步行最少") and chart.elevation.contains("高差"),id+" map ruler")
		chart._hover({})
		expect(chart.measure.is_empty() and chart.elevation.is_empty(),id+" clear ruler")
		var street_hit := false
		for road in world.ground.roads:
			var mid: Vector2 = (road.a + road.b) * 0.5
			var screen: Vector2 = chart.project([mid.x,mid.y])
			var pin: Dictionary = chart.item_at(screen)
			if pin.has("street") and pin.name == road.name:
				await press(chart.position+screen)
				expect(not table.visible and game.focus.distance_to(mid)<0.05,"Fly to "+road.name)
				await tap(KEY_TAB)
				street_hit = true
				break
		expect(street_hit,id+" chart street picking")
		if id == "norway_1940":
			for access in chart._lake_access:
				var spot: Vector2 = chart.project(access.pos)
				expect(chart.item_at(spot).get("id","") == access.id,"Pick "+access.id)
				await press(chart.position+spot)
				expect(not table.visible and game.focus.distance_to(Terrain.point(access.pos))<0.05,"Visit "+access.id)
				await tap(KEY_TAB)
			game.inspect(Vector2(-28,11))
			game.land()
			expect(game._sector().is_empty(),"Landing outside the sandbags does not capture the tower")
			game.inspect(Vector2(-28,4))
			game.land()
			expect(game._sector().get("id")=="z_lake","Tower courtyard within capture radius")
			var water := Vector2(-28,36)
			game.inspect(water)
			game.land()
			expect(game.scout.swimming and game._sector().is_empty(),"A swimmer cannot take the watch")
			await tap(KEY_TAB)
			chart._hover({},chart.project([water.x,water.y]))
			expect(chart.elevation.contains("水深") and is_equal_approx(chart.focus_height,Terrain.LAKE_LEVEL),"Chart reads lake surface")
		for river in data.rivers:
			for crossing in river.crossings:
				if crossing.type == "bridge":
					continue
				await press(chart.position + chart._crossing_label(river,crossing).get_center())
				expect(not table.visible and game.focus == Terrain.point(crossing.pos),crossing.type)
				await tap(KEY_F)
				expect(game.walking and game.scout.wet == (crossing.type == "ford"),"Crossing ground")
				await tap(KEY_TAB)
		for marker in data.beaches + data.naval_spawns:
			var pin: Vector2 = chart.project(marker.pos)
			expect(chart.item_at(pin).id == marker.id,"coastal chart "+marker.id)
			expect(world.walkable(Terrain.point(marker.pos)) == (marker in data.beaches),"shoreline "+marker.id)
		for place in data.hq_bases + data.zones + data.pois + data.facilities:
			var coords: Vector2 = chart.position + chart.project(place.pos)
			var label: Rect2 = chart.labels[place.id]
			expect(chart.bounds.encloses(label) and chart.item_at(label.get_center()).id == place.id,place.id+" label")
			await press(coords)
			if not place.has("type"):
				expect(not table.visible and game.focus == Terrain.point(place.pos), "Inspect " + place.id)
				var cross := game.camera.unproject_position(Terrain.world(game.focus,game.world.ground.height_at(game.focus))) as Vector2
				expect(cross.distance_to(game.overlay._sight) < 0.5,"Reticle points to ground " + place.id)
				await tap(KEY_TAB)
				for sub in place.get("sub_points", []):
					await press(chart.position + chart.project(sub))
					expect(game.focus == Terrain.point(sub),place.id+" sub-point " + str(sub))
					await tap(KEY_TAB)
				continue
			expect(table.visible and table.selected == place.id and not table.briefing,
					"Inspect facility %s got %s at %s" % [place.id,table.selected,coords])
			var status: Dictionary = state.facilities[place.id]
			var target: Node3D = world.landmarks.get_node(place.id)
			await button("deploy")
			expect(game.walking and not table.visible and game.focus.distance_to(Terrain.point(place.pos)) < 16,
					"Walk next to selected facility " + place.id)
			await tap(KEY_TAB)
			await button("demolish")
			expect(status.status == "destroyed" and target.get_node("Wreck").visible and not target.get_node("Active").visible,place.id+" wreckage")
			await button("fast")
			expect(absf(status.remaining-place.repair_time_s+60)<0.5,place.id+" +60s")
			await button("inspect")
			expect(not table.visible and game.focus == Terrain.point(place.pos),"Inspect wreck")
			await tap(KEY_TAB)
			var claim: Vector2 = table.buttons.capture.get_center()
			await button("capture")
			await press(claim,MOUSE_BUTTON_LEFT,true)
			var pole: Node3D = target.get_node("Flagpole")
			expect(status.status == "captured" and status.remaining == 0 and target.get_node("Active").visible and
					pole.visible and pole.get_node(data.factions.attack).visible and not pole.get_node(data.factions.defend).visible,"Captured flag")
			var paid: int = state.rp
			await button("retake")
			await button("demolish")
			status.remaining = 0.025
			await frames(5)
			expect(status.status == "active" and target.get_node("Active").visible and state.rp == paid,place.id+" auto repair")
			await button("deploy")
			if place.variant in ["cliff","rooftop"]:
				expect(game._target() == "","AA protected by solid platform")
				var nearest: Dictionary
				for deck in world.landmarks.platforms:
					if deck.foot.distance_to(Terrain.point(place.pos)) < 12:
						nearest = deck
				game.inspect(nearest.foot)
				game.land()
				await tap(KEY_SPACE)
				await frames(26)
				var latched: Vector3 = game.scout.position
				await travel([KEY_W],42)
				var held: Vector3 = game.scout.position
				await frames(18)
				expect(held.y > latched.y+1 and held == game.scout.position,"W and release hold ladder")
				await travel([KEY_S],21)
				expect(game.scout.position.y < held.y-0.5,"Reverse ladder descent")
				# The cliff foot may be below the foundation. Release at
				# the actual roof instead of timing from nominal building height.
				await travel([KEY_W],600,true)
				expect(game.scout.platform == nearest,"Complete manual climb, reach AA apron")
				await tap(KEY_TAB)
				expect(is_equal_approx(chart.focus_height,game.scout.position.y),"Measure from the AA roof")
				await tap(KEY_TAB)
				await travel([KEY_W],24)
			expect(game._target() == place.id,"%s %s within reach at %s" % [id,place.id,game.scout.position])
			await tap(KEY_E)
			expect(status.status == "destroyed" and game._target().is_empty() and state.rp == paid,place.id+" blast on foot")
			await tap(KEY_R)
			expect(table.visible and status.status == "captured" and status.remaining == 0 and
					state.zones[place.linked_zone] == data.factions.defend,place.id+" secure only local equipment after blast")
		var pickup: Vector2 = table.buttons.intel.get_center()
		await button("intel")
		await press(pickup,MOUSE_BUTTON_LEFT,true)
		expect(state.intel.status == "active",id+" intel")
		await button("sell")
		expect(state.intel.status == "sold",id+" sell")
		await button("intel")
		await button("raid")
		expect(state.intel.status == "raided" and state.crates.size()>0,id+" raid")
		await button("walk")
		expect(game.walking and game.scout.visible and game.world.visible and not table.visible and is_equal_approx(game.camera.size,45),"Deploy")
		await press(Vector2(450,250),MOUSE_BUTTON_WHEEL_UP)
		expect(is_equal_approx(game.camera.size,45),"No ground zoom")
		var middle := root.get_visible_rect().size * 0.5
		var motion := InputEventMouseMotion.new()
		motion.position = middle + Vector2(middle.x,0)
		root.push_input(motion,true)
		await frames(34)
		expect(absf(game._lead.x - 10.5) < 0.1, "45 m / 33 m horizontal lead")
		await tap(KEY_TAB)
		var frozen: Vector3 = game.scout.position
		await tap(KEY_SPACE)
		expect(table.visible and game.scout.position == frozen,"No input through map")
		await tap(KEY_TAB)
		await tap(KEY_F)
		await press(middle,MOUSE_BUTTON_WHEEL_DOWN)
		await frames(24)
		expect(not game.walking and game.camera.size > 100 and game.camera.size < game.zoom,"Flight zoom")
		await tap(KEY_HOME)
		await frames(56)
		var safe := root.get_visible_rect().grow_individual(-16,-86,-16,-58)
		for corner in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
			var p: Vector2 = corner * world.ground.bounds.size * 0.5
			var ground := Terrain.world(p,world.ground.height_at(p))
			expect(safe.has_point(game.camera.unproject_position(ground)),id+" full overview "+str(corner))
		if not world.landmarks.fuel.is_empty():
			var station: String = world.landmarks.fuel.keys()[0]
			game.inspect(world.landmarks.fuel[station]+Vector2.DOWN*5)
			game.land()
			await tap(KEY_E)
			expect(world.landmarks.get_node(station).get_node("Wreck").visible,"Fuel drums only")
		if id == "stalingrad_1942":
			var tram: Dictionary = world.landmarks.platforms.filter(func(d): return d.type == "tram")[0]
			game.inspect(tram.foot)
			game.land()
			await tap(KEY_SPACE)
			await frames(53)
			expect(game.scout.avatar.action == "tram" and not game.scout.avatar.climbing,"Hold tram edge without a ladder")
			await frames(78)
			expect(game.scout.platform == tram,"Reach tram roof")
			# Stop short for a controlled descent, then repeat without Space.
			await travel([KEY_D],21)
			await frames(4)
			var parked: Vector3 = game.camera.position
			await frames(10)
			expect(game.camera.position.distance_to(parked)<0.015,"No camera drift on roof")
			var jump: Dictionary = game.scout.entrance(world)
			expect(jump.get("type") == "drop","Controlled descent at open edge")
			await tap(KEY_SPACE)
			await frames(42)
			expect(game.scout.avatar.action == "dismount","Hang from tram before releasing")
			await frames(58)
			expect(game.scout.recovery==0 and game.focus.distance_to(jump.get("foot",tram.foot))<0.02
					and world.walkable(game.focus),"Land on indicated ground without a high fall")
			game.inspect(tram.foot)
			game.land()
			await tap(KEY_SPACE)
			await frames(128)
			await travel([KEY_D],46)
			expect(game.scout.falling,"Walk diagonally off the tram without Space")
			await frames(56)
			expect(not game.scout.platform and not game.scout.falling and world.walkable(game.focus),
					"Oblique walk-off reaches clear ground")
		var deck: Dictionary = world.landmarks.platforms[0]
		game.inspect(deck.foot)
		game.land()
		await tap(KEY_SPACE)
		expect(not game.scout.climbing.is_empty(),"Space enters climb")
		await tap(KEY_TAB)
	await button(DB.IDS[0])
	expect(game.state.rp > 0 and game.state.intel.status == "raided","Map session persists")
	expect(not game.walking and game.table.visible, "Swapping during climb lands in map mode")
	for id in DB.IDS:
		if game.data.id != id:
			await button(id)
		await movement_check()
		await field_check()
	game.queue_free()
	await frames(3)
	expect(get_nodes_in_group("cutaway_roof").is_empty(),"No stale roof after map swap")
	print("CAMPAIGN PREVIEW  %d/%d" % [count-problems.size(),count])
	quit(int(not problems.is_empty()))


# Continuous controls poll Input in the physics loop. Sending a single tap
# directly to the viewport bypasses the held-key state.
func travel(keys: Array, ticks: int, until_roof := false) -> Vector2:
	var start: Vector2 = game.focus
	for down in [true,false]:
		for code in keys:
			var event := InputEventKey.new()
			event.keycode = code
			event.physical_keycode = code
			event.pressed = down
			event.shift_pressed = KEY_SHIFT in keys and down
			Input.parse_input_event(event)
		Input.flush_buffered_events()
		if down:
			for i in ticks:
				await physics_frame
				if until_roof and game.scout.platform:
					break
	return game.focus - start


func movement_check() -> void:
	var stopped := await travel([KEY_W],8)
	expect(stopped.is_zero_approx(),"No movement under table")
	game.inspect(Vector2.ZERO)
	game.yaw = 0.0
	await frames(2)
	var north := await travel([KEY_W],15)
	var west := await travel([KEY_SHIFT,KEY_A],15)
	expect(north.y < 0 and west.distance_to(Vector2(north.y * 3.2,0)) < 0.01,"Shift flight boost")
	var path: Array = game.data.highways[0].points
	game.inspect(Terrain.point(path[0]).lerp(Terrain.point(path[1]),0.5))
	await tap(KEY_F)
	expect(absf(game.camera.rotation.y - game.street_yaw) < 0.001 and absf(game.street_yaw)>0.2,"angled foot view")
	await tap(KEY_C)
	expect(not game.overlay.contours,"hide live terrain contours")
	await tap(KEY_C)
	expect(game.overlay.contours,"restore terrain contours")
	var walk := await travel([KEY_W,KEY_D],30)
	expect(walk.distance_to(Vector2(1,-1).normalized().rotated(-game.street_yaw) * 2.7) < 0.004,"Diagonal 5.4 m/s")
	if game.world.ground.fords:
		game.inspect(game.world.ground.fords[0].get_center())
		game.land()
		await frames(2)
		var wet := await travel([KEY_D],60)
		expect(absf(wet.length() - 4.05) < 0.004,"Ford 4.05 m/s")


func visit(place: Dictionary) -> void:
	game.inspect(Terrain.point(place.pos))
	game.land()
	await frames(2)


func field_check() -> void:
	var data: Dictionary = game.data
	for zone in data.zones:
		await visit(zone)
		await tap(KEY_R)
		expect(game.table.visible and game.state.zones[zone.id] == data.factions.attack,zone.id+" captured on site")
		expect(game.state.extraction_open(zone.id) == zone.extraction,zone.id+" extraction")
	await button("intel")
	var sector: Dictionary = data.zones.filter(func(z):return z.extraction)[0]
	await visit(sector)
	await tap(KEY_T)
	expect(game.table.visible and game.state.intel.status == "sold","Frontline sale")
	for poi in data.pois:
		var quest: Dictionary = data.side_quests.filter(func(q):return q.target_poi == poi.id)[0]
		game.state.pick_intel(quest.id)
		await visit(poi)
		await tap(KEY_T)
		expect(game.table.visible and game.state.intel.status == "raided","Field raid " + poi.id)
	for base in data.hq_bases:
		await button("intel")
		await visit(base)
		await tap(KEY_R)
		var winner: String = data.factions.defend if base.side == "attack" else data.factions.attack
		expect(game.table.visible and game.state.winner == winner,"Base seized " + base.id)
		var frozen: float = game.state.intel.remaining
		await frames(8)
		expect(frozen > 0 and game.state.intel.remaining == frozen,"Freeze clocks at result")
		expect(not game.table.buttons.has("intel") and not game.table.buttons.has("capture"),"No commands after finish")
		await button("restart")
		expect(game.state.winner.is_empty() and game.state.rp == 0 and game.state.crates.is_empty(),"Restart only this campaign")
