extends SceneTree

## Synchronous timings for Alpha 03B. Run headless without --fixed-fps.
## Roads, trenches and river beds share the terrain mesh. Deck access is scripted.
const Builder := preload("res://campaign/map_builder.gd")
const Terrain := preload("res://campaign/terrain.gd")
const DB := preload("res://campaign/map_db.gd")
const Scout := preload("res://campaign/scout.gd")
const ROUTES := {
	"poland_1939": ["z_station", "z_birch"],
	"norway_1940": ["z_village", "beach_village"],
	"stalingrad_1942": ["z_fountain", "fac_aa"],
}
const SECTOR := 128.0
const HEIGHT := 1.78

var report: FileAccess
var ground: Terrain
var faces := PackedVector3Array()
var offshore: Array
var checks := 0
var failures := 0
var actor := PhysicsShapeQueryParameters3D.new()


func _initialize() -> void:
	run.call_deferred()


func log_line(line: String) -> void:
	print(line)
	report.store_line(line)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		log_line("FAIL " + message)


func elapsed(start: int) -> float:
	return (Time.get_ticks_usec() - start) / 1000.0


func run() -> void:
	report = FileAccess.open("res://.godot/campaign-nav.txt", FileAccess.WRITE)
	if not report:
		push_error("Cannot open campaign-nav.txt")
		quit(1)
		return
	var hull := CylinderShape3D.new()
	hull.radius = Builder.RADIUS
	hull.height = HEIGHT
	actor.shape = hull
	actor.collision_mask = 1
	expect(Engine.physics_ticks_per_second == 60, "Scout requires 60 Hz physics")
	log_line("NavigationMesh | heightfield + projected ground obstructions | synchronous Recast")
	log_line("Fine sector clips the bake to its bounds. Query times exclude Jolt sweeps (r=%.3f, h=%.2f)." % [hull.radius, HEIGHT])
	log_line("Exact edges only. Search budget = baked polygon count (default %d)." \
			% NavigationPathQueryParameters3D.new().path_search_max_polygons)
	for id in DB.IDS:
		var data := DB.load_map(id)
		expect(not data.is_empty(), id + " map load")
		if data.is_empty():
			continue
		var level := Builder.new()
		root.add_child(level)
		level.build(data)
		await physics_frame
		await physics_frame
		ground = level.ground
		offshore = data.naval_spawns
		var bounds := ground.bounds
		# Raise submerged vertices to the pier or crossing.
		# Everywhere else submerged cells are removed by projected blockers.
		var surface := ground.surface_vertices.duplicate()
		for i in surface.size():
			if surface[i].y < 0.56:
				var p := Vector2(surface[i].x,surface[i].z)
				surface[i].y = ground.height_at(p)
				# Do not let submerged corners tilt the outermost deck cells.
				# Water outside the rails stays cut by the obstacle mask.
				for deck in ground.decks:
					if deck.grow(Terrain.STEP).has_point(p):
						surface[i].y = ground.height_at(deck.get_center())
						break
		faces.resize(ground.surface_indices.size())
		for i in faces.size():
			faces[i] = surface[ground.surface_indices[i]]
		var source := parse_ground(level)
		var focus := pick_sector(data)
		var local := Rect2(Terrain.point(focus.pos) - Vector2.ONE * SECTOR / 2, Vector2.ONE * SECTOR)
		var start := Terrain.point(data.hq_bases[0].vehicle_spawns[0])
		var anchor := Terrain.point(focus.vehicle_spawns[0])
		var legs := connections(data, level)
		# The global grid allows two cells of erosion for corner clearance.
		# A 0.5 m grid rounded the radius to one cell and clipped sandbags.
		await benchmark(id, source, bounds, 0.4, start, legs)
		# 0.25 m keeps the same 0.5 m erosion as 0.125 m, at 1/4 of the cells.
		await benchmark(id + "/" + focus.id, parse_ground(level,local), local, 0.25, anchor, legs)
		level.free()
		report.flush()
		await physics_frame
	log_line("Godot allocator peak since process startup (not RSS): %.1f MiB" % (OS.get_static_memory_peak_usage() / 1048576.0))
	log_line("campaign_nav_check: %d/%d" % [checks - failures, checks])
	report.close()
	quit(1 if failures else 0)


