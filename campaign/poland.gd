extends "res://campaign/districts.gd"

## The rails lead north to the crossing, the grain carts follow the southern
## orchard, and the metalled road turns through the inns of the lower market.
const OAK := Color("6c4930")
const PINE := Color("bb894f")
const HAY := Color("d5a24b")
const CLAY := Color("a44932")
const LIME := Color("ded1aa")
const IRON := Color("404443")
const SLATE := Color("64645c")
const N := Vector2.UP
const S := Vector2.DOWN
const E := Vector2.RIGHT
const W := Vector2.LEFT
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SIDES := [-1.0,1.0]
enum { GRAIN, BALLAST, MASONRY }


func layout() -> void:
	_water_house()
	_threshing_floor()
	_depot_hoist()
	_west_village()
	_railway()
	_mill_lands()
	_market()
	_east_gate()
	# Green crosses lead back to the dressing station behind the freight yard.
	_waypost(Vector2(-157,-48),Vector2(-120,-54),Color("375e44"),true)
	_waypost(Vector2(-80,-60),Vector2(-106,-60),Color("375e44"),true)
	_waypost(Vector2(-171,72),Vector2(-186,92),CLAY)
	_waypost(Vector2(-156,58),Vector2(-144,112),CLAY)
	_waypost(Vector2(73,40),Vector2(90,48),CLAY)
	_waypost(Vector2(113,56),Vector2(109,49),Color("375e44"),true)
	_boundary(Vector2(-160,73),S,4)
	_boundary(Vector2(-183,61),W,3)
	_boundary(Vector2(-229,151),E,7,true)
	_boundary(Vector2(228,163),W,9)
	_sheaf(Vector2(-156,75))
	_wagon(-143,-47)
	_house(-207,157,11,7,"ruin")
	_house(209,157,14,8,"barn")
	_house(227,147,11,6,"cottage",W)
	# Separate the pump yard from the cart lane. Keep the short cut along
	# the far side of the pump and the hospital approach open.
	_rails(Vector2(-227,-32),Vector2(-221,-28))
	_boundary(Vector2(-226,-18),E,2,true)
	_tree(Vector2(-223,-20),true)
	_trough(Vector2(-217,-22))
	_rails(Vector2(-214,-21),Vector2(-210,-25))
	_sill(Vector2(-258,-104),Vector2(-252,-103),BALLAST)
	_rails(Vector2(-245,-91),Vector2(-253,-89))
	# A smallholder at the bend and a powder issue house up the hill.
	# The roadway through either turnout stays clear for vehicles.
	_house(-198,119,6,8,"cottage",E)
	_rails(Vector2(-191,115),Vector2(-193,107))
	_sheaf(Vector2(-177,121))
	_trough(Vector2(-178,115))
	_rails(Vector2(-174,114),Vector2(-169,121))
	_boundary(Vector2(-179,124),E,2)
	_house(163,112,7,9,"barn",W)
	_sill(Vector2(151,107),Vector2(156,110),BALLAST)
	_sill(Vector2(165,121),Vector2(158,124),MASONRY)


func _custom_house(rect: Rect2, style: String, front: Vector2, variant: int) -> bool:
	var p := rect.get_center()
	var smith := (style=="freight" and p.x>200 and p.x<235) or (style=="barn" and p.x< -235)
	var merchant := style=="inn" and p.x>100 and p.x<205 and p.y>24
	var pump_yard := p.y> -33 and (p.x< -205 or (p.x> -191 and p.x< -180))
	var croft := style=="cottage" and (pump_yard or p.y>85 or p.y< -125)
	var magazine := style=="barn" and p.x>150 and p.y>95 and p.y<120
	if not (smith or merchant or croft or magazine):
		return false
	_kit.foundation(rect,front,variant,ground)
	var w := _kit._w
	var d := _kit._d
	var base := _kit._origin
	var frame := _kit._frame
	var z := d*0.5
	var brick := CLAY.lerp(OAK,0.37)
	var glass := Color("263e43")
	var dark := IRON.darkened(0.37)
	if smith:
		# Fireproof cross-wall between the furnace and the glazed fitting shop.
		var stack := base+frame*Vector3(-w*0.31,0,-z*0.36)
		_kit._box(0,1.81,0,w,3.62,d,brick)
		_kit._box(0,0.45,0,w+0.13,0.69,d+0.12,dark)
		_kit._box(-w*0.13,2.53,0,0.39,5.06,d+0.25,brick.darkened(0.16))
		_kit._box(-w*0.31,3.77,0,w*0.39,0.31,d+0.39,IRON)
		if p.x>0:
			batch.cylinder(stack+Y*5.32,0.91,4.23,brick.darkened(0.23))
			batch.cylinder(stack+Y*8.05,0.68,1.6,brick.darkened(0.49))
			for h in [4.42,6.71,7.39]:
				batch.cylinder(stack+Y*h,0.96,0.18,dark)
			batch.cylinder(stack+Y*8.81,0.84,0.34,dark)
			batch.cylinder(stack+Y*9.0,0.54,0.07,Color("161617"))
		else:
			# The western forge has lost its stack above the iron bands.
			batch.box(stack+Y*4.9,Vector3(1.92,2.41,1.89),brick.darkened(0.21),frame)
			for h in [4.33,5.76]:
				batch.box(stack+Y*h,Vector3(2.04,0.18,2.01),dark,frame)
			for i in 7:
				var rim := Vector3(cos(i*0.88)*0.74,6.09,sin(i*0.88)*0.76)
				batch.rock(stack+frame*rim,Vector3(0.66,0.52+0.39*sin(i),0.66),brick,frame)
			batch.box(stack+Y*6.12,Vector3(1.38,0.15,1.41),dark,frame)
		# Roof lights follow the long slope. The doors are bolted shut.
		var roof := Basis(X,0.37)
		var climb := z*tan(0.37)
		var slope := Vector3(w*0.186,3.64+climb,0)
		var rake := Basis(X,Y,Vector3(0,-tan(0.37),1))
		_kit._box(slope.x,3.5,0,w*0.62,climb*2+0.12,d+0.06,brick,rake)
		_kit._box(slope.x,3.56+climb,-z,w*0.52,climb*1.44,0.17,glass)
		_kit._box(slope.x,slope.y,0,w*0.65,0.21,d/cos(0.37)+0.41,IRON,roof)
		for i in 4:
			var skylight := slope+roof.y*0.13+X*w*(i-1.5)*0.14
			batch.box(base+frame*skylight,Vector3(w*0.121,0.09,d*0.58),glass.lightened(0.19),frame*roof)
		for s: float in SIDES:
			_kit._box(w*(0.19+s*0.133),1.52,z,w*0.25,2.76,0.19,Color("3c514d"))
			_kit._box(w*s*0.5,2.09,0,0.14,1.34,d*0.61,dark)
			for j in [-1,0,1]:
				_kit._box(w*s*0.5,2.09,j*d*0.154,0.24,1.34,0.11,SLATE)
			_kit._box(-w*0.322,2.07,z*s,w*0.25,1.13,0.22,glass)
			_kit._box(-w*0.322,2.07,z*s,0.14,1.19,0.29,PINE)
		_kit._box(w*0.19,1.29,z+0.13,w*0.55,0.18,0.17,PINE)
	elif magazine:
		_kit._box(0,1.39,0,w,2.78,d,SLATE)
		_kit._box(0,2.87,0,w+0.37,0.36,d+0.36,IRON)
		batch.hip(base+Y*3.73,Vector3(w+0.2,1.52,d+0.2),Color("646036"),frame)
		_kit._box(-w*0.19,1.31,z,2.72,2.39,0.18,dark)
		for s: float in SIDES:
			_kit._box(-w*0.19+s*0.62,1.4,z+0.11,1.16,2.26,0.13,Color("525839"))
			_kit._box(-w*0.19+s*1.56,1.3,z,0.39,2.59,0.49,SLATE)
			_kit._box(w*s*0.5,2.06,0,0.18,0.35,d*0.47,dark)
			_kit._box(w*s*0.5,2.32,0,0.54,0.18,d*0.54,SLATE)
			var vent := base+frame*Vector3(w*s*0.32,3.81,-z*0.42)
			batch.cylinder(vent,0.24,1.65,IRON)
			batch.cone(vent+Y*0.83,0.48,0.35,dark)
		for i in 14:
			var t := float(i)/14.0*TAU
			var tuft := Vector3((w*0.46)*cos(t),3.07,(d*0.44)*sin(t))
			batch.tuft(base+frame*tuft,Vector3(1.53,0.86,1.43),Color("868245"),frame*Basis(Y,t))
		for i in 3:
			_kit._box(w*0.25,1.96+i*0.17,z,1.6,0.11,0.17,dark)
	else:
		var paint := Color("3e6057") if merchant else Color("705039")
		var plaster := LIME.lerp(HAY,(variant%5)*0.086)
		var eave := 4.14 if merchant else 3.08
		_kit._box(0,eave*0.5,0,w,eave,d,plaster)
		_kit._box(0,0.45,0,w+0.12,0.57,d+0.11,brick if merchant else SLATE)
		_kit._box(0,1.69,-z,w*0.61,1.29,0.15,glass)
		for s: float in SIDES:
			_kit._box(0,eave-0.11,z*s,w+0.13,0.23,0.17,paint)
			_kit._box((w-0.16)*s*0.5,eave*0.5,0,0.21,eave,d+0.16,paint)
			_kit._box(s*w*0.16,1.69,-z,0.13,1.36,0.19,LIME)
			_kit._box(w*s*0.5,1.72,0,0.14,1.28,d*0.38,glass)
			_kit._box(w*s*0.5,1.72,0,0.19,1.3,0.11,paint)
		var sign_x := -1.0 if variant%2 else 1.0
		var door := sign_x*w*0.28
		_kit._box(door,1.24,z,1.52,2.38,0.19,paint)
		_kit._box(door,1.15,z+0.11,1.62,0.21,0.15,OAK,Basis(Z,-0.36))
		var sill := -sign_x*w*0.15
		_kit._box(sill,1.64,z,w*0.45,1.37,0.17,glass)
		for i in 3:
			_kit._box(sill+w*(i-1)*0.12,1.64,z,0.12,1.39,0.24,paint)
		if merchant:
			# An enclosed projecting weigh-office shelters the shopfront.
			batch.hip(base+Y*(eave+1.09),Vector3(w+0.58,2.28,d+0.6),brick,frame)
			var bay := base+frame*Vector3(sill,3.42,z-0.45)
			batch.box(bay,Vector3(w*0.55,1.83,2.28),paint,frame)
			batch.gable(bay+Y*1.75,Vector3(3.39,1.91,w*0.59),dark,frame*Basis(Y,PI/2))
			_kit._box(sill,3.43,z+0.71,w*0.45,1.14,0.16,LIME)
			_kit._box(sill,3.43,z+0.78,w*0.38,0.89,0.11,glass)
			_kit._box(sill,3.43,z+0.87,0.12,0.96,0.11,PINE)
			_kit._box(door,2.75,z+0.34,1.92,0.23,1.11,paint,Basis(X,0.19))
		else:
			# A low thatched farmhouse with a stepped smoke hood and blue shutters.
			var straw := HAY.lerp(OAK,0.43+0.09*(variant%4))
			batch.hip(base+Y*4.24,Vector3(w+0.87,2.46,d+0.91),straw,frame)
			_kit._box(0,5.43,0,w*0.54,0.29,0.42,OAK)
			_kit._box(door,4.13,-0.31,1.17,2.27,1.09,brick)
			_kit._box(door,5.28,-0.31,1.42,0.23,1.31,SLATE)
			_kit._box(sill,1.04,z+0.09,w*0.53,0.19,0.41,paint)
			for s: float in SIDES:
				_kit._box(sill+s*w*0.25,1.69,z+0.12,w*0.064,1.37,0.12,Color("426064"))
				_kit._box(w*s*0.38,eave*0.5,-z,0.19,eave,0.25,paint)
	return true


