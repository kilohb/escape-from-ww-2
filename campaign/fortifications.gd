extends Node3D

## Place each fighting position in a local frame. +Z looks down the approach,
## X follows the firing line. The open flank is mirrored between objectives.
const Batch := preload("res://campaign/landmark_batch.gd")
const Mount := preload("res://campaign/emplacement.gd")
const UP := Vector3.UP
const IRON := Color("343b3b")
const STEEL := Color("656d68")
const CHAR := Color("241f1c")
const RUST := Color("8c4e32")
const TIMBER := Color("644431")
const PLANK := Color("946a43")
const ARMY := Color("626942")
const BRASS := Color("d69841")
const ICE := Color("d5e4ea")

const LIP := 1.40
const TRENCH_DEPTH := 0.89
var lips := {}
var vaults: Array[Rect2] = []
var blockers: Array[Rect2] = []
var footprints: Array[Rect2] = []
var trenches: Array[Dictionary] = []
var craters: Array[Dictionary] = []
var emplacements: Array[Dictionary] = []
var posts := {}

var _ground
var _batch := Batch.new()
var _finish: ShaderMaterial
var _blocked: Array[Rect2] = []
var _near: Array[Rect2] = []
var _paving: Array[Rect2] = []
var _routes: Array[Dictionary] = []
var _lakes := []
var _snow := false
var _ash := false
var _bag := Color("b49a69")
var _site: String
var _base: Vector2
var _front: Vector2
var _right: Vector2
var _side: float
var _rot: Basis
var _here: Vector2
var _beach := false


func build(data: Dictionary, ground, landmarks, reserved: Array[Rect2], skirmish := false) -> void:
	_ground = ground
	_snow = data.weather == "snow"
	_ash = data.weather == "ash"
	_finish = Batch.weathered(_ash)
	if _snow:
		_bag = Color("948875")
	elif _ash:
		_bag = Color("957955")
	for collection in [ground.deep_water,ground.fords,ground.decks,ground.blockers,
			landmarks.piers,landmarks.blockers]:
		_blocked.append_array(collection)
	_paving = landmarks.yards
	for room in landmarks.roofs:
		_blocked.append(room.rect.grow(1.0))
		if room.has("wing"):
			_blocked.append(room.wing.grow(1.0))
		_blocked.append(Rect2(room.door,Vector2.ZERO).grow(3.0))
	for deck in landmarks.platforms:
		_blocked.append(Rect2(deck.foot,Vector2.ZERO).grow(3.5))
	for record in data.zones + data.hq_bases + data.facilities + data.pois + data.get("beaches",[]):
		var clearance := 1.0 if record.get("landmark") == "ambush_trench" else 1.8
		for pair in [record.pos] + record.get("sub_points",[]):
			_blocked.append(Rect2(_xz(pair),Vector2.ZERO).grow(clearance))
		for pair in record.get("vehicle_spawns",[]):
			_blocked.append(Rect2(_xz(pair),Vector2.ZERO).grow(4.5))
	for route in ground.roads + ground.streams:
		var margin: float = route.half + 2.1
		_routes.append({"area":Rect2(route.a,route.b-route.a).abs().grow(margin),
				"a":route.a,"normal":route.a.direction_to(route.b).orthogonal(),"margin":margin, "road":route.has("name")})
	for lake in data.lakes:
		if lake.kind == "lake":
			_lakes.append({"p":_xz(lake.pos),"axes":_xz(lake.radii)})
	_blocked.append_array(reserved)
	_lines(data.defense_lines)
	_river_posts(data)
	for poi in data.pois:
		if poi.landmark == "ambush_trench":
			_begin(poi.id,_xz(poi.pos) + Vector2.UP * 5,Vector2.DOWN)
			if _place(0,0,7.6,2.8):
				_trench()
			_flush()
	for beach in data.get("beaches",[]):
		if beach.kind == "main":
			_begin(beach.id,_xz(beach.pos) + Vector2.UP * 29,Vector2.DOWN)
			_beach = true
			_battery(11.0,true)
			_flush()
	var entry := _xz(data.hq_bases[0].pos)
	var enemy := _xz(data.hq_bases[1].pos)
	for record in data.facilities + data.zones + data.hq_bases:
		var p := _xz(record.pos)
		var front := p.direction_to(enemy if record.get("side") == "attack" else entry)
		var kind: String = record.get("landmark","")
		if kind in ["port","fishing_village","hill"]:
			front = Vector2.DOWN
		elif kind == "lake_watch":
			_bridgehead(record.id,ground.island.get_center(),ground.lake_bounds.end.x+6.0)
			continue
		elif kind == "stone_bridge":
			front = Vector2.LEFT
			p += Vector2.RIGHT*31
		elif kind in ["rail_hq","armor_hq","bunker_hq"]:
			_headquarters(record.id,p,kind)
			continue
		elif record.has("type"):
			front = _approach(p,front)
		_begin(record.id,p,front)
		var heavy: bool = record.has("side") or record.has("type")
		var radius := clampf(record.get("radius",16.0) * 0.78,16,31)
		if record.has("type"):
			radius = 11
		elif kind == "hill":
			radius = 6
		match kind:
			"stone_bridge":
				# The abutment bunker protects the north. Cover the road
				# bend beyond it, with a second route round the orchard.
				var bank := Vector2(40,42) if skirmish else Vector2(59.5,36.5)
				if _anchor(bank,Vector2(18,42 if skirmish else 24),3.0,3.0):
					_mg_nest()
				if _anchor(Vector2(73,6),Vector2(39,24),5.1,1.5):
					_obstacles()
				if _anchor(Vector2(80,28),Vector2(57,24),3.6,2.1):
					_wreck()
			"hill":
				_summit(p)
			"fountain","tram_depot","rail_station","workers","department_store","crossroads_town","port","fishing_village":
				# Cover the incoming lane, drawing on neighbouring buildings
				# for the reverse side instead of enclosing every street.
				_face(_approach(p,front))
				if _place(-12,radius+6,3.2,3.3):
					_mg_nest(true)
				if _place(10,-radius-4,2.4,1.7):
					_supply()
				if _place(8,radius+9,3.5,3.5):
					_impact(2.5)
			"windmill","sawmill","birch_outpost","pine_checkpoint":
				# Skirmish line with the rear open to fields or timber runs.
				if _place(4,radius+7,7.6,2.8):
					_trench()
				if _place(-15,radius+12,5.1,1.1):
					_wire()
				_face(_approach(p,front))
				if _place(-11,radius+3,3.2,3.3):
					_mg_nest(kind in ["windmill","sawmill"])
				if _place(11,radius-5,2.4,1.7):
					_supply()
			"ferry","ferry_fob","landing_pier","fob":
				# Keep the evacuation route open. The forward picket takes
				# fire and the supply cache stays behind the flank.
				if _place(13,radius+11,7.6,2.8):
					_trench()
				if _place(-11,radius+8,3.2,3.3):
					_mg_nest()
				if _place(-14,radius+16,5.1,1.5):
					_obstacles()
				if _place(-radius-3,7,2.4,1.7):
					_supply()
			_:
				_battery(radius,heavy,record.get("type",kind))
		if record.has("tier"):
			_base = _xz(record.pos)
			_collect(false)
			posts[_site].street = []
			_inner_defences(kind)
			if skirmish and _site in ["z_bridge","z_town"]:
				# Temporary support sections on the reverse slope and in
				# the north orchard. Keep preview and strategic routes intact.
				var bridge := _site=="z_bridge"
				var anchor := Vector2(60,45) if bridge else Vector2(178,-42)
				if _anchor(anchor,Vector2(18,45) if bridge else _base,3.5,3.5):
					_mortar_pit()
		_flush()
	_approaches()
	_paving = []
	_near.clear()
	_blocked.clear()
	_routes.clear()
	_lakes.clear()


func _xz(pair: Array) -> Vector2:
	return Vector2(pair[0],pair[1])