func parse_ground(level: Builder, area := Rect2(), verbose := true) -> NavigationMeshSourceGeometryData3D:
	var source := NavigationMeshSourceGeometryData3D.new()
	var start := Time.get_ticks_usec()
	var full := not area.has_area()
	area = level.ground.bounds if full else area.intersection(level.ground.bounds)
	var count := 0
	# Only the footprints of ground collision boxes obstruct the
	# walkable plane. Feeding top faces into Recast creates false islands.
	# Projected spans are selected by cell centres. Padding by half a global
	# cell keeps narrow rails and poles in the raster.
	for obstacle in level.blockers + ground.swim_exclusions():
		var rect := obstacle.grow(0.2)
		if not full and not rect.intersects(area):
			continue
		count += 1
		var top := Terrain.world(rect.position)
		var bottom := Terrain.world(rect.end)
		source.add_projected_obstruction(PackedVector3Array([top,top+Vector3.RIGHT*rect.size.x,
				bottom,bottom-Vector3.RIGHT*rect.size.x]),-4.0,Builder.SOLID_HEIGHT,false)
	source.add_faces(faces,Transform3D.IDENTITY)
	var parse_ms := elapsed(start)
	if verbose:
		log_line("source boxes=%d parse_ms=%.2f" % [count, parse_ms])
	expect(source.get_projected_obstructions().size() == count and count > 0, "missing obstacles")
	return source


func pick_sector(data: Dictionary) -> Dictionary:
	for zone in data.zones:
		if zone.landmark in ["stone_bridge", "port", "tractor_factory"]:
			return zone
	return data.hq_bases[0]


