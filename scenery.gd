extends Node3D

## The field and steel range share this baked landscape and its static cover.
const Props := preload("res://range_props.gd")
const BRUSH := Vector3(2.8, 0, -32)
const BARN_SIZE := Vector3(5.9,2.42,3.94)
var houses := PackedVector4Array()

const PADS := [
	Vector2(-8.8, -5.5), Vector2(-3.4, -6.5), Vector2(0, -3.6),
	Vector2(5.3, -7), Vector2(8.5, -1.1), Vector2(-5.6, -3.9),
	Vector2(5, -2), Vector2(0, 1.3),
]
const PAINT := Color("e9d9ac")
const TIMBER := Color("795236")
const BARK := Color("674639")
const NEEDLES := [Color("395d42"), Color("456f4a"), Color("4b7951"), Color("557748")]
const LEAVES := [Color("779039"), Color("93a548"), Color("a6ae56"), Color("6b883b")]
const GRASS := [Color("a7ac5a"), Color("777f37"), Color("96a34d"), Color("c3b768")]

var rng := RandomNumberGenerator.new()
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var tints := PackedColorArray()
var cover := StaticBody3D.new()


func _ready() -> void:
	rng.seed = 193909
	add_child(cover)
	_ground()
	_tracks()
	_grass()
	_bake("Meadow", false)
	_fences()
	_range_dressing()
	_homesteads()
	_fields()
	_bake("RangeFenceAndHouses", true)
	_woodland()
	# A short practice rail within sight of the starting sandbags.
	_fence(Vector3(7,0,6), 4.0, PI * 0.5)
	# Tall grass conceals at range without becoming a solid bullet blocker.
	for i in 215:
		var radial := Vector3.RIGHT.rotated(Vector3.UP, _r(0, TAU))
		var radius := sqrt(_r(0.0, 1.0))
		var p := BRUSH + radial * Vector3(1.85,0,1.45) * radius
		for j in 3:
			var height := _r(0.55,1.05) * (1.0 - 0.55 * smoothstep(0.68,1.0,radius))
			var tip := p + Vector3(_r(-0.35,0.35),height,_r(-0.36,0.12))
			var base := Vector3(_r(0.03,0.09),0,_r(-0.09,0.09))
			_tri(p-base,tip,p+base,_shade(GRASS[(i+j) % 4], _r(0.77,1.15)))
	_bake("Woodland", true)


func _solid(p: Vector3, size: Vector3, rot := Basis.IDENTITY, parent: StaticBody3D = null) -> void:
	var body := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	body.shape = shape
	body.transform = Transform3D(rot, p)
	(parent if parent else cover).add_child(body)


func _bake(label: String, shadows: bool) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = material
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	verts = PackedVector3Array()
	norms = PackedVector3Array()
	tints = PackedColorArray()


func _r(low: float, high: float) -> float:
	return rng.randf_range(low, high)


func _shade(col: Color, f: float) -> Color:
	return Color(col.r * f, col.g * f, col.b * f)


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	verts.append(a)
	verts.append(b)
	verts.append(c)
	for i in 3:
		norms.append(n)
		tints.append(col)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(a, b, c, col)
	_tri(a, c, d, col)


func _box(p: Vector3, size: Vector3, col: Color, rot := Basis.IDENTITY) -> void:
	var a := rot.x * size.x * 0.5
	var b := rot.y * size.y * 0.5
	var c := rot.z * size.z * 0.5
	for s in [-1.0, 1.0]:
		var x: Vector3 = a * s
		var y: Vector3 = b * s
		var z: Vector3 = c * s
		_quad(p+y-a-z, p+y+a-z, p+y+a+z, p+y-a+z, col)
		_quad(p+x-b-z, p+x-b+z, p+x+b+z, p+x+b-z, col)
		_quad(p+z-x-b, p+z-x+b, p+z+x+b, p+z+x-b, col)