# Find the road mouth most nearly aligned with the advancing force.
# Ignore nearby rail sidings and the little trails within the compound.
func _approach(p: Vector2, direction: Vector2) -> Vector2:
	var aim := p+direction*36.0
	var best := 21.0
	var bearing := direction
	for road in _ground.roads:
		var q := Geometry2D.get_closest_point_to_segment(aim,road.a,road.b)
		var error := q.distance_to(aim)
		if error < best and p.distance_to(q)>22:
			best = error
			bearing = p.direction_to(q)
	return bearing


func _face(front: Vector2) -> void:
	_front = front
	_right = front.orthogonal()
	_rot = Basis(Vector3(_right.x,0,_right.y),UP,Vector3(front.x,0,front.y))


func _begin(id: String, p: Vector2, front: Vector2) -> void:
	_base = p
	_face(front)
	_site = id
	_side = 1.0 if id.hash() % 2 == 0 else -1.0
	_beach = false
	posts[id] = {"front":front}
	_collect(true)


func _collect(keep_paving: bool) -> void:
	_near.clear()
	var box := Rect2(_base,Vector2.ZERO).grow(105)
	if keep_paving:
		for yard in _paving:
			if box.intersects(yard):
				_near.append(yard)
	for area in _blocked:
		if box.intersects(area):
			_near.append(area)


func _flush() -> void:
	var node := Node3D.new()
	node.name = _site
	add_child(node)
	_batch.flush(node,_finish)


# Place a work at its surveyed position, facing its own firing lane.
# Only allow a short slide so a displaced gun cannot plug another approach.
func _anchor(p: Vector2, target: Vector2, w: float, d: float) -> bool:
	_base = p
	_face(p.direction_to(target))
	return _place(0,0,w,d,4,true)


func _river_posts(data: Dictionary) -> void:
	for river in data.rivers:
		for crossing in river.crossings:
			if crossing.type == "bridge":
				continue
			var ford := _xz(crossing.pos)
			var east := ford+Vector2.RIGHT*(float(river.width_m)/2+13.0)
			var narrow: bool = crossing.type == "footbridge"
			_begin("crossing_"+crossing.type,east,Vector2.LEFT)
			# One enfilading gun, not two identical gates on opposite banks.
			var flank := -1.0 if narrow else 1.0
			if _snow and not narrow:
				east += Vector2(-2,12) # overlook the fork above the south road
			if _anchor(east+Vector2(2,flank*13),ford,3.2,3.3):
				_mg_nest(true)
			if _anchor(east+Vector2(3,-flank*14),ford,3.6,2.1):
				_wreck()
			if not narrow and _anchor(east+Vector2(13,23),ford,5.1,1.1):
				_wire()
			if not narrow:
				# Stagger the shoulders outside the striped ford markers. A
				# low near wall leaves a clear diagonal to the deeper gun.
				for side: float in [-1,1]:
					var offset := Vector2(5.1 if _snow else 8.0+side*1.4,side*8.55)
					_base = ford + Vector2.RIGHT*river.width_m*0.5 + offset
					_face(_base.direction_to(ford))
					if _place(0,0,2.4,0.73,2,true):
						_bags(0,0,5 if side<0 else 4,4)
						posts[_site].apron = _here
			if _anchor(ford-Vector2(river.width_m/2+8,flank*9),ford,3.5,3.5):
				_impact(2.5)
			_flush()


func _bridgehead(id: String, center: Vector2, end: float) -> void:
	var toe := Vector2(end,center.y)
	_begin(id,toe,Vector2.DOWN)
	# The northern trench watches the path along the river. Keep the
	# causeway between those earthworks and the guard post walkable.
	if _anchor(toe+Vector2(3,9),toe+Vector2(-1,39),3.2,3.3):
		_mg_nest()
	if _anchor(toe+Vector2(11,-13),toe,2.4,1.7):
		_supply()
	if _anchor(toe+Vector2(-4,24),toe+Vector2(-8,42),5.1,1.1):
		_wire()
	if _anchor(toe+Vector2(-14,-43),toe+Vector2(-42,-57),3.2,3.3):
		_mg_nest(true)
	_flush()


func _headquarters(id: String, p: Vector2, kind: String) -> void:
	var road: Vector2
	var gun: Vector2
	var flank: Vector2
	var reserve: Vector2
	match kind:
		"bunker_hq":
			# Stagger across the road at the pass. A runner can still
			# climb east and slip behind the convoy loop.
			road = Vector2(280,-194)
			gun = Vector2(292,-219)
			flank = Vector2(293,-266)
			reserve = Vector2(350,-293)
		"rail_hq":
			# North rail spur already has a trench. Cover the fork where
			# the market cart track reaches the main road from the south.
			road = Vector2(241,20)
			gun = Vector2(253,11)
			flank = Vector2(265,57)
			reserve = Vector2(300,64)
		_:
			# West armour park. A burnt-out truck screens the upper spur
			# while the reserve covers the lower road from the ravine.
			road = Vector2(-363,68)
			gun = Vector2(-376,50)
			flank = Vector2(-372,98)
			reserve = Vector2(-444,27)
	_begin(id,p,p.direction_to(road))
	if _anchor(gun,road,3.2,3.3):
		_mg_nest()
	if _anchor(flank,road,3.2,3.3):
		_mg_nest(true)
	if _anchor(reserve,road,3.5,3.5):
		_mortar_pit()
	if _anchor(reserve+reserve.direction_to(p).orthogonal()*14,p,2.4,1.7):
		_supply()
	if _anchor(gun.lerp(road,0.4),road,5.1,1.5):
		_obstacles()
	if _anchor(flank.lerp(road,0.4),road,3.6,2.1):
		_wreck()
	if _anchor(flank+(flank-p).normalized()*14,road,5.1,1.1):
		_wire()
	_flush()


func _summit(p: Vector2) -> void:
	# Guns cover opposite hollows. The communication trenches lead back
	# to ammunition and a reverse-slope mortar, away from the skyline.
	if _anchor(p+Vector2(-25,30),Vector2(3,-188),3.2,3.3):
		_mg_nest(true)
	if _anchor(p+Vector2(12,40),Vector2(-34,-182),3.2,3.3):
		_mg_nest()
	if _anchor(p+Vector2(-21,-19),p,2.4,1.7):
		_supply()
	if _anchor(p+Vector2(24,-27),p+Vector2(2,68),3.5,3.5):
		_mortar_pit()
	if _anchor(p+Vector2(-5,25),p+Vector2(2,68),3.5,3.5):
		_impact(2.6)


func _battery(radius: float, heavy: bool, role := "") -> void:
	# Gaps between individual works are intentional. Leave the rear lane
	# and one side alley unbuilt, even where other scenery forced a shift.
	# Ammunition stores keep the cart track clear. The coastal gun
	# has a deeper apron, whereas a radio post follows the ridge.
	var stores := role == "supply_factory"
	var shore := role == "artillery_site"
	var ridge := role == "jammer_tower"
	var trench_offset := -9.0 if ridge else (10.0 if stores else 0.0)
	if not _beach and _place(trench_offset,radius+(12 if shore else 8),7.6,2.8):
		_trench()
	if _place(9 if ridge else -14,radius+(1 if stores else 5),3.2,3.3):
		_mg_nest()
	var front := _front
	var turn := 0.88 if shore else (0.59 if role=="aa_battery" else (-0.92 if ridge else -0.51))
	_face(front.rotated(_side*turn))
	if heavy and _place(-14 if ridge else 11,radius-(9 if stores else 3),3.2,3.3):
		_mg_nest(true)
	if _place(radius+5,-10 if turn>0 else 5,3.5,3.5):
		_mortar_pit()
	_face(front.rotated(-_side*turn*0.56))
	if _place(-13 if stores else 9,-radius-(10 if ridge else 4),4.3,3.4):
		_blockhouse()
	if _place(radius+2 if stores else -radius-2,-8,2.4,1.7):
		_supply()
	_face(front)
	if _place(13,radius+14,5.1,1.1):
		_wire()
	if _place(-9,radius+14,5.1,1.5):
		_obstacles()
	if _place(-radius-6,11,3.6,2.1):
		_wreck()
	if heavy:
		if _place(-radius-5,-2,5.1,1.1):
			_wire()
		if _place(radius+2,-10,2.4,1.7):
			_supply()
		if _place(-12,-radius-4,4.2,1.1):
			_bags(0,0,8,3)
		if _place(22,radius+1,5.1,1.5):
			_obstacles()
	for i in (5 if _ash or _beach else 3):
		var r := 2.6 + (i % 3) * 0.4
		var x := (-1.0 if i % 2 else 1.0) * (5 + i * 4)
		if _place(x,radius+18+(i%3)*5,r+0.9,r+0.9,3):
			_impact(r)


