extends Node3D

## Battle lines follow the boundaries of real plots, folds of ground and road
## verges. Cut them back where the existing map needs a door, water or a lane.
const Terrain := preload("res://campaign/terrain.gd")
const METAL := Color("252627")
const IRON := Color("50433a")
const PINE := Color("675039")
const SNOW := Color("bdcbd0")
enum { FIELDSTONE, BRICK, TIMBER, WIRE }
enum { GUN, FARM_CART, COAL_CART, BOGIE }
enum { AID, SLED, TRUCK }
enum { CANVAS, PETROL, LOGS, FLOUR, BARRIER, CART, SHIELD }

var roadblocks: Array[Rect2] = []
var fires: Array[Vector3] = []
var _ground: Terrain
var _city
var _snow: bool
var _batch := preload("res://campaign/landmark_batch.gd").new()
var _rng := RandomNumberGenerator.new()
var _soot: ImageTexture


func build(data: Dictionary, ground, _landmarks, forts, city, _tramway) -> void:
	_ground = ground
	_city = city
	_snow = data.weather == "snow"
	_rng.seed = data.id.hash()
	_supply_lines(data.weather)
	_rng.seed = 11783
	match data.weather:
		"autumn": _valley()
		"snow": _fjord()
		"ash": _city_front()
	_batch.flush(self)
	_courts(city.courts)
	_traverses(forts.trenches)
	_batch.flush(self)
	_gaps(data.weather)
	if data.weather == "ash":
		_scorched_ridge()


func _valley() -> void:
	# Knocked out on the exposed bend. The east bank has a covered orchard
	# track. West of the bridge the gate and cut in the wall are offset.
	_convoy(83,9,1,true,PETROL)
	_convoy(-18,24,-1,true)
	_convoy(-98,-14,-1,false,FLOUR)
	_convoy(-193,13,1,false,BARRIER)
	_convoy(121,-8,1,false,BARRIER)
	_convoy(146,-8,1,false,CART)
	_convoy(172,-8,-1,false,SHIELD)
	_convoy(227,9,-1)
	_wreck(Vector2(-184,77),-2.87,FARM_CART)
	_wreck(Vector2(119,15),-2.13)
	_line([[58,10],[73,0],[79,-7],[79,-24],[96,-24]],FIELDSTONE)
	_line([[91,-1],[100,-1],[100,12],[112,22],[124,22]],BRICK)
	_line([[76,34],[90,24],[92,15],[98,15]],FIELDSTONE)
	_line([[-43,30],[-34,38],[-18,38],[-18,49]],FIELDSTONE)
	_line([[-41,6],[-30,14],[-16,14],[-11,9],[-11,-1]],BRICK)
	_line([[-59,19],[-51,26],[-44,26]],WIRE)
	# Sunken farm lanes open into a mill yard, a rail embankment and
	# the supply route from the western deployment fields.
	_line([[-196,79],[-186,75],[-181,74],[-178,77],[-178,85]],FIELDSTONE)
	_line([[-208,57],[-198,60],[-191,64],[-181,62]],TIMBER)
	_line([[-165,56],[-165,78],[-158,86],[-149,86]],FIELDSTONE)
	_line([[-115,100],[-115,83],[-106,70],[-85,70]],TIMBER)
	_line([[-125,55],[-107,55],[-97,44],[-97,24]],FIELDSTONE)
	_line([[-125,-62],[-100,-62],[-90,-55],[-80,-55]],TIMBER)
	_line([[-83,-29],[-83,-53],[-72,-60]],BRICK)
	_line([[-185,21],[-169,21],[-159,18],[-151,24]],WIRE)
	_line([[-208,5],[-203,-1],[-203,-18],[-193,-30]],FIELDSTONE)
	_line([[-169,-84],[-160,-84],[-153,-94],[-142,-94]],TIMBER)
	_line([[192,9],[202,9],[216,20],[216,34]],BRICK)
	_line([[136,87],[122,87],[106,99],[93,99]],FIELDSTONE)
	# A change in the crop rows must not reroll the subsequent trench cover.
	var state := _rng.state
	_valley_crofts()
	_rng.state = state


func _valley_crofts() -> void:
	# The drove between the grain fields bends from one gate to the next.
	# The defender can cover the cart track, but not both flanks through the rye.
	_valley_hurdles([[-207,34],[-209,46],[-208,52]])
	_valley_hurdles([[-180,28],[-175,32],[-173,39]])
	_valley_hurdles([[-173,47],[-173,53],[-178,58]])
	_valley_hurdles([[-149,16],[-155,27],[-157,36],[-150,39]])
	_valley_hurdles([[-155,48],[-151,57],[-143,59]])
	_valley_hurdles([[-175,76],[-170,79],[-170,87]])
	_valley_hurdles([[-110,29],[-106,34],[-108,46]])
	_line([[-234,30],[-222,38],[-224,50]],FIELDSTONE)
	_line([[-133,74],[-125,72],[-121,78],[-121,87]],TIMBER)
	# The narrow plots around the ambush ditch have offset side exits. Leave
	# the southern headlands open for the long flank into the mill.
	# Meet the standing field rails so the entrances stay open. A second
	# parallel row along this lane would trap a walker behind the stile.
	_valley_hurdles([[-206,134],[-200,139],[-199,151],[-194,150]])
	_valley_hurdles([[-194,164],[-199,168],[-200,176],[-206,178]])
	_valley_hurdles([[-176,146],[-180,151],[-181,158],[-174,161]])
	_valley_hurdles([[-143,151],[-140,166],[-135,169]])
	_valley_hurdles([[-122,191],[-101,187],[-97,174]])
	_valley_hurdles([[-87,208],[-99,211],[-103,217]])
	_line([[-179,173],[-176,179],[-163,181]],FIELDSTONE)
	_line([[-135,131],[-134,139],[-125,146]],TIMBER)
	_line([[-95,134],[-92,144],[-80,152],[-67,150]],FIELDSTONE)
	# Filter the approach to the two crossings without sealing the banks.
	_valley_hurdles([[-52,67],[-51,83],[-56,92]])
	_valley_hurdles([[-84,118],[-70,122],[-64,128]])
	_valley_hurdles([[25,116],[32,114],[38,115],[46,113]])
	_valley_hurdles([[44,137],[50,139],[55,145]])
	_valley_hurdles([[-177,-159],[-166,-156],[-161,-150]])
	_valley_hurdles([[-88,-133],[-74,-136],[-62,-130]])
	_line([[-28,-134],[-20,-138],[-18,-145]],FIELDSTONE)
	_line([[29,-115],[34,-111],[43,-111],[46,-104]],TIMBER)
	# Behind the eastern market a quiet livestock track becomes a succession
	# of short fire bays. The artillery road is exposed on alternating sides.
	_valley_hurdles([[91,-98],[102,-101],[106,-110]])
	_valley_hurdles([[132,-121],[146,-114],[149,-106]])
	_valley_hurdles([[189,101],[184,109],[186,118],[194,124]])
	_valley_hurdles([[219,91],[230,92],[234,99]])
	_valley_hurdles([[255,76],[263,69],[274,68]])
	_valley_hurdles([[99,150],[110,146],[120,146]])
	_valley_hurdles([[123,178],[123,166],[133,161],[139,161]])
	_valley_hurdles([[153,172],[164,176],[166,184]])
	_line([[76,173],[83,169],[97,171]],FIELDSTONE)
	_line([[210,134],[213,123],[219,119]],TIMBER)
	for pair in [[-180,59],[-156,44],[-129,52],[-211,97],[-196,154],[-177,170],[-129,194],
			[-85,106],[-57,100],[46,132],[127,164],[182,124],[216,100],[104,-94],[-105,-137]]:
		_valley_stook(Terrain.point(pair))


# Narrow boards are laid on an old split-rail fence. A blast has torn out
# some of the upper boards. The low rail stays solid and vaultable underneath.
func _valley_hurdles(points: Array) -> void:
	var strips: Array[Rect2] = []
	var timber := Color("875e39").lerp(PINE,_rng.randf())
	var last := Vector2.INF
	for i in range(1,points.size()):
		var a := Terrain.point(points[i-1])
		var b := Terrain.point(points[i])
		var axis := a.direction_to(b)
		var side := axis.orthogonal()
		var count := maxi(1,roundi(a.distance_to(b)/_rng.randf_range(2.43,3.79)))
		for j in count:
			var left := a.lerp(b,float(j)/count)
			var right := a.lerp(b,float(j+1)/count)
			var span := left.distance_to(right)
			if not _city._clear(Rect2(left,right-left).abs().grow(0.35),1.5):
				continue
			# Keep the corner free up to the rail, even on a diagonal.
			var slices := 1 if axis.x*axis.y == 0 else ceili(span/0.48)
			for n in slices:
				var p := left.lerp(right,float(n)/slices)
				var q := left.lerp(right,float(n+1)/slices)
				strips.append(Rect2(p,q-p).abs().grow(0.145))
			var broken := _rng.randf() < 0.42
			var height := _rng.randf_range(0.89,1.13)
			var wood := timber.darkened(_rng.randf_range(0.0,0.48 if broken else 0.15))
			if not last.is_equal_approx(left):
				_batch.beam(_on(left,-0.1),_on(left,height+0.38),0.23,wood)
				_batch.box(_on(left,height+0.21),Vector3(0.27,0.17,0.27),IRON)
			last = right
			_batch.beam(_on(right,-0.12),_on(right+side*0.12,height+0.16),0.19,wood)
			_batch.beam(_on(left,0.31),_on(right,0.36),0.145,wood)
			if broken:
				var split := left.lerp(right,_rng.randf_range(0.24,0.64))
				_batch.beam(_on(left,height),_on(split,0.68),0.14,wood)
				_batch.beam(_on(right,height),_on(split+side*0.33,0.09),0.14,wood)
			else:
				_batch.beam(_on(left,height),_on(right,height-0.08),0.145,wood)
				if j == 0:
					_batch.beam(_on(left,0.27),_on(right,height),0.16,wood.lightened(0.12))
			var stakes := ceili(span/0.51)
			for k in stakes:
				var pos := left.lerp(right,(k+0.39)/stakes)
				var spin := Basis(Vector3.UP,_rng.randf_range(-PI,PI))
				var bush := Color("565827").lerp(Color("aa792d"),_rng.randf())
				if broken or _rng.randf()<0.36:
					var top := _on(pos+axis*_rng.randf_range(-0.16,0.16),height*_rng.randf_range(0.47,1.25))
					_batch.beam(_on(pos,0.03),top,0.18,wood.lightened(_rng.randf_range(0.03,0.19)))
				var root := pos+side*_rng.randf_range(-0.63,0.63)
				_batch.tuft(_on(root),Vector3(1.18,_rng.randf_range(0.28,0.96),1.35),bush,spin)
				if _rng.randf()<0.33:
					_batch.rock(_on(root,0.18),Vector3(0.76,0.76,0.92),bush.darkened(0.29),spin)
	for strip in strips:
		_city._reserve(strip)
		_city.vaults.append(strip)
		_city.hedges.append(strip)