func _soil(x: float, z: float) -> Color:
	var wave := sin(x * 0.77 + z * 0.48) + sin(z * 1.8 - x * 0.6) * 0.3
	var turf := Color("748947").lerp(Color("a5ac62"), clampf(0.48 + wave * 0.24 + _r(-0.14, 0.14), 0, 1))
	var track := absf(x + 7.6 + 0.22 * (z - 3.3))
	var road := absf(z - 2.6 + 0.9 * sin(x * 0.4))
	var dist := minf(track + maxf(0, 2.4-z), road)
	# Crossroads and farm tracks extend well past the fence.
	dist = minf(dist, absf(z + 22.0 + 0.68 * sin(x * 0.29)) * 0.80)
	dist = minf(dist, absf(x + 16.0 - 1.5 * sin(z * 0.18)) * 0.86)
	dist = minf(dist, absf(x - 10.5 + 1.2 * cos(z * 0.14)) + maxf(0, z - 2.0))
	dist = minf(dist, absf(x - 0.72 * sin(z * 0.45)) + maxf(0, -z-33.0))
	dist = minf(dist, absf(x - 6 - 1.05 * sin(z * 0.5)) + maxf(0, -z-6) + maxf(0, z-3))
	dist = minf(dist, absf(x + 4 + 0.8 * sin(z * 0.6)) + maxf(0, -z-6) + maxf(0, z-3))
	for pad: Vector2 in PADS:
		dist = minf(dist, Vector2(x, z).distance_to(pad) * 0.88)
	var mud := Color("b69060").lerp(Color("d1b684"), _r(0.15, 0.86))
	return turf.lerp(mud, 1 - smoothstep(0.42, 2.47, dist + wave * 0.35 + _r(-0.25, 0.25)))


func _ground() -> void:
	# Shared vertex colours give soft patches of wear. A slight change per
	# triangle keeps the surface faceted without requiring a ground texture.
	const STEPS := 116
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for row in STEPS + 1:
		for col in STEPS + 1:
			var x := (col - STEPS * 0.5) * 0.90 + _r(-0.20, 0.20)
			var z := (row - STEPS * 0.5) * 0.90 + _r(-0.20, 0.20)
			# Coarser ground beyond the fence for edge-of-map look-ahead.
			x += signf(x) * pow(maxf(0, absf(x)-38), 2) * 0.36
			z += signf(z) * pow(maxf(0, absf(z)-38), 2) * 0.36
			z += Props.DRILL_CENTRE.z
			points.append(Vector3(x, 0, z))
			colors.append(_soil(x, z))
	for row in STEPS:
		for col in STEPS:
			var i := row * (STEPS + 1) + col
			var f := 1.0
			for j in [i, i+1, i+STEPS+1, i+1, i+STEPS+2, i+STEPS+1]:
				if verts.size() % 3 == 0:
					f = _r(0.978, 1.022)
				verts.append(points[j])
				norms.append(Vector3.UP)
				tints.append(_shade(colors[j], f))


func _tracks() -> void:
	var rot := Basis(Vector3.UP, -0.22)
	for side in [-0.88, 0.88]:
		for i in 54:
			var offset := Vector3(side, 0.006, -0.42 + i * 0.255)
			var p := Vector3(-7.6, 0, 3.3) + rot * offset
			var c := Color("947147").lerp(Color("b09061"), rng.randf())
			_box(p, Vector3(_r(0.32, 0.45), 0.003, _r(0.12, 0.19)), c, rot)
	# Worn firing line, with a set of short lane marks facing uprange.
	for i in 17:
		var x := -4.8 + i * 0.79
		_box(Vector3(x, 0.009, 4.35), Vector3(_r(0.49, 0.67), 0.005, 0.072), _shade(PAINT, _r(0.89, 1.02)))
		if i % 4 == 0:
			_box(Vector3(x, 0.009, 4.11), Vector3(0.075, 0.005, 0.39), PAINT)
	# A few clusters of gravel around heavily trafficked areas.
	for group in 575:
		var centre := Vector3(_r(-36,36), 0.003, _r(-46,26))
		var base := _soil(centre.x, centre.z)
		for j in rng.randi_range(3, 11):
			var p := centre + Vector3(_r(-0.48,0.48), _r(0,0.002), _r(-0.34,0.34))
			var a := Vector3(_r(0.018,0.113),0,_r(-0.03,0.03))
			var b := Vector3(-a.z,0,a.x) * _r(0.29, 0.7)
			_quad(p-a, p-b, p+a, p+b, _shade(base, _r(0.72,1.15)))


