extends "res://scenery.gd"

const RADIUS := 4.0
const GATE := Vector3(-23, 0, -7)
const MILL := Vector3(-6.5, 0, 22.3)
const DECK := 1.35
const GARRISON := [
	Vector2(-0.5, -13.5), Vector2(0.5, -1.5), Vector2(-5, 2.5), Vector2(-1.4, -5.7),
	Vector2(-1.3, 5.5), Vector2(6.5, -4.7), Vector2(7, 2), Vector2(7, 6.5),
	Vector2(2.5, -7), Vector2(1.7, 2.4), Vector2(8, -6), Vector2(0.3, 6),
]
var span := Vector2(96, 72)
var midpoint := Vector3.ZERO
var approach := "west"
var lookout_pos := Vector3.ZERO
var patrol_points: Array[Vector3] = []
var covers: Array[Vector3] = []
var region := NavigationRegion3D.new()


class Barricades extends Props:
	func _ready() -> void:
		rng.seed = 1939


func attack_axis(slot := 0) -> Vector3:
	if approach == "north" or (approach == "split" and slot % 2 == 1):
		return Vector3.FORWARD
	return Vector3.BACK if approach == "south" else Vector3.LEFT


func spawn(side: int, slot: int, count := 5) -> Vector3:
	if side == 1:
		return Vector3(GARRISON[slot].x, 0, GARRISON[slot].y)
	var axis := attack_axis(slot)
	if approach == "split":
		count = ceili((count - slot % 2) * 0.5)
		slot = floori(slot * 0.5)
	# Form a second rank behind the farm instead of stretching into open sightlines.
	var rank := floori(slot / 6.0)
	var depth := (45.5 if axis == Vector3.LEFT else 33.5) + rank * 1.25
	var width := mini(6, count - 6 * rank)
	var lateral := (slot % 6 - (width - 1) * 0.5) * 1.07
	return axis * depth + Vector3.UP.cross(axis) * (lateral + (3.65 if axis == Vector3.BACK else 0.0))


# The shallow timber steps change actor height, not the ground-plane steering mesh.
func elevation(p: Vector3) -> float:
	if lookout_pos == Vector3.ZERO:
		return 0.0
	var d := (p - lookout_pos).abs()
	return DECK * clampf((3.5 - maxf(d.x, d.z)) * 0.5, 0, 1)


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
	lookout_pos = spawn(1, 0)
	patrol_points = [Vector3(-8, 0, -6), Vector3(-8, 0, 4), Vector3(1, 0, 10),
		Vector3(7, 0, 5), Vector3(6, 0, -8), Vector3(-5, 0, -15)]
	# The western farm screens the approach. A footpath passes through its stockyard.
	_barn(Vector3(-23, 0, -0.45), 1.43, Color("d6b985"), Color("6e4937"))
	_gate_wall(-23, -11.6, -8)
	_gate_wall(-23, -6, -3.2)
	_gate_wall(-23, 2.45, 4.8)
	_barn(Vector3(-12, 0, 0), -0.22, Color("efd6a4"))
	_barn(Vector3(-16, 0, -8.7), 0.21, Color("eeddbc"), Color("5e6263"))
	_barn(Vector3(11.7, 0, -0.8), 1.12, Color("c69661"), Color("864131"))
	_barn(Vector3(6.8, 0, 11.4), -0.29, Color("e5d8ae"), Color("996944"))
	_barn(Vector3(-1, 0, -22), -0.12, PAINT, Color("ac8244"))
	_barn(Vector3(2, 0, 21.6), 0.24, Color("efdbb1"), Color("85532f"))
	_barn(Vector3(25.5, 0, -5.2), 0.3, PAINT)
	_well(Vector3(2.5, 0, -4.9))
	_church()
	_windmill()
	_cross(Vector3(-6, 0, -9), 2.6)
	_fence(Vector3(-44, 0, -8.8), 6.5, 0.15)
	_fence(Vector3(-19, 0, 9.4), 4.8, -0.15)
	_fence(Vector3(10.5, 0, 8.5), 6.2, -0.27)
	_fence(Vector3(11, 0, -17), 7.8, -0.32)
	_fence(Vector3(-16, 0, 20.8), 7.5, 0.12)
	_fence(Vector3(28, 0, 15), 8.5, 0.42)
	# Short fieldworks guard the crossroads and garden entrances.
	var posts := Barricades.new()
	region.add_child(posts)
	_post(posts, Vector3(-3.4, 0, -3.9), 3.8, 1.25, true)
	_post(posts, Vector3(-6, 0, 2.5), 3.0, PI/2, false)
	_post(posts, Vector3(-1.4, 0, -6.7), 3.2, -0.15, true)
	_post(posts, Vector3(-1.3, 0, 6.5), 3.6, PI - 0.21, true)
	_post(posts, Vector3(4.9, 0, 6.5), 3.7, 0.35, false)
	_post(posts, Vector3(-9.8, 0, 7.1), 4.5, -0.28, false)
	_post(posts, Vector3(-11.5, 0, -6), 3.7, 0.28, false)
	for corner in [Vector3(-26.3, 0, 1), Vector3(-16, 0, 0), Vector3(-8, 0, 0), Vector3(8, 0, -2)]:
		covers.append(corner)
	for grove in [Vector2(-41,-10), Vector2(-36,-9), Vector2(-38,-14), Vector2(-29,11),
			Vector2(-19,-13), Vector2(-14,-11), Vector2(-11,-15), Vector2(-10,9),
			Vector2(-3,12), Vector2(14,9), Vector2(18,-6), Vector2(24,-9), Vector2(26,-11),
			Vector2(28,7),Vector2(37,21),Vector2(34,24),Vector2(-28,25),Vector2(-24,26),
			Vector2(-32,-25),Vector2(-34,-28),Vector2(24,-25),Vector2(22,-23)]:
		var tree := Vector3(grove.x, 0, grove.y)
		_tree(tree, _r(3.7, 5.8))
		_solid(tree + Vector3.UP * 1.2, Vector3(0.34, 2.4, 0.34))
	for birch in [Vector2(-11,-29), Vector2(-10,-27), Vector2(6,-26), Vector2(12,-22),
			Vector2(-11,-19), Vector2(13,-8), Vector2(19,14), Vector2(-21,14), Vector2(-40,23)]:
		for i in 3:
			_birch(Vector3(birch.x + i * 1.4, 0, birch.y + _r(-1.35, 1.35)))
	for stack in [Vector2(-32,11), Vector2(-15,17), Vector2(13,20), Vector2(-10,27),
			Vector2(18,23), Vector2(26,25), Vector2(-31,-16), Vector2(19,-18)]:
		_hay(Vector3(stack.x, 0, stack.y))
	_flag(Vector3(0.25, 0, -4.6), 3.6)


