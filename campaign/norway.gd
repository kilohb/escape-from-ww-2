extends "res://campaign/districts.gd"

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const IRON := Color("31414a")
const PINE := Color("6f4831")
const OAK := Color("bd8d52")
const PAINT := Color("ce652d")
const RED := Color("b13f29")
const ICE := Color("dce6eb")
enum { BAGS, STONE, PLANKS }

## The coast has three distinct approaches. Fish racks and sheds feed into
## the village, a bare saddle leads to the pass, ore sidings lead to the port.
const ORE_LINE := Rect2(216,-183,10,116)
var _service_yards: Array[Vector2] = []


func _init() -> void:
	footprints.append(ORE_LINE)


func layout() -> void:
	_village()
	_saddle()
	_railhead()
	_timber_line()
	_fence(Vector2(125,217))
	_skip(Vector2(215,-5))
	_snow_passes()
	_passages()


# Only intact plots are passed in. The pile feet, timber stacks and
# retaining skirts all end at the solid edge of the surveyed footprint.
func _custom_house(rect: Rect2, style: String, front: Vector2, variant: int) -> bool:
	var p := rect.get_center()
	var width := absf(rect.size.dot(front.orthogonal()))
	if width < 6.1:
		return false
	var woods := style=="lodge" and width>7 and (p.y<0 or variant%3==0)
	var fish := style=="rorbu" and width>8 and p.y>160
	if style=="wharf" and p.y>130:
		fish = p.x< -200 or p.x>200
	var ore := style=="wharf" and p.x>80 and p.y<115 and (width>12 or p.y>90 or p.y> -140 and variant%3==1)
	if not woods and not fish and not ore:
		return false
	# One processor serves a cluster of cottages and stores. Keep two
	# sorting bins out of the same yard even if the frontage is split.
	for other in _service_yards:
		if other.distance_to(p)<(52 if ore else 40):
			return false
	_service_yards.append(p)
	_kit.foundation(rect,front,variant,ground)
	if woods:
		_stabbur()
	elif fish:
		_smokehouse()
	else:
		_ore_hopper()
	return true


# Timber store on short stone feet. Split billets fill the space below
# the projecting grain loft. The pulley hangs clear of the hatch.
func _stabbur() -> void:
	var w := _kit._w
	var d := _kit._d
	var z := d*0.5
	var timber := PINE.lerp(RED,0.15+0.12*(_kit._v%5))
	_kit._box(0,1,0,w-0.35,1.44,d-0.34,PINE.darkened(0.35))
	for side: float in [-1,1]:
		for x: float in [-0.44,0.0,0.44]:
			_kit._box(x*w,1,side*(z-0.37),0.58,1.47,0.68,IRON)
			_kit._box(x*w,1.58,side*(z-0.37),0.88,0.22,0.94,_kit.STONE)
		for i in 4:
			_kit._box(0,0.57+0.27*i,side*(z-0.12),w*0.79,0.2,0.16,PINE.lerp(OAK,0.21*(i%3)))
	_kit._box(0,1.8,0,w+0.12,0.27,d+0.19,PINE)
	_kit._box(0,3.13,0,w,2.46,d,timber)
	for side: float in [-1,1]:
		for i in 5:
			_kit._box(side*(w*0.5-0.12),2.1+i*0.5,0,0.31,0.26,d+0.25,OAK)
		_kit._box(side*w*0.31,3.31,z,1.02,0.81,0.14,_kit.TRIM)
		_kit._box(side*w*0.31,3.31,z+0.07,0.84,0.66,0.09,IRON)
	_kit._box(0,2.99,z,1.68,2.08,0.14,PINE)
	_kit._box(0,2.99,z+0.1,2.42,0.15,0.09,OAK,Basis(Z,0.91))
	_kit._pitch(4.35,minf(3.4,w*0.37),timber,IRON,true,w<10)
	_kit._box(0,4.19,z+0.32,0.23,0.23,1.11,PINE)
	_kit._box(0,3.67,z+0.81,0.066,0.97,0.066,IRON)


# A low salting room shares one long wall with a taller brick smoking
# kiln. Keep the wall below each pitched roof continuous into the snow.
func _smokehouse() -> void:
	var w := _kit._w
	var d := _kit._d
	var side := -1.0 if _kit._v%2 else 1.0
	var tower := clampf(w*0.32,2.46,3.7)
	var x := (w-tower)*0.5*side
	var hall := -tower*0.5*side
	var wall := RED.lerp(PINE,0.19*(_kit._v%4))
	var h := 4.7+0.26*(_kit._v%5)
	var slope := 0.78/d
	var pitch := Basis(X,atan(slope))
	_kit._box(hall,1.86,0,w-tower,3.12,d,wall,Basis(X,Y,Z-Y*slope))
	_kit._box(hall,0.56,0,w-tower+0.08,0.51,d+0.08,PINE)
	_kit._box(hall,1.68,d*0.5,2.24,2.56,0.11,IRON)
	_kit._box(hall,1.95,-d*0.5,w-tower-1.1,1.06,0.13,IRON)
	_kit._box(hall,1.38,-d*0.5,w-tower-0.84,0.17,0.31,OAK)
	for sign_x: float in [-1,1]:
		_kit._box(hall+sign_x*1.16,1.68,d*0.5+0.03,0.14,2.68,0.15,OAK)
		_kit._box(hall+sign_x*0.51,1.72,d*0.5+0.1,2.37,0.14,0.09,PINE,Basis(Z,sign_x*1.12))
		_kit._box(hall+sign_x*(w-tower)*0.16,1.95,-d*0.5,0.12,1.04,0.19,OAK)
		_kit._box(-side*w*0.5,1.85,sign_x*d*0.23,0.12,1.13,d*0.28,IRON)
		_kit._box(-side*w*0.5,1.25,sign_x*d*0.23,0.31,0.17,d*0.32,ICE)
	_kit._box(hall,3.42,0,w-tower+0.34,0.24,d+0.57,IRON,pitch)
	_kit._box(hall,3.61+0.52*slope,-0.52,w-tower+0.31,0.2,d-0.53,ICE,pitch)
	_kit._box(x,h*0.5,0,tower,h,d,_kit.BRICK.darkened(0.2))
	_kit._box(x,1.09,d*0.5,tower*0.62,1.57,0.2,IRON)
	_kit._box(x,3.29,d*0.5,0.24,0.25,1.91,PINE)
	_kit._box(x,2.87,d*0.5+0.38,0.17,1.12,0.18,OAK,Basis(X,0.77))
	for i in 3:
		_kit._box(x,h-0.46-i*0.33,0,tower+0.14,0.17,d+0.12,IRON)
	var cap := _kit._origin+_kit._frame.x*x+Y*h
	batch.hip(cap+Y*0.63,Vector3(d+0.45,1.31,tower+0.34),ICE,_kit._frame*Basis(Y,PI/2))
	for i in 1+_kit._v%2:
		var flue := cap+_kit._frame.z*d*(0.16-i*0.32)
		batch.cylinder(flue+Y*1.22,0.29,2.44,IRON)
		batch.cone(flue+Y*2.48,0.49,0.47,OAK)


# A retaining bin with a raised open hopper at one end and a separate
# motor casing on the lower end. Both present a solid face at street level.
func _ore_hopper() -> void:
	var w := _kit._w
	var d := _kit._d
	var side := -1.0 if _kit._v%2 else 1.0
	var span := minf(w*0.6,6.3)
	var bin := side*(w-span)*0.5
	var motor := -side*span*0.5
	var h := 5.16+0.41*(_kit._v%5)
	_kit._box(0,1.27,0,w,2.04,d,_kit.STONE)
	_kit._box(0,2.27,0,w+0.22,0.23,d+0.17,IRON)
	_kit._box(motor,3,0,w-span,1.47,d,Color("49656a"))
	_kit._box(motor,3.8,0,w-span+0.11,0.21,d+0.28,ICE)
	_kit._box(motor,1.54,d*0.5,(w-span)*0.71,2.39,0.14,IRON)
	var casing := _kit._origin+_kit._frame.x*motor+Y*4.34
	batch.cylinder(casing,0.67,d*0.64,PAINT,_kit._frame*Basis(X,PI/2))
	for i in 4:
		var t := (i+0.5)*0.25
		_kit._box(bin,2.37+t*(h-2.37),0,span*(0.38+0.58*t),(h-2.37)*0.26,d*(0.54+0.43*t),PINE.lerp(PAINT,t*0.53))
	for s: float in [-1,1]:
		batch.cylinder(casing+_kit._frame.z*d*0.18*s,0.72,0.16,IRON,_kit._frame*Basis(X,PI/2))
		_kit._box(motor,3.07,s*d*0.5,(w-span)*0.83,0.8,0.13,IRON)
		_kit._box(motor,3.07,s*d*0.5,0.15,0.8,0.21,OAK)
		_kit._box(bin+s*(span*0.5-0.18),h*0.5,0,0.34,h,d+0.07,IRON)
		_kit._box(bin,h,s*(d*0.5-0.14),span,0.98,0.26,PAINT)
		_kit._box(bin,h+0.54,s*(d*0.5-0.14),span,0.13,0.28,ICE)
		_kit._box(bin+s*(span*0.5-0.09),h,0,0.35,0.96,d-0.46,IRON)
	var pile := _kit._origin+_kit._frame.x*bin+Y*h
	batch.rock(pile,Vector3(span-0.33,1.84,d-0.54),IRON,_kit._frame)
	batch.rock(pile+Y*0.64,Vector3(span*0.64,0.74,d*0.68),ICE,_kit._frame)
	# Feed belt cuts diagonally across the roof from the drive to the bin.
	var belt := pile+Y*1.04+_kit._frame.z*d*0.28
	batch.beam(casing+Y*0.44,belt,0.56,IRON)
	batch.beam(casing+Y*0.77,belt+Y*0.33,0.15,PAINT)
	batch.beam(belt,belt-Y*1.56,0.25,OAK)


