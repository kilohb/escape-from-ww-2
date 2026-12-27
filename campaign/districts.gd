extends Node3D

## The same surveyed plots drive street frontages, collisions and chart footprints.
const Terrain := preload("res://campaign/terrain.gd")
const CELL := 48.0
const Terraces := preload("res://campaign/terraces.gd")
var ground: Terrain
var data: Dictionary
var buildings: Array[Dictionary] = []
var terraces: Array[Dictionary] = []
var ruins: Array[Dictionary] = []
var vaults: Array[Rect2] = []
var paving: Array[Rect2] = []
var sites: Array[Rect2] = []
var hedges: Array[Rect2] = []
var orchards: Array[Vector2] = []
var courts: Array[Dictionary] = []
var trenches: Array[Dictionary] = []
var footprints: Array[Rect2] = []
var blockers: Array[Rect2] = []
var _kit := preload("res://campaign/street_kit.gd").new()
var _damage := preload("res://campaign/war_ruins.gd").new()
var _platforms: Array[Dictionary]
var _terraces: Array[Vector2] = []
var batch := _kit.batch
var _occupied := {}
var _roads: Array[Dictionary] = []


func build(map: Dictionary, terrain: Terrain, landmarks, forts, tram) -> void:
	data = map
	ground = terrain
	trenches = forts.trenches
	_platforms = landmarks.platforms
	for wall in landmarks.blockers:
		if wall.get_area() >= 10:
			sites.append(wall)
	for room in landmarks.roofs:
		sites.append(room.rect)
		if room.has("wing"):
			sites.append(room.wing)
			_index(room.wing.grow(1.5))
		_index(room.rect.grow(1.5))
		_index(Rect2(room.door,Vector2.ZERO).grow(3.5))
	for platform in landmarks.platforms:
		_index(Rect2(platform.foot,Vector2.ZERO).grow(3.5))
	for group in [ground.blockers, ground.deep_water, ground.decks, ground.fords,
			landmarks.blockers, landmarks.yards, landmarks.piers, forts.footprints, tram.footprints]:
		for rect in group:
			_index(rect)
	for site in data.zones + data.facilities + data.hq_bases + data.pois + data.beaches:
		for pair in [site.pos] + site.get("sub_points",[]):
			_index(Rect2(Terrain.point(pair),Vector2.ZERO).grow(3))
		for pair in site.get("vehicle_spawns",[]):
			_index(Rect2(Terrain.point(pair),Vector2.ZERO).grow(5))
	for line in ground.roads + ground.streams:
		var margin: float = line.half + 2
		_roads.append({"a":line.a, "b":line.b, "road":line.has("name"),
				"verge":line.half+(0.1 if line.main else 0.2), "normal":line.a.direction_to(line.b).orthogonal(),
				"area":Rect2(line.a,line.b-line.a).abs().grow(margin), "margin":margin})
	layout()
	batch.flush(self)
	# All surveyed blocks share one material even when flushed in separate cells.
	var weathering := preload("res://campaign/landmark_batch.gd").weathered(data.weather == "ash")
	for child in get_children():
		if child is MultiMeshInstance3D:
			child.material_override = weathering


func finish_layout() -> void:
	_occupied.clear()
	_roads.clear()


func layout() -> void:
	pass