# Grain sheaves tied upright around a pole, sometimes burnt on the road side.
func _valley_stook(p: Vector2) -> void:
	var base := Rect2(p,Vector2.ZERO).grow(0.89)
	if not _city._clear(base,1.2):
		return
	_city._reserve(base)
	var height := _rng.randf_range(2.13,2.66)
	var ash := _rng.randf()<0.43
	var straw := Color("be873d") if not ash else Color("775332")
	var lean := Vector2.from_angle(p.x*2.72+p.y)*0.21
	_batch.beam(_on(p,-0.2),_on(p+lean,height+0.34),0.13,PINE)
	for i in 9:
		var dir := Vector2.from_angle(i*TAU/9+lean.angle())
		var foot := _on(p+dir*(0.77+0.09*sin(p.x+i*2.3)),-0.18)
		var crown := _on(p+dir*0.23+lean,height*_rng.randf_range(0.84,1.11))
		var colour := straw.lightened(_rng.randf_range(0.0,0.19))
		if ash and i < 5:
			colour = colour.darkened(0.61)
			crown.y -= _rng.randf_range(0.14,0.81)
		var bundle := Basis(Quaternion(Vector3.UP,foot.direction_to(crown)))
		_batch.cylinder((foot+crown)*0.5,0.33,foot.distance_to(crown),colour,bundle)
		_batch.cylinder(foot.lerp(crown,0.62),0.34,0.095,PINE,bundle)
		_batch.tuft(crown-bundle.y*0.31,Vector3(1.13,0.71,1.27),colour,bundle)
		_batch.tuft(_on(p+dir*_rng.randf_range(1.1,1.76)),Vector3(1.52,0.57,1.44),colour.darkened(0.22))


func _fjord() -> void:
	_convoy(-23,158,-1,true,LOGS)
	_convoy(174,142,1,true)
	_convoy(-183,150,1,false,SHIELD)
	_convoy(-254,-58,-1,false,LOGS)
	_convoy(49,-133,1,false,BARRIER)
	_convoy(139,-111,-1)
	_wreck(Vector2(-28,222),-1.12)
	_wreck(Vector2(222,164.5),-0.34)
	_wreck(Vector2(355,238),-2.35)
	_wreck(Vector2(-115,231),-1.93,FARM_CART)
	# Beachheads. Exposed gaps in the wire line lead past different
	# flanks of the gun pits. Leave space for a push off the strand.
	_line([[-70,235],[-60,231],[-49,231],[-43,235]],WIRE)
	_line([[-42,231],[-42,225],[-44,223]],TIMBER)
	_line([[-29,216],[-26,211],[-21,210]],WIRE)
	_line([[-26,238],[-18,236],[-13,232],[-2,232]],TIMBER)
	_line([[-42,213],[-47,209],[-47,196],[-56,190],[-68,190]],TIMBER)
	_line([[-28,205],[-18,205],[-7,196],[2,196]],FIELDSTONE)
	_line([[-15,177],[-24,184],[-42,184],[-48,179]],WIRE)
	_line([[-207,238],[-215,231],[-225,231],[-229,221]],TIMBER)
	_line([[-195,239],[-188,237],[-182,237],[-181,242]],FIELDSTONE)
	_line([[-168,233],[-151,228],[-145,220]],WIRE)
	# Western cove: shelter along the net sheds or take the low
	# stone return towards the end of the continuous trench.
	_line([[-137,242],[-124,242],[-116,238]],WIRE)
	_line([[-108,237],[-104,230],[-96,230]],TIMBER)
	_line([[-109,224],[-110,217],[-115,213],[-115,196]],FIELDSTONE)
	_line([[-94,205],[-90,210],[-87,218],[-78,218],[-74,222]],WIRE)
	_line([[227,245],[236,242],[240,235],[248,235]],WIRE)
	_line([[266,233],[276,233],[283,225],[283,211]],TIMBER)
	# Eastern landing: a shattered gate above the tide line. Its
	# breach faces the rock spur between the quay and AA headland.
	_line([[319,252],[331,255],[340,254],[343,250]],WIRE)
	_line([[352,254],[360,257],[370,252],[377,252]],WIRE)
	_line([[334,239],[341,239],[347,244],[352,244]],TIMBER)
	_line([[362,247],[362,239],[356,235],[356,224]],FIELDSTONE)
	_line([[344,227],[352,220],[352,211],[363,207]],TIMBER)
	_line([[363,185],[377,181],[384,170],[397,170]],WIRE)
	_line([[349,161],[361,161],[368,154],[379,154]],FIELDSTONE)
	_line([[334,130],[340,121],[340,112]],TIMBER)
	# Sawmill log screens and ice road retaining walls.
	_line([[-100,-168],[-81,-168],[-70,-159],[-70,-146]],TIMBER)
	_line([[-27,-145],[-27,-156],[-14,-164],[1,-164]],TIMBER)
	_line([[-245,-48],[-235,-48],[-228,-43],[-209,-43]],FIELDSTONE)
	_line([[-161,140],[-153,129],[-153,114],[-142,108]],FIELDSTONE)
	_line([[98,170],[118,170],[127,163],[142,163]],TIMBER)
	_line([[220,181],[224,176],[227,176]],WIRE)
	_line([[230,179],[233,175],[237,175],[240,181]],FIELDSTONE)
	_line([[242,163],[251,163],[255,156]],FIELDSTONE)
	_line([[183,133],[179,120],[165,116],[165,98]],FIELDSTONE)
	_line([[303,-117],[302,-136],[293,-142],[288,-156]],WIRE)
	# Follow three working routes. A player leaving the quay sees cable
	# reels up to the ore siding, cut poles uphill and fishing boats by water.
	_fjord_cargo(_fjord_skiff,[
		[-277,249,0.22],[-219,239,-0.31],[-180,238,0.19],[-143,235,-0.45],
		[-124,26,1.09],[-112,-36,0.7],[-81,62,0.42],[-44,72,-0.13],
		[7,68,0.15],[45,48,-0.67],[60,14,-1.48],[59,-13,1.09],
		[277,243,-0.38],[319,256,0.05],[368,263,-0.35]])
	_fjord_cargo(_fjord_poles,[
		[-249,-99,1.38],[-199,-72,0.27],[-181,-120,1.32],[-142,-144,0.48],
		[-126,-119,-0.6],[-109,-136,0.14],[-93,-132,-0.16],[-86,-150,0.88],
		[-68,-134,0.27],[-42,-122,-0.52],[2,-143,0.5],[-76,-197,0.91],
		[-129,-213,-0.33],[-183,-47,1.08],[-140,3,0.72],[-97,111,0.3],
		[-124,119,1.24],[-44,144,0.56],[20,89,0.28],[43,64,-1.0],
		[-83,-67,-0.47],[-56,-77,0.3],[-20,-75,0.6],[9,-69,-0.29],
		[26,-60,0.34],[42,-48,1.08],[74,2,-0.63]])
	_fjord_cargo(_fjord_reels,[
		[223,182,0.54],[239,163,-0.31],[260,180,0.06],[274,196,0.76],
		[156,180,1.4],[111,166,0.4],[130,135,-0.48],[187,151,1.05],
		[210,132,-0.21],[244,133,0.63],[268,150,0.87],[287,121,0.47],
		[224,106,1.21],[172,91,-0.28],[185,74,0.79],[158,61,0.91],
		[140,30,1.15],[189,1,-0.39],[201,-23,0.42],[246,-63,-0.81],
		[302,65,0.1],[325,39,1.36],[288,-144,-0.66]])
	# Offset returns shelter the crossing of an open slope. Gaps at the
	# north and south landings keep swimmers out of the bridge kill zone.
	var previous := _rng.state
	# Traces of a disrupted haul. These sit on the verges so they break
	# a sightline but keep the turn and the bridge approach unobstructed.
	_wreck(Vector2(-119,-137),-0.61,FARM_CART)
	_wreck(Vector2(-55,-118),1.43)
	_wreck(Vector2(249,152),-2.51,COAL_CART)
	_wreck(Vector2(191,125),0.34,BOGIE)
	_wreck(Vector2(217,64),-1.27)
	_line([[-153,-140],[-141,-138],[-132,-143],[-116,-142]],TIMBER)
	_line([[-100,-130],[-99,-139],[-90,-145]],FIELDSTONE)
	_line([[-76,-114],[-62,-111],[-56,-116]],TIMBER)
	_line([[-33,-105],[-32,-95],[-39,-87],[-51,-87]],FIELDSTONE)
	_line([[-118,-44],[-110,-52],[-94,-55]],TIMBER)
	_line([[-132,13],[-128,19],[-128,29]],FIELDSTONE)
	_line([[-115,60],[-105,62],[-98,71],[-91,72]],TIMBER)
	_line([[-75,76],[-69,81],[-50,81]],FIELDSTONE)
	_line([[-7,68],[2,65],[13,68]],TIMBER)
	_line([[24,56],[35,56],[40,51]],FIELDSTONE)
	_line([[50,39],[55,33],[62,32]],TIMBER)
	_line([[77,18],[75,10],[78,6]],FIELDSTONE)
	_line([[67,-37],[57,-41],[52,-48]],TIMBER)
	# Warehouse returns run across the open loading yard, with staggered
	# doors into the sidings. Do not wall off the quay from the strand.
	_line([[250,151],[264,151],[273,157],[277,168]],TIMBER)
	_line([[236,130],[247,125],[256,125],[258,116]],FIELDSTONE)
	_line([[200,134],[213,134],[217,128],[217,119]],WIRE)
	_line([[161,129],[152,126],[148,117]],TIMBER)
	_line([[201,106],[211,102],[211,88],[217,82]],FIELDSTONE)
	_line([[233,77],[247,81],[253,89]],TIMBER)
	_line([[270,62],[277,53],[293,53]],WIRE)
	_line([[154,49],[158,41],[158,29]],FIELDSTONE)
	_line([[292,104],[305,110],[308,101]],TIMBER)
	_rng.state = previous


