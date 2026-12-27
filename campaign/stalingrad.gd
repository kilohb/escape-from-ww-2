extends "res://campaign/districts.gd"

## Follow the rails through three different streets. On either side of them
## service gates open into the next courtyard, without a single long sightline.
const N := Vector2.UP
const S := Vector2.DOWN
const W := Vector2.LEFT
const E := Vector2.RIGHT
const Y := Vector3.UP
const IRON := Color("353432")
const OAK := Color("90633c")
const RED := Color("914433")
enum { ARCADE, MACHINE, QUAY, PARCELS, FALLEN }
var _special_lots: Array[Vector2] = []


func layout() -> void:
	_tram_district()
	_volga()
	_foundry()
	_south_bank()
	_west()
	_ridge_and_outskirts()
	_street_fronts()
	# Preserve cross-court passages. Cover lies against a wall, so that the
	# player can see through the exit and choose to cross or take the lane.
	for court in courts:
		var r: Rect2 = court.rect
		var p := r.get_center()
		var side := 1.0 if absi(hash(r.position))%2 else -1.0
		var offset := Vector2(clampf(r.size.x*0.17,3.2,7.2),side*clampf(r.size.y*0.09,1.5,4.2))
		match court.style:
			"housing":
				_garden(p-offset)
				if side<0:
					_rubble(p+offset)
				else:
					_garden(p+offset+S)
			"freight","works":
				_stock(p-offset,court.style == "works")
				if side<0:
					_cable_drum(p+offset)
				else:
					_stock(p+offset+E,false)
			"market":
				_stall(p-offset)
				_stall(p+offset+S)
			"ruin":
				_rubble(p)
		if r.size.x > 40 and r.size.y > 30:
			_rubble(r.position+Vector2(14,12))
		if r.size.x > 50 and r.size.y > 35:
			_rubble(r.end-Vector2(14,12))
	batch.flush(self)
	_street_breaches()
	_outer_yards()
	_special_lots.clear()


# Wings, climbable ruins and street boundaries belong to the planner.
# Split the surviving rectangle into a taller body and a lower working bay.
func _custom_house(rect: Rect2, style: String, front: Vector2, variant: int) -> bool:
	var c := rect.get_center()
	var w := absf(rect.size.dot(front.orthogonal()))
	var d := absf(rect.size.dot(front))
	if w<6.35 or d<4.45:
		return false
	var home := style=="housing" and (c.y>170 or absf(c.x)>230)
	var workshop := style=="works" and (absf(c.x)>235 or c.y< -180 or c.y>260)
	var goods := style=="freight" and (absf(c.x)>345 or absf(c.y)>200)
	if not (home or workshop or goods):
		return false
	# Retain some shared street fronts. Otherwise every house in a row would
	# have a veranda and every goods shed would turn into a sorting plant.
	for other in _special_lots:
		if c.distance_squared_to(other)<27.0*27.0:
			return false
	_special_lots.append(c)
	_kit.foundation(rect,front,variant,ground)
	var side := 1.0 if variant%2 else -1.0
	var hit := posmod(floori(c.x/39.0),2)==1
	if home:
		_quarters(w,d,side,c.y>150 or c.x<0)
	elif goods:
		_sorting_house(w,d,side,c.y< -160,hit)
	else:
		_power_house(w,d,side,c.x>0,hit)
	return true


# The south-bank timber houses have enclosed porches. The workers' flats
# share a lower glazed laundry, with a taller stove wall at the stair end.
func _quarters(w: float,d: float,side: float,timber: bool) -> void:
	var porch := d*0.32
	var h := 3.08 if timber else 4.06
	var trim := Color("bba67c") if timber else Color("8a968b")
	var siding := OAK.darkened(0.32) if timber else RED.darkened(0.19)
	var roof := Color("655049") if timber else Color("415857")
	var x := side*(w*0.5-1.09)
	var edge := d*0.5
	_kit._box(0,h*0.5,-porch*0.5,w,h,d-porch,siding)
	_kit._box(0,1.18,edge-porch*0.5,w-0.05,2.32,porch,trim.darkened(0.46))
	_kit._box(x,1.74,edge-porch*0.5,2.17,3.25,porch+0.1,siding)
	_kit._box(x,1.37,edge+0.08,1.29,2.14,0.14,IRON)
	_kit._box(x,2.56,edge+0.19,1.65,0.17,0.63,roof,Basis(Vector3.RIGHT,0.18))
	var n := maxi(2,roundi((w-2.17)/1.74))
	var pitch := (w-2.17)/n
	for i in n:
		var pane := (i+0.5)*pitch-w*0.5+2.17*maxf(0,-side)
		_kit._box(pane,1.56,edge,pitch-0.2,1.16,0.11,_kit.GLASS)
		_kit._box(pane,0.89,edge+0.03,pitch,0.14,0.29,trim)
		if i==_kit._v%n:
			_kit._box(pane,1.56,edge+0.09,pitch,0.23,0.11,OAK,Basis(Vector3.BACK,side*0.51))
	var rise := 1.43 if timber else 1.05
	var ridge := _kit._origin+_kit._frame*Vector3(0,h+rise*0.5,-porch*0.5)
	var span := Vector3(w+0.37,rise,d-porch+0.44)
	if timber:
		batch.hip(ridge,span,roof,_kit._frame)
	else:
		batch.gable(ridge,span,roof,_kit._frame)
	_kit._box(-side*1.04,2.63,edge-porch*0.5,w-1.85,0.19,porch+0.39,roof.lightened(0.13),Basis(Vector3.RIGHT,0.22))
	_kit._box(x,3.4,edge-porch*0.5,2.42,0.23,porch+0.53,roof,Basis(Vector3.RIGHT,0.12))
	_kit._box(x,h*0.5+0.81,-0.42*porch,0.78,h+2.13,0.82,RED)
	_kit._box(x,h+1.96,-0.42*porch,0.98,0.19,0.97,IRON)
	for s: float in [-1,1]:
		_kit._box(s*w*0.5,1.69,-0.44*porch,0.14,1.28,d*0.31,_kit.GLASS)
		_kit._box(s*w*0.5,1.02,-0.44*porch,0.31,0.15,d*0.38,trim)
		_kit._box(s*w*0.25,1.8,-edge,w*0.27,1.29,0.12,_kit.GLASS)
		_kit._box(s*w*0.25,1.8,-edge,0.13,1.38,0.19,trim)


# A raised sorting bay feeds either a coal screen by the northern siding
# or a covered bagging dock on the river. Keep all bins inside the plinth.
func _sorting_house(w: float,d: float,side: float,coal: bool,hit: bool) -> void:
	var bay := clampf(w*0.39,2.48,4.56)
	var x := side*(w-bay)*0.5
	var dock := -side*bay*0.5
	var metal := Color("495158") if coal else Color("87754b")
	var paint := RED.darkened(0.38) if coal else OAK
	var high := (5.81 if coal else 4.42)-(0.92 if hit and coal else 0.0)
	_kit._box(0,0.66,0,w,1.12,d,_kit.STONE)
	_kit._box(dock,2.18,0,w-bay,2.15,d-0.07,paint)
	_kit._box(dock,3.34,0,w-bay+0.34,0.37,d+0.64,metal,Basis(Vector3.RIGHT,0.29/d))
	_kit._box(x,high*0.5,0,bay,high,d,IRON)
	_kit._box(x,high-0.91,0,bay+0.29,1.94,d+0.22,paint)
	if hit:
		# The chute has lost its sheeting. Leave part of the back wall and
		# a crooked head frame over the coal remaining in the hopper.
		_kit._box(x,high+0.09,0,bay,0.19,d,_kit.SOOT)
		_kit._box(x,high+0.55,-d*0.44,bay,1.04,0.32,paint)
		for s: float in [-1,1]:
			_kit._box(x+s*bay*0.41,high+0.36,0,0.19,0.72,d,IRON)
		for i in 3:
			_kit._box(x,high+0.31+i*0.21,(i-1)*d*0.27,bay+0.58,0.24,0.23,IRON,Basis(Vector3.BACK,(i-1)*0.29))
		_kit._box(x,high+0.67,0,bay*0.52,0.16,d*0.9,metal,Basis(Vector3.RIGHT,-0.72/d))
	else:
		_kit._box(x,high+0.27,0,bay+0.48,0.46,d+0.59,metal,Basis(Vector3.BACK,side*0.058))
	for s: float in [-1,1]:
		_kit._box(dock,2.11,s*d*0.5,(w-bay)*0.68,1.97,0.17,IRON)
		_kit._box(dock,1.14,s*d*0.5,w-bay+0.08,0.24,0.53,OAK)
		_kit._box(x,high-0.71,s*(d*0.5+0.12),bay*0.7,0.68,0.14,_kit.GLASS)
		_kit._box(x+bay*0.43*s,2.02,d*0.5,0.21,3.88,0.38,metal)
		var inward := Vector3(x,high-2.14,s*d*0.5)
		var end := Vector3(x-side*bay*0.31,high-3.43,s*(d*0.5+0.31))
		batch.beam(_kit._origin+_kit._frame*inward,_kit._origin+_kit._frame*end,0.68,metal)
		_kit._box(s*w*0.5,2.2,0,0.16,1.27,d*0.63,metal)


