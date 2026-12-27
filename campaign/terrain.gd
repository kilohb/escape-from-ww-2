extends "res://campaign/relief.gd"

## The drawing, infantry and path baker consume the same road and water geometry.
const Batch := preload("res://campaign/landmark_batch.gd")
const Lake := preload("res://campaign/lake.gd")
const Ground := preload("res://campaign/ground.gdshader")
const LAKE_LEVEL := 0.031
const WADE := 2.6 # distance from the bank to the first deep water
const COLORS := {
	"autumn": ["4f6639","a59852", "666665","b4a887", "856444","bda271"],
	"snow": ["9cb5c8","ecf2f1", "61738a","bdcdda", "8793a0","ced8de"],
	"ash": ["343337","625649", "343638","666465", "39383b","736456"],
}

var roads: Array[Dictionary] = []
var fords: Array[Rect2] = []
var blockers: Array[Rect2] = []
var bridge_rails: Array[Rect2] = []
var deep_water: Array[Rect2] = []
var footprints: Array[Vector3] = [] # decorative bank rocks and ice floes
var lake_surface: Lake
var _batch := Batch.new()


func street_at(p: Vector2, radius: float) -> Dictionary:
	var closest := {}
	for road in roads:
		var q := Geometry2D.get_closest_point_to_segment(p,road.a,road.b)
		var d := p.distance_to(q)
		if d < radius:
			radius = d
			closest = {"id":"street_"+road.name, "name":road.name, "pos":[q.x,q.y],"street":true}
	return closest


func prepare(data: Dictionary) -> void:
	_weather = data.weather
	var span := point(data.size_m)
	bounds = Rect2(-span / 2, span)
	for line in data.highways + data.dirt_roads:
		for n in range(1,line.points.size()):
			roads.append({"a":point(line.points[n-1]),"b":point(line.points[n]),
				"half":line.width_m * 0.5,"main":line in data.highways,"name":line.name})
	for river in data.rivers:
		_river(river)
		for crossing in river.crossings:
			_crossing(crossing, river.width_m)

	for lake in data.get("lakes", []):
		var c := point(lake.pos)
		var r := point(lake.radii)
		var sea: bool = lake.kind == "sea"
		if sea:
			_plane(c, r * 2, 5, 0.038)
			_coast(c, r)
		else:
			var axes := point(lake.island_radii)
			lake_bounds = Rect2(c-r,2*r)
			island = Rect2(c-axes,2*axes)
			var a := point(lake.bridge[0])
			var b := point(lake.bridge[1])
			_bridge(a.lerp(b, 0.5), a.distance_to(b), 4.0, false)
	_survey(data)
	if lake_bounds.has_area():
		_lake_depths()


# A single site survey, at two samples per metre. Blend the yards into the
# heightfield rather than placing a separate floating plane under every house.
func _street_survey(city, yards: Array[Rect2]) -> Texture2D:
	var mask := Image.create_empty(int(bounds.size.x*2),int(bounds.size.y*2),false,Image.FORMAT_R8)
	var limit := Rect2i(Vector2i.ZERO,mask.get_size())
	for lot in city.courts:
		var area: Rect2 = lot.rect
		mask.fill_rect(Rect2i((area.position-bounds.position)*2,area.size*2).intersection(limit),Color(0.19,0,0))
	var lots := yards.duplicate()
	for house in city.buildings:
		lots.append(house.rect)
	for band: Vector2 in [Vector2(6,0.21),Vector2(4.0,0.34),Vector2(2.6,0.62),Vector2(2.25,0.82),Vector2(0.5,1.0)]:
		if is_equal_approx(band.y,0.62):
			for rect: Rect2 in city.paving:
				mask.fill_rect(Rect2i((rect.position-bounds.position)*2,rect.size*2).intersection(limit),Color(0.63,0,0))
		for rect: Rect2 in lots:
			var area := rect.grow(band.x)
			mask.fill_rect(Rect2i((area.position-bounds.position)*2,area.size*2).intersection(limit),Color(band.y,0,0))
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)


