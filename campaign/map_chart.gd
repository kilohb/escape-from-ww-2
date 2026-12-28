extends Control

## One north-up projection for ink, labels and mouse hit testing.
signal chosen(item: Dictionary)
signal pointed(item: Dictionary)

const Insignia := preload("res://campaign/insignia.gd")
const INK := Color("2c281c")
const PAPER := Color("ecddb2")
const BLUE := Color("245768")
const RED := Color("9b3c2b")
const GOLD := Color("ffcd45")
const WHITE := Color("fff5d4")
const RADIUS := {"small": 10, "medium": 14, "large": 20}
const BUILDINGS := {
	"housing": Color("795940a8"), "market": Color("ac5d34b8"),
	"works": Color("6d3e36bc"), "freight": Color("4b5d5aba"), "ruin": Color("66524273"),
	"cottage": Color("7e5734a8"), "inn": Color("963e2ac6"), "barn": Color("604734b4"),
	"rorbu": Color("913b31ac"), "wharf": Color("405350bc"), "lodge": Color("845739a8"),
}

const DB := preload("res://campaign/map_db.gd")
const Terrain := preload("res://campaign/terrain.gd")
var ground: Terrain
var city
var tram_stops: Array[Vector2] = []
var interval: int
var elevation := ""
var measure := ""
var _mark := Vector2.INF
var _contours := PackedVector2Array()
var _indices := PackedVector2Array()
var _relief: Texture2D
var _summit := Vector3.ZERO
var _heights: Dictionary = {}
var _elevations: Dictionary = {}
var data: Dictionary
var state
var font: Font
var grain: Texture2D
var selected := ""
var hovered := ""
var focus_height := 0.0
var focus := Vector2.INF:
	set(value):
		if focus == value:
			return
		focus = value
		if not data.is_empty():
			_hover({})
			_layout()
			queue_redraw()
var labels := {}
var bounds: Rect2
var pixels_per_m: float
var _cell_m: int
var _places: Array
var _lake_access: Array[Dictionary] = []
var _roads: Array[Rect2] = []

func _ready() -> void:
	mouse_exited.connect(_hover.bind({}))

func setup(map: Dictionary, simulation, face: Font, texture: Texture2D) -> void:
	data = map
	state = simulation
	font = face
	grain = texture
	var span := Vector2(data.size_m[0], data.size_m[1])
	var available := (size - Vector2(48, 48)) / span
	pixels_per_m = minf(available.x, available.y)
	_cell_m = 50 if data.size_m[0] < 700 else 100
	bounds = Rect2((size - span * pixels_per_m) / 2, span * pixels_per_m)
	_places = data.hq_bases + data.facilities + data.zones + data.pois
	_lake_access.clear()
	for lake in data.lakes:
		if lake.has("bridge"):
			_lake_access.append({"id":"lake_bridge","pos":lake.bridge.back(),"name":"湖心島東橋","crossing":true})
			_lake_access.append({"id":"lake_swim","pos":[lake.pos[0],lake.pos[1]+lake.radii[1]+4],
					"name":"南汊下水點","crossing":true})
	_survey()
	_roads.clear()
	for road in data.highways + data.dirt_roads.filter(func(r): return r.get("tram",false) or r.get("rail",false)):
		var path := _path(road.points)
		for i in range(1, path.size()):
			var steps := ceili(path[i-1].distance_to(path[i]) / 12)
			for j in steps:
				var pos := path[i-1].lerp(path[i], float(j)/steps)
				_roads.append(Rect2(pos-Vector2(8,8),Vector2(16,16)))
	_hover({})
	_layout()
	queue_redraw()