# The goods station has a brick water house on the service side of the tracks.
# The pipe swings out above the siding. Only its pedestal is solid below it.
func _water_house() -> void:
	var p := Vector2(-83,-110)
	var house := Rect2(p-Vector2(2.2,1.94),Vector2(4.4,3.88))
	var pump := Vector2(-77,-105.8)
	var plinth := Rect2(pump,Vector2.ZERO).grow(0.56)
	if not _clear(house) or not _clear(plinth,0.17):
		return
	_reserve(house)
	_reserve(plinth)
	paving.append(Rect2(-87,-113,12,10))
	var base := _on(p)
	batch.box(base+Y*1.46,Vector3(4.4,4.54,3.88),CLAY.darkened(0.28))
	batch.box(base-Y*0.22,Vector3(4.61,1.2,4.07),SLATE)
	batch.box(base+Vector3(0,1.34,1.97),Vector3(1.42,2.5,0.16),OAK)
	for side: float in [-1,1]:
		var window := base+Vector3(side*2.2,1.99,0)
		batch.box(window,Vector3(0.12,1.84,1.4),IRON.darkened(0.47))
		batch.box(window,Vector3(0.19,1.88,0.09),LIME)
		batch.box(window,Vector3(0.19,0.09,1.43),LIME)
	batch.box(base+Y*3.59,Vector3(4.95,0.39,4.53),LIME)
	batch.cylinder(base+Y*5.27,2.62,3.02,Color("355659"))
	for i in 4:
		batch.cylinder(base+Y*(3.9+i*0.91),2.69,0.12,IRON)
	batch.cone(base+Y*7.47,2.96,1.55,Color("523d30"))
	batch.cylinder(base+Y*8.14,0.46,0.93,IRON)
	batch.cone(base+Y*8.83,0.72,0.53,CLAY)
	var post := _on(pump)
	var tip := post+Vector3(0.26,4.67,6.19)
	batch.cylinder(post+Y*0.24,0.58,0.83,SLATE)
	batch.cylinder(post+Y*2.62,0.25,5.33,IRON)
	batch.beam(post+Y*4.45,tip,0.33,IRON)
	batch.beam(post+Y*5.25,tip,0.08,SLATE)
	batch.cylinder(tip-Y*0.62,0.24,1.52,OAK)
	batch.cylinder(post+Y*1.89,0.32,0.22,CLAY)
	_sill(Vector2(-84,-65),Vector2(-88,-63),BALLAST)
	paving.append(Rect2(-81.5,-70.5,6.5,14.0))


# The equipment faces the grain lane. A wagon can turn south past the
# flywheel, while a walker can slip behind the thresher from the north.
func _threshing_floor() -> void:
	var p := Vector2(-112,87)
	var machine := Rect2(p-Vector2(2.64,1.23),Vector2(5.28,2.46))
	if not _clear(machine):
		return
	_reserve(machine)
	paving.append(Rect2(-119,85,13,7))
	var base := _on(p)
	var wood := Color("a24e2b")
	var roll := Basis(Z,atan2(ground.height_at(p+E*2)-ground.height_at(p-E*2),4.0))
	var axle := Basis(Vector3.RIGHT,PI*0.5)
	batch.box(base+roll.y*0.91,Vector3(5.26,0.36,1.82),OAK,roll)
	batch.box(base+roll.y*1.69,Vector3(4.62,1.43,1.94),wood,roll)
	batch.box(base+roll.y*2.47,Vector3(4.89,0.19,2.11),PINE,roll)
	for side: float in [-1,1]:
		for x in [-1.61,1.59]:
			var hub := base+roll*Vector3(x,0.58,side)
			batch.cylinder(hub,0.62,0.23,IRON,axle)
			batch.cylinder(hub,0.48,0.28,wood,axle)
		var flywheel := base+roll*Vector3(-0.61,1.74,side*1.07)
		batch.cylinder(flywheel,0.76,0.21,IRON,axle)
		batch.cylinder(flywheel,0.62,0.26,wood.darkened(0.37),axle)
		for i in 3:
			batch.box(flywheel,Vector3(1.4,0.11,0.31),PINE,Basis(Z,i*PI/3))
		for i in 5:
			batch.box(base+roll*Vector3(0.74+i*0.28,1.87,side*0.98),Vector3(0.12,0.61,0.06),OAK,roll)
	batch.cylinder(base+roll*Vector3(-1.37,2.44,0),0.64,1.84,IRON,axle)
	batch.box(base+roll*Vector3(1.26,2.87,0),Vector3(2.51,0.2,1.71),PINE,roll*Basis(Z,0.32))
	_sheaf(Vector2(-114,95))
	_sheaf(Vector2(-110,93))
	_boundary(Vector2(-117,99),E,1)


