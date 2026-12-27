extends SceneTree

## Read-only by default. Explicit -- --bake rebuilds the three route files.
const Builder := preload("res://campaign/map_builder.gd")
const DB := preload("res://campaign/map_db.gd")
const Combat := preload("res://campaign/zone_combat.gd")
const Terrain := preload("res://campaign/terrain.gd")
const CELL := 0.5
# Strategic links, not all-pairs shortcuts. Junctions can share a march.
const CHAINS := {
	"poland_1939":["birch mill bridge town station birch","mill station bridge"],
	"norway_1940":["village checkpoint lumber yard port tunnel village","tunnel lake lumber","lake yard"],
	"stalingrad_1942":["factory hill workers depot ferry silo store station factory",
			"station fountain depot","hill fountain silo","fountain store","workers ferry"]
}
# Specific road mouths or flanks. In particular the factory has three
# distinct gate approaches, and the island's two flanks start on land.
const APPROACHES := {
	"stone_bridge":[[-19,24],[58,24],[-4,57]],
	"crossroads_town":[[120,-8],[160,-46],[160,32]],
	"lake_watch":[[-18,0],[-33,8],[-33,-8]],
	"fountain":[[39,-38],[13,-14],[-15,-38]],
	"tractor_factory":[[-268,-188],[-204,-144],[-140,-188]]
}
var errors := 0
var checks := 0
var grid := AStarGrid2D.new()
var hull := PhysicsShapeQueryParameters3D.new()


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FAIL ",message)


func run() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = Builder.RADIUS
	shape.height = 1.78
	hull.shape = shape
	hull.collision_mask = 1
	hull.margin = 0.07
	var pending := {}
	for id in DB.IDS:
		var data := DB.load_map(id)
		var level := Builder.new()
		root.add_child(level)
		level.build(data)
		await physics_frame
		await physics_frame
		var zones := level.zone_combat_data
		if "--bake" in OS.get_cmdline_user_args():
			pending[id] = bake(level,data)
			if errors==0:
				zones = Combat.decode(level,data,pending[id])
		if errors==0:
			verify(level,data,zones)
		level.free()
		await physics_frame
		if errors:
			break
	# Keep the last good files whenever even one map fails its hull sweeps.
	if errors==0:
		for id in pending:
			save_routes(id,pending[id])
	print("campaign_zone_check: %d/%d" % [checks-errors,checks])
	quit(int(errors!=0))


