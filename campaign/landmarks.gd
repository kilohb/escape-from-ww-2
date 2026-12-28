extends "res://campaign/hall_kit.gd"

## One site per JSON record. Static scenery stays visible during demolition.
## Only the target, its smoke and the ownership pennants can change state.
var fuel := {}
var piers: Array[Rect2] = []
var rail_decks: Array[Dictionary] = []
var flagpoles := {}
var _targets := {}
var _sails: Node3D
var _bridge_bank: float


func build(data: Dictionary, ground) -> void:
	_snow = data.weather == "snow"
	_ash = data.weather == "ash"
	_weathering = Batch.weathered(_ash)
	_yard_material.shader = Yard
	_yard_material.set_shader_parameter("ash", _ash)
	_yard_material.set_shader_parameter("snow", _snow)
	if not data.rivers.is_empty():
		_bridge_bank = data.rivers[0].width_m * 0.5
	for record in data.hq_bases + data.zones + data.pois + data.facilities:
		_site = Node3D.new()
		_site.name = record.id
		add_child(_site)
		var p := _at(record.pos)
		_site.position.y = ground.height_at(_xz(p))
		var flag := Vector3.ZERO
		if record.has("side"):
			flag = _base(p, record.landmark)
		elif record.has("tier"):
			flag = _zone(p, record, ground)
		elif record.has("type"):
			flag = _facility(p, record)
		else:
			if record.landmark == "viaduct":
				_viaduct(p,ground)
			else:
				_poi(p, record.landmark)
		if flag != Vector3.ZERO:
			var pole := _part("Flagpole",flag)
			_art.cylinder(Y*3.4,0.1,6.8,IRON)
			_art.cylinder(Y*0.18,0.18,0.36,IRON)
			_art.cylinder(Y*0.35,0.2,0.07,GOLD)
			_art.rock(Y*6.82,Vector3.ONE*0.37,GOLD)
			_finish(pole)
			flagpoles[record.id] = pole
			for faction in data.factions.values():
				var node := _part(faction,Vector3.ZERO,pole)
				_flag(faction)
				_finish(node)
			set_zone(record.id, data.factions[record.get("side", "defend")])
		for pair in record.get("vehicle_spawns", []):
			_anchor(_at(pair), ground)
		_yards.flush(_site, _yard_material)
		_static.flush(_site, _weathering)
	set_process(_sails != null)


func _process(delta: float) -> void:
	_sails.rotate_z(-delta * 0.47)


func _at(pair: Array) -> Vector3:
	return Vector3(pair[0], 0, pair[1])


func set_zone(id: String, faction: String, lift := 1.0) -> void:
	if not flagpoles.has(id): return
	var pole: Node3D = flagpoles[id]
	pole.visible = not faction.is_empty()
	for child in pole.get_children():
		if child is MultiMeshInstance3D: continue
		child.visible = child.name == faction
		child.position.y = lerpf(1.36,5.56,lift)


func nearby_target(p: Vector3, include_wreck := false) -> String:
	for id in _targets:
		var parts: Dictionary = _targets[id]
		if (include_wreck or parts.active.visible) and p.distance_squared_to(parts.smoke.global_position) < 7.0 * 7.0:
			return id
	return ""


func blast(id: String) -> void:
	var parts: Dictionary = _targets[id]
	var p: Vector3 = parts.smoke.position
	if parts.tanks:
		_flash(parts.wreck,p-X*2.17)
		get_tree().create_timer(0.24).timeout.connect(_flash.bind(parts.wreck,p+X*2.17))
	else:
		_flash(parts.wreck,p)


func _flash(wreck: Node3D, p: Vector3) -> void:
	if not wreck.visible:
		return
	var fire := _smoke(wreck,p)
	fire.emitting = false
	fire.one_shot = true
	fire.preprocess = 0.0
	fire.amount = 32
	fire.lifetime = 0.86
	fire.explosiveness = 0.91
	fire.spread = 78
	fire.gravity = Vector3.DOWN * 16
	fire.initial_velocity_min = 4.0
	fire.initial_velocity_max = 13.0
	fire.scale_amount_min = 0.12
	fire.scale_amount_max = 1.65
	fire.color_ramp.colors = PackedColorArray([Color("fffbe1"),Color("ffc248"),Color("ed4708"),Color("4d241a00")])
	fire.mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var light := OmniLight3D.new()
	light.omni_range = 16.0
	light.light_color = Color("ff9a3a")
	light.light_energy = 12.0
	fire.add_child(light)
	fire.create_tween().tween_property(light,"light_energy",0.0,0.56)
	get_tree().create_timer(1.2).timeout.connect(fire.queue_free)
	fire.restart()


func set_facility(id: String, status: String, faction: String) -> void:
	if not _targets.has(id):
		return
	var parts: Dictionary = _targets[id]
	var down := status == "destroyed"
	parts.active.visible = not down
	parts.wreck.visible = down
	if parts.smoke.emitting != down:
		parts.smoke.emitting = down
		if down:
			parts.smoke.restart()
	if not fuel.has(id):
		set_zone(id, "" if down else faction)


func _anchor(p: Vector3, ground) -> void:
	for x: float in [-1, 1]:
		for z: float in [-1, 1]:
			_paint(ground, p + Vector3(x * 3.25, 0, z * 2.25), 1.5, 0.19, GOLD)
			_paint(ground, p + Vector3(x * 3.9, 0, z * 1.48), 0.19, 1.41, GOLD)
	for i in 3:
		_paint(ground, p + X * (i - 1), 0.43, 1.73, LINEN, Basis(Y, -0.36))


# Vehicle markers can be outside the level compound, on a graded approach.
func _paint(ground, p: Vector3, w: float, d: float, tint: Color, rot := Basis.IDENTITY) -> void:
	var center := _xz(p)
	var dx := _xz(rot.x) * w * 0.5
	var dz := _xz(rot.z) * d * 0.5
	rot.x.y = (ground.height_at(center + dx) - ground.height_at(center - dx)) / w
	rot.z.y = (ground.height_at(center + dz) - ground.height_at(center - dz)) / d
	rot.y = rot.z.cross(rot.x).normalized()
	p.y = ground.height_at(center) - _site.position.y + 0.065
	_box(p, w, 0.03, d, tint, rot)


func _tent(p: Vector3, color: Color) -> void:
	_solid(p, 6.8, 1.66, 4.86, color.darkened(0.13))
	_pitch(p + Y * 1.66, 6.8, 1.91, 4.86, color, color.darkened(0.14))
	for s: float in [-1, 1]:
		_box(p + Vector3(s * 3.41, 1.05, 0), 0.1, 2.1, 1.44, IRON)
		for x in [-3.21, 0, 3.21]:
			_art.beam(p + Vector3(x, 1.85, s * 2.39), p + Vector3(x, 0, s * 3.23), 0.06, SAND)


func _signals(unit: Vector3, end: Vector3) -> void:
	var mast := unit + Vector3(-3,0,1.84)
	var height := 7.8 if _ash else 10.2
	_art.cylinder(mast+Y*height*0.5,0.091,height,IRON)
	for i in 3:
		var arm := mast+Y*(height-0.64-i*0.47)
		_box(arm,2.7-i*0.51,0.069,0.075,SAND)
		for side: float in [-1,1]:
			_art.cylinder(arm+X*side*(1.27-i*0.25),0.091,0.24,COPPER)
	var high := mast+Y*(height-0.63)
	for corner: Vector3 in [unit+Vector3(3.17,0,-2.29),unit+Vector3(-3.27,0,-2.29)]:
		_art.beam(high,corner,0.038,SLATE)

	var belly := high.lerp(end,0.53)-Y*1.83
	_art.beam(high,belly,0.046,IRON)
	_art.beam(belly,end,0.046,IRON)
	# Direction boards fixed to the radio mast.
	for i in 2:
		var signpost := mast+Vector3(0.4,1.19+i*0.31,0.105)
		_box(signpost,1.3,0.24,0.079,SAND,Basis(Z,0.09-i*0.16))
		_box(signpost+Z*0.051,0.85,0.047,0.028,IRON)
		_art.gable(signpost+X*(0.55-i*1.1)+Z*0.052,0.17*Vector3.ONE,IRON,Basis(Z,PI*(i-0.5)))
	for side: float in [-1,1]:
		var pitch := Basis(X,side*0.666)
		var pane := unit+Vector3(0,2.62,1.21*side)+pitch.y*0.248
		_box(pane,2.45,0.055,2.32,LINEN,pitch)
		var tone := Color("405b46")
		_box(pane+pitch.y*0.048,1.69,0.044,0.49,tone,pitch)
		_box(pane+pitch.y*0.072,0.51,0.031,1.68,tone,pitch)


func _base(p: Vector3, kind: String) -> Vector3:
	# Six different approaches. The open vehicle bays occupy opposite
	# corners, SW and NE. The road through each site stays continuous.
	match kind:
		"fob":
			_yard(p+Vector3(-2,0,-16),41,14)
			_hall(p+Vector3(5,0,-16),15,10,"fob")
			_tent(p+Vector3(-11,0,-13),ARMY)
			_signals(p+Vector3(-11,0,-13),p+Vector3(-2,4.5,-16))
			_cart(p+Vector3(-15,0,-21))
			_bags(p+Vector3(15,0,-14),9,true)
			_fence(p+Vector3(-22,0,-16),14,true)
			_fence(p+Vector3(-16,0,-23),12)
			_yard(p+Vector3(2,0,17),32,12)
			_tent(p+Vector3(-7,0,17),SAND)
			_net(p+Vector3(-7,4.05,17),Vector2(6.75,4.79),1939)
			_truck(p+Vector3(4,0,13))
			_drums(p+Vector3(9,0,14))
			_crate(p+Vector3(-13,0,16),ARMY,true)
			_cart(p+Vector3(2,0,21))
			_wheat(p+Vector3(19,0,21))
			_fence(p+Vector3(20,0,15),11)
			_bags(p+Vector3(13,0,11),7,true)
			_bags(p+Vector3(10.6,0,8.0),5)
			return p+Vector3(0,0,-8.5)
		"rail_hq":
			_yard(p+Vector3(-2,0,-15),38,13,Surface.PAVERS)
			_tracks(p-Z*24,42)
			_car(p+Vector3(-8,0,-24),false)
			_car(p+Vector3(5.6,0,-24),false,true)
			# Semaphore and raised gate leave the rail approach open to infantry.
			_civic(p+Vector3(4,0,-15.8))
			_lamp(p+Vector3(-6.6,0,-10))
			_barrier(p+Vector3(-18.6,0,-9))
			_gun_stores(p+Vector3(-12,0,-16.5))
			_bags(p+Vector3(-21,0,-16),7,true)
			_bags(p+Vector3(-16,0,-12),6)
			_yard(p+Vector3(6,0,17),31,14)
			_hall(p+Vector3(11,0,17),11,10,"warehouse",0,Vector2(4.8,6.2),-1.7)
			_truck(p+Vector3(-3,0,19),SLATE)
			_drums(p+Vector3(1,0,11))
			_breach(p+Vector3(-11,0,17),true)
			_bags(p+Vector3(-14.5,0,9.2),6)
			_bags(p+Vector3(-15.4,0,20),5,true)
			return p+Vector3(-6,0,10.2)
		"landing_pier":
			# The landing stages feed a loading crane, then a clear lane
			# between the two gables to the north end of the port.
			_yard(p+Vector3(-4,0,-15),38,16)
			_hall(p+Vector3(-9,0,-16),12.5,12,"landing_pier")
			_cottage(p+Vector3(5,0,-18),BRICK,SLATE,8.7,7)
			_logpile(p+Vector3(9,0,-10.2))
			_fence(p+Vector3(-21,0,-19),10,true)
			_truck(p+Vector3(-21,0,-10),SLATE)
			_bags(p+Vector3(14.2,0,-15),7,true)
			_pier(p+Z*36,false)
			_crane(p+Vector3(-10,0,20),1)
			_yard(p+Vector3(3,0,15),31,12,Surface.SLAB)
			_boat(p+Vector3(11,0,21))
			_drums(p+Vector3(16,0,16))
			_bags(p+Vector3(20,0,14),11,true)
			for i in 5:
				_crate(p+Vector3(6.3+i*1.72,0,11.1+float(i%2)*1.1),WOOD if i%2 else ARMY)
			_bags(p+Vector3(-9,0,9),7)
			return p+Vector3(-4.3,0,13.4)
		"bunker_hq":
			var bunker := p+Vector3(-5,0,-15)
			_yard(bunker,23,14)
			_hall(bunker,16,10,"bunker")
			_art = _moving
			_net(bunker+Vector3(-1.6,4.86,0),Vector2(10.2,8.4),1940)
			_finish(roofs.back().node)
			_lookout(p+Vector3(10.6,0,-16))
			_bags(p+Vector3(6,0,-12),6,true)
			_bags(p+Vector3(-13,0,-8.1),9)
			_bags(p+Vector3(-18.2,0,-12),7,true)
			for v: Vector3 in [Vector3(-21,0,-18),Vector3(-16.8,0,-20),Vector3(4.9,0,-20),Vector3(17,0,-20),Vector3(21,0,17),Vector3(17,0,20)]:
				var h := 3.0+cos(v.x*2.17)
				var rot := Basis(Y,v.z*0.13)*Basis(Z,0.12*sin(v.x))
				_block(p+v,3.7,3.66)
				_art.rock(p+v+Y*h*0.3,Vector3(5.8,h*1.9,5.2),SLATE,rot)
				_art.rock(p+v+Y*h*0.58,Vector3(5.24,h*1.48,4.7),ICE,rot)
			_logpile(p+Vector3(-11,0,20))
			_gun_stores(p+Vector3(6,0,18))
			_truck(p+Vector3(-3,0,12),ARMY)
			_bags(p+Vector3(-12,0,13),8,true)
			_bags(p+Vector3(9.7,0,11),7)
			return p+Vector3(1.7,0,-8.6)
		"ferry_fob":
			_yard(p+Vector3(-2,0,-15),33,15,Surface.SLAB)
			_hall(p+Vector3(6,0,-16),16,11,"ferry_fob")
			_ruin(p+Vector3(-14,0,-18))
			_truck(p+Vector3(-7.5,0,-10),ARMY)
			_breach(p+Vector3(-20,0,-11.3),true)
			_bags(p+Vector3(-15.5,0,-8.1),8)
			_bags(p+Vector3(-21,0,-17.6),5,true)
			_pier(p+Vector3(39,0,16),true)
			_yard(p+Vector3(10,0,16),29,13)
			_gun_stores(p+Vector3(13,0,10.7))
			_tent(p+Vector3(2,0,18.8),ARMY)
			_signals(p+Vector3(2,0,18.8),p+Vector3(12,3.4,10.7))
			_crate(p+Vector3(7,0,19.5),SLATE,true)
			_bags(p+Vector3(-6,0,13),9,true)
			_breach(p+Vector3(-11.3,0,19))
			_drums(p+Vector3(19.8,0,20))
			return p+Vector3(6.3,0,10)
		"armor_hq":
			_yard(p+Vector3(-4,0,-16),39,14,Surface.SLAB)
			_highrise(p+Vector3(-10,0,-16),14,13.4,10,SLATE)
			_stack(p+Vector3(0.4,0,-20),17.4)
			_wreck(p+Vector3(8,0,-14))
			_breach(p+Vector3(14,0,-16),true)
			_bags(p+Vector3(8.5,0,-8.6),10)
			_drums(p+Vector3(-21,0,-13))
			_yard(p+Vector3(3,0,16),36,14,Surface.SLAB)
			_recovery_bay(p+Vector3(4,0,16))
			_truck(p+Vector3(-10,0,19))
			_bags(p+Vector3(17,0,12),9,true)
			_bags(p+Vector3(13.2,0,8.2),7)
			_breach(p+Vector3(20,0,19))
			return p+Vector3(-2.1,0,-9.3)
	return Vector3.ZERO


