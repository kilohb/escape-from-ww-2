extends Node3D

## Fixed seed, chunked MultiMeshes. Reject a whole tree crown, rock or ruin
## before adding any of its parts. Only trunks and solid pieces stop movement.
const Terrain := preload("res://campaign/terrain.gd")
const Batch := preload("res://campaign/landmark_batch.gd")
const TILE := 96
const GOLD := [Color("aea140"), Color("d79737"), Color("a9af4c"), Color("be6731")]
const GREEN := [Color("285444"), Color("416848"), Color("496041"), Color("2d5141")]

var vaults: Array[Rect2] = []
var blockers: Array[Rect2] = []
var footprints: Array[Vector3] = [] # x, z, exclusion radius
var _batch := Batch.new()
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _weather: String
var _bounds: Rect2
var _ground: Terrain
var _exclude: Array[Rect2] = []
var _lines: Array[Dictionary] = []
var _masks: Array[Dictionary] = []
var _water: Array[Dictionary] = []


func build(data: Dictionary, ground: Terrain, piers: Array[Rect2], fortifications: Array[Rect2]) -> void:
	_ground = ground
	_exclude.append_array(fortifications)
	_exclude.append_array(piers)
	for beach in data.beaches:
		_exclude.append(Rect2(Terrain.point(beach.pos),Vector2.ZERO).grow(7))
	_rng.seed = data.id.hash()
	_noise.seed = _rng.randi_range(1, 100000)
	_noise.frequency = 0.027
	_weather = data.weather
	_bounds = ground.bounds
	_water.assign(data.get("lakes", []))
	_lines = ground.roads + ground.streams
	for entry in data.zones + data.hq_bases + data.pois + data.facilities:
		var radius := 29.0 if entry.has("tier") or entry.has("side") else 17.0
		for pos in [entry.pos] + entry.get("sub_points", []):
			_exclude.append(Rect2(Terrain.point(pos),Vector2.ZERO).grow(radius))
		for pos in entry.get("vehicle_spawns", []):
			_exclude.append(Rect2(Terrain.point(pos),Vector2.ZERO).grow(4.0))
	for mask in data.terrain:
		var c := Terrain.point(mask.pos)
		var r := Terrain.point(mask.radii)
		if mask.kind == "field":
			_harvest(c, r)
			_batch.flush(self) # Cull whole fields independently of roadside props.
			_exclude.append(Rect2(c - r, r * 2))
		else:
			_masks.append({"center":c,"radius":r,"kind":mask.kind})
	_verges(ground)
	_batch.flush(self)
	# Cull against the same expanded tile that the random candidates inhabit.
	# 8 m covers the largest mountain rock and its conservative exclusion disc.
	var sites := _exclude
	var paths := _lines
	var regions := _masks
	for x in range(int(_bounds.position.x), int(_bounds.end.x), TILE):
		for z in range(int(_bounds.position.y), int(_bounds.end.y), TILE):
			var area := Rect2(x,z,TILE,TILE).grow(8)
			_exclude = sites.filter(func(site): return area.intersects(site))
			_lines = paths.filter(func(line):
				return area.intersects(Rect2(line.a, line.b-line.a).abs().grow(line.half+2)))
			_masks = regions.filter(func(mask):
				return area.intersects(Rect2(mask.center-mask.radius,mask.radius*2)))
			_chunk(Vector2(x,z))
			_batch.flush(self)


func _clear(p: Vector2, radius: float) -> bool:
	if not _bounds.grow(-radius).has_point(p):
		return false
	for area in _exclude:
		if area.grow(radius).has_point(p):
			return false
	for lake in _water:
		var axes := Terrain.point(lake.radii) + Vector2.ONE * (radius + 1.0)
		if ((p - Terrain.point(lake.pos)) / axes).length_squared() < 1.0:
			return false
	for line in _lines:
		var dist := Geometry2D.get_closest_point_to_segment(p,line.a,line.b).distance_squared_to(p)
		var margin: float = line.half + radius + 2.0
		if dist < margin * margin:
			return false
	return true