# Tint and trace contours from a single survey of the playable surface.
func _survey() -> void:
	_contours.clear()
	_indices.clear()
	_heights.clear()
	_summit = Vector3.ZERO
	_relief = null
	interval = 5 if data.weather == "snow" else 2
	if not ground:
		return
	var cells := Vector2i((ground.bounds.size / 8).ceil())
	var step := ground.bounds.size / Vector2(cells)
	var heights := PackedFloat32Array()
	for z in cells.y + 1:
		for x in cells.x + 1:
			var p := ground.bounds.position + Vector2(x,z) * step
			var h := ground.height_at(p)
			heights.append(h)
			if h > _summit.z:
				var pin := size / 2 + p * pixels_per_m
				_summit = Vector3(pin.x,pin.y,h)
	var tint := Image.create_empty(cells.x,cells.y,false,Image.FORMAT_RGBA8)
	for z in cells.y:
		for x in cells.x:
			var i := z * (cells.x + 1) + x
			var ha := heights[i]
			var hb := heights[i+1]
			var hc := heights[i+cells.x+2]
			var hd := heights[i+cells.x+1]
			var t := (ha + hb + hc + hd) / (4 * maxf(1,_summit.z))
			var ink := Color("bfc995").lerp(PAPER, smoothstep(0,0.42,t))
			ink = ink.lerp(Color("c18b56"),smoothstep(0.42,1,t))
			tint.set_pixel(x,z,ink.darkened(clampf((ha-hc)*0.048,-0.075,0.15)))
			var a := ground.bounds.position + Vector2(x,z) * step
			var b := a + Vector2(step.x,0)
			var d := a + Vector2(0,step.y)
			_isolines([a,b,d],[ha,hb,hd],interval)
			_isolines([b,a+step,d],[hb,hc,hd],interval)
	_relief = ImageTexture.create_from_image(tint)

func _isolines(p: Array, y: Array, gap: int) -> void:
	var level := gap * maxi(1,ceili(float(y.min()) / gap))
	while level < y.max():
		for i in 3:
			if (y[i] <= level) != (y[i-1] <= level):
				var pos: Vector2 = p[i].lerp(p[i-1],inverse_lerp(y[i],y[i-1],level))
				var pin := size * 0.5 + pos * pixels_per_m
				if level % 10 == 0:
					_indices.append(pin)
					if not _heights.has(level):
						_heights[level] = PackedVector2Array()
					_heights[level].append(pin)
				else:
					_contours.append(pin)
		level += gap

func project(pos: Array) -> Vector2:
	return size / 2 + Vector2(pos[0], pos[1]) * pixels_per_m

func reference(pos: Array) -> String:
	var cell := (project(pos) - bounds.position) / (pixels_per_m * _cell_m)
	return String.chr(65 + floori(cell.x)) + str(1 + floori(cell.y))

static func clock(seconds: float) -> String:
	var t := ceili(seconds)
	return "%02d:%02d" % [floori(t / 60.0), t % 60]

static func status(f: Dictionary) -> String:
	if f.status == "destroyed":
		return "修復 " + clock(f.remaining)
	if f.status == "captured":
		return "已歸我方"
	match f.site.type:
		"artillery_site": return "敵軍炮擊"
		"supply_factory": return "敵軍增援"
		_: return "封鎖中"

