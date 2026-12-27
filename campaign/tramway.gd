extends Node3D

## A through service from the repair sheds to the railway station. The stop
## marks used by the chart are emitted only when the street has space for one.
const Terrain := preload("res://campaign/terrain.gd")
const Batch := preload("res://campaign/landmark_batch.gd")
const IRON := Color("2d3336")
const STEEL := Color("989a95")
const ENAMEL := Color("327775")
const OCHRE := Color("eca94b")
const CREAM := Color("e8d4aa")
const UP := Vector3.UP
const WIRE := 6.4

var blockers: Array[Rect2] = []
var footprints: Array[Rect2] = []
var stops: Array[Vector2] = []
var _art := Batch.new()
var _ground: Terrain
var _occupied: Array[Rect2] = []


func build(data: Dictionary, ground: Terrain, landmarks, forts) -> void:
	_ground = ground
	for street in data.dirt_roads:
		var electric: bool = street.get("tram", false)
		if not electric and not street.get("rail", false):
			continue
		var path := PackedVector2Array()
		for pair in street.points:
			path.append(Terrain.point(pair))
		if electric:
			_occupied.append_array(landmarks.blockers)
			_occupied.append_array(forts.footprints)
			for record in data.hq_bases + data.zones:
				for pair in record.vehicle_spawns:
					_occupied.append(Rect2(Terrain.point(pair) - Vector2(5, 3), Vector2(10, 6)))
			for hall in landmarks.roofs:
				_occupied.append(hall.rect.grow(2))
			for platform in landmarks.platforms:
				_occupied.append(Rect2(platform.foot, Vector2.ZERO).grow(3.5))
			for p: Vector2 in [Vector2(120,-103), Vector2(13,-14), Vector2(-70,-4), Vector2(-179,-20)]:
				_stop(p)
			var enamel := ShaderMaterial.new()
			enamel.shader = preload("res://campaign/building_weather.gdshader")
			enamel.set_shader_parameter("burnt",true)
			_art.flush(self,enamel)
			# The second shed track merges at the first set of points.
			var turnout := Curve2D.new()
			turnout.add_point(path[0] + Vector2.UP * 8, Vector2.ZERO, Vector2.LEFT * 9)
			turnout.add_point(path[1], Vector2.RIGHT * 9)
			_track(turnout, true, true)
		var route := Curve2D.new()
		route.add_point(path[0])
		for i in range(1, path.size() - 1):
			var approach := path[i - 1].direction_to(path[i])
			var exit := path[i].direction_to(path[i + 1])
			var cut := minf(5, 0.45 * minf(path[i].distance_to(path[i-1]), path[i].distance_to(path[i+1])))
			route.add_point(path[i] - approach * cut, Vector2.ZERO, approach * cut * 0.6)
			route.add_point(path[i] + exit * cut, -exit * cut * 0.6)
		route.add_point(path[-1])
		_track(route, electric)
		_art.flush(self)
		_occupied.clear()


func _on(p: Vector2, height := 0.0) -> Vector3:
	return Terrain.world(p, _ground.height_at(p) + height)


func _free(area: Rect2) -> bool:
	for wall in _occupied:
		if area.grow(0.55).intersects(wall):
			return false
	for route in _ground.roads:
		var p := area.get_center()
		var delta: Vector2 = (Geometry2D.get_closest_point_to_segment(p, route.a, route.b) - p).abs()
		var margin: float = route.half + 0.3 if route.main else minf(2.0, route.half)
		if (delta - area.size * 0.5).max(Vector2.ZERO).length() < margin:
			return false
	return true


func _track(line: Curve2D, electric: bool, turnout := false) -> void:
	var length := line.get_baked_length()
	var count := ceili(length)
	var ends: Array[Vector3] = []
	var wire := _on(line.get_point_position(0), WIRE)
	var last_support := 0.0
	for i in count + 1:
		var distance := length * i / count
		var p := line.sample_baked(distance)
		var tangent := line.sample_baked(distance - 0.05).direction_to(line.sample_baked(distance + 0.05))
		var normal := tangent.orthogonal()
		# Profile each individual rail against the same grade the scout walks.
		var left := _on(p - normal * 0.8, 0.125)
		var right := _on(p + normal * 0.8, 0.125)
		if not turnout or distance < length - 4:
			_art.beam(_on(p - normal * 1.28, 0.009), _on(p + normal * 1.28, 0.009), 0.17, Color("4a382e"))
		if i > 0:
			_art.beam(ends[0], left, 0.13, STEEL)
			_art.beam(ends[1], right, 0.13, STEEL)
		ends = [left, right]
		var end := i == count
		if electric and ((not turnout and distance - last_support > 15 and length - distance > 6) or end):
			if not turnout and not _mast(p, normal) and not end:
				continue
			var next := _on(p, WIRE)
			var crown := wire.lerp(next, 0.5) + UP * 0.27
			_art.beam(wire, next, 0.062, IRON)
			_art.beam(wire + UP * 0.72, crown, 0.041, IRON)
			_art.beam(crown, next + UP * 0.72, 0.041, IRON)
			_art.beam(crown, wire.lerp(next, 0.5), 0.045, IRON)
			wire = next
			last_support = distance
		if i > 0 and i % 72 == 0:
			_art.flush(self)


