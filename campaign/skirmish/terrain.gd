extends RefCounted

const Builder := preload("res://campaign/map_builder.gd")
const Fighter := preload("res://ai/fighter.gd")
const LAND := Rect2(-55,-80,277,215)
const CELL := 0.5
const SCENERY := 1 << 23

var level: Builder
var covers: Array[Vector3] = []
var _grid := AStarGrid2D.new()
var _paths := {}
var _near := {}
var _walls := {}
var _ray := PhysicsRayQueryParameters3D.new()


func setup(map: Builder, host: Node3D) -> void:
	level = map
	_ray.collision_mask = SCENERY
	_ray.hit_from_inside = true
	_prepare(host)


func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


func floor_at(p: Vector3) -> Vector3:
	p.y = level.ground.height_at(_xz(p))
	return p


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x,level.ground.height_at(p),p.y)


func valid(p: Vector3) -> bool:
	return _walkable(_xz(p))


func _walkable(p: Vector2) -> bool:
	if not LAND.has_point(p):
		return false
	for r: Rect2 in _walls.get(Vector2i((p/4).floor()),[]):
		if p.distance_squared_to(p.clamp(r.position,r.end)) < Builder.RADIUS*Builder.RADIUS:
			return false
	return true


func nearest(p: Vector3) -> Vector3:
	var area := LAND.grow(-0.05)
	var q := _xz(p).clamp(area.position,area.end)
	if _walkable(q):
		return _ground(q)
	return _ground(Vector2(_free_cell(q,false))*CELL)


# Connect a precise world position (e.g. the step beside a tripod) to the
# walking grid without snapping through the sandbags on the opposite side.
func _free_cell(p: Vector2, visible := true) -> Vector2i:
	var centre := Vector2i((p/CELL).round())
	for radius in (6 if visible else 80):
		for x in range(-radius,radius+1):
			var step := 1 if absi(x)==radius else 2*radius
			for z in range(-radius,radius+1,step):
				var c := centre+Vector2i(x,z)
				if _grid.is_in_boundsv(c) and not _grid.is_point_solid(c):
					if not visible or level.clear_span(p,Vector2(c)*CELL,Rect2()):
						return c
	return _grid.region.end


func clear(a: Vector3,b: Vector3) -> bool:
	return clip(a,b)==b


func clip(a: Vector3,b: Vector3) -> Vector3:
	if a.is_equal_approx(b):
		return b
	_ray.from = a
	_ray.to = b
	return level.get_world_3d().direct_space_state.intersect_ray(_ray).get("position",b)


func braced(u: Fighter) -> bool:
	var p := _xz(u.position)
	for r: Rect2 in _near.get(Vector2i((p/4).floor()),[]):
		if p.distance_squared_to(p.clamp(r.position,r.end)) < 1:
			return true
	return false


func steer(u: Fighter, direction: Vector3, speed: float, dt: float) -> void:
	var p := _xz(u.position)
	var distance := _xz(direction).limit_length()*speed*dt
	var parts := maxi(1,ceili(distance.length()/0.18))
	var step := distance/parts
	var q := p
	for i in parts:
		if _walkable(q+step):
			q += step
		elif _walkable(q+Vector2(step.x,0)) and step.x!=0:
			q.x += step.x
		elif _walkable(q+Vector2(0,step.y)):
			q.y += step.y
	u.position = _ground(q)
	u.velocity = Vector3(q.x-p.x,0,q.y-p.y)/dt


func move(u: Fighter, goal: Vector3, speed: float, dt: float) -> void:
	var p := _xz(u.position)
	var destination := _xz(goal)
	if speed<=0 or not goal.is_finite() or p.distance_squared_to(destination)<0.001:
		u.velocity = Vector3.ZERO
		return
	var route: Dictionary = _paths.get(u.id,{})
	# Small changes to a distant formation slot do not invalidate the
	# approach. Once close, follow the precise assignment again.
	var tolerance := clampf(p.distance_squared_to(destination)*0.0025,0.04,4.0)
	if not route or destination.distance_squared_to(route.goal)>tolerance or p.distance_squared_to(route.last)>0.49:
		route = {"goal":destination,"path":_route(p,_xz(nearest(goal))),"next":0,"last":p}
		_paths[u.id] = route
	var path: PackedVector2Array = route.path
	while route.next<path.size() and p.distance_squared_to(path[route.next])<0.0004:
		route.next += 1
	if route.next>=path.size():
		u.velocity = Vector3.ZERO
		return
	var to: Vector2 = path[route.next]-p
	steer(u,Vector3(to.x,0,to.y).normalized(),minf(speed,to.length()/dt),dt)
	route.last = _xz(u.position)


