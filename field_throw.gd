extends Node3D

signal landed(point: Vector3, shell: MeshInstance3D)
signal smoking(point: Vector3)
signal burst(point: Vector3, kind: String, credit: bool)

const STEPS := 20
const FRAG_RANGE := 16.0
const FRAG_RADIUS := 3.5
const FLASH_RADIUS := 4.1
const FLASH_FUSE := 0.5
const FUSE := 1.2
const SMOKE_RANGE := 18.0
const SMOKE_RADIUS := 4.5
const SMOKE_DURATION := 11.0
const SMOKE_PENALTY := 0.25
const REACH := {"grenade": FRAG_RANGE, "smoke": SMOKE_RANGE, "flash": 13.5}
var live_grenades: Array[Vector3] = []
var smokes: Array[Dictionary] = []

static func blast_distance(offset: Vector3) -> float:
	# Trim float32 position noise so a throw exactly on a radius stays inside.
	return roundf(offset.length() * 10000) / 10000

static func blast_safe(offset: Vector3, flash := false, down := false) -> bool:
	var distance := blast_distance(offset)
	if flash:
		return distance > (2.5 if down else FLASH_RADIUS)
	# Leave half a metre of running room on the same level, not between floors.
	return absf(offset.y) > FRAG_RADIUS or distance > 4.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

func obscured(a: Vector3, b: Vector3) -> bool:
	for smoke in smokes:
		var near := Geometry3D.get_closest_point_to_segment(smoke.position, a, b)
		if near.distance_squared_to(smoke.position) <= smoke.radius * smoke.radius:
			return true
	return false

# Preview and flight use the very same segments
# so a blocked throw ends on the near face of cover, never beyond it.
func _path(origin: Vector3, desired: Vector3, kind: String) -> PackedVector3Array:
	var frag := kind == "grenade"
	var flat := desired - origin
	flat.y = 0.0
	var raised := desired.y > 0.5 and flat.length() <= float(REACH[kind])
	flat = flat.limit_length(REACH[kind])
	var end := origin + flat
	end.y = (desired.y if raised else 0.0) + (0.11 if frag else 0.08)
	# Reserve the final five percent of travel for two diminishing skips.
	# On a deck lob over the parapet and bounce in place.
	var touch := end - flat * 0.05 if frag and not raised else end
	var lift := 0.68 + 0.11 * origin.distance_to(end)
	if raised:
		lift = maxf(lift, flat.length() * 0.5)
	var points := PackedVector3Array([origin])
	var query := PhysicsRayQueryParameters3D.create(origin, end, 1)
	query.hit_from_inside = true
	var space := get_world_3d().direct_space_state
	for i in range(1, STEPS + 1):
		var t := float(i) / STEPS
		query.from = points[-1]
		query.to = origin.lerp(touch, t) + Vector3.UP * (4.0 * lift * t * (1.0 - t))
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			points.append(hit.position + hit.normal * (0.11 if frag else 0.06))
			# Drop along the near face instead of hanging in mid-air after a wall hit.
			query.from = points[-1]
			query.to = Vector3(query.from.x, 0.11, query.from.z)
			var floor_hit := space.intersect_ray(query)
			end = floor_hit.position + Vector3.UP * 0.11 if floor_hit else query.to
			if points[-1].y > end.y + 0.01:
				points.append(end)
			else:
				end = points[-1]
			break
		points.append(query.to)
	if frag:
		query.from = points[-1]
		query.to = end
		points.append(end if query.from == end or space.intersect_ray(query).is_empty() else query.from)
	return points

func landing(origin: Vector3, desired: Vector3, kind := "grenade") -> Vector3:
	return _path(origin, desired, kind)[-1]