# The rear depot has a gantry spanning a full drive-through service lane.
# Leave both ends and the ground beneath the lifting tackle clear.
func _depot_hoist() -> void:
	var start := Vector2(307,43)
	var end := start+E*9.6
	var pad := Vector2(1.32,1.32)
	var left := Rect2(start-pad*0.5,pad)
	var right := Rect2(end-pad*0.5,pad)
	if not _clear(left) or not _clear(right):
		return
	_reserve(left)
	_reserve(right)
	paving.append(Rect2(304,36,15,17))
	paving.append(Rect2(289,49,22,5))
	var top := maxf(ground.height_at(start),ground.height_at(end))+5.79
	for p in [start,end]:
		var head := Vector3(p.x,top,p.y)
		batch.box(_on(p,0.33),Vector3(1.32,1.13,1.32),SLATE)
		batch.beam(_on(p),head,0.57,IRON)
		var foot := 1.94 if p==start else -1.94
		batch.beam(head-Y*1.83,head+X*foot,0.27,CLAY)
		for i in 3:
			batch.box(_on(p,1.01+i*0.46),Vector3(0.61,0.19,0.61),HAY)
	var beam := Vector3(start.x+4.8,top,start.y)
	for s: float in [-1,1]:
		batch.box(beam+Y*(s*0.49),Vector3(10.69,0.26,0.74),IRON)
		batch.cylinder(beam+Vector3(-2.45,-1.68,0.34*s),0.052,2.29,IRON)
	for i in 10:
		var link := beam+X*(i-4.5)
		batch.box(link,Vector3(0.19,1.38,0.34),CLAY,Basis(Z,0.84 if i%2 else -0.84))
	batch.box(beam-X*2.45-Y*0.74,Vector3(1.88,0.68,1.01),OAK)
	batch.box(beam-X*2.45-Y*2.85,Vector3(0.74,0.59,1.02),HAY)
	_sleepers(Vector2(316.7,49))
	_boundary(Vector2(315,56),W,4,true)


func _west_village() -> void:
	# Two groups of cottages share the pump. Back gardens open onto the
	# warehouse road. The small inn marks the split in the assault routes.
	_block(Rect2(-236,-42,31,41),"cottage","WS",10,6)
	_block(Rect2(-202,-42,31,46),"cottage","NES",10,6)
	_house(-191,-14,12,7,"inn")
	_well(-207,-12)
	_boundary(Vector2(-221,-31),S,5)
	_boundary(Vector2(-211,-26),E,7,true)
	_boundary(Vector2(-186,-7),E,4,true)
	# Each side of the bend turns into a different yard. Keep the break
	# between the inn and the smithy open all the way to the goods road.
	_house(-143,20,9,6,"cottage",N)
	_house(-129,10,6,10,"barn",E)
	_house(-118,3,9,6,"cottage",N)
	_house(-117,-27,12,7,"inn")
	_house(-99,-25,10,6,"ruin")
	_house(-87,-29,6,10,"cottage",W)
	_house(-124,-41,13,6,"barn",N)
	_house(-96,-43,11,7,"barn",N)
	_sill(Vector2(-108,-25),Vector2(-108,-31),MASONRY)
	_sill(Vector2(-135,14),Vector2(-139,10),GRAIN)
	_house(-55,-40,9,6,"cottage",N)
	_house(-44,-25,7,11,"inn",W)
	_house(-28,-5,10,6,"cottage")
	_well(-101,-34)
	_boundary(Vector2(-99,-5),E,5)
	_boundary(Vector2(-39,-41),S,4,true)
	_wagon(-174,3,true)
	_wagon(-188,-48)
	_wagon(-58,-22,true)
	_grove(Vector2(-80,4),4,4,6)
	_poplars(Vector2(-251,9),S,7)
	_poplars(Vector2(-237,9),S,7)
	# The village pump and barn lane let the player leave the exposed main road.
	_gate(Vector2(-238,-6.7),S)
	_sill(Vector2(-240,6.5),Vector2(-236,13),GRAIN)
	_sill(Vector2(-210,6.5),Vector2(-206,1),MASONRY)
	_sill(Vector2(-197,19.4),Vector2(-189,21.1),GRAIN)
	_sill(Vector2(-168,-11),Vector2(-174,-15),MASONRY)
	_sill(Vector2(-160,-32),Vector2(-154,-30),BALLAST)
	_sill(Vector2(-126,-17),Vector2(-130,-21),MASONRY)
	_sill(Vector2(-97,-20.5),Vector2(-92,-19.9),MASONRY)
	_sill(Vector2(-76,-7.3),Vector2(-83,-5.4),GRAIN)
	_sill(Vector2(-50,16),Vector2(-58,13),GRAIN)
	_sill(Vector2(-31,17.6),Vector2(-25,12.4),BALLAST)
	batch.flush(self)


func _railway() -> void:
	# Keep the sidings visible across the backs of the outpost cottages.
	_row(Vector2(-271,-109),Vector2(-230,-109),"barn",S,14,8)
	_row(Vector2(-254,-86),Vector2(-234,-86),"cottage",N,10,6)
	_house(-204,-74,13,6,"barn",N)
	_house(-175,-72,7,10,"barn",E)
	_house(-145,-74,14,7,"barn",N)
	_house(-124,-73,11,6,"ruin",N)
	_house(-150,-63,10,6,"freight",S)
	_house(-130,-61,13,6,"freight",S)
	_house(-113,-65,7,11,"barn",W)
	_row(Vector2(-152,-108),Vector2(-102,-108),"freight",S,15,7)
	_house(-125,-118,13,6,"ruin")
	_house(-135,-120,6,10,"cottage",E)
	_house(-188,-74,10,6,"ruin",N)
	_house(-113,-48,13,6,"barn",N)
	_house(-50,-110,10,6,"cottage",N)
	_house(-30,-108,6,11,"inn",W)
	_house(-29,-75,6,10,"cottage",W)
	_house(-29,-61,6,9,"barn",W)
	for x in [-211,-197,-178,-149,-127,-109]:
		_sleepers(Vector2(x,-78))
	for x in [-119,-104,-81,-59,-44]:
		_sleepers(Vector2(x,-103))
	# A cart track slips through the hedge to the station loading bay.
	_boundary(Vector2(-154,-45),E,4)
	_wagon(-130,-44,true)
	_sill(Vector2(-119,-45),Vector2(-114,-46.5),BALLAST)
	_signal(Vector2(-159,-88))
	_signal(Vector2(-229,-85))
	_wagon(-155,-92,true)
	_wagon(-132,-90)
	_wagon(-94,-111,true)
	_wagon(-92,-62)
	_points_cabin()
	_sill(Vector2(-154,-94.2),Vector2(-150,-92.7),BALLAST)
	_sill(Vector2(-140,-92.6),Vector2(-135,-95.4),BALLAST)
	_boundary(Vector2(-156,-90),E,5,true)
	_boundary(Vector2(-134,-78),E,7,true)
	_poplars(Vector2(-154,-117),E,4)
	_boundary(Vector2(-136,-113),E,8,true)
	courts.append({"rect":Rect2(-159,-78,58,19), "style":"freight"})
	courts.append({"rect":Rect2(-155,-116,53,16), "style":"freight"})
	# A double line of Lombardy poplars replaces the pines on the
	# approach to the manor. Leave the estate wall broken by two gates.
	for x in [-145,-131]:
		_poplars(Vector2(x,-198),S,7)
	_boundary(Vector2(-130,-169),E,9,true)
	_boundary(Vector2(-130,-201),E,9,true)
	_grove(Vector2(-168,-187),4,6,6)
	_house(-168,-154,11,7,"barn")
	_house(-108,-151,13,7,"cottage")
	_house(-67,-155,11,6,"barn")
	_house(-204,-151,9,6,"cottage")
	# Old ties follow the goods siding, short returns screen the uphill path.
	_gate(Vector2(-220,-90),W)
	_sill(Vector2(-227.6,-101),Vector2(-234,-99),BALLAST)
	_sill(Vector2(-213,-92),Vector2(-205,-90),BALLAST)
	_sill(Vector2(-175,-108),Vector2(-168,-112),GRAIN)
	_sill(Vector2(-161,-86),Vector2(-156,-87.3),BALLAST)
	_sill(Vector2(-148,-80),Vector2(-143,-77),BALLAST)
	_sill(Vector2(-134,-57.6),Vector2(-126,-58.8),GRAIN)
	_sill(Vector2(-81,-50.5),Vector2(-75,-48),BALLAST)
	_sill(Vector2(-40.6,-94),Vector2(-46,-91),BALLAST)
	_sill(Vector2(-34,-118),Vector2(-29,-113),MASONRY)
	_sill(Vector2(29,-126.5),Vector2(35,-129),BALLAST)
	_sill(Vector2(65,-101),Vector2(62,-94),MASONRY)
	_sill(Vector2(97,-88.7),Vector2(104,-91),GRAIN)
	_sill(Vector2(-91,-168),Vector2(-99,-171),MASONRY)
	batch.flush(self)


