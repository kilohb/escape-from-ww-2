extends Node3D

## Static fleet. Local -Z points towards the bow, compass bearings turn clockwise.
const DB := preload("res://campaign/map_db.gd")
const Batch := preload("res://campaign/landmark_batch.gd")
const SEA := 0.038
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const STEEL := Color("566a70")
const PAINT := Color("91a2a2")
const DARK := Color("26323a")
const GLASS := Color("254754")
const DECK := Color("867c68")
const IVORY := Color("e3ddbf")
const RUST := Color("a44832")
const FOAM := Color("e3f5eecc")
const SURF := Color("85ced985")
const CANVAS := Color("737551")

var _art := Batch.new()
var _paint := StandardMaterial3D.new()
var _foam := SurfaceTool.new()


func build(data: Dictionary, ground, landmarks) -> void:
	if data.naval_spawns.is_empty():
		return
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_foam.begin(Mesh.PRIMITIVE_TRIANGLES)
	_foam.set_normal(Y)
	var sea := {}
	for lake in data.lakes:
		if lake.kind == "sea":
			sea = lake
			_coast(data, sea, landmarks.piers)
	for spawn in data.naval_spawns:
		var ship := Node3D.new()
		ship.name = spawn.id
		ship.position = Vector3(spawn.pos[0], SEA, spawn.pos[1])
		ship.rotation.y = -deg_to_rad(spawn.heading_deg)
		add_child(ship)
		match spawn.kind:
			"lcvp":
				var bow := ship.transform * Vector3(0, 0, -8.55)
				var dry := bow.z < DB.shore_z(sea, bow.x)
				_landing_craft(ship, dry, ground.height_at(Vector2(bow.x, bow.z)))
			"pt":
				_patrol(ship, sea.is_empty())
			"destroyer":
				_destroyer(ship)
			"barge":
				_barge(ship)
		_art.flush(ship)
	var spray := MeshInstance3D.new()
	var mist := _paint.duplicate() as StandardMaterial3D
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.cull_mode = BaseMaterial3D.CULL_DISABLED
	spray.name = "Foam"
	spray.mesh = _foam.commit()
	spray.material_override = mist
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray)


# Build a flared hull as coloured strakes with a single draw call. The same
# outline carries the railing so it follows the pointed bow and clipped stern.
func _hull(ship: Node3D, width: float, length: float, deck: float, pointed: bool) -> void:
	var x := width * 0.5
	var z := length * 0.5
	var bow := x * 0.06 if pointed else x
	var outline: Array[Vector3] = [Vector3(bow, 0, -z)]
	if pointed:
		outline.append(Vector3(x * 0.66, 0, -z * 0.69))
		outline.append(Vector3(x, 0, -z * 0.29))
	outline.append(Vector3(x, 0, z * 0.86))
	outline.append(Vector3(x * 0.86, 0, z))
	for i in range(outline.size() - 1, -1, -1):
		var v := outline[i]
		outline.append(Vector3(-v.x, 0, v.z))
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		_strake(mesh, a, b, -0.5, 0.08, 0.89, 0.94, RUST)
		_strake(mesh, a, b, 0.08, deck * 0.38, 0.94, 0.97, DARK)
		_strake(mesh, a, b, deck * 0.38, deck - 0.09, 0.97, 1, STEEL)
		_strake(mesh, a, b, deck - 0.09, deck, 1, 1, PAINT)
		mesh.set_color(DECK if pointed else STEEL.darkened(0.23))
		for vertex in [Vector3.ZERO, a, b]:
			mesh.add_vertex(vertex + Y * deck)
		if pointed and i > 0:
			var count := ceili(a.distance_to(b) / 2.2)
			for j in count:
				_art.cylinder(a.lerp(b, float(j) / count) + Y * (deck + 0.3), 0.047, 0.65, PAINT)
			var rail := Y * (deck + 0.62)
			_art.beam(a + rail, b + rail, 0.073, IVORY)
	mesh.generate_normals()
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = mesh.commit()
	hull.material_override = _paint
	ship.add_child(hull)