func connections(data: Dictionary, level: Builder) -> Array:
	var legs := []
	var sites := {}
	var entries := {}
	for marker in data.hq_bases + data.zones + data.facilities + data.pois + data.beaches:
		sites[marker.id] = level.landing(Terrain.point(marker.pos))
		entries[marker.id] = marker
	var pair: Array = ROUTES[data.id]
	legs.append({"from": sites[pair[0]], "to": sites[pair[1]], "label": "march",
			"origin": entries[pair[0]], "target": entries[pair[1]], "level": level})
	for id in sites:
		legs.append({"to": sites[id], "label": id})
	var attack: Array = data.hq_bases[0].vehicle_spawns
	var defend: Array = data.hq_bases[1].vehicle_spawns
	for i in mini(attack.size(), defend.size()):
		legs.append({"from": Terrain.point(defend[i]), "to": Terrain.point(attack[i]), "label": "counterattack"})
	for base in data.hq_bases + data.zones:
		for anchor in base.vehicle_spawns:
			legs.append({"to": Terrain.point(anchor), "label": base.id})
	for room in level.landmarks.roofs:
		var center: Vector2 = room.rect.get_center()
		legs.append({"to": center, "label": "interior"})
		legs.append({"from":center, "to":room.door, "label":"exit"})
		if room.has("wing"):
			var wing: Rect2 = room.wing
			var inside := wing.get_center()
			inside.x += signf(center.x - inside.x) * wing.size.x * 0.14
			legs.append({"from":room.door, "to":inside, "label":"side bay"})
		# A route from behind the hall must wrap around to the front.
		var rear := Vector2(center.x,room.rect.position.y-2.0)
		legs.append({"from":rear,"to":center,"label":"rear approach"})
	for item in level.emplacements:
		if not item.has("deck"):
			legs.append({"to":Vector2(item.seat_pos.x,item.seat_pos.z),"label":item.id,"seat":true})
	for deck in level.landmarks.platforms:
		legs.append({"to": deck.foot, "label": deck.type})
	for area: Rect2 in level.ground.fords + level.ground.decks + level.landmarks.piers:
		var center := area.get_center()
		var delta := Vector2.RIGHT * (area.size.x / 2.0 + 1.0)
		if area in level.landmarks.piers:
			delta = Vector2.RIGHT * (area.size.x / 2.0 - 1.0) if area.size.x > area.size.y \
					else Vector2.DOWN * (area.size.y / 2.0 - 1.0)
		legs.append({"to": center, "label": "crossing"})
		legs.append({"from": center - delta, "to": center + delta, "label": "span"})
		legs.append({"from": center + delta, "to": center - delta, "label": "return"})
	# Test the hand-built flanking routes between sites. Breaking them into
	# legs forces the solver to visit each passage rather than bypass the district.
	var via: Array
	match data.id:
		"poland_1939":
			via = [[-224,-70],[-164,-54],[-37,-54],[-31,-123],[39,-123],[112,-85],[112,-8],
				[112,48],[68,48],[48,123],[-38,123],[-92,112],[-164,98]]
		"norway_1940":
			via = [[-164,232],[-164,181],[-122,177],[-47,158],[-35,185],[-35,233],
				[104,158],[166,167],[199,142],[224,67],[224,7],[170,-9],[170,-73]]
		"stalingrad_1942":
			via = [[152,-103],[109,-103],[91,-95],[39,-38],[13,-14],[-70,-4],[-170,-20],
				[-129,-67],[-65,-85],[35,-106],[64,-77],[115,-38],[196,-56],[227,-76]]
	for i in range(1,via.size()):
		legs.append({"from":Terrain.point(via[i-1]),"to":Terrain.point(via[i]),"label":"flank"})
	for leg in legs:
		if not level.walkable(leg.to) or (leg.has("from") and not level.walkable(leg.from)):
			expect(false, "Blocked ground endpoint: %s" % leg)
	return legs


func bake(source: NavigationMeshSourceGeometryData3D, area: Rect2, cell: float, border: float) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = cell
	mesh.cell_height = 0.125
	# Keep two cells for Recast's contour simplification at diagonal corners,
	# even when the player's collision cylinder fits inside one cell.
	mesh.agent_radius = maxf(2.0,ceilf(Builder.RADIUS / cell)) * cell
	mesh.agent_max_climb = 0.375
	mesh.agent_height = 1.875
	# Keep finer corners in the local bake. Over-detailed full-map contours
	# can fold back on themselves at the edges of the fjord.
	mesh.edge_max_error = 0.5 if area.size.x <= SECTOR else (0.85 if ground._weather == "snow" else 0.75)
	mesh.region_min_size = 4.0
	mesh.detail_sample_distance = 8.0
	mesh.detail_sample_max_error = 2.0
	mesh.filter_walkable_low_height_spans = true
	# The second height of a climb is a scripted handoff outside this plane.
	mesh.filter_baking_aabb = AABB(Terrain.world(area.position, -4.0), Terrain.world(area.size, Builder.SOLID_HEIGHT))
	mesh.border_size = border
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	return mesh