# The inspection booths link the customs road, railway and mountain pass.
func _inspection(p: Vector2, arm: Vector2, damaged := false) -> void:
	var area := Rect2(p-Vector2(0.94,0.97),Vector2(1.88,1.94))
	if not _verge_clear(area):
		return
	_reserve(area)
	var frame := Basis(Y, -arm.angle())
	var base := _on(p)
	var paint := PINE if damaged else RED.darkened(0.24)
	batch.box(base-Y*0.22,Vector3(1.94,0.81,1.94),IRON)
	batch.box(base+Y*0.78,Vector3(1.83,1.34,1.87),paint)
	batch.box(base+Y*1.97,Vector3(1.69,1.1,1.76),Color("223942"))
	for a: float in [-1,1]:
		for b: float in [-1,1]:
			batch.box(base+Vector3(a*0.84,1.99,b*0.87),Vector3(0.17,1.19,0.16),OAK)
	var roof := base+Y*2.62
	var slope := frame*Basis(Z,-0.11)
	batch.box(roof,Vector3(2.44,0.24,2.35),IRON,slope)
	batch.box(roof+slope.y*0.18,Vector3(2.39,0.19,2.26),ICE,slope)
	var hinge := base+frame*Vector3(1.07,1.07,0.57)
	batch.box(hinge,Vector3(0.42,0.57,0.43),IRON)
	# Skew the raised boom so it stays readable at the scout's pitch.
	var tip := hinge+frame.x*3.4-frame.z*1.94+Y*3.72
	for stripe in (3 if damaged else 8):
		batch.beam(hinge.lerp(tip,stripe/8.0),hinge.lerp(tip,(stripe+1)/8.0),0.21,RED if stripe%2 else ICE)
	batch.cylinder(roof+Y*0.45,0.22,0.52,IRON)
	batch.cylinder(roof+Y*0.83,0.18,0.29,PAINT)


func _passages() -> void:
	# Behind the wharves, one narrow covered approach from the train
	# crossing and an open gap to the east for a second way off the quay.
	_inspection(Vector2(253,194),Vector2.DOWN)
	_inspection(Vector2(192,135),Vector2.RIGHT)
	_skip(Vector2(295,158))
	_cargo(Vector2(280,145))
	_timber(Vector2(302,181))
	_bank([[263,145],[274,145],[279,151]],BAGS)
	_bank([[291,145],[298,145],[302,153],[302,159]],STONE)
	_bank([[297,164],[300,170],[300,177]],BAGS)
	_bank([[283,175],[286,177],[284,184],[278,188]],PLANKS)
	_bank([[273,193],[268,193],[265,188]],BAGS)
	_bank([[254,194],[260,194],[264,187],[264,182]],BAGS)
	_bank([[248,194],[244,194],[240,191],[237,191]],PLANKS)
	_bank([[285,189],[291,185],[290,179]],BAGS)
	_bank([[299,189],[299,195],[294,201],[282,202]],STONE)
	_bank([[283,150],[284,160],[278,164]],PLANKS)
	_bank([[202,198],[197,198],[194,202]],BAGS)
	_bank([[208,191],[204,191],[201,187],[198,181]],STONE)
	_bank([[177,188],[171,188],[170,182]],PLANKS)
	_bank([[170,215],[172,210],[175,208]],BAGS)
	_skip(Vector2(211,192))
	_skip(Vector2(158,205))
	_bank([[273,204],[267,206],[266,212]],PLANKS)
	# The main river crossing opens onto a staggered series of snow
	# berms. Alternate sides so the old shed track remains useful.
	_bank([[86,151],[95,151],[99,147],[100,137]],BAGS)
	_bank([[101,166],[106,165],[114,161]],STONE)
	_bank([[109,146],[110,140],[103,135]],STONE)
	_skip(Vector2(117,163))
	_cargo(Vector2(161,151))
	_skip(Vector2(178,134))
	_skip(Vector2(213,132))
	_bank([[120,142],[122,136],[134,133]],PLANKS)
	_bank([[136,156],[142,151],[149,151]],BAGS)
	_bank([[165,134],[172,134],[175,128]],STONE)
	_bank([[193,134],[188,131],[186,128]],BAGS)
	_bank([[206,149],[213,149],[218,152]],PLANKS)
	_bank([[201,132],[205,135],[211,135]],PLANKS)
	# Coal dust and broken skips mark the climb to the sorting yard.
	for p in [Vector2(274,181),Vector2(221,132),Vector2(202,98),Vector2(222,75),
			Vector2(156,44),Vector2(216,24),Vector2(164,-22),Vector2(241,-92),Vector2(230,-163)]:
		_skip(p)
	_bank([[212,119],[205,116],[205,109]],STONE)
	_bank([[189,102],[191,94],[187,89]],PLANKS)
	_bank([[221,85],[226,78],[236,78]],BAGS)
	_bank([[229,38],[230,50],[234,57]],STONE)
	_bank([[189,9],[201,9],[209,3]],PLANKS)
	_bank([[246,-9],[245,-4],[237,0]],BAGS)
	_bank([[169,-94],[176,-97],[186,-95]],STONE)
	_bank([[299,-184],[301,-190],[298,-198]],PLANKS)
	_bank([[271,-243],[265,-243],[261,-248]],BAGS)
	# Keep the centre of each loading court open between its return walls.
	_bank([[224,97],[231,98],[232,101]],PLANKS)
	_bank([[239,110],[238,117],[234,120]],BAGS)
	_bank([[213,154],[216,157],[220,157]],STONE)
	_bank([[334,-198],[339,-195],[342,-195]],BAGS)
	_bank([[365,-199],[370,-203],[370,-208]],PLANKS)
	batch.flush(self)
	# Inland the army has adapted drystone walls above the fish yards
	# and patched up the loggers' hauling lane with rough cut timber.
	_inspection(Vector2(-238,-65),Vector2.DOWN,true)
	_bank([[-291,233],[-283,231],[-278,226]],PLANKS)
	_bank([[-237,225],[-233,222],[-227,222]],BAGS)
	_bank([[-209,186],[-203,186],[-201,191]],STONE)
	_bank([[-152,174],[-147,178],[-138,178]],PLANKS)
	_bank([[-179,159],[-171,157],[-166,158]],BAGS)
	_bank([[-151,143],[-142,141],[-137,133]],STONE)
	_bank([[-106,149],[-94,153],[-88,162]],PLANKS)
	_bank([[-50,150],[-42,150],[-38,145]],STONE)
	_bank([[-54,91],[-47,86],[-42,86]],PLANKS)
	_bank([[-21,74],[-18,79],[-10,79]],STONE)
	_bank([[-155,6],[-150,11],[-151,21]],STONE)
	_bank([[-300,134],[-299,126],[-303,119]],PLANKS)
	_bank([[-271,-51],[-260,-51],[-256,-45]],STONE)
	_bank([[-236,-66],[-229,-66],[-225,-71]],BAGS)
	_bank([[-199,-54],[-192,-54],[-184,-60]],PLANKS)
	_bank([[-182,-116],[-181,-124],[-188,-129]],STONE)
	_bank([[-120,-176],[-113,-176],[-108,-171]],PLANKS)
	_bank([[-83,-161],[-83,-155],[-88,-149]],BAGS)
	_bank([[-76,-126],[-65,-124],[-57,-127]],PLANKS)
	_bank([[-48,-139],[-42,-141],[-33,-141]],STONE)
	_bank([[-3,-125],[4,-126],[7,-118]],BAGS)
	_bank([[42,-140],[55,-140],[63,-146]],STONE)
	_bank([[21,-226],[31,-226],[35,-230]],PLANKS)
	_bank([[56,-244],[62,-249],[74,-247]],STONE)
	_bank([[-148,-257],[-143,-254],[-140,-251]],STONE)
	_bank([[-126,-254],[-118,-253],[-115,-250]],PLANKS)
	_bank([[-298,-88],[-290,-85],[-289,-81]],PLANKS)
	_bank([[-247,-42],[-241,-46],[-235,-47]],BAGS)
	_timber(Vector2(-232,-44))
	_bank([[-224,-45],[-228,-47],[-226,-50]],PLANKS)
	batch.flush(self)