func _strake(mesh: SurfaceTool, a: Vector3, b: Vector3, low: float, high: float,
		base: float, top: float, color: Color) -> void:
	mesh.set_color(color)
	var left := a * base + Y * low
	var right := b * top + Y * high
	for p in [left, b * base + Y * low, right, left, right, a * top + Y * high]:
		mesh.add_vertex(p)


func _landing_craft(ship: Node3D, landed: bool, sand: float) -> void:
	_hull(ship, 4.3, 11.5, 0.46, false)
	for side: float in [-1, 1]:
		var edge := X * (side * 1.99)
		_art.box(edge + Vector3(0, 1, -0.35), Vector3(0.29, 1.1, 10.8), STEEL)
		_art.box(edge + Vector3(0, 1.56, -0.35), Vector3(0.32, 0.09, 10.85), PAINT)
		for i in 8:
			_art.box(edge + Vector3(0, 0.96, i * 1.3 - 4.8), Vector3(0.4, 1.02, 0.1), PAINT)
		_art.box(edge + Vector3(0, 1.23, -3), Vector3(0.32, 0.45, 0.62), IVORY)
	_art.box(Vector3(0, 0.97, 4.16), Vector3(3.8, 1.06, 2.95), STEEL)
	_art.box(Vector3(0, 1.72, 3.26), Vector3(2.33, 0.46, 0.25), DARK)
	_art.box(Vector3(0, 1.48, 5.02), Vector3(3.64, 0.14, 0.22), PAINT)
	for i in 6:
		_art.box(Vector3(-1.12 + i * 0.31, 1.52, 4.24), Vector3(0.19, 0.05, 0.85), DARK)
	_flag(Vector3(1.53, 1.5, 4.54), false)
	_squad(Vector3(0, 0.46, -3.75))
	# The bow gate stays up on the reserve craft. Lower the others to the sand.
	var hinge := Vector3(0, 0.46, -5.75)
	var tip := hinge + (Vector3(0, sand - SEA - 0.42, -2.8) if landed else Vector3(0, 1.52, -0.12))
	var angle := Basis(X, atan2(tip.y - hinge.y, hinge.z - tip.z))
	_art.box((tip + hinge) / 2, Vector3(3.74, 0.11, hinge.distance_to(tip)), STEEL, angle)
	for i in 8:
		_art.box(hinge.lerp(tip, (i + 0.5) / 8) + angle.y * 0.063, Vector3(3.58, 0.045, 0.09), PAINT, angle)
	for s: float in [-1, 1]:
		_art.beam(Vector3(s * 1.97, 1.57, -4.65), tip + X * s * 1.77, 0.058, DARK)
	if not landed:
		_wake(ship, 2.15, 5.75)


func _squad(start: Vector3, soviet := false) -> void:
	for i in 8:
		var side := -1 if i % 2 == 0 else 1
		var p := start + Vector3(side * 1.12, 0, floorf(i * 0.5) * 1.55 + side * 0.14)
		var coat := Color("8c754e") if soviet else Color("6c744d")
		var yaw := Basis(Y, -side * (0.39 + (i % 3) * 0.37))
		for leg: float in [-1, 1]:
			var foot := p + yaw * Vector3(leg * 0.136, 0.41, leg * 0.09)
			_art.box(foot, Vector3(0.195, 0.82, 0.26), coat.darkened(0.4), yaw)
		_art.box(p + Y * 1.04, Vector3(0.52, 0.69, 0.39), coat, yaw)
		var pack := p + Y * 1.08 + yaw.z * 0.25
		_art.box(pack, Vector3(0.47, 0.54, 0.23), Color("a08d63"), yaw)
		_art.box(pack + Y * 0.06, Vector3(0.49, 0.08, 0.25), Color("5f4938"), yaw)
		_art.cylinder(p + Y * 1.48, 0.17, 0.29, Color("cf9870"))
		_art.cylinder(p + Y * 1.63, 0.265, 0.07, DARK)
		_art.rock(p + Y * 1.68, Vector3(0.51, 0.36, 0.52), coat.darkened(0.36))
		var stock := p + Y * 1.34 + yaw.x * 0.18
		var muzzle := stock - yaw.z * 1.32 + Y * (0.21 + 0.13 * (i % 3))
		_art.beam(stock, muzzle, 0.086, Color("16191b"))
		_art.beam(stock, stock.lerp(muzzle, 0.58), 0.112, Color("5f4130"))
		_art.beam(p + Y * 1.25 - yaw.x * 0.25, stock.lerp(muzzle, 0.47), 0.165, coat)
		_art.beam(p + Y * 1.13 + yaw.x * 0.29, stock.lerp(muzzle, 0.19), 0.165, coat)