func _mill_lands() -> void:
	# Alternate hedge breaks instead of running a fence across a whole field.
	for plot in data.terrain:
		if plot.kind != "field":
			continue
		var half := Terrain.point(plot.radii)
		var p := Terrain.point(plot.pos)
		for side: float in [-1,1]:
			var edge := p + S * side * (half.y+1.5)
			var corner := edge+E*side*half.x
			var bays := floori(half.x*0.42)
			if bays>=6 and sin(edge.x+side*2.7)>0.16:
				# A clipped corner leaves a turning pocket for the hay wagon.
				_rails(corner+N*side*6.0,corner+W*side*5.5)
				_boundary(corner+W*side*9.0,W*side,bays-2)
			else:
				_boundary(corner,W*side,bays)
			_sheaf(edge + W*side*(half.x-4.0))
	_house(-209,76,10,6,"barn",N)
	_house(-178,82,6,10,"cottage",W)
	_house(-156,68,6,10,"barn",W)
	_house(-112,73,10,6,"barn",S)
	_house(-104,102,10,6,"cottage",S)
	_house(-178,116,6,10,"inn",W)
	_house(-145,121,12,6,"barn",N)
	_house(-85,101,6,10,"cottage",W)
	_house(-33,132,10,6,"barn",N)
	_house(-70,133,10,6,"cottage",N)
	_house(-199,114,7,13,"barn",E)
	_house(-205,130,11,6,"cottage")
	_house(-154,213,13,7,"barn",N)
	_house(-180,192,8,6,"cottage",S)
	_well(-179,96)
	# A broken grain cart marks the west turn off the mill road. The hedge
	# ends short of the trench lip, leaving a path behind the loose sacks.
	_wagon(-175.5,73.5,true)
	_boundary(Vector2(-178,74.4),W,2)
	_wagon(-168,94)
	_wagon(-117,106,true)
	_wagon(-107,81)
	_wagon(-92,123,true)
	_wagon(-155,59)
	_boundary(Vector2(-181,90),S,7,true)
	_boundary(Vector2(-101,73),S,6)
	_boundary(Vector2(-133,121),E,7)
	_boundary(Vector2(-171,114),E,4,true)
	_grove(Vector2(-83,59),5,4,5.5)
	_grove(Vector2(-247,58),4,4,6)
	_fruit_press()
	_grove(Vector2(-150,148),4,7,5)
	_rails(Vector2(-150,149),Vector2(-154,143))
	_rails(Vector2(-154,143),Vector2(-162,141))
	_rails(Vector2(-142,146),Vector2(-135,149))
	_poplars(Vector2(-172,23),S,8)
	_boundary(Vector2(-84,57),S,9)
	_boundary(Vector2(-103,120),E,9)
	_boundary(Vector2(-226,68),S,9)
	_boundary(Vector2(-82,138),E,8)
	# The convoy takes a turning just below the ambush. Its roadside
	# supply dump screens the truck from the west but leaves the bend open.
	_house(-49,155,10,6,"ruin")
	_wagon(-45,180,true)
	_sleepers(Vector2(-70,177))
	_boundary(Vector2(-76,161),E,6)
	_boundary(Vector2(-46,153),S,7,true)
	_poplars(Vector2(-71,193),E,6)
	# Low granaries signal the far end of the ford. The orchard gives a
	# narrow, covered approach to the south side of the livestock market.
	_grove(Vector2(36,70),5,6,6)
	_boundary(Vector2(34,102),E,7)
	_house(38,113,11,6,"barn")
	_wagon(55,103,true)
	_house(36,136,12,7,"cottage",N)
	_house(64,92,7,12,"barn",E)
	_house(67,133,8,6,"barn")
	_house(155,91,10,7,"cottage",N)
	_house(157,108,10,7,"barn",W)
	_house(149,135,8,7,"ruin")
	_house(165,124,7,12,"barn",E)
	_house(153,162,10,6,"barn",N)
	_boundary(Vector2(150,96),S,7,true)
	_boundary(Vector2(95,87),E,8)
	_wagon(136,111)
	_wagon(140,131,true)
	_sleepers(Vector2(153,119))
	_sleepers(Vector2(153,122))
	_grove(Vector2(57,173),4,5,6)
	# A farmyard doesn't end at the barn. One side still has stock and a
	# direct crossing, the other breaks into short screens towards the ford.
	_sill(Vector2(-167.5,24),Vector2(-175,22),GRAIN)
	# Leave the field hospital's turnout free directly above the crossroads.
	_sill(Vector2(-157,33),Vector2(-151,29),GRAIN)
	_sill(Vector2(-164,54),Vector2(-172,58),MASONRY)
	_sill(Vector2(-212,54),Vector2(-203,57),GRAIN)
	_sill(Vector2(-198,87),Vector2(-205,89),MASONRY)
	_sill(Vector2(-157,83),Vector2(-151,87),GRAIN)
	_sill(Vector2(-142,108),Vector2(-136,105),GRAIN)
	_sill(Vector2(-99,92),Vector2(-95.5,98),MASONRY)
	_sill(Vector2(-76,119.8),Vector2(-69,123),GRAIN)
	_sill(Vector2(-60,114),Vector2(-53,111),MASONRY)
	_sill(Vector2(-33,126.9),Vector2(-29,131),GRAIN)
	_sill(Vector2(47,119.2),Vector2(45,113),MASONRY)
	_sill(Vector2(74,96),Vector2(81,98),GRAIN)
	_sill(Vector2(125,75),Vector2(130,72),GRAIN)
	batch.flush(self)


func _market() -> void:
	# Arc of inns follows the dogleg from the toll house to the church.
	_house(62,11,12,7,"inn")
	_house(69,-6,10,7,"ruin")
	_house(81,-18,10,7,"cottage")
	_house(97,-24,12,7,"inn")
	_house(100,-37,6,9,"cottage",E)
	_house(95,20,11,7,"ruin",N)
	_house(103,9,8,6,"inn",N)
	_house(79,33,6,10,"cottage",E)
	_house(91,37,10,6,"inn")
	_house(101,32,6,11,"barn",W)
	_house(119,-26,6,12,"inn",W)
	_house(119,15,6,11,"cottage",W)
	_well(98,29)
	_boundary(Vector2(76,28),E,4,true)
	_boundary(Vector2(105,-39),S,4,true)
	_boundary(Vector2(120,4),S,4,true)
	_wagon(87,27,true)
	_wagon(59,36,true)
	_wagon(92,-27)
	_wagon(122,-18,true)
	# The northern flanking path enters through orchards and a stone-walled
	# churchyard. The public square retains an open east–west carriageway.
	_house(48,-106,9,6,"cottage",N)
	_house(71,-108,11,6,"barn")
	_house(81,-89,8,5,"cottage",N)
	_grove(Vector2(74,-75),6,5,6)
	_boundary(Vector2(72,-78),E,9)
	_boundary(Vector2(104,-70),S,10,true)
	_house(124,-77,9,6,"cottage",N)
	_house(145,-79,13,7,"barn",W)
	_house(177,-71,11,6,"barn",N)
	_house(196,-84,8,6,"ruin",S)
	_boundary(Vector2(121,-66),E,8,true)
	_boundary(Vector2(169,-47),E,8,true)
	_house(174,-56,7,10,"cottage",E)
	_house(188,-59,10,7,"inn",S)
	_house(199,-53,6,9,"cottage",E)
	_sill(Vector2(180,-59),Vector2(184,-54),MASONRY)
	_churchyard()
	# Livestock pens and cloth awnings share the lane towards the ford.
	_house(122,34,12,8,"inn")
	_house(137,38,9,6,"cottage")
	_house(147,32,7,8,"ruin",W)
	_house(171,35,7,12,"barn",E)
	_house(186,40,12,7,"inn")
	_house(196,31,6,10,"cottage",W)
	_sill(Vector2(131,32),Vector2(128,39),GRAIN)
	_sill(Vector2(177,39),Vector2(182,44),MASONRY)
	_house(83,63,10,7,"barn",N)
	_house(143,64,10,6,"cottage",N)
	_house(191,67,11,7,"inn",N)
	_house(199,88,12,7,"barn")
	_well(123,72)
	_wagon(100,54)
	_wagon(137,42,true)
	_wagon(181,30)
	_wagon(123,57,true)
	for lot in [Rect2(74,24,34,19),Rect2(118,29,37,16),Rect2(165,30,38,17),Rect2(80,55,58,19)]:
		courts.append({"rect":lot,"style":"inn"})
		footprints.append(lot)
	# Two short runs of hurdle turn the stock lane towards the trough.
	# The split on the west leads behind the carts, not onto the main road.
	_rails(Vector2(92,56),Vector2(97,58.1))
	_rails(Vector2(97,58.1),Vector2(102,58.4))
	_rails(Vector2(105,53),Vector2(108,58.8))
	_trough(Vector2(96.1,56))
	_stall(Vector2(114,58),HAY,true)
	_stall(Vector2(132,59),CLAY)
	_stall(Vector2(103,70),Color("567067"))
	_rails(Vector2(109,68),Vector2(115,70.7))
	_stall(Vector2(116,69.2),Color("416e59"))
	_stall(Vector2(129,70),HAY)
	_boundary(Vector2(85,73),E,7,true)
	_boundary(Vector2(133,72),W,5,true)
	_boundary(Vector2(174,62),S,9)
	_poplars(Vector2(203,28),S,4)
	# At the toll bend, the raised arm is visible from the smoking truck.
	# The offset gap behind it leads to the inn lane and the churchyard.
	_gate(Vector2(105,-3.2),N)
	_sill(Vector2(92,10.7),Vector2(96,13.4),MASONRY)
	_sill(Vector2(82,-5),Vector2(76,-9),GRAIN)
	_sill(Vector2(91,-15),Vector2(87,-19),MASONRY)
	_wagon(100,-18.4,true)
	_sill(Vector2(103,-3.9),Vector2(98,-2.6),MASONRY)
	_sill(Vector2(107,-3.1),Vector2(109,1),BALLAST)
	_sill(Vector2(116,-1.55),Vector2(118,4),GRAIN)
	_sill(Vector2(115.5,-42),Vector2(123,-46),MASONRY)
	_sill(Vector2(156,-45),Vector2(150,-46),MASONRY)
	_sill(Vector2(164,-63),Vector2(170,-60),GRAIN)
	_sill(Vector2(153,35),Vector2(152,29),MASONRY)
	_sill(Vector2(164,44),Vector2(172,47),GRAIN)
	_sill(Vector2(96,51.6),Vector2(90,55),GRAIN)
	_sill(Vector2(71.7,46),Vector2(77,44),MASONRY)
	batch.flush(self)