# Build only the spans that actually fit, then reserve their collision in
# short strips along the slope. Neighbouring bends can share the same join.
func _bank(path: Array, kind: int) -> void:
	var walls: Array[Rect2] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(path)
	var face := Color("56616a")
	var last_post := Vector2.INF
	for leg in range(1,path.size()):
		var a := Terrain.point(path[leg-1])
		var b := Terrain.point(path[leg])
		var axis := a.direction_to(b)
		var side := axis.orthogonal()
		var frame := Basis(Y,-axis.angle())
		var count := ceili(a.distance_to(b)/2.5)
		var stride := a.distance_to(b)/count
		for i in count:
			var start := a+axis*stride*i
			var end := start+axis*stride
			if not _verge_clear(Rect2(start,end-start).abs().grow(0.39),0.68):
				continue
			var slices := 1 if is_zero_approx(axis.x*axis.y) else ceili(stride/0.74)
			var step := axis*stride/slices
			for k in slices:
				walls.append(Rect2(start+step*k,step).abs().grow(0.34))
			var h := rng.randf_range(0.79,1.05)
			if kind == PLANKS:
				for edge: Vector2 in [start,end]:
					if last_post.is_equal_approx(edge):
						continue
					batch.beam(_on(edge,-0.21),_on(edge,h+0.27),0.23,PINE)
					last_post = edge
				for plank in 4:
					var board := start+side*0.17
					var run := stride*rng.randf_range(0.53,0.85) if plank==3 and rng.randf()<0.43 else stride
					var rise := 0.09+plank*0.26
					batch.beam(_on(board,rise),_on(board+axis*run,rise),0.28,PINE.lerp(OAK,rng.randf()*0.51))
					if plank==3:
						batch.beam(_on(board,rise+0.16),_on(board+axis*run,rise+0.16),0.12,ICE)
			for j in 3:
				var p := start+axis*stride*((j+0.5)/3.0)
				var skew := frame*Basis(Y,rng.randf_range(-0.19,0.19))
				if kind == BAGS:
					for row in 3:
						var offset := axis*(0.14 if row==1 else 0.0)
						var tint := Color("857654").darkened(rng.randf()*0.32)
						var q := _on(p+offset,0.11+row*0.316)
						batch.sandbag(q,Vector3(stride*0.39,0.46,0.79),tint,skew)
						if row==2 and rng.randf()<0.72:
							batch.rock(q+Y*0.19,Vector3(0.86,0.18,0.74),ICE,skew)
				elif kind == STONE:
					var course := h+rng.randf_range(-0.18,0.12)
					batch.rock(_on(p,0.19),Vector3(1.34,1.03,0.97),face.darkened(rng.randf()*0.28),skew)
					batch.rock(_on(p,course-0.28),Vector3(1.1,0.64,0.81),face,skew)
					batch.rock(_on(p,course-0.05),Vector3(1.14,0.41,0.86),ICE,skew)
				var drift := p+side*rng.randf_range(0.18,0.52)
				batch.rock(_on(drift,0.09),Vector3(1.49,rng.randf_range(0.43,1.05),1.12),ICE,skew)
	for wall in walls:
		_reserve(wall)
		vaults.append(wall)


# A derailed ore skip on its side. Coal trails down the snow from the
# broken rim. The fragments remain walkable and the shell can be vaulted.
func _skip(p: Vector2) -> void:
	var size := Vector2(2.75,1.36)
	var area := Rect2(p-size*0.5,size)
	if not _verge_clear(area,0.87):
		return
	_reserve(area)
	vaults.append(area)
	var side := 1.0 if absi(hash(p))%2 else -1.0
	var shell := Basis(X,-side*1.32)
	var base := _on(p,0.56)
	var rim := base+shell.y*0.5
	var rust := PAINT.lerp(PINE,0.63)
	batch.box(base-shell.y*0.4,Vector3(2.6,0.19,1.2),IRON,shell)
	for sign_x: float in [-1,1]:
		batch.box(base+shell.x*sign_x*1.27,Vector3(0.15,0.86,1.23),rust,shell)
		batch.box(base+shell.z*sign_x*0.54,Vector3(2.52,0.94,0.17),rust,shell)
		batch.box(rim+shell.z*sign_x*0.54,Vector3(2.64,0.12,0.21),IRON,shell)
		var axle := base+shell.x*sign_x*0.83-shell.y*0.57
		for z: float in [-0.47,0.47]:
			batch.cylinder(axle+shell.z*z,0.28,0.18,IRON,shell*Basis(X,PI/2))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)
	for i in 26:
		var q := p+Vector2(rng.randfn(0,0.88),-side*rng.randf_range(0.45,3.4))
		var scale_m := rng.randf_range(0.19,0.73)
		batch.rock(_on(q,0.033),Vector3(scale_m,0.26,scale_m*0.75),IRON,Basis(Y,i*0.81))


func _snow_passes() -> void:
	# Between the coast and the timber line the road winds behind short
	# avalanche fences. Leave the hairpins open on their downhill side.
	_bank([[-342,95],[-338,91],[-335,83]],PLANKS)
	_bank([[-351,70],[-354,63],[-353,58]],STONE)
	_bank([[-350,36],[-347,31],[-340,29]],PLANKS)
	for at: Vector2 in [Vector2(-324,21),Vector2(-316,-5),Vector2(-258,-119),Vector2(-237,-132),
			Vector2(-243,-175),Vector2(-212,-202),Vector2(296,-117),Vector2(282,-143),
			Vector2(264,-192),Vector2(288,-208),Vector2(258,-236)]:
		_snow_fence(at,Vector2.DOWN)
	for at: Vector2 in [Vector2(-311,41),Vector2(-294,106),Vector2(-269,69),
			Vector2(-229,-245),Vector2(-187,-261),Vector2(-147,-275),Vector2(-119,-257),
			Vector2(-110,124),Vector2(-78,138),Vector2(-8,144),Vector2(113,-253),
			Vector2(163,-267),Vector2(204,-263),Vector2(271,-224),Vector2(327,-112),
			Vector2(313,43),Vector2(337,98)]:
		_snow_fence(at,Vector2.RIGHT)
	_waypost(Vector2(-105,129),Vector2(-91,102),RED)
	_waypost(Vector2(-315,-48),Vector2(-290,-49),RED)
	_waypost(Vector2(-255,-143),Vector2(-289,-166),RED)
	_waypost(Vector2(-179,-259),Vector2(-149,-262),RED)
	_waypost(Vector2(267,-243),Vector2(277,-204),PAINT)
	_waypost(Vector2(334,-101),Vector2(315,-126),PAINT)
	_waypost(Vector2(300,106),Vector2(247,139),PAINT)
	_house(-301,55,9,6,"ruin",Vector2.RIGHT)
	_snapped_sledge()
	# Deflect the slide above the hairpin. A breach leads to the sledge
	# and a second lane skirts the wall on the valley side.
	_bank([[-301,74],[-295,79],[-291,81],[-287,80]],PLANKS)
	_bank([[-280,77],[-274,78],[-269,76]],PLANKS)
	_bank([[-310,81],[-306,85],[-300,90]],STONE)
	_bank([[-287,96],[-284,94],[-279,94]],BAGS)
	_waypost(Vector2(-299,86),Vector2(-282,89),RED)
	_bank([[-268,70],[-264,71],[-260,69],[-257,65]],STONE)
	_house(-278,93,12,7,"lodge")
	_house(-230,-132,8,6,"lodge",Vector2.LEFT)
	_house(-111,-269,13,6,"ruin")
	_house(270,-146,9,6,"wharf",Vector2.RIGHT)
	_house(298,-190,8,7,"ruin")
	for at: Vector2 in [Vector2(-317,81),Vector2(-327,61),Vector2(-352,28),
			Vector2(-223,-168),Vector2(-239,-118),Vector2(-150,-282),Vector2(290,-135),
			Vector2(259,-214),Vector2(266,-156),Vector2(325,54)]:
		_timber(at)
	batch.flush(self)


# A timber sledge has slid out of the pass. One runner is snapped and
# the poles fan out towards the road. Its exposed low side is vaultable.
func _snapped_sledge() -> void:
	for p: Vector2 in [Vector2(-293,72),Vector2(-289,70),Vector2(-295,76),Vector2(-286,75)]:
		if not _claim(p,5.8,1.58):
			continue
		vaults.append(blockers.back())
		for side: float in [-1,1]:
			var left := _on(p+Vector2(-2.8,side*0.67),0.13)
			var right := _on(p+Vector2(2.1,side*0.67),0.13)
			batch.beam(left,right,0.22,PINE)
			batch.beam(right,right+Vector3(0.7,0.56,side*0.18),0.21,RED)
			batch.beam(left+X*0.4,left+X*0.42+Y*(1.42 if side<0 else 0.53),0.2,RED)
		for i in 4:
			var q := p+Vector2(i*1.4-2.24,0)
			batch.beam(_on(q-Vector2.DOWN*0.8,0.3),_on(q+Vector2.DOWN*0.8,0.3),0.23,OAK)
		for i in 4:
			var a := p+Vector2(-2.8+i*0.14,i*0.36-0.53)
			var b := p+Vector2(2.7-i*0.26,i*0.45-0.66)
			var h := 0.61+0.19*sin(PI*i/3)
			batch.beam(_on(a,h),_on(b,h),0.39,PINE)
			batch.beam(_on(a,h+0.21),_on(b,h+0.21),0.12,ICE)
		for i in 3:
			var a := p+Vector2(i*2.2-2.15,1.35)
			var b := a+Vector2(2.64-i*1.83,1.1+0.84*i)
			batch.beam(_on(a,0.05),_on(b,0.08),0.2,OAK)
		break