func _bounds(p: Vector2, along: float, across: float) -> Rect2:
	var half := _right.abs() * along + _front.abs() * across
	return Rect2(p-half,half*2)


func _place(x: float, z: float, half_x: float, half_z: float, attempts := 10, fixed_lane := false) -> bool:
	# Expand a small search around the ideal position, preferring lateral
	# slides along the same defensive line before moving forward or back.
	for ring in attempts:
		for i in maxi(1,8*ring):
			var angle := TAU * i / maxi(1,8*ring)
			var dx := x + cos(angle) * ring * 3.6
			var dz := z + sin(angle) * ring * 3.6
			if z > 10 and dz < 2.5:
				continue
			if not fixed_lane and (dz < 0 or _beach) and absf(dx) < half_x + 3.0:
				continue
			if not fixed_lane and dx < 0 and absf(dz) < half_z + 2.0:
				continue
			var p := _base + _right * (dx * _side) + _front * dz
			var area := _bounds(p,half_x,half_z)
			if not _clear(area):
				continue
			_here = p
			_reserve(area.grow(1.6))
			return true
	return false


func _reserve(padding: Rect2) -> void:
	footprints.append(padding)
	_blocked.append(padding)
	_near.append(padding)


func _clear(area: Rect2, street := false) -> bool:
	if not _ground.bounds.grow(-1).encloses(area):
		return false
	var center := area.get_center()
	var half := area.size * 0.5
	for lake in _lakes:
		if ((center - lake.p) / (lake.axes + Vector2.ONE * half.length())).length_squared() < 1.0:
			return false
	for route in _routes:
		var setback: float = route.margin - (1.94 if street and route.road else 0.0)
		if route.area.intersects(area) and absf(route.normal.dot(center-route.a)) < setback + route.normal.abs().dot(half):
			return false
	for rect in _near:
		if rect.grow(0.8).intersects(area):
			return false
	return true


# A plaza is reserved for its landmark, so field generators never fill it.
# These surveyed stops may use paving but still respect solid walls, doors,
# ladders, pads and the full carriageway. Offsets are relative to the flag site.
enum { NEST, GATE, AID, SHIELD, TIMBERS, RIFLE }

func _inner_defences(kind: String) -> void:
	match kind:
		"crossroads_town":
			# Toll barrier, church steps, the south market and town hall.
			_post(-28,9,-82,TIMBERS)
			_post(-22.1,-9.47,-77,NEST)
			_post(-5,-15,-151,RIFLE)
			_post(5.6,11.5,-98,SHIELD)
			_post(17,9.25,-172,AID)
			_post(4.7,27,5,TIMBERS)
			_post(30,10,85,RIFLE)
		"windmill":
			_post(-12,8,-76,TIMBERS)
			_post(5,11,30,RIFLE)
		"birch_outpost":
			_post(0.2,11,16,GATE)
		"rail_yard":
			_post(-19,7,-87,SHIELD)
			_post(6,17,12,TIMBERS)
			if _snow:
				_post(31,9,64,NEST)
		"stone_bridge":
			_post(34,-8,-43,RIFLE)
		"fishing_village":
			_post(-3,10,-14,GATE)
			_post(-18,-3,-109,TIMBERS)
		"pine_checkpoint":
			_post(-4,-12,-130,TIMBERS)
			_post(17,-9,57,RIFLE)
		"sawmill":
			_post(-4,6,-24,SHIELD)
			_post(15,11,90,TIMBERS)
		"port":
			# Customs lane faces away from the water. Keep both piers open.
			_post(-32,-17,-132,GATE)
			_post(-3,-14,154,NEST)
			_post(35,-4,107,TIMBERS)
			_post(8,-3,-74,AID)
			_post(5,13,22,SHIELD)
		"tunnel":
			_post(-14,-9,-81,GATE)
			_post(14,10,74,SHIELD)
		"ferry":
			_post(-5,6,-63,SHIELD)
			_post(18,-5,110,TIMBERS)
		"workers":
			_post(21,6,62,GATE)
			_post(-5,14,31,AID)
		"fountain":
			_post(11,-5,114,NEST)
			_post(-10,2,-78,SHIELD)
			_post(-2,-13,161,TIMBERS)
		"rail_station":
			_post(13,5,81,SHIELD)
			_post(-10,19,11,AID)
		"grain_silo":
			_post(5,9,56,NEST)
			_post(-15,16,-32,RIFLE)
		"tram_depot":
			_post(-19,-9,-91,SHIELD)
			_post(19,-14,132,TIMBERS)
			_post(-25,7,23,GATE)
		"department_store":
			_post(-8,9,72,NEST)
			_post(9,-12,137,SHIELD)
			_post(15,15,18,AID)
		"tractor_factory":
			# Keep one front entrance and individual service alleys per hall.
			_post(-64,16,-89,TIMBERS)
			_post(-68,3,-108,NEST)
			_post(-29,-11,4,SHIELD)
			_post(8,-17,171,AID)
			_post(27,12,23,GATE)
			_post(50,-17,127,RIFLE)
			_post(57,21,16,SHIELD)


func _post(x: float, z: float, bearing: float, kit: int) -> void:
	var origin := _base+Vector2(x,z)
	_face(Vector2.DOWN.rotated(-deg_to_rad(bearing)))
	var size := Vector2(2.56,1.22)
	if kit == NEST:
		size = Vector2(2.97,2.17)
	elif kit == RIFLE:
		size = Vector2(1.97,0.63)
	elif kit == AID:
		size = Vector2(2.27,1.67)
	# A short slide along the frontage is preferable to moving to another street.
	for delta: Vector2 in [Vector2.ZERO,Vector2(1,0),Vector2(-1,0),Vector2(0,-1),Vector2(0,1),
			Vector2(-1,-1),Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(2,0),Vector2(-2,0)]:
		_here = origin+(_right*delta.x+_front*delta.y)*1.69
		var area := _bounds(_here,size.x,size.y)
		if not _clear(area,true):
			continue
		_reserve(area.grow(0.65))
		posts[_site].street.append(_here)
		match kit:
			NEST: _mg_nest(true)
			AID: _dressing_station()
			RIFLE: _bags(0,0,4,4)
			GATE: _checkpoint()
			_: _salvage(kit == TIMBERS)
		return


# A sentry booth and a broken striped boom lean towards the lane.
func _checkpoint() -> void:
	_bags(-0.68,0.64,4,3)
	var post := _at(1.53,-0.12)
	_block(1.53,-0.12,1.4,1.42)
	_box(post+UP*1.13,Vector3(1.36,2.46,1.38),TIMBER if not _ash else CHAR)
	for side: float in [-1,1]:
		_box(post+_rot.x*side*0.69+UP*1.67,Vector3(0.08,0.55,1.03),CHAR)
		_box(post+_rot.z*side*0.69+UP*1.67,Vector3(1.05,0.59,0.08),IRON)
		_box(post+_rot.z*side*0.78+UP*1.31,Vector3(1.26,0.10,0.34),PLANK)
	var slope := _rot*Basis(Vector3.RIGHT,0.16)
	_batch.box(post+UP*2.43,Vector3(1.83,0.2,1.94),ICE if _snow else ARMY,slope)
	var pivot := post-_rot.x*0.85+UP*1.04+_rot.z*0.22
	_tube(pivot-_rot.z*0.16,pivot+_rot.z*0.22,0.16,STEEL)
	var tilt := _rot*Basis(Vector3.BACK,-0.53)
	for i in 8:
		_batch.box(pivot-tilt.x*(0.19+i*0.39),Vector3(0.39,0.19,0.12),
				Color("ac4534") if i%2 else Color("d3c7a8"),tilt)
	_crate(-1.74,-0.44)


