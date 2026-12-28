extends Node3D

const Terrain := preload("res://campaign/terrain.gd")
const Landscape := preload("res://campaign/landscape.gd")
const Landmarks := preload("res://campaign/landmarks.gd")
const Districts := preload("res://campaign/districts.gd")
const DISTRICTS := {
	"poland_1939": preload("res://campaign/poland.gd"),
	"norway_1940": preload("res://campaign/norway.gd"),
	"stalingrad_1942": preload("res://campaign/stalingrad.gd")
}
const RADIUS := 0.34
const SOLID_HEIGHT := 132.0
const LANDING_MARGIN := 0.8

var ground := Terrain.new()
var landscape := Landscape.new()
var landmarks := Landmarks.new()
var forts := preload("res://campaign/fortifications.gd").new()
var naval := preload("res://campaign/naval.gd").new()
var battlefields := preload("res://campaign/battlefields.gd").new()
var city: Districts
var tramway := preload("res://campaign/tramway.gd").new()
var emplacements: Array[Dictionary] = []
var zone_combat_data: Dictionary = {}
var solids := Node3D.new()
var blockers: Array[Rect2] = []
var sun := DirectionalLight3D.new()
var weather: GPUParticles3D
var indoors := false
var _cells := {}
var _vaults := {}


func build(data: Dictionary, skirmish := false) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ground.name = "Terrain"
	landscape.name = "Landscape"
	landmarks.name = "Landmarks"
	solids.name = "GroundCollision"
	add_child(ground)
	add_child(landmarks)
	add_child(landscape)
	add_child(solids)
	add_child(forts)
	add_child(naval)
	ground.prepare(data)
	landmarks.build(data,ground)
	ground.piers = landmarks.piers
	city = DISTRICTS[data.id].new()
	add_child(city)
	forts.build(data,ground,landmarks,city.footprints,skirmish)
	ground.disturb(forts.footprints)
	naval.build(data,ground,landmarks)
	add_child(tramway)
	tramway.build(data,ground,landmarks,forts)
	city.build(data,ground,landmarks,forts,tramway)
	add_child(battlefields)
	battlefields.build(data,ground,landmarks,forts,city,tramway)
	city.finish_layout()
	for fire in battlefields.fires:
		_burning_wreck(fire)
	ground.finish(data,city,landmarks.yards)
	landscape.build(data,ground,landmarks.piers,forts.footprints + city.footprints + tramway.footprints)
	var detail := preload("res://campaign/ground_detail.gd").new()
	add_child(detail)
	detail.build(ground,city,city.vaults+landmarks.vaults,forts.footprints)
	blockers = ground.blockers + landmarks.blockers + landscape.blockers + forts.blockers + city.blockers + tramway.blockers + battlefields.roadblocks
	for area in ground.deep_water:
		var water: Array[Rect2] = [area]
		for pier in landmarks.piers:
			water = _subtract(water, pier)
		blockers.append_array(water)
	for fence in city.vaults + landmarks.vaults + forts.vaults + landscape.vaults + ground.bridge_rails:
		_vaults[fence] = true
	_install_solids()
	emplacements.append_array(forts.emplacements)
	emplacements.append_array(landmarks.emplacements)
	for item in emplacements:
		# Craters and trenches settle after the fortifications have been placed.
		var seat: Vector3 = item.seat_pos
		if item.has("deck"):
			seat.y = item.deck.base_y + item.deck.height
		else:
			seat.y = ground.height_at(Vector2(seat.x,seat.z))
		item.seat_pos = seat
	zone_combat_data = preload("res://campaign/zone_combat.gd").build(self,data)
	_lighting(data.weather)
	if data.weather in ["ash", "snow"]:
		_weather(data.weather == "snow")


# Only deck footprints open the shore. Outside their edges deep water is solid.
func _subtract(parts: Array[Rect2], pier: Rect2) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for part in parts:
		if not part.intersects(pier):
			result.append(part)
			continue
		var cut := part.intersection(pier)
		for piece: Rect2 in [
			Rect2(part.position,Vector2(part.size.x,cut.position.y-part.position.y)),
			Rect2(part.position.x,cut.end.y,part.size.x,part.end.y-cut.end.y),
			Rect2(part.position.x,cut.position.y,cut.position.x-part.position.x,cut.size.y),
			Rect2(cut.end.x,cut.position.y,part.end.x-cut.end.x,cut.size.y)]:
			if piece.size.x > 0.005 and piece.size.y > 0.005:
				result.append(piece)
	return result