func _grass() -> void:
	for i in 6200:
		var x := _r(-40,40)
		var z := _r(-50,30)
		var edge := absf(x) > 9.7 or z > 6.2 or z < -8.6
		if _soil(x,z).r > 0.62 or (not edge and rng.randf() < 0.20):
			continue
		var size := _r(0.065,0.24) if edge else _r(0.045,0.12)
		var col: Color = GRASS[rng.randi_range(0,3)]
		var petals := Color("ffe6ae") if rng.randf() > 0.29 else Color("d85631")
		var flowering := edge and rng.randf() < 0.12
		for j in rng.randi_range(3,6):
			var p := Vector3(x+_r(-0.16,0.16), 0, z+_r(-0.15,0.15))
			var tip := p + Vector3(_r(-0.58,0.58), _r(0.7,1.3), _r(-0.42,0.42)) * size
			var foot := Vector3(size * 0.16,0,0)
			_tri(p-foot, tip, p+foot, _shade(col, _r(0.94,1.13)))
			if flowering and j < 3:
				var a := Vector3.RIGHT * 0.048
				var b := Vector3.BACK * 0.042
				_quad(tip-a,tip-b,tip+a,tip+b,petals)


func _fence(origin: Vector3, length: float, yaw: float, boundary := false) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var count := roundi(length / 1.85)
	var spacing := length / count
	if not boundary:
		var rail := StaticBody3D.new()
		cover.add_child(rail)
		rail.transform = Transform3D(rot, origin + rot.x * (length * 0.5))
		rail.add_to_group("vault_fence")
		_solid(Vector3.UP * 0.56, Vector3(length,1.12,0.2), Basis.IDENTITY, rail)
	for i in count + 1:
		var p := origin + rot.x * (i * spacing)
		var h := _r(0.84, 1.06)
		if not boundary:
			h = 1.16
		_box(p + Vector3.UP * h * 0.5, Vector3(0.135,h,0.135), _shade(TIMBER, _r(0.78, 1.05)),rot)
		_box(p + Vector3.UP * h, Vector3(0.14,0.035,0.14), Color("ba9f75"),rot)
		if i == count:
			continue
		var mid := p + rot.x * spacing * 0.5
		if not boundary:
			_box(mid + Vector3.UP*1.04 + rot.z*0.084, Vector3(spacing,0.15,0.072), Color("987553"), rot)
		for y in [0.35, 0.69]:
			_box(mid + Vector3.UP*y + rot.z*0.084, Vector3(spacing,0.123,0.072), _shade(Color("987553"), _r(0.89,1.1)), rot)
		if i % 4 == 1:
			_box(mid + Vector3.UP * 0.53 + rot.z * 0.145,Vector3(spacing,0.095,0.05),TIMBER,rot*Basis(Vector3.BACK,0.25))


func _fences() -> void:
	var side := Props.DRILL_HALF_SIZE
	for x in [-side,side]:
		_fence(Props.DRILL_CENTRE + Vector3(x,0,side),side*2,PI*0.5,true)
		_fence(Props.DRILL_CENTRE + Vector3(-side,0,x),side*2,0,true)
		for z in [-43, -22, 3, 23]:
			var p := Vector3(x,0,z)
			_box(p + Vector3.UP * 0.85, Vector3(0.067,1.7,0.067),BARK)
			for i in 3:
				_box(p + Vector3.UP * (1.32 + i * 0.144),Vector3(0.08,0.145,0.08),PAINT if i == 1 else Color("bd4f35"))
	_fence(Vector3(-33,0,-17), 9.7, 0.08)
	_fence(Vector3(-8,0,-26), 8.6, PI * 0.5)
	_fence(Vector3(8,0,-26), 8.6, PI * 0.5)
	_fence(Vector3(21,0,-16), 7.6, -0.16)
	_fence(Vector3(-27,0,16), 10.0, PI * 0.5)
	_fence(Vector3(17,0,9), 9.8, 0.09)