# An open-sided vehicle repair bay. Only the columns, hull and spare parts block movement.
func _recovery_bay(p: Vector3) -> void:
	_tractor(p-X*2.5)
	_drums(p+Vector3(5,0,1.2))
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var foot := p+Vector3(6.7*s,0,3.8*t)
			_solid(foot,0.48,6.18,0.48,IRON)
			_box(foot+Y*0.4,0.82,0.8,0.82,STONE)
			_art.beam(foot+Y*4,foot+Y*6-X*2.1*s,0.29,RUST)
		_box(p+Vector3(0,6.26,3.8*s),14.4,0.42,0.29,RUST)
		_box(p+Vector3(6.7*s,6.26,0),0.31,0.39,7.6,IRON)
	_box(p+Vector3(-1.1,6.71,0),0.8,0.51,8.5,GOLD)
	for s: float in [-1,1]:
		_art.cylinder(p+Vector3(-1.1,4.76,s*0.33),0.06,3.8,IRON)
	for i in 6:
		_box(p+Vector3(3.6+i*0.29,5.99,3.8),0.17,0.62,0.32,GOLD,Basis(Z,0.38))
	_box(p+Vector3(-1.1,3.16,0),1.64,0.71,1.26,SLATE)


func _zone(p: Vector3, record: Dictionary, ground) -> Vector3:
	var points: Array = record.sub_points
	match record.landmark:
		"windmill":
			_yard(p, 32, 32)
			_mill(p - X * 5 - Z * 3)
			_hall(p + Vector3(10, 0, -5), 10, 11, "barn", 0, Vector2(4.9,6.3), -2.2)
			_cottage(p + Vector3(14, 0, 12))
			_wheat(p + Vector3(-7, 0, 13))
			_fence(p - X * 18 - Z * 4, 16, true)
			_fence(p - X * 8 - Z * 16, 17)
			_cart(p + Vector3(-12, 0, 2))
			_crate(p + Vector3(7, 0, 5))
			_cottage(p + Vector3(-10, 0, -11), WOOD, SLATE)
			_breach(p + Vector3(13, 0, 5))
			_bags(p + Vector3(-0.6, 0, 5), 5)
		"birch_outpost", "pine_checkpoint":
			_yard(p, 28, 28)
			_lookout(p - Z * 2.4)
			_tent(p + Vector3(-10, 0, -4), ARMY)
			_cottage(p + Vector3(10, 0, -6), BRICK, SLATE)
			_ruin(p + Vector3(11, 0, 6),LOFT)
			_bags(p + Vector3(-7.8, 0, 9), 7)
			_bags(p - X * 17, 8, true)
			_drums(p - X * 5)
			_breach(p + Vector3(-13, 0, 7), true)
			if record.landmark == "birch_outpost":
				_birches(p - Z * 13)
			else:
				_barrier(p + Z * 14)
		"rail_yard", "rail_station":
			_station(p, record)
			return p + Vector3(-19, 0, 9)
		"stone_bridge":
			var east := p + X * (_bridge_bank + 10)
			var west := p - X * (_bridge_bank + 10)
			_yard(east - Z * 15, 14, 14, Surface.SLAB)
			_yard(west + Z * 16, 17, 14)
			_hall(east - Z * 14, 10, 8, "bunker")
			_wreck(west + Z * 14)
			_bags(west + Vector3(6, 0, 14), 9, true)
			_bags(east + Z * 10, 9)
			_drums(east + Vector3(2, 0, 14))
			_ruin(west + Vector3(1, 0, -14),FOUNDRY)
			_lamp(west + Vector3(4, 0, 8.6))
			_bags(east + Vector3(7, 0, -16), 7, true)
			_drums(west + Vector3(-5, 0, -14))
			return east + Vector3(6, 0, -10)
		"crossroads_town":
			# Four streets, four different uses. Break the kerb at the trampling
			# paths rather than hemming every block with a pristine rectangle.
			for side: float in [-1,1]:
				for row: float in [-1,1]:
					_yard(p + Vector3(19*side,0,18.8*row),32,26.4,Surface.PAVERS)
					var salt := side*9+row*5
					for i in 15:
						if cos(i*0.87+salt) < -0.59:
							continue
						var kerb := p+Vector3(side*(4+i*2),0.063,row*(5.71+0.08*sin(i+salt)))
						_box(kerb,1.94,0.16,0.37,STONE.lightened(0.13*sin(i)),Basis(Y,0.07*sin(i+salt)))
					if side==row:
						_lamp(p+Vector3(32*side,0,8.23*row))
			_church(_at(points[0]))
			_civic(_at(points[1]))
			# West church court. Broken lap of masonry returns towards the
			# cemetery, leaving the bell tower ladder free on the street.
			_breach(p+Vector3(-24,0,-21),true)
			_wreck(p+Vector3(-29,0,-26),true)
			_fence(p+Vector3(-6,0,-25),11,true)
			_crate(p+Vector3(-10,0,-16),ARMY)
			_crate(p+Vector3(-8.48,0,-16.36),WOOD)
			# Half the produce hall has fallen into the market lane.
			_market(p+Vector3(-23,0,13))
			_cart(p+Vector3(-27,0,21))
			_fence(p+Vector3(-33,0,21),12,true)
			_cottage(p+Vector3(-15,0,24),SAND,BRICK,11,6.4)
			_ruin(p+Vector3(-11,0,13),SHOP)
			_breach(p+Vector3(-17,0,10))
			_blast_fan(p+Vector3(-17,0,9.8),-Z)
			# East stable yard and a loading bay. Keep the vehicle pad clear.
			_cottage(p+Vector3(16,0,-24),LINEN,SLATE,12.1,7)
			_cottage(p+Vector3(29,0,-26),BRICK,COPPER,8,6)
			_breach(p+Vector3(9,0,-14),true)
			_fence(p+Vector3(17,0,-31),21)
			_wreck(p+Vector3(17,0,-10.3))
			_blast_fan(p+Vector3(16,0,-9.4),Z)
			_lamp(p+Vector3(5,0,-9))
			_truck(p+Vector3(26,0,29))
			_crate(p+Vector3(22,0,28),ARMY,true)
			_drums(p+Vector3(28,0,17))
			_breach(p+Vector3(26,0,19),true)
			_lamp(p+Vector3(-5,0,18))
			return p + Vector3(8, 0, 29)
		"fishing_village":
			_yard(p, 38, 29)
			_cottage(p+Vector3(-12,0,-7),BRICK,SLATE,8.5,6.2)
			_cottage(p+Vector3(1,0,-10),OAK,BEAM,10.2,5.6)
			_ruin(p+Vector3(12,0,-6),LOFT)
			_breach(p+Vector3(7,0,-9),true)
			_boat(p+Vector3(-9,0,5))
			_logpile(p+Vector3(10,0,5))
			_fence(p+Vector3(-13,0,13),8)
			_breach(p+Vector3(-16,0,5),true)
			_truck(p+Vector3(12,0,11),SLATE)
			_bags(p+Vector3(1,0,-4.7),5)
		"tunnel":
			_tunnel(p)
			_crate(p + Vector3(16, 0, -11))
			_barrier(p + Vector3(-16, 0, 11))
			return p + Vector3(-15, 0, -11)
		"lake_watch":
			return _island_watch(p,ground)
		"sawmill":
			_yard(p, 40, 37)
			_hall(p + Vector3(-8, 0, -7.5), 13, 14, "sawmill", 0, Vector2(5.4,8.1), 2.6)
			_logpile(p+Vector3(12,0,-12))
			_logpile(p+Vector3(10.7,0,-6.5),2)
			_logpile(p+Vector3(10,0,1),1)
			_truck(p + Vector3(6, 0, 10))
			_lookout(p + Vector3(-11, 0, 9))
			_drums(p - X * 13 + Z * 1)
			_breach(p + Vector3(17, 0, -3), true)
			_cottage(p + Vector3(-1, 0, 14), WOOD, SLATE, 7, 5)
		"port":
			_yard(p - Z * 1.5, 74, 36, Surface.SLAB)
			_hall(_at(points[0]) - Z * 5.5, 19, 16, "port_store", 0, Vector2(8.4,9.4), -2.8)
			_civic(_at(points[1]) - Z * 5)
			_pier(p + Z * 37, false)
			_breach(p + Vector3(12, 0, -14))
			_cottage(p + Vector3(30, 0, -14), BRICK, IRON)
			# Only the western crane still works. The eastern crane has buckled
			# onto the loading apron, leaving a walkable lane behind the wreck.
			_crane(p+Vector3(-10.6,0,11.8),1)
			_truck(p+Vector3(-26,0,10))
			_lamp(p+Vector3(-6.4,0,16))
			_drums(p+Vector3(-7,0,5))
			_fallen_crane(p+Vector3(13,0,12))
			_wreck(p+Vector3(27,0,9),true)
			for i in 8:
				var line := p+Vector3(-6.44-i*4.08,0.054,16.12)
				_box(line,3.62,0.04,0.29,GOLD)
				_box(line-Z*0.46,3.62,0.04,0.29,IRON)
				if i>2:
					_box(p+Vector3(i*4.1,0.054,16),2.71,0.05,0.24,GOLD.darkened(i*0.068))
			for i in 6:
				var cargo := p+Vector3(-31.5-(i%2)*1.63,0,6.45+floori(i/2.0)*1.42)
				_crate(cargo,OAK if i%2 else ARMY)
			_logpile(p+Vector3(29,0,-4))
			_crate(p+Vector3(16,0,4),ARMY,true)
		"ferry":
			_yard(p, 43, 35, Surface.SLAB)
			_pier(p + X * 30, true)
			_crane(p + Vector3(12, 0, 11))
			_truck(p + Vector3(-3, 0, 1))
			_cottage(p + Vector3(9, 0, -11), WOOD, IRON, 10, 6)
			_breach(p + Vector3(-17, 0, 8), true)
			_hall(p - X * 10.4 - Z * 9.2, 12, 13, "river_store", 0, Vector2(6.3,7.8), -1.7)
			_wreck(p + Z * 12 - X * 7,true)
		"workers":
			_yard(p, 43, 37, Surface.PAVERS)
			_highrise(p+Vector3(-14,0,-8),11.5,11.0,10.5,BRICK,"workers")
			_highrise(p+Vector3(0,0,-11.5),10.4,18.1,8.2,OAK,"laundry")
			_highrise(p+Vector3(13.5,0,-6),10.8,14.1,12.3,STONE,"exchange")
			_smoke(_site, p + Vector3(10, 14.1, -10), true)
			_ruin(p + Vector3(12, 0, 9))
			_cottage(p + Vector3(-12, 0, 11), STONE, SLATE)
			_breach(p + Vector3(-3, 0, 6))
			_drums(p + Vector3(-15, 0, 2))
			_wreck(p + X * 4 + Z * 15,true)
		"hill":
			_hill(p)
			return p + Vector3(-7.3,0,-9.0)
		"grain_silo":
			_yard(p, 44, 37, Surface.SLAB)
			_silo(p - Z * 4)
			_truck(p + Vector3(-10, 0, 12))
			_ruin(p + Vector3(13, 0, 9),LOFT)
			_crate(p + Vector3(9, 0, 12))
			_breach(p + Vector3(-17, 0, 11), true)
			_breach(p + Vector3(18, 0, -4), true)
			_drums(p + Vector3(18, 0, -12))
			return p + Vector3(-17, 0, 6)
		"fountain":
			_yard(p - Z, 43, 42, Surface.PAVERS)
			_fountain(p)
			_ruin(p + Vector3(-13, 0, 10),SHOP)
			_wreck(p + Vector3(-11, 0, -13))
			_breach(p + Vector3(9, 0, -12))
			_breach(p + Vector3(-18, 0, -2), true)
			for side: float in [-1, 1]:
				_bags(p + Vector3(17, 0, side * 7), 5, true)
				for edge: float in [-1, 1]:
					_lamp(p + Vector3(side * 18, 0, edge * 17))
			return p + X * 10
		"tram_depot":
			_yard(p, 44, 41, Surface.SLAB)
			_hall(p - Z * 10.5, 26, 20, "depot", 0, Vector2(7.7,12.8), 3.1)
			_breach(p + Vector3(-13, 0, 18))
			_drums(p + Vector3(18, 0, 9))
			for x: float in [-22, 5, 22]:
				var gantry := p + X * x + Z * 10
				for side: float in [-1, 1]:
					var pier := gantry + Z * (side * 7.6)
					_solid(pier, 0.31, 7.7, 0.31, IRON)
					_art.beam(pier + Y * 5.6, pier + Y * 7.12 - Z * (side * 2.6), 0.15, IRON)
					for y in [0.3, 0.9, 1.5]:
						_box(pier + Y * y, 0.34, 0.32, 0.34, GOLD)
					_art.cylinder(gantry + Z * (side * 4) + Y * 6.77, 0.13, 0.78, COPPER)
				_box(gantry + Y * 7.12, 0.22, 0.32, 15.7, IRON)
			for i in 2:
				var row := p + Z * (6 + i * 8)
				_tracks(row, 44)
				_box(row + Y * 6.4, 44, 0.064, 0.064, IRON)
				_car(row + X * (i * 17 - 9), true)
			return p + Vector3(-19, 0, -4)
		"department_store":
			_yard(p, 68, 44, Surface.PAVERS)
			_highrise(_at(points[0]), 22, 15, 14, SAND,"store")
			_hall(_at(points[1]), 20, 14, "bunker")
			_ruin(p + Z * 15,FOUNDRY)
			_truck(p - Z * 13)
			_wreck(p - X * 19 + Z * 15)
			_breach(p + Vector3(27, 0, 13))
			_breach(p + Vector3(-12, 0, -13))
			_cottage(p + Vector3(-23, 0, -15), BRICK, SLATE, 10, 6)
		"tractor_factory":
			_yard(p, 139, 47, Surface.SLAB)
			_breach(p + Vector3(-26, 0, 3), true)
			_breach(p + Vector3(26, 0, -8), true)
			var wings := [Vector2(-6.9,11.7), Vector2.ZERO, Vector2(8.5,13.5)]
			for i in points.size():
				var center := _at(points[i])
				_hall(center, [29, 36, 26][i], [22, 26, 22][i], "factory", i, wings[i], [-4,0,3.6][i])
				_foundry(center, i)
			return p + Vector3(-21, 0, 12)
		_:
			push_error("Unknown campaign zone landmark %s" % record.landmark)
	return p + Vector3(3.6, 0, 6.8)