func _snow_fence(p: Vector2, axis: Vector2) -> void:
	var broken := absi(hash(p))%4
	for part in 4:
		if part==broken:
			continue
		var c := p+axis*(part-1.5)*2.96
		var size := axis*2.90+axis.orthogonal().abs()*0.62
		var area := Rect2(c-size/2,size)
		if not _clear(area,0.03):
			continue
		_reserve(area)
		vaults.append(area)
		var edge := c-axis*1.45
		var end := c+axis*1.45
		for anchor: Vector2 in [edge,end]:
			var tip := _on(anchor,1.26)
			batch.beam(_on(anchor,-0.18),tip,0.145,PINE)
			batch.beam(_on(anchor,0.96),tip,0.16,RED)
		for i in 3:
			var h := 0.19+i*0.31
			var left := _on(edge,h)
			var right := _on(end,h)
			if i>0 and part+1==broken:
				right = left.lerp(right,1.0-i*0.26)-Y*0.41
			batch.beam(left,right,0.218,PINE if i!=1 else OAK)
			if i==2:
				batch.beam(left+Y*0.124,right+Y*0.124,0.14,ICE)
		for i in 4:
			var drift := edge+axis*(0.4+i*0.69)+axis.orthogonal()*0.31
			batch.rock(_on(drift,0.11),Vector3(1.19,0.52+0.21*sin(p.x+i),1.04),ICE,Basis(Y,i))


func _village() -> void:
	# Follow the boat sheds east from the landing stage into two offset
	# alleys. The old beachfront is accessible from either end of the quay.
	_block(Rect2(-307,207,52,26), "wharf", "NSW",15,7)
	_row(Vector2(-299,254),Vector2(-271,254),"rorbu",Vector2.UP,9,6)
	_house(-261,251,6,11,"wharf",Vector2.RIGHT)
	_house(-247,241,12,6,"rorbu",Vector2.UP)
	_house(-232,235,7,9,"wharf",Vector2.LEFT)
	_house(-218,238,10,6,"rorbu",Vector2.UP)
	_house(-205,242,8,7,"rorbu",Vector2.RIGHT)
	_block(Rect2(-244,188,28,34),"rorbu","NWE",9,6)
	_block(Rect2(-158,192,31,37),"rorbu","SEW",10,6)
	# A narrow back court behind the fish market, open to the drying lane.
	_house(-219,168,7,9,"wharf",Vector2.RIGHT)
	_house(-207,174,10,6,"rorbu")
	_house(-195,164,7,10,"lodge",Vector2.LEFT)
	_house(-181,169,11,7,"rorbu")
	_house(-169,164,6,8,"rorbu",Vector2.RIGHT)
	_house(-147,173,8,10,"wharf",Vector2.LEFT)
	_house(-133,166,11,6,"rorbu")
	_row(Vector2(-254,209),Vector2(-254,228),"wharf",Vector2.RIGHT,8,5)
	_row(Vector2(-117,198),Vector2(-117,240),"wharf",Vector2.LEFT,13,6)
	# Take the uphill alley through a salt store and its sheltered back
	# yard. Keep a second way past the broken wall towards the highway.
	_house(-192,119,9,9,"wharf",Vector2.RIGHT)
	_house(-174,114,14,7,"lodge")
	_house(-157,116,9,9,"ruin",Vector2.LEFT)
	_house(-139,115,13,7,"lodge")
	_house(-182,134,10,6,"rorbu")
	_house(-153,133,12,5.5,"wharf",Vector2.UP)
	_house(-136,130,7,11,"lodge",Vector2.LEFT)
	_house(-168,121,7,5,"lodge",Vector2.UP)
	_bank([[-190,133],[-194,136],[-200,136]],STONE)
	_bank([[-173,135],[-167,134],[-165,131],[-165,127]],PLANKS)
	_cargo(Vector2(-183,123))
	_stockfish(Vector2(-175,125))
	_fish_stall()
	_bank([[-190,176],[-187,175],[-186,173]],PLANKS)
	_bank([[-170,172],[-166,174],[-162,174]],BAGS)
	_beacon(Vector2(-202,247))
	_beacon(Vector2(-305,251))
	for point: Vector2 in [Vector2(-251,247),Vector2(-235,247),Vector2(-224,244),
			Vector2(-198,245),Vector2(-178,240),Vector2(-163,242),Vector2(-147,240),
			Vector2(-234,203),Vector2(-223,207),Vector2(-144,217),Vector2(-145,207),
			Vector2(-188,171),Vector2(-206,171),Vector2(-181,195)]:
		_stockfish(point)
	# Broken retaining fences lead inland from the western light. Gaps
	# between fish racks double as covered entries to the two yards.
	for point: Vector2 in [Vector2(-239,216),Vector2(-221,220),Vector2(-235,183),
			Vector2(-150,186),Vector2(-133,187),
			Vector2(-207,248),Vector2(-180,245),Vector2(-151,244)]:
		_fence(point)
	for point: Vector2 in [Vector2(-247,212),Vector2(-210,201),Vector2(-169,217),
			Vector2(-169,194),Vector2(-159,205),Vector2(-129,211),Vector2(-137,232)]:
		_fence(point,true)
	for point: Vector2 in [Vector2(-237,209),Vector2(-229,211),Vector2(-215,222),
			Vector2(-140,197),Vector2(-132,206),Vector2(-206,193),Vector2(-183,189),
			Vector2(-168,172),Vector2(-205,169),Vector2(-172,242),Vector2(-211,246),
			Vector2(-245,244),Vector2(-171,228),Vector2(-190,223),Vector2(-202,225)]:
		_cargo(point)
	batch.flush(self)


# A sloping waxed canvas awning over the packed ice counter. Its bare
# end faces the bend so the gap between the two houses remains legible.
func _fish_stall() -> void:
	for p: Vector2 in [Vector2(-196,174),Vector2(-194,174),Vector2(-189,175),Vector2(-168,172)]:
		if not _claim(p,7.1,2.15):
			continue
		var base := _on(p)
		var cloth := Color("2c6965")
		for x: float in [-3.28,0,3.28]:
			for z: float in [-0.9,0.9]:
				batch.beam(_on(p+Vector2(x,z),-0.16),base+Vector3(x,2.92-z*0.32,z),0.15,PINE)
		var tilt := Basis(X,0.31)
		batch.box(base+Y*2.93,Vector3(7.36,0.14,2.72),cloth,tilt)
		batch.box(base+Y*2.93+tilt.y*0.11-tilt.z*0.37,Vector3(7.28,0.1,1.89),ICE,tilt)
		for i in 8:
			var front := base+Vector3(i*0.91-3.18,2.35,1.28)
			batch.box(front,Vector3(0.91,0.33,0.1),cloth if i%2 else Color("d6c39a"))
		for i in 5:
			var q := _on(p+Vector2(1.37*(i-2),0))
			batch.box(q+Y*0.32,Vector3(1.33,1.24,1.94),PINE)
			batch.box(q+Y*0.97,Vector3(1.31,0.12,1.95),OAK)
			if i==3:
				batch.cylinder(q+Y*1.42,0.48,0.82,PINE)
				batch.cylinder(q+Y*1.75,0.5,0.09,IRON)
			else:
				batch.rock(q+Y*1.08,Vector3(1.24,0.49,1.65),ICE)
		break


func _saddle() -> void:
	# Keep the beach itself open. Buildings are staggered above the two
	# arms of the firing line, with a narrow passage up to the ice road.
	_house(-106,170,8,12,"wharf",Vector2.LEFT)
	_house(-91,164,12,7,"lodge",Vector2.UP)
	_house(-73,174,16,8,"wharf",Vector2.UP)
	_house(-56,180,8,11,"ruin",Vector2.RIGHT)
	_row(Vector2(-92,137),Vector2(-64,137),"lodge",Vector2.DOWN,10,7)
	_block(Rect2(-60,103,55,40),"lodge","WS",12,7)
	_row(Vector2(11,106),Vector2(40,106),"lodge",Vector2.UP,10,6)
	_row(Vector2(43,112),Vector2(43,143),"wharf",Vector2.LEFT,10,6)
	# Interrupt the tidal obstacles at the three boat ramps and leave a
	# continuous lateral route below the earthworks.
	_boat_ways([Vector2(-73,229),Vector2(-69,231),Vector2(-83,233),Vector2(-49,225)],true)
	for first: int in [-102,-79,-63,-47,-28,-7,14,36]:
		var stagger := sin(first)
		for i in 2+absi(first)%3:
			_tide_ramp(Vector2(first+i*3.7,236+stagger*(i*1.65-2)))
	for p: Vector2 in [Vector2(-97,182),Vector2(-62,179),Vector2(-16,178),Vector2(31,184),
			Vector2(-105,212),Vector2(-97,217),Vector2(46,227)]:
		_timber(p)
	for point: Vector2 in [Vector2(-89,186),Vector2(-52,193),Vector2(-101,224),
			Vector2(-78,228),Vector2(33,204),Vector2(39,183),Vector2(-15,203)]:
		_fence(point)
	for point: Vector2 in [Vector2(-23,176),Vector2(-58,196),Vector2(34,208),
			Vector2(33,202),Vector2(-88,226),Vector2(-15,188),Vector2(-49,212)]:
		_cargo(point)
	batch.flush(self)