func _hover(item: Dictionary, cursor := Vector2.INF) -> void:
	var id: String = item.get("id", "")
	var reading := ""
	var last_mark := _mark
	measure = ""
	_mark = Vector2.INF
	if ground and bounds.has_point(cursor):
		var p := Terrain.point(item.pos) if item else (cursor - size / 2) / pixels_per_m
		var h := ground.height_at(p)
		var depth := ground.swim_depth(p)
		reading = "水深 %.1f m" % depth if depth > 0.0 else "地面 %.1f m" % h
		h += depth
		if focus.is_finite():
			reading += "　高差 %+.1f m" % (h - focus_height)
			var span := focus.distance_to(p)
			measure = "直線 %.0f m　步行最少 %.1f 秒" % [span,span/DB.FOOT_SPEED]
			_mark = project([p.x,p.y])
	if id != hovered or reading != elevation or _mark != last_mark:
		queue_redraw()
		elevation = reading
		pointed.emit(item)
	if id != hovered:
		hovered = id
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if id else CURSOR_ARROW
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(item_at(event.position),event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var item := item_at(event.position)
		if item:
			chosen.emit(item)
		accept_event()

func item_at(p: Vector2) -> Dictionary:
	var nearest := {}
	var distance := 10.0
	for craft in data.beaches + data.naval_spawns + _lake_access:
		var r := project(craft.pos).distance_to(p)
		if r < distance:
			distance = r
			nearest = craft
	if nearest:
		return nearest
	for place in _places:
		for sub in place.get("sub_points", []):
			if project(sub).distance_to(p) <= 9:
				return place.merged({"pos": sub}, true)
		if labels[place.id].has_point(p) or project(place.pos).distance_to(p) <= _radius(place) + 4:
			return place
	for river in data.rivers:
		for crossing in river.crossings:
			if crossing.type == "bridge":
				continue # The bridge strongpoint owns this pin.
			if _crossing_label(river,crossing).has_point(p) or project(crossing.pos).distance_to(p) < 16:
				return {"id": crossing.type, "pos": crossing.pos, "crossing": true,
						"name": "淺灘" if crossing.type == "ford" else "木橋"}
	if ground and bounds.has_point(p):
		if city:
			for deck: Dictionary in city.terraces:
				if _plan_rect(deck.rim).grow(1.0).has_point(p):
					return {"id":"roof_"+str(deck.foot), "pos":[deck.foot.x,deck.foot.y],
							"name":"雙梯哨位　%.1f m ＋ %.1f m　點選飛到梯腳" % [deck.height,deck.upper.height]}
		return ground.street_at((p-size/2)/pixels_per_m,6/pixels_per_m)
	return {}

func _radius(place: Dictionary) -> int:
	if place.has("side"):
		return 22
	if place.has("type"):
		return 16
	return RADIUS.get(place.get("tier", ""), 11)

func _caption(place: Dictionary) -> String:
	if place.has("side"):
		return place.short_name + (" FOB" if place.side == "attack" else " HQ")
	return place.short_name if place.has("type") or place.name.length() > 6 else place.name

# Reserve worst-case countdown width up front. Capturing/repairing a site
# must not move the hit area from beneath the mouse.
func _layout() -> void:
	labels.clear()
	var occupied: Array[Rect2] = [Rect2(bounds.end-Vector2(61,82), Vector2(43,64))]
	if city:
		for deck in city.terraces:
			occupied.append(_plan_rect(deck.rim).grow(1.5))
	for marker in data.beaches + data.naval_spawns + _lake_access:
		occupied.append(Rect2(project(marker.pos)-Vector2(9,9),Vector2(18,18)))
	for stop in tram_stops:
		occupied.append(Rect2(size / 2 + stop * pixels_per_m, Vector2.ZERO).grow(6))
	if focus.is_finite():
		occupied.append(Rect2(project([focus.x,focus.y])-Vector2(12,12),Vector2(24,24)))
	for river in data.rivers:
		for crossing in river.crossings:
			occupied.append(Rect2(project(crossing.pos)-Vector2(18,10),Vector2(36,20)))
			if crossing.type != "bridge":
				occupied.append(_crossing_label(river, crossing))
	for place in _places:
		var r := _radius(place) + 2
		occupied.append(Rect2(project(place.pos) - Vector2(r, r), Vector2(r, r) * 2))
		for sub in place.get("sub_points", []):
			occupied.append(Rect2(project(sub) - Vector2(9, 9), Vector2(18, 18)))
	for place in _places:
		var w := ceilf(font.get_string_size(_caption(place), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 12
		var box := Vector2(maxf(w, 86), 43) if place.has("type") else Vector2(w, 25)
		var p := project(place.pos)
		var r := _radius(place)
		for sub in place.get("sub_points", []):
			r = maxi(r, ceili(absf(project(sub).y - p.y)) + 8)
		labels[place.id] = _label_box(p, r, box, occupied)
		occupied.append(labels[place.id].grow(3))
	_label_contours(occupied)

# Give place names and roads first choice. Thin out repeated height labels
# while keeping the highest rings legible even on a crowded sheet.
func _label_contours(occupied: Array[Rect2]) -> void:
	_elevations.clear()
	if not _relief:
		return
	var peak := Vector2(_summit.x,_summit.y)
	var tag := _label_box(peak, 3, Vector2(64,21), occupied)
	if tag.has_area():
		_elevations[tag] = "▲ %d m" % roundi(_summit.z)
	var levels := _heights.keys()
	levels.sort()
	levels.reverse()
	for level in levels:
		var pins: PackedVector2Array = _heights[level]
		var legend := "%d m" % level
		for i in range(0,pins.size(),12):
			var rect := Rect2(pins[i].round() - Vector2(19,9),Vector2(38,18))
			if not bounds.grow(-12).encloses(rect):
				continue
			if _elevations.keys().any(func(b): return b.get_center().distance_to(pins[i]) < (223 if _elevations[b] == legend else 83)):
				continue
			if occupied.any(func(b): return b.grow(6).intersects(rect)):
				continue
			if _roads.any(func(b): return b.intersects(rect)):
				continue
			_elevations[rect] = legend

func _label_box(p: Vector2, r: int, box: Vector2, occupied: Array[Rect2]) -> Rect2:
	var limits := bounds.grow(-3)
	var best := Rect2()
	var cost := INF
	for pad in [5, 20, 40, 64]:
		var reach: Vector2 = box / 2 + Vector2.ONE * (r + pad)
		for d in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT, Vector2(0.5,1), Vector2(-0.5,1), Vector2(0.5,-1), Vector2(-0.5,-1)]:
			var origin: Vector2 = (p + d * reach - box / 2).clamp(limits.position, limits.end - box)
			var rect := Rect2(origin.round(), box)
			if occupied.any(func(b): return b.intersects(rect)):
				continue
			var score := p.distance_to(rect.get_center())
			if _roads.any(func(b): return b.intersects(rect)):
				score += 22
			if score < cost:
				best = rect
				cost = score
		if cost < r + pad + box.y:
			break
	return best

func _draw() -> void:
	if data.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	if _relief:
		draw_texture_rect(_relief,bounds,false)
	_terrain()
	if not _contours.is_empty():
		draw_multiline(_contours,Color("7d492777"),1.0,true)
	if not _indices.is_empty():
		draw_multiline(_indices,Color("7b4427b8"),1.7,true)
	if city:
		_districts()
	_routes()
	_fleet()
	draw_texture_rect(grain, Rect2(Vector2.ZERO, size), false, Color(0.35, 0.28, 0.17, 0.15))
	_grid()
	for rect: Rect2 in _elevations:
		draw_rect(rect,Color(PAPER,0.92))
		draw_string(font,rect.position+Vector2(0,14),_elevations[rect],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,14,Color("65311e"))
	if focus.is_finite():
		if _mark.is_finite():
			var origin := project([focus.x,focus.y])
			if origin.distance_to(_mark) > 18:
				draw_dashed_line(origin,_mark,Color("2a3626"),3.8,8,true,true)
				draw_dashed_line(origin,_mark,GOLD,1.7,8,true,true)
				draw_circle(_mark,5,INK,false,1.6,true)
		_location()
	for place in _places:
		_marker(place)

func _fleet() -> void:
	for access in _lake_access:
		var p := project(access.pos)
		draw_circle(p,9.5,BLUE,true,-1,true)
		var ink := GOLD if hovered == access.id else WHITE
		for y in [-3,2]:
			if access.id == "lake_swim":
				var wave := PackedVector2Array()
				for i in 13:
					wave.append(p+Vector2(i-6,y+1.35*cos(i*PI/4)))
				draw_polyline(wave,ink,1.55,true)
			else:
				draw_line(p+Vector2(-6,y),p+Vector2(6,y),ink,1.4,true)
				draw_line(p+Vector2(y*1.5,-5),p+Vector2(y*1.5,5),ink,1.6,true)
	for ship in data.naval_spawns:
		var p := project(ship.pos)
		var dir := Vector2.UP.rotated(deg_to_rad(ship.heading_deg))
		var side := dir.orthogonal()
		var hull := 12.0 if ship.kind == "destroyer" else (5.0 if ship.kind == "lcvp" else 8.0)
		var bow := p+dir*hull
		var stern := p-dir*hull
		var outline := PackedVector2Array([bow,p+side*3,stern+side*2,stern-side*2,p-side*3,bow])
		draw_colored_polygon(outline, GOLD if hovered == ship.id else BLUE)
		draw_polyline(outline,WHITE,1,true)
	for i in data.beaches.size():
		var beach: Dictionary = data.beaches[i]
		var p := project(beach.pos) + Vector2.UP*4
		draw_circle(p,10,BLUE)
		draw_circle(p,10,GOLD if hovered == beach.id else WHITE,false,1.5,true)
		draw_string(font,p+Vector2(-10,5),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,20,14,WHITE)

func _location() -> void:
	var p := project([focus.x, focus.y])
	var inner := 5
	for place in _places:
		if project(place.pos).distance_to(p) <= _radius(place):
			inner = _radius(place) + 1
			break
	for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(p + v * inner, p + v * (inner + 10), WHITE, 6)
		draw_line(p + v * inner, p + v * (inner + 10), BLUE, 3)
	draw_circle(p, 4, WHITE, true, -1, true)
	draw_circle(p, 2.5, BLUE, true, -1, true)

func _terrain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = data.id.hash()
	var frame := PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y),
			bounds.end, Vector2(bounds.position.x, bounds.end.y)])
	for area in data.terrain + data.lakes:
		if area.kind == "urban":
			continue # Use the actual solid outlines below.
		var center := project(area.pos)
		var axes := Vector2(area.radii[0], area.radii[1]) * pixels_per_m
		var shape := PackedVector2Array()
		var water: bool = area.kind in ["lake", "sea"]
		if area.kind == "field":
			var plot := Rect2(center - axes, axes * 2).intersection(bounds)
			draw_rect(plot, Color("c7944678"))
			draw_rect(plot, Color("98703473"), false, 1)
			for y in range(int(plot.position.y)+4, int(plot.end.y), 5):
				draw_line(Vector2(plot.position.x,y), Vector2(plot.end.x,y), Color("98703473"), 1.3, true)
			continue
		for i in 80:
			var angle := TAU * i / 80.0
			var k := 1.0 if water else 1.0 + 0.085 * sin(5 * angle) + rng.randf_range(-0.055, 0.055)
			if area.kind == "lake":
				k = Terrain.shore_scale(wrapf(angle,-PI,PI),false)
			shape.append(center + Vector2.from_angle(angle) * axes * k)
		var color: Color = {
			"lake": Color("78a9b0"), "sea": Color("80aeb2"),
			"forest": Color("78845077"), "ridge": Color("ac73402c"),
		}[area.kind]
		for clipped in Geometry2D.intersect_polygons(shape, frame):
			draw_colored_polygon(clipped, color)
			if water:
				clipped.append(clipped[0])
				draw_polyline(clipped, BLUE, 1.8, true)
		if area.kind == "lake":
			var shore := PackedVector2Array()
			for i in 41:
				var angle := TAU*i/40.0-PI
				shore.append(center + Vector2.from_angle(angle) * Terrain.point(area.island_radii)*pixels_per_m*Terrain.shore_scale(angle,true))
			draw_colored_polygon(shore,PAPER)
			draw_polyline(shore,BLUE,1.2,true)
		if area.kind == "forest":
			var trunks := PackedVector2Array()
			for i in int(axes.x * axes.y / 78):
				var p := center + Vector2.from_angle(rng.randf() * TAU) * axes * sqrt(rng.randf())
				if not bounds.grow(-8).has_point(p):
					continue
				# Adjacent primitives batch together. Interleaving filled polygons
				# and lines here previously cost two draw calls for every pine.
				draw_primitive([p+Vector2(-3,2), p+Vector2(0,-5), p+Vector2(3,2)], [Color("36482b92")], [])
				trunks.append(p+Vector2(0,2))
				trunks.append(p+Vector2(0,5))
			if not trunks.is_empty():
				draw_multiline(trunks,Color("34452e8c"),1.4,true)