func _cross(p: Vector3, height: float) -> void:
	_box(p + Vector3.UP * height * 0.5, Vector3(0.18, height, 0.18), BARK)
	_box(p + Vector3.UP * height * 0.73, Vector3(height * 0.55, 0.16, 0.16), BARK)
	_box(p + Vector3.UP * height * 0.73, Vector3(0.12, 0.12, 0.21), Color("deb156"))


func _church() -> void:
	# Timber nave, belfry and a stepped viewing platform on the west side.
	var p := Vector3(8, 0, -14)
	var slate := Color("4f5b63")
	for i in 10:
		var side := 6.8 - i * 0.4
		_box(lookout_pos + Vector3.UP * (i + 0.5) * DECK / 10, Vector3(side, DECK / 10, side),
				_shade(Color("84694d"), _r(0.9, 1.08)))
	for i in 10:
		_box(lookout_pos + Vector3((i - 4.5) * 0.32, DECK, 0), Vector3(0.3, 0.04, 3.2), Color("aa8c67"))
	for side: float in [-1, 1]:
		for end: float in [-1, 1]:
			_box(lookout_pos + Vector3(1.54 * side, DECK + 0.4, 1.54 * end), Vector3(0.18, 0.94, 0.18), BARK)
		_box(lookout_pos + Vector3(1.54 * side, DECK + 0.7, 0), Vector3(0.12, 0.11, 3.1), TIMBER)
	_solid(p + Vector3.UP * 2.2, Vector3(6.6, 4.4, 4.8))
	for i in 14:
		_box(p + Vector3.UP * (i + 0.5) * 0.3, Vector3(6.6, 0.31, 4.8), _shade(TIMBER, _r(0.89, 1.16)))
	for s: float in [-1, 1]:
		for i in 3:
			var w := p + Vector3(1.8 * i - 1.5, 2.35, 2.42 * s)
			_box(w, Vector3(1.03, 2.05, 0.14), PAINT)
			_box(w, Vector3(0.78, 1.8, 0.17), Color("384049"))
			_box(w, Vector3(0.075, 1.8, 0.2), PAINT)
			_box(w + Vector3.UP * 0.36, Vector3(0.8, 0.085, 0.2), PAINT)
		var end := p + Vector3.RIGHT * (3.3 * s)
		_tri(end + Vector3(0,4.2,-2.4*s), end + Vector3(0,4.2,2.4*s), end + Vector3.UP * 7.2, BARK)
		var slope := Basis(Vector3.RIGHT, s * 0.89)
		var centre := p + Vector3(0, 5.57, s * 1.36)
		_box(centre, Vector3(7.2, 0.21, 4.4), slate, slope)
		for i in 11:
			_box(centre + slope.y * 0.12 + Vector3.RIGHT * (i - 5) * 0.69, Vector3(0.05,0.07,4.4), slate.lightened(0.15), slope)
	var tower := p + Vector3(-3.5, 0, 0.5)
	_solid(tower + Vector3.UP * 4, Vector3(2.8, 8, 2.8))
	_box(tower + Vector3.UP * 3.1, Vector3(2.8, 6.2, 2.8), Color("9d6844"))
	for side: float in [-1, 1]:
		for face_dir: float in [-1, 1]:
			_box(tower + Vector3(1.29 * side, 4.1, 1.29 * face_dir), Vector3(0.23, 8.2, 0.23), BARK)
	for h in [6.2, 8.0]:
		_box(tower + Vector3.UP * h, Vector3(3.25, 0.28, 3.25), slate)
	_box(tower + Vector3(0,1.2,1.42), Vector3(1.3,2.4,0.15), BARK)
	_box(tower + Vector3(0,1.2,1.51), Vector3(0.07,2.4,0.06), TIMBER)
	_box(tower + Vector3(0, 7.35, 1.1), Vector3(0.87, 1.25, 0.82), Color("e69d38"))
	_box(tower + Vector3(0, 6.76, 1.1), Vector3(1.32, 0.25, 1.07), Color("ffcf66"))
	_box(tower + Vector3(0, 6.56, 1.1), Vector3(0.3, 0.24, 0.38), Color("c88f45"))
	for i in 4:
		var rot := Basis(Vector3.UP, i * PI / 2)
		var edge := tower + Vector3.UP * 8.1 + rot.z * 1.64
		_tri(edge + rot.x * 1.64, edge - rot.x * 1.64, tower + Vector3.UP * 11.4, slate)
	_cross(tower + Vector3.UP * 11.3, 1.7)