# Survey dry ground on either side of the intended position. Register a
# narrow footprint for vaulting rather than blocking the diagonal corners.
func _fjord_cargo(draw: Callable, sites: Array) -> void:
	for site in sites:
		var u := Vector2.from_angle(site[2])
		var v := -u.orthogonal()
		var size := u.abs()*4.84 + v.abs()*1.32
		for slide: float in [0,-2.7,3.2,-5.6,5.9]:
			var c := Vector2(site[0],site[1])+u*slide
			var lot := Rect2(c-size*0.5,size)
			if not _city._clear(lot,1.13) or _ground.height_at(c)<0.41:
				continue
			var along := _on(c-u*2.35).direction_to(_on(c+u*2.35))
			var across := _on(c-v*0.6).direction_to(_on(c+v*0.6))
			var r := Basis(along,across.cross(along),across).orthonormalized()
			for i in 12:
				var middle := c+u*(i-5.5)*0.4
				var slice := u.abs()*0.4 + v.abs()*1.26
				var cover := Rect2(middle-slice*0.5,slice)
				_city._reserve(cover)
				_city.vaults.append(cover)
			_city.footprints.append(lot.grow(1.22))
			draw.call(_on(c),r)
			break


func _fjord_poles(p: Vector3,r: Basis) -> void:
	# The skid is chocked on the downhill side. End cuts and shipping
	# paint survive on the lower trunks beneath a broken layer of snow.
	var axis := r*Basis(Vector3.BACK,PI*0.5)
	for i in 6:
		var row := 0 if i<3 else (1 if i<5 else 2)
		var h := 0.155+row*0.336
		var z := (i-1)*0.39 if i<3 else ((i-3.5)*0.39 if i<5 else 0.0)
		var c := p+r.y*h+r.z*z
		var span := 4.15+0.41*sin(p.x+i*2.0)
		var bark := PINE.darkened(0.1+0.12*cos(p.z+i))
		_batch.cylinder(c,0.205,span,bark,axis)
		for side: float in [-1,1]:
			_batch.cylinder(c+r.x*side*span*0.5,0.176,0.022,Color("cd9e61"),axis)
		if i>=3:
			_batch.cylinder(c+r.x*1.47,0.216,0.13,Color("a9422a"),axis)
			_batch.box(c+r.y*0.188,Vector3(span*0.81,0.076,0.235),SNOW,r)
	for x: float in [-1.38,1.34]:
		for s: float in [-1,1]:
			var q := p+r.x*x+r.z*s*0.55
			_batch.beam(q-r.y*0.12,q+r.y*0.88+r.z*s*0.08,0.12,IRON)


func _fjord_reels(p: Vector3,r: Basis) -> void:
	# Cut cable, worn painted flanges, and a sleeve of new wire.
	var axis := r*Basis(Vector3.RIGHT,PI*0.5)
	for i in 3:
		var c := p+r.x*(i-1)*1.53+r.y*0.56
		var rim := Color("a04029") if cos(i+p.z)>0 else Color("b18253")
		if sin(p.z+i*1.92)>0.68:
			# A loose reel has fallen flat against its neighbour.
			_batch.cylinder(c-r.y*0.49,0.645,0.15,rim,r)
			_batch.cylinder(c-r.y*0.08,0.37,0.74,METAL,r)
			_batch.cylinder(c+r.y*0.31,0.642,0.125,rim,r)
			_batch.cylinder(c+r.y*0.4,0.19,0.084,IRON,r)
			_batch.cylinder(c+r.y*0.45,0.12,0.022,METAL,r)
			continue
		_batch.cylinder(c,0.46 if i!=1 else 0.29,0.97,METAL,axis)
		for s: float in [-1,1]:
			var flange := c+r.z*s*0.51
			_batch.cylinder(flange,0.625,0.12,rim,axis)
			_batch.cylinder(flange+r.z*0.07*s,0.163,0.07,IRON,axis)
			_batch.cylinder(flange+r.z*0.12*s,0.091,0.04,METAL,axis)
			_batch.box(c-r.y*0.49+r.x*s*0.53,Vector3(0.19,0.23,1.23),PINE,r)
		if i!=1:
			_batch.box(c+r.y*0.44,Vector3(0.48,0.07,0.83),SNOW,r)
		else:
			for j in 5:
				_batch.cylinder(c+r.z*(0.21-j*0.13),0.305,0.063,IRON,axis)


func _fjord_skiff(p: Vector3,r: Basis) -> void:
	# An upturned fishing skiff, with tapering planks and a worn keel.
	var paint := Color("993c29") if sin(p.x)<0 else Color("2b6068")
	for i in 8:
		var t := (i-3.5)*0.25
		var c := p+r.x*t*2.26
		var width := 0.577-0.408*t*t
		for side: float in [-1,1]:
			# Strakes turn in toward both ends, then roll up to the keel.
			var tangent := r*Basis(Vector3.UP,side*atan(t*0.36))
			var rim := c+r.z*side*width
			_batch.box(rim+r.y*0.09,Vector3(0.61,0.35,0.12),PINE,tangent)
			_batch.box(rim+r.y*0.302,Vector3(0.62,0.133,0.123),Color("dbbe89"),tangent)
			var plank := tangent*Basis(Vector3.RIGHT,-side*atan(width/0.398))
			var span := Vector2(width,0.398).length()
			var face := c+r.z*side*width*0.5+r.y*0.54
			_batch.box(face,Vector3(0.63,span+0.032,0.13),paint,plank)
			if sin(p.z*0.1+i*0.38+side)>-0.39:
				_batch.box(face+plank.y*span*0.27,Vector3(0.615,span*0.49,0.18),SNOW,plank)
	_batch.box(p+r.y*0.77,Vector3(4.64,0.13,0.105),IRON,r)
	_batch.beam(p-r.x*1.96+r.z*0.65,p+r.x*1.24+r.z*0.63+r.y*0.28,0.093,PINE)


func _city_front() -> void:
	_convoy(6,37,1,true)
	_convoy(-201,-153,1,true,PETROL)
	_convoy(-181,-153,-1,false,SHIELD)
	_convoy(-185,14,-1,false,BARRIER)
	_convoy(147,8,1)
	_convoy(251,-23,-1,false,SHIELD)
	_convoy(147,-157,-1,false,PETROL)
	_convoy(-129,96,-1,false,SHIELD)
	_convoy(155,162,1,false,FLOUR)
	_convoy(-160,226,1)
	_convoy(324,192,-1,false,SHIELD)
	_convoy(-326,68,-1)
	_wreck(Vector2(300,-85.5),2.56,COAL_CART)
	_wreck(Vector2(101,-109),-2.47,BOGIE)
	_wreck(Vector2(-105,-30),-0.46)
	_wreck(Vector2(-195,164),1.10,COAL_CART)
	# Garden walls across the boulevard, torn municipal courtyards and
	# the railway fence. Each corner exposes a different street.
	_line([[-47,26],[-27,26],[-16,17],[-16,7]],BRICK)
	_line([[-11,50],[3,50],[9,56],[9,70],[22,70]],BRICK)
	_line([[24,24],[37,24],[42,18],[42,4],[52,4]],BRICK)
	_line([[58,-52],[58,-44],[54,-44],[54,-32],[47,-32]],BRICK)
	_line([[81,-2],[102,-2],[115,-9],[115,-20]],WIRE)
	_line([[131,18],[143,18],[146,25],[159,25]],BRICK)
	_line([[116,-113],[138,-113],[144,-119],[156,-119]],BRICK)
	_line([[133,-93],[148,-93],[157,-85],[175,-85]],TIMBER)
	_line([[198,-137],[214,-137],[220,-143],[242,-143]],WIRE)
	_line([[-227,-140],[-207,-140],[-200,-133],[-200,-120]],BRICK)
	_line([[-224,-166],[-212,-166],[-201,-174],[-185,-174]],WIRE)
	_line([[-240,-332],[-232,-328],[-218,-328],[-207,-322]],WIRE)
	_line([[-173,-139],[-173,-119],[-162,-110],[-149,-110]],TIMBER)
	_line([[-110,-24],[-99,-24],[-94,-19],[-81,-19]],BRICK)
	_line([[-176,25],[-154,25],[-147,32],[-147,46]],BRICK)
	_line([[-286,-67],[-273,-67],[-264,-60],[-264,-41]],BRICK)
	_line([[-214,189],[-196,189],[-186,181],[-186,170]],TIMBER)
	_line([[90,127],[90,141],[99,152],[115,152]],BRICK)
	_line([[257,175],[272,175],[278,166],[278,153]],WIRE)
	_line([[288,-92],[298,-92],[304,-79],[314,-79]],BRICK)
	_line([[315,-85],[321,-85],[327,-89],[327,-101]],TIMBER)
	_line([[-45,-254],[-31,-254],[-25,-246],[-19,-246]],TIMBER)
	# Keep the existing courtyard and trench variations independent of
	# which pieces of the new streets survive the clearance checks.
	var state := _rng.state
	_rng.seed = 19421018
	# The theatre colonnade has toppled towards the fountain. The arcade
	# is broken in two places, leading north to the alley or south to rail.
	_city_salvage(Vector2(-39,-62),1.24,"column")
	_city_salvage(Vector2(-54,-52),-1.11,"column")
	_city_salvage(Vector2(-60,-67),0.24,"column")
	_city_salvage(Vector2(-53,-29),0.79,"column")
	_line([[-32,-43],[-38,-46],[-38,-52]],BRICK)
	_line([[-46,-66],[-47,-73],[-58,-76]],FIELDSTONE)
	_line([[-61,-58],[-67,-52],[-67,-40]],BRICK)
	_line([[-45,-33],[-42,-25],[-51,-19],[-65,-19]],FIELDSTONE)
	_wreck(Vector2(-43,-36),-0.48)
	_city_salvage(Vector2(63,-46),-0.38,"column")
	_city_salvage(Vector2(21,47),0.17,"column")
	_city_salvage(Vector2(-150,90),-0.68,"column")
	# Above the theatre the district heating main runs down from the
	# works. Stagger the breaks across the road, with a path behind each.
	_convoy(-61,-131,1,false,BARRIER)
	_convoy(13,-131,-1,false,PETROL)
	_city_salvage(Vector2(-68,-141),0.34,"pipe")
	_city_salvage(Vector2(-53,-120),-0.24,"pipe")
	_city_salvage(Vector2(-14,-144),0.83,"pipe")
	_city_salvage(Vector2(41,-156),-1.03,"pipe")
	_city_salvage(Vector2(-191,-163),0.27,"pipe")
	_city_salvage(Vector2(-273,-142),-0.37,"pipe")
	_line([[-75,-140],[-84,-143],[-87,-149]],BRICK)
	_line([[-54,-145],[-51,-153],[-42,-155]],TIMBER)
	_line([[-31,-120],[-25,-116],[-17,-116]],BRICK)
	_wreck(Vector2(-38,-142),0.68,BOGIE)
	# A halted bread convoy marks the turn into the southern freight
	# yards. The sacks are vaultable; avoid closing off the sewer approach.
	_convoy(24,189,-1,false,FLOUR)
	_convoy(-39,189,1,false,BARRIER)
	_wreck(Vector2(15,200),-0.62,FARM_CART)
	_city_salvage(Vector2(27,178),0.74,"grain")
	_city_salvage(Vector2(8,201),-0.19,"grain")
	_city_salvage(Vector2(-27,179),1.18,"grain")
	_city_salvage(Vector2(80,138),0.15,"grain")
	_city_salvage(Vector2(97,197),-0.92,"grain")
	_line([[31,171],[31,164],[38,160],[45,160]],TIMBER)
	_line([[7,177],[0,174],[-5,165],[-10,165]],BRICK)
	_line([[-5,201],[-14,201],[-20,211]],TIMBER)
	_line([[-47,178],[-50,167],[-63,161]],BRICK)
	# Dockside defenders can withdraw via the warehouse backs. The
	# western relief force can move between rail cut and brickworks.
	_city_salvage(Vector2(338,25),0.75,"grain")
	_city_salvage(Vector2(294,-34),-0.48,"pipe")
	_city_salvage(Vector2(262,-57),1.40,"pipe")
	_city_salvage(Vector2(208,-12),-0.96,"pipe")
	_city_salvage(Vector2(-275,24),0.78,"column")
	_city_salvage(Vector2(-383,-29),1.08,"pipe")
	_city_salvage(Vector2(-302,-104),-1.21,"pipe")
	_line([[327,25],[322,18],[311,18]],TIMBER)
	_line([[296,-42],[295,-52],[286,-57]],BRICK)
	_line([[218,-31],[210,-40],[202,-40]],TIMBER)
	_line([[-286,10],[-274,10],[-269,17]],BRICK)
	_line([[-384,-44],[-395,-44],[-397,-56]],FIELDSTONE)
	_rng.state = state