func _plan_rect(rect: Rect2) -> Rect2:
	return Rect2(size / 2 + rect.position * pixels_per_m, rect.size * pixels_per_m).intersection(bounds)

func _districts() -> void:
	for yard in city.courts:
		var ink: Color = BUILDINGS.get(yard.style,INK)
		draw_rect(_plan_rect(yard.rect), Color(ink,0.11))
	for strip in city.hedges:
		draw_rect(_plan_rect(strip).grow(0.5),Color("4c572cac"))
	for tree in city.orchards:
		draw_circle(size / 2 + tree * pixels_per_m,1.5,Color("476329bc"))
	for house in city.buildings:
		if house.has("walls"):
			for wall in house.walls:
				draw_rect(_plan_rect(wall).grow(0.35),Color("5c3b2fbf"))
		else:
			var ink: Color = BUILDINGS.get(house.style, Color("70503b9f"))
			for wall: Rect2 in house.get("parts",[house.rect]):
				draw_rect(_plan_rect(wall),ink)
	for deck in city.terraces:
		var terrace := _plan_rect(deck.rim)
		draw_rect(terrace, Color("b77f36"))
		draw_rect(_plan_rect(deck.upper.rim),Color("402f21"))
		draw_rect(terrace,INK,false,1.0)
	for site in city.sites:
		draw_rect(_plan_rect(site), Color("49372dc8"))
	var dugouts := PackedVector2Array()
	for trench in city.trenches:
		var center: Vector2 = size / 2 + trench.pos * pixels_per_m
		var reach: Vector2 = trench.axis * trench.length * pixels_per_m
		dugouts.append(center - reach)
		dugouts.append(center + reach)
	if not dugouts.is_empty():
		draw_multiline(dugouts,WHITE,4,true)
		draw_multiline(dugouts,INK,2,true)