func _east_gate() -> void:
	# On the far side of the church, produce gives way to cargo, signals
	# and dismantled rails along the railway command reserve.
	_row(Vector2(218,-54),Vector2(218,-8),"freight",W,12,6)
	_row(Vector2(244,-65),Vector2(244,-18),"barn",W,12,7)
	_house(216,25,6,9,"inn",W)
	_house(224,42,12,7,"cottage",N)
	_house(236,57,6,11,"barn",E)
	_house(265,-16,13,7,"freight")
	_house(289,-16,16,8,"freight")
	_signal(Vector2(239,-16))
	_signal(Vector2(309,-5))
	_boiler_yard()
	_sleepers(Vector2(227,-34))
	_sleepers(Vector2(227,-22))
	_sill(Vector2(224,-40),Vector2(227,-44),BALLAST)
	_sill(Vector2(215,-57),Vector2(219,-60),BALLAST)
	_poplars(Vector2(256,54),S,7)
	_boundary(Vector2(215,34),S,5,true)
	_row(Vector2(178,-94),Vector2(201,-94),"barn",S,12,7)
	_house(142,-144,7,11,"cottage",E)
	_house(92,-144,11,7,"cottage",N)
	_house(52,-138,6,10,"barn",W)
	_boundary(Vector2(148,-118),S,7)
	_grove(Vector2(224,155),7,4,6)
	_gate(Vector2(241,10),S)
	_sill(Vector2(204,-15),Vector2(198,-17),BALLAST)
	_sill(Vector2(217,10),Vector2(215,16),MASONRY)
	_sill(Vector2(246,17),Vector2(251,14),BALLAST)
	_sill(Vector2(226,56.6),Vector2(232,53),GRAIN)
	_sill(Vector2(181,115),Vector2(176,122),BALLAST)
	_sill(Vector2(154,-96),Vector2(151,-102),MASONRY)


# A lychgate marks the shortcut through the graves. Only the two piers
# collide. The high beam and the path underneath line up with the steeple.
func _churchyard() -> void:
	var path := Vector2(141,-60)
	var cap := _on(path,3.23)
	if _clear(Rect2(path-Vector2(3.3,1.26),Vector2(6.6,2.52)),0.44):
		paving.append(Rect2(139,-64,4,21))
		for s: float in [-1,1]:
			var p := path+E*2.46*s
			var head := cap+X*2.46*s
			_reserve(Rect2(p,Vector2.ZERO).grow(0.43))
			batch.beam(_on(p,-0.42),head,0.84,SLATE)
			batch.box(head-Y*0.43,Vector3(1.14,0.37,1.14),LIME)
			batch.beam(head-Y*0.91,head-X*0.97*s,0.19,OAK)
		batch.box(cap,Vector3(6.32,0.35,1.87),OAK)
		batch.gable(cap+Y*0.89,Vector3(6.87,1.52,2.82),SLATE.darkened(0.41))
		batch.box(cap+Y*1.68,Vector3(6.99,0.16,0.23),LIME)
		batch.box(cap+Y*2.13,Vector3(0.17,1.29,0.16),OAK)
		batch.box(cap+Y*2.41,Vector3(0.98,0.16,0.16),OAK)
	_sill(Vector2(138,-60),Vector2(131,-62),MASONRY)
	_sill(Vector2(144,-60),Vector2(149,-59),MASONRY)
	_sill(Vector2(117,-62),Vector2(119,-54),MASONRY)
	_tree(Vector2(134,-54),true)
	_tree(Vector2(154,-51),true)
	for x in [122,126,131,136,145,149,155]:
		for z in [-61,-55,-49]:
			var p := Vector2(x,z)
			_grave(p+Vector2(sin(p.x+p.y),cos(p.x*1.9))*1.05)


# Narrow strips follow each hurdle, allowing players to vault obliquely
# without a rectangular collision filling the inside of a turn.
func _rails(a: Vector2, b: Vector2) -> void:
	var n := ceili(a.distance_to(b)/2.45)
	var step := (b-a)/n
	var posts: Array[Rect2] = []
	var connected := false
	for i in n:
		var p := a+step*i
		var q := p+step
		if not _verge_clear(Rect2(p,step).abs().grow(0.17),0.13):
			connected = false
			continue
		for j in 4:
			posts.append(Rect2(p+step*j*0.25,step*0.25).abs().grow(0.126))
		if not connected:
			batch.beam(_on(p,-0.14),_on(p,1.28),0.196,OAK)
		batch.beam(_on(q,-0.14),_on(q,1.28),0.196,OAK)
		connected = true
		batch.beam(_on(p,0.46),_on(q,0.46),0.157,PINE)
		if i!=1:
			batch.beam(_on(p,1.04),_on(q,1.04),0.17,PINE)
		else:
			batch.beam(_on(p,1.04),_on(q,0.27),0.151,OAK)
	for rect in posts:
		_reserve(rect)
		vaults.append(rect)


func _trough(p: Vector2) -> void:
	var rect := Rect2(p-Vector2(1.51,0.53),Vector2(3.02,1.06))
	if not _clear(rect,0.15):
		return
	_reserve(rect)
	vaults.append(rect)
	var lip := _on(p,0.68)
	batch.box(lip-Y*0.51,Vector3(2.96,0.96,1.02),SLATE)
	batch.box(lip,Vector3(2.67,0.04,0.85),Color("435450"))
	for s: float in [-1,1]:
		batch.box(lip+X*1.41*s,Vector3(0.16,0.23,0.85),SLATE)
		batch.box(lip+Z*0.46*s,Vector3(2.98,0.25,0.16),SLATE)


# A runner stone and apple press at the top of the orchard. Both sides
# of the horse beam stay passable, with stock hurdles sheltering the turn.
func _fruit_press() -> void:
	var p := Vector2(-148,141.5)
	var base := _on(p)
	var bed := Rect2(p,Vector2.ZERO).grow(1.91)
	if not _clear(bed,0.22):
		return
	_reserve(bed)
	# Align the breaks in both field fences with the mill's cart entrance.
	var access := Rect2(-146,142.3,12.5,3.4)
	_index(access)
	footprints.append(access)
	courts.append({"rect":access,"style":"barn"})
	paving.append(Rect2(-152,139,7,6))
	batch.cylinder(base,1.96,1.28,SLATE)
	batch.cylinder(base+Y*0.61,1.64,0.15,OAK)
	batch.cylinder(base+Y*1.39,0.17,2.71,OAK)
	var axle := Basis(Z,PI/2)
	var stone := base+Y*1.59+X*1.07
	batch.cylinder(stone,0.92,0.64,LIME.darkened(0.23),axle)
	batch.cylinder(stone,0.29,0.76,IRON,axle)
	batch.box(base+Y*1.59,Vector3(3.87,0.21,0.24),PINE)
	batch.beam(base+Y*2.49,stone,0.16,OAK)
	for i in 12:
		var offset := Vector3(-0.81+sin(i*3.71)*0.38,0.76,(i-5.5)*0.19)
		batch.rock(base+offset,Vector3(0.27,0.27,0.3),HAY if i%3==0 else CLAY)