# Match the solid strip to the inclined object rather than filling the
# corners of its bounding box. Loose pieces remain passable.
func _city_salvage(marker: Vector2, angle: float, item: String) -> void:
	var axis := Vector2.from_angle(angle)
	for shift: Vector2 in [Vector2.ZERO,axis*3,-axis*3,axis.orthogonal()*3,-axis.orthogonal()*3]:
		var at := marker+shift
		var run := axis*1.66
		var lot := Rect2(at-run,run*2).abs().grow(0.54)
		if not _city._clear(lot,1.4):
			continue
		var x := _on(at-run).direction_to(_on(at+run))
		var z := x.cross(Vector3.UP).normalized()
		var frame := Basis(x,z.cross(x),z)
		var centre := _on(at)
		if absf(centre.y-_on(at-run).lerp(_on(at+run),0.5).y)>0.12:
			continue
		var step := run*0.25
		for i in 8:
			var strip := Rect2(at+step*(i-4),step).abs().grow(0.46)
			_city._reserve(strip)
			_city.vaults.append(strip)
		_debris(at+run,axis)
		_debris(at-run,-axis)
		match item:
			"column": _city_column(centre,frame)
			"pipe": _city_main(centre,frame)
			"grain": _city_grain(centre,frame)
		return


func _city_column(p: Vector3, r: Basis) -> void:
	var stone := Color("a4937a").lerp(Color("675f54"),_rng.randf())
	var roll := r*Basis(Vector3.BACK,PI*0.5)
	var core := p+r.y*0.44
	for i in 3:
		var drift := sin(p.x+i*3.7)
		var drum := core+r.x*(i-1)*1.25+r.z*drift*0.12
		var tilt := roll*Basis(Vector3.RIGHT,_rng.randf_range(-0.12,0.12))
		_batch.cylinder(drum,0.47,1.19,stone.darkened(0.11*i),tilt)
		for j in 5:
			if j==2 and drift>0.25:
				continue
			var flute := tilt*Basis(Vector3.UP,(j-2)*PI/5)
			_batch.cylinder(drum+flute.x*0.438,0.053,1.12,stone,flute)
	var cap := core-r.x*1.94
	_batch.box(cap,Vector3(0.29,1.09,1.12),stone,r*Basis(Vector3.RIGHT,0.12))
	_batch.cylinder(cap+r.x*0.23,0.55,0.11,stone.darkened(0.18),roll)
	for j in 5:
		var chip := core+r.x*(1.78+_rng.randf()*0.27)+r.z*(j-2)*0.17
		_batch.rock(chip,Vector3(0.53,0.75,0.32),stone.darkened(0.31),r)


func _city_main(p: Vector3, r: Basis) -> void:
	var rust := Color("884a32").lerp(IRON,_rng.randf())
	var along := r*Basis(Vector3.BACK,PI*0.5)
	var centre := p+r.y*0.42
	_batch.cylinder(centre,0.43,4.08,rust,along)
	for side: float in [-1,1]:
		var end := centre+r.x*side*2.04
		_batch.cylinder(end,0.52,0.14,IRON,along)
		_batch.cylinder(end+r.x*side*0.071,0.365,0.022,METAL,along)
		for i in 8:
			var bolt := end+(r.y*cos(i*PI/4)+r.z*sin(i*PI/4))*0.449
			_batch.cylinder(bolt,0.042,0.21,rust,along)
	var mark := _rng.randf_range(-1.35,1.35)
	var valve := centre+r.x*mark
	# The opposite end carries either a pair of retaining straps or a
	# ruptured seam with its torn skin peeled away from the bore.
	if absf(mark) > 0.73:
		var split := centre-r.x*mark*0.7+r.y*0.42
		_batch.rock(split,Vector3(0.85,0.087,0.36),METAL,r)
		for i in 4:
			var tear := split+r.x*(i-1.5)*0.17+r.z*0.13
			_batch.box(tear,Vector3(0.17,0.085,0.38),rust.lightened(0.11),r*Basis(Vector3.RIGHT,0.4+i*0.19))
	else:
		for side: float in [-1,1]:
			_batch.cylinder(centre+r.x*side*1.31,0.46,0.14,Color("77664c"),along)
	_batch.cylinder(valve,0.49,0.39,METAL,along)
	_batch.cylinder(valve+r.y*0.54,0.13,0.34,IRON,r)
	var wheel := valve+r.y*0.72
	for i in 8:
		var a := (r*Basis(Vector3.UP,PI*i/4)).x
		var b := (r*Basis(Vector3.UP,PI*(i+1)/4)).x
		_batch.beam(wheel+a*0.34,wheel+b*0.34,0.071,Color("b36a36"))
		if i%2==0:
			_batch.beam(wheel,wheel+a*0.34,0.052,IRON)


func _city_grain(p: Vector3, r: Basis) -> void:
	var burlap := Color("aa8a5c")
	var broken := posmod(roundi(p.x+p.z),5)
	for i in 5:
		var q := p+r.x*(i-2)*0.81
		var board := r*Basis(Vector3.RIGHT,_rng.randf_range(-0.1,0.1))
		_batch.box(q,Vector3(0.77,0.39,0.92),PINE,board)
		var rows := 1 if i==broken else (2 if i in [0,4] else 3)
		for j in rows:
			var tilt := board*Basis(Vector3.UP,_rng.randf_range(-0.23,0.23))
			var sack := q+r.y*(0.31+j*0.30)+tilt.z*_rng.randf_range(-0.11,0.11)
			_batch.sandbag(sack,Vector3(0.97,0.51,0.81),burlap.darkened(_rng.randf()*0.36),tilt)
		if i==broken:
			var edge := q+r.y*0.22+r.z*0.46
			_batch.beam(edge-r.x*0.49,edge+r.z*0.23+r.x*0.31+r.y*0.39,0.13,PINE)
			_batch.sandbag(q+r.z*0.68+r.y*0.17,Vector3(0.84,0.46,0.56),burlap,r*Basis(Vector3.UP,0.83))
	for i in 6:
		var shift := r.x*_rng.randf_range(-1.92,1.92)+r.z*_rng.randf_range(0.44,1.6)
		var q := _on(Vector2(p.x+shift.x,p.z+shift.z),0.048)
		_batch.rock(q,Vector3(1.14,0.19,0.46),burlap.lightened(0.08),r*Basis(Vector3.UP,i))


func _courts(courts: Array) -> void:
	# Turn the inside of a block into a back way: one long side, one
	# return, always open at both ends. Reverse the approach by plot.
	for court in courts:
		var lot: Rect2 = court.rect
		if lot.size.x < 28 or lot.size.y < 27:
			continue
		var sx := _rng.randf_range(0.10,0.20) * lot.size.x * _sign()
		var sy := _rng.randf_range(0.10,0.18) * lot.size.y * _sign()
		var a := lot.get_center() + Vector2(sx,sy)
		var b := a - Vector2(sx*1.45,0)
		var c := b - Vector2(0,sy*0.99)
		var material := BRICK if not _snow else TIMBER
		_wall([a,b,c],material if _rng.randf() < 0.72 else FIELDSTONE)


func _traverses(trenches: Array) -> void:
	for trench in trenches:
		# A short return running back from one flank, under cover of
		# the parapet. Preserve both exits and the depression itself.
		var wing: Vector2 = trench.axis * _sign()
		var rear: Vector2 = -trench.front
		var elbow: Vector2 = trench.pos + wing * maxf(1,trench.length - 2) + rear*6
		var end := elbow + rear * _rng.randf_range(4.5,9.5) - wing*2
		if _rng.randf() < 0.62:
			_wall([elbow-wing*4,elbow,end],TIMBER)
		else:
			_wall([elbow,end,end+wing*6],WIRE)


