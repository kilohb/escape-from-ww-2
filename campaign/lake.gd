extends MeshInstance3D

## Only the swimmable lake needs transmission and a moving contact history.
## Positions are world-space so the wake stays behind on turns and on exit.
const WATER := preload("res://campaign/lake.gdshader")
const CONTACTS := 14
const LIFETIME := 2.35
var _paint := ShaderMaterial.new()
var _hits := PackedVector4Array()
var _next := 0
var _palms := Vector2.ZERO
var _area: Rect2
var _active := false
var _life := 0.0
var _stride := 0.0
var _spray := MultiMesh.new()


func prepare(area: Rect2, level: float, depths: Texture2D) -> void:
	_area = area
	var water := PlaneMesh.new()
	water.size = area.size
	water.subdivide_width = ceili(area.size.x / 1.3)
	water.subdivide_depth = ceili(area.size.y / 1.3)
	mesh = water
	position = Vector3(area.get_center().x, level, area.get_center().y)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = WATER
	_paint.set_shader_parameter("bathymetry", depths)
	material_override = _paint
	_hits.resize(CONTACTS)
	var drop := SphereMesh.new()
	drop.radial_segments = 5
	drop.rings = 2
	var mist := StandardMaterial3D.new()
	mist.albedo_color = Color("d2eef2")
	drop.material = mist
	_spray.transform_format = MultiMesh.TRANSFORM_3D
	_spray.mesh = drop
	_spray.instance_count = 24
	_spray.visible_instance_count = 0
	var drops := MultiMeshInstance3D.new()
	drops.multimesh = _spray
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)


func _impact(p: Vector3, force: float) -> void:
	_hits[_next] = Vector4(p.x,p.z,0,force)
	_next = (_next + 1) % CONTACTS
	_life = LIFETIME


func follow(scout, walking: bool, dt: float) -> void:
	if not _active and _life <= 0.0 and (not walking or not (scout.swimming or scout.wet)):
		return
	var foot: Vector3 = scout.get_global_transform_interpolated().origin
	var touching: bool = walking and (scout.swimming or scout.wet) and _area.has_point(Vector2(foot.x,foot.z))
	if not touching and not _active and _life <= 0.0:
		return
	_life = maxf(0, _life - dt)
	for i in CONTACTS:
		_hits[i].z += dt
		if _hits[i].z >= LIFETIME:
			_hits[i].w = 0.0
	var body := Vector4(foot.x, foot.z, 0, 0)
	if touching:
		var speed: float = scout.velocity.length()
		body.z = minf(speed * 0.5, 1.0)
		body.w = clampf(position.y - foot.y, 0.0, 1.0)
		if scout.swimming:
			for j in 2:
				var hand: Vector3 = scout.avatar.swim_hand(j)
				var offset := hand.y - position.y
				if _palms[j] > 0.0 and offset <= 0.0:
					_impact(hand, 0.37 + 0.63 * body.z)
				_palms[j] = offset
			# Negative impulses mark the submerged kick, without airborne drops.
			_stride += speed * dt
			if _stride >= 0.52:
				_impact(foot + scout.avatar.global_basis.z * 0.83, -0.57)
				_stride = 0.0
		else:
			_palms = Vector2.ZERO
			_stride += speed * dt
			if _stride >= 1.04:
				_impact(foot, 0.54)
				_stride = 0.0
	else:
		_palms = Vector2.ZERO
		_stride = 0.0
	_active = touching
	_paint.set_shader_parameter("body", body)
	_paint.set_shader_parameter("contacts", _hits)
	_paint.set_shader_parameter("ripples", _life > 0.0)
	_droplets()


# Small arcs above each hand. Their underwater continuation is drawn by the lake.
func _droplets() -> void:
	var n := 0
	for hit in _hits:
		if hit.w < 0.45 or hit.z > 0.53:
			continue
		for i in 7:
			var t := hit.z
			var height := t * (hit.w * (1.92 + 0.62*sin(7.9*i)) - 4.905*t)
			if height <= 0:
				continue
			var angle := i*2.4 + hit.x
			var origin := Vector3(hit.x, position.y+height, hit.y) - position
			var radius := 0.092 + t * (0.79 + 0.44*cos(i*5.4))
			origin += Vector3(sin(angle),0,cos(angle)) * radius
			var size := Vector3(0.063,0.095,0.063) * (0.83 + sin(angle)*0.23)
			_spray.set_instance_transform(n, Transform3D(Basis.from_scale(size),origin))
			n += 1
			if n == _spray.instance_count:
				break
		if n == _spray.instance_count:
			break
	_spray.visible_instance_count = n
