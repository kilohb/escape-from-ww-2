extends "res://ai/village_map.gd"

const Batch := preload("res://campaign/landmark_batch.gd")
const Coast := preload("res://campaign/quay/coast.gd")
const Frontage := preload("res://campaign/quay/frontage.gd")
const Sluice := preload("res://campaign/quay/sluice.gd")
const Terraces := preload("res://campaign/terraces.gd")
const Encounter := preload("res://campaign/quay/encounter.gd")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const Sites := preload("res://campaign/quay/sites.gd")
const CHANNEL := Rect2(-15, 13, 30, 8)
const LOTS := [
	[Rect2(-35, -2.8, 7.4, 7.5), "villa"],
	[Rect2(20, -4.6, 8.2, 8.0), "works"],
	[Rect2(-25, 6.6, 10.2, 6.6), "inn"],
	[Rect2(10.7, 5.5, 6.7, 5), "villa"],
	[Rect2(-8.5, -16, 10.5, 7.4), "fish"],
	[Rect2(11, -14.1, 8.1, 6.9), "chapel"],
	[Rect2(27, 10.7, 11, 7.6), "fish"],
	[Rect2(-42, -25.6, 10.4, 10.2), "works"],
	[Rect2(32, -24.4, 11.8, 12.2), "inn"],
	[Rect2(-39.4, 24.4, 14.3, 5.4), "villa"],
	[Rect2(9.4, 24.4, 8.2, 5.4), "works"],
	[Rect2(-10.2, 24.1, 17.8, 5.8), "inn"],
	[Rect2(-7.8, -29.7, 11.3, 5.1), "works"],
]
var ceiling := StaticBody3D.new()
var lines := [[],[]]
var links := []
var lid := Node3D.new()
var masonry := Batch.weathered(false)
var fade := 0.0
var detail := Batch.new()
var leaves := Batch.new()

func _init() -> void:
	span = Vector2(88, 60)
	ladder = Vector3.DOWN * 50
	ledge = ladder

func spawn(side: int, slot: int, _count := 5) -> Vector3:
	# Two scouts per team start at different gates of the same staging area.
	# This lets the normal ground navigator approach through the side lanes.
	if slot == 1:
		return Vector3(-36,0,-9.5) if side == 0 else Vector3(32,0,-6.1)
	if slot == 2:
		return Vector3(-36,0,8.5) if side == 0 else Vector3(35,0,6.5)
	var dz := 0.0 if slot == 0 else (-1.8 if slot == 3 else 1.8)
	return Vector3(-39 if side == 0 else 35,0,dz)

func _ready() -> void:
	rng.seed = 1943
	add_child(region)
	region.add_child(cover)
	_paving()
	var shore := Batch.new()
	Coast.build(shore,self)
	shore.flush(self)
	_edges()
	for i in LOTS.size():
		var plot: Rect2 = LOTS[i][0]
		var style: String = LOTS[i][1]
		var height := Frontage.build(detail,plot,style,71+i)
		var eave := 4.5 if style == "chapel" else 4.0
		_block(plot,eave)
		if style == "fish":
			for side in 2:
				var bay := Rect2(plot.position+Vector2.RIGHT*plot.size.x*0.5*side,plot.size*Vector2(0.5,1))
				_block(bay.grow_individual(-0.84,0,-0.84,0),height-eave-0.1,eave)
		else:
			_block(plot.grow(-1.25),clampf(height-eave-0.65,0.4,1.34),eave)
		if style == "chapel":
			_block(Rect2(plot.end-Vector2(2.76,2.72),Vector2(2.42,2.44)),height-eave-1.2,eave)
		if houses.size() < 8:
			# The training sight shader accepts eight square cores. Exact
			# visibility, shots and navigation all use the actual footprints.
			var c := plot.get_center()
			houses.append(Vector4(c.x,c.y,2.0 / minf(plot.size.x,plot.size.y),0))
	_signal_station()
	_drain()
	_streets()
	_port_quarter()
	detail.flush(self,masonry)
	leaves.flush(self)
	_bake_paths()
	_trace_routes()

# Draw the same walkable paths on the tactical overlay as the squad uses.
func _trace_routes() -> void:
	var nav := region.get_navigation_map()
	while NavigationServer3D.map_get_iteration_id(nav) == 0 or not NavigationServer3D.map_get_closest_point_owner(nav,Vector3.ZERO).is_valid():
		await get_tree().physics_frame
	for site in 2:
		for lane in 2:
			lines[site].append(_path(nav,[spawn(0,0)]+Sites.ROUTES[site][lane]+[Sites.CENTRES[site]]))
		links.append(_path(nav,Sites.LINKS[site]))