# Main approaches carry different stories. Survey a verge beside the route
# rather than centring another cluster on a flag or blocking the carriageway.
func _supply_lines(weather: String) -> void:
	match weather:
		"autumn":
			_outpost(AID,[[-119,-54],[60,24],[-164,50],[113,48],[-210,-126]])
			_outpost(TRUCK,[[-193,13],[-75,116],[238,24]])
		"snow":
			_outpost(SLED,[[-117,138],[166,196],[-189,232],[-55,159],[224,72],
					[-174,-37],[-284,-41],[0,-134],[-124,-128],[318,53],[353,202]])
			_outpost(AID,[[-254,188],[149,142],[-250,-126]])
			_outpost(TRUCK,[[239,-103],[-250,-58],[295,175]])
		"ash":
			_outpost(TRUCK,[[78,9],[-127,14],[280,-79],[-174,-153],[130,-103],
					[-65,-4],[361,152],[-250,140],[-365,25],[60,184],[154,-231]])
			_outpost(AID,[[361,54],[146,161],[-129,-90],[-245,106]])
	_batch.flush(self)


func _gaps(weather: String) -> void:
	# Extend broken boundaries along sparse sections, changing banks and
	# leaving open sweeps between cover. Avoid dense streets and fieldworks.
	for road in _ground.roads:
		var axis: Vector2 = road.a.direction_to(road.b)
		var t := _rng.randf_range(14,34)
		var side := _sign()
		while t < road.a.distance_to(road.b)-9:
			var lane: Vector2 = road.a+axis*t
			t += _rng.randf_range(29,55) if road.main else _rng.randf_range(34,67)
			side *= -1
			var outward := axis.orthogonal()*side
			var c: Vector2 = lane+outward*(road.half+_rng.randf_range(6.2,9.0))
			if not _city._clear(Rect2(c,Vector2.ZERO).grow(3.6),1.2,false):
				continue
			var run := axis.rotated(_rng.randf_range(-0.48,0.48))
			var a := c-run*_rng.randf_range(2,6)
			var b := c+run*_rng.randf_range(2.2,5)
			var turn := outward.rotated(_rng.randf_range(-0.7,0.61))
			var material := BRICK if weather == "ash" else (TIMBER if _snow else FIELDSTONE)
			if _rng.randf() < 0.32:
				material = WIRE if _snow else TIMBER
			_wall([a,c,b,b+turn*_rng.randf_range(2.4,6.7)],material)
			if _rng.randf() < 0.23:
				var wreck := BOGIE if weather == "ash" else FARM_CART
				_wreck(a-run*4.3,-axis.angle()+_rng.randf_range(-1.1,0.93),GUN if _rng.randf()<0.52 else wreck)
	_batch.flush(self)


# The remains of the orchard follow the curve of the heights. Preserve a
# clear approach to both zig-zag cuts and the bunker in the exposed saddle.
func _scorched_ridge() -> void:
	_rng.seed = 194243
	for row in 5:
		for n in 20:
			if _rng.randf() < 0.38:
				continue
			var x := n*8.5-76+_rng.randf_range(-2.6,2.6)
			var z := -315.0+row*17+sin(x*0.051+row*0.52)*7.6+_rng.randf_range(-4,4)
			var p := Vector2(x,z)
			var trunk := Rect2(p,Vector2.ZERO).grow(0.17)
			if not _city._clear(trunk,2.7):
				continue
			_city._reserve(trunk)
			var wood := Color("37291f").darkened(_rng.randf_range(0.0,0.49))
			var height := _rng.randf_range(0.61,4.92)
			var away := Vector2.from_angle(_rng.randf_range(0.34,2.31))
			var crown := _on(p+away*0.17,height)
			_batch.beam(_on(p,-0.08),crown,0.34,wood)
			for j in 3:
				var branch := away.rotated(j*2.1)
				var start := _on(p).lerp(crown,0.48+0.23*j)
				var elbow := start+Terrain.world(branch*_rng.randf_range(0.32,0.95),0.43)
				_batch.beam(start,elbow,0.14,wood)
				_batch.beam(elbow,elbow+Terrain.world(branch*0.63,0.21-j*0.17),0.072,IRON)
			if height<2.5:
				var end := p+away*2.86
				_batch.beam(_on(p,0.22),_on(end,0.11),0.22,wood)
				_batch.beam(_on(p.lerp(end,0.59),0.19),_on(end+away.orthogonal(),0.1),0.11,wood)
			for i in 7:
				var q := p+away.rotated(i*2.4)*_rng.randf_range(0.29,1.72)
				var tilt := Basis(Vector3.UP,i*1.24)
				_batch.rock(_on(q,0.068),Vector3(0.73,0.35,0.53),IRON.lerp(wood,_rng.randf()),tilt)
				if i%3 == 0:
					_batch.tuft(_on(q),Vector3(1.14,0.47,0.82),Color("927242"),tilt)
	_batch.flush(self)


func _outpost(kind: int, markers: Array) -> void:
	for pair in markers:
		var p := Terrain.point(pair)
		var host := {}
		var nearest := INF
		for road in _ground.roads:
			var q := Geometry2D.get_closest_point_to_segment(p,road.a,road.b)
			if p.distance_squared_to(q) < nearest:
				host = road
				nearest = p.distance_squared_to(q)
		var axis: Vector2 = host.a.direction_to(host.b)
		var signum := _sign()
		var size: Vector2 = [Vector2(5.3,3.65),Vector2(3.32,1.29),Vector2(5.81,2.17)][kind]
		for dist: float in [0,-5,5,-11,11,-16,16]:
			var placed := false
			for side: float in [signum,-signum]:
				var normal := axis.orthogonal()*side
				var site: Vector2 = p+axis*dist+normal*(host.half+size.y*0.5+_rng.randf_range(3.45,6.8))
				var u := (axis*side).rotated(_rng.randf_range(-0.29,0.31))
				var v := -u.orthogonal()
				var bounds := u.abs()*size.x+v.abs()*size.y
				var lot := Rect2(site-bounds*0.5,bounds)
				if not _city._clear(lot,1.26) or _ground.height_at(site) < 0.38:
					continue
				var along := _on(site-u*2).direction_to(_on(site+u*2))
				var across := _on(site-v).direction_to(_on(site+v))
				var r := Basis(along,across.cross(along),across).orthonormalized()
				if r.y.y<0.977:
					continue
				# Strip the unused corners from the rotated footprint.
				var span := size.x/9
				for i in 9:
					var centre := site+u*((i-4)*span)
					var width := u.abs()*span+v.abs()*size.y
					var slice := Rect2(centre-width*0.5,width)
					_city._reserve(slice)
					if kind == SLED:
						_city.vaults.append(slice)
				var base := _on(site)
				# Keep low litters, skis and the path to them clear of overhanging
				# branches. Only the actual tent, sledge or vehicle blocks feet.
				_city.footprints.append(lot.grow(3.2 if kind==SLED else 1.85))
				match kind:
					AID: _aid_station(base,r)
					SLED: _sledge(base,r)
					TRUCK: _truck(base,r)
				var verge := site+u*(size.x*0.5+2.4)
				_wall([verge+v*0.89,verge-v*3.0,verge-u*3.5-v*4.3],TIMBER if _snow else FIELDSTONE)
				placed = true
				break
			if placed:
				break


# A closed dressing station, floor-level litters and rolled blankets.
func _aid_station(p: Vector3,r: Basis) -> void:
	var canvas := Color("897a57") if not _snow else Color("677464")
	var roof := canvas.lightened(0.11)
	var linen := Color("e1d7ad")
	var field := Color("406b55")
	var lean := sin(p.x*2.1+p.z)*0.13
	_batch.box(p+r.y*0.67,Vector3(5.22,1.75,3.53),canvas,r)
	_batch.gable(p+r.y*2.06,Vector3(5.42,1.1,3.73),roof,r)
	for side: float in [-1,1]:
		var ridge := p+r.y*2.62
		var hem := p+r.y*1.53+r.z*side*1.87
		var slope := r*Basis(Vector3.RIGHT,side*0.53)
		_batch.box(hem.lerp(ridge,0.5),Vector3(5.54,0.12,2.26),roof,slope)
		var patch := hem.lerp(ridge,0.5)+slope.y*0.08-r.x*0.44
		_batch.box(patch,Vector3(1.68,0.034,1.62),linen,slope)
		_batch.box(patch+slope.y*0.024,Vector3(1.29,0.035,0.41),field,slope)
		_batch.box(patch+slope.y*0.031,Vector3(0.41,0.037,1.29),field,slope)
		for x: float in [-2.52,-0.93,1.04,2.52]:
			_batch.beam(hem+r.x*x,p+r.z*1.79*side+r.x*x-r.y*0.24,0.095,PINE)
			_batch.beam(hem+r.x*x+slope.y*0.08,ridge+r.x*x+slope.y*0.08,0.064,canvas.darkened(0.31))
		var flap := p+r.x*side*2.631
		_batch.box(flap+r.y*0.71,Vector3(0.09,1.62,1.19),canvas.darkened(0.53),r)
		for hand: float in [-1,1]:
			var fold := flap+r.z*hand*0.32+r.y*0.81+r.x*side*0.06
			_batch.box(fold,Vector3(0.09,1.53,0.57),canvas.darkened(0.13),r*Basis(Vector3.RIGHT,lean*hand))
		_batch.cylinder(flap+r.y*1.58,0.14,1.42,roof,r*Basis(Vector3.RIGHT,PI/2))
	# A windswept treatment pennant can be seen from the junction.
	var mast := p-r.x*2.51+r.z*1.69
	var cloth := mast+r.y*3.67
	_batch.beam(mast,cloth+r.y*0.75,0.091,PINE)
	for j in 3:
		var wave := r*Basis(Vector3.RIGHT,-0.28+j*0.21)*Basis(Vector3.UP,lean*j)
		var at := cloth-r.x*(0.24+0.46*j)+r.z*(0.18*sin(1.4*j))+r.y*(0.14-j*0.12)
		_batch.box(at,Vector3(0.49,1.1,0.058),field if j==1 else linen,wave)
		if j!=1:
			_batch.box(at,Vector3(0.49,0.28,0.079),field,wave)
	for i in 2:
		var slot := p+r.z*(2.58+lean*i*2.7)+r.x*(i*2.52-1.13)
		var tilt := r*Basis(Vector3.UP,_rng.randf_range(-0.18,0.24))
		slot.y = _ground.height_at(Vector2(slot.x,slot.z))+0.19
		_batch.box(slot,Vector3(1.89,0.11,0.63),linen,tilt)
		for side: float in [-1,1]:
			_batch.box(slot+tilt.z*side*0.33,Vector3(2.35,0.16,0.075),PINE,tilt)
		_batch.cylinder(slot+tilt.x*0.69+tilt.y*0.11,0.14,0.55,canvas,tilt*Basis(Vector3.RIGHT,PI/2))
		if i==0:
			_batch.sandbag(slot-tilt.x*0.21+tilt.y*0.11,Vector3(1.12,0.27,0.58),field,tilt)
			for strap: float in [-0.51,0.16]:
				_batch.box(slot+tilt.x*strap+tilt.y*0.16,Vector3(0.096,0.21,0.52),PINE,tilt)


