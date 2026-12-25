extends "res://scenery.gd"

const RADIUS := 4.0
const GATE := Vector3(-23, 0, -7)
var span := Vector2(72, 40)
var midpoint := Vector3(-14, 0, 0)
const GARRISON := [
	Vector2(0.5, -1.5), Vector2(4.7, 1.8), Vector2(-5, 2.5), Vector2(-2.3, -3.8),
	Vector2(4.4, 5.3), Vector2(6.5, -4.7), Vector2(7, 2), Vector2(7, 6.5),
	Vector2(2.5, -7), Vector2(1.7, 2.4), Vector2(8, -6), Vector2(0.3, 6),
]
var covers: Array[Vector3] = []
var region := NavigationRegion3D.new()


class Barricades extends Props:
	func _ready() -> void:
		rng.seed = 1939


func spawn(side: int, slot: int, count := 5) -> Vector3:
	if side == 1:
		return Vector3(GARRISON[slot].x, 0, GARRISON[slot].y)
	return Vector3(-45.5 - slot % 2, 0, (slot - (count - 1) * 0.5) * 1.15)


func _ready() -> void:
	rng.seed = 193909
	add_child(region)
	region.add_child(cover)
	_layout()
	for s in [-1, 1]:
		_solid(midpoint + Vector3(s * span.x / 2, 0.5, 0), Vector3(0.2, 1, span.y))
		_solid(midpoint + Vector3(0, 0.5, s * span.y / 2), Vector3(span.x, 1, 0.2))
	_bake("Village", true)
	_bake_paths()
	if DisplayServer.get_name() != "headless":
		_ground()
		_grass()
		_farms()
		_bake("Meadow", false)
		_outskirts()
		_bake("Woodland", true)


func _layout() -> void:
	# The western farm screens the approach. A footpath passes through its stockyard.
	_barn(Vector3(-23, 0, -0.45), 1.43, Color("d6b985"), Color("6e4937"))
	_gate_wall(-23, -11.6, -8)
	_gate_wall(-23, -6, -3.2)
	_gate_wall(-23, 2.45, 4.8)
	_barn(Vector3(-12, 0, 0), -0.22, Color("efd6a4"))
	_barn(Vector3(-2.5, 0, -10.5), 0.38, Color("eeddbc"), Color("5e6263"))
	_barn(Vector3(11.7, 0, -0.8), 1.12, Color("c69661"), Color("864131"))
	_barn(Vector3(6.8, 0, 11.4), -0.29, Color("e5d8ae"), Color("996944"))
	# Neighbouring farms beyond the playable boundary are visible through the scope.
	_barn(Vector3(37, 0, -10), 0.3, PAINT)
	_barn(Vector3(24, 0, 31), -0.43, PAINT)
	_barn(Vector3(-12, 0, -33), -1.3, PAINT)
	_well(Vector3(2.5, 0, -4.9))
	_fence(Vector3(-44, 0, -8.8), 6.5, 0.15)
	_fence(Vector3(-19, 0, 9.4), 4.8, -0.15)
	_fence(Vector3(-7.3, 0, -13.2), 4.5, 0.38)
	_fence(Vector3(10.5, 0, 8.5), 6.2, -0.27)
	# A short fieldwork at the well and a stone garden wall guard the two village entrances.
	var posts := Barricades.new()
	region.add_child(posts)
	_post(posts, Vector3(-3.4, 0, -3.9), 3.8, 1.25, true)
	_post(posts, Vector3(-6, 0, 2.5), 3.0, PI/2, false)
	_post(posts, Vector3(3.4, 0, 5.5), 3.2, 1.81, true)
	_post(posts, Vector3(-9.8, 0, 7.1), 4.5, -0.28, false)
	_post(posts, Vector3(-17.9, 0, -5), 3.7, 1.23, false)
	for corner in [Vector3(-26.3, 0, 1), Vector3(-16, 0, 0), Vector3(-8, 0, 0), Vector3(8, 0, -2)]:
		covers.append(corner)
	for grove in [Vector2(-41,-10), Vector2(-36,-9), Vector2(-38,-14), Vector2(-29,11),
			Vector2(-19,-13), Vector2(-14,-11), Vector2(-11,-15), Vector2(-10,9),
			Vector2(-3,12), Vector2(6,-10), Vector2(14,9), Vector2(18,-6)]:
		var tree := Vector3(grove.x, 0, grove.y)
		_tree(tree, _r(3.7, 5.8))
		_solid(tree + Vector3.UP * 1.2, Vector3(0.34, 2.4, 0.34))
	_flag(Vector3(0.25, 0, -4.6), 3.6)


func _flag(flag: Vector3, height: float) -> void:
	_box(flag + Vector3.UP * (height / 2), Vector3(0.09, height, 0.09), BARK)
	for i in 3:
		for j in 2:
			var p := flag + Vector3(0.23 + i * 0.46, height - 0.27 - j * 0.4 - i * 0.06, 0.05 * (i % 2))
			_box(p, Vector3(0.47, 0.4, 0.06), Color("fbf5df") if j == 0 else Color("c52e46"), Basis(Vector3.BACK, -0.13))


