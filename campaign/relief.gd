extends Node3D

## A regular four-metre survey with local 50 cm samples where engineers cut
## the ground. Rendering, boot height and the navigation bake share diagonals.
const STEP := 4.0
const DECK_LEVEL := 0.55
const SUB := 8
const RISE := STEP * 0.224 # worst diagonal gradient 0.317 < tan(18 degrees)
const PADS := {
	"windmill":Vector2(20,19), "birch_outpost":Vector2(18,17), "pine_checkpoint":Vector2(18,17),
	"rail_yard":Vector2(40,22), "rail_station":Vector2(40,22), "stone_bridge":Vector2(36,24),
	"crossroads_town":Vector2(36,33), "fishing_village":Vector2(20,15), "tunnel":Vector2(20,22),
	"sawmill":Vector2(20,19), "port":Vector2(37,36),
	"ferry_fob":Vector2(39,25), "landing_pier":Vector2(26,34),
	"ferry":Vector2(24,18), "workers":Vector2(22,19), "hill":Vector2(19,17), "grain_silo":Vector2(22,19),
	"fountain":Vector2(23,23), "tram_depot":Vector2(22,21), "department_store":Vector2(34,22),
	"tractor_factory":Vector2(70,24), "viaduct":Vector2(47,9),
}

var bounds: Rect2
var streams: Array[Dictionary] = []
var decks: Array[Rect2] = []
var piers: Array[Rect2] = []
var land_mesh := ArrayMesh.new()
var surface_vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var surface_indices := PackedInt32Array()
var _weather: String
var _cols: int
var _rows: int
var _soil := PackedFloat32Array()
var _heights := PackedFloat32Array()
var _dig := {}
var lake_bounds := Rect2()
var island := Rect2()


static func point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


static func world(p: Vector2, height := 0.0) -> Vector3:
	return Vector3(p.x, height, p.y)


func _hill(p: Vector2, radius: Vector2) -> float:
	return pow(maxf(0.0, 1.0 - (p/radius).length_squared()), 2)


func _profile(p: Vector2) -> float:
	var roll := sin(p.x * 0.033 + sin(p.y * 0.02)) + cos(p.y * 0.039 - p.x * 0.014)
	match _weather:
		"autumn":
			# Orchard saddle between the western birch ridge and the mill.
			# A second crest overlooks the town from the AA emplacement.
			var ridge := _hill(p-Vector2(-211,-103),Vector2(163,157))
			var spur := _hill(p-Vector2(205,-151),Vector2(155,167))
			var mill := _hill(p-Vector2(-161,104),Vector2(118,108))
			return 11.5 + roll*3.3 + ridge*23.0 + spur*24.0 + mill*15.0
		"snow":
			# Two ridges running north from the sea. A lower saddle lets the
			# mountain road skirt the massif before climbing towards HQ.
			var north := smoothstep(205.0,-407.0,p.y)
			var ridge := 0.5+0.5*cos((absf(p.x)-378.0)*0.018 + p.y*0.003)
			var saddle := _hill(p-Vector2(259,-143),Vector2(143,96))
			return 15.0 + roll*4.5 + ridge*37.0 + north*61.0 - saddle*22.0
	# Wide shoulders descend into the factory district and workers' streets.
	# Offset the southern spur so the approach crosses a hollow on the left.
	var slope := ((p-Vector2(4,-284))/Vector2(251,224)).length()
	var shoulder := _hill(p-Vector2(68,-179),Vector2(112,117))
	var ravine := absf(p.y - 64.0 - 30.0 * sin(p.x * 0.022))
	return 14.0 + roll*2.3 + maxf(0.0,49.0-48.0*slope) + shoulder*6.5 \
			- 10.0*smoothstep(150,360,p.x)*smoothstep(60,0,ravine)