# Brickworks have squat paired kiln throats. East of the hill the lower
# building is a transformer room with porcelain bushings and bus bars.
func _power_house(w: float,d: float,side: float,electric: bool,hit: bool) -> void:
	var bay := minf(w*0.52,5.7)
	var x := side*(w-bay)*0.5
	var gate := -side*bay*0.5
	var h := (3.6 if hit else 4.74) if electric else 3.35
	var brick := Color("897767") if electric else RED.darkened(0.13)
	var steel := Color("506666") if electric else Color("493c37")
	_kit._box(x,h*0.5,0,bay,h,d,brick.darkened(0.27) if hit else brick)
	_kit._box(gate,1.55,0,w-bay,3.1,d-0.08,steel)
	_kit._box(gate,3.23,0,w-bay+0.2,0.24,d+0.46,IRON)
	_kit._box(x,h+0.14,0,bay+0.28,0.31,d+0.26,steel)
	for s: float in [-1,1]:
		_kit._box(gate,1.74,s*d*0.5,(w-bay)*0.83,2.57,0.19,_kit.SOOT)
		_kit._box(gate,1.74,s*(d*0.5+0.09),0.14,2.62,0.21,OAK)
		_kit._box(x,h-1.23,s*d*0.5,bay*0.72,1.41,0.12,_kit.GLASS)
		_kit._box(x,h-1.23,s*d*0.5,0.21,1.46,0.17,brick)
		_kit._box(s*w*0.5,1.73,0,0.24,1.38,d*0.55,_kit.GLASS)
	if hit:
		_kit._scorch(_kit._origin+_kit._frame*Vector3(gate,3.21,0),_kit._frame,(w-bay)*0.72,d*0.64)
		_kit._box(gate,1.87,d*0.5+0.24,(w-bay)*0.91,0.24,0.12,OAK,Basis(Vector3.BACK,side*0.37))
	if electric and hit:
		_kit._box(gate,3.66,-d*0.21,(w-bay)*0.72,0.34,0.92,steel,Basis(Vector3.BACK,-0.14))
		for i in 2:
			var a := _kit._origin+_kit._frame*Vector3(x,3.86,d*(0.11+i*0.15))
			batch.beam(a,a+_kit._frame*Vector3((gate-x)*0.85,-0.34,0.32),0.18,RED)
	elif electric:
		_kit._box(gate,3.78,0,(w-bay)*0.7,0.92,d*0.63,steel.lightened(0.14))
		for i in 3:
			var z := (i-1)*d*0.23
			var top := _kit._origin+_kit._frame*Vector3(gate,4.55,z)
			batch.cylinder(top,0.23,0.76,_kit.TRIM)
			batch.cylinder(top+Y*0.33,0.28,0.15,IRON)
			batch.beam(top+Y*0.39,top+_kit._frame.x*(x-gate)+Y*0.61,0.099,RED)
		_kit._box(x,5.22,0,0.34,0.39,d*0.79,IRON)
	else:
		for s: float in [-1,1]:
			var kiln := _kit._origin+_kit._frame*Vector3(x,3.49,s*d*0.21)
			var stack := 1.93+0.53*s
			batch.cylinder(kiln+Y*0.42,minf(1.11,d*0.20),0.97,brick.darkened(0.26))
			if hit and s>0:
				batch.cylinder(kiln+Y*0.95,0.88,0.16,IRON)
				batch.beam(kiln+Y*1.02,kiln+Y*0.33-_kit._frame.x*side*w*0.46,0.52,brick)
				continue
			batch.cylinder(kiln+Y*(stack*0.5+0.74),0.7,stack,brick)
			batch.cylinder(kiln+Y*(stack+0.71),0.78,0.24,IRON)
			batch.cylinder(kiln+Y*(stack+0.84),0.47,0.09,_kit.SOOT)



# Add yard edges last so they cannot displace earlier houses or landings.
func _outer_yards() -> void:
	# Shared garden well behind the last occupied house. Leave a gap through
	# the two broken property walls in line with the ruined side street.
	var well := _yard_base([Vector2(-171,302),Vector2(-163,304),Vector2(-177,303)],Vector2(2.57,2.27))
	if well.is_finite():
		batch.cylinder(well+Y*0.28,1.14,1.5,_kit.STONE)
		batch.cylinder(well+Y*1.06,0.86,0.11,_kit.SOOT)
		for side: float in [-1,1]:
			batch.box(well+Vector3(1.14*side,1.35,0),Vector3(0.24,3.52,0.27),OAK)
		batch.cylinder(well+Y*2.18,0.19,2.97,IRON,Basis(Vector3.BACK,PI/2))
		batch.cylinder(well+Y*1.61,0.053,1.16,OAK)
		batch.gable(well+Y*3.39,Vector3(3.16,0.87,2.49),Color("685144"))
	_remnants(FALLEN,[[-185,303,-178,301],[-164,299,-157,300],[255,226,261,223]])
	# Fuel still stacked by the hostel and the far end of the old ferry road.
	for p: Vector2 in [Vector2(353,-231),Vector2(315,-196),Vector2(-303,302),Vector2(274,223)]:
		if not _stack(p,Vector2(3.61,1.72),1.23):
			continue
		for i in 4:
			for j in 3:
				var bark := OAK.darkened(0.19+0.26*absf(sin(i*3+j)))
				batch.cylinder(_on(p+S*(i-1.5)*0.42,0.15+j*0.43),0.23,3.55-0.08*((i+j)%3),bark,Basis(Vector3.BACK,PI/2))
	# The last intact feeder parallels the eastern generator shop. The kiln
	# yard in the west and the northern coal screens use much lower cover.
	_telephone([[177,-202],[180,-190],[205,-187],[224,-192],[229,-201]])
	_cable_drum(Vector2(221,-189))
	_remnants(MACHINE,[[196,-202,203,-205],[-458,1,-452,-3],[-414,-17,-406,-15]])
	_remnants(QUAY,[[-276,-269,-269,-267],[-242,-273,-237,-267],[34,314,45,311]])


func _street_breaches() -> void:
	# The tram used to run under the edge of the shopping arcade. Its tall
	# piers alternate sides at the bend, leaving a passage behind each remnant.
	_remnants(ARCADE,[
		[101,-106,96,-111],[83,-99,77,-94],[84,-81,90,-78],
		[73,-67,68,-63],
		[56,-51,59,-47],[43,-55,39,-59],[34,-32,32,-28],
		[-35,-10,-41,-15],[-67,2,-73,5],[-118,-9,-121,-14],
	])
	# On the theatre side the roof has fallen. Pull the ends back from
	# the alley mouth while keeping the east arcade standing.
	_remnants(FALLEN,[[74,-86,67,-81],[55,-68,51,-65]])
	# South of the tracks, the jam of trolleys spills out from the market.
	# Offset openings in the counters give both streets a way into the yard.
	_remnants(PARCELS,[
		[63,-34,69,-33],[78,-42,73,-39],[97,-35,102,-32],
		[108,-42,112,-46],[119,-37,123,-33],[142,-52,148,-50],
		[186,-60,181,-61],[112,-97,119,-96],[54,-82,48,-85],
		[5,-76,8,-71],[20,-87,26,-87],[37,-61,35,-55],
	])
	batch.flush(self)
	# The blast folded the steel roofs down into the apron. The gaps
	# opposite the three hall doors and the cross street stay clear.
	_heat_main()
	_remnants(MACHINE,[
		[-290,-154,-281,-156],[-268,-145,-259,-146],[-245,-131,-238,-129],
		[-237,-153,-232,-159],[-221,-160,-216,-162],[-188,-145,-183,-141],
		[-175,-160,-169,-163],[-159,-146,-165,-144],[-142,-161,-136,-168],
		[-131,-146,-125,-142],[-116,-162,-111,-168],[-101,-156,-94,-160],
		[-87,-139,-79,-145],[-72,-124,-78,-122],[-46,-139,-42,-144],
		[-25,-136,-21,-131],[-7,-151,1,-148],[25,-124,34,-119],
		[49,-156,56,-162],[83,-150,78,-146],[126,-164,133,-167],
		[-299,-87,-303,-95],[-258,-44,-257,-39],[-241,-90,-235,-95],
		[-165,-70,-173,-69],[-210,-255,-217,-259],[-98,-227,-90,-224],
		[-57,-253,-65,-248],[42,-243,34,-237],[145,-309,152,-307],
	])
	batch.flush(self)
	# The Volga transfer sheds and grain yards use the same slatted quay
	# bins. Some have spilled across the worker estate and the rail apron.
	_remnants(QUAY,[
		[430,17,425,12],[396,30,402,32],[371,14,365,10],[342,26,338,31],
		[353,55,348,62],[368,90,375,89],[389,108,395,114],[365,150,370,155],
		[377,192,380,199],[343,184,338,182],[313,200,322,203],
		[289,184,283,178],[265,200,259,202],[226,173,233,171],
		[192,155,198,149],[133,169,129,173],[98,166,94,178],
		[65,156,60,152],[36,181,41,178],[-10,196,-14,200],[-62,184,-67,177],
		[101,80,108,83],[157,99,164,99],[220,55,216,61],[259,52,265,57],
		[421,-73,423,-80],[397,-125,406,-121],[388,-177,393,-172],
	])
	_remnants(MACHINE,[
		[272,-32,279,-39],[312,-5,319,-11],[353,-54,360,-49],
		[331,-87,337,-84],[291,-109,283,-113],[269,-132,270,-139],
		[238,-164,244,-173],[321,-187,317,-196],[297,-222,291,-228],
	])
	batch.flush(self)
	# North-south breaks tie the residential lanes to the boulevards.
	# Leave spaces between the ends rather than cordoning off the squares.
	_remnants(ARCADE,[
		[189,1,186,-6],[161,15,154,17],[108,1,99,-4],[76,27,76,21],
		[51,44,54,50],[16,29,19,24],[-24,37,-21,30],[-62,42,-69,36],
		[-91,48,-87,53],[-119,27,-114,21],[-124,47,-130,52],
		[-160,8,-163,2],[-207,21,-212,28],[-236,7,-241,0],
		[-288,38,-296,31],[-321,61,-316,56],[-347,76,-353,85],
		[-300,-78,-297,-73],[-358,-23,-352,-22],[-377,35,-383,40],
	])
	_remnants(PARCELS,[
		[-235,109,-232,115],[-212,93,-217,90],[-177,104,-169,112],
		[-148,101,-140,96],[-123,121,-120,127],[-115,158,-121,159],
		[-87,101,-82,96],[-64,110,-60,113],[-35,121,-37,128],
		[19,151,25,153],[64,141,70,137],[-186,198,-178,195],
		[-227,186,-231,182],[-261,191,-266,197],[-184,219,-191,216],
	])