func benchmark(label: String, source: NavigationMeshSourceGeometryData3D, area: Rect2,
		cell: float, anchor: Vector2, legs: Array) -> void:
	var start := Time.get_ticks_usec()
	# Four aligned regions stay below Recast's vertex index limit on the
	# two large maps. Keep a common raster origin in the four-cell overlap.
	var split := 2 if area.size.x > 800 else 1
	var border := cell*4 if split > 1 else 0.0
	var meshes: Array[NavigationMesh] = []
	var span := area.size / split
	for z in split:
		for x in split:
			var tile := Rect2(area.position+Vector2(x,z)*span,span)
			var part := bake(source,tile.grow(border),cell,border)
			expect(part.get_polygon_count() > 0,label + " empty region " + str(tile))
			if not part.get_polygon_count():
				return
			meshes.append(part)
	var bake_ms := elapsed(start)
	var max_height := 0.0
	var polygons := 0
	for mesh in meshes:
		polygons += mesh.get_polygon_count()
		for p in mesh.vertices:
			max_height = maxf(max_height, absf(p.y))
	expect(max_height <= ground.land_mesh.get_aabb().end.y + 0.5, label + " walkable above ground at %s" % max_height)
	if area == ground.bounds:
		expect(max_height > ground.land_mesh.get_aabb().end.y-4.0, label + " missing hill relief")
	start = Time.get_ticks_usec()
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(map, false)
	# Join exactly coincident edges only. Never jump a gap between tiles.
	NavigationServer3D.map_set_use_edge_connections(map, false)
	NavigationServer3D.map_set_cell_size(map, cell)
	NavigationServer3D.map_set_cell_height(map, meshes[0].cell_height)
	# Match edges to 4 mm on the global raster. Coarser merging conflates
	# distinct short edges near narrow obstructions in the city.
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(map, 0.01)
	var regions: Array[RID] = []
	for mesh in meshes:
		var region := NavigationServer3D.region_create()
		NavigationServer3D.region_set_use_async_iterations(region, false)
		NavigationServer3D.region_set_navigation_mesh(region, mesh)
		NavigationServer3D.region_set_map(region, map)
		regions.append(region)
	NavigationServer3D.map_set_active(map, true)
	var synced := false
	for i in 180:
		await physics_frame
		synced = NavigationServer3D.map_get_iteration_id(map) > 0 and regions.all(
				func(r: RID) -> bool: return NavigationServer3D.region_get_iteration_id(r) > 0)
		if synced:
			break
	var sync_ms := elapsed(start)
	expect(synced, label + " map not synchronized")
	for spawn in offshore:
		var p := Terrain.point(spawn.pos)
		if area.has_point(p):
			var on_mesh := NavigationServer3D.map_get_closest_point(map,Terrain.world(p))
			expect(Vector2(on_mesh.x,on_mesh.z).distance_to(p) > 1.0,label+" deep water navigable at "+spawn.id)
	if area == ground.bounds and ground.island.has_area():
		for offset: Vector2 in [Vector2(0,39),Vector2(-51,0),Vector2(45,-12)]:
			var p := ground.island.get_center()+offset
			var nearest := NavigationServer3D.map_get_closest_point(map,Terrain.world(p))
			expect(p.distance_to(Vector2(nearest.x,nearest.z))>6.0,label+" walk mesh in lake "+str(p))
	var passed := 0
	var count := 0
	var query_ms := 0.0
	var worst_ms := 0.0
	var query := NavigationPathQueryParameters3D.new()
	query.map = map
	# The default search budget can return only part of a 1 km route.
	query.path_search_max_polygons = polygons
	query.path_search_max_distance = 0.0
	var result := NavigationPathQueryResult3D.new()
	for leg in legs:
		if leg.label == "march" and area != ground.bounds:
			continue
		var a: Vector2 = leg.get("from", anchor)
		var b: Vector2 = leg.to
		if a == b or not area.has_point(a) or not area.has_point(b):
			if leg.label == "march":
				expect(false,label + " missing endpoints for scout")
			continue
		start = Time.get_ticks_usec()
		query.start_position = Terrain.world(a,ground.height_at(a))
		query.target_position = Terrain.world(b,ground.height_at(b))
		NavigationServer3D.query_path(query, result)
		var path := result.get_path()
		var duration := elapsed(start)
		query_ms += duration
		worst_ms = maxf(worst_ms, duration)
		count += 1
		var error := check_path(path, a, b, leg.label in ["exit","span","return"],leg.get("seat",false))
		expect(error.is_empty(), "%s %s %s to %s %s" % [label, leg.label, a, b, error])
		if not error.is_empty():
			continue
		passed += 1
		if leg.label == "march":
			await walk_route(leg.level,path,leg.origin,leg.target)
	expect(count > 0, label + " no routes")
	log_line(("%s size=%dx%d cell=%.3f radius=%.3f bake_ms=%.2f sync_ms=%.2f polygons=%d " \
			+ "routes=%d/%d query_ms_total=%.2f query_ms_worst=%.2f") \
			% [label, area.size.x, area.size.y, cell, meshes[0].agent_radius, bake_ms, sync_ms,
					polygons, passed, count, query_ms, worst_ms])
	for region in regions:
		NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)