func _survey(data: Dictionary) -> void:
	_cols = ceili(bounds.size.x / STEP) + 1
	_rows = ceili(bounds.size.y / STEP) + 1
	_heights.resize(_cols * _rows)
	_soil.resize(_heights.size())
	var shore := PackedFloat32Array()
	shore.resize(_heights.size())
	var sea := Rect2()
	for lake in data.lakes:
		if lake.kind == "sea":
			var r := point(lake.radii)
			sea = Rect2(point(lake.pos) - r, r * 2.0)
	for z in _rows:
		for x in _cols:
			var p := bounds.position + Vector2(x,z) * STEP
			var bank := 500.0
			for line in streams:
				var near := Geometry2D.get_closest_point_to_segment(p,line.a,line.b)
				bank = minf(bank, near.distance_to(p) - line.half)
			if sea.has_area():
				var r := sea.size * 0.5
				bank = minf(bank, (((p-sea.get_center()) / r).length() - 1.0) * minf(r.x,r.y))
			if lake_bounds.has_area():
				bank = minf(bank,maxf(_shore(p,lake_bounds),-_shore(p,island)))
			var i := z * _cols + x
			shore[i] = bank
			_heights[i] = clampf(_profile(p),0.25,maxf(0.25,bank*0.215))
	# Each compound is graded before the slope limit propagates to its apron.
	var terraces: Array[Dictionary] = []
	for site in data.hq_bases + data.zones + data.pois + data.facilities + data.beaches:
		var p := point(site.pos)
		var key: String = site.get("landmark","")
		if key == "lake_watch":
			continue # The island is graded independently of the offshore bed.
		var radius: Vector2 = PADS.get(key, Vector2(26,25) if site.has("side") else Vector2(16,15))
		if site.has("type"):
			radius = Vector2(12,12)
		var area := _grid_rect(Rect2(p-radius,radius*2).grow(3.0))
		var ceiling := INF
		for z in range(area.position.y,area.end.y+1):
			for x in range(area.position.x,area.end.x+1):
				ceiling = minf(ceiling, shore[z*_cols+x]*0.21+0.6)
		var level := clampf(_profile(p),0.55,maxf(0.55,ceiling))
		if key in ["landing_pier","port","ferry","ferry_fob"] or site in data.beaches:
			level = 0.30
		if key not in ["stone_bridge","shipwreck","landing_pier","ferry_fob","port","ferry"] and site not in data.beaches:
			terraces.append({"pad":_grid_rect(Rect2(p-radius,radius*2)), "center":p, "ceiling":maxf(0.55,ceiling)})
		var apron := _grid_rect(Rect2(p-radius,radius*2).grow(28.0))
		for z in range(apron.position.y,apron.end.y+1):
			for x in range(apron.position.x,apron.end.x+1):
				var i := z*_cols+x
				var delta := (bounds.position+Vector2(x,z)*STEP-p).abs()-radius
				var edge := delta.max(Vector2.ZERO).length()
				_heights[i] = lerpf(level,_heights[i],smoothstep(6.0,28.0,edge))
				_soil[i] = maxf(_soil[i],smoothstep(19.0,-1.0,edge))
	# Cut the bed first. Grading abutments before this pass produced a step
	# of up to half a metre where the deck met its approach.
	for i in _heights.size():
		if shore[i] < 5.0:
			var bank := clampf(shore[i]*0.19+0.035,-0.37,0.85)
			_heights[i] = minf(_heights[i],bank)
	# The mid-lake watch tower needs a dry apron. Use the same two
	# shorelines as the water blockers, including a submerged bed.
	if lake_bounds.has_area():
		var basin := _grid_rect(lake_bounds.grow(4))
		for z in range(basin.position.y,basin.end.y+1):
			for x in range(basin.position.x,basin.end.x+1):
				var p := bounds.position+Vector2(x,z)*STEP
				if _shore(p,lake_bounds)>0.0:
					continue
				var i := z*_cols+x
				_heights[i] = clampf(shore[i]*0.215+0.035,-2.6,1.38)
	# Grade each abutment so both ends of a deck meet the approach road.
	for deck in decks:
		for side: float in [-1,1]:
			var end := deck.get_center()+Vector2.RIGHT*deck.size.x*0.5*side
			var area := _grid_rect(Rect2(end,Vector2.ZERO).grow(deck.size.y*0.5+7.0))
			for z in range(area.position.y,area.end.y+1):
				for x in range(area.position.x,area.end.x+1):
					var offset := (bounds.position+Vector2(x,z)*STEP-end).abs()
					var run := maxf(offset.x,offset.y-deck.size.y/2)
					var weight := smoothstep(8.0,3.95,run)
					if island.has_point(end):
						weight = smoothstep(7.0,STEP,run)
					var i := z*_cols+x
					_heights[i] = lerpf(_heights[i],DECK_LEVEL,weight)
	_limit_slopes()
	# A valley can pull down only one side of a site. Grade the footings
	# as a unit, then backfill the verge using the same slope limit.
	for terrace in terraces:
		terrace.level = minf(grade_at(terrace.center),terrace.ceiling)
	# Respect the coast first. Then fill up from the highest pad, so the
	# approaches gain height without swallowing a bunker on the next ridge.
	_spread(terraces,"ceiling")
	for t in terraces:
		t.level = -minf(t.level,t.ceiling)
	_spread(terraces,"level")
	# Cut from above and fill from below. Negating the heights lets both
	# operations use the same linear-time slope limiter.
	for sign_y: float in [1.0,-1.0]:
		for t in terraces:
			var pad: Rect2i = t.pad
			for z in range(pad.position.y,pad.end.y+1):
				for x in range(pad.position.x,pad.end.x+1):
					_heights[z*_cols+x] = -sign_y*t.level
		_limit_slopes()
		for i in _heights.size():
			_heights[i] = -_heights[i]