# Compound static bodies share a broad-phase cell with landing queries.
# The solid layer only represents ground movement. Top decks have their own bounds.
func _install_solids() -> void:
	var bodies := {}
	var shapes := {}
	for rect in blockers:
		var key := Vector2i((rect.get_center() / 32.0).floor())
		if not bodies.has(key):
			var body := StaticBody3D.new()
			body.collision_mask = 0
			bodies[key] = body
		var static_body: StaticBody3D = bodies[key]
		if not shapes.has(rect.size):
			var shape := BoxShape3D.new()
			shape.size = Terrain.world(rect.size, SOLID_HEIGHT)
			shapes[rect.size] = shape
		var owner_id := static_body.create_shape_owner(static_body)
		static_body.shape_owner_set_transform(owner_id,Transform3D(Basis.IDENTITY,Terrain.world(rect.get_center(),SOLID_HEIGHT*0.5-4.0)))
		static_body.shape_owner_add_shape(owner_id,shapes[rect.size])
		var search := rect.grow(RADIUS + LANDING_MARGIN)
		var lo := Vector2i((search.position / 32).floor())
		var hi := Vector2i((search.end / 32).floor())
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var cell := Vector2i(x,z)
				if not _cells.has(cell):
					_cells[cell] = []
				_cells[cell].append(rect)
	for body in bodies.values():
		solids.add_child(body)


# Match the round scout hull at corners. A grown rectangle alone rejects
# diagonal gaps which Jolt can actually pass through.
func walkable(p: Vector2, margin := 0.0) -> bool:
	var radius := RADIUS + margin
	if not ground.bounds.grow(-radius).has_point(p):
		return false
	for rect: Rect2 in _cells.get(Vector2i((p / 32).floor()), []):
		if p.distance_squared_to(p.clamp(rect.position,rect.end)) < radius * radius:
			return false
	return true


func crossing(p: Vector2, facing := Vector2.ZERO) -> Dictionary:
	var trench: Dictionary = forts.trench_crossing(p,self,facing,_cells.get(Vector2i((p / 32).floor()), []))
	if trench:
		return trench
	var best := INF
	var choice := {}
	for wall: Rect2 in _cells.get(Vector2i((p / 32).floor()), []):
		if not _vaults.has(wall) or not wall.grow(RADIUS + LANDING_MARGIN).has_point(p):
			continue
		var across := Vector2.RIGHT if wall.size.x < wall.size.y else Vector2.DOWN
		var along := across.orthogonal().abs()
		var offset := wall.get_center()-p
		var dist := across.dot(offset)
		var half := across.dot(wall.size)*0.5
		var end := along.dot(wall.size)*0.5
		if absf(along.dot(offset)) > end + RADIUS or half > 0.84 or absf(dist) < half + RADIUS-0.035:
			continue
		across *= signf(dist)
		var base := ground.height_at(p)
		# At an L joint the direct landing can touch the second wall. Slide
		# the grip along the edge, keeping the path clear of tall obstacles.
		for shift: float in [0.0,0.36,-0.36,0.72,-0.72]:
			var slide := clampf(shift,along.dot(offset)-end,along.dot(offset)+end)
			var grip := p + across*absf(dist) + along*slide
			var to := grip + across*(half+RADIUS+0.26)
			var cost := absf(dist)-half + absf(slide) - facing.dot(across)*0.82
			if cost >= best or not walkable(to,0.04) or not clear_span(p,to,wall):
				continue
			var drop := ground.height_at(to)
			if absf(drop-base) < 0.96:
				best = cost
				choice = {"type":"vault","foot":p,"top":to,"grip":grip,
						"base_y":base,"height":1.19+maxf(0,drop-base)}
	return choice


# Sweep along the actual path, including diagonals crossing a grid corner.
# Only the gripped obstacle and its connected low spans can be vaulted.
func clear_span(p: Vector2, to: Vector2, ignore: Rect2, ignore_trench := false) -> bool:
	var swept := Rect2(p,to-p).abs().grow(RADIUS)
	var first := Vector2i((swept.position / 32).floor())
	var last := Vector2i((swept.end / 32).floor())
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			for rect: Rect2 in _cells.get(Vector2i(x,z),[]):
				if not rect.intersects(swept) or rect.is_equal_approx(ignore):
					continue
				if ignore_trench and forts.lips.has(rect):
					continue
				if _vaults.has(ignore) and _vaults.has(rect) and ignore.grow(0.14).intersects(rect):
					continue
				if _touches(p,to,rect):
					return false
	return true