func _path(points: Array) -> PackedVector2Array:
	var path := PackedVector2Array()
	for pair in points:
		path.append(project(pair))
	return path

func _crossing_label(river: Dictionary, crossing: Dictionary) -> Rect2:
	var pos := project(crossing.pos) + Vector2(-21, -34)
	return Rect2(pos.round(), Vector2(42,22))

func _routes() -> void:
	for river in data.rivers:
		var path := _path(river.points)
		var width: float = river.width_m * pixels_per_m
		draw_polyline(path, BLUE, width + 2, true)
		draw_polyline(path, Color("7fadb0"), width, true)
	for track in data.dirt_roads:
		if track.get("tram",false) or track.get("rail",false):
			continue
		var path := _path(track.points)
		for i in range(1, path.size()):
			draw_dashed_line(path[i-1], path[i], Color("80623d"), 2.4, 6)
	for road in data.highways:
		var path := _path(road.points)
		var width: float = road.width_m * pixels_per_m
		draw_polyline(path, Color("694735"), width + 2, true)
		draw_polyline(path, Color("fff1c7"), width - 1, true)
		draw_polyline(path, Color("a45e3a"), 1.4, true)
	for track in data.dirt_roads:
		if track.get("tram",false):
			var path := _path(track.points)
			draw_polyline(path, WHITE, track.width_m * pixels_per_m, true)
			draw_polyline(path, BLUE, 3.4, true)
			draw_polyline(path, WHITE, 1.0, true)
		elif track.get("rail",false):
			var path := _path(track.points)
			draw_polyline(path, INK, 3.3, true)
			for i in range(1,path.size()):
				draw_dashed_line(path[i-1],path[i],WHITE,1.7,4)
	for poi in data.pois:
		if poi.landmark == "viaduct":
			var centre := project(poi.pos)
			for sign_x: float in [-1,1]:
				var axis := Vector2.RIGHT*sign_x*pixels_per_m
				draw_line(centre+axis*72,centre+axis*6,INK,3.3,true)
				draw_dashed_line(centre+axis*72,centre+axis*6,WHITE,1.7,4)
	for stop in tram_stops:
		var p := size / 2 + stop * pixels_per_m
		draw_circle(p,4.6,BLUE,true,-1,true)
		draw_circle(p,2.6,WHITE,true,-1,true)
	for lake in data.lakes:
		if lake.has("bridge"):
			var path := _path(lake.bridge)
			draw_polyline(path, INK, 7)
			draw_dashed_line(path[0], path[1], PAPER, 5, 3)
	for river in data.rivers:
		for crossing in river.crossings:
			var p := project(crossing.pos)
			var w: float = river.width_m * pixels_per_m + 14
			var h: float = crossing.width_m * pixels_per_m
			var rect := Rect2(p - Vector2(w, h)/2, Vector2(w, h))
			if crossing.type == "ford":
				draw_rect(rect, Color("e6edcd96"))
				for y in [-4, 4]:
					draw_dashed_line(p + Vector2(-w/2,y), p + Vector2(w/2,y), BLUE, 2, 3)
			else:
				draw_rect(rect, INK)
				draw_rect(rect.grow(-2), WHITE)
				if crossing.type == "footbridge":
					draw_dashed_line(p - Vector2(w/2,0), p + Vector2(w/2,0), INK, h, 3)
			if crossing.type != "bridge":
				var label := _crossing_label(river, crossing)
				draw_rect(label, Color(WHITE, 0.84))
				var text := "淺灘" if crossing.type == "ford" else "木橋"
				draw_string(font,label.position + Vector2(0,16),text,HORIZONTAL_ALIGNMENT_CENTER,label.size.x,14,BLUE)