func _windmill() -> void:
	var p := MILL
	_solid(p + Vector3.UP * 3.1, Vector3(4.2, 6.2, 3.6))
	_box(p + Vector3.UP, Vector3(1.3, 2, 1.3), BARK)
	for side: float in [-1,1]:
		for face_dir: float in [-1,1]:
			_box(p + Vector3(1.12*side, 0.92, 1.42*face_dir), Vector3(0.4, 2.7, 0.4), BARK, Basis(Vector3.BACK, side * 0.84))
		_box(p + Vector3(1.18*side, 6.99, 0), Vector3(2.9,0.2,4.15), Color("593c33"), Basis(Vector3.BACK, -side * 0.6))
		_tri(p + Vector3(2.1*side,6.3,1.8*side), p + Vector3(-2.1*side,6.3,1.8*side), p + Vector3(0,7.8,1.8*side), TIMBER)
	for i in 15:
		_box(p + Vector3((i - 7) * 0.28, 4, 0), Vector3(0.29, 4.6, 3.6), _shade(Color("986842"),_r(0.8,1.22)))
	for h in [1.85, 4.2, 6.15]:
		_box(p + Vector3.UP * h, Vector3(4.38,0.16,3.78), BARK)
	_box(p + Vector3(0,5.45,2.12), Vector3(0.49,0.49,1.1), BARK)


func _birch(p: Vector3) -> void:
	var h := _r(3.9, 5.8)
	_solid(p + Vector3.UP * 1.6, Vector3(0.27, 3.2, 0.27))
	_box(p + Vector3.UP * h * 0.36, Vector3(0.26,h * 0.72,0.26), Color("fff3d8"))
	for i in 7:
		_box(p + Vector3.UP * h * (i + 0.4) * 0.09, Vector3(0.28,_r(0.04,0.14),0.28), Color("434040"), Basis(Vector3.BACK, _r(-0.2,0.2)))
	for i in 3:
		_crown(p + Vector3(_r(-0.55,0.55),h * (0.58 + i * 0.13),_r(-0.45,0.45)), 1.04, 1.35, 0.79,
				_shade(Color("b0b548"), _r(0.78, 1.21)))