# Only the next shared squad leg is searched. The city and bridge occupy
# less than 19% of the campaign map. Cache until a new destination arrives.
func _route(p: Vector2, goal: Vector2) -> PackedVector2Array:
	if level.clear_span(p,goal,Rect2()):
		return PackedVector2Array([goal])
	var a := _free_cell(p)
	var b := _free_cell(goal)
	var result := PackedVector2Array()
	if not _grid.is_in_boundsv(a):
		return result
	# Start at the destination so a tiny pocket behind a tripod is cheap
	# to reject. Approach its reachable edge when the seat itself is cut off.
	var points := PackedVector2Array()
	if _grid.is_in_boundsv(b):
		points = _grid.get_point_path(b,a)
	if points.is_empty():
		for distance: float in [1.5,3.0,6.0]:
			var edge := _free_cell(goal.move_toward(p,distance),false)
			if edge==b or not _grid.is_in_boundsv(edge):
				continue
			points = _grid.get_point_path(edge,a)
			if not points.is_empty():
				goal = points[0]
				break
	if points.is_empty():
		return result
	# Keep corners only. A long straight crossing needs one order.
	result.append(points[-1])
	for i in range(points.size()-2,0,-1):
		if points[i-1]-points[i]!=points[i]-points[i+1]:
			result.append(points[i])
	if result[-1]!=points[0]:
		result.append(points[0])
	# Avoid a half-step back to the grid when an order changes mid-stride.
	if result.size()>1 and level.clear_span(p,result[1],Rect2()):
		result.remove_at(0)
	if result[-1]!=goal:
		if result.size()>1 and level.clear_span(result[-2],goal,Rect2()):
			result[-1] = goal
		else:
			result.append(goal)
	return result


func _prepare(host: Node3D) -> void:
	# Use the rendered 4 m / 0.5 m triangulation. The campaign's tall
	# footprint proxies are deliberately excluded from shot and eye rays.
	var body := StaticBody3D.new()
	body.name = "SightAndFire"
	body.collision_layer = SCENERY
	body.collision_mask = 0
	var terrain := level.ground.land_mesh.create_trimesh_shape()
	terrain.backface_collision = true
	body.shape_owner_add_shape(body.create_shape_owner(body),terrain)
	host.add_child(body)
	body = StaticBody3D.new()
	body.name = "Cover"
	body.collision_layer = SCENERY
	body.collision_mask = 0
	_grid.region = Rect2i(Vector2i(LAND.position/CELL)+Vector2i.ONE,Vector2i(LAND.size/CELL)-Vector2i.ONE)
	_grid.cell_size = Vector2.ONE*CELL
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	for deck in level.ground.decks:
		if LAND.intersects(deck):
			_box(body,deck,level.ground.DECK_LEVEL)
	var water := {}
	for river in level.ground.deep_water:
		water[river] = true
	var spots := {}
	for r in level.blockers:
		if not LAND.grow(1).intersects(r):
			continue
		_index(r,_walls)
		var bounds := r.grow(Builder.RADIUS + 0.02)
		var first := Vector2i((bounds.position/CELL).ceil())
		var last := Vector2i((bounds.end/CELL).floor())
		var area := Rect2i(first,last-first+Vector2i.ONE).intersection(_grid.region)
		if area.has_area():
			_grid.fill_solid_region(area)
		# Water stops infantry but has no volume above the surface.
		if water.has(r):
			continue
		var p := r.get_center()
		var low := level._vaults.has(r)
		var h := level.ground.height_at(p)
		if level.forts.lips.has(r):
			var lip: Dictionary = level.forts.lips[r]
			_box(body,r,level.ground.grade_at(p)+lip.cap)
			_index(r,_near)
			var slot: Vector2 = p-lip.normal*0.82
			spots[Vector2i((slot/2.5).floor())] = slot
		elif low:
			# The bridge parapet sits on the stone deck, not on the riverbed.
			var top := level.ground.DECK_LEVEL+0.87 if r in level.ground.bridge_rails else h+0.97
			_box(body,r,top)
			_index(r,_near)
			var across := Vector2.RIGHT if r.size.y>r.size.x else Vector2.DOWN
			var count := ceili(r.size.dot(across.orthogonal().abs())/3.0)
			for i in count:
				var offset := (float(i+0.5)/count-0.5)*r.size*across.orthogonal()
				for side: float in [-1,1]:
					var slot := p+offset+across*(r.size.dot(across)*0.5+0.68)*side
					spots[Vector2i((slot/2.5).floor())] = slot
		else:
			# Keep tripod legs and mortar plates below the barrel.
			var high := 4.5
			for gun in level.emplacements:
				if gun.kind in ["mg_nest","mortar_pit"] and _xz(gun.pos).distance_to(p)<1.47:
					high = 1.02 if gun.kind=="mg_nest" else 0.26
					break
			_box(body,r,h+high)
	for slot: Vector2 in spots.values():
		if _walkable(slot):
			covers.append(_ground(slot))
	host.add_child(body)


func _index(r: Rect2, cells: Dictionary) -> void:
	var first := Vector2i(((r.position-Vector2.ONE)/4).floor())
	var last := Vector2i(((r.end+Vector2.ONE)/4).floor())
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			cells.get_or_add(Vector2i(x,z),[]).append(r)


func _box(body: StaticBody3D, r: Rect2, top: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(r.size.x,top+2.0,r.size.y)
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner,Transform3D(Basis.IDENTITY,Vector3(r.get_center().x,top*0.5-1,r.get_center().y)))
	body.shape_owner_add_shape(owner,shape)