func _dressing_station() -> void:
	_bags(-0.37,1.15,4,3)
	_crate(-1.39,-0.09)
	_crate(-1.39,-0.96)
	var bed := _at(0.82,-0.33,0.53)
	_box(bed,Vector3(2.11,0.15,1.14),ARMY)
	_box(bed+UP*0.1,Vector3(1.45,0.11,0.94),Color("d1c4a2"))
	for side: float in [-1,1]:
		_box(bed+_rot.z*0.58*side,Vector3(2.57,0.13,0.12),PLANK)
		_box(bed+_rot.x*0.78*side-UP*0.32,Vector3(0.11,0.67,1.04),IRON)
	_block(0.82,-0.33,2.2,1.18)
	vaults.append(blockers.back())
	# A field dressing pennant fixed to the crates stays visible from above.
	var mast := _at(-1.72,-0.93)
	_box(mast+UP*1.24,Vector3(0.086,2.56,0.086),TIMBER)
	var cloth := _rot*Basis(Vector3.RIGHT,-0.57)
	var flag := mast+UP*2.0+cloth.x*0.58
	_batch.box(flag,Vector3(1.14,0.94,0.048),ICE,cloth)
	_batch.box(flag,Vector3(0.72,0.25,0.06),Color("a73e31"),cloth)
	_batch.box(flag,Vector3(0.25,0.72,0.07),Color("a73e31"),cloth)
	var lid := _at(-1.39,-0.49,0.79)
	_box(lid,Vector3(1.02,0.06,1.13),ICE)
	_box(lid+UP*0.05,Vector3(0.83,0.06,0.27),Color("a73e31"))
	_box(lid+UP*0.06,Vector3(0.27,0.06,0.83),Color("a73e31"))


func _salvage(logs: bool) -> void:
	# Stacked sleepers and torn corrugated plating leave different silhouettes.
	_bags(-1.45,0.32,2,4)
	_block(0.94,0,2.64,0.94)
	var foot := _at(0.94,0)
	for side: float in [-1,1]:
		_box(foot+_rot.x*side*0.91+UP*0.78,Vector3(0.17,1.89,0.25),CHAR)
	if logs:
		for i in 5:
			var p := foot+UP*(0.12+i*0.29)+_rot.z*(0.066 if i%2 else -0.074)
			_box(p,Vector3(2.88-0.17*sin(i),0.32,0.68),TIMBER.lightened(0.06*(i%3)),0.05*sin(i))
		if _snow:
			_box(foot+UP*1.46-_rot.z*0.067,Vector3(2.84,0.12,0.66),ICE)
	else:
		for side: float in [-1,1]:
			var p := foot+_rot.x*side*0.62+_rot.z*0.27+UP*0.64
			var tilt := _rot*Basis(Vector3.BACK,side*0.11)
			_batch.box(p,Vector3(1.24,1.56,0.18),RUST if side>0 else STEEL,tilt)
			for i in 5:
				_batch.box(p+tilt.x*(i-2)*0.25+tilt.z*0.11,Vector3(0.069,1.58,0.09),IRON,tilt)
		_batch.beam(_at(0.17,-0.91),_at(1.94,0.12,1.57),0.18,TIMBER)
	# Nails, chipped cobbles and disturbed earth at the base.
	for i in 9:
		var chip := _at(sin(i*2.14)*2.09,0.83+0.17*cos(i),0.12)
		_batch.rock(chip,Vector3(0.43,0.23,0.26),RUST if i%3 else STEEL,_rot*Basis(UP,i))


func _at(x: float, z: float, h := 0.0) -> Vector3:
	var p := _here + _right*x + _front*z
	return Vector3(p.x,_ground.height_at(p)+h,p.y)


func _box(p: Vector3, size: Vector3, color: Color, turn := 0.0) -> void:
	_batch.box(p,size,color,_rot * Basis(UP,turn))


func _block(x: float, z: float, w: float, d: float) -> void:
	blockers.append(_bounds(_here + _right*x + _front*z,w*0.5,d*0.5))


# Split diagonal obstructions into short spans. A single axis-aligned collider
# around a long, angled parapet would also close its own firing position.
func _bags(x: float, z: float, count: int, courses: int, turn := 0.0) -> void:
	var along := Vector2(cos(turn),-sin(turn))
	var start := Vector2(x,z) - along * (0.45 * (count-1))
	var phase := _here.x * 0.6 + _here.y * 0.3 + x
	for i in count:
		var p := start + along * (i * 0.9)
		var offset := p + along.orthogonal() * sin(phase+i*1.26)*0.12
		var anchor := _at(offset.x,offset.y)
		var layers := courses - int(sin(phase+i*2.14) > 0.72)
		for j in layers:
			var off := (0.14 if j % 2 else -0.08) + 0.06*sin(i+j*2.31)
			var shade := 0.08 * ((i*3+j) % 4)
			var q := anchor + (_rot.x*along.x + _rot.z*along.y) * off + UP * (0.09+j*0.24)
			var basis := _rot * Basis(UP,turn + sin(phase+i*5+j) * 0.25)
			_batch.sandbag(q,Vector3(1.03,0.34,0.67),_bag.darkened(shade),basis)
			if _snow and j == layers-1 and cos(i*2.08+phase) > -0.55:
				_batch.sandbag(q+UP*0.14,Vector3(0.93,0.115,0.61),ICE,basis)
		if i % 2 == 0:
			var span := 0.9 if i == count-1 else 1.8
			p += along * ((span-0.9)*0.5)
			_block(p.x,p.y,span if turn == 0 else 0.61,0.61 if turn == 0 else span)
			if courses <= 4:
				vaults.append(blockers.back())


# Dig the entire network before placing revetments so branches use the
# lowest floor, and the neighbouring wall never closes a communication trench.
func _lines(plans: Array) -> void:
	var joins := {}
	for line in plans:
		for pair in line.points:
			var p := _xz(pair)
			joins[p] = joins.get(p,0)+1
	for index in plans.size():
		var line: Dictionary = plans[index]
		for i in range(1,line.points.size()):
			var a := _xz(line.points[i-1])
			var b := _xz(line.points[i])
			var axis := a.direction_to(b)
			var mid := (a+b)*0.5
			var length := a.distance_to(b)*0.5
			var front: Vector2 = -axis.orthogonal()*line.side
			_dig("line_%d"%index,mid,axis,front,length,
				i == 1 and joins[a] == 1,i == line.points.size()-1 and joins[b] == 1)
			for j in ceili(length/2):
				var area := Rect2(a+axis*(j*4+2),Vector2.ZERO).grow(4)
				footprints.append(area)
				_blocked.append(area)
	for span in trenches:
		if _site != span.site and not _site.is_empty():
			_flush()
		_site = span.site
		_front = span.front
		_right = _front.orthogonal()
		_here = span.pos
		_rot = Basis(Vector3(_right.x,0,_right.y),UP,Vector3(_front.x,0,_front.y))
		_revet(span)
	if not trenches.is_empty():
		_flush()