func _foundry(p: Vector3, bay: int) -> void:
	var stack := p + Vector3(-10 if bay != 2 else 11, 0, -18)
	var h := 17.0 if bay == 0 else 27.0
	if bay == 2:
		_shattered_stack(stack)
	else:
		_stack(stack, h, bay == 1)
		_smoke(_site, stack + Y * (h + 0.43), true)
	if bay == 0:
		for i in 3:
			var boiler := p + Vector3([-4.7, 4.7, 10.0][i], 0, -17)
			_block(boiler, 4.45, 4.44)
			var top: float = [5.16, 9.62, 6.94][i]
			_art.cylinder(boiler + Y * (top * 0.5), 2.21, top, COPPER.lerp(SLATE, i * 0.27))
			for band in 3:
				_art.cylinder(boiler + Y * (top * (0.11 + band * 0.41)), 2.26, 0.14, IRON)
			_art.cone(boiler + Y * (top + 0.44), 2.29, 0.94, SLATE)
			_art.beam(boiler + Y * 3.34, boiler + Vector3(0, 3.34, 7), 0.62, RUST)
		_truck(p + Vector3(-10, 0, 17), SLATE)
		# Short lengths of rail awaiting the furnace.
		var stock := p + Vector3(9, 0, 17)
		_block(stock, 8.6, 3.49)
		for side: float in [-1, 1]:
			_box(stock + Vector3(2.7 * side, 0.18, 0), 0.51, 0.41, 3.51, BEAM)
		for i in 8:
			var bar := stock + Vector3(0.31 * sin(i * 4.2), 0.67 + (0.69 if i >= 5 else 0.0), (i % 5 - 2) * 0.68)
			var len_m := 7.71 + 0.5 * sin(i * 1.34)
			_box(bar, len_m, 0.65, 0.14, IRON)
			for side: float in [-1, 1]:
				_box(bar + Y * side * 0.29, len_m, 0.11, 0.57, RUST.lerp(IRON, 0.27 * (i % 4)))
	elif bay == 1:
		var flue := p + Vector3(-4, 0, -18)
		_stack(flue, 20.0, false)
		for level: float in [9.3,15.6]:
			var bridge := flue+Vector3(-3,level,0)
			_box(bridge,3.03,0.21,1.87,SLATE)
			for side: float in [-1,1]:
				var edge := bridge+Z*side*0.85
				_box(edge+Y,3.13,0.08,0.08,IRON)
				for j in 4:
					_box(edge+Vector3(j-1.5,0.54,0),0.089,1.07,0.089,IRON)
		_truck(p + Vector3(11, 0, 18))
		_drums(p + Vector3(-6.9, 0, 16))
		_bags(p + Vector3(-13.5, 0, 21.1), 8)
		for x: float in [-23, 23]:
			var lane := p + X * x
			for i in 14:
				_box(lane + Vector3(0, 0.04, i * 3 - 19), 0.22, 0.022, 1.61, LINEN)
			for z: float in [-18, 18]:
				var q := lane + Z * z
				_crate(q - X * 2.8)
				_crate(q - X * 2.8 + Z * 1.27)
	else:
		_tractor(p + Vector3(11, 0, 16))
		_ruin(p + Vector3(-9, 0, 16),FOUNDRY)
		_truck(p + Vector3(-10, 0, -18), RUST)


func _shattered_stack(p: Vector3) -> void:
	_block(p,4.06,4.06)
	_box(p+Y*0.63,4.14,2.17,4.14,SLATE)
	_art.cylinder(p+Y*3.62,1.92,4.03,BRICK)
	_art.cylinder(p+Y*5.64,1.49,0.07,Color("28211c"))
	for i in 16:
		var frame := Basis(Y,TAU*i/16)
		var height := 0.37 + maxf(0.0, 3.64*frame.x.z+0.85*sin(4.3*i))
		var lip := p+Y*5.6+frame.x*1.68
		_box(lip+Y*height*0.5,0.53,height,0.72,BRICK.darkened(0.32),frame)
		if i%3 == 0:
			_art.beam(lip+Y*height,lip+frame.x*0.61+Y*(height+0.87),0.09,IRON)


func _stack(p: Vector3, height: float, painted := true) -> void:
	_block(p, 4.06, 4.06)
	_art.cylinder(p - Y * 0.64, 2.09, 1.38, IRON)
	_art.cylinder(p + Y * height * 0.5, 2, height, BRICK)
	for i in (5 if painted else 0):
		_art.cylinder(p + Y * (height * (0.96 - i * 0.09)), 2.04, height * 0.087, LINEN if i % 2 else BRICK.darkened(0.2))
	_art.cylinder(p + Y * height, 2.32, 0.47, IRON)
	_art.cylinder(p + Y * (height + 0.24), 1.54, 0.08, Color("191c1c"))
	for i in 5:
		_art.cylinder(p + Y * (height * (0.07 + 0.105 * i)), 2.08, 0.22, IRON)


func _fence(p: Vector3, length: float, across_z := false) -> void:
	var rot := Basis(Y, PI * 0.5) if across_z else Basis.IDENTITY
	_block(p, 0.24 if across_z else length, length if across_z else 0.24)
	vaults.append(blockers.back())
	var count := ceili(length / 1.91)
	for i in count + 1:
		_box(p + rot.x * ((float(i) / count - 0.5) * length) + Y * 0.64, 0.16, 1.28, 0.16, WOOD)
	for y in [0.5, 0.95]:
		_box(p + Y * y, length, 0.17, 0.14, OAK, rot)


func _wheat(p: Vector3) -> void:
	for i in 28:
		for j in 19:
			var t := i*2.28+j*5.31
			var q := p+Vector3((i-13.5)*0.58+0.22*cos(t),0,(j-9)*0.51+0.11*sin(t))
			var h := (0.88+0.2*cos(t+1.7))*smoothstep(0.12,1.0,absf(q.x-p.x+sin(j*0.51)))
			_art.tuft(q,Vector3(1.57,h,1.53),Color("be9d55").lightened(0.11*(1+sin(t))),Basis(Y,t))
	_fence(p + Z * 5.8, 17)


func _birches(p: Vector3) -> void:
	# Two uneven clumps and a splintered trunk mark the orchard opening.
	for offset: Vector2 in [Vector2(-14,1),Vector2(-11,-3),Vector2(-6.5,-1),Vector2(-1,1),
			Vector2(5,-2),Vector2(9,1.3),Vector2(14,-2.2)]:
		var q := p+Vector3(offset.x,0,offset.y)
		var broken := offset.x == -1
		var h := 2.9 if broken else 5.88+sin(offset.x*0.92)*1.41
		_block(q,0.52,0.52)
		_art.cylinder(q+Y*h*0.5,0.25,h,LINEN)
		for i in floori(h):
			_art.cylinder(q+Y*(i+0.46),0.259,0.108,BEAM)
		for i in (2 if broken else 4):
			var branch := X.rotated(Y,i*2.38+offset.x)
			var fork := q+Y*(h-2.1+i*0.49)
			var tip := fork+branch*(0.91+0.34*cos(offset.x+i))+Y*1.37
			_art.beam(fork,tip,0.18,LINEN)
			if not broken:
				var tint := Color("70853e").lerp(Color("d49537"),0.44+0.39*sin(offset.x+i*0.73))
				_art.rock(tip,Vector3(2.85,3.47+cos(i+offset.y),2.62),tint,Basis(Y,offset.x+i*2.12))


func _mill(p: Vector3) -> void:
	_round_block(p,3.75)
	_art.cylinder(p - Y * 0.64, 3.85, 1.38, SLATE)
	_art.cylinder(p + Y * 5.4, 3.74, 10.8, LINEN)
	_art.cylinder(p + Y * 11.58, 3.98, 2.48, WOOD)
	_art.cone(p + Y * 15.12, 4.74, 4.85, BRICK)
	_art.cylinder(p + Y * 0.48, 3.84, 0.96, STONE)
	_art.cylinder(p + Y * 7.1, 4.76, 0.37, BEAM)
	for i in 12:
		var rot := Basis(Y, i * TAU / 12)
		var edge := p + rot.z * 4.48
		_box(edge + Y * 7.72, 0.13, 1.18, 0.16, OAK, rot)
		_box(edge + Y * 8.18, 2.42, 0.14, 0.17, OAK, rot)
		_art.beam(edge + Y * 6.92, p + rot.z * 3.61 + Y * 5.57, 0.19, WOOD)
		if i % 2:
			_box(p + rot.z * 3.66 + Y * 4.12, 0.93, 1.61, 0.14, GLASS, rot)
	_box(p + Vector3(0, 1.51, 3.61), 2.08, 3.02, 0.39, BEAM)
	var axle := p + Vector3(0, 11.31, 5.44)
	_art.cylinder(axle - Z * 1.31, 0.49, 3.34, BEAM, Basis(X, PI * 0.5))
	_sails = _part("Sails", axle)
	_sails.rotation.z = 0.69
	for i in 4:
		var rot := Basis(Z, i * PI * 0.5)
		_box(rot.y * 4.67, 0.29, 9.34, 0.34, BEAM, rot)
		_box(rot * Vector3(-0.93, 6.04, 0), 1.66, 6.35, 0.12, LINEN, rot)
		_box(rot * Vector3(-1.78, 6.04, 0), 0.17, 6.49, 0.19, WOOD, rot)
		for j in 8:
			_box(rot * Vector3(-0.88, 2.91 + j * 0.9, 0.06), 1.89, 0.11, 0.16, OAK, rot)
	_art.cylinder(Z * 0.25, 0.77, 0.44, BRICK, Basis(X, PI * 0.5))
	_finish(_sails)


func _lamp(p: Vector3) -> void:
	_block(p, 0.47, 0.47)
	_art.cylinder(p + Y * 0.38, 0.26, 0.76, IRON)
	_art.cylinder(p + Y * 2.5, 0.107, 4.98, IRON)
	_art.cylinder(p + Y * 5, 0.36, 0.18, IRON)
	_art.cylinder(p + Y * 5.48, 0.32, 0.84, LINEN)
	_art.cone(p + Y * 6.07, 0.62, 0.47, SLATE)
	_art.rock(p + Y * 6.37, Vector3.ONE * 0.23, GOLD)


func _cart(p: Vector3) -> void:
	_block(p, 4.22, 2.23)
	_box(p + Y * 0.72, 3.31, 0.28, 1.72, BEAM)
	for s: float in [-1, 1]:
		_box(p + Vector3(-0.16, 1.26, s * 0.86), 3.14, 0.81, 0.18, WOOD)
		_box(p + Vector3(1.46, 0.62, s * 0.57), 2.36, 0.14, 0.12, OAK)
		var wheel := p + Vector3(-0.23, 0.72, s * 1.03)
		_art.cylinder(wheel, 0.73, 0.18, IRON, Basis(X, PI * 0.5))
		for i in 4:
			_box(wheel, 1.32, 0.084, 0.26, OAK, Basis(Z, i * PI * 0.25))
		_art.rock(p + Vector3(s * 0.71, 1.39, 0), Vector3(1.44, 1.67, 1.7), SAND)


func _market(p: Vector3, stripe := BRICK) -> void:
	_solid(p, 4.73, 1.06, 2.13, WOOD)
	for s: float in [-1, 1]:
		_box(p + Vector3(s * 2.21, 1.42, 0), 0.13, 2.84, 0.16, BEAM)
	for i in 9:
		var x := (i - 4) * 0.61
		var cloth := stripe if i % 2 == 0 else LINEN
		_box(p + Vector3(x, 2.74, 0), 0.61, 0.14, 2.85, cloth, Basis(X, 0.23))
		_box(p + Vector3(x, 2.22, 1.39), 0.61, 0.41, 0.1, cloth)
		_art.rock(p + Vector3(x * 0.75, 1.19, 0.68), Vector3(0.53, 0.61, 0.55), GOLD if i % 2 else ARMY)


func _church(p: Vector3) -> void:
	_solid(p - Z * 3.21, 12.44, 7.62, 8.38, LINEN)
	_pitch(p + Vector3(0, 7.62, -3.21), 12.44, 3.66, 8.38, BRICK, LINEN)
	for s: float in [-1, 1]:
		for i in 3:
			var casement := p + Vector3(6.23 * s, 4.1, -6.04 + i * 2.69)
			_box(casement, 0.15, 3.84, 1.54, GLASS)
			_box(casement, 0.26, 4.13, 0.11, GOLD)
			_box(casement + Y * 0.49, 0.26, 0.12, 1.56, GOLD)
			_box(casement - Z * 1.04, 0.47, 6.89, 0.37, STONE)
		_window(p + Vector3(s * 4.68, 4.37, 1.02), 1.17, 4.12, OAK)
		_box(p + Vector3(s * 5.88, 3.76, 1.04), 0.68, 7.44, 0.9, STONE)
	var base := p + Z * 3.41
	_platform(base, 5.62, 5.45, 14.765)
	_box(base + Y * 7.2, 5.62, 14.4, 5.45, SAND)
	_box(base + Y * 14.54, 6.16, 0.45, 6.06, LINEN)
	_railing(base + Y * 14.765, 5.62, 5.45, STONE)
	for y in [0.49, 7.9, 13.78]:
		_box(base + Y * y, 5.96, 0.4, 5.75, STONE)
	for s: float in [-1, 1]:
		_box(base + Vector3(s * 2.53, 7.26, 2.73), 0.39, 14.52, 0.31, LINEN)
		_box(base + Vector3(s * 2.81, 10.74, 0), 0.25, 3.31, 0.76, GLASS)
		_box(base + Vector3(s * 2.89, 11.15, 0), 0.25, 0.21, 1.77, GOLD)
	_box(base + Vector3(0, 1.92, 2.78), 2.34, 3.84, 0.16, BEAM)
	_art.cylinder(base + Vector3(0, 3.81, 2.78), 1.17, 0.19, BEAM, Basis(X, PI * 0.5))
	_clock(base + Vector3(-1.52, 11.36, 2.79), 0.61)
	# Set the steeple over the nave, behind the only climbable balcony.
	var spire := base - Z * 4.86
	_box(spire + Y * 11.19, 4.45, 7.16, 4.01, SAND)
	for s: float in [-1, 1]:
		for end: float in [-1, 1]:
			_box(spire + Vector3(s * 1.91, 16.51, end * 1.64), 0.62, 3.68, 0.62, LINEN)
	_art.cone(spire + Y * 17.06, 1.27, 2.42, OAK)
	_box(spire + Y * 18.4, 5.13, 0.38, 4.93, COPPER)
	_art.cylinder(spire + Y * 18.81, 2.66, 0.43, COPPER.darkened(0.32))
	_art.cone(spire + Y * 23.12, 2.93, 9.16, COPPER)
	_box(spire + Y * 28.76, 0.29, 3.36, 0.29, GOLD)
	_box(spire + Y * 29.36, 2.21, 0.28, 0.27, GOLD)


