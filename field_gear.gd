extends RefCounted

# Repaint only the named cloth and enamel colours from art/soldier.py.
# The head and helmet share a mesh. Reshape the enamel into a low field
# cap for recruits, leaving the face, gloves and equipment intact.
const UNIFORMS := {
	"player": ["4f6973", "47675e", "2de8cc"],
	"ally": ["576f54", "4a6242", "b8ee82"],
	"medic": ["517462", "efe2bb", "34c996"],
	"enemy": ["95533c", "783a32", "ff7244"],
}
static var _variants := {}


static func paint(soldier: Node3D, team: String, helmet: int) -> void:
	for part in soldier.find_children("*", "MeshInstance3D", true, false):
		if part.name not in [&"Helmet", &"ThighL", &"ThighR", &"ShinL", &"ShinR", &"Blouse", &"Arms"]:
			continue
		var cap: bool = part.name == &"Helmet" and helmet == 0
		var key := team + "/" + String(part.name) + ("Cap" if cap else "")
		if not part.has_meta("original_mesh"):
			part.set_meta("original_mesh", part.mesh)
		if not _variants.has(key):
			_variants[key] = _recolor(part.get_meta("original_mesh"), team, cap)
		part.mesh = _variants[key]


static func _recolor(original: ArrayMesh, team: String, cap: bool) -> ArrayMesh:
	var palette: Array = UNIFORMS[team]
	var coat := Color(palette[0]).srgb_to_linear()
	var shell := Color(palette[1]).srgb_to_linear()
	var stripe := Color(palette[2]).srgb_to_linear()
	var data := original.surface_get_arrays(0)
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for j in colors.size():
		# GLB stores linear vertex colours quantized to eight bits.
		var pigment := colors[j].to_html(false)
		match pigment:
			"13242b": colors[j] = coat
			"243a40": colors[j] = coat.lightened(0.075)
			"081116": colors[j] = coat.darkened(0.52)
			"10221c": colors[j] = coat if cap and team != "medic" else shell
			"172a22": colors[j] = shell.lightened(0.055)
			"041314": colors[j] = shell.darkened(0.42)
			"06cd99": colors[j] = stripe
			"ffcd71":
				if vertices[j].y > 0.53 and team != "player":
					colors[j] = stripe if team != "medic" else shell
		if cap and (vertices[j].y > 0.44 or pigment in ["030507", "172a22", "10221c", "06cd99", "041314"]):
			vertices[j].y = 0.35 + (vertices[j].y - 0.30) * 0.43
			vertices[j].x *= 0.87
			vertices[j].z *= 0.91
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, original.surface_get_material(0))
	return mesh