# The crushed canopy stands on its own pallets. Leave the strip between
# these and the warehouse fronts clear for the footpath past the bridge.
func _loading_shelter() -> void:
	var p := Vector2(130,158)
	var bay := Rect2(p-Vector2(4,1.24),Vector2(8,2.48))
	if not _verge_clear(bay):
		return
	_reserve(bay)
	var path := Rect2(120,160,20,3)
	_index(path)
	footprints.append(path)
	for i in 5:
		var q := _on(p+Vector2((i-2)*1.56,0))
		var h := 1.46+0.17*sin(i*4.1)
		batch.box(q+Y*(h*0.5-0.23),Vector3(1.54,h+0.46,2.41),PINE.lerp(OAK,i*0.15))
		for side: float in [-1,1]:
			batch.box(q+X*side*0.51+Y*(h*0.5),Vector3(0.09,h+0.12,2.48),IRON)
		batch.box(q+Y*(h+0.09),Vector3(1.51,0.14,2.4),ICE)
	var last := Vector3.ZERO
	for i in 4:
		var foot := _on(p+Vector2(i*2.52-3.78,0))
		var head := foot+Y*(3.69 if i<2 else 2.11)
		for side: float in [-1,1]:
			batch.beam(foot+Z*side*1.11,head+Z*side*1.11,0.19,PINE)
		batch.beam(head-Z*1.42,head+Z*1.42,0.19,IRON)
		if i>0:
			var tilt := Basis(Z,atan2(head.y-last.y,head.x-last.x))
			var mid := head.lerp(last,0.5)
			var span := last.distance_to(head)
			for j in (2 if i==2 else 4):
				var sheet := mid+Z*(j-1.5)*0.73+tilt.y*0.13
				batch.box(sheet,Vector3(span,0.12,0.73),RED.darkened(j*0.14),tilt)
				if j!=1:
					batch.box(sheet+tilt.y*0.12,Vector3(span,0.15,0.7),ICE,tilt)
		last = head


# Receiving pit by the west gate, raised belt to the sorting house.
# Reserve only its two ends as cover. The belt clears the footpath below.
func _transfer_yard() -> void:
	var pit := Rect2(119,183,5.8,3.6)
	var head := Rect2(140,182,5,5.6)
	var path := Rect2(125,182,14,6)
	if _clear(pit) and _clear(head) and _clear(path):
		_reserve(pit)
		_reserve(head)
		_index(path)
		var base := _on(pit.get_center())
		var plant := _on(head.get_center())
		batch.box(base-Y*0.12,Vector3(5.72,2.46,3.52),PINE)
		batch.box(plant+Y*2.51,Vector3(5,7.56,5.6),IRON)
		batch.box(plant+Y*5.28,Vector3(5.24,2.19,5.88),RED.darkened(0.14))
		batch.box(plant+Y*6.47,Vector3(5.63,0.24,6.17),ICE)
		for i in 4:
			batch.box(plant+Vector3(i*1.16-1.74,5.56,2.96),Vector3(0.91,0.88,0.12),IRON)
		for i in 9:
			var ore := base+Vector3(i%3*1.55-1.55,1.26+sin(i*2.1)*0.25,floori(i/3.0)-1)
			batch.rock(ore,Vector3(2.12,1.59,1.35),IRON.lightened(i*0.016))
		var start := base+Vector3(2.43,3.49,0)
		var end := plant+Vector3(-2.39,5.48,0)
		var tilt := Basis(Z,atan2(end.y-start.y,end.x-start.x))
		var mid := start.lerp(end,0.5)
		var span := end.distance_to(start)
		batch.box(mid,Vector3(span,0.36,1.77),IRON,tilt)
		for s: float in [-1,1]:
			batch.box(base+Z*s*1.66+Y*1.21,Vector3(5.88,1.05,0.26),PINE)
			batch.box(base+Z*s*1.66+Y*1.78,Vector3(5.89,0.12,0.26),ICE)
			batch.beam(base+Z*s*0.83+X*1.2,start+Z*s*0.83,0.27,PAINT)
			batch.beam(start+Z*s*0.83,end+Z*s*0.83,0.18,PAINT)
			batch.beam(start+Z*s*0.83+Y,end+Z*s*0.83+Y,0.15,PAINT)
			for i in 8:
				var q := start.lerp(end,i/8.0)+Z*s*0.83+Y*(i%2)
				var r := start.lerp(end,(i+1)/8.0)+Z*s*0.83+Y*(1-i%2)
				batch.beam(q,r,0.14,PAINT)
		for j in 11:
			if j not in [2,3,8]:
				var cover := start.lerp(end,(j+0.5)/11.0)+Y*1.14
				batch.box(cover,Vector3(span/11.0-0.04,0.16,1.92),ICE,tilt)
	# A dogleg past the pit or a direct run under the open span. Preserve
	# the truck turning lane south of the belt and the passage to the tracks.
	_house(113,175,9,7,"wharf",Vector2.DOWN)
	_house(108,185,7,8,"rorbu",Vector2.RIGHT)
	_house(132,171,9,7,"lodge",Vector2.DOWN)
	_house(154,189,7,13,"wharf",Vector2.LEFT)
	_house(142,208,18,8,"wharf",Vector2.UP)
	_house(118,208,9,6,"ruin",Vector2.RIGHT)
	_inspection(Vector2(106,195),Vector2.RIGHT)
	_bank([[113,200],[124,200],[127,205]],PLANKS)
	var court := Rect2(101,166,58,48)
	footprints.append(court)
	courts.append({"rect":court,"style":"wharf"})


# Steam service yard. The elevated spout swings over the rail-side walk,
# with a small pump house behind the tank.
func _water_stop() -> void:
	var p := Vector2(236,-66)
	if not _claim(p,4.28,4.28):
		return
	var base := _on(p)
	batch.box(base+Y*1.82,Vector3(4.22,6.03,4.22),Color("814637"))
	batch.box(base+Y*0.08,Vector3(4.3,0.63,4.3),IRON)
	batch.box(base+Y*1.45+Z*2.14,Vector3(1.54,2.67,0.13),PINE)
	for side: float in [-1,1]:
		batch.box(base+Vector3(side*1.88,2.33,2.14),Vector3(0.36,5.15,0.29),OAK)
		batch.box(base+Vector3(side*2.13,2.83,0),Vector3(0.13,1.42,1.51),IRON)
	var tank := base+Y*6.44
	batch.cylinder(tank,2.86,3.3,Color("445e63"))
	for j in 4:
		batch.cylinder(tank+Y*(j-1.5),2.94,0.15,IRON)
	batch.cone(tank+Y*2.65,3.17,2.16,ICE)
	batch.cylinder(tank+Y*3.56,0.42,1.09,RED)
	batch.cone(tank+Y*4.28,0.61,0.47,IRON)
	var elbow := tank-Y*0.44+Z*5.82
	batch.cylinder(tank-Y*0.44+Z*4.16,0.23,3.37,PAINT,Basis(X,PI*0.5))
	batch.cylinder(elbow-Y*0.69,0.27,1.8,IRON)
	batch.beam(tank+Y*1.36+Z*2.81,elbow,0.11,IRON)
	_bank([[247,-64],[253,-64],[255,-67]],STONE)


# The feed table follows the forest road into the mill. Each roller rests
# on a sleeper set into the slope. The band saw itself is solid machinery.
func _log_deck() -> void:
	var saw := Rect2(-74.8,-197.6,3.4,3.2)
	var table := Rect2(-85,-197,10.2,2)
	if not _clear(saw) or not _clear(table):
		return
	_reserve(saw)
	_reserve(table)
	vaults.append(table)
	var base := _on(saw.get_center())
	batch.box(base+Y*0.49,Vector3(3.36,1.72,3.17),IRON)
	batch.box(base+Y*2.12,Vector3(1.83,3.31,1.25),RED)
	var wheel := base+Vector3(0,2.79,0.81)
	batch.cylinder(wheel,1.26,0.39,IRON,Basis(X,PI*0.5))
	batch.cylinder(wheel+Z*0.15,1.03,0.21,PINE,Basis(X,PI*0.5))
	for i in 4:
		batch.box(wheel+Z*0.28,Vector3(2.14,0.12,0.12),PAINT,Basis(Z,PI*i*0.25))
	batch.cylinder(wheel+Z*0.39,0.29,0.39,IRON,Basis(X,PI*0.5))
	for j in 9:
		var q := _on(Vector2(-84.4+j*1.12,-196))
		batch.box(q+Y*0.15,Vector3(1.11,1.12,1.87),PINE)
		batch.cylinder(q+Y*0.76,0.19,1.95,IRON,Basis(X,PI*0.5))
		if j%2 == 0:
			batch.box(q+Y*0.75-Z*0.88,Vector3(0.31,0.66,0.23),PAINT)
	var start := _on(Vector2(-82,-196),1.36)
	var end := _on(Vector2(-74.8,-196),1.36)
	var axis := Basis(Z,PI*0.5+atan2(end.y-start.y,end.x-start.x))
	batch.cylinder(start.lerp(end,0.5),0.41,start.distance_to(end),PINE,axis)
	batch.cylinder(start,0.35,0.09,OAK,axis)
	_bank([[-83,-201],[-76,-201],[-73,-204]],PLANKS)