# Reserve the line of fire only after emplacement, road and doorway
# footprints are known. Leave a walkable channel between the shell holes.
func _approaches() -> void:
	var sector := ""
	for i in trenches.size():
		var span: Dictionary = trenches[i]
		if not span.site.begins_with("line_"):
			break
		if not sector.is_empty() and sector != span.site:
			_flush()
		sector = span.site
		_begin(sector+"_approach",span.pos,span.front)
		var spread := minf(6.3,span.length*0.56)
		if _place(-spread,10.8+sin(i)*1.7,3.4,3.4,2):
			_impact(2.7)
			# Splintered stumps share the outer rim. Keep the bed clear.
			for j in 4:
				var foot := _at(2.36+0.21*sin(i+j),j*0.63-1)
				var tip := foot+UP*(0.48+0.28*cos(i+j*4.2))+_rot.x*(0.29+0.34*sin(j))
				_tube(foot-UP*0.11,tip,0.09 if j else 0.22,CHAR)
				_batch.beam(tip,tip+UP*0.14+_rot.x*0.09,0.058,PLANK)
		if i%5 == 4 and _place(spread,17,3.6,2.1,2):
			_wreck()
		elif i%3 == 0 and _place(spread,14,5.1,1.5,2):
			_obstacles()
		elif i%3 == 1 and _place(spread,13,5.1,1.1,2):
			_wire()
	if not sector.is_empty():
		_flush()


func _dig(site: String, p: Vector2, axis: Vector2, front: Vector2,
		half: float, start: bool, end: bool) -> void:
	trenches.append({"site":site,"pos":p,"axis":axis,"front":front,"length":half,
		"depth":TRENCH_DEPTH,"floor":_ground.grade_at(p),"ramp_a":start,"ramp_b":end})
	_ground.cut(p,axis,half,LIP+0.12,TRENCH_DEPTH,"trench",front,start,end)


func _trench() -> void:
	posts[_site].trench = _here
	_dig(_site,_here,_right,_front,7.5,true,true)
	_revet(trenches.back())


func _revet(span: Dictionary) -> void:
	var half: float = span.length
	var a := -half + (1.30 if span.ramp_a else -1.14)
	var b := half - (1.30 if span.ramp_b else -1.14)
	if span.axis.dot(_right)<0:
		var end := -a
		a = -b
		b = end
	# Broken duckboards leave patches of exposed mud. Always clear the
	# junction throat, including where a branch meets the line at an angle.
	var phase := _here.x+_here.y*1.81
	var ascent: float = (_ground.grade_at(_here+_right*half)-_ground.grade_at(_here-_right*half))/(half*2)
	var climbing := absf(ascent)>0.14
	for i in range(-floori(half*1.86)+2,floori(half*1.86)-1):
		if not climbing and sin(phase+i*1.4) < -0.76:
			continue
		var x := i*0.53+sin(i*3.7)*0.05
		var length := 0.68+0.15*cos(i*6.7+phase)
		if climbing and i%2 == 0:
			# Logs pinned across a steep cut hold the soil as a series of
			# low treads. Only a few centimetres stand proud of the floor.
			var line := x - signf(ascent)*0.06
			_batch.beam(_at(line,-0.92,-0.061),_at(line,0.92,-0.061),0.22,PLANK)
			for s: float in [-1,1]:
				var pin := _at(line-signf(ascent)*0.12,0.86*s)
				_batch.cylinder(pin,0.073,0.31,CHAR)
		else:
			var float_y := -0.092+0.013*cos(phase+i*17.0)
			_batch.beam(_at(x,-length,float_y),_at(x+sin(i*45.0)*0.13,length,float_y),
					0.21+0.041*sin(phase+i),TIMBER.lerp(PLANK,absf(sin(phase+i*0.84))))
	var pieces := ceili((b-a)/0.64)
	var stride := (b-a)/pieces
	for side: float in [-1,1]:
		var outward := _front*side
		for i in pieces:
			var x := a + (i+0.5)*stride
			var crest := _here + _right*x + outward*LIP
			# Another trench floor under this lip means an open passage.
			var beyond := crest + outward*0.42
			if _ground.grade_at(beyond) - _ground.height_at(beyond) > 0.32:
				continue
			var step := _here + _right*x + outward*0.67
			var bed: float = _ground.height_at(step)
			var grade: float = _ground.grade_at(crest)
			var f := phase+i*2.16
			var cap := 0.1
			if side > 0:
				# A notch at each firing bay. The crest lies between the
				# crouching and standing muzzle heights on sloping ground.
				cap = clampf(bed+1.19+0.1*sin(f*0.36)-grade,0.14,0.52)
				var fill := _bag.darkened(0.14+0.09*cos(f))
				var o := Vector3(crest.x,grade,crest.y)+_rot.z*(0.12+0.10*sin(f))
				var tilt := _rot * Basis(UP,0.33*cos(f)) * Basis(Vector3.RIGHT,0.12*sin(f))
				if sin(f*0.22)>-0.82:
					_batch.sandbag(o+UP*(cap*0.29),Vector3(0.87,cap*1.4,0.67),fill,tilt)
					if _snow and sin(f)>-0.48:
						_batch.sandbag(o+UP*(cap*0.86),Vector3(0.78,0.116,0.55),ICE,tilt)
				else:
					# Shell damage leaves short stretches of bare earth and wire mesh.
					_batch.rock(o,Vector3(1.19,cap*1.87,0.99),TIMBER.darkened(0.21),tilt)
				if cos(f*0.37)<0.79:
					var spoil := _at(x,2.09+0.23*sin(f),-0.04)
					_batch.rock(spoil,Vector3(1.51,0.31+0.21*sin(f),1.17),Color("96a1aa") if _snow else TIMBER.darkened(0.21),tilt)
			# Shoring, posts and one shared solid edge. Short spans follow
			# a diagonal line without boxing in the floor or the outer bank.
			var h := clampf(grade-bed+0.19,0.33,1.26)
			var timber := Vector3(crest.x,grade,crest.y)-_rot.z*side*0.13
			var iron := _ash and sin(phase+i*0.21)>0.3
			var shade := IRON.lerp(RUST,0.36) if iron else TIMBER.lerp(PLANK,0.28+0.26*sin(f))
			var incline: float = (_ground.grade_at(crest+_right*0.3)-_ground.grade_at(crest-_right*0.3))/0.6
			var basis := _rot * Basis(Vector3.BACK,atan(incline))
			_batch.box(timber+UP*(0.05-h*0.5),Vector3(stride+0.021,h,0.32),shade,basis)
			var trim := timber+UP*(0.062+0.014*cos(f))+_rot.z*side*0.128
			_batch.box(trim,Vector3(stride+0.018,0.119,0.57),shade.darkened(0.25),basis)
			if i % 3 == 0:
				_batch.box(timber-_rot.z*side*0.17+UP*(0.13-h*0.5),Vector3(0.15,h+0.15,0.16),
						IRON if iron else TIMBER.darkened(0.26),_rot*Basis(Vector3.RIGHT,0.08*sin(f)))
			if side < 0:
				if _snow and sin(f*0.42)>0.04:
					_batch.sandbag(trim+UP*0.055,Vector3(0.98,0.095,0.49),ICE,basis)
				if i == floori(pieces*0.5) or (pieces>26 and i%15==5):
					_firing_bay(timber,f)
				if sin(f)<0.7:
					var rise := _at(x,-1.73+0.22*sin(f),-0.048)
					var colour := Color("a9bcc6") if _snow else shade.darkened(0.23)
					_batch.rock(rise,Vector3(1.29,0.31+0.17*cos(f),1.03),colour,basis)
			var d := _right*stride*0.5
			var wall := _bounds(crest,stride*0.5,0.19)
			blockers.append(wall)
			lips[wall] = {"normal":outward,"a":crest-d,"b":crest+d,"cap":cap}