func _flag(p: Vector3, soviet: bool) -> void:
	_art.cylinder(p + Y * 1.2, 0.055, 2.4, DARK)
	var cloth := p + Vector3(0, 2.02, 0.61)
	var rot := Basis(Y, -PI / 2) * Basis(X, -0.42)
	_art.box(cloth, Vector3(1.22, 0.77, 0.05), Batch.Insignia.RED if soviet else Color("365e8b"), rot)
	if soviet:
		_art.hammer_sickle(cloth, 0.73, rot)
		return
	for i in 5:
		var star := rot * Basis(Z, i * TAU / 5)
		_art.gable(cloth + star.y * 0.108, Vector3(0.07, 0.404, 0.27),
				IVORY, star * Basis(Y, PI / 2))


func _patrol(ship: Node3D, soviet: bool) -> void:
	_hull(ship, 4.6, 17.8, 1.12, true)
	_gun(Vector3(0, 1.12, -4.36), 0.22)
	_wheelhouse(Vector3(0, 1.12, -0.22), 2.7, 3.42)
	_mast(Vector3(0, 2.88, 0.58), 2.42)
	_flag(Vector3(0, 1.12, 8.05), soviet)
	for s: float in [-1, 1]:
		var tube := Vector3(s * 1.73, 1.48, 2.94)
		_art.cylinder(tube, 0.31, 5.1, STEEL, Basis(X, PI / 2))
		_art.cylinder(tube - Z * 2.56, 0.24, 0.04, DARK, Basis(X, PI / 2))
		for z in [-1.63, 1.63]:
			_art.cylinder(tube + Z * z, 0.35, 0.21, PAINT, Basis(X, PI / 2))
	for i in 5:
		_art.box(Vector3(0, 1.21, 2.89 + i * 0.48), Vector3(1.63, 0.18, 0.28), DARK)
	_wake(ship, 2.3, 8.9)


func _barge(ship: Node3D) -> void:
	_hull(ship, 6.2, 19.6, 0.68, false)
	for s: float in [-1, 1]:
		_art.box(Vector3(s * 2.94, 1.12, -0.65), Vector3(0.26, 0.92, 18.12), STEEL)
		_art.box(Vector3(s * 2.94, 1.59, -0.65), Vector3(0.32, 0.09, 18.14), PAINT)
		for i in 5:
			var wheel := Vector3(s * 3.12, 0.86, -7.0 + i * 3.52)
			_art.cylinder(wheel, 0.52, 0.28, DARK, Basis(Z, PI / 2))
			_art.cylinder(wheel, 0.27, 0.3, STEEL, Basis(Z, PI / 2))
		_art.box(Vector3(s * 1.27, 1.36, 0.6), Vector3(2.32, 1.38, 3.5), CANVAS)
		for z in [-0.57, 1.81]:
			_art.box(Vector3(s * 1.27, 1.39, z), Vector3(2.36, 1.42, 0.13), DARK)
	for i in 13:
		_art.box(Vector3(0, 0.703, -9.49 + i * 0.58), Vector3(5.5, 0.05, 0.545), DECK)
	_squad(Vector3(0, 0.725, -7.68), true)
	_wheelhouse(Vector3(0, 0.68, 5.84), 3.92, 3.45)
	_flag(Vector3(1.58, 2.46, 7.13), true)
	_art.cylinder(Vector3(-2.15, 1.86, 7.98), 0.43, 2.4, DARK)
	_art.cylinder(Vector3(-2.15, 2.62, 7.98), 0.45, 0.46, RUST)