func _mast(p: Vector2, normal: Vector2) -> bool:
	for offset: float in [3.65, -3.65, 5, -5]:
		var q := p + normal * offset
		var foot := Rect2(q, Vector2.ZERO).grow(0.27)
		if not _free(foot):
			continue
		var base := _on(q)
		var cable := _on(p, WIRE)
		var head := Vector3(base.x, cable.y + 0.72, base.z)
		_art.cylinder(base + UP * 0.5, 0.28, 1.15, IRON)
		_art.beam(base, head + UP * 0.43, 0.195, IRON)
		_art.beam(head, cable + UP * 0.72, 0.13, IRON)
		_art.beam(head - UP * 1.8, head.lerp(cable + UP * 0.72, 0.72), 0.11, IRON)
		_art.beam(cable, cable + UP * 0.72, 0.1, IRON)
		for h in [0.24, 0.41, 0.58]:
			_art.cylinder(cable + UP * h, 0.14, 0.11, ENAMEL)
		for h in [1.32, 1.72]:
			_art.box(base + UP * h, Vector3.ONE * 0.235, OCHRE)
		blockers.append(foot)
		footprints.append(foot)
		_occupied.append(foot)
		return true
	return false


func _stop(p: Vector2) -> void:
	for side: float in [-1, 1]:
		var center := p + Vector2.DOWN * (side * 4.8)
		var area := Rect2(center - Vector2(3.9, 1.3), Vector2(7.8, 2.6))
		if not _free(area):
			continue
		stops.append(p)
		footprints.append(area)
		_occupied.append(area)
		var base := _on(center)
		var facing := Vector3.BACK * side
		var seat := base + facing * 0.35
		blockers.append(Rect2(center + Vector2(-3.4, side * 0.35 - 0.5), Vector2(6.8, 1)))
		# Enameled iron awning, timber bench and a double-sided T roundel.
		for x: float in [-3.2, 0, 3.2]:
			var leg := seat + Vector3.RIGHT * x
			_art.box(leg + UP * 1.2, Vector3(0.17, 3.8, 0.17), IRON)
			_art.beam(leg + UP * 2.08, leg + UP * 2.99 - facing * 1.26, 0.13, IRON)
		_art.box(seat + UP * 0.6, Vector3(6.72, 0.18, 0.9), Color("765033"))
		_art.box(seat + facing * 0.39 + UP, Vector3(6.71, 0.77, 0.12), Color("623930"))
		_canopy(base,side)
		var badge := base + UP * 4.15
		_art.cylinder(badge, 0.81, 0.23, CREAM, Basis(Vector3.RIGHT, PI/2))
		_art.cylinder(badge, 0.7, 0.26, Color("a33521"), Basis(Vector3.RIGHT, PI/2))
		_art.box(badge + UP * 0.32, Vector3(0.85, 0.19, 0.31), CREAM)
		_art.box(badge - UP * 0.09, Vector3(0.2, 0.8, 0.31), CREAM)
		return


# Torn panels expose the frame. Preserve the roundel and two strips of teal
# as a continuous landmark along the line even at a damaged stop.
func _canopy(base: Vector3, side: float) -> void:
	var rust := Color("815038")
	var hit := -3 if stops.size()%2 else 2
	var ridge := base+UP*3.53
	_art.box(ridge,Vector3(7.69,0.13,0.14),IRON)
	for face: float in [-1,1]:
		var pitch := Basis(Vector3.RIGHT,face*atan2(0.6,1.26))
		var edge := base+Vector3(0,2.93,face*1.26)
		_art.box(edge,Vector3(7.69,0.11,0.11),IRON)
		for x: float in [-3.2,0,3.2]:
			var end := edge+Vector3.RIGHT*x
			_art.beam(ridge+Vector3.RIGHT*x,end,0.13,IRON)
			_art.beam(end,end-Vector3.BACK*face*1.26,0.11,IRON)
		for i in range(-4,5):
			var offset := Vector3.RIGHT*i*0.85
			var color := ENAMEL.lerp(rust,0.17+0.18*sin(i*4.3+face))
			if face == -side and absi(i-hit) <= 1:
				if i != hit:
					var tilt := Basis(Vector3.RIGHT,face*(0.73+0.29*(i-hit)))
					_art.box(ridge+offset+tilt.z*face*0.43,Vector3(0.82,0.12,0.89),rust,tilt)
				continue
			_art.box(ridge.lerp(edge,0.5)+offset,Vector3(0.84,0.12,1.44),color,pitch)
			_art.box(edge+offset+UP*0.04,Vector3(0.85,0.12,0.16),OCHRE.lerp(rust,0.51))