func _spread(pads: Array[Dictionary],field: String) -> void:
	# Distance between closest survey vertices on two flat foundations.
	for pass_id in pads.size():
		var changed := false
		for a in pads:
			for b in pads:
				if b[field] <= a[field]:
					continue
				var gap: Vector2i = (a.pad.position-b.pad.end).max(b.pad.position-a.pad.end).max(Vector2i.ZERO)
				var limit: float = a[field]+(gap.x+gap.y)*RISE
				if b[field]>limit:
					b[field] = limit
					changed = true
		if not changed:
			break


func _limit_slopes() -> void:
	for i in _heights.size():
		if i % _cols:
			_heights[i] = minf(_heights[i],_heights[i-1]+RISE)
		if i >= _cols:
			_heights[i] = minf(_heights[i],_heights[i-_cols]+RISE)
	for i in range(_heights.size()-1,-1,-1):
		if (i+1) % _cols:
			_heights[i] = minf(_heights[i],_heights[i+1]+RISE)
		if i + _cols < _heights.size():
			_heights[i] = minf(_heights[i],_heights[i+_cols]+RISE)


func _grid_rect(area: Rect2) -> Rect2i:
	var limit := Vector2i(_cols-1,_rows-1)
	var start := Vector2i(((area.position-bounds.position)/STEP).floor()).clamp(Vector2i.ZERO,limit)
	var end := Vector2i(((area.end-bounds.position)/STEP).ceil()).clamp(Vector2i.ZERO,limit)
	return Rect2i(start,end-start)


func _sample(grid: PackedFloat32Array, i: int, width: int, uv: Vector2) -> float:
	if uv.x + uv.y <= 1.0:
		return grid[i] * (1.0-uv.x-uv.y) + grid[i+1]*uv.x + grid[i+width]*uv.y
	return grid[i+1+width]*(uv.x+uv.y-1.0) + grid[i+1]*(1.0-uv.y) + grid[i+width]*(1.0-uv.x)


# Original survey before the field engineers cut trenches or shell holes.
func grade_at(p: Vector2) -> float:
	var uv := ((p-bounds.position)/STEP).clamp(Vector2.ZERO,Vector2(_cols-1.0001,_rows-1.0001))
	var cell := uv.floor()
	return _sample(_heights,int(cell.y)*_cols+int(cell.x),_cols,uv-cell)


func height_at(p: Vector2) -> float:
	for deck in decks:
		if deck.has_point(p):
			return DECK_LEVEL
	for pier in piers:
		if pier.has_point(p):
			return 0.407
	var uv := ((p-bounds.position)/STEP).clamp(Vector2.ZERO,Vector2(_cols-1.0001,_rows-1.0001))
	var cell := uv.floor()
	uv -= cell
	var i := int(cell.y)*_cols+int(cell.x)
	var h := _sample(_heights,i,_cols,uv)
	if _dig.has(i):
		uv *= SUB
		var sub := uv.floor().min(Vector2(SUB-1,SUB-1))
		return h - _sample(_dig[i],int(sub.y)*(SUB+1)+int(sub.x),SUB+1,uv-sub)
	return h if lake_bounds.has_point(p) else maxf(h,-0.28)


