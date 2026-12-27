extends Node3D

# Layer 1 stops shots and movement. Layer 2 belongs to the steel targets.
# The low boundary and the target bases block walking on layer 4 only.
const PLACES := [
	Vector3(-8.8, 0, -5.5), Vector3(-3.4, 0, -6.5), Vector3(0, 0, -3.6),
	Vector3(5.3, 0, -7), Vector3(8.5, 0, -1.1)
]
const LONG_DISTANCES := [10, 15, 20, 25, 35]
const LONG_X := [-1.9, -5.6, 0.0, 5.0, 3.0]
const DRILL_CENTRE := Vector3(0, 0, -10)
const DRILL_HALF_SIZE := 36.0
const STEEL := Color("293938")
const RUST := Color("91452d")
const RED := Color("e24f2f")
const SHELL := Color("fff1ce")
var plates: Array[StaticBody3D] = []
var rails: Array[MeshInstance3D] = []
var signs: Array[Node3D] = []
var materials := {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 1939
	var vehicle := _body(Vector3(-7.6, 0, 3.3))
	vehicle.set_meta("vehicle_damage", 0)
	vehicle.rotation.y = -0.22
	vehicle.add_child(preload("res://assets/tank.glb").instantiate())
	for mesh in vehicle.find_children("*", "MeshInstance3D", true, false):
		var steel := mesh.get_active_material(0) as StandardMaterial3D
		if steel:
			steel.vertex_color_use_as_albedo = true
			steel.vertex_color_is_srgb = false
	_box_collision(vehicle, Vector3(2.26, 1.32, 4.22), Vector3(0, 0.66, 0))
	_box_collision(vehicle, Vector3(1.45, 0.68, 1.65), Vector3(0, 1.62, -0.1))
	_parapet(Vector3(0, 0, 1.3), 4.6, true)
	_parapet(Vector3(5, 0, -2), 3.2, false)
	_parapet(Vector3(-5.6, 0, -3.9), 2.8, false)
	for pos: Vector3 in [Vector3(10,0,-13), Vector3(-13,0,-27), Vector3(-18,0,5), Vector3(17,0,15)]:
		_parapet(pos, 3.4, true)
	for pos: Vector3 in [Vector3(-11,0,-16), Vector3(16,0,-29), Vector3(24,0,-7), Vector3(-4,0,17)]:
		_parapet(pos, 4.6, false)
	for p in PLACES:
		_target(p)
	for side in [-DRILL_HALF_SIZE, DRILL_HALF_SIZE]:
		var span := DRILL_HALF_SIZE * 2 + 0.36
		_box_collision(_body(DRILL_CENTRE + Vector3.RIGHT * side, 4), Vector3(0.36, 4, span))
		_box_collision(_body(DRILL_CENTRE + Vector3.BACK * side, 4), Vector3(span, 4, 0.36))

func _body(pos: Vector3, layer := 1) -> StaticBody3D:
	var node := StaticBody3D.new()
	node.collision_layer = layer
	add_child(node)
	node.position = pos
	return node

func _box_collision(node: Node3D, size: Vector3, offset := Vector3.ZERO) -> void:
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	node.add_child(hit)
	hit.position = offset

func _piece(parent: Node3D, mesh: Mesh, p: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.85
		materials[tint] = mat
	part.material_override = materials[tint]
	parent.add_child(part)
	part.position = p
	return part

func _box(parent: Node3D, size: Vector3, p: Vector3, tint: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _piece(parent, shape, p, tint)

func _parapet(p: Vector3, width: float, bags: bool) -> void:
	var wall := _body(p)
	wall.add_to_group("vault_fence")
	_box_collision(wall, Vector3(width, 1.13, 0.65), Vector3(0, 0.565, 0))
	var tint := Color("a99365") if bags else Color("837b67")
	_box(wall, Vector3(width - 0.18, 1.025, 0.31 if bags else 0.54), Vector3(0, 0.517, 0), tint.darkened(0.31))
	for row in range(4):
		var cols := roundi(width / 0.82) + row % 2
		var stride := width / cols
		for i in range(cols):
			var center := Vector3((i + 0.5) * stride - width * 0.5, 0.149 + row * 0.28, 0)
			var shade := tint.lightened(rng.randf_range(-0.12, 0.13))
			var block: MeshInstance3D
			if bags:
				var cushion := SphereMesh.new()
				cushion.radial_segments = 10
				cushion.rings = 5
				cushion.radius = 0.5
				cushion.height = 1
				block = _piece(wall, cushion, center, shade)
				block.scale = Vector3(stride * 1.28, 0.385, 0.78)
			else:
				block = _box(wall, Vector3(stride - 0.018, 0.266, 0.68), center, shade)
			block.rotation.y = rng.randf_range(-0.067, 0.067)
	for end in [-1, 1]:
		var x: float = (width / 2 - 0.085) * end
		_box(wall, Vector3(0.12, 1.16, 0.12), Vector3(x, 0.58, 0.36), Color("64482e"))
		_box(wall, Vector3(0.13, 0.13, 0.13), Vector3(x, 1.07, 0.36), SHELL)

func _target(p: Vector3) -> void:
	var foundation := _body(p, 4)
	_box_collision(foundation, Vector3(1.2, 1.9, 0.62), Vector3(0, 0.95, 0))
	var rail := _box(foundation, Vector3(3.6,0.08,0.28), Vector3(0,0.052,0), STEEL)
	rails.append(rail)
	rail.hide()
	var base := Node3D.new()
	foundation.add_child(base)
	_box(base, Vector3(1.3, 0.17, 0.67), Vector3(0, 0.1, 0), STEEL)
	for x in [-0.46, 0.46]:
		_box(base, Vector3(0.15, 0.21, 0.75), Vector3(x, 0.12, 0), RUST)
		_box(base, Vector3(0.12, 0.065, 0.76), Vector3(x, 0.207, 0), Color("ffc662"))
	var arm := Node3D.new()
	base.add_child(arm)
	arm.position.y = 0.17
	_box(arm, Vector3(0.16, 1.2, 0.14), Vector3(0, 0.6, 0), STEEL)
	var plate := StaticBody3D.new()
	arm.add_child(plate)
	plate.position = Vector3(0, 1.12, 0)
	plate.rotation.x = -0.42
	plate.collision_layer = 2
	var hit := CollisionShape3D.new()
	var disk := CylinderShape3D.new()
	disk.radius = 0.68
	disk.height = 0.18
	hit.shape = disk
	plate.add_child(hit)
	hit.rotation.x = PI / 2
	for i in range(5):
		var ring := CylinderMesh.new()
		ring.radial_segments = 32
		ring.rings = 1
		ring.top_radius = [0.68, 0.61, 0.51, 0.365, 0.19][i]
		ring.bottom_radius = ring.top_radius
		ring.height = 0.13 if i == 0 else 0.014
		var z := 0.0 if i == 0 else 0.064 + 0.011 * i
		var face := _piece(plate, ring, Vector3(0, 0, z), [STEEL, SHELL, RED, SHELL, RED][i])
		face.rotation.x = PI / 2
	plates.append(plate)
	var signboard := _box(foundation, Vector3(1.64, 0.08, 0.76), Vector3(0, 0.20, 0.93), STEEL)
	signboard.rotation.x = 0.44
	var label := Label3D.new()
	label.text = "%d m" % LONG_DISTANCES[signs.size()]
	label.rotation.x = -PI * 0.5
	label.position.y = 0.05
	label.font_size = 52
	label.pixel_size = 0.0105
	label.outline_size = 0
	label.modulate = SHELL
	signboard.add_child(label)
	signboard.hide()
	signs.append(signboard)

func set_long_range(enabled: bool) -> void:
	for i in rails.size():
		# Stagger the targets, preserving the distance from the firing position.
		var x: float = LONG_X[i]
		var radius: float = LONG_DISTANCES[i]
		var z := 3.65 - sqrt(radius * radius - x * x)
		rails[i].get_parent().position = Vector3(x, 0, z) if enabled else PLACES[i]
		signs[i].visible = enabled

func enable_targets(enabled: bool) -> void:
	for i in plates.size():
		var base := rails[i].get_parent() as StaticBody3D
		base.visible = enabled
		base.collision_layer = 4 if enabled else 0
		plates[i].collision_layer = 2 if enabled else 0

func set_swing(t: float, moving: bool) -> void:
	for i in plates.size():
		var base := plates[i].get_parent().get_parent() as Node3D
		var shift := sin(t * (0.96 + i * 0.14) + i) * 1.2 if moving else 0.0
		base.position.x = shift

func knock(plate: StaticBody3D) -> void:
	plate.collision_layer = 0
	var arm := plate.get_parent() as Node3D
	var drop := create_tween().bind_node(arm)
	plate.set_meta("drop", drop)
	drop.tween_property(arm, "rotation:x", -1.28, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func reset(moving: bool) -> void:
	for prop in get_children():
		if prop.has_meta("vehicle_damage"):
			prop.set_meta("vehicle_damage", 0)
	for rail in rails:
		rail.visible = moving
		var collider := rail.get_parent().get_child(0) as CollisionShape3D
		collider.shape.size.x = 3.6 if moving else 1.2
	for plate in plates:
		if plate.has_meta("drop"):
			plate.get_meta("drop").kill()
			plate.remove_meta("drop")
		plate.get_parent().rotation.x = 0
		plate.collision_layer = 2