func _range_dressing() -> void:
	for p: Vector3 in [Vector3(-12.6,0,0.45), Vector3(12.4,0,-3.75), Vector3(12.31,0,5.05),
			Vector3(-9,0,-12.3), Vector3(7.9,0,-18), Vector3(-25,0,-25), Vector3(-5,0,-40)]:
		for i in 3:
			var mid := p + Vector3(0, 0.385 + (0.755 if i==2 else 0.0), (i-0.5)*0.91 if i<2 else -0.14)
			var rot := Basis(Vector3.UP, _r(-0.17,0.17))
			_box(mid,Vector3(1.06,0.74,0.81),Color("8a613c"),rot)
			_solid(mid,Vector3(1.06,0.75,0.82),rot)
			for side in [-1,1]:
				_box(mid+rot.x*0.38*side,Vector3(0.11,0.8,0.87),Color("c19256"),rot)
				_box(mid+rot.z*0.25*side,Vector3(1.07,0.77,0.055),Color("604f32"),rot)
			_box(mid+rot.y*0.38,Vector3(0.36,0.04,0.16), PAINT,rot)
	for start: Vector3 in [Vector3(-8,0,-12), Vector3(8,0,-12), Vector3(-8,0,-35), Vector3(8,0,-35)]:
		_box(start + Vector3.UP * 1.2,Vector3(0.08,2.4,0.08),BARK)
		_solid(start + Vector3.UP * 1.2,Vector3(0.08,2.4,0.08))
		for j in 3:
			var mid := start + Vector3(0.184 + j*0.35,2.11 - j*0.037,0.02 * j)
			_box(mid, Vector3(0.36,0.48,0.041),PAINT if j==1 else Color("bf4227"), Basis(Vector3.BACK, -0.11))


func _well(p: Vector3) -> void:
	for i in 8:
		var rot := Basis(Vector3.UP, TAU * i / 8)
		var mid := p + rot.z * 0.67
		_solid(mid + Vector3.UP * 0.46, Vector3(0.68, 0.92, 0.30), rot)
		for row in 3:
			var stone := _shade(Color("938b79"), 0.90 + ((i + row * 3) % 5) * 0.05)
			_box(mid + Vector3.UP * (0.125 + row * 0.25), Vector3(0.65, 0.248, 0.24), stone, rot)
		_box(mid + Vector3.UP * 0.835, Vector3(0.68, 0.17 + (i % 2) * 0.01, 0.30), Color("c1b59c"), rot)
		var water := p + Vector3.UP * 0.35
		_tri(water, water + rot * Vector3(0.23, 0, 0.56), water + rot * Vector3(-0.23, 0, 0.56), Color("25454a"))
	for side: float in [-1, 1]:
		var post := p + Vector3(side * 0.67, 1.55, 0)
		_box(post, Vector3(0.15, 1.35, 0.17), TIMBER)
		_solid(post, Vector3(0.15, 1.35, 0.17))
		var slope := Basis(Vector3.RIGHT, side * 0.54)
		var tile := p + Vector3(0, 2.11, side * 0.32)
		_box(tile, Vector3(1.84, 0.11, 0.78), Color("9b4630"), slope)
		_solid(tile, Vector3(1.84, 0.11, 0.78), slope)
		for i in 7:
			_box(tile + slope.y * 0.06 + slope.x * (i - 3) * 0.28, Vector3(0.04, 0.03, 0.78), Color("bd6042"), slope)
	_box(p + Vector3.UP * 2.32, Vector3(1.88, 0.12, 0.13), Color("d5794e"))
	_box(p + Vector3.UP * 1.59, Vector3(1.72, 0.12, 0.12), BARK)
	_solid(p + Vector3.UP * 1.59, Vector3(1.72, 0.12, 0.12))
	_box(p + Vector3(0.84, 1.46, 0), Vector3(0.07, 0.33, 0.07), TIMBER)
	_box(p + Vector3.UP * 1.59, Vector3(0.22, 0.16, 0.16), Color("c4985f"))
	_box(p + Vector3(0, 1.40, 0.08), Vector3(0.035, 0.38, 0.035), PAINT)
	var bucket := p + Vector3(0, 1.10, 0.08)
	_box(bucket, Vector3(0.30, 0.31, 0.30), Color("aa7945"))
	_solid(bucket, Vector3(0.30, 0.31, 0.30))
	for y in [-0.11, 0.11]:
		_box(bucket + Vector3.UP * y, Vector3(0.32, 0.04, 0.32), Color("49433b"))