func _sledge(p: Vector3,r: Basis) -> void:
	for side: float in [-1,1]:
		var runner := p+r.z*0.54*side
		_batch.box(runner+r.y*0.07,Vector3(3.17,0.19,0.11),PINE,r)
		_batch.beam(runner+r.x*1.44,runner+r.x*1.97+r.y*0.47,0.11,IRON)
		for x: float in [-1.09,0.91]:
			_batch.box(runner+r.x*x+r.y*0.21,Vector3(0.11,0.44,0.1),IRON,r)
		var ski := p+r.z*(0.93+side*0.31)+r.x*0.69
		ski.y = _ground.height_at(Vector2(ski.x,ski.z))+0.068
		_batch.box(ski,Vector3(2.55,0.08,0.14),Color("bb8443"),r*Basis(Vector3.UP,side*0.17))
	_batch.box(p+r.y*0.46,Vector3(3.04,0.17,1.31),PINE,r)
	for i in 3:
		var pack := p+r.x*(i*0.91-1.07)+r.y*0.79
		var bundle := sin(p.x+i*1.33)
		var roll := r*Basis(Vector3.UP,bundle*0.13)
		if bundle>0.24:
			_batch.sandbag(pack,Vector3(1.04,0.73,1.13),Color("727056"),roll)
			_batch.sandbag(pack+r.y*0.24,Vector3(0.74,0.29,0.91),SNOW,roll)
		else:
			_batch.box(pack,Vector3(0.83,0.56,1.02),Color("745c39"),roll)
			_batch.box(pack+r.y*0.26,Vector3(0.74,0.12,0.98),SNOW,roll)
		_batch.box(pack+r.y*0.28,Vector3(0.11,0.23,1.08),IRON,roll)


func _truck(p: Vector3,r: Basis, cargo_kind := CANVAS) -> void:
	var paint := Color("504d38").lerp(IRON,_rng.randf())
	var rust := Color("89402d")
	var canvas := Color("857551")
	_blast(p-r.x,r)
	_batch.box(p+r.y*0.68,Vector3(5.62,0.33,1.75),METAL,r)
	_batch.box(p+r.y*1.21+r.x*2.16,Vector3(1.44,0.86,1.64),paint,r)
	_batch.box(p+r.y*1.27+r.x*2.87,Vector3(0.11,0.64,1.04),METAL,r)
	_batch.box(p+r.y*1.26+r.x*0.81,Vector3(1.47,1.14,2.06),paint,r)
	_batch.box(p+r.y*2.01+r.x*0.81,Vector3(1.32,0.62,1.95),METAL,r)
	_batch.box(p+r.y*2.34+r.x*0.82,Vector3(1.59,0.14,2.16),rust,r*Basis(Vector3.RIGHT,0.066))
	_batch.box(p+r.y*0.91-r.x*1.39,Vector3(2.83,0.23,2.06),PINE,r)
	for side: float in [-1,1]:
		var wheelbase := p+r.z*side*0.94
		for x: float in [-2.12,-1.17,2.16]:
			var hub := wheelbase+r.x*x+r.y*0.46
			var axle := r*Basis(Vector3.RIGHT,PI/2)
			_batch.cylinder(hub,0.52,0.31,METAL,axle)
			_batch.cylinder(hub,0.28,0.35,IRON,axle)
		for x: float in [0.15,1.44]:
			_batch.box(wheelbase+r.x*x+r.y*1.94,Vector3(0.13,0.72,0.18),paint,r)
		if cargo_kind == PETROL:
			continue
		if cargo_kind == LOGS:
			for x: float in [-2.4,-0.62]:
				_batch.beam(wheelbase+r.x*x+r.y*0.87,wheelbase+r.x*x+r.z*side*0.16+r.y*2.08,0.12,IRON)
			continue
		_batch.box(wheelbase-r.x*1.41+r.y*1.36,Vector3(2.82,0.79,0.14),paint,r)
		if cargo_kind == FLOUR:
			continue
		for i in 3:
			var foot := wheelbase-r.x*(0.26+i*1.17)+r.y*1.31
			var crown := foot+r.y*(1.01-0.21*i)-r.z*side*0.94
			_batch.beam(foot,crown+r.z*side*0.78-r.y*0.15,0.086,IRON)
			_batch.beam(crown+r.z*side*0.78-r.y*0.15,crown,0.086,IRON)
			if (i==2 and side<0) or i==1:
				continue
			var tilt := r*Basis(Vector3.RIGHT,0.28*side)*Basis(Vector3.BACK,0.18)
			_batch.box(crown+r.z*side*0.48-r.y*0.12,Vector3(0.77,0.08,1.08),canvas,tilt)
	var bed := p-r.x*1.39+r.y*1.04
	match cargo_kind:
		PETROL:
			var axle := r*Basis(Vector3.BACK,PI/2)
			var tank := bed+r.y*0.83
			_batch.cylinder(tank,0.85,2.71,Color("80503a"),axle)
			_batch.cylinder(tank,0.75,2.82,rust,axle)
			for x: float in [-1.1,-0.29,0.89]:
				_batch.cylinder(tank+r.x*x,0.88,0.13,METAL,axle)
			_batch.cylinder(tank+r.y*0.84+r.x*0.32,0.32,0.22,IRON,r)
			_batch.cylinder(tank+r.y*0.97+r.x*0.32,0.27,0.06,METAL,r)
			_batch.cylinder(tank+r.y*1.04+r.x*0.65,0.31,0.07,rust,r*Basis(Vector3.BACK,-0.89))
		LOGS:
			for layer in 3:
				for i in 4-layer:
					var q := bed+r.y*(0.22+layer*0.39)+r.z*(i-1.5+layer*0.5)*0.44
					var length := 2.87+sin(1.8*i+layer)*0.25
					var axle := r*Basis(Vector3.UP,0.041*sin(2*i+layer))*Basis(Vector3.BACK,PI/2)
					_batch.cylinder(q,0.235,length,PINE,axle)
					_batch.cylinder(q,0.18,length+0.02,Color("bb895a"),axle)
					if layer==2:
						_batch.cylinder(q+r.y*0.09,0.19,length*0.92,SNOW,axle)
		FLOUR:
			for i in 14:
				var q := bed+r.x*(i%3-1)*0.85+r.z*(floori(i/3.0)%3-1)*0.53+r.y*(0.22+0.39*floorf(i/9.0))
				_batch.sandbag(q,Vector3(0.98,0.49,0.65),Color("c8ab74").darkened(0.17*(i%3)),r*Basis(Vector3.UP,0.21*sin(i)))
		_:
			for x: float in [-0.75,-1.84]:
				_batch.cylinder(p+r.y*1.46+r.x*x,0.42,0.97,rust,r)
				_batch.cylinder(p+r.y*1.63+r.x*x,0.44,0.09,METAL,r)


func _sign() -> float:
	return 1.0 if _rng.randf() < 0.5 else -1.0


func _on(p: Vector2, elevation := 0.0) -> Vector3:
	return Terrain.world(p,_ground.height_at(p)+elevation)


func _line(points: Array, kind: int) -> void:
	_wall(points.map(Terrain.point),kind)


func _wall(points: Array, kind: int) -> void:
	var walls: Array[Rect2] = []
	var radius: float = [0.25,0.22,0.19,0.075][kind]
	for i in range(1,points.size()):
		var a: Vector2 = points[i-1]
		var b: Vector2 = points[i]
		var axis := a.direction_to(b)
		var count := maxi(1,roundi(a.distance_to(b)/_rng.randf_range(2.65,4.2)))
		var breach := _rng.randi_range(1,count-2) if count > 4 and _rng.randf()<0.72 else -1
		for j in count:
			var left := a.lerp(b,float(j)/count)
			var right := a.lerp(b,float(j+1)/count)
			var area := Rect2(left,right-left).abs().grow(0.33)
			if not _city._clear(area,1.2):
				continue
			if j == breach:
				_debris(left,axis)
				_debris(right,-axis)
				continue
			# Only the narrow strip under a diagonal panel is solid.
			var slices := 1 if axis.x*axis.y == 0 else ceili(left.distance_to(right)/0.44)
			for k in slices:
				var from := left.lerp(right,float(k)/slices)
				var to := left.lerp(right,float(k+1)/slices)
				walls.append(Rect2(from,to-from).abs().grow(radius))
			_panel(left,right,kind)
	for rect in walls:
		_city._reserve(rect)
		_city.vaults.append(rect)


func _debris(p: Vector2, axis: Vector2) -> void:
	for i in 6:
		var q := p + axis * _rng.randf_range(0,0.85) + axis.orthogonal()*_rng.randf_range(-0.53,0.53)
		_batch.rock(_on(q,0.04),Vector3(0.48,0.28,0.32) * _rng.randf_range(0.4,1.6),
				IRON if i%2 else Color("826d60"),Basis(Vector3.UP,i*1.6))


