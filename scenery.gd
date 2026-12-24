extends Node3D

## Static dressing for the firing range. All coordinates here are in metres.
## Physics and gameplay objects live in the range scene, separately from the art.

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


func _ready() -> void:
	rng.seed = 193909
	_ground()
	_tracks()
	_grass()
	_bake("Meadow", false)
	_fences()
	_range_dressing()
	_homesteads()
	_bake("RangeFenceAndHouses", true)
	_woodland()
	_bake("Woodland", true)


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
	var dist := minf(track + maxf(0, 2.4-z), road + maxf(0, absf(x)-9.4))
	dist = minf(dist, absf(x - 0.72 * sin(z)) + maxf(0, -z-5.8))
	dist = minf(dist, absf(x - 6 - 1.05 * sin(z * 0.5)) + maxf(0, -z-6) + maxf(0, z-3))
	dist = minf(dist, absf(x + 4 + 0.8 * sin(z * 0.6)) + maxf(0, -z-6) + maxf(0, z-3))
	for pad: Vector2 in PADS:
		dist = minf(dist, Vector2(x, z).distance_to(pad) * 0.88)
	var mud := Color("b69060").lerp(Color("d1b684"), _r(0.15, 0.86))
	return turf.lerp(mud, 1 - smoothstep(0.42, 2.47, dist + wave * 0.35 + _r(-0.25, 0.25)))


func _ground() -> void:
	# Shared vertex colours give soft patches of wear. A slight change per
	# triangle keeps the surface faceted without requiring a ground texture.
	const STEPS := 58
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for row in STEPS + 1:
		for col in STEPS + 1:
			var x := (col - STEPS * 0.5) * 0.72 + _r(-0.19, 0.19)
			var z := (row - STEPS * 0.5) * 0.72 + _r(-0.19, 0.19)
			if col == 0 or col == STEPS:
				x = signf(x) * 54
			if row == 0 or row == STEPS:
				z = signf(z) * 54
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
	for group in 188:
		var centre := Vector3(_r(-12,12), 0.003, _r(-12,9))
		var base := _soil(centre.x, centre.z)
		for j in rng.randi_range(3, 11):
			var p := centre + Vector3(_r(-0.48,0.48), _r(0,0.002), _r(-0.34,0.34))
			var a := Vector3(_r(0.018,0.113),0,_r(-0.03,0.03))
			var b := Vector3(-a.z,0,a.x) * _r(0.29, 0.7)
			_quad(p-a, p-b, p+a, p+b, _shade(base, _r(0.72,1.15)))


func _grass() -> void:
	for i in 1650:
		var x := _r(-16,16)
		var z := _r(-15,14)
		var edge := absf(x) > 9.7 or z > 6.2 or z < -8.6
		if not edge and (_soil(x,z).r > 0.62 or rng.randf() < 0.41):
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


func _fence(origin: Vector3, length: float, yaw: float, gap: bool) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var count := roundi(length / 1.85)
	var spacing := length / count
	for i in count + 1:
		var p := origin + rot.x * (i * spacing)
		var h := _r(0.84, 1.06)
		_box(p + Vector3.UP * h * 0.5, Vector3(0.135,h,0.135), _shade(TIMBER, _r(0.78, 1.05)),rot)
		_box(p + Vector3.UP * h, Vector3(0.14,0.035,0.14), Color("ba9f75"),rot)
		if i == count or (gap and i >= 1 and i <= 3):
			continue
		var mid := p + rot.x * spacing * 0.5
		for y in [0.35, 0.69]:
			_box(mid + Vector3.UP*y + rot.z*0.084, Vector3(spacing,0.123,0.072), _shade(Color("987553"), _r(0.89,1.1)), rot)
		if i % 4 == 1:
			_box(mid + Vector3.UP * 0.53 + rot.z * 0.145,Vector3(spacing,0.095,0.05),TIMBER,rot*Basis(Vector3.BACK,0.25))


func _fences() -> void:
	_fence(Vector3(-11.7,0,-11.7),23.4,0,false)
	_fence(Vector3(-11.7,0,8.7),23.4,0,true)
	for x in [-11.7,11.7]:
		_fence(Vector3(x,0,8.7),20.4,PI*0.5,false)
		for z in [-9.5, -0.4, 7.4]:
			var p := Vector3(x,0,z)
			_box(p + Vector3.UP * 0.85, Vector3(0.067,1.7,0.067),BARK)
			for i in 3:
				_box(p + Vector3.UP * (1.32 + i * 0.144),Vector3(0.08,0.145,0.08),PAINT if i == 1 else Color("bd4f35"))