# The suspended district-heating return picks out the east end of the
# factory. Only its concrete feet touch the road verges.
func _heat_main() -> void:
	for x in [-137,-145,-131,-152,-120,-244,-238]:
		var north := Rect2(x-0.87,-161.43,1.74,1.88)
		var south := Rect2(x-0.87,-146.45,1.74,1.88)
		if not _verge_clear(north) or not _verge_clear(south):
			continue
		var head := _on(Vector2(x,-153),6.4)
		var rust := Color("a7623e")
		var ring := Basis(Vector3.RIGHT,PI*0.5)
		for span: Rect2 in [north,south]:
			var foot := _on(span.get_center())
			var top := Vector3(foot.x,head.y,foot.z)
			_reserve(span)
			batch.box(foot+Y*0.51,Vector3(1.76,1.52,1.88),Color("777062"))
			batch.box(top-Y*0.24,Vector3(2.04,0.48,1.63),IRON)
			for sign_x: float in [-1,1]:
				var offset := Vector3.RIGHT*sign_x*0.68
				batch.beam(foot+offset,top+offset,0.23,IRON)
				batch.beam(foot+offset+Y*1.25,top-offset,0.11,rust)
			batch.cylinder(foot+Y*1.91,0.51,1.56,rust)
			batch.cylinder(foot+Y*2.72,0.55,0.14,IRON)
		for i in 2:
			var pipe := head+Vector3(-0.45+i*0.95,0.33,0)
			var radius := 0.38-i*0.1
			batch.cylinder(pipe,radius,16.1,IRON if i else rust,ring)
			for z: float in [-7.1,-3.9,0.2,4.3,7.1]:
				batch.cylinder(pipe+Vector3.BACK*z,radius+0.11,0.19,IRON,ring)
			# Elbows connect both ends back into the roadside risers.
			for sign_z: float in [-1,1]:
				var end := pipe+Vector3.BACK*sign_z*7.63
				var foot := _on(Vector2(end.x,end.z),1.07)
				batch.cylinder(end.lerp(foot,0.5),radius,end.y-foot.y,rust if i else IRON)
		return


# Test each metre against existing doors, roads, tram supports and terrain
# before reserving any of the overlapping slices of a diagonal footprint.
func _remnants(kind: int, lines: Array) -> void:
	for line in lines:
		var a := Vector2(line[0],line[1])
		var b := Vector2(line[2],line[3])
		var count := ceili(a.distance_to(b))
		var step := (b-a)/count
		var side := -step.normalized().orthogonal()
		var width := step.abs()+side.abs()*0.93
		var run := 0
		for i in count+1:
			var p := a+step*(i+0.5)
			if i<count and _verge_clear(Rect2(p-width*0.5,width),0.81):
				run+=1
				continue
			if run>=3:
				_section(kind,a+step*(i-run),step,run,width)
			run=0


func _section(kind: int, start: Vector2, step: Vector2, count: int, width: Vector2) -> void:
	var along := Vector3(step.x,0,step.y).normalized()
	var frame := Basis(along,Y,along.cross(Y))
	var patina := (absi(hash(start))%101)*0.01
	var plaster := Color("b69373").lerp(Color("70635a"),patina)
	var standing := count-1 if patina>0.68 else 0
	for i in count:
		var center := start+step*(i+0.5)
		var noise := sin(i*4.27+start.x+start.y)
		var base := _on(center)+frame.z*noise*0.104
		var rect := Rect2(center-width*0.5,width)
		var high := i==standing and kind!=PARCELS and kind!=FALLEN and patina>0.32
		_reserve(rect)
		if not high:
			vaults.append(rect)
		var height := 0.73+noise*0.24
		var twist := frame*Basis(Y,noise*0.23)
		var inward := along if i==0 else -along
		match kind:
			FALLEN:
				# The sloping steel rests on the cap at one end. Only the
				# surviving slices are spanned, so the alley stays open.
				batch.rock(base+Y*0.17,Vector3(1.13,0.79,0.93),IRON,twist)
				if i==0:
					var heel := _on(center,0.54)
					var tip := _on(center+step*(count-1),0.35)
					var stone := Color("b8a183")
					batch.beam(heel,tip,0.67,stone)
					batch.box(heel,Vector3(0.65,0.94,1.02),stone,frame)
					batch.beam(heel+Y*0.59-frame.z*0.31,tip+Y*0.32+frame.z*0.29,0.22,IRON)
			ARCADE:
				# Fractured limestone columns and exposed brick infill.
				if high:
					height=1.88+patina*1.59
					batch.box(base+Y*height*0.45,Vector3(0.79,height*1.16,0.88),plaster,frame)
					batch.box(base+Y*(height+0.08),Vector3(1.05,0.27,1.13),plaster.lightened(0.16),frame)
					var crown := base+Y*(height+0.29)
					var tip := crown+inward*(1.1+patina)-Y*(0.35+noise*0.26)
					batch.beam(crown,tip,0.29,IRON)
					batch.beam(tip,base+Y*(height-0.83),0.14,IRON)
					if patina<0.75:
						var tilt := Basis(frame.z,-0.22*inward.dot(along))*frame
						batch.box(crown.lerp(tip,0.5)+Y*0.13,Vector3(1.94,0.15,1.65),Color("437372"),tilt)
				else:
					batch.box(base+Y*(height*0.5-0.16),Vector3(step.length(),height+0.3,0.81),RED.darkened(0.22),twist)
					if noise>0.1:
						batch.rock(base+Y*height,Vector3(1.43,0.46,1.01),plaster,twist)
					elif noise<-0.41:
						batch.box(base+Y*height,Vector3(1.15,0.24,0.69),IRON,twist*Basis(Vector3.BACK,0.17))
			MACHINE:
				var steel := Color("62675c").lerp(Color("9d5634"),patina)
				if high:
					height=1.95+1.61*patina
					for edge: float in [-1,1]:
						var foot := base+frame.z*edge*0.34
						batch.beam(foot-Y*0.2,foot+Y*height,0.21,steel)
					for j in 3:
						var q := base+Y*j*height/3
						var brace := frame.z*(0.34 if j%2 else -0.34)
						batch.beam(q-brace,q+brace+Y*height/3,0.15,IRON)
					var top := base+Y*height
					batch.box(top,Vector3(0.93,0.26,1.08),steel,frame)
					batch.beam(top,top+inward*1.96-Y*(height-1.02),0.22,steel)
				batch.rock(base+Y*0.23,Vector3(1.49,1.2,1.18),IRON,frame)
				if noise<0.03:
					batch.rock(base+Y*0.52,Vector3(1.68,0.73,1.21),RED.darkened(0.36),twist)
				else:
					var sheet := twist*Basis(Vector3.BACK,noise*0.45)
					batch.box(base+Y*0.77,Vector3(1.44,0.18,0.96),steel,sheet)
					batch.box(base+Y*0.77+sheet.y*0.12,Vector3(0.19,0.11,0.99),IRON,sheet)
			QUAY, PARCELS:
				if high:
					height=1.88+patina*0.41
					batch.box(base+Y*(0.5*height-0.1),Vector3(0.91,height+0.2,0.93),OAK.darkened(0.21),frame)
					for j in 3:
						batch.box(base+Y*(0.33+j*0.68),Vector3(0.95,0.12,0.98),IRON,frame)
				else:
					batch.box(base+Y*0.19,Vector3(0.97,0.64,0.78),OAK.darkened(0.43),twist)
					if kind==PARCELS and noise<0:
						var awning := twist*Basis(Vector3.BACK,noise*0.45)
						batch.box(base+Y*0.58,Vector3(0.95,0.49,0.89),IRON,twist)
						for j in 3:
							var cloth := base+Y*0.84+awning.x*(j-1)*0.31
							batch.box(cloth,Vector3(0.31,0.12,0.97),plaster if j==1 else RED,awning)
					else:
						for j in (1 if noise<0 else 2):
							var bag := base+Y*(0.66+j*0.31)
							batch.sandbag(bag,Vector3(1.02,0.38,0.92),plaster.lightened(0.12*j),twist)
		if i%2==1 or noise<-0.3:
			var fragment := center+step.orthogonal()*(1.14+noise*0.52)
			var tone := plaster.lerp(RED,absf(noise))
			batch.rock(_on(fragment,0.086),Vector3(0.69,0.27,0.48),tone,twist)
			for j in 3:
				var chip := fragment+Vector2.from_angle(2.8*j+noise)*(0.36+j*0.32)
				batch.box(_on(chip,0.056),Vector3(0.41,0.14,0.24),tone.darkened(j*0.22),Basis(Y,j+noise))