func _panel(a: Vector2, b: Vector2, kind: int) -> void:
	var start := _on(a)
	var end := _on(b)
	var axis := start.direction_to(end)
	var flank := axis.cross(Vector3.UP).normalized()
	var rot := Basis(axis,flank.cross(axis),flank)
	var span := start.distance_to(end)
	var mid := (start+end)*0.5
	var up := Vector3.UP
	match kind:
		FIELDSTONE:
			var stone := Color("68665e") if not _snow else Color("596269")
			_batch.box(mid+up*0.31,Vector3(span,0.85,0.39),stone.darkened(0.24),rot)
			for j in ceili(span/0.62):
				var pos := start.lerp(end,(j+_rng.randf_range(0.3,0.7))/ceili(span/0.62))
				var h := _rng.randf_range(0.70,0.88)
				var turn := rot*Basis(up,_rng.randf_range(-0.67,0.67))
				if _rng.randf() > 0.16:
					_batch.rock(pos+up*h,Vector3(_rng.randf_range(0.84,1.36),0.54,0.69),SNOW if _snow else stone.lightened(_rng.randf()*0.2),turn)
				_batch.rock(pos+up*0.3,Vector3(0.89,0.88,0.68),stone.darkened(_rng.randf()*0.16),rot)
		BRICK:
			# A spalled brick face, fractured capstones and an occasional
			# exposed rod, all tilted with the local fall of the ground.
			var brick := Color("755045").lerp(Color("524b46"),_rng.randf())
			var broken := _rng.randf() < 0.54
			var h := _rng.randf_range(0.61,0.95) if broken else 1.14
			_batch.box(mid+up*(h*0.5-0.10),Vector3(span,h+0.2,0.42),brick,rot)
			_batch.box(start+up*0.53,Vector3(0.55,1.39,0.55),brick.lightened(0.07),rot)
			_batch.box(start+up*1.22,Vector3(0.61,0.13,0.61),Color("95897c"),rot)
			if broken:
				_debris(a,a.direction_to(b))
				for j in 4:
					var p := start.lerp(end,j*0.25)+up*h
					_batch.rock(p,Vector3(span/2,_rng.randf_range(0.20,0.65),0.52),brick,rot)
				_batch.beam(start+axis*0.47+up*h,start+axis*0.7+up*(h+0.58),0.04,IRON)
			else:
				_batch.box(mid+up*h,Vector3(span,0.14,0.53),Color("887c71"),rot)
		TIMBER:
			var width := _rng.randf_range(0.18,0.24)
			var splintered := _rng.randf() < 0.46
			for j in 4:
				var col := SNOW if _snow and j == 3 and not splintered else PINE.lightened(0.045*j)
				var cut := span*_rng.randf_range(0.17,0.69) if splintered and j>1 else 0.0
				_batch.box(mid+up*(0.05+j*width)-axis*cut*0.5,Vector3(span+0.12-cut,width,0.35),col,rot)
			if splintered:
				_batch.beam(end+up*0.51,end-axis*1.78+flank*0.43,0.16,PINE.darkened(0.38))
			for s: int in [-1,1]:
				_batch.beam(start+flank*s*0.21-up*0.1,start+flank*s*0.24+up*1.03,0.14,IRON)
			if _rng.randf()<0.42:
				_batch.beam(start+flank*0.2,end+flank*0.2+up*0.74,0.13,PINE)
		WIRE:
			var h := _rng.randf_range(0.94,1.19)
			_batch.beam(start-up*0.1,start+flank*0.16+up*h,0.13,IRON)
			_batch.beam(end,end+up,0.08,METAL)
			for j: float in [0.37,0.82]:
				var sag := mid+up*(j-0.16)
				_batch.beam(start+up*j*h,sag,0.039,METAL)
				_batch.beam(sag,end+up*j,0.039,METAL)
			_batch.beam(start+up*0.96,end+up*0.08,0.045,IRON)


func _convoy(x: float, z: float, side: int, burning := false, cargo_kind := CANVAS) -> void:
	var barricade := cargo_kind in [BARRIER,CART,SHIELD]
	var marker := Vector2(x,z)
	for road in _ground.roads:
		if not road.main:
			continue
		var q := Geometry2D.get_closest_point_to_segment(marker,road.a,road.b)
		if q.distance_to(marker)>1.5:
			continue
		var axis: Vector2 = road.a.direction_to(road.b)
		var normal := -axis.orthogonal()
		var size := Vector2(3.75,1.48) if barricade else Vector2(5.45,2.71)
		if not barricade and cargo_kind != CANVAS:
			size = Vector2(5.86,2.26)
		var slices := 1 if axis.x*axis.y == 0 else 6
		var span := axis.abs()*(size.x/slices)+normal.abs()*size.y
		# Protect a continuous 6.5 m corridor even at the innermost
		# corner of the axis-aligned collision rectangles.
		var offset := 3.25 + normal.abs().dot(span)*0.5
		for shift: int in [0,-4,4,-8,8]:
			var along := q+axis*shift
			if axis.dot(along-road.a)<7 or axis.dot(road.b-along)<7:
				continue
			for signum: int in [side,-side]:
				var p := along+normal*offset*signum
				var solids: Array[Rect2] = []
				for i in slices:
					var c := p+axis*size.x*((i+0.5)/slices-0.5)
					var rect := Rect2(c-span*0.5,span)
					if not _road_clear(rect,road):
						break
					solids.append(rect)
				if solids.size()!=slices:
					continue
				for rect in solids:
					roadblocks.append(rect)
					_city._index(rect)
					_city.footprints.append(rect)
					if barricade:
						_city.vaults.append(rect)
				var forward := _on(p-axis*2).direction_to(_on(p+axis*2))
				var across := _on(p-normal).direction_to(_on(p+normal))
				var rot := Basis(forward,across.cross(forward),across).orthonormalized()
				if cargo_kind == CART:
					_handcart(_on(p),rot)
				elif cargo_kind == SHIELD:
					_road_shield(_on(p),rot)
				elif barricade:
					_barricade(_on(p),rot)
				elif cargo_kind != CANVAS:
					_truck(_on(p),rot,cargo_kind)
					if burning:
						fires.append(_on(p)+rot.x*(0.32 if cargo_kind==LOGS else -1.08)+rot.y*(1.77 if cargo_kind==LOGS else 2.79))
				else:
					_hull(_on(p),rot*Basis(Vector3.UP,PI if signum<0 else 0.0),burning)
				return


func _road_clear(rect: Rect2, host: Dictionary) -> bool:
	if not _city._clear(rect,0.72,false):
		return false
	for road in _ground.roads:
		if road == host:
			continue
		var p := rect.get_center()
		var q := Geometry2D.get_closest_point_to_segment(p,road.a,road.b)
		if q.distance_to(p)<road.half+rect.size.length()*0.5+0.35:
			return false
	return true


func _handcart(p: Vector3, r: Basis) -> void:
	# A market handcart on its side. The wheel facing up makes the
	# obstacle recognisable from the same angle as the player camera.
	var bed := p+r.y*0.62-r.x*0.41
	for j in 5:
		_batch.box(bed+r.y*(j-2)*0.24,Vector3(2.77,0.216,0.15),PINE.lightened(0.042*j),r)
	for j in 2:
		var axle := bed+r.x*(-0.84+j*1.74)
		_batch.box(axle,Vector3(0.19,1.23,1.13),IRON,r)
		var hub := axle+r.y*0.71
		_batch.cylinder(hub,0.58,0.13,METAL,r)
		_batch.cylinder(hub,0.49,0.16,PINE,r)
		for k in 4:
			_batch.box(hub+r.y*0.09,Vector3(1.09,0.054,0.079),IRON,r*Basis(Vector3.UP,k*PI/4))
		_batch.cylinder(hub,0.13,0.33,METAL,r)
		_batch.beam(axle-r.y*0.29,bed+r.x*2.26+r.z*(j-0.5),0.106,PINE)
	for j in 8:
		var pos := p+r.x*(j*0.44-1.51)+r.z*(0.39 if j%2 else -0.39)
		_batch.sandbag(pos+r.y*0.22,Vector3(0.93,0.46,0.56),Color("aa9662"),r*Basis(Vector3.UP,j*1.31))


func _road_shield(p: Vector3, r: Basis) -> void:
	for j in 4:
		var foot := p+r.x*(j-1.5)*0.9
		var angle := r*Basis(Vector3.UP,0.19*sin(j*3.91))
		for row in (3 if j==3 else 4):
			_batch.sandbag(foot+r.y*(0.11+row*0.26)+r.z*(0.073*cos(j*2+row)),
					Vector3(1.05,0.36,0.76),SNOW if _snow else Color("998667"),angle)
	_batch.beam(p-r.x*1.78+r.y*1.1,p+r.x*1.73+r.y*0.77,0.17,PINE)
	for j in 7:
		_batch.rock(p+r.x*(j-3)*0.49+r.z*0.42+r.y*0.14,Vector3(0.77,0.54,0.61),IRON,r)


func _barricade(p: Vector3, r: Basis) -> void:
	for x: float in [-1.28,0.06,1.28]:
		var q := p+r.x*x+r.y*0.52
		for angle in [0.85,-0.72]:
			_batch.box(q,Vector3(0.18,0.17,1.93),IRON,r*Basis(Vector3.RIGHT,angle))
		_batch.box(q,Vector3(0.22,0.28,0.32),METAL,r)
	_batch.box(p+r.y*0.74,Vector3(3.72,0.21,0.17),PINE,r)
	for i in 4:
		var q := p+r.x*(i*0.74-1.05)+r.y*0.74
		_batch.box(q,Vector3(0.31,0.22,0.18),Color("c0aa80"),r)
	for i in 5:
		var q := p+r.x*(i*0.64-1.4)+r.z*0.27+r.y*0.13
		_batch.rock(q,Vector3(1.04,0.45,0.62),Color("8b805f"),r)