# A field set, ammunition by the firing step, or a broken shovel left at
# the parapet. Keep the prop on the sill, off the walking line.
func _firing_bay(sill: Vector3, f: float) -> void:
	var p := sill+UP*0.12
	if sin(f) < -0.42:
		var grip := p+UP*0.89+_rot.x*0.34
		_batch.beam(p-UP*0.46,grip,0.064,PLANK)
		_batch.box(p-UP*0.47,Vector3(0.25,0.36,0.08),STEEL,_rot*Basis(Vector3.BACK,-0.26))
		_batch.beam(grip-_rot.x*0.11,grip+_rot.x*0.11,0.071,TIMBER)
		return
	var radio := cos(f)<0
	var o := p+UP*0.164-_rot.z*0.08
	_box(o,Vector3(0.61,0.39,0.42),IRON if radio else ARMY)
	for side: float in [-1,1]:
		_box(o+_rot.x*side*0.22,Vector3(0.064,0.414,0.436),STEEL if radio else TIMBER)
	if radio:
		_batch.beam(o+UP*0.17,o+UP*1.57-_rot.z*0.19,0.026,IRON)
		_box(o+_rot.z*0.22,Vector3(0.27,0.11,0.026),BRASS)
	else:
		_box(o+UP*0.209,Vector3(0.24,0.017,0.15),BRASS)
		for j in 5:
			var q := o+_rot.x*(0.37+j*0.078)-UP*0.145+_rot.z*(0.06*sin(j*12.1))
			_batch.cylinder(q,0.031,0.19,BRASS,_rot*Basis(Vector3.RIGHT,PI*0.5+sin(j)*0.42))


# Find the closest usable handhold on this side. The crossing clears
# adjacent low timbers at a bend, never a separate obstacle behind them.
func trench_crossing(p: Vector2, map, facing: Vector2, nearby := []) -> Dictionary:
	var best := INF
	var choice := {}
	for wall: Rect2 in nearby:
		if not lips.has(wall) or not wall.grow(1.1).has_point(p):
			continue
		var piece: Dictionary = lips[wall]
		var normal: Vector2 = piece.normal
		var across := (wall.get_center()-p).dot(normal)
		var dir := normal * signf(across)
		var grip := Geometry2D.get_closest_point_to_segment(p,piece.a,piece.b)
		var cost := p.distance_to(grip) - facing.dot(dir)*0.72
		if cost >= best or p.distance_to(grip)>1.21:
			continue
		var to := grip + dir * (1.14 if across > 0 else 0.96)
		if not map.walkable(to,0.02) or not map.clear_span(p,to,Rect2(),true):
			continue
		if (_ground.grade_at(to)-_ground.height_at(to)>0.24) == (across>0):
			continue # landing across a second lip at a fork
		var base: float = _ground.height_at(p)
		var lip: float = _ground.grade_at(grip)+piece.cap
		var dest: float = _ground.height_at(to)
		best = cost
		choice = {"type":"trench","foot":p,"top":to,"grip":grip,"base_y":base,
				"height":maxf(lip,maxf(base,dest)+0.1)-base,"outward":across>0}
	return choice


func _spoil(reach: float, lip: float) -> void:
	var soil := Color("64503b") if not _snow else Color("88949e")
	for i in range(-floori(reach*2),floori(reach*2)+1):
		var phase := _here.x + i * 2.46
		var scale := 0.85 + sin(phase)*0.46
		var p := _at(i*0.5,lip+0.25*sin(phase*2.6),0.03)
		_batch.rock(p,Vector3(1.34,0.47,0.95)*scale,soil.darkened(0.23*absf(cos(phase))),Basis(UP,phase))


func _impact(r: float) -> void:
	craters.append({"site":_site,"pos":_here,"radius":r,"depth":0.78,"floor":_ground.height_at(_here)})
	_ground.cut(_here,_right,r,r,0.78,"crater")
	var soil := Color("545962") if _snow else Color("594334")
	for i in 43:
		var phase := _here.y + i*1.19
		var dir := Vector2.from_angle(_here.x+i*2.4)
		var p := dir * (r - 0.35 + sin(phase)*1.12)
		var size := (0.57 + 0.36*cos(phase*2.7)) if i<14 else (0.14 + 0.13*sin(phase*1.6))
		_batch.rock(_at(p.x,p.y),Vector3(size*1.85,size*0.64,size),
				soil.lerp(CHAR,absf(cos(phase))),Basis(UP,phase))


func _tube(origin: Vector3, end: Vector3, radius: float, color: Color, batch: Batch = _batch) -> void:
	var axis := end-origin
	batch.cylinder((origin+end)*0.5,radius,axis.length(),color,Basis(Quaternion(UP,axis.normalized())))


func _gun_screen() -> void:
	# The return walls carry the reinforcement. Keep the crew's exit open.
	var flank := -1 if _side<0 else 1
	var urban := _ash and not _beach
	if urban:
		# Brick piers with a broken steel lintel salvaged from the block.
		for s: float in [-1,1]:
			var length := 1.82 if s==flank else 0.82
			var corner := _at(2.34*s,-1.52)
			var top := corner+UP*length
			_batch.beam(corner-UP*0.18,top,0.51,RUST.darkened(0.29))
			_batch.beam(top,top+UP*0.22,0.56,STEEL)
			_batch.beam(top,top-_rot.x*s*0.19+UP*0.88,0.057,IRON)
			_batch.beam(top,_at(2.3*s,0.32,0.47),0.21,CHAR)
			_batch.beam(top,_at(2.3*s,-0.35,length*0.91),0.19,IRON)
	elif _snow and not _beach:
		# Snow lodged on the weather side of a crib of peeled logs.
		for j in 4:
			var h := 0.68+j*0.21
			var a := _at(2.36*flank,-1.88,h)
			var b := _at(2.36*flank,0.89-0.13*j,h)
			_tube(a,b,0.15,PLANK.darkened(0.12*(j%3)))
			if j==3:
				_batch.beam(a+UP*0.108,b+UP*0.108,0.14,ICE)
		for end in [-1.58,0.24]:
			_batch.beam(_at(2.56*flank,end,-0.12),_at(2.56*flank,end,1.66),0.17,TIMBER)
	else:
		for s: float in [-1,1]:
			var post := _at(2.3*s,-1.74)
			_batch.beam(post-UP*0.12,post+UP*2.29,0.14,TIMBER)
			_batch.beam(post+UP*2.14,_at(2.3*s,0.45,0.75),0.1,TIMBER)
		_batch.beam(_at(-2.3,-1.74,2.26),_at(2.3,-1.74,2.26),0.18,TIMBER)
		for i in 7:
			var x := i*0.67-2.0
			_batch.beam(_at(x,-1.79,2.3),_at(x,-1.83,1.98-absf(sin(i+_here.x))*0.29),0.41,ARMY.darkened(0.12*(i%3)))