func _railhead() -> void:
	# The same vermilion loading frames reappear at the dock, near the
	# level crossing and again at the sorting sheds 200 metres uphill.
	for point: Vector2 in [Vector2(179,218),Vector2(179,205),Vector2(199,154),
			Vector2(148,44),Vector2(148,24),Vector2(148,-8)]:
		_gantry(point)
	_ropeway()
	_hoist()
	_bank([[229,-171],[232,-174],[232,-179]],STONE)
	_bank([[211,-182],[208,-178],[207,-172]],BAGS)
	_beacon(Vector2(270,249))
	_beacon(Vector2(186,244))
	_transfer_yard()
	_water_stop()
	_loading_shelter()
	_house(121,234,11,7,"rorbu",Vector2.UP)
	_house(136,238,7,11,"wharf",Vector2.RIGHT)
	_house(152,235,12,7,"rorbu",Vector2.UP)
	_house(165,228,8,9,"rorbu",Vector2.LEFT)
	_house(214,156,10,9,"wharf")
	_house(229,156,13,6,"wharf")
	_house(247,154,8,9,"lodge",Vector2.LEFT)
	_house(261,157,13,8,"wharf")
	_row(Vector2(115,154),Vector2(154,154),"wharf",Vector2.DOWN,11,6)
	_row(Vector2(180,154),Vector2(180,162),"wharf",Vector2.RIGHT,8,6)
	_row(Vector2(215,182),Vector2(215,191),"wharf",Vector2.RIGHT,8,6)
	_row(Vector2(129,248),Vector2(166,248),"rorbu",Vector2.UP,9,5)
	_block(Rect2(304,155,45,52),"lodge","NWE",11,7)
	# The end of the customs road opens into a boatyard. The pier-side
	# door of the workshop looks across the slip rather than at the road.
	_boat_ways([Vector2(312,225),Vector2(316,220),Vector2(311,218),Vector2(321,227)],false)
	_house(326,217,10,6,"wharf",Vector2.LEFT)
	_house(310,209,7,7,"ruin")
	_house(317,201,12,6,"lodge",Vector2.UP)
	_house(278,219,11,7,"rorbu")
	_house(291,244,13,6,"rorbu",Vector2.UP)
	_house(310,240,9,5,"wharf",Vector2.UP)
	_house(329,240,10,6,"rorbu",Vector2.UP)
	_house(337,223,9,6,"lodge")
	_timber(Vector2(319,212))
	_cargo(Vector2(306,231))
	_stockfish(Vector2(319,239))
	_bank([[310,198],[313,202],[314,205],[320,205]],STONE)
	_bank([[301,222],[305,219],[308,216],[314,216]],PLANKS)
	_bank([[297,236],[301,233],[303,229]],BAGS)
	_bank([[317,233],[324,233],[328,230]],STONE)
	_block(Rect2(126,98,39,30),"wharf","NS",12,7)
	_block(Rect2(212,82,40,44),"wharf","WE",13,8)
	_row(Vector2(263,85),Vector2(263,116),"wharf",Vector2.LEFT,11,7)
	# Sorting sheds turn their loading bays into a single crooked yard.
	_house(183,32,9,17,"wharf",Vector2.RIGHT)
	_house(192,54,18,9,"wharf",Vector2.UP)
	_house(209,43,9,15,"wharf",Vector2.LEFT)
	_house(210,23,12,8,"lodge",Vector2.UP)
	_house(241,28,8,14,"wharf",Vector2.LEFT)
	_house(248,51,13,7,"lodge",Vector2.DOWN)
	_house(268,56,10,7,"lodge",Vector2.DOWN)
	_house(281,44,8,13,"ruin",Vector2.LEFT)
	_row(Vector2(249,17),Vector2(289,17),"lodge",Vector2.UP,10,7,5)
	_block(Rect2(116,-39,25,71),"wharf","WE",14,7)
	_house(186,-77,14,8,"wharf",Vector2.DOWN)
	_house(241,-80,8,7,"lodge",Vector2.DOWN)
	_house(256,-77,17,8,"wharf",Vector2.DOWN)
	_block(Rect2(279,-70,26,66),"wharf","WE",13,7)
	_row(Vector2(196,-123),Vector2(263,-123),"lodge",Vector2.DOWN,10,7)
	_block(Rect2(174,-224,30,66),"wharf","NW",11,8)
	_block(Rect2(243,-225,22,48),"lodge","WE",10,6)
	_row(Vector2(287,-295),Vector2(322,-295),"lodge",Vector2.DOWN,10,7)
	_house(335,-303,8,16,"wharf",Vector2.RIGHT)
	_house(352,-295,14,7,"lodge")
	_house(372,-300,10,10,"lodge",Vector2.LEFT)
	_house(387,-290,12,6,"ruin")
	_block(Rect2(318,-217,66,34),"wharf","NSW",13,7)
	for point: Vector2 in [Vector2(102,185),Vector2(163,185),Vector2(187,182),
			Vector2(191,211),Vector2(207,113),Vector2(258,105),Vector2(232,36),
			Vector2(298,41),Vector2(263,228),Vector2(316,198)]:
		_fence(point,true)
	for point: Vector2 in [Vector2(122,208),Vector2(148,199),Vector2(185,234),
			Vector2(218,180),Vector2(244,188),Vector2(273,228),Vector2(283,216),
			Vector2(220,117),Vector2(244,107),Vector2(231,44),Vector2(264,49)]:
		_fence(point)
	for point: Vector2 in [Vector2(168,235),Vector2(169,228),Vector2(192,232),
			Vector2(148,183),Vector2(115,201),Vector2(151,193),Vector2(128,198),
			Vector2(149,160),Vector2(184,178),Vector2(209,178),Vector2(237,183),
			Vector2(261,191),Vector2(211,194),Vector2(275,213),Vector2(266,235),
			Vector2(268,241),Vector2(282,235),Vector2(304,211),Vector2(172,143),
			Vector2(237,103),Vector2(233,87),Vector2(274,31),Vector2(261,48),
			Vector2(203,42),Vector2(232,-84),Vector2(205,-77),Vector2(252,-75)]:
		_cargo(point)
	for point: Vector2 in [Vector2(157,227),
			Vector2(190,228),Vector2(214,178),Vector2(239,180),Vector2(255,177),
			Vector2(228,90),Vector2(235,94),Vector2(246,99),Vector2(199,29),
			Vector2(185,-74),Vector2(224,-79),Vector2(247,-73),Vector2(291,-29),
			Vector2(211,-215),Vector2(222,-211),Vector2(215,-170),Vector2(241,-165),
			Vector2(329,-202),Vector2(362,-200)]:
		_ore_bay(point)
	batch.flush(self)


func _timber_line() -> void:
	_log_deck()
	_block(Rect2(-300,-107,42,36),"lodge","SW",10,7)
	_row(Vector2(-251,-43),Vector2(-195,-43),"lodge",Vector2.UP,10,7)
	_row(Vector2(-190,-130),Vector2(-190,-80),"lodge",Vector2.RIGHT,8,6)
	_block(Rect2(-158,-266,55,23),"lodge","S",10,6)
	_block(Rect2(-317,-264,60,18),"lodge","S",11,7)
	_row(Vector2(-309,-194),Vector2(-259,-194),"wharf",Vector2.DOWN,10,7)
	_row(Vector2(-145,-202),Vector2(-105,-202),"lodge",Vector2.DOWN,8,5)
	_row(Vector2(-111,-166),Vector2(-72,-166),"lodge",Vector2.DOWN,10,6)
	_row(Vector2(-8,-204),Vector2(-8,-159),"wharf",Vector2.LEFT,14,7)
	_block(Rect2(-122,-114,52,30),"lodge","NS",11,7)
	_block(Rect2(64,-192,53,32),"wharf","SE",14,8)
	# The lake trail threads between boat sheds instead of following a wall.
	_house(-154,-37,10,7,"lodge",Vector2.RIGHT)
	_house(-164,-13,7,12,"wharf",Vector2.RIGHT)
	_house(-156,6,9,7,"rorbu",Vector2.RIGHT)
	_house(-149,26,7,10,"rorbu",Vector2.RIGHT)
	_house(-151,47,11,7,"wharf",Vector2.UP)
	_house(-158,62,8,9,"rorbu",Vector2.RIGHT)
	_row(Vector2(-302,105),Vector2(-257,105),"lodge",Vector2.DOWN,9,6)
	for point: Vector2 in [Vector2(-323,61),Vector2(-268,109),Vector2(-288,91),
			Vector2(-305,-26),Vector2(-275,-100),Vector2(-242,-114),Vector2(-221,-47),
			Vector2(-188,-103),Vector2(-181,-137),Vector2(-159,-162),Vector2(-127,-169),
			Vector2(-117,-189),Vector2(-100,-189),Vector2(-88,-174),Vector2(-87,-194),
			Vector2(-60,-210),Vector2(-46,-206),Vector2(-30,-212),Vector2(-34,-159),
			Vector2(-30,-143),Vector2(-70,-141),Vector2(-58,-140),Vector2(-18,-121)]:
		_timber(point)
	for point: Vector2 in [Vector2(-152,-9),Vector2(-151,15),Vector2(-142,37),Vector2(-147,59)]:
		_stockfish(point)
	for point: Vector2 in [Vector2(-139,-209),Vector2(-147,-219),Vector2(-119,-234),
			Vector2(-169,-246),Vector2(-83,-155),Vector2(-94,-197),Vector2(-52,-143),
			Vector2(-222,-42),Vector2(-240,-69),Vector2(-275,-71),Vector2(-273,96)]:
		_fence(point)
	batch.flush(self)


