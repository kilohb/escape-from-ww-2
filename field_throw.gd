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
const SMOKE_LIMIT := 8
const CUT_WIDTH := 1.1
const FIRE_RADIUS := 2.6
const FIRE_TICK := 0.25
const FIRE_DURATION := 5.0
const REACH := {"grenade": FRAG_RANGE, "smoke": SMOKE_RANGE, "flash": 13.5, "molotov": 13.0}
var demo_mode := false
var live_grenades: Array[Vector3] = []
var smokes: Array[Dictionary] = []
var fires: Array[Dictionary] = []
var _exposure := {}
var _fire_time := 0.0
var _clouds := {}
var _serial := 0
var _smoke_mask := PackedVector4Array()
var _cut_mask := PackedVector4Array()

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
	_smoke_mask.resize(SMOKE_LIMIT)
	_cut_mask.resize(SMOKE_LIMIT)

func active_smokes() -> Array[Dictionary]:
	return smokes if demo_mode or smokes.size() <= SMOKE_LIMIT else smokes.slice(0, SMOKE_LIMIT)

func upload_smokes(shade: ShaderMaterial, feet: Vector3) -> void:
	# Use the same eight volumes for both teams, the veil and the puff meshes.
	if not demo_mode and smokes.size() > SMOKE_LIMIT:
		smokes.sort_custom(func(a, b):
			var da := feet.distance_squared_to(a.position)
			var db := feet.distance_squared_to(b.position)
			return a.get("serial", 0) < b.get("serial", 0) if da == db else da < db)
		for i in smokes.size():
			if smokes[i].has("serial"):
				_clouds[smokes[i].serial].visible = i < SMOKE_LIMIT
	_smoke_mask.fill(Vector4.ZERO)
	_cut_mask.fill(Vector4.ZERO)
	for i in mini(smokes.size(), SMOKE_LIMIT):
		var s := smokes[i]
		var p: Vector3 = s.position
		_smoke_mask[i] = Vector4(p.x, p.z, s.radius, p.y)
		_cut_mask[i] = s.get("cut", Vector4.ZERO)
	shade.set_shader_parameter("smokes", _smoke_mask)
	shade.set_shader_parameter("cuts", _cut_mask)
	shade.set_shader_parameter("eye_y", feet.y + 1.45)
	shade.set_shader_parameter("legacy_smoke", demo_mode)

# A sight ray must fit through the slot at both ends of its chord inside the sphere.
static func blocks(smoke: Dictionary, a: Vector3, b: Vector3) -> bool:
	var center: Vector3 = smoke.position
	if not smoke.has("cut"):
		var near := Geometry3D.get_closest_point_to_segment(center, a, b)
		return near.distance_squared_to(center) <= smoke.radius * smoke.radius
	var offset := a - center
	var ray := b - a
	var length := ray.length()
	var dir := ray.normalized()
	var along := -offset.dot(dir)
	var chord_sq: float = smoke.radius * smoke.radius - (offset + dir * along).length_squared()
	if chord_sq < 0:
		return false
	var half_chord := sqrt(chord_sq)
	var enter := maxf(along - half_chord, 0)
	var leave := minf(along + half_chord, length)
	if enter > leave:
		return false
	var cut: Vector4 = smoke.cut
	var normal := Vector3(cut.x, 0, cut.y)
	return maxf(absf(normal.dot(a + dir * enter) - cut.z), absf(normal.dot(a + dir * leave) - cut.z)) > cut.w

func obscured(a: Vector3, b: Vector3) -> bool:
	for smoke in active_smokes():
		if blocks(smoke, a, b):
			return true
	return false

func cut_smoke(point: Vector3, arrival: Vector3) -> void:
	if demo_mode:
		return
	var normal := Vector2(-arrival.z, arrival.x).normalized()
	if normal.is_zero_approx():
		normal = Vector2.RIGHT
	for smoke in active_smokes():
		var delta: Vector3 = smoke.position - point
		if absf(delta.y) > 0.5 or Vector2(delta.x, delta.z).length() > smoke.radius:
			continue
		if smoke.get("cut_at", INF) - smoke.remaining < 5.0:
			continue
		smoke.cut_at = smoke.remaining
		smoke.cut = Vector4(normal.x, normal.y, normal.dot(Vector2(point.x, point.z)), CUT_WIDTH)
		_update_cut(smoke)

func _update_cut(area: Dictionary) -> void:
	var elapsed: float = area.cut_at - area.remaining
	area.cut.w = CUT_WIDTH * clampf((2.5 - elapsed) / 0.5, 0.0, 1.0)
	if area.cut.w <= 0:
		area.erase("cut")
	if not area.has("serial"):
		return
	var node: Node3D = _clouds[area.serial]
	if not area.has("cut"):
		for puff in node.get_children():
			puff.material_override = null
		return
	var mat: ShaderMaterial = node.get_child(0).material_override
	if not mat:
		mat = ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = """
shader_type spatial;
uniform vec4 slot;
uniform float opacity;
varying vec2 point;
void vertex() { point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	if (abs(dot(point, slot.xy) - slot.z) <= slot.w) { discard; }
	ALBEDO = vec3(0.75, 0.79, 0.78);
	ALPHA = opacity;
}"""
		for puff in node.get_children():
			puff.material_override = mat
	mat.set_shader_parameter("slot", area.cut)
	mat.set_shader_parameter("opacity", node.get_child(0).mesh.material.albedo_color.a)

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
	if kind == "molotov":
		cylinder.top_radius = 0.055
		cylinder.height = 0.38
		cylinder.material = _paint(Color("795026"))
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
	if kind == "molotov":
		band.position.y = 0.23
		band.mesh.material = _paint(Color(2.5, 0.65, 0.08))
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
	if kind in ["grenade", "flash"]:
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
	elif kind == "molotov":
		flight.tween_callback(_ignite.bind(rest, credit))
	else:
		flight.tween_callback(_impact.bind(rest, kind, credit, rest - origin))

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
	_serial += 1
	var area := {"position": point, "radius": SMOKE_RADIUS, "remaining": SMOKE_DURATION, "serial": _serial}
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
	life.tween_callback(func():
		smokes.append(area)
		_clouds[area.serial] = cloud)
	life.tween_method(func(left):
		area.remaining = left
		if area.has("cut"):
			_update_cut(area), SMOKE_DURATION, 0.0, SMOKE_DURATION)
	life.parallel().tween_property(cloud, "scale", Vector3.ONE * 0.5, 2.0).set_delay(SMOKE_DURATION - 2.0)
	life.parallel().tween_property(mat, "albedo_color:a", 0.0, 2.0).set_delay(SMOKE_DURATION - 2.0)
	life.tween_callback(func():
		smokes.erase(area)
		_clouds.erase(area.serial)
		if smokes.size() == SMOKE_LIMIT:
			for node in _clouds.values():
				node.visible = true)
	life.tween_callback(cloud.queue_free)