# West boiler house to the central press. The two hall walls carry the
# whole truss, keeping the striped lane open and the lowest brace over 4 m.
func _pipe_bridge() -> void:
	var center := _on(Vector2(-204,-204),4.52)+Vector3(-25.75,0,-6)
	var axis := Basis(Vector3.BACK,PI/2)
	var rust := Color("a46138")
	for side: float in [-1,1]:
		var rail := center+Vector3.BACK*side*0.9
		batch.box(rail,Vector3(15.62,0.21,0.17),IRON)
		batch.box(rail+Y*1.1,Vector3(15.62,0.16,0.2),rust)
		for i in 10:
			var a := rail+Vector3.RIGHT*(i-5)*1.55
			batch.beam(a+Y*1.1*(i%2),a+Vector3(1.55,1.1*(1-i%2),0),0.13,IRON)
		var pipe := center+Vector3(0,0.59,side*0.43)
		batch.cylinder(pipe,0.36,15.7,rust if side>0 else Color("949689"),axis)
		for x: float in [-7.54,-3.1,3.1,7.54]:
			batch.cylinder(pipe+Vector3.RIGHT*x,0.424,0.17,IRON,axis)
		var anchor := center+Vector3.RIGHT*side*7.63
		batch.box(anchor+Y*0.43,Vector3(0.34,1.67,2.16),IRON)
		batch.box(anchor-Vector3.RIGHT*side*4.53,Vector3(0.29,0.32,2.06),IRON)


# Prefer a space on the working side of the yard. Avoid a road, landing,
# or steep patch if neighbouring streets are moved in the map data.
func _yard_base(sites: Array, size: Vector2) -> Vector3:
	for p: Vector2 in sites:
		var rect := Rect2(p-size*0.5,size)
		if not _clear(rect,1.4):
			continue
		var base := _on(p)
		var flat := true
		for point: Vector2 in [rect.position,rect.end,rect.position+E*size.x,rect.position+S*size.y]:
			if absf(ground.height_at(point)-base.y)>0.41:
				flat=false
				break
		if flat:
			_reserve(rect)
			return base
	return Vector3.INF


# A stripped crawler on timber chocks, opposite the complete tractor.
func _assembly_bay() -> void:
	# Flat apron east of the trench, leaving its southern approach open.
	var p := Vector2(-135, -171)
	if not _stack(p, Vector2(5.56, 3.15), 1.35):
		return
	var base := _on(p)
	var wheel := Basis(Vector3.RIGHT,PI/2)
	for side: float in [-1,1]:
		var track := base+Vector3.BACK*side*1.1
		var cradle := base+Vector3.RIGHT*side*1.57
		batch.box(cradle-Y*0.17,Vector3(0.59,1.04,3.1),OAK.darkened(0.35))
		batch.box(cradle+Y*0.81,Vector3(0.44,0.45,2.02),RED)
		batch.box(track+Y*0.78,Vector3(4.59,0.76,0.65),IRON)
		for i in 6:
			var hub := track+Vector3((i-2.5)*0.91,0.8,0)
			batch.cylinder(hub,0.46,0.77,IRON,wheel)
			batch.cylinder(hub,0.34,0.8,Color("9f6c43"),wheel)
			batch.cylinder(hub,0.15,0.86,IRON,wheel)
			batch.box(hub+Y*0.46,Vector3(0.85,0.18,0.84),IRON.lightened(0.13))
	batch.box(base+Y*1.1,Vector3(4.7,0.38,1.44),RED.darkened(0.36))
	batch.cylinder(base+Vector3(-0.9,1.26,0),0.68,0.24,IRON)


# The bridge crane spans the western delivery lane. Only its two bogies
# stand on the ground. The sling clears a truck and leaves the crossing open.
func _forge_crane() -> void:
	var west := Rect2(-273.96,-173.5,1.92,5.0)
	var east := Rect2(-259.96,-173.5,1.92,5.0)
	if not _clear(west) or not _clear(east):
		return
	var paint := Color("b47c39")
	var lintel := _on(Vector2(-266,-171),6.06)
	for rect: Rect2 in [west,east]:
		_reserve(rect)
		var p := rect.get_center()
		var head := Vector3(p.x,lintel.y,p.y)
		batch.box(head,Vector3(1.84,0.53,1.61),IRON)
		batch.box(_on(p,0.34),Vector3(1.92,1.41,5.0),IRON)
		for side: float in [-1,1]:
			var base := _on(p+S*side*1.91,0.47)
			batch.box(base,Vector3(1.76,1.13,0.99),paint)
			for flank: float in [-1,1]:
				var toe := base+Vector3.RIGHT*flank*0.71
				var cap := head+Vector3(flank*0.71,0,side*0.54)
				batch.beam(toe,cap,0.36,paint)
				batch.beam(toe,toe.lerp(cap,0.5)-Vector3.BACK*side*2.43,0.18,IRON)
	for side: float in [-1,1]:
		var girder := lintel+Vector3(0,0.36,side*0.59)
		batch.box(girder,Vector3(17,0.21,0.28),paint)
		batch.box(girder+Y,Vector3(17,0.18,0.31),IRON)
		for i in 14:
			var a := girder+Vector3.RIGHT*((i-7)*1.21)
			batch.beam(a+Y*(i%2),a+Vector3(1.21,1-i%2,0),0.16,paint)
	var trolley := lintel+Vector3(-3.72,1.71,0)
	batch.box(trolley,Vector3(2.76,0.64,1.87),RED.darkened(0.28))
	batch.cylinder(trolley+Y*0.46,0.39,1.61,IRON,Basis(Vector3.BACK,PI/2))
	var block := trolley-Y*3.06
	for side: float in [-1,1]:
		batch.beam(trolley+Vector3.RIGHT*side*0.69,block+Vector3.RIGHT*side*0.29,0.06,IRON)
	batch.box(block,Vector3(0.91,0.72,0.58),paint)
	batch.beam(block,block-Y*0.83,0.17,IRON)
	batch.beam(block-Y*0.83,block+Vector3(0.43,-0.59,0),0.14,IRON)


# Two wheelsets stay on their jacks beside the tram shed. A broken
# third axle lies south of the gap, with a single wheel off its journal.
func _wheelsets(p: Vector2, broken: bool) -> void:
	var size := Vector2(3.48,1.58 if broken else 4.12)
	var rect := Rect2(p-size*0.5,size)
	if not _clear(rect):
		return
	_reserve(rect)
	vaults.append(rect)
	var axle := Basis(Vector3.BACK,PI/2)
	for side: float in [-1,1]:
		var base := _on(p+E*side*1.18)
		batch.box(base,Vector3(0.65,0.68,size.y),OAK.darkened(0.38))
		if not broken:
			batch.box(base+Y,Vector3(0.76,0.38,3.49),IRON)
			for i in 4:
				batch.cylinder(base+Vector3(side*0.38,0.83,(i-1.5)*0.26),0.115,0.77,RED)
	for i in (1 if broken else 2):
		var hub := _on(p if broken else p+S*(i*2-1)*1.26,0.89)
		if broken:
			batch.cylinder(hub-Vector3.RIGHT*0.73,0.19,1.64,IRON,axle)
		else:
			batch.cylinder(hub,0.19,3.06,IRON,axle)
		for side: float in [-1,1]:
			var loose := broken and side>0
			var center := hub+Vector3.RIGHT*side*1.04
			var turn := Basis.IDENTITY if loose else axle
			if loose:
				center = _on(p+E*0.99,0.44)
			batch.cylinder(center,0.69,0.32,IRON.lightened(0.18),turn)
			batch.cylinder(center,0.57,0.41,RED.darkened(0.46),turn)
			batch.cylinder(center,0.27,0.57,IRON,turn)


# Half-stripped fishing launch on the north quay. The bow is open down
# to its frames, and the two heavy trestles are sunk into the sloping bank.
func _boatyard() -> void:
	var base := _yard_base([Vector2(400,-100),Vector2(398,-96),Vector2(401,-111),
			Vector2(400,-125),Vector2(418,-74)],Vector2(3.23,8.48))
	if not base.is_finite():
		return
	var hull := Color("456768")
	for z: float in [-2.1,1.83]:
		var step := base+Vector3.BACK*z
		batch.box(step,Vector3(3.21,0.91,0.72),OAK.darkened(0.49))
		for side: float in [-1,1]:
			batch.beam(step+Vector3.RIGHT*side*1.5,step+Vector3(side,1.23,0),0.24,OAK)
	batch.box(base+Y*0.7,Vector3(0.88,0.56,7.6),OAK)
	batch.box(base+Vector3(0,1.29,3.96),Vector3(2.36,1.47,0.26),hull)
	for side: float in [-1,1]:
		var stern := base+Vector3(side*1.09,1.83,3.96)
		var beam := base+Vector3(side*1.39,1.83,-1.3)
		var bow := base+Vector3(0,2.15,-4.1)
		for i in 6:
			var rib := Vector3(0,0.82,3.46-i*1.22)
			batch.beam(base+rib,base+rib+Vector3(side*(1.19 if i<5 else 0.84),1.0,0),0.18,OAK)
			if i%2 and side<0:
				batch.box(base+rib+Y*0.59,Vector3(1.8,0.14,0.54),OAK.darkened(0.28))
		for i in 4:
			var drop := Vector3(side*i*0.18,i*0.32,0)
			var paint := Color("c8b693") if i==0 else hull.darkened(0.09*i)
			batch.beam(stern-drop,beam-drop,0.36,paint)
			if side<0 or i<2:
				batch.beam(beam-drop,bow-Y*drop.y,0.36,paint)
	var yard := Vector2(base.x,base.z)
	_cable_drum(yard+Vector2(-1.91,6.35))
	_stock(yard+Vector2(1.4,-7.9),false)