# The east works strip locomotives for spares. A boiler still hangs in
# the shear legs. Both shores of the ballast are open to foot traffic.
func _boiler_yard() -> void:
	var p := Vector2(222,-51)
	var bed := Rect2(p-Vector2(1.98,4.26),Vector2(3.96,8.52))
	if not _clear(bed):
		return
	_reserve(bed)
	paving.append(Rect2(216,-57,10,13))
	var steel := Color("32413e")
	var rust := Color("90472c")
	var boiler := _on(p,2.07)
	var axle := Basis(X,PI/2)
	batch.box(boiler-Y*1.92,Vector3(3.9,1.18,8.48),SLATE.darkened(0.21))
	batch.cylinder(boiler,1.28,7.33,steel,axle)
	for i in 5:
		batch.cylinder(boiler+Z*(i-2)*1.78,1.34,0.17,rust if i==2 else IRON.darkened(0.49),axle)
	var firebox := boiler-Z*3.09
	batch.box(firebox,Vector3(3.12,3.17,2.13),rust)
	batch.cylinder(boiler+Z*3.71,1.08,0.28,IRON.darkened(0.69),axle)
	for i in 3:
		for j in range(-2,3):
			batch.cylinder(boiler+Vector3(j*0.33,(i-1)*0.41,3.89),0.116,0.17,PINE.darkened(0.29),axle)
	var funnel := boiler+Z*2.71
	batch.cylinder(funnel+Y*1.84,0.43,1.66,steel)
	batch.cylinder(funnel+Y*2.66,0.56,0.27,IRON)
	batch.cylinder(funnel+Y*2.8,0.38,0.09,IRON.darkened(0.82))
	var head := boiler+Y*3.91-Z*0.68
	batch.box(head,Vector3(5.2,0.45,0.5),OAK)
	for side: float in [-1,1]:
		var joint := head+X*side*1.77
		for z: float in [-1,1]:
			batch.beam(joint+Y*0.26,joint+Z*z*1.74-Y*5.36,0.32,OAK)
		batch.box(joint,Vector3(0.52,0.61,0.69),IRON)
		batch.beam(head,boiler+X*side*1.31-Z*0.68,0.105,IRON)
		batch.beam(boiler+Vector3(side*1.31,0.23,3.57),boiler+Vector3(side*1.31,0.23,-2.1),0.134,rust)
	_sleepers(Vector2(219,-43))


# A signal cabin fitted precisely between the diverging tracks and the
# uphill access road. Broken glazing reveals the bank of point levers.
func _points_cabin() -> void:
	var p := Vector2(-146,-93.6)
	var plinth := Rect2(p-Vector2(2.51,1.12),Vector2(5.02,2.24))
	if not _clear(plinth,0.43):
		return
	_reserve(plinth)
	buildings.append({"rect":plinth,"style":"freight"})
	var base := _on(p)
	var green := Color("375449")
	batch.box(base+Y*0.23,Vector3(5.01,1.86,2.22),CLAY.darkened(0.27))
	batch.box(base+Y*1.43,Vector3(5.03,0.62,2.25),green)
	batch.box(base+Y*1.77,Vector3(5.43,0.17,2.49),LIME)
	batch.box(base+Y*2.39-Z,Vector3(4.88,1.27,0.12),IRON.darkened(0.49))
	for i in 6:
		var foot := base+Vector3(i*0.94-2.35,1.68,1.04)
		if i!=3:
			batch.box(foot+Y*0.62,Vector3(0.14,1.33,0.17),green)
		if i<5:
			var tip := foot+Vector3(0.48,0.95,-0.43 if i%2 else -1.02)
			batch.beam(foot+Vector3(0.45,0,-0.76),tip,0.093,IRON)
			batch.cylinder(tip,0.11,0.26,CLAY if i%2 else LIME)
	batch.gable(base+Y*3.41,Vector3(5.81,0.96,3.19),green.darkened(0.31))
	batch.box(base+Y*3.91,Vector3(5.96,0.14,0.19),IRON)
	_signal(Vector2(-141.3,-94))


# Low breastworks use local salvage. Each short bay checks its own footing,
# so a gate, driveway or trench can cut across the line without a solid gap.
func _sill(a: Vector2, b: Vector2, material: int) -> void:
	var count := maxi(2,roundi(a.distance_to(b)/1.07))
	var step := (b-a)/count
	var front := step.orthogonal().normalized()
	var spin := Basis(Vector3.UP,-step.angle())
	var strips: Array[Rect2] = []
	for i in count:
		var left := a+step*i
		var right := left+step
		var area := Rect2(left,step).abs().grow(0.38)
		if not _verge_clear(area,0.54):
			continue
		var p := left.lerp(right,0.5)
		var wear := sin(p.x*5.2+p.y*1.8)
		var rise := 0.55+wear*0.1
		var lean := spin*Basis(Vector3.BACK,atan2(ground.height_at(right)-ground.height_at(left),step.length()))
		# Thin slices leave the inside of a slant open to walking and vaults.
		for j in 2:
			strips.append(Rect2(left+step*0.5*j,step*0.5).abs().grow(0.31))
		var timber := OAK.darkened(0.21+wear*0.14)
		if material==MASONRY:
			batch.box(_on(p,rise*0.5-0.09),Vector3(step.length()+0.02,rise+0.32,0.71),SLATE,lean)
			for j in 2:
				var q := p+step*(j-0.5)*0.51
				batch.rock(_on(q,rise),Vector3(0.76,0.58,0.79),CLAY.lerp(SLATE,0.5+wear*0.27),lean)
		else:
			for j in 3:
				batch.box(_on(p,j*0.22+0.024),Vector3(step.length()+0.01,0.23,0.63),timber.lightened(j*0.05),lean)
			if material==BALLAST:
				batch.beam(_on(p-front*0.31,0.68),_on(p+front*0.32,0.68),0.21,IRON)
			elif i%2==0:
				var stake := p+front*0.36
				batch.beam(_on(stake,-0.13),_on(stake+front*0.1,0.78+wear*0.18),0.137,PINE)
		var sack := Color("bcaa80").darkened(0.12+wear*0.12)
		for j in (1 if wear < -0.45 or i==0 else 2):
			var q := p+step*(j*0.17+wear*0.07)
			var base := rise+0.30 if material==MASONRY else 0.79
			batch.sandbag(_on(q,base+j*0.29),Vector3(1.17,0.39,0.69),sack,lean*Basis(Vector3.UP,wear*0.27))
	for strip in strips:
		_reserve(strip)
		vaults.append(strip)


func _gate(p: Vector2, road: Vector2) -> void:
	var base := Rect2(p,Vector2.ZERO).grow(0.81)
	if not _verge_clear(base):
		return
	_reserve(base)
	var rot := Basis(Vector3.UP,-road.angle())
	var booth := _on(p)
	var paint := Color("355347") if p.x>0 else OAK
	batch.box(booth+rot.y*0.49,Vector3(1.56,1.66,1.56),paint,rot)
	batch.box(booth+rot.y*1.76,Vector3(1.47,0.96,1.46),IRON.darkened(0.55),rot)
	batch.box(booth+rot.y*1.32,Vector3(1.76,0.12,1.76),PINE,rot)
	batch.box(booth+rot.x*0.79+rot.y*0.91,Vector3(0.06,0.39,0.97),LIME,rot)
	batch.box(booth+rot.x*0.83+rot.y*0.91,Vector3(0.04,0.14,0.78),CLAY,rot)
	for x: int in [-1,1]:
		for z: int in [-1,1]:
			batch.box(booth+rot*Vector3(x*0.72,1.75,z*0.72),Vector3(0.13,1.01,0.14),PINE,rot)
	batch.gable(booth+rot.y*2.51,Vector3(2.03,0.65,2.07),paint.darkened(0.12),rot)
	batch.box(booth+rot.y*2.83,Vector3(2.16,0.14,0.18),IRON,rot)
	var hinge := booth+rot*Vector3(0.9,1.04,0.5)
	batch.cylinder(hinge,0.28,0.54,IRON,rot*Basis(Vector3.RIGHT,PI*0.5))
	var lift := (rot.x*0.57+rot.y).normalized()*0.39
	for i in 10:
		batch.beam(hinge+lift*i,hinge+lift*(i+1),0.22,CLAY if i%2 else LIME)