func _shore(p: Vector2, area: Rect2) -> float:
	var d := p-area.get_center()
	var axis := d/(area.size*0.5)
	if axis.is_zero_approx():
		return -area.size.y*0.5
	return d.length()*(1.0-shore_scale(axis.angle(),area==island)/axis.length())


# One outline for the chart, lake bed, shore detail and infantry. The
# narrow east channel always meets both ends of the timber causeway.
static func shore_scale(angle: float, inner: bool) -> float:
	var wave := sin(angle*3.0+0.37)+0.62*sin(angle*7.0-0.26)+0.31*cos(angle*12.0)
	var weight := smoothstep(0.055,0.37,absf(angle))
	return 1.0 + weight*(0.083*wave if inner else -0.095+0.052*wave)


func cut(p: Vector2, axis: Vector2, half_length: float, half_width: float, depth: float, kind: String,
		front := Vector2.ZERO, ramp_start := true, ramp_end := true) -> void:
	var radius := axis.abs()*half_length + axis.orthogonal().abs()*half_width
	if not ramp_start or not ramp_end:
		radius += axis.abs()*half_width
	var area := _grid_rect(Rect2(p-radius,radius*2.0))
	for z in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var i := z*_cols+x
			var relief: PackedFloat32Array = _dig.get(i,PackedFloat32Array())
			relief.resize((SUB+1)*(SUB+1))
			var start := bounds.position + Vector2(x,z)*STEP - p
			for v in SUB+1:
				for u in SUB+1:
					var offset := start + Vector2(u,v) * (STEP/SUB)
					var a := absf(axis.dot(offset))
					var b := absf(axis.cross(offset))
					var weight := 0.0
					if kind == "trench":
						# A firing step on the parapet side, a full-depth
						# central channel, and ramps only at open ends.
						var ramp := ramp_start if axis.dot(offset)<0 else ramp_end
						var end := clampf((half_length-a)/3.1,0,1) if ramp else 1.0
						var distance := b if a<=half_length else Vector2(a-half_length,b).length()
						var step := smoothstep(0.32,0.82,front.dot(offset))
						weight = end * smoothstep(0.0,0.19,half_width-distance) * (1.0-0.15*step)
					else:
						weight = smoothstep(1.0,0.18,Vector2(a/half_length,b/half_width).length())
					var j := v*(SUB+1)+u
					relief[j] = maxf(relief[j],weight*depth)
			_dig[i] = relief


func _quad(out: PackedInt32Array, i: int, stride: int) -> void:
	out.append(i)
	out.append(i+1)
	out.append(i+stride)
	out.append(i+1)
	out.append(i+1+stride)
	out.append(i+stride)


func _mesh(mesh: ArrayMesh, vertices: PackedVector3Array, indices: PackedInt32Array, uv: PackedVector2Array, normals: PackedVector3Array, uv2 := PackedVector2Array()) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if not uv2.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


# Marks disturbed soil around field works without adding decals or overdraw.
func disturb(sites: Array[Rect2]) -> void:
	for site in sites:
		var area := _grid_rect(site.grow(8))
		for z in range(area.position.y,area.end.y+1):
			for x in range(area.position.x,area.end.x+1):
				var p := bounds.position+Vector2(x,z)*STEP
				var d := p.distance_to(p.clamp(site.position,site.end))
				var i := z*_cols+x
				_soil[i] = maxf(_soil[i],smoothstep(8,0,d))