func _civic(p: Vector3) -> void:
	_solid(p, 16, 6.54, 8, SAND)
	_pitch(p + Y * 6.54, 16, 2.61, 8, COPPER, LINEN)
	_box(p + Y * 0.48, 16.24, 0.96, 8.19, STONE)
	_box(p + Y * 6.18, 16.41, 0.43, 8.22, LINEN)
	for s: float in [-1, 1]:
		for z in [-2.4, 0.0, 2.4]:
			var pane := p + Vector3(s * 8, 3.44, z)
			_box(pane, 0.19, 2.94, 1.59, GLASS)
			_box(pane, 0.29, 0.11, 1.71, LINEN)
			_box(pane, 0.31, 3.12, 0.106, LINEN)
		_box(p + Vector3(s * 6.63, 8.3, -1.39), 0.84, 3.44, 0.92, BRICK)
		_box(p + Vector3(s * 6.63, 10.02, -1.39), 1.03, 0.29, 1.09, SLATE)
	_box(p + Vector3(0, 2, 4.05), 3.01, 4, 0.28, BEAM)
	for i in 6:
		var x := (i - 2.5) * 2.78
		_art.cylinder(p + Vector3(x, 3.02, 5.25), 0.36, 6.03, LINEN)
		_block(p + Vector3(x, 0, 5.25), 0.72, 0.72)
		if absf(x) > 2:
			_window(p + Vector3(x, 3.79, 4.1), 1.77, 2.87, STONE)
	_box(p + Vector3(0, 6.18, 5), 16.62, 0.58, 2.49, LINEN)
	_art.gable(p + Vector3(0, 7.36, 5), Vector3(2.47, 2.04, 16.61), LINEN, Basis(Y, PI * 0.5))
	_art.cylinder(p + Vector3(0, 7.26, 6.29), 0.69, 0.12, OAK, Basis(X, PI * 0.5))


# The through line breaks over the convoy road. Both surviving decks have
# a service ladder. Only the piers obstruct passage underneath.
func _viaduct(p: Vector3, ground) -> void:
	const H := 6.6
	var girder := Color("654237")
	for sign_x: float in [-1,1]:
		var axis := X*sign_x
		var deck := p + axis*24.5
		_platform(deck,37,5.8,H,false,true)
		var crown := deck + Y*H
		_box(crown-Y*0.36,37,0.66,5.74,SLATE)
		_tracks(crown,37)
		# Splayed pier heads, dark bearings and connecting wind bracing.
		for d: float in [9,20,41.5]:
			var pier := p + axis*d
			_solid(pier,2.27,H-1.25,4.76,STONE.darkened(0.25))
			_box(pier+Y*0.38,3.11,0.77,5.46,SLATE)
			_box(pier+Y*(H-1.06),3.65,0.59,5.68,STONE)
			for face: float in [-1,1]:
				_box(pier+Y*(H-0.74)+Z*face*2.14,2.16,0.23,0.86,IRON)
				_box(pier+Y*2.89+Z*face*2.4,1.26,3.7,0.13,SLATE)
		for face: float in [-1,1]:
			var line := p + Y*H + Z*face*2.7
			_box(line+axis*24.5-Y*0.55,37.3,1.08,0.32,girder)
			for row: float in [-1.11,0.06]:
				_box(line+axis*24.5+Y*row,37.37,0.13,0.51,IRON)
			for i in 12:
				var a := line + axis*(6.0+3.08*i)
				var b := a + axis*3.08
				if i == 5 and face > 0:
					continue
				var h := 2.35 if i >= 4 else 1.12
				_art.beam(a,a+Y*h,0.14,IRON)
				_art.beam(a+Y*h,b+Y*h,0.17,girder)
				if i >= 4:
					_art.beam(a+Y*h*(i%2),b+Y*h*(1-i%2),0.19,girder)
				else:
					_art.beam(a+Y*0.49,b+Y*0.49,0.065,IRON)
			var torn := line + axis*6
			_art.beam(torn,torn-axis*(3.1-face*0.7)-Y*(2.8+sign_x),0.43,girder)
			_art.beam(torn-Y,torn-axis*1.42-Y*3.63,0.23,IRON)
			var rail := p + Y*(H+0.13) + axis*6.1 + Z*face*0.8
			var twist := rail-axis*(2.7+sign_x*face)-Y*0.8
			_art.beam(rail,twist,0.15,IRON)
			_art.beam(twist,twist-axis*0.47-Y*(1.4+face*0.58)+Z*face*0.34,0.15,RUST)
		# Connect the elevated track all the way to the surveyed ground
		# railway at each end. The old cart road passes under the west span.
		var end := p + axis*72
		var grade: float = ground.height_at(_xz(end))-_site.position.y
		var begin := p + axis*43 + Y*H
		var finish := end + Y*grade
		var span := platforms.back() as Dictionary
		span.approach = _xz(end)
		span.inward = -sign_x
		span.ground_y = grade+_site.position.y
		rail_decks.append(span)
		for i in 29:
			var q := begin.lerp(finish,(i+0.5)/29.0)
			var soil: float = ground.height_at(_xz(q))-_site.position.y
			var h := maxf(0.25,q.y-soil)
			_box(q-Y*(h+0.46)*0.5,1.02,h+0.29,5.36,SLATE.lerp(BEAM,0.19*sin(i)))
			if h > 0.56:
				_block(q,1.0,5.32)
			_box(q,0.21,0.12,2.76,BEAM)
			for side: float in [-1,1]:
				var r := q+Z*side*2.6-Y*h*0.58
				_art.rock(r,Vector3(2.33,h*1.19,1.31),STONE.darkened(0.33+0.16*sin(i)))
		for side: float in [-1,1]:
			var offset := Z*side*0.8 + Y*0.125
			_art.beam(begin+offset,finish+offset,0.14,IRON)
	for i in 18:
		var rubble := p+Vector3(3.4*sin(i*4.3),0.11,-2.1+cos(i)*1.89)
		_art.rock(rubble,Vector3(1.38,0.75,1.29),STONE.lerp(IRON,0.24*(i%4)),Basis(Y,i*1.3))
	_ruin(p - Z * 5.2)
	_breach(p+Vector3(-5.5,0,6.1))
	_drums(p + Vector3(11,0,5.7))


func _tracks(p: Vector3, length: float) -> void:
	_box(p, length, 0.052, 3.71, STONE.darkened(0.15))
	for i in floori(length):
		_box(p + Vector3(i + 0.5 - length * 0.5, 0.05, 0), 0.24, 0.066, 2.63, BEAM)
	for s: float in [-1, 1]:
		_box(p + Vector3(0, 0.13, s * 0.8), length, 0.12, 0.15, IRON)


func _car(p: Vector3, tram: bool, engine := false) -> void:
	_block(p,12.86,3.18)
	if engine:
		_box(p+Y*0.97,13.08,0.49,3.12,IRON)
		_locomotive(p)
		return
	# A low continuous running board and rolled roof edge allow a direct
	# two-hand mantle from any side. No ladder or special mount point.
	var rim: Rect2 = blockers.back()
	var height := 3.2 if tram else 3.4
	platforms.append({"rect":rim.grow(-0.22),"rim":rim,"base_y":_site.position.y,"height":height,
			"foot":_xz(p+Z*2.71),"top":_xz(p+Z*0.48),"type":"tram" if tram else "wagon"})
	var part := posmod(floori(p.x/3.5)+roundi(p.z*1.3),7)
	var tint: Color = [ARMY,BEAM,SLATE,RUST,Color("574e41"),WOOD,Color("673932")][part]
	if tram:
		tint = Color("803629") if part%2 else Color("335654")
	# Axle boxes between the wheels and the sprung underframe. Passenger
	# windows start above seated shoulder height. Keep the deck independent
	# of the trim so the handhold remains at the real roof height.
	var chassis := Color("2b2927")
	_box(p+Y*0.81,12.84,0.31,2.82,chassis)
	_box(p+Y*((height+0.62)*0.5),12.68,height-1.24,2.86,tint)
	var top := p+Y*(height-0.03)
	var cover := Color("434543") if part%3 else Color("5b5348")
	if _snow:
		cover = Color("b7c3c7").darkened(0.03*part)
	_box(top-Y*0.26,12.83,0.41,2.81,tint.darkened(0.24))
	_box(top-Y*0.088,12.86,0.113,3.1,chassis)
	_box(top,12.88,0.06,2.97,cover)
	var hit := float(part-3)*1.59
	# Patch plates, char marks and a flush inspection hatch. Keep the
	# entire standing lane on one level, including over the damaged panels.
	for i in 12:
		var plate := top+Vector3(i*1.04-5.72,0.032,0)
		if (i+part)%5 == 1:
			_box(plate,1.025,0.027,2.89,cover.darkened(0.09+0.04*(i%4)))
		if i%2 == 0:
			_box(plate+X*0.514+Y*0.023,0.055,0.035,3.06,cover.lightened(0.13))
	if part in [0,2,5]:
		var scar := top+Vector3(hit,0.058,0.61*sin(part))
		_art.rock(scar,Vector3(1.85+part*0.19,0.065,1.68),cover.darkened(0.51),Basis(Y,part*0.82))
		for i in 5:
			var q := scar + Vector3(cos(i*2.4)*0.76,0.034,sin(i*3.4)*0.38)
			_art.rock(q,Vector3(0.5,0.062,0.38),IRON.darkened(i*0.12))
	elif part in [3,6]:
		var patch := top+Vector3(hit,0.06,-0.3)
		_box(patch,1.85,0.045,1.5,SLATE,Basis(Y,0.13))
		for s: float in [-1,1]:
			_box(patch+X*0.68*s+Y*0.033,0.08,0.035,1.45,IRON,Basis(Y,0.13))
	var hatch := top+X*(4.65 if hit<0 else -4.65)+Y*0.071
	_box(hatch,1.28,0.076,1.32,IRON)
	_box(hatch+Y*0.051,1.08,0.053,1.14,cover.darkened(0.24))
	for s: float in [-1,1]:
		var flank := p+Z*(s*1.43)
		var cab := p+X*(s*6.34)
		var outward := Z*s
		for end: float in [-1,1]:
			var axle := p+Vector3(4.36*end,0.516,s*0.817)
			for x in [-0.81,0.81]:
				_art.cylinder(axle+X*x,0.348,0.23,chassis,Basis(X,PI*0.5))
				_art.cylinder(axle+X*x+outward*0.12,0.23,0.079,SLATE,Basis(X,PI*0.5))
			_box(axle+outward*0.26,2.24,0.16,0.16,IRON)
			_box(axle+outward*0.28,0.72,0.31,0.17,chassis)
			_art.cylinder(cab+Vector3(0.14*s,0.89,end*0.92),0.17,0.29,chassis,Basis(Z,PI*0.5))
		_box(flank+Y*0.595,12.86,0.11,0.46,SLATE)
		_box(cab+Y*0.595,0.45,0.11,2.86,SLATE)
		_box(flank+Y*1.1,12.75,0.12,0.24,tint.darkened(0.34))
		_box(cab+Y*1.1,0.22,0.12,2.93,tint.darkened(0.34))
		_box(flank+Y*(height-0.24),12.85,0.38,0.15,cover.darkened(0.25),Basis(X,-s*0.23))
		_box(flank+Y*(height-0.058)+outward*0.082,12.91,0.099,0.149,cover.lightened(0.13))
		if tram:
			_box(flank+Y*2.304,12.71,0.99,0.072,LINEN.darkened(0.1))
			_box(flank+Y*1.676,12.72,0.072,0.14,OAK)
			for i in 7:
				var window := flank+Vector3((i-3)*1.37,2.31,s*0.061)
				_box(window,1.191,0.84,0.078,GLASS.darkened(0.04*posmod(part+i,5)))
				_box(window+Y*0.23+outward*0.05,1.17,0.044,0.04,BEAM)
				if posmod(i+part,4) == 0:
					_box(window+outward*0.06,1.24,0.16,0.054,WOOD,Basis(Z,0.41*s))
			for x in [-5.48,5.48]:
				var leaf := flank+Vector3(x,1.79,s*0.061)
				_box(leaf,1.14,2.01,0.11,tint.darkened(0.37))
				for u: float in [-1,1]:
					_box(leaf+Vector3(0.239*u,0.45,s*0.062),0.386,0.92,0.044,GLASS)
				_box(leaf+outward*0.076,0.057,1.99,0.06,chassis)
			_box(cab+Y*2.285,0.12,1.04,2.845,LINEN)
			for i in 3:
				_box(cab+Vector3(0,2.31,(i-1)*0.89),0.16,0.87,0.81,GLASS)
			_art.cylinder(cab+Y*1.47,0.215,0.22,chassis,Basis(Z,PI*0.5))
			_art.cylinder(cab+Y*1.47+X*s*0.12,0.151,0.05,LINEN,Basis(Z,PI*0.5))
		else:
			for i in 9:
				_box(flank+Vector3((i-4)*1.52,2.0,0),0.12,2.22,0.17,IRON)
			for i in 5:
				_box(flank+Y*(1.31+i*0.393),12.56,0.029,0.032,tint.darkened(0.37))
			var door := flank+Y*2.012+outward*0.11
			_box(door,3.21,1.98,0.091,WOOD.darkened(part*0.042))
			_box(door+outward*0.068,3.56,0.15,0.07,IRON,Basis(Z,0.51*s))
			_box(flank+Vector3(5.26,2.42,s*0.062),1.14,0.41,0.09,SAND.darkened(0.15))
			for i in 3:
				_box(cab+Z*((i-1)*1.24)+Y*2.0,0.16,2.3,0.11,IRON)
			_box(cab+X*s*0.081+Y*2.03,0.089,0.16,3.0,IRON,Basis(X,0.52))
	if tram:
		# The broken current collector lies folded against one end.
		var joint := top + Vector3(3.4 if hit<0 else -3.4,0.065,-1.16)
		for s: float in [-1,1]:
			_art.beam(joint,joint+Vector3(1.29*s,0.024,0.19*s),0.052,IRON)
			_art.beam(joint+Y*0.042,joint+Vector3(1.29*s,0.024,0.19*s),0.052,IRON)
		_box(joint+Y*0.069,0.097,0.054,0.59,IRON,Basis(Y,-0.29))