# Follow the ground section by section. Gaps in farm hedges alternate so
# players can cut through a field without a straight sight line to the next.
func _boundary(start: Vector2, axis: Vector2, count: int, stone := false) -> void:
	var along := axis.abs()
	var across := along.orthogonal().abs()
	var rot := Basis(Vector3.UP,-axis.angle())
	for i in count:
		if i == (count >> 1) and count > 5:
			continue
		var p := start + axis*(4.0*i + 2.0)
		var size := along*3.9 + across*(0.64 if stone else 1.0)
		var rect := Rect2(p-size/2,size)
		if not _clear(rect,0.06):
			continue
		_reserve(rect)
		hedges.append(rect)
		vaults.append(rect)
		var wear := sin(p.x*1.77+p.y*0.24)
		var height := 0.8+wear*0.18
		if stone:
			for side: float in [-1,1]:
				var q := p+axis*side
				var end := q+axis*side
				var cap := height+0.08*side
				batch.beam(_on(p,cap*0.5-0.15),_on(end,cap*0.5-0.15),0.58,SLATE)
				for j in 4:
					var stone_p := p.lerp(end,(j+0.5)*0.25)
					var stone_y := cap+0.09*cos(j*1.7+wear)
					var spin := rot*Basis(Vector3.UP,sin(j*4.3+wear))
					batch.rock(_on(stone_p,stone_y-0.27),Vector3(0.92,0.83,0.75),Color("9c896a"),spin)
			if wear>0.13:
				batch.box(_on(p,0.49),Vector3(0.69,1.39,0.65),Color("ad9474"))
		else:
			# A split rail under a hedgerow is exposed where shell fragments
			# have stripped it. Follow the ditch instead of six equal shrubs.
			batch.beam(_on(p-axis*1.99,0.45),_on(p+axis*1.99,0.39),0.21,OAK)
			var n := 4+absi(hash(p))%3
			for j in n:
				var phase := p.x*0.64+p.y*1.73+j*2.16
				var q := p+axis*(4*(j+0.5)/n-2+0.09*sin(phase))+across*sin(phase)*0.16
				var spin := rot*Basis(Vector3.UP,phase)
				var tint := Color("8f8a39").lerp(Color("3c4e24"),0.51+0.42*sin(phase*0.36))
				if j==0 or (wear>0.61 and j==2):
					batch.beam(_on(q,-0.2),_on(q+axis*0.13,0.91+wear*0.18),0.135,OAK)
				if wear<0.59 or j%3==0:
					var size_m := 1.06+0.38*cos(phase)
					batch.rock(_on(q,0.33+wear*0.11),Vector3(1.37,size_m,1.09),tint,spin)
				else:
					batch.rock(_on(q,0.11),Vector3(0.93,0.55,0.78),SLATE.lerp(OAK,0.45),spin)
				batch.tuft(_on(q+across*wear*0.57),Vector3(0.84,height+0.31,0.71),tint,spin)


func _grove(origin: Vector2, width: int, depth: int, gap: float) -> void:
	var local := sin(origin.x*1.82+origin.y*0.49)
	var bend := local*0.21
	var mid := Vector2(width-1,depth-1)*gap*0.5
	for x in width:
		for z in depth:
			if (x*7+z*3+roundi(local*6.0))%11==5:
				continue
			var offset := Vector2(sin(x*7.79+z*4.2),cos(x*3.5-z*6.71))*0.82
			var row := Vector2(x+0.36*(z%2),z)*gap-mid
			_tree(origin+mid+row.rotated(bend)+offset,false)


func _poplars(origin: Vector2, axis: Vector2, count: int) -> void:
	for i in count:
		var age := origin.x*0.14+origin.y*0.28+i*3.55
		var p := origin+axis*(i*5.2+sin(age)*0.92)+axis.orthogonal()*cos(age*0.64)*0.55
		_tree(p,true)


func _tree(p: Vector2, tall: bool) -> void:
	var base := Rect2(p,Vector2.ZERO).grow(0.25)
	if not _clear(base.grow(1.65)):
		return
	_reserve(base)
	footprints.append(base.grow(1.5))
	orchards.append(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)
	var tone := rng.randf()
	var h := 5.7+tone*1.32 if tall else 2.1+tone*1.47
	var broken := rng.randf()<0.21
	var bark := OAK.darkened(0.43 if broken else 0.17)
	var crown := h*rng.randf_range(0.57,0.86) if broken else h
	var leaves := Color("5a762e").lerp(Color("cca335"),tone)
	var split := _on(p,crown)+Vector3(rng.randf_range(-0.2,0.23),0,rng.randf_range(-0.22,0.23))
	batch.beam(_on(p,-0.15),split,0.39,bark)
	for i in 4:
		var windfall := p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.44,1.43)
		batch.tuft(_on(windfall),Vector3(1.34,0.63,1.04),leaves.darkened(0.28),Basis(Vector3.UP,i*1.8))
		if not tall:
			batch.rock(_on(windfall,0.07),Vector3.ONE*0.19,CLAY)
	if tall and not broken:
		# Keep the avenue planted in rows, but break the repeated crown silhouette.
		var girth := rng.randf_range(1.76,2.41)
		var lean := Vector3(rng.randf_range(-0.14,0.17),0,0.13)
		var axis := Basis.from_euler(Vector3(lean.z,tone*TAU,-lean.x))
		batch.rock(split-Vector3.UP*1.16,Vector3(girth,h,girth*0.91),leaves.darkened(0.26),axis)
		batch.rock(split+axis.y,Vector3(girth*0.75,4.21,girth*0.69),leaves,axis)
		for branch in rng.randi_range(2,4):
			var fork := Vector3.RIGHT.rotated(Vector3.UP,branch*2.4+tone*TAU)
			var limb := split+fork*0.71-Vector3.UP*rng.randf_range(0.35,2.38)
			var size := Vector3(1.31,rng.randf_range(2.13,3.65),1.26)
			batch.rock(limb,size,leaves.darkened(rng.randf_range(0.08,0.26)),Basis(fork.cross(Vector3.UP),-0.28))
		return
	if broken:
		var dir := Vector2.from_angle(rng.randf()*TAU)
		var heel := _on(p+dir*0.48,0.22)
		var end := _on(p+dir*2.38,0.13)
		batch.beam(heel,end,0.29,bark)
		batch.beam(heel.lerp(end,0.64),_on(p+dir*2.63+dir.orthogonal(),0.12),0.16,OAK)
	for j in rng.randi_range(3,6):
		var angle := j*2.4+tone*4.5
		var elbow := _on(p).lerp(split,rng.randf_range(0.47,0.84))
		var outward := Vector3.RIGHT.rotated(Vector3.UP,angle)
		var twig := elbow+outward*rng.randf_range(0.66,1.31)+Vector3.UP*rng.randf_range(0.39,1.17)
		var tip := twig+outward.rotated(Vector3.UP,0.78)*0.46+Vector3.UP*0.51
		batch.beam(elbow,twig,0.17,bark)
		batch.beam(twig,tip,0.088,bark)
		if broken:
			continue
		var tint := leaves.darkened(rng.randf_range(0.02,0.27))
		var ball := Vector3(2.3,1.72,2.16)*rng.randf_range(0.76,1.21)
		batch.rock(twig,ball,tint,Basis(Vector3.UP,angle))
		batch.rock(tip,ball*0.72,leaves,Basis(Vector3.UP,angle+1.3))
		if j%2 == 0:
			batch.rock(twig+outward*0.86+Vector3.UP*0.35,Vector3.ONE*0.24,CLAY)


func _sheaf(p: Vector2) -> void:
	var base := Rect2(p,Vector2.ZERO).grow(1.34)
	if not _clear(base):
		return
	_reserve(base)
	var tint := HAY.lerp(PINE,0.4+sin(p.x)*0.38)
	var h := 1.34+0.31*cos(p.y+p.x)
	batch.cylinder(_on(p,h*0.5-0.16),1.34,h+0.32,tint)
	batch.cylinder(_on(p,h-0.29),1.38,0.11,OAK)
	batch.cone(_on(p,h+0.73),1.52,1.63,tint.lightened(0.16))
	batch.cylinder(_on(p,h+1.28),0.083,1.04,OAK)
	for i in 7:
		var outward := Vector2.from_angle(i*2.4+p.y)
		var head := _on(p+outward*1.32,0.11)
		batch.tuft(head,Vector3(1.22,h*0.77,1.12),tint.darkened(0.17),Basis(Vector3.UP,i))


