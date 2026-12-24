extends Node3D

signal burst(point: Vector3, kind: String)

const STEPS := 20

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

# The range has a flat floor. Preview and flight use the very same segments
# so a blocked throw ends on the near face of cover, never beyond it.
func _path(origin: Vector3, desired: Vector3) -> PackedVector3Array:
	var flat := desired - origin
	flat.y = 0.0
	var end := origin + flat.limit_length(10.0)
	end.y = 0.08
	var lift := 0.68 + 0.11 * origin.distance_to(end)
	var points := PackedVector3Array([origin])
	var query := PhysicsRayQueryParameters3D.create(origin, end, 1)
	query.hit_from_inside = true
	var space := get_world_3d().direct_space_state
	for i in range(1, STEPS + 1):
		var t := float(i) / STEPS
		query.from = points[-1]
		query.to = origin.lerp(end, t) + Vector3.UP * (4.0 * lift * t * (1.0 - t))
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			points.append(hit.position + hit.normal * 0.06)
			break
		points.append(query.to)
	return points

func landing(origin: Vector3, desired: Vector3) -> Vector3:
	return _path(origin, desired)[-1]

func launch(origin: Vector3, desired: Vector3, kind: String) -> void:
	var path := _path(origin, desired)
	var flash := kind == "flash"
	var shell := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 7
	cylinder.top_radius = 0.09
	cylinder.bottom_radius = 0.11
	cylinder.height = 0.28
	cylinder.material = _paint(Color("b5dce2") if flash else Color("404b29"))
	shell.mesh = cylinder
	add_child(shell)
	shell.position = origin
	var band := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.08, 0.18)
	box.material = _paint(Color("f8fafb") if flash else Color("ffbc4b"))
	band.mesh = box
	shell.add_child(band)
	band.position.y = 0.11
	var dt := (0.38 + minf(origin.distance_to(desired), 10.0) * 0.046) / STEPS
	var flight := shell.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i in range(1, path.size()):
		flight.tween_property(shell, "position", path[i], dt)
		flight.parallel().tween_property(shell, "rotation:x", i * 0.54, dt)
	flight.tween_callback(shell.queue_free)
	flight.tween_callback(_impact.bind(path[-1], kind))

func _paint(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	return mat

func _impact(point: Vector3, kind: String) -> void:
	var flash := kind == "flash"
	var tone := Color("c3efff") if flash else Color("ffbb52")
	var light := OmniLight3D.new()
	light.light_color = tone
	light.omni_range = 4.0
	light.light_energy = 3.0
	add_child(light)
	light.position = point + Vector3.UP * 0.6
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.24)
	fade.tween_callback(light.queue_free)
	_spray(point, tone, 0.074, 9.0, 0.38)
	_spray(point, Color("f5f7ef") if flash else Color("b79b72"), 0.27, 3.8, 0.67)
	burst.emit(point, kind)

func _spray(point: Vector3, tint: Color, width: float, speed: float, duration: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 24
	p.lifetime = duration
	p.direction = Vector3.UP
	p.spread = 86.0
	p.gravity = Vector3.DOWN * 12.0
	p.initial_velocity_min = speed * 0.48
	p.initial_velocity_max = speed
	p.angular_velocity_max = 330.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.add_point(Vector2(0, 1))
	p.scale_amount_curve.add_point(Vector2(1, 0))
	var box := BoxMesh.new()
	box.size = Vector3(width, width * 1.5, width)
	box.material = _paint(tint)
	p.mesh = box
	p.finished.connect(p.queue_free)
	add_child(p)
	p.position = point
	p.emitting = true