static func _box(parent: Node3D, pos: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var block := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	block.size = size
	block.material = mat
	part.mesh = block
	parent.add_child(part)
	part.position = pos
	return part


static func _cross(parent: Node3D, at: Vector3, color: Color) -> void:
	_box(parent, at, Vector3(0.26, 0.024, 0.082), color)
	_box(parent, at, Vector3(0.082, 0.026, 0.26), color)


static func weapon_detail(gun: Node3D, role: String) -> Node3D:
	if role in ["rifle", "smg"]:
		return null
	if role == "sniper":
		return _scope(gun)
	var part := Node3D.new()
	var steel := Color("354044")
	var wood := Color("94532d")
	if role == "pistol":
		gun.get_parent().add_child(part)
		part.name = "Pistol"
		part.position = gun.position
		_box(part, Vector3(0, -0.10, -0.11), Vector3(0.09, 0.24, 0.115), wood).rotation.x = -0.42
		_box(part, Vector3(0, 0, -0.20), Vector3(0.11, 0.10, 0.29), steel)
		_box(part, Vector3(0, 0.05, -0.11), Vector3(0.13, 0.06, 0.09), steel)
		_tube(part, -0.41, 0.036, 0.22, steel)
		var tip := Node3D.new()
		part.add_child(tip)
		tip.name = "PistolMuzzle"
		tip.position.z = -0.52
		return part
	gun.add_child(part)
	match role:
		"semi":
			_box(part, Vector3(0, -0.115, -0.15), Vector3(0.11, 0.19, 0.15), steel)
			_box(part, Vector3(0, 0.025, -0.30), Vector3(0.15, 0.10, 0.42), steel)
		"shotgun":
			_tube(part, -0.57, 0.061, 0.72, steel)
			_box(part, Vector3(0, -0.06, -0.43), Vector3(0.17, 0.14, 0.30), wood)
			for i in 4:
				_box(part, Vector3(0, -0.06, -0.35 - i * 0.055), Vector3(0.18, 0.15, 0.018), Color("623b24"))
		"lmg":
			_box(part, Vector3(-0.12, -0.08, -0.17), Vector3(0.24, 0.21, 0.18), Color("556044"))
			for side in [-1, 1]:
				_box(part, Vector3(side * 0.10, -0.13, -0.56), Vector3(0.035, 0.35, 0.033), steel).rotation.z = side * 0.6
	return part


static func _scope(rifle: Node3D) -> Node3D:
	# The rifle pivot is the chamber. Forward is local -Z along the barrel.
	var optic := Node3D.new()
	optic.name = "Scope"
	rifle.add_child(optic)
	optic.position = Vector3(0, 0.148, -0.295)
	var steel := Color("48534f")
	var black := Color("242d2e")
	_tube(optic, 0.0, 0.040, 0.48, black)
	for z in [-0.12, 0.09]:
		_box(optic, Vector3(0, -0.071, z), Vector3(0.061, 0.082, 0.057), steel)
		_tube(optic, z, 0.052, 0.042, steel)
	_box(optic, Vector3(0, 0.048, -0.03), Vector3(0.065, 0.061, 0.071), steel)
	_tube(optic, 0.213, 0.055, 0.090, black)
	_tube(optic, -0.214, 0.064, 0.111, steel)
	_tube(optic, -0.270, 0.051, 0.004, Color("427071"))
	return optic


static func _tube(parent: Node3D, z: float, radius: float, length: float, tint: Color) -> void:
	var part := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.radial_segments = 10
	tube.rings = 0
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = length
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	tube.material = mat
	part.mesh = tube
	part.rotation.x = -PI * 0.5
	part.position.z = z
	parent.add_child(part)


static func armor(body: Node3D, head: Node3D, team: String, helmet: int, vest: int) -> void:
	for part in [body, head]:
		var old: Node3D = part.get_node_or_null("Equipment")
		if old:
			part.remove_child(old)
			old.queue_free()
	var hat := Node3D.new()
	hat.name = "Equipment"
	head.add_child(hat)
	if team == "medic":
		_cross(hat, Vector3(-0.035, 0.64 if helmet else 0.51, -0.05), Color("008369"))
	if helmet == 0:
		_box(hat, Vector3(-0.035, 0.365, -0.42), Vector3(0.42, 0.038, 0.2), Color("403936"))
	if helmet >= 2:
		for side in [-1, 1]:
			_box(hat, Vector3(0.337 * side - 0.035, 0.275, -0.035), Vector3(0.084, 0.21, 0.22), Color("353e3d"))
	if vest < 1:
		return
	var plate := Node3D.new()
	plate.name = "Equipment"
	body.add_child(plate)
	_box(plate, Vector3(0, 0.38, -0.236), Vector3(0.5, 0.31, 0.086), Color("384043"))
	for side in [-1, 1]:
		_box(plate, Vector3(0.285 * side, 0.39, 0), Vector3(0.09, 0.32, 0.39), Color("414f4c"))
	_box(plate, Vector3(0, 0.35, 0.451), Vector3(0.22, 0.196, 0.036), Color("384043"))
	for i in mini(vest, 2):
		_box(plate, Vector3(0, 0.305 + 0.092 * i, 0.472), Vector3(0.17, 0.054, 0.018), Color("ffcd7e"))


# The imported Arms mesh has both hands fixed on the gun. These two hinged
# sleeves let the player put a palm on either side of the same railing.
static func vault_arm(parent: Node3D, side: float, uniform: Array) -> Node3D:
	var arm := Node3D.new()
	parent.add_child(arm)
	for j in 2:
		var sleeve := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.radial_segments = 8
		tube.rings = 0
		tube.top_radius = 0.119 if j == 0 else 0.102
		tube.bottom_radius = 0.102 if j == 0 else 0.09
		tube.height = 1.0
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color(uniform[0]).lightened(j * 0.14)
		tube.material = cloth
		sleeve.mesh = tube
		arm.add_child(sleeve)
	_box(arm.get_child(0), Vector3(0,0.34,0), Vector3(0.208,0.077,0.21), Color(uniform[2]))
	_box(arm.get_child(1), Vector3(0,-0.28,0), Vector3(0.185,0.19,0.184), Color("344b54"))
	var palm := Node3D.new()
	arm.add_child(palm)
	_box(palm, Vector3.ZERO, Vector3(0.152,0.115,0.21), Color("81472d"))
	_box(palm, Vector3(-0.078*side,0.01,0.01), Vector3(0.06,0.078,0.13), Color("b66f3b"))
	return arm


static func hand_item(arms: Node3D, id: String) -> Node3D:
	var held := Node3D.new()
	arms.add_child(held)
	held.position = Vector3(0.115, 0.032, -0.436)
	match id:
		"medkit":
			_box(held, Vector3.ZERO, Vector3(0.42, 0.212, 0.33), Color("1a7561"))
			_box(held, Vector3(0, 0.068, 0), Vector3(0.427, 0.029, 0.34), Color("3fab85"))
			_cross(held, Vector3(0, 0.115, 0), Color("ffefd3"))
		"faust", "at3_disp":
			for i in (3 if id == "at3_disp" else 1):
				var offset := Vector3((i%2)*0.13, (i/2)*0.13, 0)
				_box(held, offset, Vector3(.12,.12,1.04), Color("626438"))
				_box(held, offset + Vector3(0,0,-.53), Vector3(.13,.13,.13), Color("c8a14a"))
		"armor_repair_kit":
			_box(held, Vector3.ZERO, Vector3(.34,.16,.29), Color("627688"))
			_box(held, Vector3(0,.08,0), Vector3(.1,.02,.30), Color("d6a751"))
		"molotov":
			_box(held, Vector3.ZERO, Vector3(.14,.27,.14), Color("7e5224"))
			_box(held, Vector3(0,.18,0), Vector3(.06,.12,.06), Color("4c351e"))
			_box(held, Vector3(0,.27,0), Vector3(.06,.07,.07), Color("ff9b41"))
		"grenade", "flash", "smoke":
			var shell := MeshInstance3D.new()
			var can := CylinderMesh.new()
			can.top_radius = 0.097
			can.bottom_radius = 0.105
			can.height = 0.23
			can.radial_segments = 8
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("546133") if id == "grenade" else Color("b5dce2")
			can.material = mat
			shell.mesh = can
			held.add_child(shell)
			_box(held, Vector3(0.023, 0.14, 0), Vector3(0.14, 0.056, 0.076), Color("ffbc4b") if id == "grenade" else Color("f8fafb"))
			_box(held, Vector3(0.098, 0.046, 0), Vector3(0.029, 0.167, 0.055), Color("92a6a3"))
	return held