func _destroyer(ship: Node3D) -> void:
	_hull(ship, 8.8, 37.4, 1.82, true)
	_gun(Vector3(0, 1.82, -11.1), 1.13, true)
	_gun(Vector3(0, 1.82, -6.52), 1.28)
	_gun(Vector3(0, 1.82, 11.95), 1.63)
	_art.box(Vector3(0, 2.85, -2.52), Vector3(5.78, 2.08, 4.55), STEEL)
	_wheelhouse(Vector3(0, 3.89, -2.82), 5.32, 3.59)
	_mast(Vector3(0, 5.65, -2.54), 5.86)
	for z in [2.12, 6.86]:
		_art.cylinder(Vector3(0, 2.39, z), 1.8, 1.16, PAINT)
		_art.cylinder(Vector3(0, 4.57, z), 1.24, 3.52, STEEL)
		_art.cylinder(Vector3(0, 5.49, z), 1.26, 0.61, IVORY)
		_art.cylinder(Vector3(0, 6.26, z), 1.31, 0.96, DARK)
		_art.cylinder(Vector3(0, 6.76, z), 0.97, 0.08, Color("11181b"))
	for s: float in [-1, 1]:
		_art.beam(Vector3(s * 3.65, 1.82, -0.21), Vector3(0, 9.48, -2.54), 0.067, DARK)
		for i in 5:
			_art.cylinder(Vector3(s * 2.9, 2.91, -4.25 + i * 0.85), 0.22, 0.11, DARK, Basis(Z, PI / 2))
			var drum := Vector3(s * 2.45, 2.27, 13.43 + i * 0.86)
			_art.cylinder(drum, 0.41, 1.64, STEEL, Basis(Z, PI / 2))
		var raft := Vector3(s * 2.89, 2.35, 4.14)
		_art.box(raft, Vector3(1.61, 1.07, 5.9), RUST)
		_art.box(raft + Y * 0.45, Vector3(1.21, 0.29, 5.52), IVORY)
		for offset in [-1.7, 1.7]:
			_art.box(raft + Z * offset, Vector3(1.68, 1.24, 0.14), DARK)
	_flag(Vector3(0, 1.82, 17.86), false)
	_wake(ship, 4.4, 18.7)


func _wheelhouse(p: Vector3, width: float, length: float) -> void:
	_art.box(p + Y * 0.55, Vector3(width, 1.11, length), PAINT)
	_art.box(p + Y * 1.38, Vector3(width - 0.02, 0.63, length - 0.02), GLASS)
	_art.box(p + Y * 1.73, Vector3(width + 0.34, 0.16, length + 0.34), IVORY)
	for s: float in [-1, 1]:
		for i in 5:
			_art.box(p + Vector3((i - 2) * (width - 0.11) / 4, 1.37, s * length * 0.49),
					Vector3(0.12, 0.63, 0.12), PAINT)
		var marker := Color("c03b29") if s < 0 else Color("3ca37c")
		_art.cylinder(p + Vector3(s * width * 0.46, 1.9, 0), 0.15, 0.21, marker)


func _mast(p: Vector3, height: float) -> void:
	_art.cylinder(p + Y * height * 0.5, 0.11, height, DARK)
	for level in [0.54, 0.83]:
		_art.box(p + Y * height * level, Vector3(height * (1.28 - level), 0.1, 0.12), STEEL)
	_art.cylinder(p + Y * height, 0.15, 0.27, IVORY)


func _gun(p: Vector3, yaw: float, main := false) -> void:
	var gun := Basis(Y, yaw)
	var pivot := p + Y * (1.66 if main else 1.13)
	var muzzle := pivot - gun.z * (5.95 if main else 1.81) + Y * (0.85 if main else 0.24)
	if main:
		_art.cylinder(p + Y * 0.39, 2.04, 0.8, DARK)
		_art.box(pivot, Vector3(3.16, 1.88, 3.37), PAINT, gun)
		_art.box(pivot + Y * 0.98, Vector3(3.29, 0.19, 3.51), STEEL, gun)
		_art.cylinder(pivot + Y * 1.12, 0.63, 0.16, DARK)
		_art.beam(pivot, muzzle, 0.38, DARK)
		_art.beam(pivot, pivot.lerp(muzzle, 0.6), 0.55, STEEL)
		_art.beam(pivot.lerp(muzzle, 0.92), muzzle, 0.49, IVORY)
	else:
		_art.cylinder(p + Y * 0.21, 1.24, 0.42, STEEL)
		_art.cylinder(p + Y * 0.75, 0.18, 0.72, DARK)
		_art.box(pivot, Vector3(0.29, 0.32, 0.93), DARK, gun)
		_art.box(pivot - gun.z * 0.34, Vector3(1.11, 0.81, 0.12), PAINT, gun)
		_art.beam(pivot, muzzle, 0.14, DARK)
		_art.box(pivot + gun.x * 0.35, Vector3(0.45, 0.37, 0.39), CANVAS, gun)