func _path(nav: RID, marks: Array) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in range(1,marks.size()):
		path.append_array(NavigationServer3D.map_get_path(nav,marks[i-1],marks[i],true))
	return path

func _paving() -> void:
	var ground := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(200,116)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://campaign/quay/paving.gdshader")
	var plots := PackedVector4Array()
	for lot in LOTS:
		var r: Rect2 = lot[0]
		var mid := r.get_center()
		plots.append(Vector4(mid.x,mid.y,r.size.x*0.5,r.size.y*0.5))
	mat.set_shader_parameter("plots",plots)
	var sites := PackedVector2Array()
	for centre: Vector3 in Sites.CENTRES:
		sites.append(Vector2(centre.x,centre.z))
	mat.set_shader_parameter("sites",sites)
	mesh.material = mat
	ground.mesh = mesh
	ground.position.z = 28
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	for site in Sites.CENTRES.size():
		for i in 40:
			var turn := Basis(Y,TAU*i/40)
			var p: Vector3 = Sites.CENTRES[site]+turn.z*RADIUS
			detail.box(p+Y*0.015,Vector3(0.44,0.025,0.16),Sites.INK[site],turn)

func _block(rect: Rect2, height: float, base := 0.0) -> void:
	var mid := rect.get_center()
	_solid(Vector3(mid.x,base+height*0.5,mid.y),Vector3(rect.size.x,height,rect.size.y))

func _edges() -> void:
	for s: float in [-1,1]:
		_solid(X*44*s+Y*0.8,Vector3(0.3,1.6,60))
		_solid(Z*30*s+Y*0.7,Vector3(88,1.4,0.25))
		for i in 12:
			var p := Vector3(44.25*s,0,-27.5+5*i)
			_boundary(p,Basis(Y,PI/2))
			if i%3 == 1:
				var t := i+(9 if s>0 else 0)
				var depth := 8+2.0*cos(t*0.8)
				var offset := 50.5+1.5*sin(t)
				var kind: String = ["villa","works","inn","fish"][t%4]
				Frontage.build(detail,Rect2(offset*s-4.3,p.z-depth/2,8.6,depth),kind,t)
			if i%3 == 2:
				_olive(p+X*s*2.45,3.2+rng.randf()*2)
			for j in 3:
				var tree := p+X*s*rng.randf_range(13,26)+Z*j*0.92
				_olive(tree,rng.randf_range(3.4,6.3))
		for i in 9:
			_boundary(Vector3((2.5+5*i)*s,0,30.25),Basis.IDENTITY)
	for i in range(-5,6):
		var x := i*12.7
		Frontage.build(detail,Rect2(x-5.1,34+2*cos(i),10.2,8),"works" if i%2 else "villa",i+50)
		_olive(Vector3(x+5.2,0,33.4),4.8)
		for j in 4:
			_olive(Vector3(x-5.0+j*3.2,0,rng.randf_range(45,52)),rng.randf_range(4.5,6.7))
	for i in range(-11,12):
		var p := Vector3(i*3.9,0,-29.9)
		detail.box(p+Y*0.16,Vector3(3.83,0.31,0.24),Color("d9b66e"))
		for j in 4:
			detail.box(p+Vector3(0.95*j-1.4,0.16,0),Vector3(0.42,0.32,0.26),Color("3d3931"))

func _olive(p: Vector3, h: float) -> void:
	var leaf := Color("495d34").lerp(Color("88823e"),rng.randf())
	detail.cylinder(p+Y*h*0.24,0.23,h*0.49,Color("554531"))
	for i in 7:
		var radial := Basis(Y,2.4*i).z*minf(i,2)*h*0.125
		var tip := p+radial+Y*h*rng.randf_range(0.5,0.8)
		detail.beam(p+Y*h*0.33,tip,0.15,Color("554531"))
		leaves.rock(tip,Vector3(0.53,0.38,0.47)*h,leaf.darkened(0.25))
		leaves.rock(tip+Y*h*0.1,Vector3(0.49,0.35,0.43)*h,leaf.lightened(i*0.021))