func verify(level: Builder, data: Dictionary, zones: Dictionary) -> void:
	expect(zones.size()==data.zones.size(),data.id+" zone count")
	var links := 0
	var captures := 0
	var approaches := 0
	for marker in data.zones:
		var id: String = marker.id
		expect(zones.has(id),"missing "+id)
		if not zones.has(id):
			return
		var z: Dictionary = zones[id]
		var pins: Array = [marker.pos] if marker.sub_points.is_empty() else marker.sub_points
		var points: Array[Vector3] = z.capture_points
		var entries: Array[Dictionary] = z.entries
		var centre := Terrain.point(marker.pos)
		captures += points.size()
		approaches += entries.size()
		expect(points.size()==pins.size(),id+" all capture points")
		for i in points.size():
			var p := flat(points[i])
			expect(p.distance_to(Terrain.point(pins[i]))<minf(marker.radius,16.0),id+" outside flag area")
			if marker.landmark=="fountain":
				expect(p.distance_to(centre)>5.6+Builder.RADIUS,"fountain basin")
			if marker.landmark=="tractor_factory":
				var rooms := level.landmarks.roofs.filter(func(r): return r.rect.has_point(p))
				expect(rooms.size()==1 and rooms[0].rect.has_point(Terrain.point(pins[i])),"wrong factory hall")
			check_path(level,z.capture_paths[i],points[0],points[i],id+" interior")
		expect(entries.size()>=3,id+" missing approaches")
		var covered := {}
		for i in entries.size():
			var e: Dictionary = entries[i]
			var origin := flat(e.pos)
			covered[e.capture_index] = true
			expect(origin.distance_to(centre)>=marker.radius*0.78 and origin.distance_to(centre)<=marker.radius+8.0,id+" entry perimeter")
			expect(e.direction.is_normalized() and e.direction.dot(origin.direction_to(centre))>0.8,id+" facing")
			expect(e.path.size()>1 and outside(level.landmarks.roofs,origin),id+" entry already inside")
			for j in i:
				expect(e.direction.dot(entries[j].direction)<0.65,id+" repeated approach")
			check_path(level,e.path,e.pos,points[e.capture_index],id+" entry "+str(i))
		expect(covered.size()==points.size(),id+" missing capture approach")
		expect(z.neighbors.size()>=2,id+" too few links")
		for target in z.neighbors:
			if id>=target:
				continue
			links += 1
			var route: PackedVector3Array = z.routes[target]
			var back: PackedVector3Array = zones[target].routes[id].duplicate()
			back.reverse()
			expect(route==back and z.neighbors[target]==zones[target].neighbors[id],id+" return "+target)
			var distance := check_path(level,route,points[0],zones[target].capture_points[0],id+" to "+target)
			expect(distance>0 and is_equal_approx(distance,z.neighbors[target]),id+" road distance")
			if "z_lake" in [id,target]:
				var bridge: Array = data.lakes[0].bridge
				var middle := Terrain.point(bridge[0]).lerp(Terrain.point(bridge[1]),0.5)
				var near := INF
				for i in range(1,route.size()):
					near = minf(near,middle.distance_to(Geometry2D.get_closest_point_to_segment(middle,flat(route[i-1]),flat(route[i]))))
				expect(near<2.0,id+" must use island bridge")
	var pending := [data.zones[0].id]
	var reached := {}
	while pending:
		var key: String = pending.pop_back()
		if not reached.has(key):
			reached[key] = true
			pending.append_array(zones[key].neighbors.keys())
	expect(reached.size()==zones.size(),data.id+" disconnected")
	print(data.id," zones=",zones.size()," captures=",captures," entries=",approaches," links=",links)


func flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


func check_path(level: Builder, route: PackedVector3Array, start: Vector3, end: Vector3, label: String) -> float:
	expect(not route.is_empty() and route[0]==start and route[-1]==end,label+" endpoints")
	var length := 0.0
	var a := flat(start)
	for vertex in route:
		var b := flat(vertex)
		expect(level.walkable(b) and level.swim_depth(b)<0.6 and is_equal_approx(vertex.y,level.ground.height_at(b)),label+" illegal point "+str(b))
		if a==b:
			continue
		var span := a.distance_to(b)
		length += span
		expect(dry_span(level,a,b),"%s blocked %s -> %s" % [label,a,b])
		a = b
	return length


func dry_span(level: Builder, a: Vector2, b: Vector2) -> bool:
	if not level.clear_span(a,b,Rect2()):
		return false
	hull.transform = Transform3D(Basis.IDENTITY,Terrain.world(a,0.89))
	hull.motion = Terrain.world(b-a)
	if root.world_3d.direct_space_state.cast_motion(hull)[0]<1.0:
		return false
	if level.ground.lake_bounds.intersects(Rect2(a,b-a).abs().grow(0.01)):
		var count := ceili(a.distance_to(b)*4)
		for i in count:
			if level.swim_depth(a.lerp(b,float(i)/count))>=0.6:
				return false
	return true