func _touches(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	# Clip against the two straight bands of a round-cornered footprint.
	var r := RADIUS - 0.009
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		var low: Vector2 = rect.position - axis*r
		var high: Vector2 = rect.end + axis*r
		var entry := 0.0
		var exit := 1.0
		for i in 2:
			var d := b[i] - a[i]
			if absf(d) < 0.00001:
				if a[i] < low[i] or a[i] > high[i]:
					exit = -1.0
				continue
			var t0 := (low[i]-a[i])/d
			var t1 := (high[i]-a[i])/d
			entry = maxf(entry,minf(t0,t1))
			exit = minf(exit,maxf(t0,t1))
		if entry <= exit:
			return true
	for q: Vector2 in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y)]:
		if q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q,a,b)) < r*r:
			return true
	return false


func landing(p: Vector2) -> Vector2:
	var inner := ground.bounds.grow(-RADIUS - 0.06)
	p = p.clamp(inner.position, inner.end)
	if walkable(p):
		return p
	# Keep fine spacing around doors and props. Out in open water, a search
	# every 2.2 m still finds a pier without testing 120,000 points per click.
	for ring in range(1, 341):
		if ring > 24 and ring % 4 != 0:
			continue
		var count := mini(8 * ring, 192)
		for i in count:
			var candidate := p + Vector2.DOWN.rotated(TAU * i / count) * (ring * 0.55)
			# An obstructed pin needs room to turn, not a gap between props.
			if walkable(candidate, LANDING_MARGIN):
				return candidate
	return ground.roads[0].a


func swim_depth(p: Vector2) -> float:
	return ground.swim_depth(p)


func deck_clear(deck: Dictionary, p: Vector2) -> bool:
	var top: Rect2 = deck.rect.grow(-RADIUS)
	if not p.is_equal_approx(p.clamp(top.position,top.end)):
		return false
	if deck.has("upper"):
		var room: Rect2 = deck.upper.rim
		if p.distance_squared_to(p.clamp(room.position,room.end)) < RADIUS*RADIUS:
			return false
	for cover: Rect2 in deck.get("cover", []):
		if p.distance_squared_to(p.clamp(cover.position,cover.end)) < RADIUS*RADIUS:
			return false
	if deck.has("plinth"):
		var plinth: Rect2 = deck.plinth
		return p.distance_squared_to(p.clamp(plinth.position,plinth.end)) >= RADIUS*RADIUS
	return true


func deck_step(deck: Dictionary, p: Vector2, next: Vector2) -> Vector2:
	var top: Rect2 = deck.rect.grow(-RADIUS)
	next = next.clamp(top.position,top.end)
	if deck_clear(deck,next):
		return next
	for slide: Vector2 in [Vector2(next.x,p.y),Vector2(p.x,next.y)]:
		if deck_clear(deck,slide):
			return slide
	return p


func wading(p: Vector2) -> bool:
	return ground.shallows(p)


func update_roofs(p: Vector2, walking: bool, dt: float) -> void:
	indoors = false
	for roof in landmarks.roofs:
		var inside: bool = walking and (roof.rect.has_point(p) or (roof.has("wing") and roof.wing.has_point(p)))
		indoors = indoors or inside
		var node: Node3D = roof.node
		var old: float = roof.get("fade",0.0)
		var amount := move_toward(old, float(inside), dt * 3.6)
		if old == amount:
			continue
		roof.fade = amount
		node.visible = amount < 1.0
		for piece in node.get_children():
			if piece is GeometryInstance3D:
				piece.transparency = amount


func _lighting(sky: String) -> void:
	var snow := sky == "snow"
	var ash := sky == "ash"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b4cedd") if snow else (Color("ad7b5e") if ash else Color("dac99e"))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c7daff") if snow else Color("dae5ff")
	env.ambient_light_energy = 0.53 if snow else (0.57 if ash else 0.42)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.86 if ash else 0.74
	env.ssao_enabled = true
	env.ssao_radius = 1.25
	env.ssao_intensity = 3.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.78 if not snow else 0.84
	env.adjustment_contrast = 1.035
	var skybox := WorldEnvironment.new()
	skybox.environment = env
	add_child(skybox)
	sun.light_color = Color("d4e4ff") if snow else (Color("ffd1a2") if ash else Color("ffe2bd"))
	sun.light_energy = 0.74 if snow else (1.03 if ash else 1.21)
	sun.rotation_degrees = Vector3(-44.0 if snow else -35.0, -62, 0)
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 0.58
	sun.shadow_blur = 1.0 if snow else 0.7
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)