func _wreck(site: Vector2, angle: float, kind := GUN) -> void:
	# Keep the wreck off the carriageway even on a narrow quay.
	# The low, splintered trails extend past the wheelbase.
	for offset: Vector2 in [Vector2.ZERO,Vector2.LEFT*2,Vector2.RIGHT*3,Vector2.UP*0.8,Vector2.DOWN]:
		var centre := site+offset
		var area := Rect2(centre,Vector2.ZERO).grow(1.36)
		if not _road_clear(area,{}):
			continue
		_city._reserve(area)
		var pivot := _on(centre,0.68)
		var r := Basis(Vector3.UP,angle)
		var paint := Color("4c5856") if _snow else Color("625d43")
		_blast(_on(centre),r,0.76)
		if kind == BOGIE:
			_bogie(pivot,r)
			return
		if kind != GUN:
			_tipped_cart(pivot,r,kind == COAL_CART)
			return
		for s: int in [-1,1]:
			var wheel := pivot+r.z*s*0.99
			var axle := r*Basis(Vector3.RIGHT,PI*0.5)
			if s < 0:
				axle *= Basis(Vector3.RIGHT,0.78)
				wheel -= r.y*0.21
			_batch.cylinder(wheel,0.63,0.29,METAL,axle)
			_batch.cylinder(wheel,0.48,0.32,paint,axle)
			_batch.cylinder(wheel,0.16,0.38,IRON,axle)
			var foot := pivot-r.x*(1.6+s*0.37)+r.z*s*1.07
			foot.y = _ground.height_at(Vector2(foot.x,foot.z))+0.1
			_batch.beam(pivot+r.z*s*0.4,foot,0.18,IRON)
			_batch.box(foot,Vector3(0.27,0.26,0.41),paint,r)
			var shield := pivot+r.x*0.4+r.y*0.48+r.z*s*0.51
			_batch.box(shield,Vector3(0.15,1.06+s*0.25,0.94),paint,r*Basis(Vector3.BACK,0.4-s*0.22))
		_batch.beam(pivot-r.z,pivot+r.z,0.22,IRON)
		var barrel := r*Basis(Vector3.BACK,-0.29)
		var breech := pivot+r.y*0.66
		_batch.box(breech-r.x*0.25,Vector3(1.25,0.47,0.49),IRON,barrel)
		_batch.beam(breech,breech+barrel.x*2.44,0.22,METAL)
		_batch.box(breech+barrel.x*2.31,Vector3(0.38,0.30,0.34),IRON,barrel)
		for i in 7:
			var q := centre+Vector2(_rng.randf_range(-1.15,1.25),_rng.randf_range(1.0,2.43))
			_batch.box(_on(q,0.068),Vector3(0.34,0.1,0.1),Color("a3824e"),Basis(Vector3.UP,i*1.3))
		return


func _hull(p: Vector3, r: Basis, burning: bool) -> void:
	var armor := Color("45493b") if not _snow else Color("505c61")
	armor = armor.lerp(Color("583f32"),_rng.randf_range(0.0,0.61))
	var dark := Color("212221")
	var rust := Color("663d2c")
	var axle := r*Basis(Vector3.RIGHT,PI/2)
	_blast(p-r.x,r)
	for s: int in [-1,1]:
		var bogie := p+r.z*1.1*s
		_batch.box(bogie+r.y*0.53,Vector3(4.97,1.04,0.49),dark,r)
		for i in 6:
			var hub := bogie+r.x*(i*0.84-2.1)+r.y*0.47+r.z*s*0.2
			_batch.cylinder(hub,0.37,0.14,IRON,axle)
			_batch.cylinder(hub,0.18,0.17,dark,axle)
		for i in 12:
			var pad := bogie+r.x*(i*0.41-2.22)+r.y*1.07
			# The track on the impact side has unspooled onto the road.
			if s > 0 and i < 5:
				pad -= r.x*1.87-r.z*0.29
				pad.y = _ground.height_at(Vector2(pad.x,pad.z))+0.08
			_batch.box(pad,Vector3(0.32,0.08,0.53),IRON if i%3 else rust,r)
	_batch.box(p+r.y*0.85,Vector3(5.13,1.07,1.93),armor,r)
	_batch.box(p+r.y*1.15+r.x*2.36,Vector3(0.85,0.25,2.04),armor,r*Basis(Vector3.BACK,-0.62))
	_batch.box(p+r.y*1.38-r.x*1.63,Vector3(1.49,0.13,1.53),dark,r)
	for i in 6:
		_batch.box(p+r.y*1.46-r.x*(1.08+i*0.2),Vector3(0.1,0.06,1.29),IRON,r)
	if burning:
		fires.append(p-r.x*1.74+r.y*1.48)
	else:
		_batch.box(p-r.x*1.95+r.y*1.92,Vector3(1.23,0.05,1.55),armor,r*Basis(Vector3.BACK,-1.17))
	var turret := p+r.y*1.67+r.x*0.36
	if _rng.randf() < 0.38:
		# Open casemate with ripped-off gun and a torn side panel.
		_batch.box(turret-r.y*0.30,Vector3(2.21,0.12,1.79),dark,r)
		_batch.box(turret+r.x*1.12,Vector3(0.13,0.77,1.82),armor,r*Basis(Vector3.BACK,0.24))
		_batch.box(turret+r.z*0.89,Vector3(2.22,0.83,0.13),armor,r*Basis(Vector3.RIGHT,0.32))
		_batch.box(turret-r.z*1.08-r.y*0.13,Vector3(1.71,0.54,0.11),rust,r*Basis(Vector3.RIGHT,-1.05))
		_batch.cylinder(turret,0.54,0.43,METAL,r)
		_batch.beam(turret+r.y*0.35,turret+r.x*2.15+r.y*0.11,0.23,IRON)
		return
	var aim := r*Basis(Vector3.UP,_rng.randf_range(-0.89,-0.38))*Basis(Vector3.BACK,-0.07)
	_batch.cylinder(turret,1.04,0.67,armor.darkened(0.16),aim)
	_batch.cylinder(turret+aim.y*0.36,0.91,0.10,armor,aim)
	_batch.cylinder(turret+aim.y*0.42,0.4,0.05,dark,aim)
	_batch.cylinder(turret+aim.y*0.72-aim.x*0.42,0.38,0.08,IRON,aim*Basis(Vector3.BACK,1.33))
	_batch.box(turret+aim.x*0.92,Vector3(0.51,0.4,0.64),IRON,aim)
	_batch.beam(turret+aim.x*1.1,turret+aim.x*3.03,0.21,Color("665d51"))
	_batch.box(turret+aim.x*2.93,Vector3(0.42,0.35,0.31),METAL,aim)


func _blast(p: Vector3, r: Basis, scale_factor := 1.0) -> void:
	# Short, twisted shards are flat enough to walk or drive across.
	for i in 26:
		var q := p+r.x*_rng.randf_range(-3.4,1.5)+r.z*_rng.randf_range(-3.65,3.65)
		q.y = _ground.height_at(Vector2(q.x,q.z))+0.055
		var size := Vector3(0.54,0.14,0.24)*_rng.randf_range(0.34,1.35)
		var tilt := Basis(Vector3.UP,i*1.8)*Basis(Vector3.BACK,_rng.randf_range(-0.3,0.3))
		_batch.box(q,size,IRON if i%3 else METAL,tilt)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	# Project a torn edge over both the camber and shoulder without
	# hovering planes. One small procedural mask shared by all wrecks.
	if not _soot:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.14
		var mask := Image.create(64,64,false,Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x-32,y-32).length()/32.0
				var soot := 1.0-smoothstep(0.31,0.99,d+noise.get_noise_2d(x,y)*0.34)
				mask.set_pixel(x,y,Color(0.076,0.060,0.054,soot*0.87))
		mask.generate_mipmaps()
		_soot = ImageTexture.create_from_image(mask)
	var scorch := Decal.new()
	scorch.texture_albedo = _soot
	scorch.size = Vector3(10*scale_factor,1.06,7.9*scale_factor)
	scorch.transform = Transform3D(r,p)
	add_child(scorch)


func _tipped_cart(p: Vector3, frame: Basis, coal: bool) -> void:
	var bed := frame*Basis(Vector3.RIGHT,0.58)
	var wood := Color("664037") if coal else Color("956843")
	_batch.box(p,Vector3(2.46,0.21,1.46),wood,bed)
	var axle := frame*Basis(Vector3.RIGHT,PI/2)
	var wheel := p-frame.z*0.95
	for s: int in [-1,1]:
		var side := p+bed.z*s*0.74
		for i in 3:
			if s > 0 and i == 2:
				continue
			_batch.box(side+bed.y*(0.21+i*0.19),Vector3(2.52,0.16,0.08),wood,bed)
		_batch.box(side+bed.y*0.4+bed.x*0.82,Vector3(0.09,0.88,0.14),IRON,bed)
		_batch.beam(side-bed.x*0.69,p-frame.x*2.16-frame.y*0.6+frame.z*s*0.46,0.12,PINE)
		_batch.cylinder(wheel,0.59,0.16,METAL,axle)
		_batch.cylinder(wheel,0.48,0.18,PINE,axle)
		_batch.cylinder(wheel,0.14,0.27,IRON,axle)
		wheel = p+frame.z*1.45-frame.x*0.93
		wheel.y = _ground.height_at(Vector2(wheel.x,wheel.z))+0.11
		axle = Basis.IDENTITY
	for i in 21:
		var q := p+bed.z*(i*0.097)+bed.y*0.3+frame.x*_rng.randf_range(-1.13,1.13)
		var base := _ground.height_at(Vector2(q.x,q.z))
		q.y = maxf(q.y,base+0.09)
		var spill := METAL.lightened(_rng.randf()*0.13) if coal else Color("bc9456")
		var size := Vector3(0.48,0.45,0.5) if coal else Vector3(0.91,0.43,0.55)
		_batch.rock(q,size*lerpf(1.0,0.56,i/21.0),spill,Basis(Vector3.UP,i*3.72))


func _bogie(p: Vector3, frame: Basis) -> void:
	var r := frame*Basis(Vector3.RIGHT,0.16)
	var axle := r*Basis(Vector3.RIGHT,PI/2)
	for s: int in [-1,1]:
		var cross := p+r.x*s*0.85
		var rail := p+r.z*s*1.04
		var sleeper := cross-r.z*0.76
		sleeper.y = _ground.height_at(Vector2(sleeper.x,sleeper.z))+0.08
		_batch.box(sleeper,Vector3(0.44,0.36,1.37),PINE,frame*Basis(Vector3.UP,s*0.28))
		_batch.beam(cross-r.z,cross+r.z,0.25,IRON)
		_batch.box(rail,Vector3(2.58,0.36,0.21),Color("774435"),r)
		for t: int in [-1,1]:
			var wheel := cross+r.z*t*0.8
			_batch.cylinder(wheel,0.56,0.19,METAL,axle)
			_batch.cylinder(wheel,0.49,0.22,IRON,axle)
			_batch.box(rail+r.x*t*0.85,Vector3(0.31,0.4,0.28),METAL,r)
	_batch.box(p,Vector3(0.64,0.44,1.93),IRON,r)
	_batch.cylinder(p+r.y*0.23,0.49,0.2,METAL,r)
	_batch.cylinder(p+r.y*0.35,0.27,0.08,IRON,r)
	_batch.box(p-r.y*0.3-r.x*1.32,Vector3(0.28,0.6,2.21),Color("81392e"),r)