func _grid() -> void:
	var step := pixels_per_m * _cell_m
	for i in ceili(data.size_m[0] / float(_cell_m)):
		var x := bounds.position.x + i * step
		draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), Color("473d2e45"))
		for y in [bounds.position.y - 6, bounds.end.y + 17]:
			draw_string(font, Vector2(x,y), String.chr(65 + i), HORIZONTAL_ALIGNMENT_CENTER, step, 13, INK)
	for i in ceili(data.size_m[1] / float(_cell_m)):
		var y := bounds.position.y + i * step
		draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), Color("473d2e45"))
		var mid := (y + minf(bounds.end.y, y + step)) * 0.5 + 5
		for x in [bounds.position.x - 23, bounds.end.x + 1]:
			draw_string(font, Vector2(x, mid), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 22, 13, INK)
	draw_rect(bounds, INK, false, 1.5)
	draw_rect(bounds.grow(3), INK, false, 0.8)
	# A pair of faint creases across the paper, behind the overprinted markers.
	for x in [size.x / 3, size.x * 2 / 3]:
		draw_line(Vector2(x,0), Vector2(x,size.y), Color("493d2a18"), 3)
		draw_line(Vector2(x+2,0), Vector2(x+2,size.y), Color("fff7d83b"), 2)
	var n := bounds.end - Vector2(41,42)
	draw_string(font,n-Vector2(10,24),"N",HORIZONTAL_ALIGNMENT_CENTER,20,15,INK)
	draw_circle(n,16,INK,false,1.2,true)
	draw_line(n-Vector2(21,0), n+Vector2(21,0),INK,1.2)
	draw_colored_polygon([n-Vector2(0,22),n+Vector2(-8,14),n+Vector2(0,8)],INK)
	draw_colored_polygon([n-Vector2(0,22),n+Vector2(8,14),n+Vector2(0,8)],WHITE)