func finish(data: Dictionary, city, yards: Array[Rect2]) -> void:
	_triangulate()
	_plane(Vector2.ZERO, bounds.size * 5.0, 0, -3.1)
	var land := _surface(land_mesh, Vector2.ZERO, 0, 0)
	land.set_shader_parameter("streets",_street_survey(city,yards))
	var layers: Array[Array] = []
	for i in data.dirt_roads.size():
		var lane: Dictionary = data.dirt_roads[i]
		var kind := 1 if lane.get("tram", false) else 2
		_surface(_pavement(lane,layers),Vector2.ZERO,kind,0.004 + 0.0003*i/data.dirt_roads.size())
	var highway_level := 0.004 + 0.002 * layers.size()
	layers.clear()
	for i in data.highways.size():
		var road: Dictionary = data.highways[i]
		_surface(_pavement(road,layers,true),Vector2.ZERO,1,highway_level + 0.0003*i/data.highways.size())
	_banks(data)
	_batch.flush(self)


func _lake_depths() -> void:
	var extent := Vector2i(lake_bounds.size)
	var chart := Image.create_empty(extent.x,extent.y,false,Image.FORMAT_R8)
	for y in extent.y:
		for x in extent.x:
			var p := lake_bounds.position+Vector2(x+0.5,y+0.5)
			var h := clampf((LAKE_LEVEL-grade_at(p))/2.65,0,1)
			chart.set_pixel(x,y,Color(h,0,0))
	lake_surface = Lake.new()
	lake_surface.prepare(lake_bounds, LAKE_LEVEL, ImageTexture.create_from_image(chart))
	add_child(lake_surface)