# South mill loading point. A rusted belt rises beside the open hopper;
# its discharge chute faces the sacks, leaving the cross-yard lane free.
func _grain_loader() -> void:
	var base := _yard_base([Vector2(140,222),Vector2(139,224),Vector2(145,224)],Vector2(5.62,3.78))
	if not base.is_finite():
		return
	var paint := Color("b28c48")
	var mouth := base+Vector3(-0.9,4.97,0)
	var outlet := mouth-Y*3.58
	for side: float in [-1,1]:
		var rail := mouth+Vector3.BACK*side*1.65
		for end: float in [-1,1]:
			var corner := rail+Vector3.RIGHT*end*1.65
			batch.beam(corner-Y*5.44,corner,0.26,IRON)
			batch.beam(corner-Y*5.02,rail-Y*2.67,0.17,RED)
			batch.beam(corner-Y*1.35,outlet,0.31,IRON)
		for i in 5:
			var tint := paint.darkened(0.046*(i%3))
			var span := 3.42-i*0.41
			var offset := Vector3(side*span*0.49,-0.73-i*0.61,0)
			batch.box(mouth+offset,Vector3(0.15,0.68,span),tint)
			batch.box(mouth+offset.rotated(Y,PI/2),Vector3(span,0.69,0.15),tint)
	batch.box(mouth-Y*1.11,Vector3(2.95,0.32,2.94),OAK.darkened(0.43))
	batch.box(outlet-Y*0.72,Vector3(1.45,2.31,1.27),RED.darkened(0.32))
	var lift := base+Vector3(2.04,0,0.6)
	batch.box(lift+Y*3.31,Vector3(0.97,7.5,1.17),IRON)
	batch.cylinder(lift+Y*6.92,0.67,1.38,RED,Basis(Vector3.RIGHT,PI/2))
	batch.beam(lift+Y*6.63,mouth-Y*0.31,0.65,paint)
	for i in 6:
		batch.box(lift+Y*(0.83+i),Vector3(1.04,0.12,1.23),RED)


# Salvaged timber gangway on the riverbank. Several boards are missing
# at the landward end. Vault the low trestles or bypass through the quay.
func _slipway(p: Vector2) -> void:
	var rect := Rect2(p-Vector2(4.63,1.27),Vector2(9.26,2.54))
	if not _clear(rect):
		return
	_reserve(rect)
	vaults.append(rect)
	for side: float in [-1,1]:
		var a := p+S*side*0.91
		batch.beam(_on(a+E*4.57,0.26),_on(a+W*4.57,0.97),0.34,IRON)
		var heel := _on(a+W*3.35,0.39)
		batch.box(heel,Vector3(0.76,1.27,0.72),OAK.darkened(0.51))
	for i in 17:
		if i in [1,5,6]:
			continue
		var noise := sin(i*4.56)
		var slat := _on(p+E*(i-8)*0.54,0.87-(i-8)*0.042)
		var tilt := Basis(Y,0.046*noise)*Basis(Vector3.BACK,-0.078)
		batch.box(slat,Vector3(0.48,0.19,2.49),OAK.darkened(0.17+noise*0.13),tilt)
	var winch := _on(p+W*2.61,1.41)
	var drum := Basis(Vector3.RIGHT,PI/2)
	batch.cylinder(winch,0.32,1.68,IRON,drum)
	for side: float in [-1,1]:
		batch.cylinder(winch+Vector3.BACK*side*0.71,0.47,0.13,RED,drum)


func _tram_district() -> void:
	# A worker leaving the sheds can follow the red sawtooth workshops,
	# cut south down the machine alley, or pass through the triangular market.
	_block(Rect2(100,-147,49,35),"works","WNS",16,9)
	_wheelsets(Vector2(207,-127),false)
	_wheelsets(Vector2(210,-118),true)
	_wall(Vector2(214,-134),S,4)
	_cable_drum(Vector2(208,-134))
	_house(222,-136,10,15,"works",W)
	_block(Rect2(229,-147,28,40),"works","NE",15,9)
	_block(Rect2(100,-95,55,14),"freight","N")
	_row(Vector2(156,-66),Vector2(208,-66),"works",S,18,7,5)
	_house(137,-80,12,8,"freight",S)
	_house(132,-32,14,10,"housing",W)
	_row(Vector2(146,-43),Vector2(186,-43),"housing",N,13)
	_block(Rect2(235,-110,25,38),"housing","EW",11)
	_house(250,-56,18,10,"market",E)
	_house(240,-42,10,13,"housing",W)
	_block(Rect2(117,-23,56,22),"housing","SNE",11)
	_row(Vector2(76,-111),Vector2(76,-89),"housing",E,11,7)
	_row(Vector2(-26,-119),Vector2(-1,-119),"works",N,16,11)
	_row(Vector2(6,-110),Vector2(36,-110),"housing",S,11,9)
	_house(53,-119,10,19,"housing",W)
	_house(58,-101,16,9,"market",S)
	# Stepped shopfronts follow the diagonal; the gaps behind them form a
	# second, sheltered approach via the theatre and the northern arcades.
	_row(Vector2(-35,-95),Vector2(-13,-95),"market",N,11,7)
	_house(17,-84,18,8,"market",N)
	_row(Vector2(-6,-69),Vector2(42,-69),"market",S,13,8)
	_house(49,-89,10,11,"market",E)
	_house(58,-78,9,8,"market",S)
	for i in 3:
		_house(104-i*13,-74+i*13,10,10,"market",W)
		_house(74-i*12,-98+i*12,9,9,"housing",E)
	# The old covered market spills out onto the inside of the dogleg.
	# Keep a way through between the stalls and the rear shop entrances.
	_house(55,-28,12,7,"market",N)
	_house(84,-34,16,10,"market",N)
	_house(104,-22,9,14,"housing",W)
	_row(Vector2(49,-7),Vector2(94,-7),"market",S,11,7,5)
	_row(Vector2(-38,1),Vector2(78,1),"market",N,12,8)
	_row(Vector2(-85,28),Vector2(-54,28),"market",S,14,7)
	_house(-40,34,14,11,"market",S)
	_house(-13,22,10,15,"market",W)
	_row(Vector2(3,17),Vector2(52,17),"market",S,14,7,6)
	_house(65,22,10,9,"housing",E)
	_row(Vector2(-114,5),Vector2(-48,5),"ruin",N,12,6)
	_block(Rect2(-116,-73,30,60),"ruin","NWES",12,7)
	_row(Vector2(-26,-73),Vector2(-26,-24),"market",E,12)
	for p: Vector2 in [Vector2(2,-82),Vector2(25,-73),Vector2(36,-79),Vector2(72,-34),Vector2(92,-24)]:
		_stall(p)
	for x in [-54,-37,-19,0,15,32,48,62]:
		_garden(Vector2(x,12))
	_stall(Vector2(57,-16),1)
	_stall(Vector2(66,-24),2)
	_stall(Vector2(91,-18),0)
	for z in [-123,-92,-42]:
		_stock(Vector2(213,z),true)


func _volga() -> void:
	# Quays and long warehouses follow the water. Parallel streets lead to
	# short, paired residential courts, then to the elevated railway abutment.
	_row(Vector2(391,-132),Vector2(391,-82),"freight",W,17,9,6)
	_house(396,-64,13,18,"works",E)
	_house(425,-123,10,23,"freight",W)
	_house(420,-91,13,16,"works",W)
	_house(427,-66,8,18,"freight",W)
	_boatyard()
	_block(Rect2(374,-33,54,27),"freight","NE",18,9)
	_block(Rect2(373,57,55,30),"freight","NS",20,10)
	_row(Vector2(424,103),Vector2(424,153),"freight",W,23,10)
	_row(Vector2(378,103),Vector2(378,157),"freight",E,18,9)
	_slipway(Vector2(424,216))
	_wall(Vector2(385,176),S,3)
	_house(378,200,8,15,"freight",E)
	_cable_drum(Vector2(385,199))
	_house(391,222,12,7,"ruin",N)
	_block(Rect2(404,224,28,81),"freight","ENW",16,8)
	for p: Vector2 in [Vector2(404,-121),Vector2(415,-108),Vector2(409,-74),Vector2(406,-53),
			Vector2(391,69),Vector2(409,111),Vector2(398,124),Vector2(413,148),Vector2(408,234)]:
		_stock(p,false)
	_block(Rect2(293,-161,19,63),"housing","WE",16,7)
	_row(Vector2(357,-168),Vector2(357,-122),"housing",E,17,9,6)
	_house(363,-99,11,18,"housing",E)
	_row(Vector2(308,-96),Vector2(347,-96),"market",S,13)
	_wash_line()
	_block(Rect2(281,-72,61,36),"housing","NSW",12)
	_block(Rect2(348,-72,25,17),"housing","N",11)
	_block(Rect2(299,-242,68,58),"housing","ESW",16)
	_block(Rect2(168,-218,72,49),"works","WNS",19,10)
	_row(Vector2(172,-235),Vector2(211,-235),"freight",S,17)
	_block(Rect2(236,-11,54,47),"housing","NWES",12)
	_block(Rect2(301,6,45,30),"ruin","SE",10)
	_block(Rect2(235,59,62,44),"freight","NWE",16,8)
	_block(Rect2(312,86,39,33),"ruin","ESW",12)
	_row(Vector2(241,170),Vector2(348,170),"ruin",S,13,7,6)
	for z in [-228,-209,-191]:
		_garden(Vector2(333,z))
	for x in [248,267,288,328]:
		_rubble(Vector2(x,119))