func _marker(place: Dictionary) -> void:
	var p := project(place.pos)
	var r := _radius(place)
	var tag: Rect2 = labels[place.id]
	var target: bool = not state.winner and state.intel.status == "active" and state.intel.quest.target_poi == place.id
	var highlight: bool = hovered == place.id or selected == place.id
	var ink := INK
	var fill := Color("f4e9c9f5")
	var unit := BLUE if state.zones.get(place.id) == data.factions.attack else RED
	if target or highlight:
		draw_circle(p, r + 9, GOLD if target else WHITE, false, 4, true)
		draw_circle(p, r + 12, INK, false, 1.5, true)
	if tag.get_center().distance_to(p) > 0.5 * tag.size.length() + r + 5:
		draw_line(p, tag.get_center(), INK, 1.5, true)
	if place.has("side"):
		draw_circle(p, 22, WHITE, true, -1, true)
		draw_circle(p, 20, unit, true, -1, true)
		_emblem(p, state.zones[place.id])
		fill = unit
		ink = WHITE
	elif place.has("type"):
		var f: Dictionary = state.facilities[place.id]
		fill = BLUE if f.status == "captured" else Color("56534c") if f.status == "destroyed" else RED
		ink = WHITE
		draw_rect(tag, fill)
		draw_string(font, tag.position + Vector2(0,37), status(f), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 14, ink)
		draw_rect(Rect2(p-Vector2(16,16), Vector2(32,32)), WHITE)
		draw_rect(Rect2(p-Vector2(14,14), Vector2(28,28)), fill)
		_site_icon(p, place.type)
	elif place.has("tier"):
		draw_circle(p, r, Color(unit, 0.18), true, -1, true)
		draw_circle(p, r, WHITE, false, 5, true)
		draw_circle(p, r, unit, false, 3, true)
		if place.sub_points.is_empty():
			if place.landmark != "stone_bridge":
				draw_circle(p, 4, unit, true, -1, true)
		for sub in place.sub_points:
			var q := project(sub)
			draw_line(p, q, unit, 2, true)
			draw_circle(q, 7, WHITE, true, -1, true)
			draw_circle(q, 5, unit, true, -1, true)
	else:
		var diamond := PackedVector2Array([p+Vector2(0,-12),p+Vector2(12,0),p+Vector2(0,12),p+Vector2(-12,0),p+Vector2(0,-12)])
		draw_colored_polygon(diamond, GOLD)
		draw_polyline(diamond, INK, 2, true)
		draw_circle(p, 3, INK)
		if target:
			fill = GOLD
	if not place.has("type"):
		draw_rect(tag, fill)
	if highlight or target:
		draw_rect(tag.grow(1), INK, false, 2)
	draw_string(font, tag.position + Vector2(0,18), _caption(place), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 16, ink)