# The same carts used in the wheat fields are tipped and packed with
# earth at the bridge and town. A broken axle leaves a recognisable wheel.
func _wagon(x: float, z: float, wreck := false) -> void:
	var p := Vector2(x,z)
	var rect := Rect2(p-Vector2(1.76,1.1),Vector2(3.52,2.2))
	if not _clear(rect,0.9):
		return
	_reserve(rect)
	var centre := _on(p,0.59 if wreck else 0.71)
	var timber := OAK.darkened(0.46) if wreck else PINE
	var frame := Basis(Vector3.UP,0.115*sin(z+x))*Basis(Vector3.RIGHT,0.51 if wreck else 0.0)
	batch.box(centre,Vector3(3.37,0.21,1.7),timber,frame)
	for side: float in [-1,1]:
		for j in 3:
			var rail := centre + frame*Vector3(0,0.24+j*0.29,0.8*side)
			batch.box(rail,Vector3(3.42,0.23,0.13),timber,frame)
		for axle: float in [-1,1]:
			var wheel := centre + frame*Vector3(axle*1.13,-0.08,side)
			var bearing := frame*Basis(Vector3.RIGHT,PI/2)
			if wreck and side>0:
				if axle>0:
					continue
				wheel = _on(p+Vector2(-0.53,1.35),0.13)
				bearing = Basis(Vector3.RIGHT,0.12)
			batch.cylinder(wheel,0.61,0.19,IRON,bearing)
			batch.cylinder(wheel,0.47,0.21,OAK,bearing)
			batch.cylinder(wheel,0.13,0.33,SLATE,bearing)
	if wreck:
		for i in 7:
			var sack := centre+Vector3((i%4-1.5)*0.83,0.58+floorf(i/4.0)*0.33,0.23)
			batch.sandbag(sack,Vector3(1.05,0.54,0.8),Color("ad9468"),Basis(Vector3.UP,0.38*sin(x+i)))
		for i in 3:
			var lost := p+Vector2(0.5+0.46*i,1.15+sin(x+i)*0.48)
			batch.sandbag(_on(lost,0.13),Vector3(0.85,0.33,0.63),Color("bfa27c"),Basis(Vector3.UP,i*1.3))
	else:
		for i in 3:
			batch.cylinder(centre+Vector3(i-1,0.69,0),0.47,1.18,HAY)


func _well(x: float, z: float) -> void:
	var p := Vector2(x,z)
	var rect := Rect2(p,Vector2.ZERO).grow(1.26)
	if not _clear(rect):
		return
	_reserve(rect)
	batch.cylinder(_on(p,0.24),1.15,1.26,SLATE)
	batch.cylinder(_on(p,0.94),1.28,0.17,LIME)
	batch.cylinder(_on(p,1.03),0.97,0.04,IRON)
	for side: float in [-1,1]:
		batch.box(_on(p+E*side,1.63),Vector3(0.19,2.08,0.19),OAK)
	batch.beam(_on(p-W*1.23,1.96),_on(p+W*1.42,1.96),0.13,OAK)
	batch.cylinder(_on(p,1.55),0.026,0.82,PINE)
	batch.gable(_on(p,2.91),Vector3(3.23,0.94,2.68),CLAY)
	batch.cylinder(_on(p+S,1.26),0.24,0.49,PINE)


func _stall(p: Vector2, cloth: Color, collapsed := false) -> void:
	var size := Vector2(4.6,1.48 if collapsed else 2.4)
	var rect := Rect2(p-size*0.5,size)
	if not _clear(rect):
		return
	_reserve(rect)
	buildings.append({"rect":rect,"style":"market"})
	batch.box(_on(p,0.20),Vector3(4.45,1.43,size.y-0.13),OAK)
	if collapsed:
		# The counter survives as low cover. Its broken rafters slope into
		# the spilled baskets instead of supporting another striped awning.
		vaults.append(rect)
		var hinge := _on(p,1.01)
		var tilt := Basis.from_euler(Vector3(0.11,sin(p.x)*0.067,0.08))
		for i in 7:
			var center := hinge+tilt.x*(i-3)*0.59
			var timber := PINE.darkened(0.31+0.28*cos(i+p.y))
			batch.box(center,Vector3(0.22,0.19,1.56),timber,tilt)
			if sin(i*2.26+p.x)>0.05:
				batch.box(center+tilt.y*0.109,Vector3(0.59,0.064,1.43),cloth.darkened(0.34),tilt)
			var fallen := p+Vector2(i*0.39-1.2,1.43+0.38*cos(i*5.7))
			batch.rock(_on(fallen,0.085),Vector3(0.29,0.23,0.31),CLAY if i%2 else HAY)
		batch.box(hinge+tilt.y*0.18,Vector3(4.34,0.21,0.2),OAK,tilt)
		return
	for x: float in [-1.95,1.95]:
		for z: float in [-0.97,0.97]:
			batch.box(_on(p,1.42)+Vector3(x,0,z),Vector3(0.13,2.68,0.13),PINE)
	_kit.awning(_on(p,2.43),4.95,3.09,cloth,false)
	for i in 3:
		var q := _on(p,1.05)+Vector3.RIGHT*((i-1)*1.36)
		batch.box(q,Vector3(1.27,0.33,1.92),PINE)
		for j in 5:
			batch.rock(q+Vector3(0.25*sin(j*2.8),0.19,0.35*(j-2)),Vector3(0.65,0.45,0.59),CLAY if i%2 else HAY)


func _grave(p: Vector2) -> void:
	var rect := Rect2(p-Vector2(0.54,1.22),Vector2(1.08,2.44))
	if not _clear(rect):
		return
	_index(rect)
	footprints.append(rect)
	blockers.append(Rect2(p+N,Vector2.ZERO).grow(0.18))
	batch.box(_on(p,-0.16),Vector3(1.08,0.53,2.44),SLATE)
	var tilt := Basis(Vector3.BACK,0.1*cos(p.x*2.39+p.y))
	var foot := _on(p+N)
	var tint := LIME.lerp(SLATE,0.34+0.29*cos(p.y))
	if sin(p.x+p.y*0.32)<-0.44:
		batch.box(foot+tilt.y*0.21,Vector3(0.55,0.89,0.41),tint,tilt)
		batch.box(_on(p,0.28),Vector3(0.77,0.31,1.26),tint, Basis(Vector3.UP,0.27))
	else:
		batch.box(foot+tilt.y*0.75,Vector3(0.24,1.92,0.24),tint,tilt)
		batch.box(foot+tilt.y*1.24,Vector3(1.05,0.23,0.26),tint,tilt)


func _sleepers(p: Vector2) -> void:
	var rows := 4 if sin(p.x*2.39-p.y)>0.31 else 5
	var height := rows*0.29-0.25
	if not _stack(p,Vector2(4.72,2.16),height):
		return
	var base := _on(p)
	for j in rows:
		for k in 3:
			var wear := sin(j*3.38+k*5.34+p.x)
			var tint := OAK.lerp(PINE,0.4+wear*0.28)
			var tie := base+Vector3(wear*0.08,j*0.29-0.12,(k-1)*0.69)
			batch.box(tie,Vector3(4.46+wear*0.15,0.28,0.64),tint,Basis(Vector3.UP,wear*0.012))
	for side: float in [-1,1]:
		batch.box(base+Vector3(side*1.44,height*0.5-0.21,0),Vector3(0.12,height+0.45,2.13),IRON)


func _signal(p: Vector2) -> void:
	var rect := Rect2(p,Vector2.ZERO).grow(0.18)
	if not _clear(rect):
		return
	_reserve(rect)
	batch.cylinder(_on(p,2.1),0.17,4.2,IRON)
	batch.cylinder(_on(p,3.1),0.18,1.45,LIME)
	batch.box(_on(p+E,3.98),Vector3(2.4,0.47,0.14),CLAY)
	batch.box(_on(p+E,3.98),Vector3(2.22,0.14,0.17),LIME)
	batch.cylinder(_on(p,4.03),0.34,0.44,IRON,Basis(Vector3.RIGHT,PI/2))
	batch.cylinder(_on(p,4.03),0.20,0.46,CLAY,Basis(Vector3.RIGHT,PI/2))