func _boundary(p: Vector3, turn: Basis) -> void:
	detail.box(p+Y*0.82,Vector3(5,1.64,0.66),Color("bc9169"),turn)
	detail.box(p+Y*1.69,Vector3(4.98,0.14,0.72),Color("e9d3a3"),turn)
	detail.box(p+turn.x*2.5+Y*0.96,Vector3(0.6,1.92,0.85),Color("ad8c66"),turn)

func height_at(_p: Vector2) -> float:
	return 0.0

func _signal_station() -> void:
	var kit := preload("res://campaign/street_kit.gd").new()
	kit.batch = detail
	var decks := []
	for i in 2:
		var base: float = Encounter.HEIGHTS[0] if i else 0.0
		var area: Rect2 = Encounter.FLOORS[i]
		var step: float = Encounter.HEIGHTS[i]-base
		var entry: float = Encounter.LIPS[i].x-area.position.x
		decks.append(Terraces.floor_plan(area,base,step,Vector2.DOWN*entry))
		_block(area,step-0.055,base)
	decks[0].upper = decks[1]
	decks[0].wing = Rect2()
	var site := {"role":Terraces.SIGNAL,"low":Vector2.RIGHT*3.2,"high":Vector2.UP*2.65}
	Terraces.build(kit,self,decks[0],4,"autumn",site)
	for deck in decks:
		for wall: Rect2 in deck.cover:
			_block(wall,deck.cover_height,deck.height+deck.base_y)

func _drain() -> void:
	for rect: Rect2 in Sluice.WALLS:
		_block(rect,2.6)
	lid.name = "SluiceVault"
	lid.add_to_group("cutaway_roof")
	add_child(lid)
	# The vault stays solid to trajectories when its artwork is cut away.
	add_child(ceiling)
	for i in range(-2,3):
		var turn := Basis(X,i*0.302)
		var p := Vector3(0,-0.9,17)+turn.y*5.0
		_solid(p,Vector3(30,0.36,1.64),turn,ceiling)
	var roof := Batch.new()
	Sluice.build(detail,roof)
	roof.flush(lid,Batch.weathered(false))

func observe(player: Node3D, cam: Camera3D, battle, observer: bool, dt: float) -> void:
	var eye := Vector3.DOWN*500 if observer else player.position+Y
	masonry.set_shader_parameter("scout",eye)
	masonry.set_shader_parameter("eye_frame",cam.basis)
	var open := not observer and Rect2(-19,9.9,38,11.1).has_point(Vector2(eye.x,eye.z))
	if not open:
		for unit in battle.units:
			# No reveal from enemies behind walls, including in spectator transitions.
			if unit.visible and unit.condition != "dead" and CHANNEL.has_point(Vector2(unit.position.x,unit.position.z)):
				open = true
				break
	var next := move_toward(fade,float(open),dt*5.5)
	if next != fade:
		fade = next
		lid.visible = fade < 1.0
		for roof: GeometryInstance3D in lid.get_children():
			roof.transparency = fade