func _emblem(p: Vector2, faction: String) -> void:
	if faction == "axis":
		for w in [12, 7]:
			var color := WHITE if w == 12 else Color("191d1d")
			draw_line(p - Vector2(14,0), p + Vector2(14,0), color, w)
			draw_line(p - Vector2(0,14), p + Vector2(0,14), color, w)
	elif faction == "comintern":
		draw_circle(p, 19, Insignia.RED, true, -1, true)
		for outline in [Insignia.SICKLE, Insignia.HAMMER]:
			var points := PackedVector2Array()
			for vertex: Vector2 in outline:
				points.append(p + vertex * 0.86)
			draw_colored_polygon(points, Insignia.GOLD)
			points.append(points[0])
			draw_polyline(points, Insignia.GOLD, 0.65, true)
	else:
		var star := PackedVector2Array()
		for i in 10:
			star.append(p + Vector2.from_angle(TAU * i / 10 - PI / 2) * (16 if i % 2 == 0 else 7))
		draw_colored_polygon(star, WHITE)

func _site_icon(p: Vector2, type: String) -> void:
	match type:
		"jammer_tower":
			draw_polyline([p+Vector2(-5,10), p+Vector2(0,-5), p+Vector2(5,10)], WHITE, 2.2, true)
			for a in [0, PI]:
				draw_arc(p-Vector2(0,4), 9, a-0.69, a+0.69, 12, WHITE, 2.5, true)
			draw_circle(p-Vector2(0,4), 3, WHITE)
		"aa_battery":
			draw_circle(p, 7, WHITE, false, 2, true)
			for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(p + v * 3, p + v * 11, WHITE, 2)
		"artillery_site":
			draw_circle(p+Vector2(-3,4), 5, WHITE, false, 2.5, true)
			draw_line(p+Vector2(-7,1), p+Vector2(9,-9), WHITE, 4, true)
			draw_line(p, p+Vector2(9,8), WHITE, 2.5, true)
		"supply_factory":
			draw_rect(Rect2(p+Vector2(-10,-2),Vector2(20,10)), WHITE)
			draw_rect(Rect2(p+Vector2(-9,-10),Vector2(4,10)), WHITE)
			draw_rect(Rect2(p+Vector2(-2,-7),Vector2(4,7)), WHITE)