func _barn(p: Vector3, yaw: float, plaster: Color, roof: Color = Color("a04c36")) -> void:
	var rot := Basis(Vector3.UP,yaw)
	# The sight mask uses the same centre, local X axis and size as the solid wall.
	houses.append(Vector4(p.x, p.z, rot.x.x, rot.x.z))
	_solid(p + Vector3.UP * BARN_SIZE.y * 0.5, BARN_SIZE, rot)
	_solid(p + Vector3.UP * 3.17, Vector3(6.2,1.5,1.93),rot)
	var batten := Color("b25c3c") if roof == Color("a04c36") else roof.lightened(0.09)
	var ridge := Color("c26c45") if roof == Color("a04c36") else roof.lightened(0.18)
	var dark := Color("403931")
	_box(p + Vector3.UP * 1.21, Vector3(5.8,2.42,3.85),plaster,rot)
	_box(p + Vector3.UP * 0.135, Vector3(5.92,0.27,3.96),Color("858175"),rot)
	for s in [-1.0,1.0]:
		var side := float(s)
		var e := p + rot.x * 2.9 * side
		_tri(e+rot*Vector3(0,2.42,-1.93*side), e+rot*Vector3(0,2.42,1.93*side), e+Vector3.UP*3.9, plaster)
		var window := e + rot.x * 0.032 * side + Vector3.UP * 1.35
		_box(window, Vector3(0.10,1.14,1.04),dark,rot)
		_box(window, Vector3(0.16,0.07,1.07),PAINT,rot)
		_box(window, Vector3(0.16,1.15,0.07),PAINT,rot)
		for edge in [-0.8,0.8]:
			_box(window + rot.z * edge,Vector3(0.12,1.15,0.48),TIMBER,rot)
		var angle := rot * Basis(Vector3.RIGHT,side * 0.665)
		var centre := p + rot * Vector3(0,3.08,1.07*side)
		_box(centre,Vector3(6.38,0.17,2.8),roof,angle)
		for i in 10:
			_box(centre + rot.x*(i*0.68-3.06) + angle.y*0.1,Vector3(0.056,0.04,2.79),batten,angle)
		for x in [-2.68, -0.77, 0.77, 2.68]:
			_box(p + rot*Vector3(x,1.2,1.94*side),Vector3(0.14,2.4,0.09),BARK,rot)
		_box(p+rot*Vector3(0,1,1.94*side),Vector3(1.4,2.0,0.1),TIMBER,rot)
		_box(p+rot*Vector3(0,1,2.0*side),Vector3(0.06,2,0.06),BARK,rot)
		for x in [-1.74,1.74]:
			_box(p+rot*Vector3(x,1.37,1.95*side),Vector3(0.85,0.93,0.082),dark,rot)
			_box(p+rot*Vector3(x,1.37,2.005*side),Vector3(0.06,0.93,0.06),PAINT,rot)
			_box(p+rot*Vector3(x,1.37,2.005*side),Vector3(0.85,0.058,0.04),PAINT,rot)
	_box(p+Vector3.UP*3.96,Vector3(6.45,0.15,0.18),ridge,rot)
	_box(p+rot*Vector3(1.68,3.75,-0.49), Vector3(0.56,1.38,0.57),Color("ad8261"),rot)
	_box(p+rot*Vector3(1.68,4.45,-0.49), Vector3(0.67,0.17,0.66),dark,rot)


func _homesteads() -> void:
	_barn(Vector3(-23,0,-12),0.18,Color("e1cca3"))
	_barn(Vector3(17.6,0,-6.1),1.35,Color("cfb183"))
	_barn(Vector3(-22,0,7.4),-1.32,Color("dbbf8c"))
	_barn(Vector3(-22,0,-29),-0.09,Color("d4a379"))
	_barn(Vector3(-10,0,-39),-0.22,Color("e4d4a4"))
	_barn(Vector3(16,0,-36),0.09,Color("dfc09a"))
	_barn(Vector3(21,0,19),0.15,Color("eaaf7e"))
	_barn(Vector3(-2,0,12.9),0.09,Color("d3c99d"))
	for centre in [Vector3(-10,0,-31),Vector3(-12.75,0,-6.7),Vector3(15.7,0,6.4),Vector3(16,0,-16)]:
		_solid(centre + Vector3(0,0.42,0.69),Vector3(2.8,0.84,1.8))
		for i in 8:
			var p: Vector3 = centre + Vector3(0,0.21+(i/4)*0.42,(i%4)*0.46)
			_box(p,Vector3(2.78,0.40,0.41),TIMBER)
			for side in [-1,1]:
				_box(p+Vector3.RIGHT*side*1.4,Vector3(0.05,0.33,0.33),Color("deb17b"))