func _chunk(origin: Vector2) -> void:
	var step := 8 if _weather == "ash" else 4
	for x in range(0, TILE, step):
		for z in range(0, TILE, step):
			var offset := Vector2(_rng.randf(),_rng.randf())
			if _weather == "ash":
				offset = offset * 0.44 + Vector2.ONE * 0.28
			var p := origin + Vector2(x,z) + offset * step
			var kind := ""
			for mask in _masks:
				if ((p - mask.center) / mask.radius).length_squared() < 1.0:
					kind = mask.kind
					break
			var density := _noise.get_noise_2dv(p) + _rng.randf() * 0.54
			if kind == "urban" and _weather == "ash":
				if density > 0.26 and _clear(p, 1.55):
					_scree(p,1.55,Color("704b39") if density > 0.65 else Color("3f3530"))
				continue
			if kind == "ridge" and density > 0.14:
				if _weather == "ash":
					# Shell-blasted loess and dug-in fieldworks, sparse bedrock.
					if density > 0.7 and _clear(p,3.6):
						_outcrop(p,5.8,density*2.4)
					elif _clear(p,1.8):
						_scree(p,1.6,Color("493b33"))
				else:
					var span := clampf(2.0 + density * (9.8 if _weather == "snow" else 3.0), 2.0, 12.0)
					if _clear(p, span * 0.63):
						_outcrop(p,span,span*_rng.randf_range(0.56,1.68))
				continue
			if density > (0.19 if kind == "forest" else 0.63):
				var height := _rng.randf_range(4.2,9.1)
				if _clear(p, height * 0.28):
					_tree(p,height)
			elif density < -0.05 and _clear(p,1.5):
				_rock(p, _rng.randf_range(0.76,2.38), _rng.randf_range(0.4,1.29))
			elif density > 0.28 and _clear(p,0.54):
				var tint := Color("7f8538") if _weather == "autumn" else Color("786d51")
				_batch.tuft(_on(p),Vector3(1.2,0.51,1.2),tint,Basis(Vector3.UP,density*17))


func _block(p: Vector2, w: float, d: float) -> void:
	var size := Vector2(w,d)
	blockers.append(Rect2(p - size * 0.5, size))


func _on(p: Vector2, h := 0.0) -> Vector3:
	return Terrain.world(p,_ground.height_at(p) + h)


func _tree(p: Vector2, h: float) -> void:
	footprints.append(Vector3(p.x,p.y,h * 0.28))
	var o := _on(p)
	var style := absi(hash(p))
	var birch := _weather == "autumn" and style%10 < 6
	var bark := Color("c3b99e") if birch else Color("493b31")
	var trunk := h * 0.031
	_block(p, trunk * 2, trunk * 2)
	var rot := Basis(Vector3.UP, style%127)
	var torn := _weather == "ash" or style%13 == 2
	var reach := h * (0.31+(style%9)*0.045 if torn else 0.72)
	_batch.cylinder(o + Vector3.UP * (reach-0.15)*0.5, trunk, reach+0.15, bark)
	if torn or birch:
		var autumn: Color = GOLD[style%GOLD.size()]
		for j in 5:
			var spin := rot * Basis(Vector3.UP,j*2.39)
			var limb := o+Vector3.UP*reach*(0.35+j*0.14)
			var twig := limb+(spin.x*(0.19-j*0.023)+Vector3.UP*0.20)*reach
			_batch.beam(limb,twig,trunk*(0.79-j*0.095),bark)
			if torn:
				_batch.beam(twig,twig+(spin.z+Vector3.UP)*0.43,0.071,bark)
			else:
				var tint := autumn.darkened(0.17-j*0.041)
				_batch.rock(twig,Vector3(0.26,0.33,0.24)*h,tint,spin)
				_batch.rock(twig+spin.z*h*0.092,Vector3(0.17,0.22,0.18)*h,tint.lightened(0.065),spin)
				_batch.cylinder(o+Vector3.UP*(0.64+j*0.71),trunk+0.01,0.07,Color("55483a"),spin*Basis(Vector3.RIGHT,0.09))
	else:
		var pine: Color = GREEN[style%GREEN.size()]
		for j in 4:
			var spin := rot * Basis(Vector3.UP,1.16*j) * Basis(Vector3.FORWARD,0.092*sin(j*1.71+style%101))
			var middle := o + Vector3.UP*h*(0.35+0.157*j)
			var radius := h*(0.254-j*0.046)
			_batch.fir(middle,radius,0.40*h,pine.lightened(j*0.035),spin)
			if _weather == "snow" and (j >= 2 or (style+j)%4 != 0):
				_batch.fir(middle+Vector3.UP*h*0.039,radius*0.91,h*0.35,Color("ccdae1").darkened(0.043*(3-j)),spin)