func _wake(ship: Node3D, beam: float, half_length: float) -> void:
	for s: float in [-1, 1]:
		for i in 19:
			var t := i / 18.0
			var offset := s * beam * (0.61 + t * (3.21 - t)) + 0.12 * sin(i * s * 1.64)
			var p: Vector3 = ship.transform * Vector3(offset, 0.04, half_length * (-0.72 + t * 2.58))
			var axis := ship.basis * Vector3(s * beam * (3.21 - t * 2.0), 0, half_length * 2.58)
			_crest(p, axis * 0.089, beam * (0.19 + t * 0.23), SURF)
			_crest(p + ship.basis.x * s * beam * 0.09, axis * (0.08 + 0.05 * sin(i * 4.3)), 0.29 - 0.13 * t, FOAM)
		for j in 9:
			var p := Vector3(s * beam * (0.22 + 0.04 * j), 0.035, half_length * (1.14 + j * 0.106))
			p.x += sin(j * 2.8) * 0.15
			var axis := ship.basis * Vector3(s * 0.28, 0, half_length * 0.22)
			_crest(ship.transform * p, axis, beam * 0.5, SURF)
			_crest(ship.transform * p, axis * (1.05 - j * 0.09), beam * 0.29, FOAM)


# Tapered, overlapping flecks instead of solid stripes across the water.
func _crest(p: Vector3, axis: Vector3, width: float, tint: Color) -> void:
	var edge := axis.cross(Y).normalized() * width * 0.5
	var tip := Color(tint, 0.0)
	for side: float in [-1, 1]:
		_foam.set_color(tip)
		_foam.add_vertex(p + axis * 0.5 * side)
		_foam.set_color(tint)
		_foam.add_vertex(p + edge)
		_foam.add_vertex(p - edge)


func _coast(data: Dictionary, sea: Dictionary, piers: Array[Rect2]) -> void:
	var half := int(data.size_m[0] * 0.5)
	var mouth: float = data.rivers[0].points.back()[0]
	for x in range(-half + 4, half - 4, 4):
		var z := DB.shore_z(sea, x)
		if absf(x - mouth) < data.rivers[0].width_m * 0.5 or piers.any(func(pier):
				return pier.grow(3).has_point(Vector2(x, z))):
			continue
		var p := Vector3(x, SEA + 0.032, z + 3.7 + 0.68 * sin(x * 0.22))
		var rot := Basis(Y, atan2(z - DB.shore_z(sea, x + 4), 4.0) + 0.13 * cos(x))
		_crest(p, rot.x * (6.2 + 1.7 * cos(x)), 0.51, SURF)
		_crest(p - rot.z * 0.25, rot.x * (3.44 + 2.36 * sin(x)), 0.19, FOAM)
	for beach in data.beaches:
		# Partly submerged steel obstacles flank the open ramp lane.
		for side: float in [-1, 1]:
			for i in (3 if beach.kind == "main" else 2):
				var x: float = beach.pos[0] + side * (7.5 + i * 2.1)
				var p := Vector3(x, SEA + 0.46, DB.shore_z(sea, x) + 1.35 + (i % 2) * 2.65)
				var yaw := Basis(Y, side * (0.29 + i * 0.24))
				for angle in [-0.76, 0.76]:
					_art.box(p, Vector3(0.21, 2.86, 0.21), DARK, yaw * Basis(Z, angle))
				_art.box(p, Vector3(0.23, 0.23, 2.54), STEEL, yaw)
				_art.box(p, Vector3(0.46, 0.46, 0.45), RUST, yaw)
	_art.flush(self)