func _locomotive(p: Vector3) -> void:
	var black := Color("262c30")
	var boiler := p + Vector3(1.46, 2.44, 0)
	_art.cylinder(boiler, 1.29, 9.42, black, Basis(Z, PI * 0.5))
	for i in 6:
		_art.cylinder(boiler + X * (i * 1.78 - 4.29), 1.33, 0.18, SLATE, Basis(Z, PI * 0.5))
	_art.cylinder(boiler + X * 4.73, 0.96, 0.29, IRON, Basis(Z, PI * 0.5))
	_art.cylinder(boiler + X * 4.92, 0.29, 0.09, LINEN, Basis(Z, PI * 0.5))
	_box(p + Vector3(-4.81, 2.67, 0), 3.37, 3.06, 3.03, SLATE)
	_box(p + Vector3(-4.81, 3.11, 0), 2.42, 1.16, 3.08, GLASS)
	_box(p + Vector3(-4.81, 4.24, 0), 3.84, 0.29, 3.37, ICE if _snow else black)
	var funnel := p + Vector3(4.94, 4.39, 0)
	_art.cylinder(funnel, 0.48, 1.92, IRON)
	_art.cylinder(funnel + Y * 0.88, 0.71, 0.34, black)
	for x in [-1.47, 1.75]:
		_art.cylinder(p + Vector3(x, 3.78, 0), 0.59, 0.83, SLATE)
	for s: float in [-1, 1]:
		for i in 5:
			var wheel := p + Vector3(i * 1.94 - 3.93, 1.04, s * 1.41)
			_art.cylinder(wheel, 0.88, 0.37, black, Basis(X, PI * 0.5))
			_art.cylinder(wheel + Z * (s * 0.19), 0.62, 0.09, BRICK, Basis(X, PI * 0.5))
		_box(p + Vector3(0, 1.13, s * 1.67), 8.24, 0.19, 0.13, STONE)
	_box(p + Vector3(6.51, 0.91, 0), 0.29, 0.57, 3.11, BRICK)


func _station(p: Vector3, record: Dictionary) -> void:
	var wide: bool = not record.sub_points.is_empty()
	_yard(p + Z * 3, 78 if wide else 45, 36, Surface.SLAB)
	for i in 2:
		var track := p + Z * (i * 7 - 8)
		_tracks(track, 78 if wide else 45)
		for x in ([-29, -15, 2, 16, 30] if wide else [-13, 5]):
			_car(track + X * (x + i * 2), false, i == 0 and x == (30 if wide else 5))
		var stop := track + X * (38.81 if wide else 20.51)
		_box(stop + Y * 0.72, 0.29, 1.38, 2.73, BEAM)
		_block(stop, 0.29, 2.73)
		vaults.append(blockers.back())
		for j in 5:
			_box(stop + Vector3(0, 1.16, (j - 2) * 0.5), 0.34, 0.42, 0.5, RED if j % 2 else LINEN)
	_crate(p + Vector3(18, 0, 16), ARMY)
	_lamp(p + Vector3(18, 0, 6))
	_drums(p + Vector3(-18, 0, 17))
	if record.landmark == "rail_station":
		_highrise(p + Z * 10, 19, 13.2, 9.5, STONE)
		_clock(p + Vector3(-4.2, 11.33, 14.99))
		for s: float in [-1, 1]:
			_box(p + Vector3(5.28 * s, 4.02, 16), 8.21, 0.31, 3.12, COPPER)
			for x in [2.25, 5.26, 8.27]:
				_solid(p + Vector3(x * s, 0, 17.14), 0.29, 4, 0.29, IRON)
		_breach(p + Vector3(-15, 0, 10), true)
		_wreck(p + Vector3(15, 0, 11))
	else:
		if _snow:
			_hall(p + Vector3(-5, 0, 12), 21, 9.2, "rail_goods", 0, Vector2(-6.1,5.7), 1.41)
		else:
			_hall(p + Vector3(-8.3, 0, 12), 13.4, 11.6, "rail_goods", 0, Vector2(6.4,7.4), -1.74)
		_breach(p + Vector3(8, 0, -13))
		_drums(p + Vector3(-16, 0, -13))
		if record.get("destructible") == "fuel_tanks":
			var tank := p + Vector3(12, 0, 12)
			fuel[record.id] = _xz(tank)
			_target(tank, record.id, "fuel")
		else:
			_crane(p + Vector3(22, 0, 11))
			_cottage(p + Vector3(-31, 0, 10), BRICK, SLATE)


func _barrier(p: Vector3) -> void:
	_solid(p - X * 3.76, 0.49, 2, 0.49, IRON)
	for i in 12:
		var palette := RED if i % 2 == 0 else ICE
		_box(p + Vector3(i * 0.62 - 3.62, 1.67 + i * 0.19, 0), 0.67, 0.25, 0.23, palette, Basis(Z, 0.3))


# Small, walkable chips spill through a breach. Taller fragments stay
# within the actual wall footprint. A fan breaks up straight pavement edges.
func _blast_fan(p: Vector3, direction: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)
	var cross := direction.cross(Y)
	for i in 58:
		var reach := rng.randf_range(0.15,1)
		var outward := direction*(reach*reach*5.2)
		var rubble := p+outward+cross*rng.randf_range(-3,3)*(reach+0.43)
		var width := rng.randf_range(0.21,0.86)*(1.24-reach*0.71)
		var rot := Basis.from_euler(Vector3(rng.randf_range(-0.18,0.32),i*1.48,0.18*sin(i)))
		var tint := BRICK.lerp(STONE,rng.randf()).darkened(reach*0.47)
		_art.rock(rubble+Y*0.104,Vector3(width,width*0.59,width*0.87),tint,rot)
		if i%13==0:
			_box(rubble+Y*0.17,0.14,0.13,width*2.36,BEAM,Basis(Y,i*1.7))


func _breach(p: Vector3, across_z := false) -> void:
	var rot := Basis(Y, PI * 0.5) if across_z else Basis.IDENTITY
	# Only the tall fragment is impassable. Shallow debris is walkable.
	for span: Vector2 in [Vector2(-2.59,2.21),Vector2(1.11,5.18)]:
		_block(p + rot.x * span.x,0.62 if across_z else span.y,span.y if across_z else 0.62)
	vaults.append(blockers.back())
	var scar := 0.73*p.x+1.97*p.z
	var face := BRICK.darkened(0.31) if _ash else STONE.lerp(BEAM,0.23+0.19*sin(scar))
	var brickwork := cos(scar*2.01)>0
	for i in 10:
		var x := (i - 4.5) * 0.74
		var h := 0.92 + 0.28*sin(scar+i*1.51) + 0.13*cos(i*6.7+scar)
		if i<3:
			h = 2.11+0.41*(2-i)+0.37*sin(i*1.45+scar)
		elif brickwork:
			h += 0.3*(1.0-float(i)/10)
		_box(p + rot.x * x + Y * (h * 0.5), 0.739, h, 0.59+0.031*sin(scar+i), face.darkened(0.04 * (i % 3)), rot)
		var cap := p+rot.x*x+Y*h
		_box(cap,0.728,0.14,0.62,ICE if _snow else (BRICK if brickwork else SLATE),rot*Basis(Z,0.10*cos(scar+i)))
		if i < 3 and not brickwork:
			_art.beam(cap,cap+Y*(0.4+0.28*sin(scar+i))+rot.x*0.18,0.063,IRON)
		for s: float in [-1, 1]:
			var q := p + rot * Vector3(x, 0.14, s * (0.5 + 0.21 * cos(i * s + 0.5)))
			_art.rock(q, Vector3(1.02, 0.62, 0.84), BRICK.lerp(IRON, absf(sin(i * 7.5))))
			_box(q + Y * 0.24, 0.58, 0.19, 0.26, face, rot * Basis(Y, i * 1.94) * Basis(Z, 0.64 * s))
	if brickwork:
		_art.beam(p+rot*Vector3(-3.47,2.61,0.35),p+rot*Vector3(0.12,0.33,0.61),0.17,BEAM)
	else:
		for i in 3:
			_box(p+rot*Vector3(-2.51,0.84+i*0.38,0.31),1.96,0.22,0.14,WOOD,rot*Basis(Z,0.13*sin(scar+i)))


func _wreck(p: Vector3, stripped := false) -> void:
	# An abandoned armoured hull. The slipped track exposes the road wheels.
	_block(p, 7.14, 3.41)
	var soot := Color("282625")
	var rust := Color("75412d")
	var tilt := Basis(Z, -0.11)
	_box(p + Y * 0.89, 6.16, 1.13, 2.47, soot, tilt)
	_box(p + Y * 1.41, 5.46, 0.52, 2.49, rust, tilt)
	for s: float in [-1, 1]:
		var track := p + Z * (s * 1.33)
		_box(track + Y * 0.12, 6.27, 0.23, 0.56, IRON)
		for i in 6:
			var hub := track + Vector3(i * 1.01 - 2.57, 0.59, 0)
			var axis := Basis(X, PI * 0.5)
			_art.cylinder(hub, 0.51, 0.53, soot, axis)
			_art.cylinder(hub + Z * (0.26 * s), 0.34, 0.08, rust if i % 2 else SLATE, axis)
		if s < 0:
			_box(track + Y * 1.14, 5.99, 0.22, 0.59, IRON)
		else:
			_box(track + Vector3(-1.69, 1.18, 0), 3.03, 0.22, 0.58, IRON)
			_box(track + Vector3(-0.34, 0.67, 0.26), 0.28, 1.17, 0.5, soot, Basis(Z, 0.27))
	var ring := p + Vector3(-0.73, 2.03, 0)
	if stripped:
		# With the turret torn away the open race and a split engine deck remain.
		_art.cylinder(ring-Y*0.23,1.22,0.18,SLATE,tilt)
		_art.cylinder(ring-Y*0.23+tilt.y*0.1,1.07,0.04,Color("171719"),tilt)
		for i in 10:
			var theta := i*TAU/10
			_art.cylinder(ring-Y*0.23+tilt*Vector3(1.15*cos(theta),0.12,1.15*sin(theta)),0.063,0.09,rust,tilt)
		for s: float in [-1,1]:
			_box(p+Vector3(1.75,1.86,0.79*s),1.89,0.12,1.16,IRON,tilt*Basis(X,s*0.94))
	else:
		_art.cylinder(ring, 1.34, 0.98, IRON, tilt)
		_art.cylinder(ring + tilt.y * 0.51, 0.77, 0.11, soot, tilt)
		_art.cylinder(ring + Vector3(-0.67, 0.87, 0), 0.69, 0.12, rust, Basis(Z, 1.09))
		var bearing := sin(_site.position.x*0.52+p.z)*0.46
		_art.beam(ring,ring+Basis(Y,bearing)*Vector3(4.08,-0.84,0),0.34,soot)
		for i in 9:
			var q := p + tilt * Vector3(sin(i * 4.27) * 2.24, 1.68, sin(i) * 0.77)
			_art.rock(q, Vector3(0.64, 0.54, 0.5), soot)


func _tunnel(p: Vector3) -> void:
	# Open cut between portal buttresses. Leave a continuous sight line to the road.
	for side: float in [-1, 1]:
		var bank := p + Z * (side * 14.5)
		_solid(bank,15,8.21,10.51,SLATE)
		# Exposed rock at the outer foot. Inside the cutting, the dressed
		# retaining wall keeps the snow shelf clear of the carriageway.
		for j in 6:
			var x := j*2.41-6.0
			var outcrop := bank+Vector3(x,3.25,side*3.94)
			var turn := Basis(Y,sin(j*2.3)*0.47)
			_art.rock(outcrop,Vector3(4.87,10.08+sin(j+side),4.29),SLATE.lightened(j*0.019),turn)
			_art.rock(outcrop+Y*1.61+Z*side*0.21,Vector3(4.07,8.76,4.24),ICE,turn)
			var buttress := bank+Vector3(x,3.8,-side*5.3)
			_box(buttress,0.54,8.8,0.61,STONE,Basis(X,side*0.069))
			for course in 5:
				_box(buttress+Vector3(0,course*1.48-3.16,-side*0.12),2.36,1.42,0.24,
						STONE.darkened(0.07*((j+course)%3)))
		for i in 7:
			var wave := sin(i*2.79+side*13)
			var q := bank+Vector3((i-3)*2.45,0,side*(1.29+0.91*wave))
			var h := 6.76+wave*2.76+(1.21 if side<0 else -0.81)
			var spin := Basis(Y,2.7*i+side)
			var mass := Vector3(7.48+wave,h,8.89-wave)
			_art.rock(q+Y*7.29,mass,SLATE,spin)
			_art.rock(q+Vector3(0.43,8.72,0.63*side),mass*Vector3(0.96,0.81,0.95),ICE,spin)
			for j in 3:
				var chip := q+Vector3(1.02*sin(j+i),0.42+j*0.31,side*(3.18-j*0.73))
				_art.rock(chip,Vector3(2.85,1.11+wave*0.44,2.57),STONE if j==0 else ICE,spin)
		for edge: float in [-1, 1]:
			var post := p + Vector3(8.64 * edge, 0, 10.42 * side)
			_solid(post, 2.93, 9.37, 4.16, SLATE)
			for i in 7:
				_box(post + Y * (i * 1.31 + 0.66), 3.12, 1.13, 4.24, STONE)
			_box(post + Vector3(0, 3.67, -side * 2.23), 0.67, 0.62, 0.31, GOLD)
	for edge: float in [-1, 1]:
		var crown := p+Vector3(8.64*edge,9.18,0)
		if edge < 0:
			_box(crown,3.29,1.17,23.84,STONE)
			_box(crown+Y*0.74,3.46,0.37,24.1,ICE)
			_box(crown-X*1.69,0.13,0.93,4.86,SLATE)
			for i in 5:
				_box(crown+Vector3(-1.79,0,i-2),0.11,0.48,0.36,GOLD,Basis(X,0.51))
		else:
			# Broken east span opens the view down to the lane.
			for s: float in [-1,1]:
				var stub := crown+Z*(9.62*s)
				_box(stub,3.29,1.17,4.82,STONE)
				_box(stub+Y*0.74,3.46,0.37,4.94,ICE)
				for i in 7:
					var crack := stub+Vector3((i-3)*0.46,0.24*sin(i),-2.43*s)
					_art.rock(crack,Vector3(0.76,1.02,1.01+sin(i)),SLATE,Basis(Y,i))
					_art.beam(crack,crack+Vector3(0.19*sin(i),-0.68+0.56*cos(i),-(1.41+cos(i))*s),0.071,RUST)


func _logpile(p: Vector3, rows := 3) -> void:
	_block(p,8.6,3.49)
	if rows == 1:
		vaults.append(blockers.back())
	var rot := Basis(Z,PI*0.5)
	for row in rows:
		for i in 5-row:
			var salt := p.x*0.79+p.z*0.38+i*1.73+row*0.87
			var q := p+Vector3(sin(salt)*0.36,0.34+row*0.61,(i-2.0+row*0.5)*0.7)
			var length := 7.85+0.64*cos(salt)
			_art.cylinder(q,0.354,length,WOOD.darkened(0.04*i),rot)
			for side: float in [-1,1]:
				_art.cylinder(q+X*(side*length*0.5),0.29,0.054,OAK,rot)
			if row == rows-1 and _snow:
				_box(q+Y*0.32,length-0.22,0.12,0.54,ICE)