func _streets() -> void:
	# Staggered cover at the two perimeter gates, the short dogleg and the
	# back of the nave. Leave a clear approach to both ladders.
	for spec: Vector4 in [
		Vector4(-29.9,-10,3.5,1.4),Vector4(-26.8,10.3,3.1,1.08),
		Vector4(-22.7,1.05,4.4,1.72),Vector4(-12.4,-4.35,3.2,0.35),
		Vector4(5.35,-1.1,3.3,1.86),
		Vector4(1.5,6.6,2.8,-0.3),Vector4(10.3,-4.8,3.2,0.56),
		Vector4(17.2,0.4,4,1.3),Vector4(24.8,12.9,3.6,1.87),
		Vector4(27.2,-10.3,5.3,-0.34),Vector4(3.8,-15.7,3.3,1.72),Vector4(16,-16.4,3.1,0.16),
		Vector4(-19.8,-23.4,4.7,0.56),Vector4(25.8,-24.8,3.6,1.37),
		Vector4(-20.7,21.7,3.7,0.56),Vector4(34.7,22.4,4.2,-0.38),
		Vector4(12.2,-28,3.6,-0.26),Vector4(21.2,22.1,3.7,0.14),
		Vector4(9.25,-23.35,2.6,1.31),Vector4(16.6,20.6,1.9,-0.53)]:
		_bags(Vector3(spec.x,0,spec.y),spec.z,spec.w)
	for spec: Vector4 in [
		Vector4(-6,15.48,2,0.06),Vector4(6,19,1,-0.12),Vector4(2.7,18.26,2,0.26),
		Vector4(-32.3,13.2,2,0.29),Vector4(-17.6,19.2,1,0.64),
		Vector4(24.7,18.3,2,0.28),Vector4(38.5,6.5,1,0.43),
		Vector4(-13.6,5,2,0.17),Vector4(12,1.9,2,-0.44),
		Vector4(-2.7,-5.43,2,-0.15),Vector4(-5,8.2,1,0.43),
		Vector4(-28,-20.4,2,0.27),Vector4(-13.1,-22.3,2,-0.52),
		Vector4(6.7,-27.3,2,0.2),Vector4(8.1,-25.9,1,0.2),
		Vector4(4.9,-20.7,2,0.4),Vector4(18.8,-27.5,2,0.1),
		Vector4(29.3,-17.5,1,0.21),Vector4(37,-6.9,2,0.02)]:
		_freight(Vector3(spec.x,0,spec.y),int(spec.z),spec.w)
	for xy: Vector2 in [Vector2(-34.8,5.5),Vector2(-31,-14),Vector2(-14,-12.7),
			Vector2(-26,12.8),Vector2(-9,10.7),Vector2(8.2,8.4),Vector2(10.14,-13),
			Vector2(21,-8.1),Vector2(28.3,4.4),Vector2(26,20.2),Vector2(38,26)]:
		_cypress(Vector3(xy.x,0,xy.y))
	for i in 64:
		var p := Vector3(rng.randf_range(-42,42),0,rng.randf_range(-26,28))
		if CHANNEL.has_point(Vector2(p.x,p.z)) or p.length() < 5:
			continue
		for j in 7:
			var chip := p + Vector3(rng.randfn(0,0.58),0.02,rng.randfn(0,0.32))
			detail.rock(chip,Vector3(0.18,0.12,0.11)*rng.randf_range(0.4,1.7),
				Color("7d6754").lerp(Color("dab582"),rng.randf()),Basis(Y,rng.randf()*PI))

func _port_quarter() -> void:
	# Reuse the campaign's vehicle and street models. The wreck forces a
	# choice of shoulder instead of a straight shot down the main street.
	var art := preload("res://campaign/landmarks.gd").new()
	var wreck := Node3D.new()
	add_child(wreck)
	wreck.position = Vector3(-11.9,0,-0.25)
	wreck.rotation.y = -0.18
	art._wreck(Vector3.ZERO,true)
	art._art.flush(wreck,masonry)
	_solid(wreck.position+Y*0.85,Vector3(6.27,1.7,3.16),wreck.basis)
	art._art = detail
	var truck := Vector3(22.95,0,-20.55)
	art._truck(truck)
	_solid(truck+Y*1.38,Vector3(6.62,2.76,2.51))
	var cart := Vector3(7.28,0,4.49)
	art._cart(cart)
	_solid(cart+Y*0.9,Vector3(3.24,1.8,2.13))
	var stall := Vector3(4.74,0,-10.7)
	art._market(stall,Color("ae803d"))
	_solid(stall+Y*0.57,Vector3(4.74,1.14,2.09))
	for p: Vector3 in [Vector3(-9.1,0,-8.1),Vector3(10.3,0,-6.8),
			Vector3(-14.4,0,6.8),Vector3(10.54,0,10.32)]:
		art._lamp(p)
		_solid(p+Y*2.5,Vector3(0.29,5,0.29))
	art.free()
	# Courtyard trees shade the back alleys, leaving the main lane unobstructed.
	for p: Vector3 in [Vector3(-39,0,9),Vector3(-31.9,0,22.7),Vector3(40,0,-8.8),
			Vector3(29,0,24.6),Vector3(-21.8,0,26.5),Vector3(21.7,0,9.2)]:
		_olive(p,4.5)
		_solid(p+Y,Vector3(0.44,2,0.44))
	_courtyards()