# The laundry court runs diagonally behind the workers' flats. Only the
# posts are solid. The torn sheets hang high enough to pass underneath.
func _wash_line() -> void:
	var a := Vector2.INF
	var span := Vector2(10,4)
	for p: Vector2 in [Vector2(319,-114),Vector2(333,-112),Vector2(317,-110),Vector2(339,-114)]:
		if _clear(Rect2(p,Vector2.ZERO).grow(0.17),1.0) and _clear(Rect2(p+span,Vector2.ZERO).grow(0.17),1.0):
			a=p
			break
	if not a.is_finite():
		return
	var b := a+span
	var start := _on(a,4.25)
	var end := _on(b,4.42)
	var sag := start.lerp(end,0.5)-Y*0.55
	for point: Vector2 in [a,b]:
		_reserve(Rect2(point,Vector2.ZERO).grow(0.17))
		batch.beam(_on(point,-0.34),_on(point,4.62),0.29,OAK.darkened(0.43))
	batch.beam(start,sag,0.053,IRON)
	batch.beam(sag,end,0.053,IRON)
	var cloth := Basis(Y,-(b-a).angle())*Basis(Vector3.RIGHT,-0.18)
	for i in 8:
		if i in [3,5,6]:
			continue
		var hook := start.lerp(sag,(i+1)*0.21) if i<4 else end.lerp(sag,(8-i)*0.21)
		var length := 1.07+0.39*sin(i*4.1)
		var tint := Color("938370") if i%3 else Color("4e5d62")
		batch.box(hook-cloth.y*length*0.5,Vector3(1.08,length,0.064),tint,cloth)


func _foundry() -> void:
	# Coal line, then tool shops, then an open apron in front of the three
	# factory gates. Tall striped flues are visible above the shallow sheds.
	# The coal spur runs around a loading bay that survived the bombing.
	# Its deep apron faces the bent road. A parallel service lane slips
	# behind the repair shed and emerges by the western factory gate.
	_house(-294,-164,10,17,"freight",W)
	_forge_crane()
	_house(-273,-155,12,9,"works",E)
	_house(-231,-170,15,9,"ruin",S)
	_stock(Vector2(-257,-151),true)
	_cable_drum(Vector2(-282,-169))
	_house(-220,-165,12,8,"works",S)
	_house(-188,-170,12,11,"freight",W)
	_house(-124,-171,12,15,"freight",E)
	_pipe_bridge()
	_assembly_bay()
	_house(-282,-231,11,16,"works",E)
	_house(-251,-233,23,7,"freight",N)
	_cable_drum(Vector2(-234,-233))
	_house(-215,-235,13,8,"ruin",N)
	_house(-196,-258,17,11,"works",W)
	_stock(Vector2(-189,-233),true)
	_house(-156,-234,24,9,"freight",N)
	_house(-124,-230,11,17,"works",W)
	_block(Rect2(-303,-227,20,57),"works","W",22,10)
	_block(Rect2(-179,-309,61,55),"works","WES",19,9)
	_row(Vector2(-292,-278),Vector2(-220,-278),"freight",S,16)
	_house(-294,-122,14,20,"works",W)
	_house(-270,-122,19,9,"freight",N)
	_house(-244,-114,10,13,"works",E)
	# The opening between the yard wall and pipe stack leads to the service lane.
	_wall(Vector2(-273,-128),E,3)
	_stock(Vector2(-254,-126),true)
	_cable_drum(Vector2(-249,-127))
	_wall(Vector2(-224,-139),E,2)
	_stock(Vector2(-255,-118),true)
	_wall(Vector2(-282,-111),E,3)
	_block(Rect2(-219,-141,83,48),"freight","NESW",21,9)
	_row(Vector2(-319,-69),Vector2(-284,-69),"freight",S,16,9)
	_house(-265,-78,15,13,"freight",N)
	_house(-242,-70,18,10,"works",S)
	_house(-215,-68,16,8,"freight",N)
	_row(Vector2(-302,-34),Vector2(-238,-34),"freight",N,18,10)
	_block(Rect2(-295,-19,49,24),"works","NS",18,9)
	_row(Vector2(-235,-5),Vector2(-161,-5),"market",S,10)
	_block(Rect2(-102,-121,51,25),"ruin","NS",14)
	_row(Vector2(-91,-160),Vector2(-49,-160),"ruin",S,13,7,9)
	_house(-28,-163,19,13,"works",S)
	_house(10,-152,13,11,"ruin",W)
	_row(Vector2(50,-172),Vector2(102,-172),"ruin",S,13,8,6)
	for x in [-295,-257,-185,-132]:
		_flue(Vector2(x,-116))
		_stock(Vector2(x,-105),true)
		_stock(Vector2(x,-58),false)
	for p: Vector2 in [Vector2(-330,-214),Vector2(-324,-192),Vector2(-327,-167),
			Vector2(-326,-158),Vector2(-322,-123)]:
		_stock(p,true)


func _south_bank() -> void:
	# An open, tree-lined parade ends at the market. Beyond it, grain bins,
	# canvas pallets and long sheds replace the retail and residential plots.
	_block(Rect2(-101,59,44,35),"market","NWS",14)
	_block(Rect2(-43,60,44,32),"housing","NSE",13)
	_house(-12,56,9,11,"ruin",W)
	_house(20,52,16,9,"market",N)
	_house(41,50,11,15,"housing",E)
	_row(Vector2(15,85),Vector2(56,85),"housing",S,15,10)
	_block(Rect2(-116,121,59,59),"market","ESW",12,8)
	_row(Vector2(4,107),Vector2(60,107),"housing",N,15,9,5)
	_house(17,130,17,10,"works",S)
	_house(43,124,12,13,"housing",E)
	for p: Vector2 in [Vector2(-52,64),Vector2(-48,78),Vector2(-51,86),
			Vector2(4,51),Vector2(7,71),Vector2(11,80),Vector2(9,97)]:
		_garden(p)
	_block(Rect2(92,21,80,60),"housing","NSW",15)
	_block(Rect2(183,18,27,47),"ruin","NE",12)
	_row(Vector2(92,100),Vector2(92,149),"freight",E,21,9)
	_block(Rect2(170,102,46,48),"freight","WES",20,10)
	_block(Rect2(113,175,78,27),"freight","NW",19,9)
	_house(121,210,13,10,"ruin",S)
	_house(137,208,11,14,"works",E)
	_house(161,210,19,9,"freight",S)
	_house(184,205,10,16,"works",W)
	_house(123,236,14,9,"ruin",N)
	_house(139,241,11,16,"works",E)
	_house(166,238,27,10,"freight",N)
	_block(Rect2(22,210,51,74),"freight","NWE",17,8)
	_block(Rect2(-73,208,38,65),"ruin","WS",11)
	_block(Rect2(-175,238,63,52),"ruin","NEW",12)
	_block(Rect2(168,270,51,38),"works","SW",17,8)
	for p: Vector2 in [Vector2(163,112),Vector2(157,123),Vector2(162,139),
			Vector2(196,114),Vector2(192,127),Vector2(198,134)]:
		_stock(p,false)
	_grain_loader()
	_stock(Vector2(128,226),false)
	_stock(Vector2(155,220),false)
	_stock(Vector2(162,224),false)


func _west() -> void:
	# The front has torn a wedge through the department-store district.
	# Preserve the surviving shop windows to the east and broken walls west.
	_block(Rect2(-235,27,45,52),"ruin","NWE",11)
	_house(-247,70,10,15,"ruin",W)
	_block(Rect2(-179,27,38,59),"market","NESW",12)
	_house(-132,51,13,18,"market",E)
	_row(Vector2(-235,117),Vector2(-215,117),"market",N,11)
	_house(-197,105,18,8,"market",N)
	_row(Vector2(-176,118),Vector2(-144,118),"market",N,13)
	_house(-231,208,11,14,"ruin",W)
	_row(Vector2(-211,213),Vector2(-173,213),"market",S,14)
	_house(-150,198,14,9,"market",N)
	_block(Rect2(-290,90,28,79),"ruin","EWS",10)
	_block(Rect2(-358,6,43,52),"works","WES",16,8)
	_block(Rect2(-356,81,34,54),"ruin","NWE",12)
	_block(Rect2(-391,-164,39,70),"ruin","NW",12)
	_row(Vector2(-460,-111),Vector2(-433,-111),"housing",S,10)
	_block(Rect2(-470,-40,88,56),"works","NS",19,10)
	_block(Rect2(-448,109,33,92),"freight","NE",17,10)
	_block(Rect2(-275,250,55,60),"works","SW",19,8)
	for p in [Vector2(-226,51),Vector2(-210,74),Vector2(-153,70),Vector2(-278,111),
			Vector2(-315,12),Vector2(-329,-10),Vector2(-357,148),Vector2(-388,211)]:
		_rubble(p)