# Follow the baked route with the same 60 Hz Jolt movement as the preview.
# Count only the final departure from the first perimeter to the first entry
# into the next. The pin inside a building may differ from the landing point.
func walk_route(level: Builder, path: PackedVector3Array, origin: Dictionary, target: Dictionary) -> void:
	const DT := 1.0 / 60
	var scout := Scout.new()
	root.add_child(scout)
	var start := Terrain.point(origin.pos)
	var end := Terrain.point(target.pos)
	var start_radius := DB.approach_radius(origin)
	var end_radius := DB.approach_radius(target)
	scout.land(level,start)
	var label := "%s -> %s" % [origin.id, target.id]
	expect(scout.feet().distance_to(start) <= start_radius, label + " starts outside perimeter")
	var route := PackedVector2Array()
	for vertex in path:
		route.append(Vector2(vertex.x,vertex.z))
	var waypoint := 0
	var steps := 0
	var distance := 0.0
	var reached := false
	for tick in 60 * 90:
		await physics_frame
		var p := scout.feet()
		while waypoint < route.size() and p.distance_to(route[waypoint]) <= Scout.SPEED*DT*0.5:
			waypoint += 1
		if waypoint == route.size():
			break
		var dir := p.direction_to(route[waypoint])
		scout.step(level,DT,dir,dir)
		var q := scout.feet()
		if p.is_equal_approx(q):
			break
		if q.distance_to(start) <= start_radius:
			steps = 0
			distance = 0.0
		else:
			steps += 1
			distance += p.distance_to(q)
		if q.distance_to(end) <= end_radius:
			reached = true
			break
	log_line("Scout %s perimeter travel %.2f m in %.2f s (%d physics steps), end %s" % [
			label,distance,steps*DT,steps,scout.feet()])
	expect(reached,label + " blocked at " + str(scout.feet()))
	expect(steps * DT >= DB.MIN_TRAVEL_S,label + " shorter than %.1f s" % DB.MIN_TRAVEL_S)
	scout.free()


func check_path(path: PackedVector3Array, a: Vector2, b: Vector2, direct: bool, seat := false) -> String:
	if path.is_empty():
		return "empty path"
	# Recast erodes the tight space between sandbags. The last step must
	# be in interaction range and pass the same full cylinder sweep below.
	var reach := 1.8 if seat else 0.65
	if Vector2(path[0].x,path[0].z).distance_to(a) > 0.65 or Vector2(path[-1].x,path[-1].z).distance_to(b) > reach:
		return "partial path %s to %s" % [path[0], path[-1]]
	var physics := root.world_3d.direct_space_state
	var p := Terrain.world(a, HEIGHT * 0.5)
	var distance := 0.0
	path.append(Terrain.world(b))
	for vertex in path:
		var q := Vector3(vertex.x, HEIGHT * 0.5, vertex.z)
		distance += p.distance_to(q)
		if p.distance_squared_to(q) > 0.0001:
			actor.transform = Transform3D(Basis.IDENTITY, p)
			actor.motion = q - p
			var hit := physics.cast_motion(actor)
			if hit[0] < 1.0:
				return "blocked near %s" % p.lerp(q, hit[1])
		p = q
	if direct and distance > a.distance_to(b) + 1.0:
		return "unexpected detour %.1f m" % distance
	return ""