func _hay(p: Vector3) -> void:
	var rail := StaticBody3D.new()
	cover.add_child(rail)
	rail.add_to_group("vault_fence")
	var rot := Basis(Vector3.UP, _r(-0.33, 0.33))
	rail.transform = Transform3D(rot, p)
	_solid(Vector3.UP * 0.55, Vector3(2.3, 1.1, 0.95), Basis.IDENTITY, rail)
	for i in 4:
		_box(p + Vector3.UP * (i + 0.5) * 0.28, Vector3(2.3 - 0.09 * i,0.28,0.96 - 0.04 * i), _shade(Color("e1ad43"), _r(0.88,1.13)), rot)
	for s in [-0.62,0.62]:
		_box(p + rot.x * s + Vector3.UP * 0.56, Vector3(0.06,1.15,0.97), Color("916437"), rot)
	for side in [-1,1]:
		covers.append(p + rot.z * side * 1.3)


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
	var fork := absf(x + 8 * smoothstep(4, 19, -z) - 9.6 * smoothstep(8, 23, z) - 1.6 * sin(z * 0.26))
	var dist := minf(lane, minf(trail * 1.65, fork * 1.25))
	dist = minf(dist, Vector2(x,z).length() - 2.75)
	var turf := Color("647946").lerp(Color("afb064"), 0.5 + 0.28 * cos(x * 0.45 - 0.36 * z) + _r(-0.2, 0.2))
	var mud := Color("aa8055").lerp(Color("d7bb89"), _r(0.25, 0.95))
	return mud.lerp(turf, smoothstep(1.05, 2.65, dist + _r(-0.4, 0.4)))


func _farms() -> void:
	for i in 36:
		var rot := Basis(Vector3.UP, TAU * i / 36)
		_box(rot.z * RADIUS + Vector3.UP * 0.025, Vector3(0.48, 0.008, 0.09), Color("ffe9a6"), rot)
	for i in range(-140, 140):
		var x := i * 0.5
		var delta := _road(x + 0.25) - _road(x - 0.25)
		var rot := Basis(Vector3.UP, atan2(-delta, 0.5))
		for rut in [-0.8, 0.8]:
			var mark: Vector3 = Vector3(x, 0.012, _road(x)) + rot.z * rut
			_box(mark, Vector3(Vector2(0.5, delta).length(), 0.01, _r(0.08, 0.17)), _shade(Color("977750"), _r(0.95, 1.3)), rot)
	_stubble(Vector3(-40, 0, 14), 26, 10.5, -0.23)
	_stubble(Vector3(-29, 0, -15), 17, 7.4, 0.16)
	_stubble(Vector3(-14, 0, 23), 15, 10, 0.15)
	_stubble(Vector3(-33, 0, 29), 29, 10, -0.17)
	_stubble(Vector3(22, 0, 24), 32, 14, 0.11)
	_stubble(Vector3(29, 0, -18), 27, 12, -0.43)
	_stubble(Vector3(12, 0, -30), 15, 7, 0.08)


func _outskirts() -> void:
	# A single mesh and pivot for all four sails, clear of the ground.
	for i in 4:
		var rot := Basis(Vector3.BACK, i * PI / 2)
		_box(rot.y * 2.43, Vector3(0.21,4.86,0.19), BARK, rot)
		for j in 11:
			var panel := rot.y * (1.8 + 0.29 * j) + rot.x * 0.48
			_box(panel, Vector3(0.91,0.26,0.08), _shade(PAINT, _r(0.86,1.15)), rot)
		_box(rot.y * 3.25 + rot.x * 0.92, Vector3(0.1,3.22,0.13), BARK, rot)
	_box(Vector3.ZERO, Vector3(0.7,0.7,0.46), TIMBER)
	_bake("Sails", true)
	var sails := get_node("Sails") as MeshInstance3D
	sails.position = MILL + Vector3(0,5.45,2.6)
	sails.rotation.z = PI * 0.24
	create_tween().set_loops().tween_property(sails, "rotation:z", TAU, 34.0).as_relative()
	for patch in [Vector2(-38,-6), Vector2(-32,9), Vector2(-23,-10), Vector2(-21,4), Vector2(-15,8),
			Vector2(-5,-9), Vector2(-3,10), Vector2(10,-4), Vector2(15,8), Vector2(16,-12),
			Vector2(-14,-23),Vector2(-40,-15),Vector2(27,12),Vector2(27,-9),Vector2(36,-5),Vector2(22,15)]:
		for i in 17:
			var p := Vector3(patch.x + _r(-1.7,1.7), _r(0.2,0.5), patch.y + _r(-0.7,0.7))
			_crown(p, _r(0.4,0.95), _r(0.3,0.7), p.y, LEAVES[i%4])
	for i in 1120:
		var p := Vector3(_r(-70,70),0,_r(-52,52))
		if absf(p.z) > 37 or absf(p.x) > 49:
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