func launch(origin: Vector3, desired: Vector3, kind: String, credit := true) -> void:
	var path := _path(origin, desired, kind)
	var frag := kind == "grenade"
	var shell := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 7
	cylinder.top_radius = 0.09
	cylinder.bottom_radius = 0.11
	cylinder.height = 0.28
	cylinder.material = _paint(Color("404b29") if frag else Color("b5dce2"))
	shell.mesh = cylinder
	add_child(shell)
	shell.position = origin
	var band := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.08, 0.18)
	box.material = _paint(Color("ffbc4b") if frag else Color("f8fafb"))
	band.mesh = box
	shell.add_child(band)
	band.position.y = 0.11
	var dt := (0.38 + minf(origin.distance_to(desired), REACH[kind]) * 0.046) / STEPS
	var flight := shell.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var touch := path.size() - (2 if frag else 1)
	for i in range(1, touch + 1):
		var duration := dt
		if i == touch and path[i-1].y - path[i].y > 0.6:
			duration = sqrt(2.0 * (path[i-1].y - path[i].y) / 9.81)
		flight.tween_property(shell, "position", path[i], duration)
		flight.parallel().tween_property(shell, "rotation:x", i * 0.54, duration)
	var rest := path[-1]
	if kind != "smoke":
		flight.tween_callback(_land.bind(shell, band, rest))
	if frag:
		var delay := FUSE
		var start := path[touch]
		for half_time: float in [0.21, 0.12]:
			var stop := start.lerp(rest, 0.72) if half_time > 0.15 else rest
			var peak := start.lerp(stop, 0.5) + Vector3.UP * (4.905 * half_time * half_time)
			flight.tween_property(shell, "position", peak, half_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			flight.tween_property(shell, "position", stop, half_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			start = stop
			delay -= 2.0 * half_time
		flight.tween_interval(delay)
	elif kind == "flash":
		flight.tween_interval(FLASH_FUSE)
	flight.tween_callback(shell.queue_free)
	if kind == "smoke":
		flight.tween_callback(_smoke.bind(rest))
	else:
		flight.tween_callback(_impact.bind(rest, kind, credit))

func _land(shell: MeshInstance3D, band: MeshInstance3D, rest: Vector3) -> void:
	live_grenades.append(rest)
	landed.emit(rest, shell)
	# Pulse the existing metal cap above the shell until detonation.
	shell.rotation.x = 0
	band.mesh.material.albedo_color = Color(2.5, 2.2, 1.5)
	band.scale = Vector3.ONE * 1.5
	var blink := band.create_tween().set_loops()
	blink.tween_property(band, "scale", Vector3.ONE * 0.25, 0.12)
	blink.tween_property(band, "scale", Vector3.ONE * 1.5, 0.10)

func _smoke(point: Vector3) -> void:
	smoking.emit(point)
	var area := {"position": point, "radius": SMOKE_RADIUS, "remaining": SMOKE_DURATION}
	var cloud := Node3D.new()
	add_child(cloud)
	cloud.position = point
	var mat := _paint(Color("e1e5e4", 0.58))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh := SphereMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = mat
	for i in 6:
		var puff := MeshInstance3D.new()
		puff.mesh = mesh
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rim := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 5)
		puff.position = rim * 2.15 + Vector3.UP * (0.9 + 0.45 * (i % 2)) if i else Vector3.UP * 1.7
		puff.scale = Vector3.ONE * (SMOKE_RADIUS if i else 5.6)
		cloud.add_child(puff)
	# Bloom first, then block sight for the full eleven seconds, including the fade.
	cloud.scale = Vector3.ONE * 0.05
	var life := cloud.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	life.tween_property(cloud, "scale", Vector3.ONE, 1.0).set_trans(Tween.TRANS_SINE)
	life.tween_callback(func(): smokes.append(area))
	life.tween_method(func(left): area.remaining = left, SMOKE_DURATION, 0.0, SMOKE_DURATION)
	life.parallel().tween_property(cloud, "scale", Vector3.ONE * 0.5, 2.0).set_delay(SMOKE_DURATION - 2.0)
	life.parallel().tween_property(mat, "albedo_color:a", 0.0, 2.0).set_delay(SMOKE_DURATION - 2.0)
	life.tween_callback(func(): smokes.erase(area))
	life.tween_callback(cloud.queue_free)

func _paint(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	return mat

func _impact(point: Vector3, kind: String, credit: bool) -> void:
	live_grenades.erase(point)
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
	if not flash:
		_spray(point, Color("756b5a"), 0.6, 2.4, 1.25, true)
	burst.emit(point, kind, credit)

func _spray(point: Vector3, tint: Color, width: float, speed: float, duration: float, dust := false) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 24
	p.lifetime = duration
	p.direction = Vector3.UP
	p.spread = 86.0
	p.gravity = Vector3.UP * 0.4 if dust else Vector3.DOWN * 12.0
	p.initial_velocity_min = speed * 0.48
	p.initial_velocity_max = speed
	p.angular_velocity_max = 330.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	p.scale_amount_curve = Curve.new()
	var mat := _paint(tint)
	if dust:
		p.scale_amount_curve.add_point(Vector2(0, 0.2))
		p.scale_amount_curve.add_point(Vector2(1, 1))
		var cloud := SphereMesh.new()
		cloud.radial_segments = 8
		cloud.rings = 4
		cloud.radius = width
		cloud.height = width * 1.4
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		p.color_ramp = Gradient.new()
		p.color_ramp.colors = PackedColorArray([Color(1,1,1,0.55), Color(1,1,1,0)])
		cloud.material = mat
		p.mesh = cloud
	else:
		p.scale_amount_curve.add_point(Vector2(0, 1))
		p.scale_amount_curve.add_point(Vector2(1, 0))
		var box := BoxMesh.new()
		box.size = Vector3(width, width * 1.5, width)
		box.material = mat
		p.mesh = box
	p.finished.connect(p.queue_free)
	# One-shot particles can emit as soon as they enter the tree.
	p.position = point
	add_child(p)
	p.emitting = true
