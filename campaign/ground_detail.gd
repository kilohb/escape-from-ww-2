extends Node3D

## Non-blocking surface litter gathers in drifts at edges, not on a uniform
## grid. One set of instanced fragments per patch, culled in the aerial view.
const Terrain := preload("res://campaign/terrain.gd")
const Batch := preload("res://campaign/landmark_batch.gd")
const GRASS := [Color("717037"),Color("808248"),Color("6c7239"),Color("b4a061")]
const SLAG := [Color("493934"),Color("786355"),Color("363436"),Color("754739")]
const STONE := [Color("78705b"),Color("514942"),Color("7c7167"),Color("484641")]
const TILE := 80.0

var _rng := RandomNumberGenerator.new()
var _batch := Batch.new()
var _ground: Terrain
var _snow: bool
var _ash: bool
var _patches := {}


func build(ground: Terrain, city, barriers: Array, works: Array) -> void:
	_ground = ground
	_snow = ground._weather == "snow"
	_ash = ground._weather == "ash"
	_rng.seed = ground._weather.hash()
	for road in ground.roads:
		var axis: Vector2 = road.a.direction_to(road.b)
		for signum: float in [-1,1]:
			var t := _rng.randf_range(0,3)
			while t < road.a.distance_to(road.b):
				var p: Vector2 = road.a+axis*t
				p += axis.orthogonal()*signum*(road.half+_rng.randf_range(0.14,2.9))
				_seed(p,axis.angle(),false)
				t += _rng.randf_range(1.5,6.1) if road.main else _rng.randf_range(2.5,8.7)
	for house in city.buildings:
		_border(house.rect,3)
	for wall: Rect2 in barriers:
		if wall.size.length() > 1.6 or _rng.randf()<0.26:
			_border(wall,1)
	for work: Rect2 in works:
		_border(work,3)
	for key in _patches:
		var first := get_child_count()
		for sample: Vector4 in _patches[key]:
			_drift(Vector2(sample.x,sample.y),sample.z,sample.w > 0)
		_batch.flush(self)
		for i in range(first,get_child_count()):
			var node := get_child(i) as MultiMeshInstance3D
			node.visibility_range_end = 216.0
			node.visibility_range_end_margin = 16
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_patches.clear()


func _border(rect: Rect2, count: int) -> void:
	for j in count:
		var axis := Vector2.RIGHT if rect.size.x>rect.size.y else Vector2.DOWN
		if j==2:
			axis = axis.orthogonal().abs()
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var n := axis.orthogonal()*side
		var p := rect.get_center()+axis*(axis.dot(rect.size)*_rng.randf_range(-0.6,0.6))
		_seed(p+n*(n.abs().dot(rect.size)*0.5+_rng.randf_range(0.15,1.13)),axis.angle(),true)


func _seed(p: Vector2, angle: float, wall: bool) -> void:
	if not _ground.bounds.grow(-2.5).has_point(p) or _ground.height_at(p)<0.18:
		return
	for bridge in _ground.decks:
		if bridge.grow(1.6).has_point(p):
			return
	var key := Vector2i((p/TILE).floor())
	if not _patches.has(key):
		_patches[key] = PackedVector4Array()
	_patches[key].append(Vector4(p.x,p.y,angle,float(wall)))


func _drift(p: Vector2, angle: float, wall: bool) -> void:
	var axis := Vector2.from_angle(angle)
	var brush := _rng.randf() < (0.17 if _ash else (0.36 if _snow else 0.79))
	var bush := brush and not _ash and _rng.randf() < (0.46 if wall else 0.23)
	var leaf: Color = GRASS[_rng.randi()%4] if not _snow else Color("605c46")
	var density := _rng.randi_range(5,14)
	for j in density:
		var scale_m := _rng.randf_range(0.62,1.0)*(1.0-float(j)/density*0.66)
		var q := p+axis*_rng.randfn(0,1.07)+axis.orthogonal()*_rng.randfn(0,0.47)
		var o := Terrain.world(q,_ground.height_at(q))
		if brush and _ground.grade_at(q)-o.y > 0.18:
			continue
		var spin := Basis(Vector3.UP,_rng.randf()*TAU)
		if brush and j%3 != 2:
			var tint := leaf.darkened(_rng.randf_range(0,0.33))
			_batch.tuft(o,Vector3(1.16,0.61,1.08)*scale_m,tint,spin)
			if bush and j<6:
				var size := Vector3(1.16,0.84,1.1)*scale_m
				_batch.rock(o+Vector3.UP*0.18*scale_m,size,tint.darkened(0.19),spin)
				if _snow:
					_batch.rock(o+Vector3.UP*0.33*scale_m,size*Vector3(0.91,0.62,0.9),Color("c1cdd2"),spin)
		else:
			var tint: Color = SLAG[_rng.randi()%4] if _ash else STONE[_rng.randi()%4]
			if (_ash or wall) and j%4 == 1:
				var length := _rng.randf_range(0.35,1.27)
				_batch.box(o+Vector3.UP*0.04,Vector3(length,0.17,0.23)*scale_m,tint,spin*Basis(Vector3.FORWARD,0.12))
			else:
				var width := scale_m*_rng.randf_range(0.19,0.62)
				_batch.rock(o+Vector3.UP*width*0.075,Vector3(1.21,0.53,0.82)*width,tint,spin)