func _mg_nest(exposed := false) -> void:
	if not posts[_site].has("mg"):
		posts[_site].mg = _here
	if exposed:
		# Breached flank. The short return and fallen posts leave a side entrance.
		_bags(-0.32,1.28,5,3)
		_bags(-2.35,-0.42,3,4,PI*0.5)
		_bags(2.01,0.55,2,2,PI*0.5)
		_batch.beam(_at(-2.42,-1.71),_at(-2.36,-1.6,1.74),0.17,TIMBER)
		_batch.beam(_at(-2.48,-1.8,1.21),_at(-1.86,0.85,0.16),0.2,TIMBER)
		_batch.beam(_at(1.65,0.71,0.31),_at(2.77,-1.8),0.19,CHAR)
	else:
		_bags(0,1.28,6,4)
		for s: float in [-1,1]:
			_bags(s*2.35,-0.78,4,3,PI*0.5)
		_gun_screen()
	_spoil(2.5,1.79)
	# Keep the tripod fixed. The receiver, shield and belt traverse as one.
	var hub := _at(0,0,1.07)
	hub.y = maxf(hub.y,_at(0,1.28,0.99).y)
	for s: float in [-1,1]:
		_batch.beam(hub,_at(0.76*s,-1.04,-0.06),0.125,IRON)
	_batch.beam(hub,_at(0,0.83,-0.04),0.16,IRON)
	_batch.cylinder(hub,0.25,0.26,STEEL)
	var breech := hub + UP*0.32
	var muzzle := _rot.z*2.90
	var gun := Mount.create(self,emplacements,"mg_nest",_site,breech,_front,55.0,
			_at(0.12,-1.31),breech+muzzle)
	var parts := Batch.new()
	var grip := -_rot.z*0.62
	emplacements.back().grip = grip
	for s: float in [-1,1]:
		parts.box(_rot.x*(s*0.17)+grip,Vector3(0.09,0.43,0.11),TIMBER,_rot)
		parts.box(_rot.x*(s*0.5)+_rot.z*0.31,Vector3(0.55,0.69,0.08),ARMY,_rot)
		parts.box(_rot.x*(s*0.5)+_rot.z*0.36,Vector3(0.24,0.10,0.035),CHAR,_rot)
	parts.box(Vector3.ZERO,Vector3(0.41,0.43,1.18),IRON,_rot)
	parts.box(UP*0.24,Vector3(0.32,0.09,0.77),STEEL,_rot)
	parts.box(-_rot.x*0.46-UP*0.23,Vector3(0.48,0.56,0.54),ARMY,_rot)
	for i in 6:
		parts.box(-_rot.x*(0.22+i*0.064)+UP*0.09,Vector3(0.048,0.08,0.29),BRASS,_rot)
	_tube(Vector3.ZERO,_rot.z*2.67,0.094,CHAR,parts)
	_tube(_rot.z*0.51,_rot.z*1.72,0.175,IRON,parts)
	for t: float in [0.61,1.61]:
		_tube(_rot.z*t,_rot.z*(t+0.09),0.19,STEEL,parts)
	_tube(_rot.z*2.67,muzzle,0.15,IRON,parts)
	parts.flush(gun,_finish)
	# The rear legs flank the gunner. One bounding box would fill the gap
	# between them, especially for a diagonal emplacement.
	_block(0,0.17,0.92,1.07)
	for s: float in [-1,1]:
		_block(0.76*s,-1.04,0.19,0.23)
	_crate(-1.31,-1.46)


func _mortar_pit() -> void:
	posts[_site].mortar = _here
	_ground.cut(_here,_right,3.22,3.22,0.76,"crater")
	# Open rear for the crew, breastwork toward the enemy.
	var chipped := _ash or _beach
	_bags(-0.42*_side if chipped else 0,2.65,3 if chipped else 5,3 if _snow else 2)
	for s: float in [-1,1]:
		var long_side := s==_side
		_bags(s*2.61,0.01 if long_side else 0.85,4 if long_side else 2,3 if long_side else 2,PI*0.5)
	var foot := _at(0,-0.35,0.12)
	var direction := (UP + _rot.z*0.56).normalized()
	var muzzle := direction*2.25
	_batch.cylinder(foot,0.69,0.24,IRON)
	var gun := Mount.create(self,emplacements,"mortar_pit",_site,foot,_front,180.0,
			_at(-0.12,-1.74),foot+muzzle)
	var parts := Batch.new()
	# A fixed adjustment yoke behind the turntable keeps the operator clear
	# when the tube is traversed back towards the seat.
	var grip := _at(0,-1.13,0.92)
	emplacements.back().controls = grip
	_batch.beam(foot-_rot.z*0.52,grip,0.11,STEEL)
	_box(grip,Vector3(0.46,0.09,0.11),IRON)
	for s: float in [-1,1]:
		_box(grip+_rot.x*(s*0.17),Vector3(0.087,0.27,0.085),TIMBER)
	# Both braces ride the circular plate. A ground-anchored bipod would
	# sweep through the operator and sink into the pit wall when turned.
	for s: float in [-1,1]:
		parts.beam(_rot*Vector3(0.49*s,0.09,0.34),direction*1.46,0.105,ARMY)
	_tube(Vector3.ZERO,direction*2.23,0.19,ARMY,parts)
	_tube(direction*2.0,direction*2.23,0.23,STEEL,parts)
	_tube(direction*2.23,muzzle,0.16,CHAR,parts)
	parts.box(direction*1.39,Vector3(0.75,0.23,0.38),IRON,_rot)
	parts.flush(gun,_finish)
	_block(0,0.27,1.48,1.49)
	_crate(1.34,-1.23)


func _blockhouse() -> void:
	posts[_site].blockhouse = _here
	# A squat sealed casemate with recessed embrasures and an armoured cap.
	var p := _at(0,0)
	var stone := Color("504d46") if _ash else Color("77796a")
	_box(p-UP*0.06,Vector3(6.94,2.9,5.38),stone.darkened(0.22))
	_box(p+UP*1.51,Vector3(6.69,0.46,5.22),stone)
	_box(p+UP*1.93,Vector3(5.97,0.55,4.57),CHAR)
	for s: float in [-1,1]:
		_box(p+UP*1.95+_rot.x*s*2.72,Vector3(1.18,0.56,5.13),stone)
		_box(p+UP*1.95+_rot.z*s*1.85,Vector3(1.30,0.61,1.38),stone)
		var barrel := p+UP*1.94+_rot.x*s*1.34+_rot.z*2.19
		var muzzle := _rot.z*1.13
		var gun := Mount.create(self,emplacements,"bunker_mg",_site,barrel,_front,20.0,
				_at(s*1.34,-4.31),barrel+muzzle)
		emplacements.back().remote = true
		var parts := Batch.new()
		_tube(Vector3.ZERO,muzzle,0.116,IRON,parts)
		parts.flush(gun,_finish)
	_box(p+UP*2.47,Vector3(7.29,0.62,5.73),stone)
	_box(p+UP*2.85,Vector3(6.64,0.19,5.18),ICE if _snow else stone.darkened(0.20))
	var hatch := p+UP*2.99-_rot.x*1.70*_side-_rot.z
	_batch.cylinder(hatch,0.84,0.18,IRON)
	_batch.cylinder(hatch+UP*0.13,0.73,0.13,ARMY)
	_spoil(3.32,2.83)
	if _ash or _beach or _site.hash() % 3 == 1:
		# Exposed roof reinforcement and scorched masonry.
		var scar := p+_rot.x*_side*1.6+UP*2.96+_rot.z*0.77
		_batch.rock(scar,Vector3(3.23,0.27,2.52),CHAR,_rot)
		for i in 6:
			var q := scar+_rot.x*(i-2.5)*0.44
			_batch.beam(q,q+UP*(0.35+0.22*sin(i))+_rot.z*0.46,0.064,RUST)
			_batch.rock(q+_rot.z*(0.71+0.37*cos(i)),Vector3(0.89,0.73,0.94),stone.darkened(0.3),_rot * Basis(UP,i))
		for i in 13:
			var q := _at(_side * (2.9+sin(i)*0.72),cos(i*1.67)*2.65,0.16)
			_batch.rock(q,Vector3(1.29,0.82,1.24),stone.darkened(absf(sin(i))*0.5),_rot * Basis(UP,i))
	elif _side < 0:
		# Earth-covered bunker with exposed timber ties on the uphill side.
		for i in 19:
			var q := p + UP*2.96 + _rot.x*(i*0.29-2.72) + _rot.z*(0.95+sin(i*1.2)*0.58)
			var earth := Color("6c6951") if not _snow else Color("c5d1d8")
			_batch.rock(q,Vector3(1.67,0.78+0.4*cos(i),2.25),earth.darkened(0.22*absf(sin(i))),_rot * Basis(UP,i))
		for i in 4:
			var q := p+_rot.x*(i*0.41-1.86)+UP*2.97
			_tube(q-_rot.z*2.50,q+_rot.z*2.27,0.23,TIMBER)
	else:
		for i in 5:
			_batch.rock(p+_rot.x*(i*0.86-0.74)*_side+UP*3.0+_rot.z*1.76,
					Vector3(1.23,0.56,0.85),_bag,_rot * Basis(UP,sin(i)*0.35))
		for i in 4:
			var q := p+_rot.x*_side*1.70+UP*2.98+_rot.z*(i*0.37-1.66)
			_tube(q-_rot.x,q+_rot.x,0.19,ICE if _snow else TIMBER)
	for i in 3:
		_block((i-1)*2.28,0,2.31,5.33)