func _claim(p: Vector2, w: float, d: float) -> bool:
	var size := Vector2(w,d)
	var rect := Rect2(p-size*0.5,size)
	if not _clear(rect):
		return false
	_reserve(rect)
	return true


func _fence(p: Vector2, vertical := false) -> void:
	var axis := Vector2.DOWN if vertical else Vector2.RIGHT
	var pick := absi(hash(p))
	var boards := 2+pick%3
	var step := 2.47+(pick%7)*0.12
	var size := axis*boards*step+axis.orthogonal().abs()*0.33
	if not _claim(p,size.x,size.y):
		return
	vaults.append(blockers.back())
	for i in boards:
		var edge := p+axis*(i-boards*0.5)*step
		var a := _on(edge)
		var b := _on(edge+axis*step)
		if i==0:
			batch.box(a+Y*0.55,Vector3(0.21,1.44,0.21),PINE)
		batch.box(b+Y*0.55,Vector3(0.21,1.44,0.21),PINE)
		batch.beam(a+Y*0.46,b+Y*0.46,0.18,OAK)
		if (i+pick)%4==0:
			batch.beam(a+Y*0.97,a.lerp(b,0.62)+Y*0.38,0.19,PINE)
			batch.beam(b+Y*0.88,b.lerp(a,0.24)+Y*0.96,0.22,PINE)
		else:
			batch.beam(a+Y*0.96,b+Y*0.96,0.21,PINE)
			batch.beam(a+Y*1.1,b+Y*1.1,0.1,ICE)
			if (i+pick)%5==1:
				batch.beam(a+Y*0.14,b+Y*0.84,0.13,OAK)


func _cargo(p: Vector2) -> void:
	if not _stack(p,Vector2(3.8,2.5),1.43):
		return
	var base := _on(p)
	var lot := absi(hash(p))
	var orientation := Basis(Y,PI if lot%2 else 0.0)
	batch.box(base-Y*0.39,Vector3(3.8,1.16,2.5),PINE)
	for i in 5:
		var q := base+orientation*Vector3((i%3-1)*1.2,0.74,floori(i/3.0)*1.22-0.6)
		if (i+lot)%5<2:
			batch.cylinder(q,0.53,1.23,RED if (lot+i)%3==1 else IRON)
			for h: float in [-0.31,0.31]:
				batch.cylinder(q+Y*h,0.55,0.08,IRON)
			batch.cylinder(q+Y*0.63,0.5,0.07,ICE)
		else:
			batch.box(q,Vector3(1.17,1.19,1.19),OAK.darkened(0.12*((i+lot)%4)))
			for side: float in [-1,1]:
				batch.box(q+X*side*0.39,Vector3(0.1,1.26,1.23),PINE)
			batch.box(q+Y*0.64,Vector3(1.16,0.11,1.16),ICE if (lot+i)%3 else PINE)
	batch.box(base+orientation*Vector3(1.2,0.74,0.62),Vector3(1.11,1.31,1.1),PINE)
	batch.box(base+orientation*Vector3(1.2,1.4,0.62),Vector3(0.17,0.06,1.11),IRON)


func _stockfish(p: Vector2) -> void:
	if not _claim(p,6.4,2.5):
		return
	# Paired A-frames span the slope. Stockfish tails hang from the bars.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)
	var a := _on(p-Vector2.RIGHT*3,rng.randf_range(2.68,3.19))
	var b := _on(p+Vector2.RIGHT*3,rng.randf_range(2.48,3.16))
	batch.beam(a,b,0.22,PINE)
	batch.beam(a+Y*0.13,b+Y*0.13,0.12,ICE)
	# The old fish boxes ballast the drying rack. Fill its base so players
	# can see why they have to go round the legs of the frame.
	var stock := rng.randi_range(1,4)
	for i in 5:
		var stack := _on(p+Vector2.RIGHT*(i-2)*1.18)
		var h := rng.randf_range(0.32,0.67)
		batch.box(stack+Y*(h*0.5-0.09),Vector3(1.12,h+0.16,1.86),PINE)
		batch.box(stack+Y*h,Vector3(1.14,0.11,1.87),ICE if i!=stock else OAK)
	for side: float in [-1,1]:
		for i in 3:
			var foot := _on(p+Vector2((i-1)*3,side*1.2),-0.18)
			batch.beam(foot,a.lerp(b,i*0.5),0.17,PINE)
		var bar := Z*side*0.66 - Y*1.55
		batch.beam(a+bar,b+bar,0.13,OAK)
		for i in 10:
			if rng.randf()<0.24:
				continue
			var q := a.lerp(b,(i+0.5)*0.1)+bar
			var fish := rng.randf_range(0.48,0.84)
			batch.cone(q-Y*fish*0.5,0.155,fish,Color("dbc498").darkened(0.13*(i%3)))
			batch.cone(q+Y*0.065,0.15,0.19,Color("847258"),Basis(X,PI))


# A launch under repair on trestles at the customs yard, a second one
# stripped to its keel on the landing beach. Taper the collision at the bow.
func _boat_ways(plots: Array, wreck: bool) -> void:
	# A narrow skiff can be vaulted broadside, the harbour launch cannot.
	var widths := PackedFloat32Array([0.64,0.75,0.8,0.74,0.59,0.12] if wreck else [1.14,1.43,1.46,1.4,1.01,0.12])
	for p: Vector2 in plots:
		var half := Vector2(5.1,widths[2]+0.11)
		if not _clear(Rect2(p-half,half*2)):
			continue
		var base := _on(p,0.16 if wreck else 0.78)
		var rim := 0.73 if wreck else 1.56
		var paint := Color("76503b") if wreck else Color("195568")
		for i in 6:
			var x := i*2.0-5
			var keel := base+X*x
			var height := rim+0.12*absf(x/2.5)
			if i<5:
				var w := (widths[i]+widths[i+1])*0.5
				_reserve(Rect2(p+Vector2(x,-w),Vector2(2,w*2)))
				if wreck:
					vaults.append(blockers.back())
				batch.box(keel+X,Vector3(2.02,0.29,w*1.35),PINE)
			if not wreck and i in [1,3,4]:
				batch.beam(_on(p+Vector2(x,0),-0.6),keel,0.63,PINE)
				batch.box(keel-Y*0.12,Vector3(0.53,0.34,3.04),OAK)
			for side: float in [-1,1]:
				var edge := keel+Y*height+Z*side*widths[i]
				var foot := keel+Z*side*widths[i]*0.55
				batch.beam(foot,edge,0.2,OAK)
				if i==5 or (wreck and i in [1,2] and side>0):
					continue
				var end := edge+X*2+Z*side*(widths[i+1]-widths[i])+Y*0.12*(absf(x+2)-absf(x))/2.5
				var next := keel+X*2+Z*side*widths[i+1]*0.55
				for j in (2 if wreck else 4):
					var f := 1-j*0.24
					batch.beam(foot.lerp(edge,f),next.lerp(end,f),0.33 if wreck else 0.43,paint)
				batch.beam(edge+Y*0.23,end+Y*0.23,0.15,ICE)
		batch.box(base-X*5+Y*rim*0.52,Vector3(0.22,rim+0.33,widths[0]*2),paint)
		if wreck:
			batch.beam(base-X*3+Y*1.12,base+X*3+Z*0.62+Y*0.27,0.27,PINE)
			batch.rock(base+Y*0.2,Vector3(4.92,0.94,1.46),ICE)
		else:
			# Snow half covers the launch cradle. Keep all the treads
			# flush with the slope and the ends clear of the through road.
			for k in range(-5,5):
				var q := p+Vector2.RIGHT*k*1.64
				for side: float in [-1,1]:
					var a := q+Vector2.DOWN*side*1.18
					batch.beam(_on(a,0.03),_on(a+Vector2.RIGHT*1.64,0.03),0.18,IRON)
				batch.beam(_on(q-Vector2.DOWN*1.71),_on(q+Vector2.DOWN*1.71),0.23,PINE)
			var wheelhouse := base-X*1.4+Y*2.09
			batch.box(wheelhouse,Vector3(2.74,2.3,2.28),OAK)
			for side: float in [-1,1]:
				batch.box(wheelhouse+Z*side*1.15+Y*0.64,Vector3(2.2,0.7,0.08),IRON)
			batch.box(wheelhouse+Y*1.19,Vector3(3.12,0.19,2.59),ICE)
			batch.cylinder(base+X*0.43+Y*3.13,0.28,2.68,RED)
			batch.beam(base+X*1.15,base+X*1.15+Y*5.17,0.19,PINE)
			batch.beam(base+X*1.15+Y*5.17,base+X*4.9+Y*1.82,0.055,IRON)
		break


func _tide_ramp(p: Vector2) -> void:
	if not _claim(p,1.42,3.2):
		return
	var top := _on(p+Vector2.UP,1.65)
	for side: float in [-1,1]:
		batch.beam(_on(p+Vector2(side*0.56,-1.35),-0.22),top,0.23,PINE)
	batch.beam(_on(p+Vector2.DOWN*1.66,-0.2),top,0.4,PINE)
	batch.cylinder(top,0.32,0.24,IRON)
	batch.cylinder(top+Y*0.14,0.27,0.07,ICE)