func _range_dressing() -> void:
	# Training range supplies outside the fence. Keep the playable ground clear.
	for p: Vector3 in [Vector3(-12.26,0,0.45), Vector3(12.4,0,-3.75), Vector3(12.31,0,5.05)]:
		for i in 3:
			var mid := p + Vector3(0, 0.385 + (0.755 if i==2 else 0.0), (i-0.5)*0.91 if i<2 else -0.14)
			var rot := Basis(Vector3.UP, _r(-0.17,0.17))
			_box(mid,Vector3(1.06,0.74,0.81),Color("8a613c"),rot)
			for side in [-1,1]:
				_box(mid+rot.x*0.38*side,Vector3(0.11,0.8,0.87),Color("c19256"),rot)
				_box(mid+rot.z*0.25*side,Vector3(1.07,0.77,0.055),Color("604f32"),rot)
			_box(mid+rot.y*0.38,Vector3(0.36,0.04,0.16), PAINT,rot)
	for offset in [-7.1, 0.0, 7.1]:
		var start := Vector3(offset,0,-11.68)
		_box(start + Vector3.UP * 1.2,Vector3(0.08,2.4,0.08),BARK)
		for j in 3:
			var mid := start + Vector3(0.184 + j*0.35,2.11 - j*0.037,0.02 * j)
			_box(mid, Vector3(0.36,0.48,0.041),PAINT if j==1 else Color("bf4227"), Basis(Vector3.BACK, -0.11))


func _barn(p: Vector3, yaw: float, plaster: Color) -> void:
	var rot := Basis(Vector3.UP,yaw)
	var roof := Color("a04c36")
	var dark := Color("403931")
	_box(p + Vector3.UP * 1.21, Vector3(5.8,2.42,3.85),plaster,rot)
	_box(p + Vector3.UP * 0.135, Vector3(5.92,0.27,3.96),Color("858175"),rot)
	for s in [-1.0,1.0]:
		var side := float(s)
		var e := p + rot.x * 2.9 * side
		_tri(e+rot*Vector3(0,2.42,-1.93*side), e+rot*Vector3(0,2.42,1.93*side), e+Vector3.UP*3.9, plaster)
		var angle := rot * Basis(Vector3.RIGHT,side * 0.665)
		var centre := p + rot * Vector3(0,3.08,1.07*side)
		_box(centre,Vector3(6.38,0.17,2.8),roof,angle)
		for i in 10:
			_box(centre + rot.x*(i*0.68-3.06) + angle.y*0.1,Vector3(0.056,0.04,2.79),Color("b25c3c"),angle)
		for x in [-2.68, -0.77, 0.77, 2.68]:
			_box(p + rot*Vector3(x,1.2,1.94*side),Vector3(0.14,2.4,0.09),BARK,rot)
		_box(p+rot*Vector3(0,1,1.94*side),Vector3(1.4,2.0,0.1),TIMBER,rot)
		_box(p+rot*Vector3(0,1,2.0*side),Vector3(0.06,2,0.06),BARK,rot)
		for x in [-1.74,1.74]:
			_box(p+rot*Vector3(x,1.37,1.95*side),Vector3(0.85,0.93,0.082),dark,rot)
			_box(p+rot*Vector3(x,1.37,2.005*side),Vector3(0.06,0.93,0.06),PAINT,rot)
			_box(p+rot*Vector3(x,1.37,2.005*side),Vector3(0.85,0.058,0.04),PAINT,rot)
	_box(p+Vector3.UP*3.96,Vector3(6.45,0.15,0.18), Color("c26c45"),rot)
	_box(p+rot*Vector3(1.68,3.75,-0.49), Vector3(0.56,1.38,0.57),Color("ad8261"),rot)
	_box(p+rot*Vector3(1.68,4.45,-0.49), Vector3(0.67,0.17,0.66),dark,rot)


func _homesteads() -> void:
	_barn(Vector3(-5.5,0,-17),0.18,Color("e1cca3"))
	_barn(Vector3(17.6,0,-6.1),1.35,Color("cfb183"))
	_barn(Vector3(-18.6,0,3.4),-1.32,Color("dbbf8c"))
	for centre in [Vector3(5,0,-13.5),Vector3(-13.75,0,-6.7),Vector3(14.7,0,5.4)]:
		for i in 8:
			var p: Vector3 = centre + Vector3(0,0.21+(i/4)*0.42,(i%4)*0.46)
			_box(p,Vector3(2.78,0.40,0.41),TIMBER)
			for side in [-1,1]:
				_box(p+Vector3.RIGHT*side*1.4,Vector3(0.05,0.33,0.33),Color("deb17b"))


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
	for i in 590:
		var p := Vector3(_r(-26,26),0,_r(-25,19))
		if absf(p.x)<13.85 and p.z>-13.85 and p.z<15.6:
			continue
		if (absf(p.x+5.5)<4.8 and absf(p.z+17)<4.6) or (absf(p.x-17.6)<4 and absf(p.z+6.1)<4.7) or (absf(p.x+18.6)<4 and absf(p.z-3.4)<5.2):
			continue
		if absf(p.x + 10)<2.5 and p.z>9:
			continue
		var h := _r(2.9,6.6)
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