func _banks(data: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = data.id.hash()
	for ford in fords:
		_ford_bed(ford,rng)
	for line in streams:
		var length: float = line.a.distance_to(line.b)
		var normal: Vector2 = line.a.direction_to(line.b).orthogonal()
		for i in ceili(length * 0.83):
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var pos: Vector2 = line.a.lerp(line.b,rng.randf()) + normal * (line.half - 0.35) * side
			if not bounds.has_point(pos) or not _open_bank(pos):
				continue
			var size := rng.randf_range(0.45,1.73)
			footprints.append(Vector3(pos.x,pos.y,size * 0.8))
			_batch.rock(world(pos,height_at(pos)-0.06),Vector3(size,0.37*size,1.6*size),Color("7a725b"),Basis(Vector3.UP,rng.randf()))
			if _weather == "autumn":
				for j in 8:
					var stem := world(pos+Vector2(rng.randf()-0.5,rng.randf()-0.5),height_at(pos)-0.08)
					var tip := stem+Vector3(rng.randf()*0.39,rng.randf_range(0.45,1.3),0)
					_batch.beam(stem,tip,0.068,Color("616d36"))
					_batch.cylinder(tip,0.069,0.31,Color("9c6031"))
	for lake in data.get("lakes", []):
		var center := point(lake.pos)
		var radii := point(lake.radii)
		for i in ceili(radii.x*(1.25 if lake.kind == "sea" else 3.5)):
			if lake.kind == "sea":
				var pos := center + radii * Vector2.RIGHT.rotated(rng.randf()*TAU) * rng.randf_range(0.80,0.99)
				if not bounds.has_point(pos) or not _open_bank(pos) or _shipping_lane(pos,data):
					continue
				var scale_m := rng.randf_range(1.15,5.9)
				footprints.append(Vector3(pos.x,pos.y,scale_m * 0.5))
				_batch.rock(world(pos),Vector3(scale_m,scale_m*0.2,scale_m*0.8),Color("cedee4"))
			else:
				# Fractured slate and striated snow banks stop short of both bridgeheads.
				var inner := i % 3 == 0
				var ring := island if inner else lake_bounds
				var angle := rng.randf_range(-PI,PI)
				var dir := Vector2.from_angle(angle)
				var pos := center + dir * (ring.size * (0.5*shore_scale(angle,inner)) + Vector2.ONE * rng.randf_range(-1.8,1.6))
				if absf(sin(angle*4.0+0.4)) < 0.58 or not bounds.has_point(pos) or not _open_bank(pos):
					continue
				var size := rng.randf_range(0.4,1.9)
				var shape := Vector3(0.68,0.46,1.5)*size
				var base := world(pos,height_at(pos)-0.07)
				var rot := Basis(Vector3.UP,-angle+0.28)
				_batch.rock(base,shape,Color("435765"),rot)
				if base.y > -0.08:
					_batch.rock(base+Vector3.UP*size*0.11,shape*0.84,Color("c2d2d6"),rot)
				footprints.append(Vector3(pos.x,pos.y,size*0.78))


# Swimmers use the lake floor. The walking mesh ends on the shoals.
# Rasterise the annulus in narrow strips, leaving the deck and island open.
func swim_exclusions() -> Array[Rect2]:
	var strips: Array[Rect2] = []
	if not lake_bounds.has_area():
		return strips
	for z in range(int(lake_bounds.position.y),int(lake_bounds.end.y)):
		var first := INF
		for x in range(int(lake_bounds.position.x),int(lake_bounds.end.x)+1):
			var p := Vector2(x+0.5,z+0.5)
			if swim_depth(p)>0.60:
				first = minf(first,x)
			elif is_finite(first):
				strips.append(Rect2(first,z,x-first,1.0))
				first = INF
	return strips


func swim_depth(p: Vector2) -> float:
	if lake_bounds.has_point(p) and _shore(p,lake_bounds) < 1.0:
		return maxf(0,LAKE_LEVEL-height_at(p))
	return 0.0


func shallows(p: Vector2) -> bool:
	for ford in fords:
		if ford.has_point(p):
			return true
	# Trenches near sea level can be lower than water without being flooded.
	return height_at(p) < 0.031 and grade_at(p) < 0.031


func _shipping_lane(p: Vector2, data: Dictionary) -> bool:
	for marker in data.naval_spawns + data.beaches:
		if p.distance_to(point(marker.pos)) < (24 if marker.kind == "destroyer" else 14):
			return true
	return false


func _open_bank(pos: Vector2) -> bool:
	for road in roads:
		# Two metres of shoulder plus the largest floe's three metre radius.
		if Geometry2D.get_closest_point_to_segment(pos,road.a,road.b).distance_to(pos) < road.half + 5.0:
			return false
	for area: Rect2 in fords + decks + piers:
		if area.grow(4.5).has_point(pos):
			return false
	return true


func _plane(center: Vector2, size: Vector2, kind: int, y: float) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var paint := _surface(mesh, center, kind, y)
	if kind == 5:
		paint.set_shader_parameter("bank_depth",WADE*2.0/size.y)


func _surface(mesh: Mesh, center: Vector2, kind: int, y: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = Ground
	var palette: Array = COLORS[_weather]
	var water := [["327080","8cbba1"], ["154858","84b5b8"], ["244858","75a4af"]]
	var pair: Array = palette.slice(2 * kind, 2 * kind + 2) if kind < 3 else water[kind - 3]
	paint.set_shader_parameter("surface", kind)
	paint.set_shader_parameter("snow",_weather=="snow")
	paint.set_shader_parameter("city",_weather=="ash")
	paint.set_shader_parameter("base", Color(pair[0]))
	paint.set_shader_parameter("accent", Color(pair[1]))
	paint.set_shader_parameter("half_map", bounds.size * 0.5)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = world(center, y)
	if mesh != land_mesh:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return paint


# Miter joins keep the advertised width even on diagonal sections and bends.
func _river(line: Dictionary) -> void:
	var half_width: float = line.width_m * 0.5
	var path := PackedVector2Array()
	for pair in line.points:
		path.append(point(pair))
	# Extend to the chart edge even when the end cross-section is diagonal.
	if path[0].y <= bounds.position.y:
		path[0] += path[1].direction_to(path[0]) * half_width
	if path[-1].y >= bounds.end.y:
		path[-1] += path[-2].direction_to(path[-1]) * half_width
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var length := 0.0
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in path.size():
		var p := path[i]
		var a := path[maxi(0, i - 1)]
		var b := path[mini(path.size() - 1, i + 1)]
		var tangent := (a.direction_to(p) + p.direction_to(b)).normalized()
		var normal := tangent.orthogonal()
		var dir := a.direction_to(p) if i else p.direction_to(b)
		var across := normal * half_width / maxf(tangent.dot(dir), 0.25)
		var deep := across * ((half_width-WADE)/half_width)
		left.append(p-deep)
		right.append(p+deep)
		length += p.distance_to(a)
		for side in [-1, 1]:
			ribbon.set_normal(Vector3.UP)
			ribbon.set_uv(Vector2(side, length))
			ribbon.add_vertex(world(p + across * side))
		if i:
			var start := 2 * i - 2
			for index in [0, 1, 2, 2, 1, 3]:
				ribbon.add_index(start + index)
			streams.append({"a":a, "b":p, "half":half_width, "main":false})
	var water := _surface(ribbon.commit(), Vector2.ZERO, 3, 0.043)
	water.set_shader_parameter("bank_depth",WADE/half_width)
	for crossing in line.crossings:
		if crossing.type == "ford":
			water.set_shader_parameter("ford",Vector2(crossing.pos[1],crossing.width_m*0.5))
	right.reverse()
	_river_banks(line,left+right)


func _crossing(crossing: Dictionary, river_width: float) -> void:
	var center := point(crossing.pos)
	var width: float = crossing.width_m
	if crossing.type != "ford":
		_bridge(center, river_width + 5.0, width, crossing.type == "bridge")
		return
	var size := Vector2(river_width, width)
	fords.append(Rect2(center - size * 0.5, size))

	for x in [-1, 1]:
		for z in [-1, 1]:
			var post := world(center + Vector2(x, z) * (size * 0.5 + Vector2.ONE))
			_batch.cylinder(post + Vector3.UP, 0.09, 2.0, Color("523b2a"))
			for stripe in 3:
				_batch.cylinder(post + Vector3.UP * (1.9 - stripe * 0.27), 0.1, 0.13, Color("f4d376"))
			_batch.box(post + Vector3(0.45,1.68,0), Vector3(0.9,0.54,0.1), Color("ca752f"))


# Gravel gathers in uneven shoals downstream of the crossing, leaving
# two worn wheel tracks through the middle. Keep these flush with the bed.
func _ford_bed(ford: Rect2, rng: RandomNumberGenerator) -> void:
	var center := ford.get_center()
	var half := ford.size*0.5
	for i in ceili(ford.size.x*1.4):
		var x := rng.randf_range(-half.x-1.1,half.x+1.1)
		var z := rng.randf_range(-half.y,half.y)
		if i%3 != 0:
			z = (1 if i%2 else -1)*(half.y-1.45+0.77*sin(x*0.54))
		var cluster := center+Vector2(x,z)
		for j in rng.randi_range(3,9):
			var q := cluster + Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.04,1.09)
			var r := rng.randf_range(0.14,0.69)
			if absf(absf(q.y-center.y)-0.92)<0.42:
				r *= 0.46
			var color := Color("5e6254").lerp(Color("c2b699"),rng.randf())
			var shape := Vector3(r,0.06+r*0.33,r*rng.randf_range(0.43,0.95))
			_batch.rock(world(q,maxf(height_at(q),0.018)),shape,color,Basis(Vector3.UP,rng.randf()*PI))


func _bridge(center: Vector2, length: float, width: float, stone: bool) -> void:
	var size := Vector2(length, width)
	decks.append(Rect2(center - size / 2, size))
	var o := world(center,DECK_LEVEL-0.073)
	var foundation := Color("666154") if stone else Color("594132")
	var cap := Color("a49c8e") if stone else Color("9e784e")
	_batch.box(o - Vector3.UP*0.12, Vector3(length,0.33,width), foundation)
	for n in range(1,5):
		var x := length * (n * 0.2 - 0.5)
		if stone:
			_batch.box(o + Vector3(x,-0.42,0),Vector3(1.8,0.63,width+1.2),foundation)
		else:
			for side in [-1,1]:
				var pile := o + Vector3(x, 0, width * 0.45 * side)
				var length_m := 3.35 if lake_bounds.has_point(center) else 0.93
				_batch.cylinder(pile - Vector3.UP * length_m * 0.5, 0.18, length_m, foundation)
	var count := ceili(length / (1.4 if stone else 0.38))
	var step := length / count
	for i in count:
		var x := step * (i + 0.5) - length / 2
		var grain := sin(i*5.617+center.y)*cos(x*0.84)
		var color := cap.darkened(0.15+0.09*grain)
		if stone:
			_batch.box(o+Vector3(x,0.05,0),Vector3(step-0.02,0.045,width),color)
		else:
			# Keep the end planks proud of each graded abutment. Bleached
			# repairs, split ends and bearing strips interrupt the regular boards.
			var notch := 0.055 if grain<0.72 else 0.25
			var z := notch*0.46*signf(sin(x*3.78))
			color = color.lerp(Color("877a68"),0.45+grain*0.33)
			_batch.box(o+Vector3(x,0.064,z),Vector3(step-0.009,0.045,width-notch),color)
	if not stone:
		for side: float in [-1,1]:
			var edge := o+Vector3(0,0.104,side*(width*0.5-0.24))
			var boards := ceili(length/4.8)
			var span := length/boards
			for i in boards:
				var p := edge+Vector3.RIGHT*((i+0.5)*span-length*0.5)
				_batch.box(p,Vector3(span-0.029,0.042,0.24),foundation.lightened(0.07))
				for end: float in [-1,1]:
					var bolt := p+Vector3((span*0.5-0.17)*end,0.026,0)
					_batch.cylinder(bolt,0.057,0.025,Color("363633"))
	for side: int in [-1,1]:
		var edge := o + Vector3.BACK * side * (width / 2.0 + 0.32)
		var rail := Rect2(edge.x - length / 2, edge.z - 0.31, length, 0.62)
		blockers.append(rail)
		bridge_rails.append(rail)
		if stone:
			_batch.box(edge + Vector3.UP * 0.38, Vector3(length,0.8,0.46), foundation)
			for i in count:
				var x := step * (i + 0.5) - length / 2
				var chip := 0.12 if sin(i*13.6+side*1.9) < -0.93 else 0.0
				_batch.box(edge+Vector3(x,0.84-chip*0.5,0),Vector3(step-0.035,0.2-chip,0.56),
						cap.darkened(0.095+0.09*cos(i*5.63+side)))
		else:
			for h in [0.46,0.86]:
				_batch.box(edge + Vector3.UP * h, Vector3(length,0.095,0.09), cap)
		# Patch sections of the long causeway with timber screens on
		# opposite sides. The clear lane stays full width between rails.
		if not stone and length > 45:
			var panel := edge+Vector3.RIGHT*length*(0.18 if side>0 else -0.12)
			for j in 5:
				var plate := panel+Vector3(0,0.19+j*0.206,0)
				var run := 5.74+0.26*sin(j*2.1)
				_batch.box(plate,Vector3(run,0.196,0.13),foundation.lightened(0.04*j))
			for j in [-1,1]:
				var brace := panel+Vector3(j*2.59,0.64,side*0.11)
				_batch.box(brace,Vector3(0.16,1.24,0.15),cap)
			_batch.box(panel+Vector3.UP*1.136,Vector3(5.84,0.06,0.18),Color("cadae4"))
		var posts := ceili(length / 3.0)
		for i in posts + 1:
			var anchor := edge + Vector3.RIGHT * length * (float(i) / posts - 0.5)
			var w := 0.58 if stone else 0.23
			_batch.box(anchor + Vector3.UP * 0.58, Vector3(w,1.2,w), foundation)
			_batch.box(anchor + Vector3.UP * 1.21, Vector3(w+0.05,0.1,w+0.05), cap)


# Rasterise the same mitered polygon as the shader, inset to allow a band
# of shallow water. Using nominal width in X cuts corners at diagonal bends.
func _river_banks(river: Dictionary, outline: PackedVector2Array) -> void:
	var wall := Rect2()
	for row in range(int(bounds.position.y),int(bounds.end.y)):
		var z := row+0.5
		var gap := false
		for crossing in river.crossings:
			if absf(z-crossing.pos[1]) < (crossing.width_m+1.0)*0.5:
				gap = true
				break
		if gap:
			continue
		var cuts := PackedFloat32Array()
		for j in outline.size():
			var a := outline[j-1]
			var b := outline[j]
			if (a.y <= z) != (b.y <= z):
				cuts.append(lerpf(a.x,b.x,(z-a.y)/(b.y-a.y)))
		cuts.sort()
		for j in range(1,cuts.size(),2):
			var strip := Rect2(cuts[j-1],row,cuts[j]-cuts[j-1],1.0)
			if wall.has_area() and wall.end.y == row and absf(wall.position.x-strip.position.x)<0.25 and absf(wall.end.x-strip.end.x)<0.25:
				wall = wall.merge(strip)
			else:
				if wall.has_area():
					deep_water.append(wall)
				wall = strip
	if wall.has_area():
		deep_water.append(wall)


func _coast(center: Vector2, r: Vector2) -> void:
	for x in range(int(bounds.position.x), int(bounds.end.x), 2):
		var t := (x + 1 - center.x) / r.x
		if absf(t) >= 1.0:
			continue
		var shore := center.y - r.y * sqrt(1.0 - t * t) + WADE
		if shore < bounds.end.y:
			deep_water.append(Rect2(x, shore, 2, bounds.end.y - shore))