func _index(rect: Rect2) -> void:
	var lo := Vector2i((rect.position / CELL).floor())
	var hi := Vector2i((rect.end / CELL).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var cell := Vector2i(x,z)
			if not _occupied.has(cell):
				_occupied[cell] = []
			_occupied[cell].append(rect)


# Surveyed cover can meet the kerb. Random buildings, vegetation and all
# river crossings keep the normal two-metre buffer.
func _verge_clear(rect: Rect2, margin := 0.45) -> bool:
	return _clear(rect,margin,true,true)


func _clear(rect: Rect2, margin := 1.0, check_roads := true, verge := false) -> bool:
	var padded := rect.grow(margin)
	if not ground.bounds.encloses(padded):
		return false
	var lo := Vector2i((padded.position / CELL).floor())
	var hi := Vector2i((padded.end / CELL).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for wall: Rect2 in _occupied.get(Vector2i(x,z),[]):
				if padded.intersects(wall):
					return false
	for line in _roads:
		if not check_roads and line.road:
			continue
		var setback: float = line.verge if verge and line.road else line.margin
		if line.area.intersects(rect) and absf(line.normal.dot(rect.get_center()-line.a)) < setback + line.normal.abs().dot(rect.size*0.5):
			return false
	for lake in data.lakes:
		var p := Terrain.point(lake.pos)
		if ((p-p.clamp(padded.position,padded.end))/Terrain.point(lake.radii)).length_squared() < 1:
			return false
	return true


func _reserve(rect: Rect2) -> void:
	_index(rect)
	blockers.append(rect)
	footprints.append(rect)


func _on(p: Vector2, h := 0.0) -> Vector3:
	return Terrain.world(p,ground.height_at(p)+h)


# Wayposts sit outside the shoulder. Tilt the board so the painted arrow is
# still legible from above. The spike is aligned with the next bend in the road.
func _waypost(p: Vector2, toward: Vector2, paint: Color, medical := false) -> void:
	var direction := p.direction_to(toward)
	var wood := Color("75543a")
	var pale := Color("e0ce9c")
	var head := p+direction*0.56
	if not _clear(Rect2(head,Vector2.ZERO).grow(1.33),0.35):
		return
	_reserve(Rect2(p,Vector2.ZERO).grow(0.135))
	var post := _on(p,2.01)
	var yaw := Basis(Vector3.UP,-direction.angle())
	var r := yaw*Basis(Vector3.RIGHT,0.48*yaw.z.z)
	var board := post+yaw.z*0.19+r.x*0.49
	batch.beam(_on(p,-0.21),post+Vector3.UP*0.62,0.215,wood)
	batch.box(_on(p,0.83),Vector3(0.24,0.27,0.24),paint,yaw)
	batch.box(board,Vector3(2.08,0.14,0.85),wood,r)
	batch.box(board+r.y*0.082,Vector3(2.02,0.048,0.79),pale,r)
	var tip := board+r.x*0.86+r.y*0.137
	for side: float in [-1,1]:
		batch.beam(tip,tip-r.x*0.45+r.z*side*0.28,0.115,paint)
	batch.box(board+r.x*0.21+r.y*0.144,Vector3(1.17,0.09,0.13),paint,r)
	var badge := board-r.x*0.64+r.y*0.15
	batch.box(badge,Vector3(0.21,0.09,0.65),paint,r)
	if medical:
		batch.box(badge+r.y*0.012,Vector3(0.65,0.09,0.21),paint,r)


func _house(x: float, z: float, w: float, d: float, style: String, front := Vector2.DOWN) -> bool:
	var rect := Rect2(x-w/2,z-d/2,w,d)
	if not _clear(rect,1.7):
		return false
	var high := -INF
	var low := INF
	for corner in [rect.position,rect.end,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y)]:
		var level := ground.height_at(corner)
		low = minf(low,level)
		high = maxf(high,level)
	if high-low > 2.75:
		return false
	# Shelling clusters in neighbouring lots. Keep surviving streets as landmarks.
	var variant := absi(hash(Vector2i(x,z)))
	var scar := absi(hash((rect.get_center() / CELL).floor())) % 5 == 0
	var chance := 19 if data.weather == "ash" else 13
	if scar:
		chance += 22
	if style == "ruin":
		chance = 78
	# Keep the largest surviving corners as accessible fighting platforms.
	# Short shell walls remain physical obstacles only where masonry stands.
	var terrace := w >= 7.5 and d >= 4.9 and high-low < 1.32
	if terrace and _terraces.size() >= 2:
		terrace = variant % 100 < chance and variant % 4 != 0
		for other in _terraces:
			if other.distance_to(rect.get_center()) < 26:
				terrace = false
				break
	if terrace or style == "ruin" or variant % 100 < chance:
		_shell(rect,terrace)
		return true
	# A shell hit can remove just one bay. The cavity is real, with an open
	# approach from the street.
	var across := front.orthogonal().abs()
	var extent := rect.size.dot(across)
	var urban := style in ["market","works","housing","freight"]
	if extent >= 11.4 and variant % 11 < (4 if urban else 2):
		var lost := across*minf(extent-6.4,extent*(0.33+0.022*(variant%6)))
		var bay_size := lost+front.abs()*rect.size.dot(front.abs())
		var start := variant%2 == 0
		var bay := Rect2(rect.position if start else rect.end-bay_size,bay_size)
		rect.size -= lost
		if start:
			rect.position += lost
		_shell(bay,false)
	# Keep the entire lot free of other spawns, but only the standing
	# wings are solid. The same two rectangles go to the chart and Jolt.
	var width := rect.size.dot(across)
	var depth := rect.size.dot(front.abs())
	var house := {"rect":rect,"style":style}
	buildings.append(house)
	var site: Dictionary = Terraces.SITES[data.weather].get(Vector2i(rect.get_center().round()),{})
	if site:
		var deck := Terraces.plan(rect,ground,variant,site)
		if _clear(Rect2(deck.foot,Vector2.ZERO).grow(0.95),0,false):
			if deck.wing.has_area():
				house.parts = [deck.rim,deck.wing]
				house.porch = deck.porch
				_index(rect)
				footprints.append(rect)
				blockers.append_array(house.parts)
			else:
				_reserve(rect)
			_register_deck(deck)
			terraces.append(deck)
			Terraces.build(_kit,ground,deck,variant,data.weather,site)
			return true
	var stores := style in ["barn","wharf","freight","works"]
	if width < 9.6 or depth < 5.15 or high-low > 1.65 or variant%7 >= (6 if stores else 3):
		_reserve(rect)
		_frontage(rect,style,front,variant%997)
		return true
	var side := front.orthogonal() * (-1.0 if variant%2 else 1.0)
	var ratio := 0.26 + 0.05 * (variant%6) if stores else 0.32 + 0.024 * (variant%6)
	var wing_w := minf(width-6.15,clampf(width*ratio,3.32,7.3))
	var recess := minf(depth-2.74, 2.45 + (0.74 if stores else 0.34) * (variant%5))
	var main_size := rect.size-across*wing_w
	var wing_size := across*wing_w+front.abs()*(depth-recess)
	var seam := rect.get_center()+side*(width*0.5-wing_w)
	var main := Rect2(seam-side*(width-wing_w)*0.5-main_size*0.5,main_size)
	var wing := Rect2(seam+side*wing_w*0.5-front*recess*0.5-wing_size*0.5,wing_size)
	house.parts = [main,wing]
	house.porch = seam+side*wing_w*0.5+front*(depth-recess)*0.5
	_index(rect)
	_index(Rect2(house.porch+front*1.5,Vector2.ZERO).grow(0.85))
	footprints.append(rect)
	blockers.append_array(house.parts)
	_frontage(main,style,front,variant%997)
	_kit.building(wing,style,front,variant%997,ground,true)
	return true


func _frontage(rect: Rect2, style: String, front: Vector2, variant: int) -> void:
	if not _custom_house(rect, style, front, variant):
		_kit.building(rect, style, front, variant, ground)


func _custom_house(_rect: Rect2, _style: String, _front: Vector2, _variant: int) -> bool:
	return false


func _shell(rect: Rect2, terrace: bool) -> void:
	var shell := _damage.build(batch,ground,rect,data.weather,terrace,vaults)
	_index(rect)
	footprints.append(rect)
	blockers.append_array(shell.walls)
	ruins.append(shell)
	buildings.append(shell)
	if terrace:
		_terraces.append(rect.get_center())
		_register_deck(shell.deck)


func _register_deck(deck: Dictionary) -> void:
	_platforms.append(deck)
	var approach := Rect2(deck.foot,Vector2.ZERO).grow(2.1)
	_index(approach)
	footprints.append(approach)


# Low stacks have a level, usable top. Omit the entire prop if its exposed
# side has no room to land, instead of stranding a player on an isolated deck.
func _stack(p: Vector2, size: Vector2, height: float) -> bool:
	var rect := Rect2(p-size*0.5,size)
	var edge := p+Vector2.DOWN*size.y*0.5
	var foot := edge+Vector2.DOWN*1.12
	if not _clear(rect) or not _clear(Rect2(foot,Vector2.ZERO).grow(1.92),0.0,false):
		return false
	var base := ground.height_at(p)
	if absf(base-ground.height_at(foot)) > 0.43:
		return false
	_reserve(rect)
	_register_deck({"rect":rect.grow(-0.29),"height":height,"base_y":base,
			"foot":foot,"top":edge-Vector2.DOWN*1.18,"type":"cargo"})
	return true


# A frontage follows the edge of a block. Leave service passages between
# neighbours. At junctions shorten the shop instead of sealing the alley.
func _row(a: Vector2, b: Vector2, style: String, front: Vector2, length := 14.0, depth := 7.0, gap := 3.0) -> void:
	var span := a.distance_to(b)
	if span < 7.5:
		return
	var count := maxi(1,roundi((span+gap)/(length+gap)))
	var axis := a.direction_to(b)
	var plots := RandomNumberGenerator.new()
	plots.seed = hash([a,b])
	var cursor := 0.0
	var stride := (span+gap) / count
	for i in count:
		# Vary the lot boundaries as well as the widths of the alleys between them.
		var passage := maxf(1.85,gap*plots.randf_range(0.6,1.83))
		var boundary := stride*(i+1+plots.randf_range(-0.21,0.21))
		var end := clampf(boundary-passage, cursor+6.5, span)
		var width := minf(26.0,(span if i+1 == count else end)-cursor)
		if width < 6.0:
			break
		var p := a+axis*(cursor+width*0.5)
		cursor += width+passage
		var inset := plots.randf_range(0.0,depth*0.37)
		var span_depth := maxf(4.5,depth-inset)
		p -= front*(depth-span_depth)*0.5
		var size := axis.abs()*width + front.abs()*span_depth
		if _house(p.x,p.y,size.x,size.y,style,front) or width < 11:
			continue
		for side: int in [-1,1]:
			var q := p + axis*side*(width-8)*0.5
			var reduced := axis.abs()*8 + front.abs()*span_depth
			if _house(q.x,q.y,reduced.x,reduced.y,style,front):
				break


func _block(rect: Rect2, style: String, sides := "NSWE", length := 14.0, depth := 7.0) -> void:
	var initial := buildings.size()
	var a := rect.position
	var b := rect.end
	var inset := depth/2
	if "N" in sides:
		_row(a+Vector2.DOWN*inset,Vector2(b.x,a.y+inset),style,Vector2.UP,length,depth)
		a.y += depth+3
	if "S" in sides:
		_row(Vector2(a.x,b.y-inset),b-Vector2.DOWN*inset,style,Vector2.DOWN,length,depth)
		b.y -= depth+3
	if "W" in sides and b.y > a.y:
		_row(a+Vector2.RIGHT*inset,Vector2(a.x+inset,b.y),style,Vector2.LEFT,length,depth)
	if "E" in sides and b.y > a.y:
		_row(Vector2(b.x-inset,a.y),b-Vector2.RIGHT*inset,style,Vector2.RIGHT,length,depth)
	if buildings.size() > initial:
		courts.append({"rect":rect,"style":style})
		footprints.append(rect)
		batch.flush(self)