func _rock(p: Vector2, span: float, h: float) -> void:
	footprints.append(Vector3(p.x,p.y,span * 0.6))
	var size := Vector3(span, h, span * 0.83)
	var spin := Basis(Vector3.UP, _rng.randf() * TAU)
	var o := _on(p, h * 0.28)
	_batch.rock(o,size,Color("6a706f").darkened(_rng.randf() * 0.28),spin)
	if _weather == "snow":
		_batch.rock(o + Vector3.UP * h * 0.22, size * Vector3(0.98,0.68,0.98), Color("dceaf0"),spin)
	# Boot-high scree does not take an entire body width. Reserve the
	# inner stone for larger rocks and let the scout vault over it.
	if h > 0.54:
		_block(p,span*0.70,span*0.61)
		vaults.append(blockers.back())


func _scree(p: Vector2, r: float, color: Color) -> void:
	footprints.append(Vector3(p.x,p.y,r))
	for n in 8:
		var offset := Vector2.from_angle(n*2.4)*r*_rng.randf_range(0.2,0.7)
		var extent := _rng.randf_range(0.3,0.6)*r
		var spin := Basis(Vector3.UP,_rng.randf()*TAU)
		_batch.rock(_on(p+offset,0.05),Vector3(extent,extent*0.48,extent*0.42),color.lightened(_rng.randf()*0.08),spin)


func _outcrop(p: Vector2, span: float, height: float) -> void:
	footprints.append(Vector3(p.x,p.y,span*0.63))
	# Wind-scoured shelves, separate jagged blades and a thin snow cap.
	var snow := _weather == "snow"
	var stone := Color("556477") if snow else Color("63574c")
	var angle := _noise.get_noise_2dv(p)*1.5
	var strike := Basis(Vector3.UP,angle)
	var slope := _rng.randf_range(-0.32,0.32)
	for j in 3:
		var fraction := 1.0 if j == 1 else _rng.randf_range(0.3,0.82)
		var offset := Vector2(strike.x.x,strike.x.z) * (j-1)*span*0.24
		var h := height*fraction
		var width := span*(0.63 if j == 1 else 0.41)
		var size := Vector3(width,h*1.16,span*(0.38+fraction*0.18))
		var o := _on(p+offset,h*0.27)
		var spin := strike*Basis(Vector3.RIGHT,slope)*Basis(Vector3.FORWARD,(j-1)*0.11)
		_batch.rock(o,size,stone.darkened(0.13*j),spin)
		if snow:
			_batch.rock(o+spin.y*h*0.33,size*Vector3(0.88,0.49,0.89),Color("cddae8"),spin)
	# Fit the elongated cluster to its heading instead of the full square
	# enclosing three intersecting stones.
	var run := Vector2(strike.x.x,strike.x.z).abs()
	var footprint := (run*0.80 + run.orthogonal().abs()*0.49).min(Vector2.ONE*0.83)*span
	_block(p,footprint.x,footprint.y)
	if height < 1.55:
		vaults.append(blockers.back())