func _courtyards() -> void:
	# Broken garden walls turn an exposed flank into linked pockets.
	for wall: Vector4 in [Vector4(-37.8,12.4,4.5,-0.17),Vector4(20.7,6.8,4.4,0.18),
			Vector4(36,-8.1,5.4,0.18),Vector4(24,-13.4,5.35,1.29),
			Vector4(-33.4,-9.4,3.8,1.88),Vector4(-20.8,25.2,4.3,1.39),
			Vector4(31,26.6,6.7,-0.32),Vector4(1.95,-19.4,3.1,-0.16),
			Vector4(-27,18,4.5,0.09),Vector4(-24,-22.1,3.4,0.43),Vector4(23.1,26,4.2,-0.42)]:
		var mid := Vector3(wall.x,0,wall.y)
		var turn := Basis(Y,wall.w)
		var n := roundi(wall.z/0.65)
		for i in n:
			var q := mid + turn.x*wall.z*((i+0.5)/n-0.5)
			var h := 0.6+0.32*floorf(2.5*i/n)+0.32*float(i==n-1)
			detail.box(q+Y*h*0.5,Vector3(wall.z/n,h,0.42),Color("b79570"),turn)
			detail.box(q+Y*(h+0.08),Vector3(wall.z/n-0.012,0.16,0.51),Color("edd7ac"),turn)
			_solid(q+Y*(h+0.16)*0.5,Vector3(wall.z/n,h+0.16,0.45),turn)
			for j in 3:
				var weed := q+turn.z*(0.32+0.15*j)*(-1 if i%2 else 1)
				detail.tuft(weed+Y*0.18,Vector3(0.51,0.51,0.52),Color("8a833d"),Basis(Y,rng.randf()*PI))
	# Rubble fans thin out with distance from the damaged buildings.
	for p: Vector3 in [Vector3(14.1,0,12.3),Vector3(-22,0,13.4),
			Vector3(28.7,0,18.7),Vector3(-10.2,0,1.48),Vector3(-13,0,-2),Vector3(17,0,-6.9)]:
		for j in 44:
			var chip := p+Vector3(rng.randfn(0,1.1),0.06,rng.randfn(0,0.48))
			var size := rng.randf_range(0.21,0.64) / (1.0+chip.distance_to(p)*0.4)
			detail.rock(chip,Vector3(size,0.52*size,0.64*size),
				Color("854e36").lerp(Color("c5b08a"),rng.randf()),Basis(Y,rng.randf()*PI))

func _bags(p: Vector3, w: float, yaw: float) -> void:
	var turn := Basis(Y,yaw)
	var wall := StaticBody3D.new()
	wall.add_to_group("vault_fence")
	region.add_child(wall)
	wall.transform = Transform3D(turn,p)
	_solid(Y*0.446,Vector3(w,0.892,0.54),Basis.IDENTITY,wall)
	for side in [-1,1]:
		covers.append(p+turn.z*side*1.15)
	var n := roundi(w/0.78)
	for row in 4:
		var count := n-(row%2)
		for i in count:
			var pos := p+turn.x*w*((i+0.5)/n-0.5+(row%2)*0.5)
			detail.sandbag(pos+Y*(0.114+0.222*row), Vector3(w/n+0.035,0.25,0.55),
				Color("a58e63").lerp(Color("d5be8c"),rng.randf()),turn*Basis(Y,rng.randf_range(-0.07,0.07)))

func _freight(p: Vector3, rows: int, yaw: float) -> void:
	var frame := Basis(Y,yaw)
	var h := rows*1.03
	_solid(p+Y*h*0.5,Vector3(2.14,h,1.16),frame)
	for row in rows:
		var ink := Color("815538").lerp(Color("9c7147"),rng.randf())
		for s: float in [-1,1]:
			var q := p+frame.x*0.54*s+Y*(0.52+1.03*row)
			detail.box(q,Vector3(1.05,1.02,1.12),ink,frame)
			for side in [-1,1]:
				detail.box(q+frame.x*side*0.39,Vector3(0.097,1.036,1.145),Color("483d30"),frame)
				detail.box(q+Y*side*0.41,Vector3(1.06,0.127,1.16),Color("bd9466"),frame)
			detail.box(q+Y*0.52,Vector3(0.87,0.044,0.12),Color("d6aa72"),frame*Basis(Y,-0.84))

func _cypress(p: Vector3) -> void:
	var h := rng.randf_range(3.25,5.7)
	detail.cylinder(p+Y*0.4,0.36,0.8,Color("aa6440"))
	detail.cylinder(p+Y*0.72,0.405,0.14,Color("d4945d"))
	_solid(p+Y*0.42,Vector3(0.63,0.84,0.63))
	for i in 6:
		var off := Basis(Y,i*2.4).x*0.16
		var size := 0.92-i*0.062
		detail.rock(p+off+Y*(1.45+h*i/7),Vector3(size,h*0.39,size),
			Color("274233").lerp(Color("72793d"),i*0.13))