func _stubble(centre: Vector3, rows: int, depth: float, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	for row in rows:
		var p := centre + rot.x * ((row - (rows - 1) * 0.5) * 0.62)
		_box(p + Vector3.UP * 0.014, Vector3(0.46, 0.02, depth + _r(-0.5, 0.4)), _shade(Color("b59453"), _r(0.82, 1.12)), rot)
		for stalk in int(depth * 11):
			var base := p + rot * Vector3(_r(-0.2, 0.2), 0, _r(-0.5, 0.5) * depth)
			var tip := base + Vector3(_r(-0.09, 0.09), _r(0.18, 0.5), -0.06)
			_tri(base, tip, base + rot.x * 0.10, _shade(Color("e1b955"), _r(0.88, 1.15)))


func _fields() -> void:
	# Short amber stubble runs through harvested land on both flanks.
	for centre: Vector3 in [Vector3(-29,0,-36), Vector3(27,0,-32), Vector3(27,0,13), Vector3(-24,0,19.5)]:
		_stubble(centre, 14, 8, 0)
		for step in [-2.4, 0.0, 2.4]:
			var centre_bale := centre + Vector3(step,0.42,4.6)
			_box(centre_bale,Vector3(1.7,0.84,1.1),Color("cb9d46"))
			_solid(centre_bale,Vector3(1.7,0.84,1.1))
			for side in [-0.48,0.48]:
				_box(centre_bale + Vector3.RIGHT * side,Vector3(0.06,0.856,1.12),TIMBER)


# A low-poly ring to a point, used for conifers and segmented tree crowns.
func _crown(p: Vector3, radius: float, up: float, down: float, col: Color) -> void:
	var seed_angle := _r(0,TAU)
	var last := p + Vector3(cos(seed_angle),0,sin(seed_angle))*radius
	for i in range(1,8):
		var a := seed_angle + TAU * i / 7
		var cur := p + Vector3(cos(a),0,sin(a))*radius
		_tri(last,cur,p+Vector3.UP*up,_shade(col,_r(0.94,1.06)))
		_tri(cur,last,p-Vector3.UP*down,_shade(col,0.76))
		last = cur


func _woodland() -> void:
	# Keep the firing lanes open. Small copses break up the approach to each farm.
	for grove: Vector2 in [Vector2(-11,-10), Vector2(14,-11), Vector2(24,0), Vector2(27,-11),
			Vector2(-31,-2), Vector2(-32,-12), Vector2(-34,-26), Vector2(26,-42),
			Vector2(19,-25), Vector2(20,-18), Vector2(16,10), Vector2(11,21),
			Vector2(-12,15), Vector2(-18,17), Vector2(-21,-40), Vector2(3,-41)]:
		for offset in [Vector2.ZERO,Vector2(1.5,-1.7),Vector2(2.9,0)]:
			var p := Vector3(grove.x+offset.x,0,grove.y+offset.y)
			if absf(p.x)<11.8 and p.z>-11.8 and p.z<9.8:
				continue
			_tree(p,_r(2.7,4.4))
			_solid(p + Vector3.UP * 1.2,Vector3(0.28,2.4,0.28))
	for i in 1700:
		var p := Props.DRILL_CENTRE + Vector3(_r(-69,69),0,_r(-69,69))
		if maxf(absf(p.x),absf(p.z-Props.DRILL_CENTRE.z))<Props.DRILL_HALF_SIZE+2.4:
			continue
		if absf(p.x+16)<3 or absf(p.z+22)<2 or absf(p.z-2)<2:
			continue
		_tree(p,_r(2.9,6.6))


func _tree(p: Vector3, h: float) -> void:
	_box(p + Vector3.UP*(h*0.29), Vector3(0.26,h*0.58,0.26),BARK)
	if rng.randf() < 0.72:
		var c: Color = NEEDLES[rng.randi_range(0,3)]
		for k in 3:
			_crown(p+Vector3.UP*h*(0.24+0.19*k),h*(0.226-0.039*k),h*0.38,0.17,_shade(c,0.89+k*0.115))
	else:
		var c: Color = LEAVES[rng.randi_range(0,3)]
		for k in 4:
			var a := k * TAU / 3
			var d := 0.0 if k == 3 else 0.136
			var tip := p+Vector3(cos(a)*d,0.73 if k==3 else 0.54,sin(a)*d)*h
			_crown(tip,h*0.177,h*0.18,h*0.2,_shade(c,1.13 if k==3 else 0.96))