func _wire() -> void:
	# A damaged stake pulls the whole coil down. The top and bottom
	# strands bow towards the same point instead of hovering at full height.
	var phase := _here.x*0.49+_here.y*0.12
	var heights := PackedFloat32Array()
	for i in 6:
		var x := (i-2.5)*1.88
		var h := 1.31 + 0.16*cos(phase+i*0.62) - 0.65*pow(maxf(0,sin(phase+i*1.32)),6)
		heights.append(h)
		var head := _at(x+0.17*sin(i*1.8),0.15*cos(phase+i),h)
		_batch.beam(_at(x,0,-0.16),head,0.13,TIMBER)
		if h<1.0:
			_batch.beam(head,head+UP*0.17-_rot.x*0.08,0.082,PLANK)
		elif _snow:
			_box(head,Vector3(0.16,0.09,0.16),ICE)
		if i<5:
			_block(x+0.94,0,1.9,0.57)
	var last := Vector3.ZERO
	var strand := Vector3.ZERO
	for i in 81:
		var x := -4.7+i*0.1175
		var n := mini(floori(i/16.0),4)
		var t := i/16.0 - n
		var h := lerpf(heights[n],heights[n+1],t)-0.11*sin(t*PI)
		var z := 0.15*lerpf(cos(phase+n),cos(phase+n+1),t)
		var angle := phase+TAU*i/8 + 0.5*sin(i*0.38)
		var p := _at(x,z+sin(angle)*0.39,(0.51+cos(angle)*0.35)*h)
		if i>0:
			_batch.beam(last,p,0.046,STEEL if _ash else IRON)
		if i%4 == 0:
			_batch.beam(p-_rot.x*0.12-UP*0.12,p+_rot.x*0.12+UP*0.12,0.051,IRON)
			var upper := _at(x,z,h*0.87)
			if i>0:
				_batch.beam(strand,upper,0.05,IRON)
			strand = upper
		last = p


func _obstacles() -> void:
	var count := 3 if _here.x > _base.x else 4
	for i in count:
		var x := (i-(count-1)*0.5)*(2.46 if count==4 else 3.43) + 0.12*sin(_here.y+i)
		var z := 0.24 * sin(_here.x+i*2.15)
		var p := _at(x,z,0.84)
		var tilt := sin(_here.x+i*1.24)
		var basis := _rot * Basis(UP,tilt*0.58) * Basis(Vector3.RIGHT,tilt*0.27)
		for angle: float in [-PI*0.25,PI*0.25]:
			var beam := basis * Basis(Vector3.BACK,angle)
			_batch.box(p,Vector3(0.21,2.89,0.28),IRON,beam)
			for s: float in [-1,1]:
				_batch.box(p+beam.z*s*0.14,Vector3(0.36,2.91,0.055),RUST,beam)
		_batch.box(p,Vector3(0.27,0.26,2.45),IRON,basis)
		_batch.box(p,Vector3(0.57,0.61,0.52),STEEL,basis)
		_block(x,z,1.79,1.77)


func _crate(x: float, z: float) -> void:
	var p := _at(x,z,0.34)
	_box(p-UP*0.47,Vector3(1.08,0.49,0.74),TIMBER)
	_box(p,Vector3(1.14,0.81,0.78),PLANK)
	for s: float in [-1,1]:
		_box(p+_rot.x*s*0.4,Vector3(0.1,0.87,0.85),TIMBER)
	_box(p+UP*0.42,Vector3(0.42,0.04,0.20),BRASS)
	_block(x,z,1.14,0.78)


func _supply() -> void:
	posts[_site].supply = _here
	for i in 4:
		var x := -1.58 + (i%2)*0.93
		var z := -0.48 + floori(i*0.5)*0.95
		if i == 0 and _here.x > _base.x:
			var can := _at(x,z,0.42)
			_tube(can-_rot.x*0.61,can+_rot.x*0.61,0.43,IRON)
			_tube(can-_rot.x*0.44,can+_rot.x*0.44,0.44,RUST)
			continue
		var p := _at(x,z,0.54)
		_batch.cylinder(p,0.44,1.25,RUST if i != 1 else ARMY)
		_batch.cylinder(p,0.451,0.24,BRASS)
		for h: float in [-0.29,0.29,0.61]:
			_batch.cylinder(p+UP*h,0.459,0.062,IRON)
		_batch.cylinder(p+UP*0.66+_rot.x*0.24,0.077,0.08,STEEL)
	_block(-1.11,0,1.8,1.81)
	_crate(0.71,-0.63)
	_crate(1.21,0.38)


func _wreck() -> void:
	# Burnt lorry. Broken windscreen pillars, bent load rails and a lost wheel.
	var p := _at(0,0,0.55)
	var along := _at(-2.2,0).direction_to(_at(2.2,0))
	var across := _at(0,-1.0).direction_to(_at(0,1.0))
	var hull := Basis(along,across.cross(along),across).orthonormalized()
	_batch.box(p,Vector3(5.96,0.47,2.07),CHAR,hull)
	_batch.box(p+hull.x*1.53+hull.y*0.56,Vector3(2.55,0.73,2.0),RUST,hull)
	_batch.box(p+hull.x*2.81+hull.y*0.54,Vector3(0.12,0.74,1.52),IRON,hull)
	for s: float in [-1,1]:
		var edge := p+hull.z*s*1.03
		_batch.box(edge-hull.x*1.45+hull.y*0.49,Vector3(2.86,0.58,0.12),TIMBER,hull)
		_batch.beam(edge+hull.x*0.38,edge+hull.x*0.61+hull.y*1.85,0.14,IRON)
		_batch.beam(edge+hull.x*1.72,edge+hull.x*1.37+hull.y*1.57,0.12,IRON)
		for x: float in [-2.17,-1.03,2.19]:
			if s == 1 and x > 0:
				continue
			var axle := _at(x,s*1.01,0.4)
			_tube(axle-_rot.z*0.2,axle+_rot.z*0.2,0.53,CHAR)
			_tube(axle-_rot.z*0.22,axle+_rot.z*0.22,0.29,RUST)
	_batch.box(p+hull.x+hull.y*1.74,Vector3(1.40,0.12,2.19),IRON,hull * Basis(Vector3.BACK,-0.22))
	_batch.cylinder(_at(2.43,1.45,0.12),0.49,0.31,CHAR)
	if sin(_here.y*0.36+_here.x)>-0.08:
		# Fire has stripped the canvas. The bent bows and one remnant
		# distinguish the supply carrier from an open coal lorry.
		for i in 3:
			var foot := p+hull.x*(-2.54+1.07*i)+hull.y*0.62
			var peak := foot+hull.y*(1.35-0.24*i)+hull.x*(0.21*i)
			for s: float in [-1,1]:
				var knee := foot+hull.z*s*0.96+hull.y*(0.9-i*0.23)
				_batch.beam(foot+hull.z*s*0.96,knee,0.086,RUST)
				_batch.beam(knee,peak,0.079,IRON)
			if i==0:
				_batch.box(peak-hull.z*0.48-hull.y*0.22+hull.x*0.31,Vector3(0.83,0.085,1.11),
						ARMY.darkened(0.41),hull*Basis(Vector3.RIGHT,-0.41))
	for i in 6:
		var q := p+hull.x*(i*0.45-2.5)+hull.y*0.44
		_batch.rock(q,Vector3(1.18,0.94+sin(i)*0.58,1.72),CHAR if i%2 else IRON,hull)
	for i in 3:
		_block((i-1)*2.0,0,2.01,2.34)