func _triangulate() -> void:
	var vertices := surface_vertices
	var indices := surface_indices
	var uv := PackedVector2Array()
	for z in _rows:
		for x in _cols:
			var i := z*_cols+x
			vertices.append(world(bounds.position + Vector2(x,z)*STEP,_heights[i]))
			# Low-frequency lighting is shared by the land and road mesh.
			var dx := _heights[i-int(x>0)]-_heights[i+int(x<_cols-1)]
			var dz := _heights[i-_cols*int(z>0)]-_heights[i+_cols*int(z<_rows-1)]
			_normals.append(Vector3(dx,2.0*STEP,dz).normalized())
			uv.append(Vector2(0,_soil[i]))
			if x+1 < _cols and z+1 < _rows and not _dig.has(i):
				_quad(indices,i,_cols)
	for i: int in _dig:
		var start := vertices[i]
		var cuts: PackedFloat32Array = _dig[i]
		for v in SUB+1:
			for u in SUB+1:
				var local := Vector2(u,v)/SUB
				var depth := cuts[v*(SUB+1)+u]
				if u < SUB and v < SUB:
					_quad(indices,vertices.size(),SUB+1)
				vertices.append(Vector3(start.x+local.x*STEP,_sample(_heights,i,_cols,local)-depth,start.z+local.y*STEP))
				uv.append(Vector2(depth,_sample(_soil,i,_cols,local)))
				var near := _normals[i].lerp(_normals[i+1],local.x)
				var far := _normals[i+_cols].lerp(_normals[i+_cols+1],local.x)
				_normals.append(near.lerp(far,local.y).normalized())
	_mesh(land_mesh,vertices,indices,uv,_normals)


# Road fragments use the same triangles as the land, clipped to the route in
# the shader. A sleeve on a steep bend can never float or dive into the hill.
# Reuse a height only for routes whose envelopes cannot touch. Every
# crossing gets >=1.7 mm separation even on a kilometre-scale camera.
func _lane_layer(layers: Array[Array], footprint: Rect2) -> int:
	for i in layers.size():
		var taken := false
		for other: Rect2 in layers[i]:
			if footprint.intersects(other,true):
				taken = true
				break
		if not taken:
			layers[i].append(footprint)
			return i
	layers.append([footprint])
	return layers.size()-1


# One patch of terrain per road, even on the inside of a bend. Shared
# vertices use the nearest centreline segment, with distance measured from
# the start of the whole route. Tyre tracks no longer stop at each joint.
func _pavement(route: Dictionary, layers: Array[Array], highway := false) -> ArrayMesh:
	var path: Array = route.points
	var width: float = route.width_m * 0.5
	var bounds_2d := Rect2(point(path[0]),Vector2.ZERO)
	for pair in path:
		bounds_2d = bounds_2d.expand(point(pair))
	var lift := _lane_layer(layers,bounds_2d.grow(width))*0.002
	var cells := {}
	var survey := {}
	var distance := 0.0
	for n in range(1,path.size()):
		var a := point(path[n-1])
		var b := point(path[n])
		var dir := a.direction_to(b)
		var length := a.distance_to(b)
		var area := _grid_rect(Rect2(a,b-a).abs().grow(width))
		for z in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var start := bounds.position+Vector2(x,z)*STEP
				var center := start+Vector2.ONE*STEP*0.5
				if center.distance_to(Geometry2D.get_closest_point_to_segment(center,a,b)) > width+STEP*0.71:
					continue
				var cell := z*_cols+x
				cells[cell] = true
				for corner: int in [cell,cell+1,cell+_cols,cell+_cols+1]:
					var pos := surface_vertices[corner]
					var delta := Vector2(pos.x,pos.z)-a
					var along := dir.dot(delta)
					var t := clampf(along,0,length)
					var gap := (delta-dir*t).length()
					if survey.has(corner) and survey[corner].z<=gap:
						continue
					var across := dir.cross(delta)
					if (n==1 and along<0) or (n==path.size()-1 and along>length):
						t = along # round the two ends only
					else:
						across = -gap if across<0 else gap
					survey[corner] = Vector3(across,distance+t,gap)
		distance += length
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i: int in survey:
		var pos := surface_vertices[i]
		var lane := width
		if highway:
			for deck in decks:
				if deck.size.y>=10.5 and deck.grow(STEP).has_point(Vector2(pos.x,pos.z)):
					pos.y = DECK_LEVEL
					lane -= 0.45
		var st: Vector3 = survey[i]
		survey[i] = vertices.size()
		vertices.append(pos+Vector3.UP*lift)
		normals.append(_normals[i] if lane==width else Vector3.UP)
		uv.append(Vector2(st.x/lane,st.y))
		uv2.append(Vector2(distance,lane))
	for i: int in cells:
		indices.append_array(PackedInt32Array([survey[i],survey[i+1],survey[i+_cols],
				survey[i+1],survey[i+_cols+1],survey[i+_cols]]))
	var mesh := ArrayMesh.new()
	_mesh(mesh,vertices,indices,uv,normals,uv2)
	return mesh