# Telegraph lines and snow poles are staggered beyond both shoulders. Break
# runs around junctions and built-up areas rather than wiring through a roof.
func _verges(ground: Terrain) -> void:
	var iron := Color("4e4640")
	var timber := Color("67422f")
	for road in ground.roads:
		if not road.main:
			continue
		var axis: Vector2 = road.a.direction_to(road.b)
		var across := axis.orthogonal()
		var length: float = road.a.distance_to(road.b)
		var span := 18 if _weather == "snow" else 27
		var prev := Vector3.ZERO
		var turn := Basis(Vector3.UP,-axis.angle())
		for j in range(10,floori(length)-4,span):
			var p: Vector2 = road.a + axis*j + across*(road.half + 3.6)
			if not _clear(p,1.25):
				prev = Vector3.ZERO
				continue
			footprints.append(Vector3(p.x,p.y,1.25))
			_exclude.append(Rect2(p,Vector2.ZERO).grow(0.25))
			_block(p,0.29,0.29)
			var o := _on(p)
			if _weather == "snow":
				_batch.cylinder(o + Vector3.UP,0.12,2,iron)
				for ring in 3:
					_batch.cylinder(o + Vector3.UP*(1.9-ring*0.34),0.136,0.19,Color("df492a"))
				continue
			var beam := o + Vector3.UP*5.15
			_batch.cylinder(o + Vector3.UP*2.8,0.14,5.6,timber)
			_batch.box(beam,Vector3(0.21,0.18,2.31),timber,turn)
			for side: float in [-1,1]:
				var end := Terrain.world(across * side * 0.94,0.23)
				_batch.cylinder(beam+end,0.095,0.31,Color("94aa99"))
				if prev != Vector3.ZERO:
					var mid := prev.lerp(beam,0.5) + end - Vector3.UP*0.64
					_batch.beam(prev+end,mid,0.039,iron)
					_batch.beam(mid,beam+end,0.039,iron)
			prev = beam


func _harvest(center: Vector2, half_size: Vector2) -> void:
	var grain := Color("c69d48")
	var timber := Color("745034")
	for x in range(-int(half_size.x),int(half_size.x),2):
		for z in range(-int(half_size.y),int(half_size.y),3):
			var p := center + Vector2(x,z)
			if not _clear(p,1.7):
				continue
			footprints.append(Vector3(p.x,p.y,1.7))
			var density := smoothstep(-0.6,0.36,_noise.get_noise_2dv(p*1.86))
			var sweep := sin(p.y*0.29+p.x*0.12)*0.23
			for j in 12:
				var q := p+Vector2((j%3-1)*0.62+sweep+_rng.randf_range(-0.12,0.12),(floorf(j/3.0)-1.5)*0.65)
				var h := _rng.randf_range(0.68,1.14)*(0.14+0.86*density)
				var tint := grain.lerp(Color("ddc77d"),_rng.randf()*0.65).darkened(0.24*(1.0-density))
				var spin := Basis(Vector3.UP,_rng.randf()*TAU)
				_batch.tuft(_on(q),Vector3(1.32,h,1.30),tint,spin)
				_batch.tuft(_on(q+Vector2(0.16,0.16)),Vector3(1.25,h*0.85,1.05),tint.darkened(0.1),spin)
	for sign_x in [-1,1]:
		for z in range(-int(half_size.y),int(half_size.y),3):
			var p := center + Vector2(sign_x * (half_size.x + 1.0), z)
			if absf(z) < 2 or not _clear(p,1.6):
				continue
			footprints.append(Vector3(p.x,p.y,1.6))
			_block(p,0.15,3)
			vaults.append(blockers.back())
			_batch.box(_on(p,0.55),Vector3(0.15,1.1,0.15),timber)
			for h in [0.36,0.84]:
				_batch.beam(_on(p-Vector2.DOWN*1.5,h),_on(p+Vector2.DOWN*1.5,h),0.12,timber.lightened(0.13))