func _pier(p: Vector3, east: bool) -> void:
	var rot := Basis(Y, PI * 0.5) if east else Basis.IDENTITY
	piers.append(_rect(p, 31 if east else 7.6, 7.6 if east else 31))
	_box(p, 7.6, 0.14, 31, BEAM, rot)
	for i in 40:
		_box(p + rot.z * (i - 19.5) * 0.77 + Y * 0.079, 7.61, 0.057, 0.73, OAK.darkened(i % 5 * 0.05), rot)
	for s: float in [-1, 1]:
		var side := p + rot.x * (s * 3.71)
		for i in 7:
			var post := side + rot.z * ((i - 3) * 5) + Y * 0.54
			_art.cylinder(post - Y * 1.1, 0.24, 3.54, BEAM)
			_art.cylinder(post + Y * 0.58, 0.27, 0.13, SAND)
			_art.cylinder(post + Y * 0.23, 0.29, 0.13, IRON)
			if i % 2 == 1:
				var wheel := post + rot.x * (s * 0.33)
				_art.cylinder(wheel, 0.65, 0.39, IRON, rot * Basis(Z, PI * 0.5))
				_art.cylinder(wheel, 0.34, 0.42, BEAM, rot * Basis(Z, PI * 0.5))
		_box(side + Y * 0.79, 0.17, 0.16, 30.58, SAND, rot)
		_block(side, 31 if east else 0.21, 0.21 if east else 31)
	_box(p + rot.z * 15.38 + Y * 0.81, 7.6, 0.16, 0.2, SAND, rot)
	_block(p + rot.z * 15.38, 0.25 if east else 7.6, 7.6 if east else 0.25)


func _boat(p: Vector3) -> void:
	_block(p, 8.26, 2.63)
	_box(p + Y * 0.59, 6.51, 1.02, 2.67, BRICK)
	_box(p + Y * 1.12, 6.37, 0.14, 2.59, OAK)
	for side: float in [-1, 1]:
		_art.gable(p + X * (side * 3.9) + Y * 0.61, Vector3(1.06, 1.35, 2.64), BRICK, Basis(Z, -side * PI * 0.5))
		_box(p + X * (side * 1.8) + Y * 1.28, 0.48, 0.23, 2.62, WOOD)
		_box(p + Z * (side * 1.31) + Y * 1.18, 6.64, 0.33, 0.22, BEAM)
		_art.beam(p + Vector3(-1.88, 1.27, side * 0.37), p + Vector3(1.81, 1.28, side * 1.1), 0.11, LINEN)
	_art.cylinder(p + Y * 3.2, 0.092, 4.34, WOOD)
	_art.beam(p + Y * 5.34, p + Vector3(3.17, 1.26, 0), 0.05, SAND)


func _fallen_crane(p: Vector3) -> void:
	_block(p,6.45,4.9)
	_box(p+Y*0.53,6.47,1.08,4.91,STONE)
	var cab := p+Vector3(1.87,3.9,0.46)
	var lean := Basis.from_euler(Vector3(0.17,-0.32,-0.48))
	for side: float in [-1,1]:
		var a := p+Vector3(side*2.86,0.75,-2.04)
		var b := p+Vector3(side*2.86,0.75,2.04)
		_art.beam(a,cab+lean.x*side*1.8,0.58,RUST)
		_art.beam(b,cab+lean.x*side,0.42,IRON)
		_art.beam(a,a+Vector3(0.48,3.6-side*1.44,0.14),0.23,BEAM)
	_box(cab,5.4,2.48,3.17,GOLD.darkened(0.45),lean)
	_box(cab+lean.z*1.61,4.79,1.16,0.17,GLASS,lean)
	_box(cab+lean.y*1.27,5.51,0.24,3.37,ICE,lean)
	# Both rails hit the ground at the former loading line.
	var start := cab+lean.y*1.12
	var end := p+Vector3(14.6,0.28,2.64)
	for side: float in [-1,1]:
		_art.beam(start+Z*side*0.91,end+Z*side*0.69,0.32,GOLD.darkened(0.27))
	for i in 9:
		var sign_z := 1 if i%2 else -1
		_art.beam(start.lerp(end,i/9.0)+Z*sign_z*0.78,
				start.lerp(end,(i+1)/9.0)-Z*sign_z*0.78,0.16,RUST)
	_block(p+Vector3(8.86,0,2.22),11.48,1.57)
	_art.cylinder(end+Y*0.26,0.63,1.73,IRON,Basis(X,PI*0.5))
	_art.beam(start+Y*0.14,p+Vector3(9,0.12,-0.5),0.079,IRON)
	_art.beam(end,p+Vector3(9,0.12,-0.5),0.069,IRON)


func _crane(p: Vector3, swing := 1.0) -> void:
	_block(p, 7.68, 6.44)
	for x: float in [-1, 1]:
		for z: float in [-1, 1]:
			_art.beam(p + Vector3(x * 3.47, 0, z * 2.97), p + Vector3(x * 1.6, 9.67, z * 1.39), 0.65, RUST)
			_art.beam(p + Vector3(x * 3.1, 1.19, z * 2.79), p + Vector3(-x * 1.72, 8.89, z * 1.54), 0.27, GOLD)
	_box(p + Y * 0.54, 7.68, 1.08, 6.44, STONE)
	_art.cylinder(p + Y * 9.51, 3.78, 0.91, IRON)
	_box(p + Y * 10.84, 5.69, 2.03, 4.4, GOLD)
	_box(p + Vector3(0, 11.23, 2.22), 4.78, 0.91, 0.21, GLASS)
	var tip := p + Vector3(8 * swing, 18.71, 14.13)
	var base := p + Vector3(-2.77 * swing, 10.61, -4.89)
	var spine := p + Y * 19.61
	_art.beam(base, spine, 0.39, IRON)
	_art.beam(base, p + Y * 11.32, 1.47, SLATE)
	_art.beam(p + Y * 11.66, spine, 0.48, GOLD)
	_art.beam(spine, tip, 0.14, IRON)
	_box(base, 4.32, 2.35, 3.77, SLATE)
	for s: float in [-1, 1]:
		_art.beam(base + X * s, tip + X * s, 0.42, GOLD)
		_art.beam(base + X * s, spine, 0.22, IRON)
		_art.beam(p + Vector3(s * 2.77, 11.68, 0), spine, 0.29, GOLD)
		_art.beam(base + Y * 1.44, tip + X * s, 0.16, RUST)
		_box(p + Vector3(2.87 * s, 11.22, 0.28), 0.12, 0.84, 2.58, GLASS)
	for i in 10:
		_art.beam(base.lerp(tip, i * 0.1) + X * (1 if i % 2 else -1),
				base.lerp(tip, (i + 1) * 0.1) + X * (-1 if i % 2 else 1), 0.31, RUST)
	var load_center := tip - Y * (11.34 if swing > 0 else 12.73)
	_art.cylinder(tip, 0.44, 1.73, IRON, Basis(Z, PI * 0.5))
	_art.beam(tip, load_center + Y * 2.31, 0.12, IRON)
	_box(load_center, 2.14, 1.43, 1.84, WOOD)
	for side: float in [-1, 1]:
		_art.beam(load_center + Y * 2.31, load_center + X * side + Y * 0.68, 0.12, IRON)
		_box(load_center + X * (side * 0.75), 0.19, 1.49, 1.87, OAK)


func _hill(p: Vector3) -> void:
	# A shell-battered survey point above the river. Keep the two approach
	# lanes to the bunker and the surrounding zigzag earthworks open.
	_yard(p-Z*3,32,19)
	_hall(p - Z * 4, 13, 10, "bunker")
	# Fade the observation net with this roof when the scout walks in.
	_art = _moving
	_net(p+Vector3(-2.12,4.67,-3.25),Vector2(8.14,6.56),1942)
	_finish(roofs.back().node)
	_breach(p + Vector3(13, 0, -6), true)
	_wreck(p + Vector3(-12, 0, -9),true)
	# The west parapet has caved in against the supply crates.
	_bags(p+Vector3(8,0,2),9,true)
	_bags(p+Vector3(11,0,6.4),7)
	_crate(p+Vector3(11,0,4),ARMY,false)
	_bags(p+Vector3(-8,0,0.4),5,true)
	_bags(p+Vector3(-12.4,0,5.2),4)
	_crate(p+Vector3(-11,0,2.6),ARMY,true)
	var breach := p+Vector3(-8.4,0,4.3)
	_block(breach,2.84,1.56)
	vaults.append(blockers.back())
	for i in 12:
		_art.sandbag(breach+Vector3(1.14*sin(i*2.3),0.14+0.18*(i%3),0.61*cos(i*1.2)),
				Vector3(1.02,0.35,0.66),SAND.darkened(0.07*(i%4)),Basis(Y,0.45*i))
	_art.beam(breach+Vector3(-1.6,1,-0.53),breach+Vector3(1.74,0.06,0.46),0.29,BEAM)
	var mast := p+Vector3(9,0,-10)
	_block(mast,1.7,1.7)
	for corner: Vector3 in [p+Vector3(6.4,3.87,-8.5),p+Vector3(-6.4,3.87,-8.5)]:
		var joint := corner.lerp(mast+Y*9.21,0.52)-Y*1.2
		_art.beam(mast+Y*9.21,joint,0.069,IRON)
		_art.beam(joint,corner,0.069,IRON)
	for i in 4:
		var base := Vector3(0.78 if i%2 else -0.78,0,0.78 if i<2 else -0.78)
		_art.beam(mast+base,mast+Y*10+base*0.27,0.15,RUST)
		for row in 5:
			var cross := Vector3(-base.x,0,base.z)
			_art.beam(mast+base*(1-row*0.146)+Y*row*2,mast+cross*(0.854-row*0.146)+Y*(row+1)*2,0.1,IRON)
	_box(mast+Y*9.88,1.84,0.33,1.84,SLATE)
	_art.cylinder(mast+Y*11.5,0.094,3.6,IRON)
	_box(mast+Y*11,3.3,0.14,0.13,LINEN)
	_box(mast+Y*12,2.3,0.14,0.13,LINEN)
	_art.rock(mast+Y*13.37,Vector3.ONE*0.42,RED)


func _silo(p: Vector3) -> void:
	_platform(p, 28, 13.4, 28.8)
	_box(p + Y * 14.29, 27.48, 28.58, 9.13, STONE)
	for i in 5:
		for s: float in [-1, 1]:
			var q := p + Vector3((i - 2) * 5.47, 0, 3.68 * s)
			var shell := LINEN.lerp(STONE, 0.36 + 0.14 * (i % 3))
			_art.cylinder(q + Y * 13.32, 3.04, 26.64, shell)
			for h in [2.19, 23.65, 26.23]:
				_art.cylinder(q + Y * h, 3.1, 0.65, BRICK)
			if i == 0 or i == 3:
				var scar := q + Vector3(0, 7.13 + i * 2.94, s * 2.91)
				for j in 7:
					var dx := j * 0.24 - 0.72
					var streak := 0.61 + absf(cos(dx * 2.06)) * (3.1 + sin(i + j))
					_box(scar + Vector3(dx, streak * 0.5, 0), 0.25, streak, 0.051, shell.darkened(0.48 - absf(dx) * 0.45))
					_box(scar + Vector3(dx, sin(j) * 0.24, s * 0.03), 0.25, 1.4 - absf(dx), 0.052, IRON)
					var crack := scar + Vector3(dx, -0.5 - j * 0.26, s * 0.06)
					_box(crack, 0.084, 0.53, 0.046, BEAM, Basis(Z, 0.64 + 0.35 * sin(j)))
	for s: float in [-1, 1]:
		_box(p + Vector3(0, 27.63, 6.12 * s), 27.6, 1.94, 1.08, STONE)
		for i in 10:
			_box(p + Vector3((i - 4.5) * 2.7, 27.4, 6.68 * s), 1.91, 0.85, 0.17, GLASS)
	_box(p + Y * 28.55, 28.4, 0.5, 13.78, SLATE)
	_roof_seams(p + Y * 28.8, 28, 13.4)
	for i in 5:
		for z: float in [-1, 1]:
			var lid := p + Vector3((i - 2) * 5.32, 28.806, z * 3.12)
			_art.cylinder(lid, 1.47, 0.036, IRON)
			_art.cylinder(lid + Y * 0.025, 1.31, 0.022, STONE)
			for side: float in [-1, 1]:
				_box(lid + Vector3(0, 0.046, side * 0.45), 2.18, 0.024, 0.13, SLATE)
	_railing(p + Y * 28.8, 27.87, 13.27)
	_stack(p + Vector3(-18, 0, -6), 19)
	_smoke(_site, p + Vector3(-18, 20, -6), true)
	_art.beam(p + Vector3(-18, 16, -6), p + Vector3(-13, 24, -5), 1.44, IRON)


func _fountain(p: Vector3) -> void:
	# Worn radial brick inlay and four clipped garden corners. Leave the
	# crossing axes open to the station shelters and the north approach.
	for i in 32:
		var rot := Basis(Y, i * TAU / 32)
		_box(p + rot.z * 10.4 + Y * 0.015, 2.06, 0.025, 0.49, BRICK, rot)
		if i % 4 == 0:
			_box(p + rot.z * 8.83 + Y * 0.019, 0.36, 0.031, 2.66, SAND.darkened(0.26), rot)
		if i % 8 == 0:
			for side: float in [-1,1]:
				_box(p + rot.z * 14.9 + rot.x * side * 2.8 + Y * 0.02, 0.35, 0.038, 8.5, BRICK, rot)
	for side: float in [-1,1]:
		for x: float in [-1,1]:
			var bed := p + Vector3(x * 10, 0, side * 17)
			_solid(bed, 9, 0.52, 2, SLATE)
			_box(bed + Y * 0.53, 8.51, 0.08, 1.58, BEAM)
			for i in 9:
				var bush := bed + Vector3(i - 4, 0.79, sin(i) * 0.13)
				_art.rock(bush, Vector3(1.34, 0.8 + 0.24 * sin(i * x), 1.24), ARMY.darkened(i * 0.043))
			var tree := bed + X * (x * 2.8)
			_art.cylinder(tree + Y * 2.07, 0.21, 3.53, BEAM)
			for i in 5:
				var branch := X.rotated(Y, i * 2.42) * 1.3 + Y * (3.72 + i * 0.4)
				_art.beam(tree + Y * 2.9, tree + branch, 0.155, BEAM)
				if x != side or i < 2:
					_art.rock(tree + branch, Vector3(2.41, 1.49, 2.19), OAK.lerp(RUST, i * 0.25))
	_round_block(p,5.6)
	_art.cylinder(p + Y * 0.16, 7.36, 0.26, SLATE.darkened(0.26))
	_art.cylinder(p + Y * 0.52, 5.66, 0.96, STONE.darkened(0.18))
	_art.cylinder(p + Y * 0.99, 5.13, 0.13, COPPER.darkened(0.31))
	_art.cylinder(p + Y * 2.49, 1.18, 3.59, SAND)
	for i in 10:
		var rot := Basis(Y, TAU * i / 10.0)
		var edge := p + rot.z * 5.47
		if i != 2 and i != 8:
			_box(edge + Y * 1.06, 3.49, 0.24, 0.69, STONE, rot)
		else:
			_art.rock(edge + rot.z * 0.58 + Y * 0.31, Vector3(1.92, 0.81, 1.14), STONE, rot)
		if i % 2 == 0:
			_art.rock(p + rot.z * 3.89 + Y * 1.91, Vector3(1.56, 2.41, 1.52), COPPER)
	_art.cone(p + Y * 4.8, 2.88, 1.46, COPPER, Basis(X, PI))
	_art.cylinder(p + Y * 5.56, 2.82, 0.16, SAND)
	_art.cylinder(p + Y * 5.66, 2.58, 0.11, COPPER.darkened(0.24))
	_art.cylinder(p + Y * 6.78, 0.43, 2.18, COPPER)
	for i in 5:
		var rot := Basis(Y, i * TAU / 5)
		_art.cone(p + rot.z * 0.91 + Y * 7.27, 0.72, 1.87, GOLD, rot * Basis(X, PI / 2))


