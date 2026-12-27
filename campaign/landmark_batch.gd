extends RefCounted

const Insignia := preload("res://campaign/insignia.gd")

## Coordinates are local to the Node3D passed to flush. Give each independently
## moving or fading piece its own batch so static architecture stays instanced.
var _shapes := {}
var _transforms := {}
var _colors := {}
var _paint := StandardMaterial3D.new()


func _init() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.94


static func weathered(ash: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://campaign/building_weather.gdshader")
	mat.set_shader_parameter("burnt",ash)
	return mat


func box(p: Vector3, size: Vector3, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Box", p, size, tint, rot)


func cylinder(p: Vector3, radius: float, height: float, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Cylinder", p, Vector3(radius * 2, height, radius * 2), tint, rot)


func cone(p: Vector3, radius: float, height: float, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Cone", p, Vector3(radius * 2, height, radius * 2), tint, rot)


func tuft(p: Vector3, size: Vector3, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Grass", p, size, tint, rot)


func fir(p: Vector3, radius: float, height: float, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Fir", p, Vector3(radius * 2, height, radius * 2), tint, rot)


func rock(p: Vector3, size: Vector3, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Rock", p, size, tint, rot)


func sandbag(p: Vector3, size: Vector3, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Sandbag", p, size, tint, rot)


func gable(p: Vector3, size: Vector3, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Gable", p, size, tint, rot)


func hip(p: Vector3, size: Vector3, tint: Color, rot := Basis.IDENTITY) -> void:
	_stamp(&"Hip",p,size,tint,rot)


func hammer_sickle(p: Vector3, size: float, rot: Basis) -> void:
	_stamp(&"HammerSickle", p, Vector3(size, size, 0.104), Insignia.GOLD, rot)


func ladder(base: Vector3, height: float, face := Vector2.DOWN, rung := Color("eadbb2")) -> void:
	var turn := Basis(Vector3.UP,atan2(face.x,face.y))
	var brass := Color("efb34b")
	for side: float in [-1, 1]:
		box(base + turn * Vector3(side*0.56,height*0.5,0.21),Vector3(0.13,height+0.38,0.14),Color("333d40"),turn)
		box(base + turn * Vector3(side*0.56,height+0.47,0.21),Vector3(0.14,0.64,0.16),brass,turn)
	var steps := ceili(height/0.39)
	for i in steps:
		box(base + turn * Vector3(0,(i+0.6)*height/steps,0.25),Vector3(1.17,0.108,0.13),
				brass if i%4 == 0 else rung,turn)


func beam(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var axis := b - a
	box((a + b) * 0.5, Vector3(width, axis.length(), width), tint, Basis(Quaternion(Vector3.UP, axis.normalized())))


func _stamp(kind: StringName, p: Vector3, size: Vector3, tint: Color, rot: Basis) -> void:
	if not _transforms.has(kind):
		_transforms[kind] = []
		_colors[kind] = []
	_transforms[kind].append(Transform3D(rot * Basis.from_scale(size), p))
	_colors[kind].append(tint)


func flush(parent: Node3D, material: Material = _paint) -> void:
	for kind in _transforms:
		if not _shapes.has(kind):
			_shapes[kind] = _shape(kind)
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_colors = true
		group.mesh = _shapes[kind]
		group.instance_count = _transforms[kind].size()
		for i in group.instance_count:
			group.set_instance_transform(i, _transforms[kind][i])
			group.set_instance_color(i, _colors[kind][i])
		var node := MultiMeshInstance3D.new()
		node.name = kind
		node.multimesh = group
		node.material_override = material
		parent.add_child(node)
	_transforms.clear()
	_colors.clear()


func _shape(kind: StringName) -> Mesh:
	if kind == &"Box":
		return BoxMesh.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == &"HammerSickle":
		# Keep the gold print clear of both surfaces of the cloth.
		for outline in [Insignia.SICKLE, Insignia.HAMMER]:
			var indices := Geometry2D.triangulate_polygon(outline)
			for side: float in [-0.5, 0.5]:
				for index in indices:
					var uv: Vector2 = outline[index] / 32.0
					surface.set_normal(Vector3.BACK * signf(side))
					var vertex := Vector3(uv.x * signf(side), -uv.y, side)
					surface.add_vertex(vertex)
	elif kind == &"Grass":
		# A fan of bent leaves in one instance. Both windings show through gaps.
		for i in 11:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, i*2.4)
			var across := axis.cross(Vector3.UP)*0.064
			var root := axis*(0.08+0.031*i)-Vector3.UP*0.08
			var tip := root+axis*(0.15+0.07*sin(i*3.4))+Vector3.UP*(1.03-i*0.058)
			surface.set_normal(Vector3.UP)
			for v: Vector3 in [root-across,root+across,tip,tip,root+across,root-across]:
				surface.add_vertex(v)
		surface.index() # Both sides of a leaf share the same three vertices.
	elif kind == &"Fir":
		# Overlapping, drooping fans leave irregular gaps along the boughs.
		for i in 10:
			var axis := Vector3.RIGHT.rotated(Vector3.UP, i*TAU/10)
			var across := axis.cross(Vector3.UP)
			var fork := axis*(0.46+0.037*cos(i*13.0))-Vector3.UP*(0.39+0.085*sin(i*4.0))
			var crown := Vector3.UP*0.50
			var ridge := fork*0.70+Vector3.UP*0.19
			for side: float in [-1,1]:
				var edge := fork*0.75+across*(side*0.16)
				_face(surface,crown,ridge,edge)
				_face(surface,ridge,fork,edge)
				_face(surface,Vector3.DOWN*0.22,fork,edge)
	elif kind == &"Sandbag":
		# Pinched corners and a sagging crown. The end seam is lower than
		# the belly so stacking the bags does not resemble a run of bricks.
		var seam := PackedVector3Array([
			Vector3(-0.36,0.09,-0.43),Vector3(0.32,0.12,-0.50),Vector3(0.50,0.05,-0.27),
			Vector3(0.47,-0.08,0.32),Vector3(0.32,0.04,0.47),Vector3(-0.29,0.03,0.50),
			Vector3(-0.49,-0.04,0.26),Vector3(-0.5,0.04,-0.31)])
		for i in seam.size():
			var a := seam[i-1]
			var b := seam[i]
			for sign_y: float in [-1.0,1.0]:
				var c := a*0.79 + Vector3.UP*sign_y*(0.48-0.28*absf(a.x))
				var d := b*0.79 + Vector3.UP*sign_y*(0.48-0.28*absf(b.x))
				_face(surface,a,b,d)
				_face(surface,d,c,a)
				_face(surface,c,d,Vector3.UP*0.5*sign_y)
	elif kind == &"Hip":
		var l := Vector3(-0.23,0.5,0)
		var r := Vector3(0.23,0.5,0)
		for side: float in [-0.5,0.5]:
			var a := Vector3(-0.5,-0.5,side)
			var b := Vector3(0.5,-0.5,side)
			_face(surface,a,l,r)
			_face(surface,a,b,r)
			_face(surface,a,b,Vector3.DOWN*0.5)
			var c := Vector3(side,-0.5,-0.5)
			var d := Vector3(side,-0.5,0.5)
			_face(surface,c,d,l if side<0 else r)
			_face(surface,c,d,Vector3.DOWN*0.5)
	elif kind == &"Gable":
		var a := Vector3(-0.5, -0.5, -0.5)
		var b := Vector3(-0.5, -0.5, 0.5)
		var c := Vector3(-0.5, 0.5, 0)
		_face(surface, a, b, c)
		_face(surface, a + Vector3.RIGHT, b + Vector3.RIGHT, c + Vector3.RIGHT)
		for pair in [[a, b], [b, c], [c, a]]:
			_face(surface, pair[0], pair[1], pair[1] + Vector3.RIGHT)
			_face(surface, pair[0], pair[0] + Vector3.RIGHT, pair[1] + Vector3.RIGHT)
	else:
		var count := 7 if kind == &"Rock" else 10
		for i in count:
			var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / count)
			var b := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / count)
			var bottom := Vector3.DOWN * 0.5
			var top := Vector3.UP * 0.5
			if kind == &"Rock":
				var low_a := a * 0.49 + Vector3.DOWN * 0.18
				var low_b := b * 0.49 + Vector3.DOWN * 0.18
				var high_a := a.rotated(Vector3.UP, 0.43) * 0.41 + Vector3.UP * 0.24
				var high_b := b.rotated(Vector3.UP, 0.43) * 0.41 + Vector3.UP * 0.24
				_face(surface, low_a, low_b, bottom)
				_face(surface, low_a, low_b, high_a)
				_face(surface, high_a, high_b, low_b)
				_face(surface, high_a, high_b, top)
			else:
				var left := bottom + a * 0.5
				var right := bottom + b * 0.5
				_face(surface, left, right, bottom)
				if kind == &"Cone":
					_face(surface, left, right, top)
				else:
					_face(surface, left, right, right + Vector3.UP)
					_face(surface, left, left + Vector3.UP, right + Vector3.UP)
					_face(surface, left + Vector3.UP, right + Vector3.UP, top)
	return surface.commit()


# Godot fronts wind clockwise. All primitives enclose the origin.
func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	var reverse := n.dot(a) < 0
	surface.set_normal(-n if reverse else n)
	surface.add_vertex(a)
	surface.add_vertex(c if reverse else b)
	surface.add_vertex(b if reverse else c)