func _ridge_and_outskirts() -> void:
	# Filter beds and the remains of the pump house mark the shoulder above
	# the factory. Leave the centre open from the service road to the trench.
	# The surviving wall courses follow the hill individually. A level floor
	# across either wreck would disappear into the uphill face.
	for site: Rect2 in [Rect2(51,-324,10,6),Rect2(24,-307,9,6)]:
		if _clear(site,1.7):
			_shell(site,false)
	_wall(Vector2(46,-324),E,2)
	_wall(Vector2(35,-306),S,3)
	_stock(Vector2(52,-318),true)
	_stock(Vector2(39,-322),true)
	# Two lengths of old field telephone line lead to opposite approaches.
	# A snapped span leaves its spool on the protected side of the rise.
	_telephone([[93,-343],[75,-331],[57,-310],[39,-316],[23,-302],[10,-295]])
	_telephone([[-115,-309],[-97,-292],[-83,-274],[-70,-257],[-57,-242],[-47,-220],[-33,-200],[-26,-180]])
	for p: Vector2 in [Vector2(-67,-253),Vector2(-43,-226),Vector2(41,-318),Vector2(50,-316),Vector2(82,-337)]:
		_cable_drum(p)
	# Beyond the front streets the blocks fray into workshops and loading bays.
	_block(Rect2(-453,-175,26,74),"works","NW",18,8)
	_block(Rect2(-381,-257,34,48),"freight","ES",16)
	_row(Vector2(-302,-206),Vector2(-280,-206),"ruin",W,10,7)
	_row(Vector2(-333,292),Vector2(-294,292),"housing",S,12,6)
	_row(Vector2(-391,230),Vector2(-391,273),"ruin",W,11,6,5)
	_row(Vector2(-182,313),Vector2(-112,313),"housing",N,12,7,6)
	_block(Rect2(-58,274,38,33),"works","WS",15,9)
	_row(Vector2(30,304),Vector2(134,304),"freight",S,20,9,8)
	_block(Rect2(246,214,57,27),"housing","NW",13,7)
	_row(Vector2(327,218),Vector2(327,278),"ruin",E,11,7,6)
	_block(Rect2(378,-263,37,42),"freight","NS",14,8)
	_row(Vector2(259,-245),Vector2(283,-245),"ruin",N,11,7)
	for p: Vector2 in [Vector2(-46,298),Vector2(-23,308),Vector2(65,315),Vector2(313,221),
			Vector2(407,-239),Vector2(-438,-142),Vector2(-362,-221)]:
		_stock(p,true)
		_cable_drum(p+Vector2(5,-1))
	batch.flush(self)


func _telephone(path: Array) -> void:
	var previous := Vector3.ZERO
	for i in path.size():
		var p := Terrain.point(path[i])
		var foot := Rect2(p,Vector2.ZERO).grow(0.19)
		if not _clear(foot,1.7):
			previous = Vector3.ZERO
			continue
		_reserve(foot)
		var broken := i%5==3
		var crown := _on(p,1.73 if broken else 5.35+0.45*sin(i))+Vector3(0.39*sin(i),0,0.27*cos(i))
		batch.beam(_on(p,-0.32),crown,0.31,OAK.darkened(0.51))
		batch.box(_on(p,1.05),Vector3(0.34,0.31,0.33),Color("bc9571"))
		if broken:
			var end := _on(p+Vector2(2.16,1.91),0.13)
			batch.beam(crown,end,0.25,OAK)
			batch.beam(end-Vector3.RIGHT,end+Vector3.RIGHT,0.18,IRON)
			previous = Vector3.ZERO
			continue
		batch.box(crown,Vector3(2.71,0.18,0.18),OAK)
		for side: float in [-1,1]:
			var off := Vector3(side,0.21,0)
			batch.cylinder(crown+off,0.14,0.29,Color("cab28b"))
			if previous != Vector3.ZERO:
				var sag := previous.lerp(crown,0.5)+off-Y*(0.81+side*0.17)
				batch.beam(previous+off,sag,0.044,IRON)
				batch.beam(sag,crown+off,0.044,IRON)
			elif i>0:
				var tail := crown+off-Y*2.87
				batch.beam(crown+off,tail,0.047,IRON)
				batch.beam(tail,tail-Y*0.54+Vector3.RIGHT*0.4,0.047,IRON)
		previous = crown


func _cable_drum(p: Vector2) -> void:
	var rect := Rect2(p,Vector2.ZERO).grow(0.68)
	if not _clear(rect):
		return
	_reserve(rect)
	vaults.append(rect)
	var axle := Basis(Vector3.BACK,PI/2)
	var hub := _on(p,0.64)
	for i in 6:
		batch.cylinder(hub+Vector3.RIGHT*(i-2.5)*0.16,0.49,0.144,IRON,axle)
	for side: float in [-1,1]:
		batch.cylinder(hub+Vector3.RIGHT*side*0.51,0.68,0.12,OAK,axle)
		batch.cylinder(hub+Vector3.RIGHT*side*0.58,0.21,0.09,IRON,axle)
	for i in 9:
		var a := p+Vector2(0.49*sin(i),i*0.34)
		var b := p+Vector2(0.49*sin(i+1),(i+1)*0.34)
		batch.beam(_on(a,0.078),_on(b,0.078),0.082,IRON)


func _street_fronts() -> void:
	# Forecourts meet the tracks, so the shops share a pavement and freight
	# can be followed from the train platforms to the gates of the foundry.
	paving.assign([Rect2(-35,-98,67,30),Rect2(-10,-69,48,54),Rect2(41,-37,62,34),
		Rect2(-48,0,116,25),Rect2(93,-120,112,35),Rect2(-226,-45,73,38),
		Rect2(-272,-186,135,21),Rect2(293,-154,64,57),Rect2(103,111,82,36),
		Rect2(-239,113,97,72)])
	# Leave a line through the middle of the market. The broken shop walls
	# screen the rear alleys from the tram approach.
	for p in [Vector2(131,-88),Vector2(99,-53),Vector2(74,-54),Vector2(44,-73),
			Vector2(135,-30),Vector2(85,-13),Vector2(-29,14),Vector2(28,13),
			Vector2(-92,-18),Vector2(-150,-28),Vector2(301,-114),Vector2(354,-107),
			Vector2(284,115),Vector2(300,99),Vector2(269,152),Vector2(-38,171)]:
		_rubble(p)
	for p in [Vector2(88,-71),Vector2(94,-71),Vector2(104,-61),Vector2(114,-68),
			Vector2(-7,12),Vector2(-43,13)]:
		_stall(p)
	_stall(Vector2(48,-21),0)
	_stall(Vector2(75,-17),1)
	for p in [Vector2(87,-107),Vector2(81,-91),Vector2(68,-76),Vector2(49,-62),
			Vector2(80,-68),Vector2(67,-56),Vector2(54,-43),Vector2(100,-84),
			Vector2(102,-49),Vector2(120,-48),Vector2(118,-87),Vector2(136,-85),
			Vector2(305,-122),Vector2(346,-115),Vector2(331,-108),Vector2(314,-105)]:
		_garden(p)
	# Yard walls run beside the route; separated courses create breaches.
	for x in [-298,-276,-246,-218,-192,-169,-141]:
		_wall(Vector2(x,-178),E,3)
		_wall(Vector2(x,-89),E,4)
	for x in [92,112,158,203,246,288,321]:
		_wall(Vector2(x,53),E,3)
	for x in [109,123,144,166,184,206]:
		_wall(Vector2(x,-84),E,3)
	# The damaged workers' courtyard opens east into the lane at the bend.
	_wall(Vector2(373,-98),S,2)
	for z in [-155,-136,-69,-14,12,59,103,141,209,258]:
		_wall(Vector2(369,z),S,4)
	for edge in buildings:
		var rect: Rect2 = edge.rect
		var seed := absi(hash(rect.position)) % 11
		var outward := S if rect.size.x>=rect.size.y else E
		var p := rect.get_center()+outward*(rect.size.dot(outward)*0.5+3.1)
		if seed < 3:
			_wall(p,outward.orthogonal(),2)
		elif seed < 6:
			_lamp(p)
		elif seed == 8:
			_rubble(p)
		elif seed == 9:
			_stock(p,edge.style == "works")
		# Roof shards are visual only. Stay inside the frontage setback.
		if seed%3==0:
			var at := rect.get_center()+outward*(rect.size.dot(outward)*0.5+0.58)
			for j in 8:
				var point := at+outward.orthogonal()*((j-4)*0.65)+outward*absf(sin(j))
				batch.rock(_on(point,0.07),Vector3(0.82,0.45,0.65),RED.darkened((j%4)*0.17),Basis(Y,j))
		if seed == 0:
			batch.flush(self)


func _wall(start: Vector2, axis: Vector2, count: int) -> void:
	for i in count:
		var p := start+axis*i*3.15
		var size := axis.abs()*3.06+axis.orthogonal().abs()*0.59
		var rect := Rect2(p-size/2,size)
		if not _clear(rect,0.06):
			continue
		_reserve(rect)
		vaults.append(rect)
		var a := p-axis*1.51
		var b := p+axis*1.51
		var seed := absi(hash(p))
		var h := 0.61+0.06*(seed%8)
		var brick := RED.lerp(Color("50443e"),(seed%17)*0.046)
		var damage := 0.23+0.05*(seed%6)
		for j in 3:
			var y := h*j*0.49-0.13
			batch.beam(_on(a,y),_on(b,y),0.48,brick.darkened(0.08*j))
		if seed%3:
			batch.box(_on(a,0.52),Vector3(0.58,1.59,0.58),IRON)
			batch.box(_on(a,1.35),Vector3(0.68,0.16,0.68),Color("9a8774"))
		else:
			batch.beam(_on(a,h+0.16),_on(a.lerp(b,damage),h+0.17),0.27,brick)
			batch.rock(_on(a+axis.orthogonal()*0.51,0.09),Vector3(0.87,0.4,0.69),brick,Basis(Y,damage))