func _poi(p: Vector3, kind: String) -> void:
	match kind:
		"scout_wreck", "bomber_wreck":
			_crash(p, kind == "bomber_wreck")
		"manor":
			_civic(p - Z * 4)
			_cottage(p + Vector3(-11, 0, 6), STONE, SLATE)
			_fence(p + Vector3(9, 0, 10), 10)
		"ambush_trench":
			_crate(p + Vector3(-8, 0, 4), ARMY, true)
			_truck(p + Vector3(4, 0, 4))
			_drums(p + Vector3(-3, 0, 6))
		"shipwreck":
			_shipwreck(p + X * 4)
			_crate(p + Vector3(1,0,-6),ARMY)
			return
		"ski_lodge":
			_cottage(p - Z * 4, WOOD, SLATE, 13, 8)
			_logpile(p + Vector3(5, 0, 6))
			for i in 4:
				_box(p + Vector3(-5 + i * 0.44, 1.36, 0.82), 0.29, 2.76, 0.12,
						RED if i < 2 else GOLD, Basis(X, -0.24))
		"avalanche":
			# Exposed slate faces and a tapering snow cap. Preserve the path
			# behind the van and the gaps at either end of the slide.
			for i in 9:
				var q := p + Vector3(i * 3 - 12, 0, cos(i * 0.59) * 3.77 - 2)
				var h: float = [3.1, 5.3, 9.2, 13.2, 8.4, 4.6, 7.9, 6.2, 2.7][i]
				var tilt := Basis.from_euler(Vector3(0.24*sin(i*3.7), i*1.51, -0.33*cos(i)))
				var size := Vector3(6.8+sin(i*4.3),h,7.92)
				_art.rock(q+Y*0.21, size, SLATE.lerp(IRON,0.25+0.19*cos(i)),tilt)
				# Snow collects behind a jagged crest. Broken scree runs out
				# to the edge of the footprint, clear of the rescue path.
				var cap := q + Vector3(0, h*0.36, -0.76)
				_art.rock(cap, size*Vector3(1.09,0.48,0.93), ICE, tilt)
				for j in 4:
					var t := i*1.1 + j*3.74
					var toe := q+Vector3(cos(t)*2.46,0.33,2.67+0.48*sin(t))
					var scale_m := 1.23+0.66*sin(t*2.81)
					var slab := Vector3(1.55,1.19,1.06)*scale_m
					_art.rock(toe,slab,SLATE if j==0 else ICE.darkened(0.06*j),Basis(Y,t))
				_block(q, 5.78, 6.61)
			_truck(p + Vector3(-1, 0, 6.17))
			_barrier(p + Vector3(3, 0, 11))
		"mine":
			_art.rock(p - Z * 4, Vector3(28.4, 21.6, 16.1), SLATE)
			_art.rock(p + Vector3(1.3, 5.89, -4), Vector3(25, 12, 14), ICE)
			_block(p - Z * 4, 22.61, 12.49)
			_solid(p + Z * 2.82, 6.29, 5.21, 2.56, IRON)
			for s: float in [-1, 1]:
				_box(p + Vector3(s * 3.34, 2.61, 4.01), 0.66, 5.26, 0.79, BEAM)
				_box(p + Vector3(s * 0.89, 0.14, 9.5), 0.14, 0.2, 11, IRON)
			_box(p + Vector3(0, 5.44, 4.07), 8.13, 0.84, 0.92, WOOD)
			_solid(p + Z * 8, 2.45, 1.84, 3.11, RUST)
		"sewer":
			_tent(p + Vector3(-7, 0, -5), ARMY)
			_art.cylinder(p + Y * 0.29, 3.19, 0.58, STONE)
			_art.cylinder(p + Y * 0.58, 2.66, 0.11, IRON)
			_round_block(p,2.91)
			for i in 8:
				_box(p + Vector3((i - 3.5) * 0.56, 0.69, 0), 0.21, 0.15, 4.12, SLATE)
			_bags(p + Vector3(5, 0, -3), 7, true)
			_drums(p + Vector3(7, 0, 5))

		"bell_tower":
			_highrise(p - Z * 3, 7.14, 18.91, 6.61)
			_clock(p + Vector3(-2, 16.28, 0.41))
			_ruin(p + Vector3(-8, 0, 4))
			_smoke(_site, p + Vector3(-10, 1.82, 3), true)
		_:
			push_error("Unknown campaign point of interest %s" % kind)
	_crate(p + Vector3(-7, 0, 10), ARMY)


func _crash(p: Vector3, bomber: bool) -> void:
	var scale_m := 1.25 if bomber else 0.81
	var rot := Basis(Z, PI * 0.5 - 0.11)
	var body := p + Y * (1.16 * scale_m)
	_block(p, 14.16 * scale_m, 2.96 * scale_m)
	_block(p + X * 1.33, 4.22 * scale_m, 16.54 * scale_m)
	_art.cylinder(body, 1.31 * scale_m, 14 * scale_m, ARMY, rot)
	_art.cylinder(body + rot.y * (7.1 * scale_m), 1.27 * scale_m, 0.45 * scale_m, IRON, rot)
	_art.rock(body + Vector3(-1.62, 1.09, 0) * scale_m, Vector3(4.27, 2.23, 2.04) * scale_m, GLASS)
	_box(body + Vector3(5.93, 0, 0) * scale_m, 2.61 * scale_m, 0.34, 7.52 * scale_m, ARMY)
	_box(body + Vector3(5.93, 1.29, 0) * scale_m, 2.57 * scale_m, 3.23 * scale_m, 0.33, RUST, Basis(Z, -0.38))
	for s: float in [-1, 1]:
		var wing := body + Vector3(1.18, 0, s * 4.71) * scale_m
		var tilt := Basis(X, -0.13 if s > 0 else -0.04) * Basis(Y, s * 0.23)
		_box(wing, 3.49 * scale_m, 0.42, 9.38 * scale_m, ARMY, tilt)
		_box(wing + tilt.z * (s * 3.44 * scale_m), 3.51 * scale_m, 0.46, 0.74, LINEN, tilt)
		if bomber:
			for i in 2:
				var engine := wing + Vector3(-1.33, 0.12, s * (i - 0.5) * 3.66)
				_art.cylinder(engine, 0.82, 3.43, SLATE, Basis(Z, PI * 0.5))
				_box(engine - X * 1.77, 0.13, 0.17, 3.1, IRON, Basis(X, i * 1.42 + 0.27))


# The bridge enters on the east. A radio watch occupies the rock crown.
# Leave two clear beaches west and south of the ladder and a lane to the bridge.
func _island_watch(p: Vector3,ground) -> Vector3:
	var tower := p + Vector3(0,0,-3.22)
	var top := tower + Y*9.2
	_platform(tower,5.0,4.2,9.2)
	_box(top-Y*0.24,5.42,0.46,4.6,BEAM)
	for i in 17:
		_box(top+X*(i-8)*0.306-Y*0.04,0.29,0.08,4.26,OAK.darkened(0.06*(i%3)))
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var pier := tower+Vector3(2.28*s,0.0,1.88*t)
			_art.beam(pier,pier+Y*9.0,0.34,BEAM)
			_box(pier+Y*0.42,0.65,1.18,0.65,STONE)
			for j in 3:
				var start := pier+Y*(0.39+2.84*j)
				_art.beam(start,start+Vector3(-4.56*s,2.83,0),0.17,WOOD)
				_art.beam(start,start+Vector3(0,2.83,-3.76*t),0.16,WOOD)
				_box(start+X*(-2.28*s),4.9,0.18,0.25,IRON)
		for i in 9:
			_box(tower+Vector3(s*2.17,0.19+i*0.24,0),0.32,0.21,3.82,WOOD)
	_box(tower+Y*1.06,4.28,2.12,3.78,BRICK.darkened(0.22))
	_box(tower+Y*2.16,4.66,0.12,3.98,ICE)
	_railing(top,4.91,4.11,WOOD)
	# Semaphore, shielded lamp and signal wire run from the parapet to the radio shack.
	var aerial := top+Vector3(-2.36,0,-1.9)
	_art.cylinder(aerial+Y*2.36,0.097,5.1,IRON)
	_box(aerial+Y*3.64,2.66,0.14,0.14,BEAM)
	for i in 4:
		_box(aerial+Vector3(0,2.7+i*0.55,0),0.25,0.49,0.24,RED if i%2 else ICE)
	var lamp := top + Vector3(2.24,1.36,-1.83)
	_art.cylinder(lamp,0.46,0.84,SLATE,Basis(X,PI/2))
	_art.cylinder(lamp+Z*0.44,0.34,0.04,LINEN,Basis(X,PI/2))
	_yard(p-Z*1.55,17,12)
	_cottage(p+Vector3(-7.6,0,-4.8),BRICK,SLATE,5.4,4.2)
	_art.beam(aerial+Y*3.71,p+Vector3(-7.6,4.11,-4.8),0.045,IRON)
	_crate(p+Vector3(-5.7,0,1.4),ARMY)
	_crate(p+Vector3(-6.9,0,1.6),WOOD)
	_drums(p+Vector3(6.1,0,-6.0))
	_bags(p+Vector3(8.6,0,4.1),5,true)
	# A dismantled sled braces the low wall watching the bridge.
	for s: float in [-1,1]:
		var runner := p+Vector3(8.87,0.48+0.29*s,4.21)
		_box(runner,0.12,0.15,3.36,BEAM)
		_art.beam(runner-Z*1.68,runner+Vector3(0.38,0,-2.13),0.13,WOOD)
	for i in 5:
		_box(p+Vector3(8.97,0.46,3.14+i*0.54),0.14,0.81,0.32,WOOD if i%2 else BRICK)
	_bags(p+Vector3(6.68,0,6.4),4)
	_bags(p+Vector3(-4.5,0,7.0),5)
	# Wind-blown pines and wet shale break the view over the rear landing.
	for offset: Vector3 in [Vector3(-13,0,-7),Vector3(-11,0,6),Vector3(13,0,-4),Vector3(5,0,-12),Vector3(9,0,-10)]:
		var q := p+offset
		q.y = ground.height_at(_xz(q))-_site.position.y
		var h := 4.7+sin(offset.x)*2.1
		_block(q,0.44,0.44)
		_art.cylinder(q+Y*h*0.31,0.22,h*0.76,BEAM)
		for i in 4:
			var crown := q+Y*(h*(0.49+i*0.14))
			var spin := Basis(Y,offset.x*0.36)
			var r := (0.254-i*0.046)*h
			_art.fir(crown,r,h*0.4,Color("375852"),spin)
			_art.fir(crown+Y*h*0.039,r*0.91,h*0.35,Color("ccdae1").darkened(0.043*(3-i)),spin)
		for i in 5:
			var stone := q+Vector3(sin(i*2.7),0,cos(i*1.76))*1.62
			stone.y = ground.height_at(_xz(stone))-_site.position.y
			_art.rock(stone,Vector3(1.44,0.68,1.1),SLATE,Basis(Y,i*1.9))
	var boat := p+Vector3(-12,0,-16)
	boat.y = 0.031-_site.position.y
	_boat(boat)
	_south_landing(ground)
	return p + Vector3(3.35,0,-4.7)


# A beached rowing boat beside the swim entry. Keep the shore immediately
# north of the trail clear, including the two exposed ends of the hull.
func _south_landing(ground) -> void:
	var lake: Rect2 = ground.lake_bounds
	var beach := lake.get_center()+Vector2(6.8,lake.size.y*0.5)
	while beach.y > lake.get_center().y and ground._shore(beach,lake)>0.2:
		beach.y -= 0.25
	var boat := Vector3(beach.x,0.077-_site.position.y,beach.y)
	_block(boat,3.7,1.53)
	_block(boat+2.26*X,0.82,0.69)
	var roll := Basis(X,-0.18)
	_box(boat,3.8,0.29,1.52,BEAM,roll)
	_box(boat+roll.y*0.18,3.62,0.08,1.37,OAK,roll)
	_box(boat-X*1.91+roll.y*0.22,0.15,0.68,1.74,WOOD,roll)
	for i in 3:
		var side := roll.z*(0.74+i*0.06)
		var keel := boat+roll.y*(0.02+i*0.228)
		for s: float in [-1,1]:
			_box(keel+side*s,3.76,0.235,0.1,WOOD if i<2 else COPPER,roll)
			_art.beam(keel+side*s+X*1.84,keel+X*2.84+Y*0.12,0.23,WOOD if i<2 else COPPER)
		_box(boat+X*(i*1.35-1.28)+roll.y*0.39,0.36,0.12,1.53,ICE if i==0 else WOOD,roll)
	_art.beam(boat+Vector3(-1.72,0.52,-0.44),boat+Vector3(1.56,0.68,0.32),0.09,LINEN)
	var post := boat+Vector3(-2.65,0.0,1.73)
	post.y = ground.height_at(_xz(post))-_site.position.y
	_block(post,0.22,0.22)
	_art.cylinder(post+Y*1.1,0.12,2.44,WOOD)
	_art.beam(post+Y*0.72,boat-X*1.86+Y*0.51,0.055,LINEN)
	var ring := post+Vector3(0,1.45,0.19)
	for i in 16:
		var a := ring+X.rotated(Z,i*TAU/16.0)*0.49
		var b := ring+X.rotated(Z,(i+1)*TAU/16.0)*0.49
		_art.beam(a,b,0.16,ICE if i%4==0 else RED)


func _shipwreck(p: Vector3) -> void:
	var tilt := Basis(X, 0.34) * Basis(Z, -0.13)
	_block(p - X * 1.48, 24.5, 6.64)
	var hull := p + Y * 1.3
	_box(hull, 21.4, 4.2, 6, SLATE, tilt)
	_art.gable(hull - tilt.x * 12.38, Vector3(4.2, 3.38, 6.0), SLATE, tilt * Basis(Z, PI * 0.5))
	_art.gable(hull - tilt.x * 12.38 + tilt.y * 2.14, Vector3(0.27, 3.38, 6.0), ICE, tilt * Basis(Z, PI * 0.5))
	_box(hull + tilt.y * 1.34, 21.52, 0.49, 6.13, RUST, tilt)
	_box(hull + tilt.y * 2.14, 21.57, 0.28, 6.33, ICE, tilt)
	var cabin := hull + tilt * Vector3(4, 3.71, 0)
	_box(cabin, 6, 3.03, 4.91, SAND, tilt)
	_box(cabin + tilt.y * 0.44, 6.07, 0.89, 5.04, GLASS, tilt)
	_box(cabin + tilt.y * 1.64, 6.6, 0.24, 5.46, ICE, tilt)
	for i in 5:
		_box(cabin + tilt * Vector3((i - 2) * 1.37, 0.44, 0), 0.13, 1.1, 5.09, LINEN, tilt)
		_box(hull + tilt * Vector3(i * 4.31 - 8.49, 0.63, 0), 0.49, 0.49, 6.16, IRON, tilt)
	_art.cylinder(hull + tilt * Vector3(-1.14, 4.38, 0), 1.16, 4.6, BRICK, tilt)
	_art.cylinder(hull + tilt * Vector3(-1.14, 6.67, 0), 1.22, 0.69, IRON, tilt)
	var mast := hull + tilt * Vector3(-7, 12, 0)
	_art.beam(mast, hull + tilt * Vector3(-7, 2, 0), 0.22, BEAM)
	_art.beam(mast, cabin + tilt.y * 1.75, 0.09, IRON)
	for i in 8:
		var q := p + Vector3(i * 3 - 10, -0.41, sin(i * 2.12) * 1.4 + 4.29)
		_art.rock(q, Vector3(2.4 + cos(i), 1.68 + sin(i), 2.8), ICE if i % 3 else SLATE)