func _post(posts: Barricades, p: Vector3, width: float, yaw: float, bags: bool) -> void:
	posts._parapet(p, width, bags)
	posts.get_child(-1).rotation.y = yaw
	var rot := Basis(Vector3.UP, yaw)
	for side in [-1, 1]:
		covers.append(p + rot.z * side)
	if bags:
		for i in 10:
			var earth := p + rot * Vector3(width * (i / 9.0 - 0.5), 0.03, -0.42)
			_crown(earth, _r(0.48, 0.68), _r(0.25, 0.5), 0.2, _shade(Color("845735"), _r(0.78, 1.14)))
		for i in 12:
			var board := p + rot * Vector3(width * ((i + 0.5) / 12.0 - 0.5), 0.015, 1.03)
			_box(board, Vector3(width / 13, 0.025, _r(1.0, 1.25)), _shade(TIMBER, _r(0.85,1.25)), rot)


func _road(x: float) -> float:
	# Bend south of the farm, pass the end of the garden wall, then skirt the east house.
	return 2.0 + 5.0 * smoothstep(-44, -23, x) - 2.5 * smoothstep(-23, -12, x) \
			- 5.5 * smoothstep(-11, -5, x) + 5.8 * smoothstep(-5, 12, x) - 3.5 * smoothstep(14, 28, x)


func _soil(x: float, z: float) -> Color:
	var lane := absf(z - _road(x))
	var trail := absf(z + 7.5 + sin(x * 0.27) - 6.5 * smoothstep(-17, -5, x)) + maxf(0, x + 5)
	var fork := absf(x - 0.16 * z - 1.6 * sin(z * 0.26))
	var dist := minf(lane, minf(trail * 1.65, fork * 1.25))
	dist = minf(dist, Vector2(x,z).length() - 2.75)
	var turf := Color("647946").lerp(Color("afb064"), 0.5 + 0.28 * cos(x * 0.45 - 0.36 * z) + _r(-0.2, 0.2))
	var mud := Color("aa8055").lerp(Color("d7bb89"), _r(0.25, 0.95))
	return mud.lerp(turf, smoothstep(1.05, 2.65, dist + _r(-0.4, 0.4)))


func _farms() -> void:
	for i in 36:
		var rot := Basis(Vector3.UP, TAU * i / 36)
		_box(rot.z * RADIUS + Vector3.UP * 0.025, Vector3(0.48, 0.008, 0.09), Color("ffe9a6"), rot)
	for i in range(-140, 86):
		var x := i * 0.5
		var delta := _road(x + 0.25) - _road(x - 0.25)
		var rot := Basis(Vector3.UP, atan2(-delta, 0.5))
		for rut in [-0.8, 0.8]:
			var mark: Vector3 = Vector3(x, 0.012, _road(x)) + rot.z * rut
			_box(mark, Vector3(Vector2(0.5, delta).length(), 0.01, _r(0.08, 0.17)), _shade(Color("977750"), _r(0.95, 1.3)), rot)
	_stubble(Vector3(-40, 0, 14), 26, 10.5, -0.23)
	_stubble(Vector3(-29, 0, -15), 17, 7.4, 0.16)
	_stubble(Vector3(-11, 0, 16), 12, 7.7, -0.29)


func _outskirts() -> void:
	for patch in [Vector2(-38,-6), Vector2(-32,9), Vector2(-23,-10), Vector2(-21,4), Vector2(-15,8),
			Vector2(-5,-9), Vector2(-3,10), Vector2(10,-4), Vector2(15,8), Vector2(16,-12)]:
		for i in 17:
			var p := Vector3(patch.x + _r(-1.7,1.7), _r(0.2,0.5), patch.y + _r(-0.7,0.7))
			_crown(p, _r(0.4,0.95), _r(0.3,0.7), p.y, LEAVES[i%4])
	for i in 570:
		var p := midpoint + Vector3(_r(-54,54),0,_r(-34,34))
		if absf(p.z) > 21 or absf(p.x - midpoint.x) > 37:
			if _soil(p.x, p.z).r < 0.62:
				_tree(p, _r(2.3,6.8))


func _gate_wall(x: float, a: float, b: float) -> void:
	var start := minf(a, b)
	var end := maxf(a, b)
	var p := Vector3(x, 1.05, (start + end) / 2)
	_solid(p, Vector3(0.36, 2.1, end - start))
	var count := roundi((end - start) / 0.24)
	var stride := (end - start) / count
	for i in count:
		var mid := Vector3(x, 1.05, start + (i + 0.5) * stride)
		_box(mid, Vector3(0.22, _r(2.05, 2.15), stride), _shade(TIMBER, _r(0.85, 1.24)))
	for height in [-0.72, 0.72]:
		_box(p + Vector3.UP * height, Vector3(0.35, 0.14, end - start), BARK)
	for z in [start + 0.14, end - 0.14]:
		_box(Vector3(x, 1.12, z), Vector3(0.37, 2.24, 0.28), Color("976c42"))
		_box(Vector3(x, 2.23, z), Vector3(0.38, 0.12, 0.29), PAINT)


func _bake_paths() -> void:
	# Parse collision boxes only. The walkable plane is invisible to walking and shots.
	var ground := StaticBody3D.new()
	ground.collision_layer = 8
	region.add_child(ground)
	_solid(midpoint + Vector3(0, -0.26, 0), Vector3(span.x, 0.5, span.y), Basis.IDENTITY, ground)
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_max_climb = 0.25
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.75
	mesh.filter_baking_aabb = AABB(midpoint + Vector3(-span.x / 2, -0.5, -span.y / 2), Vector3(span.x, 2.5, span.y))
	region.navigation_mesh = mesh
	region.bake_navigation_mesh(false)