# The same projected ground obstacles as the preview, with extra clearance
# at diagonal corners. Never construct this grid in a running game.
func bake(level: Builder, data: Dictionary) -> Dictionary:
	var bounds := level.ground.bounds.grow(-CELL)
	grid.region = Rect2i(Vector2i(bounds.position/CELL),Vector2i(bounds.size/CELL))
	grid.cell_size = Vector2.ONE*CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.jumping_enabled = true
	grid.update()
	for rect: Rect2 in level.blockers+level.ground.swim_exclusions():
		var area := rect.grow(Builder.RADIUS+0.26)
		var low := Vector2i((area.position/CELL).ceil())
		var high := Vector2i((area.end/CELL).floor())
		var solid := Rect2i(low,high-low+Vector2i.ONE).intersection(grid.region)
		if solid.has_area():
			grid.fill_solid_region(solid)
	var source := {}
	var hubs := {}
	for zone in data.zones:
		var centre := Terrain.point(zone.pos)
		var targets: Array[Vector2] = []
		for pin in ([zone.pos] if zone.sub_points.is_empty() else zone.sub_points):
			var aim := Terrain.point(pin)
			if zone.landmark=="fountain":
				aim += Vector2.RIGHT*10
			targets.append(nearest(aim))
		var id: String = zone.id
		hubs[id] = targets[0]
		var record := {"captures":[],"entries":[],"links":{}}
		source[id] = record
		for target in targets:
			record.captures.append(path(level,targets[0],target))
		var angle := road_bearing(level,centre)
		for i in 3:
			var aim := centre+Vector2.RIGHT.rotated(angle+TAU*i/3.0)*(float(zone.radius)+2)
			if APPROACHES.has(zone.landmark):
				aim = Terrain.point(APPROACHES[zone.landmark][i])
			var start := nearest(aim,level.landmarks.roofs)
			var to := 0
			for j in targets.size():
				if start.distance_to(targets[j])<start.distance_to(targets[to]):
					to = j
			record.entries.append({"to":to,"path":path(level,start,targets[to])})
		print(id," flags ",targets)
	for chain: String in CHAINS[data.id]:
		var names := chain.split(" ")
		for i in range(1,names.size()):
			var a := "z_"+names[i-1]
			var b := "z_"+names[i]
			source[a].links[b] = path(level,hubs[a],hubs[b])
	grid.clear()
	return source


func save_routes(map_id: String, source: Dictionary) -> void:
	var file := FileAccess.open(Combat.FILE % map_id,FileAccess.WRITE)
	if not file:
		expect(false,"Cannot write "+map_id)
		return
	var records := PackedStringArray()
	for id in source:
		records.append('  "%s": %s' % [id,JSON.stringify(source[id])])
	file.store_line("{\n"+",\n".join(records)+"\n}")
	file.close()


func road_bearing(level: Builder, centre: Vector2) -> float:
	var near := INF
	var angle := 0.0
	for road in level.ground.roads:
		var delta := Geometry2D.get_closest_point_to_segment(centre,road.a,road.b)-centre
		if delta.length_squared()>0.1 and delta.length_squared()<near:
			near = delta.length_squared()
			angle = delta.angle()
	return angle


func outside(rooms: Array, p: Vector2) -> bool:
	for room in rooms:
		if room.rect.has_point(p) or (room.has("wing") and room.wing.has_point(p)):
			return false
	return true


func nearest(aim: Vector2, rooms: Array = []) -> Vector2:
	var centre := Vector2i((aim/CELL).round())
	for ring in 33:
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				if maxi(absi(x),absi(y))!=ring:
					continue
				var cell := centre+Vector2i(x,y)
				var point := Vector2(cell)*CELL
				if grid.region.has_point(cell) and not grid.is_point_solid(cell) and outside(rooms,point):
					return point
	expect(false,"no space near "+str(aim))
	return aim


func path(level: Builder, a: Vector2, b: Vector2) -> Array:
	var points := [[a.x,a.y]]
	if a==b:
		return points
	var route := grid.get_point_path(Vector2i(a/CELL),Vector2i(b/CELL))
	if route.is_empty():
		expect(false,"no land route %s to %s" % [a,b])
		return points
	# Keep just the turns needed to clear a wall, slope cut or water.
	var last := 0
	while last<route.size()-1:
		var next := last+1
		while next+1<route.size() and dry_span(level,route[last],route[next+1]):
			next += 1
		points.append([route[next].x,route[next].y])
		last = next
	return points