func _burning_wreck(p: Vector3) -> void:
	var smoke := landmarks._smoke(battlefields,p,true)
	var billow := QuadMesh.new()
	billow.size = Vector2(2.45,2.45)
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.vertex_color_use_as_albedo = true
	haze.vertex_color_is_srgb = true
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	haze.billboard_keep_scale = true
	var plume := GradientTexture2D.new()
	plume.fill = GradientTexture2D.FILL_RADIAL
	plume.fill_from = Vector2(0.5,0.5)
	plume.fill_to = Vector2(1,0.5)
	plume.gradient = Gradient.new()
	plume.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	haze.albedo_texture = plume
	billow.material = haze
	smoke.mesh = billow
	smoke.amount = 42
	smoke.randomness = 0.27
	smoke.lifetime = 3.6
	smoke.preprocess = 3.6
	smoke.gravity = Vector3(0.84,0.18,-0.27)
	smoke.scale_amount_min = 0.78
	smoke.scale_amount_max = 1.32
	smoke.initial_velocity_min = 1.27
	smoke.initial_velocity_max = 1.81
	smoke.emission_sphere_radius = 0.32
	smoke.color_ramp.colors = PackedColorArray([Color("371e13ff"),Color("1d1917ec"),Color("292728be"),Color("584d4400")])
	var fire := landmarks._smoke(battlefields,p+Vector3.UP*0.24,true)
	fire.amount = 28
	fire.lifetime = 0.76
	fire.preprocess = 0.76
	fire.emission_sphere_radius = 0.29
	fire.scale_amount_min = 0.12
	fire.scale_amount_max = 0.58
	fire.scale_amount_curve = null
	fire.initial_velocity_min = 0.73
	fire.initial_velocity_max = 2.76
	fire.color_ramp.colors = PackedColorArray([Color("fff4b6ff"),Color("ffbb35ff"),Color("ec5416cf"),Color("a3290300")])
	var mat: StandardMaterial3D = fire.mesh.material
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var glow := OmniLight3D.new()
	glow.position = p
	glow.light_color = Color("ff7825")
	glow.omni_range = 4.8
	glow.light_energy = 3.3
	battlefields.add_child(glow)


func _weather(snow: bool) -> void:
	weather = GPUParticles3D.new()
	weather.amount = 1800 if snow else 400
	weather.lifetime = 6
	weather.preprocess = 5
	weather.visibility_aabb = AABB(Vector3(-65,-12,-60), Vector3(130,58,120))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(54,3,50)
	motion.gravity = Vector3.ZERO
	motion.direction = Vector3(-0.45,-1,0.28) if snow else Vector3(0.43,1,0.38)
	motion.spread = 12
	motion.initial_velocity_min = 4.1 if snow else 1.45
	motion.initial_velocity_max = 5.7 if snow else 3.8
	motion.scale_min = 0.58
	motion.scale_max = 1.4
	weather.process_material = motion
	var flake := QuadMesh.new()
	flake.size = Vector2(0.087,0.13) if snow else Vector2(0.056,0.105)
	var tint := StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	tint.albedo_color = Color("ffffff") if snow else Color("ff9535")
	if snow:
		var crystal := GradientTexture2D.new()
		crystal.width = 16
		crystal.height = 16
		crystal.fill = GradientTexture2D.FILL_RADIAL
		crystal.fill_from = Vector2(0.5, 0.5)
		crystal.fill_to = Vector2(1, 0.5)
		crystal.gradient = Gradient.new()
		crystal.gradient.colors = PackedColorArray([Color(1,1,1,0.95), Color(1,1,1,0)])
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.albedo_texture = crystal
		motion.scale_max = 1.74
	flake.material = tint
	weather.draw_pass_1 = flake
	weather.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weather.position.y = 19 if snow else 2
	add_child(weather)


func track_weather(focus: Vector3, width: float) -> void:
	if weather:
		weather.visible = not indoors and width < 290
		weather.position = focus + Vector3.UP * (19 if ground._weather == "snow" else 2)
	sun.directional_shadow_max_distance = maxf(100, width * 1.65)