func _lamp(p: Vector2) -> void:
	var rect := Rect2(p-Vector2.ONE*0.21,Vector2.ONE*0.42)
	if not _clear(rect):
		return
	_reserve(rect)
	var base := _on(p)
	batch.cylinder(base+Y*0.48,0.21,1.13,IRON)
	var scar := sin(p.x*2.18+p.y)
	if scar>0.32:
		var stump := base+Vector3(0.24,1.56+scar*0.62,0.09)
		var arm := stump+Vector3(1.13*scar,-0.24,0.51)
		batch.beam(base+Y*0.89,stump,0.19,IRON)
		batch.beam(stump,arm,0.14,IRON)
		batch.beam(arm,arm-Y*0.64,0.05,IRON)
		return
	batch.cylinder(base+Y*2.41,0.107,4.88,IRON)
	batch.cylinder(base+Y*4.56,0.4,0.16,IRON)
	batch.cylinder(base+Y*4.97,0.31,0.74,Color("ffde8a"))
	batch.cone(base+Y*5.55,0.62,0.54,IRON)


func _garden(p: Vector2) -> void:
	var rect := Rect2(p-Vector2(1.65,0.72),Vector2(3.3,1.44))
	if not _clear(rect,1.8):
		return
	_reserve(rect)
	var base := _on(p)
	batch.box(base,Vector3(3.3,1,1.44),Color("63594b"))
	batch.box(base+Y*0.51,Vector3(3,0.12,1.18),Color("3e342b"))
	var scar := absi(hash(p))%7
	if scar==0:
		vaults.append(rect)
		for i in 5:
			batch.rock(base+Vector3((i-2)*0.61,0.62,0.16*sin(i)),Vector3(0.76,0.68,0.88),RED.darkened(i*0.17))
		return
	var crown := base+Vector3(cos(p.y)*0.43,2.1+0.42*scar,sin(p.x)*0.43)
	batch.beam(base,crown,0.32,IRON)
	for i in 4:
		var tip := crown+Y*(0.51*i)+Vector3.RIGHT.rotated(Y,i*2.4+p.x)*1.08
		batch.beam(base.lerp(crown,0.46+0.14*i),tip,0.13,IRON)
		if scar>2:
			var leaves := Color("9c6831").lerp(Color("676736"),fposmod(p.x*0.04+i*0.35,0.84))
			batch.rock(tip,Vector3(2.5,2.65,2.18),leaves)


func _stock(p: Vector2, steel: bool) -> void:
	var seed := absi(hash(p))
	var turn := seed%3==0
	var size := Vector2(2.2,4.54) if turn else Vector2(4.54,2.2)
	var height := 1.68 if steel else 1.22
	if not _stack(p, size, height):
		# Keep a climbable load if only the other orientation fits.
		if not _stack(p, Vector2(size.y, size.x), height):
			return
		turn = not turn
	var base := _on(p)
	var frame := Basis(Y,PI/2) if turn else Basis.IDENTITY
	var grain := not steel and (p.y>205 or seed%5<2)
	if grain:
		batch.box(base+Y*0.26,Vector3(4.53,0.84,2.19),OAK.darkened(0.41),frame)
		var linen := Color("ab9065").lerp(Color("776347"),0.18*(seed%5))
		for i in 4:
			for j in 2:
				var center := base+frame*Vector3((i-1.5)*1.09,0.89,(j-0.5)*1.05)
				var turn_bag := sin(i*3+j+p.y)
				batch.sandbag(center,Vector3(1.19,0.68,1.12),linen.darkened(0.1*turn_bag),frame*Basis(Y,0.14*turn_bag))
		if floori(p.x+p.y)%2:
			var tarp := base-frame.x*0.56
			var canvas := Color("676849")
			batch.box(tarp+Y*1.18,Vector3(3.39,0.13,2.24),canvas,frame)
			for side: float in [-1,1]:
				batch.box(tarp+Y*0.92+frame.z*side*1.1,Vector3(3.38,0.59,0.12),canvas,frame)
				batch.box(tarp+Y*1.25+frame.x*side,Vector3(0.1,0.06,2.25),IRON,frame)
		return
	for i in 3:
		var at := base+frame.z*(i*0.73-0.73)
		if steel:
			for j in 3:
				var tint := IRON.lerp(RED,(seed%5)*0.12).lightened(j*0.045)
				if seed%2:
					batch.cylinder(at+Y*(0.25+j*0.56),0.33,4.5,tint,frame*Basis(Vector3.BACK,PI/2))
				else:
					batch.box(at+Y*(0.27+j*0.56),Vector3(4.5,0.5,0.24),tint,frame)
					batch.box(at+Y*(0.49+j*0.56),Vector3(4.53,0.14,0.69),IRON,frame)
			if seed%2==0:
				batch.box(at-Y*0.08,Vector3(4.53,0.31,0.69),IRON,frame)
		else:
			batch.box(at+Y*0.5,Vector3(4.53,1.44,0.71),OAK.darkened(i*0.09),frame)
			for x in [-1.8,0,1.8]:
				batch.box(at+frame*Vector3(x,0.56,0),Vector3(0.12,1.4,0.75),IRON,frame)


func _flue(p: Vector2) -> void:
	var rect := Rect2(p-Vector2.ONE*1.9,Vector2.ONE*3.8)
	if not _clear(rect):
		return
	_reserve(rect)
	var base := _on(p)
	batch.box(base+Y,Vector3(3.8,3.1,3.8),IRON)
	for i in 7:
		batch.cylinder(base+Y*(3.2+i*2),1.61-0.1*i,2.07,Color("ceab83") if i==4 or i==6 else RED)
	batch.cylinder(base+Y*16.28,1.25,0.45,IRON)
	batch.cylinder(base+Y*16.52,0.83,0.1,Color("171615"))


func _stall(p: Vector2, kind := -1) -> void:
	var seed := absi(hash(p))
	if kind<0:
		kind = seed%3
	var size := Vector2(1.64,3.33) if kind==1 else Vector2(3.8,1.7)
	var rect := Rect2(p-size*0.5,size)
	if not _clear(rect):
		return
	_reserve(rect)
	var base := _on(p)
	var colours := [RED,Color("647462"),Color("89673e"),Color("5f4845")]
	var cloth: Color = colours[seed%4]
	if kind==1:
		# The market barrows are low enough to vault where a counter was lost.
		vaults.append(rect)
		batch.box(base+Y*0.61,Vector3(1.23,0.63,2.37),OAK.darkened(0.43))
		for side: float in [-1,1]:
			var hub := base+Vector3(side*0.69,0.51,0.05)
			batch.cylinder(hub,0.55,0.21,IRON,Basis(Vector3.BACK,PI/2))
			batch.cylinder(hub,0.41,0.25,OAK,Basis(Vector3.BACK,PI/2))
			batch.box(base+Vector3(side*0.47,0.45,1.05),Vector3(0.16,0.15,1.22),OAK)
		batch.sandbag(base+Y*1.07,Vector3(1.31,0.49,2.21),cloth,Basis(Y,0.13))
		return
	batch.box(base+Y*0.34,Vector3(3.8,1.3,1.68),OAK)
	if kind==0:
		for x in [-1.7,1.7]:
			batch.box(base+Vector3(x,1.31,0),Vector3(0.12,2.6,0.12),IRON)
		_kit.awning(base+Y*2.49,4.04,2.27,cloth,true)
	else:
		var pole := base+Vector3(-0.69,1.89,-0.43)
		batch.cylinder(pole,0.085,2.03,IRON)
		batch.cone(pole+Y*0.91,1.79,0.92,cloth)
		batch.cone(pole+Y*1.22,0.67,0.42,Color("bcab89"))
	for i in 3:
		var lip := base+Vector3(i-1,1.09,0)
		batch.box(lip,Vector3(0.84,0.23,1.15),OAK.darkened(0.24*i))
		batch.rock(lip+Y*0.13,Vector3(0.76,0.3,1.09),colours[i],Basis(Y,i*0.17))


func _rubble(p: Vector2) -> void:
	var rect := Rect2(p-Vector2(3.2,0.62),Vector2(6.4,1.24))
	if not _clear(rect):
		return
	_reserve(rect)
	vaults.append(rect)
	var slope := sin(p.x+p.y*0.84)
	for i in 5:
		var twist := sin(p.y+i*4)
		var q := p+E*(i-2)*1.22+S*(twist*0.13)
		var h := 0.51+0.18*absf(twist)+slope*(i-2)*0.1
		var rot := Basis.from_euler(Vector3(twist*0.18,slope*0.26,twist*0.22))
		batch.box(_on(q,h*0.5-0.19),Vector3(1.27,h+0.43,0.98),RED.darkened(i*0.08),rot)
		batch.rock(_on(q,h),Vector3(1.46,0.53,1.21),IRON.lerp(RED,absf(twist)),rot)
		if twist>0.21:
			var shard := q+S*slope*0.94
			batch.rock(_on(shard,0.09),Vector3(0.79,0.39,0.68),RED.darkened(0.36),rot)
	if slope>0.21:
		batch.beam(_on(p-E*1.86,0.74),_on(p+E*2.1+S*0.34,1.03),0.21,OAK.darkened(0.42))