func _beacon(p: Vector2) -> void:
	if not _claim(p,2.1,2.1):
		return
	var base := _on(p)
	batch.cylinder(base,1.08,1.54,IRON)
	for i in 5:
		batch.cylinder(base+Y*(1.2+i*0.85),0.76-i*0.057,0.85,RED if i%2==0 else ICE)
	batch.cylinder(base+Y*5.05,1.2,0.24,IRON)
	batch.cylinder(base+Y*5.95,0.66,1.58,Color("ffcf60"))
	for i in 6:
		batch.cylinder(base+Y*5.95+X.rotated(Y,i*TAU/6)*0.7,0.065,1.61,IRON)
	batch.cone(base+Y*7.11,1.05,0.83,RED)
	batch.cylinder(base+Y*7.78,0.07,1.1,IRON)


func _ropeway() -> void:
	# Keep people and the road free beneath the bucket line. The linked
	# gantries descend from the mine adit to the incoming ore sidings.
	var previous := Vector3.ZERO
	for z in [-176,-140,-85]:
		var head := _on(Vector2(221,z),13)
		for side: float in [-1,1]:
			var p := Vector2(221+side*3,z)
			var footing := Rect2(p-Vector2(0.8,1.3),Vector2(1.6,2.6))
			_reserve(footing)
			var leg := _on(p)
			var tip := head+X*side*3
			batch.box(leg,Vector3(1.6,1.65,2.6),IRON)
			for depth: float in [-1,1]:
				batch.beam(leg+Z*depth,tip+Z*depth,0.32,PAINT)
				for k in 3:
					batch.beam(leg.lerp(tip,k/3.0)+Z*depth,leg.lerp(tip,(k+1)/3.0)-Z*depth,0.15,PAINT)
		batch.box(head,Vector3(7.9,0.75,2.44),PAINT)
		batch.box(head+Y*0.44,Vector3(7.9,0.14,2.44),ICE)
		for side: float in [-1,1]:
			batch.cylinder(head+X*side*1.74-Y*0.44,0.47,0.31,IRON,Basis(Z,PI/2))
		if previous != Vector3.ZERO:
			for side: float in [-1,1]:
				var offset := X*side*1.74-Y*0.61
				var span := previous+offset
				for i in range(1,5):
					var anchor := previous.lerp(head,i/4.0)+offset-Y*1.6*sin(PI*i/4.0)
					batch.beam(span,anchor,0.092,IRON)
					span = anchor
					if i == 4 or (i % 2 == 0) == (side > 0):
						continue
					for sign_z: float in [-1,1]:
						batch.beam(anchor,anchor+Z*sign_z-Y*1.76,0.1,IRON)
					batch.box(anchor-Y*2.12,Vector3(1.7,1.03,2.29),PAINT)
					batch.box(anchor-Y*1.62,Vector3(1.68,0.13,2.25),IRON)
					if side>0:
						batch.rock(anchor-Y*1.53,Vector3(1.53,0.73,2.13),IRON)
		previous = head
	# Spilled iron ore trails downhill from the damaged line. Fragments
	# lie below ankle height, leaving both the road and gantry usable.
	var rng := RandomNumberGenerator.new()
	rng.seed = 194041
	for pile in [Vector2(219,-165),Vector2(223,-135),Vector2(219,-114),Vector2(220,-93)]:
		for i in 43:
			var q: Vector2 = pile+Vector2(rng.randfn(0,0.7),rng.randfn(0,2.6))
			var width := rng.randf_range(0.14,0.61)
			var spin := Basis(Y,rng.randf_range(-PI,PI))
			batch.rock(_on(q,0.027),Vector3(width,0.18,width*0.84),IRON.lerp(PINE,rng.randf()*0.39),spin)
	_index(ORE_LINE)


# The return cables dive down to a winding drum above the mine gate.
# Leave both gantry legs and the cart track between them accessible.
func _hoist() -> void:
	for p: Vector2 in [Vector2(230,-184),Vector2(231,-188),Vector2(211,-181),Vector2(209,-185)]:
		if not _claim(p,5.55,4.4):
			continue
		var base := _on(p)
		var drum := base+Y*2.14
		batch.box(base-Y*0.55,Vector3(5.55,2.39,4.4),IRON)
		batch.cylinder(drum,1.12,3.6,PINE,Basis(Z,PI/2))
		for i in 10:
			batch.cylinder(drum+X*(i-4.5)*0.34,1.22,0.22,IRON,Basis(Z,PI/2))
		for side: float in [-1,1]:
			var hub := drum+X*1.89*side
			batch.cylinder(hub,1.55,0.24,PAINT,Basis(Z,PI/2))
			batch.cylinder(hub+X*side*0.29,0.44,0.7,IRON,Basis(Z,PI/2))
			for z: float in [-1,1]:
				batch.beam(hub+X*side*0.31,base+X*side*2.16+Z*1.8*z,0.39,PAINT)
			var head := _on(Vector2(221,-176),12.55)+X*side*1.74
			batch.beam(drum+X*side*1.41+Z*1.03,head,0.11,IRON)
		break


func _gantry(p: Vector2) -> void:
	var feet: Array[Rect2] = []
	for side: float in [-1,1]:
		var foot := Rect2(p+Vector2(side*5.8-0.52,-1.96),Vector2(1.04,3.92))
		if not _clear(foot):
			return
		feet.append(foot)
	var head := _on(p,8.4)
	for foot in feet:
		_index(foot)
		footprints.append(foot)
		var q := foot.get_center()
		var post := _on(q)
		var h := head.y-post.y
		for side: float in [-1,1]:
			var leg := post + Z*side*1.7
			var base := q+Vector2.DOWN*side*1.7
			blockers.append(Rect2(base-Vector2(0.5,0.29),Vector2(1,0.58)))
			batch.box(leg,Vector3(1,1.34,0.58),IRON)
			batch.box(leg+Y*h*0.5,Vector3(0.36,h,0.35),PAINT)
			batch.beam(leg+Y*0.45,leg-Z*side*3.4+Y*h,0.21,PAINT)
		batch.box(post+Y*h,Vector3(1,0.47,4),IRON)
	for side: float in [-1,1]:
		var bar := head+Z*side*1.7
		batch.box(bar,Vector3(14.7,0.83,0.4),PAINT)
		batch.box(bar+Y*0.47,Vector3(14.7,0.16,0.49),ICE)
		for j in 6:
			batch.box(bar+X*(j*2.4-6),Vector3(0.16,0.84,0.52),IRON)
		batch.beam(head+Z*side*0.64,head-Y*2.13,0.06,IRON)
	batch.box(head,Vector3(2.87,1.17,3.31),IRON)
	batch.box(head+Y*0.64,Vector3(2.85,0.16,3.27),ICE)
	batch.rock(head-Y*2.38,Vector3(1.83,1.21,1.4),PAINT)


func _ore_bay(p: Vector2) -> void:
	if not _claim(p,6.6,3.6):
		return
	var base := _on(p)
	batch.box(base-Y*0.51,Vector3(6.58,1.22,3.15),PINE)
	for side: float in [-1,1]:
		batch.box(base+Z*side*1.62,Vector3(6.6,2.48,0.26),PINE)
		batch.box(base+Z*side*1.62+Y*1.3,Vector3(6.6,0.13,0.3),ICE)
		for i in 4:
			batch.box(base+Vector3(i*2-3,0,side*1.71),Vector3(0.28,2.7,0.23),IRON)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)
	var peak := rng.randi_range(-1,1)
	var fill := rng.randf_range(0.03,1.13)
	for i in 9:
		var col := i%3-1
		var h := fill+0.41-0.39*absi(peak-col)+rng.randf_range(-0.3,0.24)
		var q := base + Vector3(1.94*col,h,floori(i/3.0)-1)
		var spin := Basis(Y,rng.randf_range(-0.39,0.39))
		batch.rock(q,Vector3(2.86,2.59,1.67),IRON.lightened(0.034*(i%3)),spin)
		if col == peak and rng.randf()>0.27:
			batch.rock(q+Y*0.98,Vector3(2.01,0.91,1.13),ICE,spin)


func _timber(p: Vector2) -> void:
	if not _stack(p,Vector2(5.66,2.3),1.91):
		return
	var base := _on(p)
	# Accompany the hauling path with smaller stacks as it approaches the pass.
	for side: float in [-1,1]:
		batch.box(base+X*side*1.94-Y*0.18,Vector3(0.45,1.16,2.42),IRON)
	for row in 3:
		for col in 4-row:
			var q := base+Vector3(0.21*sin(row+col),0.66+row*0.46,(col+row*0.5-1.5)*0.57)
			var length := 5.43+0.27*sin(p.x+col*3.8+row*2.65)
			var bark := PINE.darkened(0.15+0.14*cos(p.y+col*3.8+row*2.65))
			batch.cylinder(q,0.29,length,bark,Basis(Z,PI/2))
			batch.cylinder(q,0.24,length+0.05,OAK,Basis(Z,PI/2))
			if row==2:
				batch.cylinder(q+Y*0.135,0.26,length-0.12,ICE,Basis(Z,PI/2))