func _facility(p: Vector3, record: Dictionary) -> Vector3:
	_yard(p, 21, 19)
	var variant: String = record.variant
	var flag := p + Vector3(-8.41, 0, 3.89)
	if variant in ["coastal","howitzer","flak"]:
		flag = p + Vector3(7.53,0,4.84)
	if variant == "rooftop" or variant == "cliff":
		var h := 12.1 if variant == "rooftop" else 7.1
		_highrise(p + Z * 1.9, 14, h, 13.2, STONE if _snow else BRICK)
		if variant == "rooftop":
			_breach(p+Vector3(-9.25,0,-0.6),true)
			_bags(p+Vector3(9.15,0,2.7),9,true)
			_drums(p+Vector3(-9.1,0,6.9))
		# The gun mount stays solid after demolition. The rest of the roof is accessible.
		platforms.back().plinth = _rect(p,9.38,6.58)
		p += Y * h
		flag = p + Vector3(4.96, 0, 1.89)
		if variant == "cliff":
			for s: float in [-1, 1]:
				var q := p + Vector3(s * 7, -h + 1.4, -1)
				_art.rock(q, Vector3(9.15, 8.9, 12.31), SLATE)
				_art.rock(q + Y * 2.71, Vector3(7.83, 4.84, 10.71), ICE)
				_block(q, 7.5, 9.64)
	else:
		_bags(p + Vector3(0, 0, -5.41), 10)
		_bags(p + Vector3(6.61, 0, 1), 9, true)
		_crate(p + Vector3(4.64, 0, 5.04), ARMY)
		_bags(p + Vector3(-7.6,0,-1.43),6,true)
		if variant in ["howitzer","flak","coastal"]:
			_gun_stores(p+Vector3(-4.6,0,6.5))
		if variant == "workshop":
			_solid(p - Z * 8.46, 16.22, 5.34, 4.49, BRICK)
			_pitch(p + Vector3(0, 5.34, -8.46), 16.22, 1.69, 4.49, SLATE, BRICK)
			for x in [-5, 0, 5]:
				_box(p + Vector3(x, 2.24, -6.16), 4.31, 4.48, 0.14, IRON)
				_window(p + Vector3(x, 3.34, -6.04), 3.86, 0.97)
	_target(p,record.id,variant,record.get("arc_deg",0.0))
	return flag


func _gun_stores(p: Vector3) -> void:
	_block(p,5.8,2.4)
	for s: float in [-1,1]:
		for x in [-2.6,2.6]:
			_art.cylinder(p+Vector3(x,1.29,s),0.09,2.62,BEAM)
		_box(p+Vector3(0,2.76,0.72*s),6.13,0.12,1.62,ARMY.darkened(0.2),Basis(X,s*0.27))
		for i in 10:
			var color := SLATE if i%3 == 0 else ARMY
			_box(p+Vector3(0.61*i-2.75,2.53,s*1.46),0.6,0.25+absf(sin(i))*0.28,0.12,color)
	for i in 3:
		_box(p+Vector3(i*1.52-1.55,0.48,0),1.44,0.95,1.61,BEAM)
		for j in 4:
			var shell := p + Vector3(i*1.52-2.05+j*0.33,1.08,0)
			_art.cylinder(shell,0.14,1.28,GOLD,Basis(X,PI*0.5))
			_art.cone(shell+Z*0.76,0.14,0.29,IRON,Basis(X,PI*0.5))


func _target(p: Vector3, id: String, variant: String, arc := 0.0) -> void:
	if p.y == 0:
		_block(p, 9.38, 6.58)
		_foundation(p, 9.38, 6.58)
	_box(p + Y * 0.21, 9.38, 0.42, 6.58, STONE.darkened(0.31))
	for s: float in [-1, 1]:
		for i in 5:
			_box(p + Vector3(s * 3.9, 0.44, i - 2), 0.83, 0.083, 0.47, GOLD, Basis(Y, -0.27))
	var active := _part("Active")
	var q := p + Y * 0.42
	match variant:
		"radar", "mast", "truck":
			_jammer(q, variant)
		"flak", "cliff", "rooftop", "howitzer", "coastal":
			_gun(active,q,variant,arc)
		"rockets":
			_truck(q, ARMY)
			# The truck stays parked. Traverse just the launcher on its bed.
			var pivot := q+Vector3(-1,4.12,0)
			var tilt := Basis(Z,-1.22)
			var turret := _battery(active,q,pivot,variant,arc,tilt.y,pivot+tilt.y*2.97-Z*1.36)
			var tubes := Batch.new()
			for i in 8:
				var launch := Z*(i*0.39-1.36)
				tubes.cylinder(launch,0.18,5.94,IRON,tilt)
				tubes.cylinder(launch+tilt.y*2.77,0.21,0.44,RED,tilt)
			tubes.box(Vector3(0.27,-0.76,0),Vector3(1.26,1.3,2.7),ARMY)
			tubes.flush(turret)
		"fuel", "workshop":
			for side: float in [-1, 1]:
				var tank := q + X * (2.17 * side)
				_art.cylinder(tank + Y * 2.24, 1.89, 4.48, RUST)
				_art.cone(tank + Y * 4.76, 1.94, 0.59, SLATE)
				_art.cylinder(tank + Y * 2.84, 1.94, 0.84, LINEN)
				_art.cylinder(tank + Y * 5.04, 0.46, 0.51, IRON)
				_art.beam(tank + Z * 2.25, tank + Vector3(0, 3.83, 2.25), 0.29, IRON)
				_art.beam(tank + Vector3(0, 3.83, 2.25), tank + Y * 3.83, 0.29, IRON)
			_box(q + Vector3(0, 0.21, 2.24), 4.57, 0.31, 0.31, IRON)
		_:
			push_error("Unknown campaign target variant %s" % variant)
	_finish(active)
	var wreck := _part("Wreck")
	var tanks := variant in ["fuel","workshop"]
	if tanks:
		for s: float in [-1,1]:
			_art.cylinder(q+Vector3(s*2.1,0.96,0),1.77,2.1,IRON,Basis(Z,s*0.48))
			_art.cylinder(q+Vector3(s*2.1,1.18,0),1.81,0.31,RUST,Basis(Z,s*0.48))
	elif variant in ["radar","mast","truck"]:
		for s: float in [-1,1]:
			_art.beam(q+Vector3(-4.5,0.5,s*1.53),q+Vector3(4.3,2.07,s*0.33),0.31,RUST)
		for i in 6:
			_art.beam(q+Vector3(i-2,1.1+i*0.17,1.0),q+Vector3(i-1,1.34+i*0.17,-1.0),0.13,IRON)
	else:
		var count := 5 if variant == "rockets" else 2
		for i in count:
			_art.cylinder(q+Vector3(-1.35,1.6,i*0.55-0.73),0.21,6.05,IRON,Basis(Y,-0.31)*Basis(Z,1.23+i*0.19))
	for i in 18:
		var at := q + Vector3(sin(i * 1.13) * 2.74, 0.32, cos(i * 0.58) * 1.63)
		_art.rock(at, Vector3(2.6, 1.57 + sin(i * 2.34), 2.34), IRON.darkened(0.12 * (i % 5)))
		if i % 3 == 0:
			_box(at + Y * 0.51, 0.36, 2.54, 0.52, RUST, Basis(Z, sin(i) * 1.12))
			_art.rock(at + Y * 0.78, Vector3(1.21, 1.61, 1.19), RED if i % 2 else GOLD)
	_finish(wreck)
	wreck.hide()
	_targets[id] = {"active": active, "wreck": wreck, "tanks": tanks, "smoke": _smoke(wreck, q + Y * 1.08)}


func _jammer(p: Vector3, variant: String) -> void:
	var h := 13.86 if variant == "truck" else 20.92
	for j in 4:
		var rot := Basis(Y, j * PI * 0.5)
		var corner := rot * Vector3(1, 0, 1)
		_art.beam(p + corner * 2.51, p + Y * h + corner * 0.49, 0.27, IRON)
		for row in 6:
			var low := row / 6.0
			var high := (row + 1) / 6.0
			var a := p + corner * lerpf(2.51, 0.49, low) + Y * h * low
			var b := p + rot * Vector3(-1, 0, 1) * lerpf(2.51, 0.49, high) + Y * h * high
			_art.beam(a, b, 0.16, LINEN if row % 2 else RED)
			_art.beam(b, b + rot.x * 2 * lerpf(2.51, 0.49, high), 0.18, IRON)
	if variant == "truck":
		_truck(p, SLATE)
	else:
		_box(p + Y * 1.26, 3.4, 2.53, 3.14, ARMY)
	var head := p + Y * h
	_art.cylinder(head, 1.62, 0.42, SLATE)
	_art.cylinder(head + Y * 2, 0.18, 4.11, RUST)
	_art.rock(head + Y * 4.16, Vector3.ONE * 0.64, RED)
	if variant == "radar":
		var rot := Basis(X, -0.48)
		_box(head + Y * 2.13, 9.65, 4.33, 0.31, SLATE, rot)
		for i in 9:
			_box(head + Y * 2.13 + X * (i - 4), 0.15, 4.66, 0.43, LINEN, rot)
		for i in 5:
			_box(head + Y * 2.13 + rot.y * (i - 2), 9.91, 0.14, 0.46, LINEN, rot)
	else:
		for i in 3:
			_box(head + Y * (0.78 + i * 1.27), 6.21 - i * 1.51, 0.24, 0.31, LINEN)


func _battery(active: Node3D, base: Vector3, pivot: Vector3, variant: String, arc: float,
		axis: Vector3, muzzle: Vector3) -> Node3D:
	# Artillery uses a shared field-gun interface. Keep the launcher variant
	# explicit so a future firing model can distinguish it from a single tube.
	var kind := "aa_flak"
	if variant in ["howitzer","rockets"]:
		kind = "howitzer"
	elif variant == "coastal":
		kind = "coastal_gun"
	var seat := base-Y*0.42+Z*4.35
	var gun := Mount.create(active,emplacements,kind,_site.name,pivot,_xz(axis),
			arc,seat,muzzle,_site.position)
	var item: Dictionary = emplacements.back()
	item.variant = variant
	if variant in ["cliff","rooftop"]:
		item.deck = platforms.back()
	return gun


func _gun(active: Node3D, base_pos: Vector3, variant: String, arc: float) -> void:
	var p := base_pos
	var aa := variant in ["flak", "cliff", "rooftop"]
	var large := variant == "coastal"
	_art.cylinder(p + Y * 0.42, 3.06, 0.84, IRON)
	_art.cylinder(p + Y * 1.1, 2.46, 0.61, ARMY)
	var pivot := p + Y * 2.74
	var angle := 0.54 if aa else 1.28
	var rot := Basis(Y, 0.42) * Basis(Z, angle)
	var length := 7.2 if aa else (10.36 if large else 7.88)
	var tip := pivot+rot.y*(length+0.045)-rot.z*(0.845 if aa or large else 0.0)
	var gun := _battery(active,p,pivot,variant,arc,rot.y,tip)
	_art = Batch.new()
	p -= pivot
	pivot = Vector3.ZERO
	_box(p + Y * 2.22, 3.67, 1.93, 3.21, ARMY)
	for s: float in [-1,1]:
		_box(p+Vector3(-0.15,2.47,s*1.74),3.92,1.95,0.26,ARMY.darkened(0.13),Basis(X,s*-0.19))
		_art.cylinder(p+Vector3(0.66,2.62,s*1.94),0.54,0.21,IRON,Basis(X,PI*0.5))
		_art.cylinder(p+Vector3(0.66,2.62,s*2.06),0.33,0.11,SLATE,Basis(X,PI*0.5))
		for i in 4:
			_box(p+Vector3(i*0.3-1.61,2.55,s*1.9),0.13,0.86,0.18,SLATE)
	_art.cylinder(p+Vector3(0.82,3.33,0),0.72,0.22,IRON)
	_art.cylinder(p+Vector3(0.82,3.49,0),0.58,0.11,ARMY)
	var radius := 0.18 if aa else 0.36
	for i: int in (2 if aa or large else 1):
		var base: Vector3 = pivot + rot.z * ((i - 0.5) * 1.69 if aa or large else 0.0)
		_art.cylinder(base + rot.y * (length * 0.5), radius, length, IRON, rot)
		_art.cylinder(base + rot.y * 1.52, radius * 1.54, 3.08, STONE, rot)
		_art.cylinder(base + rot.y * (length - 0.38), radius * 1.28, 0.85, IRON, rot)
		_art.cylinder(base + rot.y * (length - 0.88), radius * 1.28, 0.17, LINEN, rot)
	for side: float in [-1, 1]:
		_box(pivot + rot.z * (side * 1.75), 1.16, 1.94, 0.32, ARMY, Basis(Y, 0.42))
	_art.flush(gun)
	_art = _moving


func _smoke(parent: Node3D, p: Vector3, ambient := false) -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.position = p
	smoke.emitting = ambient
	smoke.amount = 23
	smoke.lifetime = 6.8 if ambient else 4.6
	smoke.preprocess = smoke.lifetime if ambient else 2.21
	smoke.direction = Y
	smoke.spread = 15
	smoke.gravity = Vector3(1.22, 0.43, 0)
	smoke.initial_velocity_min = 3.1
	smoke.initial_velocity_max = 4.7
	smoke.scale_amount_min = 1.32
	smoke.scale_amount_max = 2.94
	var growth := Curve.new()
	growth.add_point(Vector2(0, 0.47 if ambient else 0.16))
	growth.add_point(Vector2(0.24, 0.77))
	growth.add_point(Vector2(1, 1))
	smoke.scale_amount_curve = growth
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.51 if ambient else 1.01
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array([0.0, 0.11, 0.4, 1])
	tint.colors = PackedColorArray([Color("ff9813ff"), Color("352527f1"), Color("272827cd"), Color("48474700")])
	if ambient:
		tint.colors = PackedColorArray([Color("493934b8"), Color("463d39a1"), Color("534f4b83"), Color("66595300")])
	smoke.color_ramp = tint
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var puff := SphereMesh.new()
	puff.radius = 1
	puff.height = 2
	puff.radial_segments = 7
	puff.rings = 3
	puff.material = material
	smoke.mesh = puff
	parent.add_child(smoke)
	return smoke