func _fire_reaches(from: Vector3, point: Vector3, radius: float) -> bool:
	if absf(point.y - from.y) > 0.5 or Vector2(point.x-from.x, point.z-from.z).length_squared() > radius * radius:
		return false
	var lift := Vector3.UP * 0.22
	var ray := PhysicsRayQueryParameters3D.create(from + lift, point + lift, 1)
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _ignite(point: Vector3, credit: bool) -> void:
	var flame := Node3D.new()
	add_child(flame)
	flame.position = point
	fires.append({"position": point, "remaining": FIRE_DURATION, "credit": credit, "node": flame})
	# Anchor each small flame to the same unobstructed footprint as damage.
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.36, 0.57, 0.36)
	var mat := _paint(Color(2.2, 1.4, 0.2))
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	for i in 22:
		var offset := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * i) * (2.31 * sqrt(i / 21.0))
		if i and not _fire_reaches(point, point + offset, FIRE_RADIUS):
			continue
		var sparks := CPUParticles3D.new()
		sparks.mesh = mesh
		sparks.position = offset
		sparks.amount = 7
		sparks.lifetime = 0.63
		sparks.preprocess = 0.63
		sparks.direction = Vector3.UP
		sparks.spread = 35
		sparks.gravity = Vector3.UP
		sparks.initial_velocity_min = 0.8
		sparks.initial_velocity_max = 1.4
		sparks.scale_amount_curve = Curve.new()
		sparks.scale_amount_curve.add_point(Vector2(0, 1))
		sparks.scale_amount_curve.add_point(Vector2(1, 0))
		sparks.color_ramp = Gradient.new()
		sparks.color_ramp.colors = PackedColorArray([Color("ffde76"), Color("ff3b06"), Color("7c2015")])
		flame.add_child(sparks)

func has_fire() -> bool:
	return not fires.is_empty() or not _exposure.is_empty()

func in_fire(point: Vector3) -> bool:
	for fire in fires:
		if _fire_reaches(fire.position, point, FIRE_RADIUS):
			return true
	return false

func fire_escape(point: Vector3) -> Vector3:
	for fire in fires:
		var center: Vector3 = fire.position
		if not _fire_reaches(center, point, FIRE_RADIUS + 0.5):
			continue
		center.y = point.y
		var away := center.direction_to(point) if center != point else Vector3.BACK
		# Allow for the nav agent's 0.42 m stopping radius.
		for step in [0, 1, -1, 2, -2, 3, -3, 4]:
			var dest := center + away.rotated(Vector3.UP, step * PI / 4) * (FIRE_RADIUS + 1.0)
			if _fire_reaches(point, dest, 7) and not in_fire(dest):
				return dest
		return center + away * (FIRE_RADIUS + 1.0)
	return Vector3.INF

func tick_fire(dt: float, units: Array) -> void:
	_fire_time += dt
	while _fire_time >= FIRE_TICK - 0.00001:
		_fire_time -= FIRE_TICK
		for unit in units:
			if not unit or unit.condition not in ["ready", "stun"]:
				_exposure.erase(unit)
				continue
			var touching := false
			for fire in fires:
				if not _fire_reaches(fire.position, unit.position, FIRE_RADIUS):
					continue
				touching = true
				if unit.inventory:
					unit.inventory.on_hit()
				var heat: Dictionary = _exposure.get_or_add(unit, {"burn": 0.0})
				heat.away = 0.0
				heat.burn += FIRE_TICK
				if heat.burn >= 1.75:
					unit.down(fire.credit and unit.team == "enemy")
					_exposure.erase(unit)
				break # Overlapping zones count just once per tick.
			if not touching and _exposure.has(unit):
				_exposure[unit].away += FIRE_TICK
				if _exposure[unit].away >= 0.5:
					_exposure.erase(unit)
		for i in range(fires.size() - 1, -1, -1):
			fires[i].remaining -= FIRE_TICK
			if fires[i].remaining <= 0:
				fires[i].node.queue_free()
				fires.remove_at(i)
	if not has_fire():
		_fire_time = 0.0

func _paint(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	return mat

func _impact(point: Vector3, kind: String, credit: bool, arrival := Vector3.ZERO) -> void:
	live_grenades.erase(point)
	var flash := kind == "flash"
	if not flash:
		cut_smoke(point, arrival)
	rocket_fx(point, flash)
	burst.emit(point, kind, credit)

func rocket_fx(point: Vector3, flash := false) -> void:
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
