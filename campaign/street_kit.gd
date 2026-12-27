extends RefCounted

## Local +Z faces the street. The planner owns the lot, collision and batching.
## Roof profiles identify the neighbourhood even from the rear or overhead.
const IRON := Color("3d4140")
const SOOT := Color("292525")
const TIMBER := Color("614535")
const STONE := Color("766c60")
const GLASS := Color("2b424a")
const TRIM := Color("d7c6a0")
const BRICK := Color("984e39")
const SNOW := Color("dbe8eb")
const PINE := Color("bd8b53")
const SIDES := [-1.0, 1.0]

var batch := preload("res://campaign/landmark_batch.gd").new()
var _origin: Vector3
var _frame: Basis
var _w: float
var _d: float
var _v: int
var _dice := RandomNumberGenerator.new()


func foundation(rect: Rect2, front: Vector2, variant: int, ground) -> void:
	var c := rect.get_center()
	var right := front.orthogonal()
	_frame = Basis(Vector3(right.x, 0, right.y), Vector3.UP, Vector3(front.x, 0, front.y))
	_w = absf(rect.size.dot(right))
	_d = absf(rect.size.dot(front))
	_v = absi(variant)
	_dice.seed = hash(rect.position)
	# A masonry plinth follows the low side. Keep the threshold near street grade.
	var low: float = ground.height_at(c)
	var high := low
	for corner in [rect.position, rect.end, rect.position + Vector2(rect.size.x, 0), rect.position + Vector2(0, rect.size.y)]:
		var y: float = ground.height_at(corner)
		low = minf(y, low)
		high = maxf(y, high)
	var level := clampf(ground.height_at(c + front * _d * 0.5), high - 0.9, high)
	_origin = Vector3(c.x, level, c.y)
	var skirt := level - low + 0.84
	_box(0, 0.16 - skirt * 0.5, 0, _w + 0.05, skirt, _d + 0.05, IRON)
	_box(0, 0.22, 0, _w + 0.12, 0.22, _d + 0.12, STONE)


func building(rect: Rect2, style: String, front: Vector2, variant: int, ground, wing := false) -> void:
	foundation(rect,front,variant,ground)
	if wing:
		if style in ["barn","wharf","freight","works"] and _v % 3 == 1:
			_bins(style)
		else:
			_wing(style)
		return
	match style:
		"market": _market()
		"works": _works()
		"freight": _freight()
		"housing": _housing()
		"cottage", "inn", "rorbu", "lodge": _village(style)
		"barn", "wharf": _storehouse(style == "wharf")


# Only the market's timber frame survives on some stalls. Others retain
# torn, hanging strips of canvas and the curled edge of the striped valance.
func awning(p: Vector3,w: float,d: float,cloth: Color,war: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)
	var hit := rng.randf() < (0.77 if war else 0.41)
	var pale := TRIM.lerp(STONE,rng.randf_range(0.27,0.68))
	var bar := Vector3.RIGHT*(w*0.5-0.09)
	var ridge := p+Vector3.UP*0.54
	batch.beam(ridge-bar,ridge+bar,0.11,TIMBER)
	var count := ceili(w/0.61)
	var width := w/count
	var hole := rng.randi_range(0,count-1)
	for side: float in SIDES:
		var run := d*0.5*side
		var hem := p+Vector3.BACK*run
		var cut := rng.randf_range(0.08,0.41) if hit and side>0 else 0.0
		batch.beam(hem-bar,hem+bar-Vector3.UP*cut,0.088,TIMBER)
		for signum: float in SIDES:
			batch.beam(ridge+bar*signum,hem+bar*signum,0.088,TIMBER)
		for j in count:
			var x := (j+0.5)/count
			var drop := 0.54+x*cut
			var tilt := Basis(Vector3.RIGHT,atan(drop/run))
			var length := Vector2(drop,run).length()+0.085
			var span := length
			if hit and absi(j-hole)<=1:
				span *= rng.randf_range(0.09,0.58)
			var tint := cloth if j%2 else pale
			var peak := ridge+Vector3.RIGHT*(x-0.5)*w
			batch.box(peak+tilt.z*side*span*0.5,Vector3(width,0.068,span),tint,tilt)
			if side>0 and is_equal_approx(span,length):
				var end := peak+tilt.z*span
				batch.box(end-Vector3.UP*0.095,Vector3(width,0.21,0.064),tint)


func _box(x: float, y: float, z: float, w: float, h: float, d: float, tint: Color, rot := Basis.IDENTITY) -> void:
	batch.box(_origin + _frame * Vector3(x,y,z), Vector3(w,h,d), tint, _frame * rot)


func _shell(height: float, tint: Color, windows := true) -> void:
	_box(0, height * 0.5, 0, _w, height, _d, tint)
	_box(0, height - 0.12, 0, _w + 0.16, 0.18, _d + 0.16, tint.darkened(0.38))
	if not windows:
		return
	for side: float in SIDES:
		_box(_w * 0.5 * side, 1.86, 0, 0.08, 1.31, _d * 0.42, GLASS)
		_box(_w * 0.5 * side, 1.86, 0, 0.15, 1.36, 0.13, STONE)
		_box(_w * 0.5 * side, 1.18, 0, 0.22, 0.12, _d * 0.42 + 0.3, STONE)


# Twin grain bins and boiler tanks replace the side shed on some industrial
# lots. Both sit on one full concrete curb, matching the ground footprint.
func _bins(style: String) -> void:
	var fuel := style in ["works","freight"]
	var color := IRON.lerp(BRICK,0.41) if fuel else Color("8e7652")
	var widthwise := _w > _d
	var spacing := (_w if widthwise else _d) * 0.48
	var radius := minf(spacing * 0.48, (_d if widthwise else _w) * 0.45)
	_box(0,0.65,0,_w,0.82,_d,STONE)
	var height := 3.26 + (_v%6)*0.39
	for s: float in SIDES:
		var delta := (_frame.x if widthwise else _frame.z) * spacing * s * 0.5
		var base := _origin + delta + Vector3.UP
		var top := height - (0.7 if fuel and s<0 else 0.0)
		batch.cylinder(base+Vector3.UP*top*0.5, radius, top, color)
		for ratio in [0.09,0.52,0.93]:
			batch.cylinder(base+Vector3.UP*top*ratio, radius+0.064, 0.14, IRON)
		var lid := base+Vector3.UP*top
		if fuel:
			batch.cylinder(lid,radius+0.08,0.21,IRON)
			batch.cylinder(lid+Vector3.UP*0.23,0.37,0.38,BRICK)
		else:
			batch.cone(lid+Vector3.UP*0.4,radius+0.12,0.88,SNOW if style=="wharf" else TIMBER)
	_box(0,0.93,_d*0.5, _w+0.08,0.16,0.12,IRON)


# A short wing behind the building line. Landings stay clear to the
# front. Braces, flues and projecting eaves stay over the solid part.
func _wing(style: String) -> void:
	var coastal := style in ["rorbu","lodge","wharf"]
	var industrial := style in ["works","freight"]
	var shop := style in ["inn","market"]
	var tint := BRICK.lerp(STONE,0.52) if industrial else TIMBER
	if coastal:
		tint = Color("7b3930") if _v%3 else Color("436062")
	elif shop:
		tint = TRIM.lerp(BRICK,0.26)
	var h := 3.06+0.08*(_v%6)
	var z := _d*0.5
	var angle := atan2(0.54,z)
	var slope := Basis(Vector3.RIGHT,angle)
	var shear := Basis(Vector3.RIGHT,Vector3.UP,Vector3(0,-tan(angle),1))
	_box(0,(h-0.61)*0.5,0,_w,h-0.61,_d,tint)
	_box(0,h-0.62,0,_w,1.24,_d,tint,shear)
	var sheet := IRON if industrial else TIMBER.lerp(STONE,0.16*(_v%6))
	var run := _d/cos(angle)+0.37
	var mid := Vector3(0,h+0.11,0)
	_box(0,mid.y,0,_w+0.19,0.22,run,sheet,slope)
	if coastal:
		var drift := mid+slope.y*0.18
		_box(0,drift.y,drift.z,_w+0.23,0.15,run-0.15,SNOW,slope)
		for i in 4:
			var bank := drift+slope*Vector3(_w*(i-1.5)*0.24,0.09,run*0.41)
			batch.rock(_origin+_frame*bank,Vector3(_w*0.32,0.25,0.77),SNOW,_frame*slope)
	elif _v%3:
		var seam := _origin+_frame*(mid+slope.y*0.13)
		_scorch(seam,_frame*slope,_w*0.48,run*0.65)
	else:
		var cap := mid+slope.y*0.25
		_box(0,cap.y,cap.z,_w*0.59,0.31,run*0.45,STONE,slope)
		cap += slope.y*0.17
		_box(0,cap.y,cap.z,_w*0.51,0.074,run*0.36,GLASS,slope)
		_box(0,cap.y+0.053,cap.z,0.12,0.088,run*0.39,IRON,slope)
	# The rear elevation faces another alley on through blocks.
	_box(0,2.18,-z,_w*0.68,1.11,0.14,GLASS)
	_box(0,1.62,-z,_w*0.74,0.17,0.36,SNOW if coastal else STONE)
	for j in 3:
		_box((j-1)*_w*0.19,2.18,-z,0.11,1.18,0.23,TRIM if coastal else IRON)
	for side: float in SIDES:
		_box(side*_w*0.5,1.81,0,0.12,1.11,_d*0.6,SOOT)
		_box(side*(_w*0.5+0.08),1.72,0,0.12,0.23,_d*0.68,TIMBER,Basis(Vector3.RIGHT,side*0.33))
		var x := (_w-0.27)*0.5*side
		_box(x,(h-0.54)*0.5,z,0.18,h-0.54,0.18,IRON if industrial else PINE)
	if industrial:
		# Freight doors and a fan intake with an exposed grille.
		_box(-_w*0.16,1.31,z,_w*0.49,2.39,0.14,IRON)
		for j in 6:
			_box(-_w*0.16,0.36+j*0.37,z+0.1,_w*0.47,0.31,0.11,STONE)
		var hub := _origin+_frame*Vector3(_w*0.28,1.82,z+0.11)
		batch.cylinder(hub,0.52,0.19,SOOT,_frame*Basis(Vector3.RIGHT,PI/2))
		for j in 3:
			batch.box(hub+_frame.z*0.12,Vector3(0.97,0.1,0.08),IRON,_frame*Basis(Vector3.BACK,j*PI/3))
	elif shop:
		_box(0,1.58,z,_w*0.8,1.74,0.24,SOOT)
		_box(0,0.83,z+0.21,_w*0.86,0.16,0.53,PINE)
		for i in 4:
			_box(_w*(i-1.5)*0.21,2.49,z+0.29,_w*0.21,0.16,0.88,BRICK if i%2 else TRIM,slope)
	else:
		_box(-_w*0.18,1.24,z,1.44,2.34,0.22,TIMBER.darkened(0.42))
		for i in 3:
			_box(_w*0.23,1.56+i*0.19,z,_w*0.23,0.13,0.23,TRIM)
		for i in 2:
			_box(-_w*0.18,0.78+i*0.88,z+0.17,1.44,0.12,0.14,IRON)


func _market() -> void:
	var tone: Color = [Color("c79a60"), Color("d2ae76"), Color("b78657")][_v % 3]
	var fabric: Color = [Color("a2392b"),Color("3b756d"),Color("c06a38")][_dice.randi_range(0,2)]
	tone = tone.lerp(STONE, _dice.randf_range(0.22,0.77))
	fabric = fabric.lerp(TIMBER, _dice.randf_range(0.21,0.56))
	var h := _dice.randf_range(3.57, 4.48)
	_shell(h, tone)
	var z := _d * 0.5
	# Mix small converted houses and purpose-built shops with the longer halls.
	var n := maxi(2, roundi(_w / 4.15))
	var hall := n >= 3
	var metal := Color("526760").lerp(TIMBER, _dice.randf() * 0.68)
	var rise := clampf(_d * 0.23, 1.28, 2.35)
	if not hall and _v % 5 < 2:
		_hipped(h, rise, metal if _v % 2 else Color("893e2a"), false, _d > _w)
	elif not hall:
		_shop_roof(h, z, tone)
	elif _v % 4 == 1:
		_barrel(h, metal)
	elif not _pitch(h, rise, tone, metal) and _v % 2:
		_chimney(Vector3(-_w * 0.31, h + rise, 0), BRICK)
	var bay := (_w - 0.54) / n
	for i in n + 1:
		var x := (i - n * 0.5) * bay
		_box(x, h * 0.5, z, 0.46, h, 0.49, TRIM)
		_box(x, h - 0.32, z, 0.68, 0.25, 0.64, TRIM)
		if i == n:
			break
		x += bay * 0.5
		_box(x, 1.46, z, bay - 0.55, 2.55, 0.14, GLASS)
		if hall and i != _v % n:
			_box(x, 2.31, -z, bay * 0.78, 1.12, 0.15, GLASS)
			for j in [-1, 1]:
				_box(x + j * bay * 0.13, 2.31, -z, 0.1, 1.17, 0.22, IRON)
			_box(x, 1.74, -z, bay * 0.84, 0.14, 0.45, STONE)
		else:
			_box(x, 1.56, -z, bay * 0.59, 2.02, 0.15, SOOT)
			_box(x, 2.68, -z, bay * 0.66, 0.21, 0.29, TRIM)
			_box(x, 1.42, -z - 0.12, bay * 0.65, 0.26, 0.11, TIMBER, Basis(Vector3.BACK,_dice.randf_range(-0.54,0.44)))
		_box(x, 1.46, z, 0.11, 2.6, 0.21, tone)
		if _dice.randf() < 0.56:
			_box(x, 1.62, z + 0.17, bay - 0.26, 0.27, 0.11, TIMBER, Basis(Vector3.BACK, 0.31))
			_box(x, 2.92, z + 0.23, bay - 0.5, 0.11, 0.18, IRON, Basis(Vector3.BACK, -0.18))
			_box(x + bay * 0.27, 2.56, z + 0.19, 0.65, 0.56, 0.14, fabric, Basis(Vector3.BACK, 0.22))
			continue
		var stripe := (bay - 0.44) / 5.0
		var sag := _dice.randf_range(0.22,0.62)
		for j in _dice.randi_range(3,5):
			var tail := _dice.randf_range(0.74,1.44)
			_box(x + (j - 2) * stripe, 2.8+(1.44-tail)*0.16, z + tail*0.43, stripe, 0.16, tail,
					fabric if j % 2 == 0 else TRIM.lerp(STONE,0.55), Basis(Vector3.RIGHT, sag))


func _shop_roof(h: float, z: float, tone: Color) -> void:
	_box(0, h, 0, _w + 0.38, 0.25, _d + 0.38, tone.lightened(0.23))
	_box(0, h + 0.1, 0, _w - 0.39, 0.13, _d - 0.39, IRON.lerp(STONE,_dice.randf() * 0.66))
	var hit := _dice.randf() < 0.62
	for side: float in SIDES:
		var gap := _w * _dice.randf_range(0.12,0.38) if hit else 0.0
		_box(side * gap * 0.5, h + 0.26, side * (z - 0.15), _w - gap, 0.45, 0.34, tone)
		_box(side * gap * 0.5, h + 0.50, side * (z - 0.15), _w - gap + 0.15, 0.12, 0.49, TRIM)
		if side < 0 and hit:
			var at := _origin + _frame * Vector3(-_w * 0.2,h + 0.09,z * 0.17)
			_scorch(at, _frame, _w * 0.46, _d * 0.56)
			continue
		if _dice.randf() < 0.5:
			_chimney(Vector3(_w * 0.32 * side, h + 0.29, -z * 0.48), BRICK)
		else:
			var width := minf(2.35,_w * 0.23)
			_box(_w * 0.26 * side, h + 0.34, 0, width, 0.51, _d * 0.55, STONE)
			_box(_w * 0.26 * side, h + 0.62, 0, width - 0.17, 0.13, _d * 0.51, GLASS)
			_box(_w * 0.26 * side, h + 0.65, 0, width, 0.15, 0.14, IRON)


# Segmental metal roof over a repair shop. The centre strip is glazed.
# Its end plates close the arch against the wall without another floor.
func _barrel(h: float, tint: Color, snow := false) -> void:
	var rise := clampf(_d*0.32,1.24,2.45)
	var run := _d*0.5
	var span := _w+0.28
	var a := Vector3(0,h,-run)
	for i in 7:
		var t := (2.0*i-5.0)/7.0
		var b := Vector3(0,h+rise*(1.0-t*t),run*t)
		var mid := (a+b)*0.5
		var slope := Basis(Vector3.RIGHT,atan2(a.y-b.y,b.z-a.z))
		var depth := a.distance_to(b)+0.04
		var panel := GLASS if i==3 else tint.lightened(0.038*(i%3))
		_box(0,mid.y,mid.z,span,0.14,depth,panel,slope)
		if snow and i!=3 and i!=int(_v%7):
			var drift := mid+slope.y*0.12
			_box(0,drift.y,drift.z,span-0.1,0.14,depth,SNOW,slope)
		for side: float in SIDES:
			var x := (_w*0.5-0.13)*side
			var cheek := Basis(Vector3.RIGHT,Vector3.UP,Vector3(0,(b.y-a.y)/(b.z-a.z),1))
			_box(x,mid.y-rise*0.5,mid.z,0.25,rise,b.z-a.z,IRON,cheek)
		if i==3:
			for j in ceili(span/1.73):
				_box(0.36+j*1.73-span*0.5,mid.y+0.094,mid.z,0.096,0.11,depth,IRON)
		elif i==5 and not snow:
			_scorch(_origin+_frame*mid,_frame*slope,span*0.39,depth)
		a = b


func _works() -> void:
	var h := _dice.randf_range(3.72,4.5)
	var brick := BRICK.lerp(TIMBER, _dice.randf_range(0.09,0.77))
	_shell(h, brick)
	var n := maxi(1, roundi(_w / _dice.randf_range(4.33,6.32)))
	var bay := _w / n
	var z := _d * 0.5
	var metal := Color("44706f").lerp(IRON, _dice.randf_range(0.0,0.61))
	var rise := minf(2.24,bay * _dice.randf_range(0.24,0.42))
	var arched := _v%3==1 or n==1
	if arched:
		_barrel(h,metal)
	for i in n:
		var x := (i + 0.5) * bay - _w * 0.5
		if arched:
			for side: float in SIDES:
				_box(x,2.08,side*z,bay*0.74,1.35,0.18,GLASS)
				_box(x,2.08,side*z,0.16,1.39,0.24,IRON)
				_box(x-bay*0.48,h*0.5,side*z,0.32,h,0.44,brick.darkened(0.26))
			continue
		# Offset the ridge to leave one steep glazed face and one long metal slope.
		var apex := Vector3(x + bay * 0.28, h + rise, 0)
		var section := Basis(-Vector3.BACK, Vector3(0.28 * bay / rise, 1, 0), Vector3.RIGHT)
		batch.gable(_origin + _frame * Vector3(x + bay * 0.14, h + rise * 0.5, 0),
				Vector3(_d, rise, bay), brick, _frame * section)
		for side: float in SIDES:
			var base := Vector3(x + side * bay * 0.5, h, 0)
			var mid := (apex + base) * 0.5
			var tilt := Basis(Vector3.BACK, atan((apex.y - base.y) / (apex.x - base.x)))
			var length := apex.distance_to(base)
			var sheet := metal.lerp(Color("896342"),_dice.randf() * 0.42)
			var pane := Color("86a9ab").lerp(GLASS, _dice.randf() * 0.94)
			_box(mid.x, mid.y + 0.05, 0, length, 0.14, _d + 0.38, sheet if side < 0 else pane, tilt)
			if side > 0:
				for j in 4:
					_box(mid.x, mid.y + 0.15, (j - 1.5) * _d * 0.29, length, 0.13, 0.13, IRON, tilt)
			if side < 0 and i == _v % n and _v % 3 != 0:
				_scorch(_origin + _frame * mid, _frame * tilt, length * 0.56, _d * 0.42)
			_box(x, 2.28, side * z, bay - 0.48, 1.94, 0.11, GLASS)
			_box(x, 2.28, side * z, bay - 0.48, 0.12, 0.16, IRON)
			_box(x, 2.28, side * z, 0.14, 1.94, 0.17, IRON)
	var gate := (_v % n + 0.5) * bay - _w * 0.5
	_box(gate, 1.81, z + 0.15, bay - 0.47, 3.4, 0.21, metal)
	_box(gate, 1.81, z + 0.25, 0.1, 3.4, 0.09, IRON)
	_box(gate, 3.58, z + 0.16, bay, 0.21, 0.48, IRON)
	for i in _dice.randi_range(0,2):
		var exhaust := _dice.randf_range(2.44,4.81)
		var vent := _origin + _frame * Vector3(_w * 0.39, h, _d * (i * 0.4 - 0.29))
		batch.cylinder(vent + Vector3.UP * exhaust * 0.5, 0.45, exhaust, IRON)
		batch.cylinder(vent + Vector3.UP * (exhaust - 0.14), 0.56, 0.23, BRICK)


func _housing() -> void:
	var plaster: Color = [Color("d4be8c"),Color("82917a"),Color("b6ad92"),Color("8b5544"),Color("848077")][_v % 5]
	var tile: Color = [Color("9f4d33"),Color("4b565b"),Color("a45e44"),Color("695449")][_dice.randi_range(0,3)]
	tile = tile.lerp(SOOT, _dice.randf() * 0.51)
	var h := _dice.randf_range(2.91,4.13)
	_shell(h, plaster.lerp(STONE,_dice.randf() * 0.52))
	var z := _d * 0.5
	var rise := clampf(_d * _dice.randf_range(0.16,0.35),1.13,2.5)
	# Flat-roofed municipal quarters alternate with terracotta tenements.
	# A missing corner shows the roof timbers, but the house itself is sealed.
	var flat := _v%4 == 0
	var end_on := _w<10.2 and _v%4 == 1
	var simple_pitch := not (flat or end_on)
	if flat:
		var slope := _dice.randf_range(-0.05,0.05)
		_box(0,h+0.09,0,_w+0.1,0.16,_d+0.04,SOOT)
		for side: float in SIDES:
			var width := _w*_dice.randf_range(0.54,0.93)
			_box((_w-width)*side*0.5,h+0.28,side*(z-0.11),width,0.48,0.27,plaster)
			_box((_w-0.2)*side*0.5,h+0.22,0,0.26,0.36,_d-0.51,STONE)
		_box(-_w*0.23,h+0.32,0,_w*0.28,0.38,_d*0.62,TIMBER,Basis(Vector3.RIGHT,slope))
		_box(-_w*0.23,h+0.54,0,_w*0.31,0.09,_d*0.67,tile,Basis(Vector3.RIGHT,slope))
		_chimney(Vector3(_w*0.24,h+0.16,-z*0.52),BRICK)
		_scorch(_origin+_frame*Vector3(_w*0.18,h+0.04,z*0.32),_frame,_w*0.39,z*0.91)
	elif _v%5<2:
		_hipped(h,rise,tile,false,end_on)
		simple_pitch = false
	else:
		simple_pitch = not _pitch(h,rise,plaster,tile,false,end_on) and not end_on
	for side: float in (SIDES if simple_pitch else []):
		var count := 1 if _w < 9.0 else _dice.randi_range(1,3)
		for i in count:
			var x := ((i + 0.5) / count - 0.5) * _w
			if _dice.randf() < 0.34:
				var hole := Vector3(x, h + rise * 0.5, z * side * 0.5)
				_scorch(_origin + _frame * hole, _frame * Basis(Vector3.RIGHT, side * atan2(rise,z)),
						minf(_w / count * 0.86, _dice.randf_range(2.25,4.56)), z * _dice.randf_range(0.45,0.85))
				continue
			if _dice.randf() < 0.48:
				continue
			_box(x, h + rise * 0.59, z * 0.54 * side, 1.56, 0.98, 1.1, plaster)
			_box(x, h + rise * 0.59, (z * 0.54 + 0.56) * side, 0.98, 0.65, 0.08, GLASS)
			_box(x, h + rise * 0.59 + 0.54, z * 0.54 * side, 1.86, 0.19, 1.42, IRON)
	if simple_pitch and _dice.randf() < 0.74:
		_chimney(Vector3(_w * _dice.randf_range(-0.4,0.4), h + rise, -0.26),BRICK)
	var n := maxi(3, roundi(_w / 3.2))
	for i in n:
		var x := _w * ((i + 0.5) / n - 0.5)
		_box(x, 1.66, -z, 1.52, 1.31, 0.13, GLASS)
		_box(x, 1.66, -z, 0.1, 1.31, 0.18, TRIM)
		if i == _v % n:
			_box(x, 1.28, z, 1.54, 2.46, 0.19, TIMBER)
			_box(x, 2.6, z + 0.23, 1.93, 0.17, 0.9, IRON)
		else:
			_box(x, 1.66, z, 1.55, 1.59, 0.13, GLASS)
			_box(x, 1.66, z, 0.1, 1.59, 0.19, TRIM)
			_box(x, 0.89, z, 1.82, 0.18, 0.35, TRIM)
			if (i + _v) % 3 == 0:
				_box(x, 1.67, z + 0.14, 1.89, 0.24, 0.11, TIMBER, Basis(Vector3.BACK, -0.48))


# Full-depth brick dispatch room beside a lower timber loading dock.
# The cargo fills the recess up to the curb, matching the solid footprint.
func _dispatch(h: float, metal: Color) -> void:
	var sign_x := -1.0 if _v % 2 else 1.0
	var office := clampf(_w * 0.31, 3.24, 5.37)
	var span := _w - office
	var x := sign_x * span * 0.5
	var z := _d * 0.5
	_box(x, h * 0.63, 0, office, h * 1.26, _d, BRICK.lerp(STONE, 0.41))
	_box(x, h * 1.26, 0, office + 0.38, 0.22, _d + 0.47, metal)
	for side: float in SIDES:
		_box(x, h * 0.85, side * z, office - 0.34, 1.25, 0.16, GLASS)
		_box(x, h * 0.85, side * z, 0.11, 1.32, 0.24, STONE)
		_box(x, h * 0.85 - 0.64, side * z, office - 0.16, 0.13, 0.44, STONE)
	x = -sign_x * office * 0.5
	_box(x, h * 0.43, -0.82, span, h * 0.86, _d - 1.64, TIMBER)
	_box(x, 0.5, z - 0.82, span, 1, 1.64, STONE)
	_box(x, h * 0.89, 0.27, span + 0.18, 0.18, _d + 0.94, metal, Basis(Vector3.RIGHT, 0.08))
	var bays := ceili(span / 4.23)
	var width := span / bays
	for i in bays:
		var at := x + (i + 0.5 - bays * 0.5) * width
		var wood := PINE.lerp(TIMBER, _dice.randf())
		var pile := _dice.randf_range(0.71, 1.59)
		_box(at, 1 + pile * 0.5, z - 0.86, width - 0.26, pile, 1.51, wood)
		for side: float in SIDES:
			_box(at + side * width * 0.32, 1 + pile * 0.5, z - 0.86, 0.1, pile + 0.05, 1.56, IRON)
		_box(at - width * 0.5, h * 0.43, z, 0.17, h * 0.86, 0.17, IRON)
	_box(x + span * 0.5, h * 0.43, z, 0.17, h * 0.86, 0.17, IRON)


func _freight() -> void:
	var metal := Color("54676e").lerp(IRON,_dice.randf_range(0.18,0.86))
	var h := _dice.randf_range(3.36,4.49)
	if _w >= 7.4 and _v % 5 < 2:
		_dispatch(h, metal)
		return
	var z := _d * 0.5
	if _v % 5 in [2, 3]:
		_shell(h, STONE.lerp(BRICK, _dice.randf_range(0.15, 0.64)))
		_barrel(h, metal)
		var gate := (_w * 0.18) * (1 if _v % 2 else -1)
		_box(gate, 1.56, z, _w * 0.5, 3.07, 0.17, metal)
		_box(gate, 3.17, z, _w * 0.61, 0.18, 0.41, IRON)
		for i in 3:
			_box(gate, 0.86 + i * 0.76, z + 0.1, _w * 0.48, 0.07, 0.09, IRON)
		for side: float in SIDES:
			_box(-gate * 1.47, 2.16, side * z, _w * 0.25, 1.14, 0.14, GLASS)
			_box(-gate * 1.47, 2.16, side * z, 0.13, 1.17, 0.23, STONE)
		return
	_shell(h, Color("936949").lerp(TIMBER,_dice.randf()))
	var n := maxi(2, roundi(_w / 4.75))
	var bay := _w / n
	for i in n:
		var x := bay * (i + 0.5) - _w * 0.5
		_box(x, 1.58, z, bay - 0.33, 2.97, 0.19, TIMBER)
		_box(x, 1.58, z, 0.1, 3.03, 0.25, SOOT)
		_box(x, 2.59, -z, bay - 0.64, 0.79, 0.12, SOOT)
		for side: float in SIDES:
			_box(x, 1.65, z + 0.17, Vector2(bay - 0.54,2.53).length(), 0.18, 0.14,
					Color("b78955"), Basis(Vector3.BACK, side * atan2(2.53, bay - 0.54)))
	# Rusted shed roof. Keep the opening over the charred rafters, with
	# bent sheets still following the standing ribs on either side.
	_box(0,h+0.04,0.44,_w+0.34,0.13,_d+1.33,SOOT)
	_box(0,h-0.04,z+1.14,_w+0.43,0.23,0.14,IRON)
	var strips := ceili(_w/_dice.randf_range(1.38,1.81))
	var width := (_w+0.39)/strips
	var centre := _dice.randi_range(1,strips-2)
	var broken := _dice.randf()<0.61
	var rust := Color("8e4d34")
	for j in strips:
		var x := (j+0.5-strips*0.5)*width
		var edge := _d+_dice.randf_range(1.21,1.49)
		var tint := metal.lerp(rust,_dice.randf_range(0.04,0.51))
		var damage := absi(j-centre)
		var loss := _dice.randf_range(0.21,0.46) if broken and damage<=1 else 0.0
		_box(x-width*0.46,h+0.17,0.46,0.085,0.19,edge,IRON)
		if loss > 0.0:
			for k in 2:
				_box(x,h+0.13,edge*(0.13*k-0.07),width+0.14,0.09,0.14,TIMBER)
			var remnant := _dice.randf_range(0.12,0.32)
			_box(x,h+0.17,0.46-edge*(0.5-remnant*0.5),width,0.11,edge*remnant,tint)
			loss += remnant
			_box(x,h+0.29,0.43+edge*(loss-0.56)*0.5,width*0.89,0.075,edge*0.14,
					tint.darkened(0.21),Basis.from_euler(Vector3(-0.26,_dice.randf_range(-0.19,0.21),0.08)))
		_box(x,h+0.17,0.46+edge*loss*0.5,width,0.11,edge*(1.0-loss),tint)
		if loss == 0.0 and _dice.randf()<0.28:
			var stripe := _dice.randf_range(-0.24,0.38)*_d
			_box(x,h+0.245,stripe,width*0.77,0.054,edge*0.27,tint.lerp(rust,0.49),Basis(Vector3.UP,0.067))
	if not broken or _v%3 == 0:
		var left := -1 if centre>strips*0.5 else 1
		var vent := _origin+_frame*Vector3(_w*0.33*left,h+0.46,-z*0.36)
		batch.cylinder(vent,0.46,0.8,IRON)
		batch.cylinder(vent+Vector3.UP*0.33,0.51,0.19,SOOT)
		batch.cone(vent+Vector3.UP*0.53,0.68,0.34,metal.lightened(0.14))
		var pipe := vent+_frame.z*(_d*0.39)
		batch.beam(vent,pipe,0.16,IRON)
		batch.beam(pipe,pipe-Vector3.UP*0.36,0.16,IRON)


# Stagger the exposed sheathing and burnt rafters along the actual roof pitch.
func _scorch(at: Vector3, slope: Basis, width: float, depth: float) -> void:
	var strips := _dice.randi_range(4,7)
	for i in strips:
		var x := (i + 0.5) / strips - 0.5
		var cut := depth * (1.0 - 1.82 * x * x) * _dice.randf_range(0.73,1.14)
		var p := at + slope * Vector3(x * width, 0.17, _dice.randf_range(-0.12,0.12) * depth)
		batch.box(p, Vector3(width / strips, 0.09, cut), SOOT.darkened(_dice.randf() * 0.56), slope)
		if _dice.randf() < 0.47:
			batch.box(p + slope.y * 0.084, Vector3(0.13, 0.11, cut + 0.24),
					TIMBER, slope * Basis(Vector3.UP, _dice.randf_range(-0.26,0.26)))


func _chimney(at: Vector3, tint: Color) -> void:
	_box(at.x, at.y, at.z, 0.69, 2.16, 0.68, tint)
	_box(at.x, at.y + 1.05, at.z, 0.83, 0.26, 0.81, SOOT)


# The broken span exposes the upper side of the sealed shell. Keep the eaves
# and rafters attached to the surviving ridge, with torn sheets in the hole.
func _torn_roof(eave: Vector3, roof: Basis, span: float, run: float, rise: float, tile: Color) -> void:
	batch.box(eave-Vector3.UP*0.02,Vector3(span,0.12,run*2),SOOT,roof)
	var count := maxi(3,ceili(span/1.27))
	var bay := span/count
	var ridge := eave+Vector3.UP*rise
	batch.beam(ridge-roof.x*span*0.5,ridge+roof.x*span*0.5,0.18,TIMBER)
	for side: float in SIDES:
		var post := roof.x*span*0.48*side
		batch.beam(eave+post,ridge+post,0.19,SOOT)
		var broken := _dice.randi_range(0,count-1)
		for i in count:
			var peak := ridge+roof.x*((i+0.5-count*0.5)*bay)
			var foot := peak+side*roof.z*run-Vector3.UP*rise
			var remnant := _dice.randf_range(0.21,0.54) if i == broken else _dice.randf_range(0.63,1.0)
			batch.beam(peak,peak.lerp(foot,remnant),0.16,SOOT)
			if i == broken or _dice.randf() < 0.49:
				# A fallen panel leans inward against the joists.
				var point := foot-side*roof.z*(run*0.41)+Vector3.UP*(run*0.1)
				var twist := Vector3(-side*0.33,_dice.randf_range(-0.36,0.36),0.09)
				batch.box(point,Vector3(bay*0.93,0.15,run*0.79),tile.darkened(0.34),roof*Basis.from_euler(twist))
			else:
				var tilt := roof*Basis(Vector3.RIGHT,side*atan2(rise,run))
				batch.box(peak.lerp(foot,remnant*0.5),Vector3(bay,0.21,Vector2(run,rise).length()*remnant),tile,tilt)


func _pitch(h: float, rise: float, wall: Color, tile: Color, snow := false, end_on := false) -> bool:
	var length := _d if end_on else _w
	var run := (_w if end_on else _d) * 0.5
	var roof := _frame * Basis(Vector3.UP, PI * 0.5 if end_on else 0.0)
	var center := _origin + Vector3.UP * (h + rise * 0.5)
	var torn := length > 5.55 and _dice.randf() < (0.49 if snow else 0.42)
	if torn:
		var sign_x := 1.0 if _dice.randf() < 0.5 else -1.0
		var missing := length*_dice.randf_range(0.27,0.59)
		length -= missing
		var eave := center+sign_x*roof.x*length*0.5-Vector3.UP*rise*0.5
		_torn_roof(eave,roof,missing,run,rise,tile)
		center -= sign_x*roof.x*missing*0.5
	batch.gable(center, Vector3(length, rise, run * 2), wall, roof)
	var span := Vector2(run, rise).length() + 0.51
	var drift_tint := SNOW.lerp(Color("afc5d4"), _dice.randf() * 0.58)
	for side: float in SIDES:
		var slope := roof * Basis(Vector3.RIGHT, side * atan2(rise, run))
		var pos := center + roof.z * (run * 0.5 * side)
		batch.box(pos, Vector3(length + 0.44, 0.24, span), tile, slope)
		if snow:
			# Wind strips the lower eave unevenly and piles drifts on its lee side.
			var runs := _dice.randi_range(4,7)
			var strip := (length + 0.33) / runs
			var sweep := _dice.randf_range(0.11,0.47)
			for i in runs:
				var loss := span * sweep * _dice.randf() * _dice.randf()
				var drift := pos + slope * Vector3((i + 0.5 - runs * 0.5) * strip, 0.17, -side * loss * 0.5)
				batch.box(drift,Vector3(strip,0.2,span-loss),drift_tint,slope)
				if i%3 == 0:
					var bank := drift+slope.z*side*((span-loss)*0.43)+slope.y*0.08
					batch.rock(bank,Vector3(strip*1.18,0.34,span*0.26),drift_tint,slope)
			if _dice.randf() < 0.22:
				var scar := pos + slope * Vector3(length * _dice.randf_range(-0.24,0.24),0.12,0)
				_scorch(scar,slope,minf(3.23,length * 0.35),span * 0.53)
		else:
			var ribs := clampi(roundi(length / 2.3), 3, 7)
			for i in ribs:
				var p := pos + slope.y * 0.12 + roof.x * (length * ((i + 0.5) / ribs - 0.5))
				batch.box(p, Vector3(0.077, 0.08, span), tile.lightened(0.12), slope)
				if _dice.randf() < 0.14:
					var patch := p + slope.z * (span * _dice.randf_range(-0.23,0.23))
					batch.box(patch, Vector3(length * 0.87 / ribs, 0.07, span * 0.43),
							tile.lerp(IRON,_dice.randf_range(0.27,0.68)), slope)
	batch.box(center + Vector3.UP * (rise * 0.5 + (0.29 if snow else 0.1)),
			Vector3(length + 0.53, 0.19, 0.33), SNOW if snow else tile.lightened(0.16), roof)
	return torn


# Four sloping faces meet at a short ridge. Keep the diagonal battens
# on that ridge even for end-on lots and roofs built on a steep grade.
func _hipped(h: float, rise: float, tile: Color, snow: bool, end_on: bool) -> void:
	var length := (_d if end_on else _w)+0.61
	var span := (_w if end_on else _d)+0.57
	var roof := _frame*Basis(Vector3.UP,PI*0.5 if end_on else 0.0)
	var eaves := _origin+Vector3.UP*(h-0.04)
	batch.box(eaves,Vector3(length,0.21,span),TIMBER,roof)
	var base := eaves+Vector3.UP*0.08
	batch.hip(base+Vector3.UP*rise*0.5,Vector3(length,rise,span),tile,roof)
	if snow:
		base += Vector3.UP*0.16
		batch.hip(base+Vector3.UP*rise*0.5,Vector3(length-0.16,rise,span-0.13),SNOW,roof)
	var trim := IRON if snow else tile.darkened(0.33)
	var ridge := base+Vector3.UP*rise
	batch.box(ridge,Vector3(length*0.48,0.16,0.24),trim,roof)
	for end: float in SIDES:
		var start := ridge+roof.x*(0.23*length*end)
		for side: float in SIDES:
			batch.beam(start,base+roof*Vector3(length*0.5*end,0,side*span*0.5),0.13,trim)
	var slope := roof*Basis(Vector3.RIGHT,atan2(rise,span*0.5))
	var at := base+roof*Vector3(length*0.076,rise*0.5,span*0.25)
	if _v%3:
		_scorch(at+slope.y*0.034,slope,length*0.33,span*0.31)
	else:
		batch.box(at,Vector3(1.76,1.16,1.42),STONE,roof)
		batch.box(at+roof.z*0.72,Vector3(1.32,0.83,0.11),GLASS,roof)
		batch.box(at+roof.y*0.67,Vector3(2.07,0.21,1.81),SNOW if snow else trim,roof)
	_chimney(Vector3(0,h+rise,0),BRICK)


func _village(style: String) -> void:
	var center := _origin
	var width := _w
	var wall: Color = [Color("d8c7a6"), Color("d2b77a"), Color("cab796")][_v % 3]
	var tile: Color = [Color("875643"), Color("864333"), Color("69706b")][_v % 3]
	var shutter := Color("406455")
	var inn := style == "inn"
	var lodge := style == "lodge"
	var rorbu := style == "rorbu"
	var snow := lodge or rorbu
	var h := _dice.randf_range(3.53,4.45) if inn else _dice.randf_range(2.87,3.86)
	var z := _d * 0.5
	if rorbu:
		wall = Color("b9352c") if _v % 3 else Color("d99831")
		if _dice.randf() < 0.15:
			wall = Color("557771")
		tile = Color("374955")
		shutter = TRIM
	elif lodge:
		wall = Color("67402a")
		tile = TIMBER
		shutter = PINE
	elif inn:
		wall = Color("d39a4d").lerp(TRIM,_dice.randf() * 0.65)
		tile = Color("af5033").lerp(Color("615853"),_dice.randf() * 0.66)
		shutter = TIMBER
	wall = wall.lerp(STONE, _dice.randf_range(0.12,0.48))
	tile = tile.lerp(SOOT, _dice.randf_range(0.04,0.39))
	if _w >= 7.7 and _v % 5 < 3:
		h += 0.64
		_service_bay(h,wall,shutter,snow,inn or rorbu)
	var end_on := _w < 12.5 and _dice.randf() < (0.77 if rorbu else 0.33)
	var rise := clampf((_w if end_on else _d) * _dice.randf_range(0.17,0.38),1.34,2.84)
	_shell(h, wall, not lodge)
	var hip := _v%7 in [1,3] and not rorbu
	var torn := false
	if hip:
		_hipped(h,rise,tile,snow,end_on)
	else:
		torn = _pitch(h,rise,wall,tile,snow,end_on)
	if hip or torn:
		_box(0,h-0.21,z,_w,0.29,0.16,SOOT)
	elif end_on:
		_chimney(Vector3(0.42, h + rise, z * _dice.randf_range(-0.72,0.42)), STONE)
		for side: float in SIDES:
			_box(0, h + rise * 0.36, side * z, 0.93, 0.96, 0.13, SNOW)
			_box(0, h + rise * 0.36, side * z, 0.69, 0.74, 0.18, GLASS)
			_box(0, h, side * z, _w + 0.04, 0.16, 0.22, TRIM)
	else:
		_chimney(Vector3(_w * _dice.randf_range(-0.37,0.37), h + rise, -0.55), STONE if snow else BRICK)
		if inn and _dice.randf() < 0.56:
			var dormer := _w * _dice.randf_range(-0.21,0.21)
			_box(dormer, h + rise * 0.56, z * 0.61, 2.45, 1.27, 1.39, wall)
			_box(dormer, h + rise * 0.56, z * 0.61 + 0.69, 1.62, 0.67, 0.13, GLASS)
			_box(dormer, h + rise * 0.56 + 0.71, z * 0.61, 2.81, 0.21, 1.73, tile.darkened(0.23))
	if snow and not torn and not hip and _v%3 == 1:
		var point := Vector3(0.0,h+rise*0.57,z*0.42) if not end_on else Vector3(_w*0.22,h+rise*0.57,0.0)
		_box(point.x,point.y,point.z,1.92,1.17,1.62,wall)
		_box(point.x,point.y+0.05,point.z+0.82,1.41,0.69,0.09,GLASS)
		_box(point.x,point.y+0.67,point.z,2.21,0.21,1.8,SNOW)
	if lodge:
		for i in 9:
			_box(0, 0.51 + i * 0.29, 0, _w + 0.49, 0.22, _d + 0.08, Color("8a5533"))
		for side: float in SIDES:
			_box((_w * 0.5 + 0.25) * side, 1.62, 0, 0.12, 1.26, 1.49, TRIM)
			_box((_w * 0.5 + 0.31) * side, 1.62, 0, 0.06, 1.11, 1.17, GLASS)
			_box((_w * 0.5 + 0.31) * side, 0.97, 0, 0.31, 0.17, 1.66, SNOW)
	else:
		for side: float in SIDES:
			_box((_w - 0.22) * side * 0.5, h * 0.5, 0, 0.21, h, _d + 0.19, shutter)
	var bays := clampi(roundi(_w / 2.85), 2, 7)
	var door := floori(bays*0.5) if inn or _v%4==0 else (0 if _v%2 else bays-1)
	for i in bays:
		var x := _w * ((i + 0.5) / bays - 0.5)
		if i == 0 and _v % 2 == 0:
			_box(x, 1.26, -z, 1.41, 2.47, 0.19, TIMBER)
			_box(x, 2.52, -z - 0.1, 1.76, 0.17, 0.57, SNOW if snow else tile)
		else:
			_box(x, 1.65, -z, 1.23, 1.2, 0.17, GLASS)
			_box(x, 1.65, -z, 0.09, 1.2, 0.24, TRIM)
			_box(x, 1.02, -z, 1.49, 0.14, 0.36, SNOW if snow else shutter)
		if i == door:
			_box(x, 1.26, z, 1.53, 2.47, 0.25, shutter)
			_box(x, 1.21, z, 1.23, 2.32, 0.29, TIMBER)
			_box(x, 1.15, z+0.17, 1.51, 0.17, 0.09, STONE, Basis(Vector3.BACK,0.28))
			_box(x, 2.54, z + 0.19, 1.8, 0.17, 0.61, SNOW if snow else tile)
			continue
		_box(x, 1.71, z, 1.34, 1.51, 0.16, TRIM)
		var boarded := _dice.randf() < (0.74 if torn else 0.26)
		_box(x, 1.71, z, 1.12, 1.3, 0.21, SOOT if boarded else GLASS)
		if boarded:
			_box(x,1.73,z+0.16,1.66,0.21,0.1,TIMBER,Basis(Vector3.BACK,_dice.randf_range(0.1,0.48)))
			_box(x,1.47,z+0.21,1.61,0.22,0.12,STONE,Basis(Vector3.BACK,-0.24))
		else:
			_box(x, 1.71, z, 0.095, 1.31, 0.26, TRIM)
		_box(x, 0.97, z, 1.53, 0.14, 0.43, SNOW if snow else shutter)
		if not snow:
			for side: float in SIDES:
				_box(x + 0.78 * side, 1.71, z, 0.23, 1.51, 0.22, shutter)
	if inn:
		_box(0, 3.14, z, _w, 0.73, 0.32, TIMBER)
		_box(0, 3.14, z, _w * 0.45, 0.54, 0.42, TRIM)
		for i in 3:
			_box((i - 1) * 0.77, 3.14, z, 0.3, 0.3, 0.47, BRICK, Basis(Vector3.BACK, PI * 0.25))
	_origin = center
	_w = width


func _storehouse(snow: bool) -> void:
	var center := _origin
	var width := _w
	var wall := Color("476379").lerp(Color("698887"),_dice.randf() * 0.79) if snow else Color("893228").lerp(PINE,_dice.randf()*0.57)
	if snow and _v % 7 in [1, 3]:
		wall = Color("844430") if _v % 2 else Color("926727")
	var trim := TRIM if snow else PINE
	var h := _dice.randf_range(3.88,4.45) if snow else _dice.randf_range(3.29,4.13)
	if _w>=7.7 and _v%7<5:
		h += 0.87
		_service_bay(h,wall,trim,snow,_v%3==0)
	var rise := clampf(_d * _dice.randf_range(0.14,0.42), 1.35, 2.72)
	var z := _d * 0.5
	_shell(h, wall.lerp(TIMBER, 0.07 * (_v % 4)))
	var arched := snow and _v % 3 == 1
	var hip := not arched and _v % 5 < 2
	var torn := false
	if arched:
		_barrel(h, IRON, true)
	elif hip:
		_hipped(h, rise, IRON if snow else Color("743c2b"), snow, _d > _w)
	else:
		torn = _pitch(h, rise, wall, IRON if snow else TIMBER.lerp(IRON,_dice.randf()), snow)
	if not (arched or hip or torn) and _dice.randf() < (0.72 if snow else 0.46):
		var x_vent := _w * _dice.randf_range(-0.26,0.26)
		_box(x_vent, h + rise, 0, _w * 0.31, 1.12, 1.04, IRON)
		_box(x_vent, h + rise + 0.56, 0, _w * 0.35, 0.16, 1.32, SNOW if snow else TIMBER)
		for i in 2:
			_box(x_vent, h + rise + i * 0.23, 0, _w * 0.3, 0.09, 1.17, trim.darkened(0.31))
	var n := maxi(1, roundi(_w / 5.68))
	var bay := _w / n
	var loading := _v%n if n>1 or _v%3==1 else -1
	for i in n:
		var x := (i + 0.5) * bay - _w * 0.5
		_box(x, 1.79, -z, bay * 0.63, 1.45, 0.17, GLASS)
		_box(x, 1.79, -z, 0.15, 1.45, 0.26, trim)
		_box(x, 1.06, -z, bay * 0.71, 0.19, 0.55, SNOW if snow else TIMBER)
		if _dice.randf() < 0.5:
			_box(x, 1.73, -z - 0.16, bay * 0.77, 0.29, 0.14, TIMBER, Basis(Vector3.BACK,0.34))
		if i==loading:
			# Closed sliding shutter. The jib and raised tackle clear the lane.
			var hook := x+bay*(0.21 if _v%2 else -0.21)
			_box(x,1.54,z,bay*0.78,2.79,0.18,TIMBER)
			for j in 6:
				_box(x,0.48+j*0.42,z+0.11,bay*0.7,0.37,0.115,wall.darkened(0.32))
			_box(x,2.99,z,bay*0.91,0.21,0.46,IRON)
			_box(x,3.21,z+0.45,bay*0.93,0.2,1.23,SNOW if snow else trim,Basis(Vector3.RIGHT,0.18))
			_box(hook,3.25,z+0.83,0.27,0.31,2.35,TIMBER)
			_box(hook,2.86,z+0.53,0.17,0.16,1.39,IRON,Basis(Vector3.RIGHT,-0.59))
			var winch := _origin+_frame*Vector3(hook,3.06,z+1.77)
			batch.cylinder(winch,0.26,0.39,IRON,_frame*Basis(Vector3.BACK,PI/2))
			batch.cylinder(winch,0.14,0.41,PINE,_frame*Basis(Vector3.BACK,PI/2))
			_box(hook,2.66,z+1.87,0.06,0.76,0.06,IRON)
			_box(hook,2.31,z+1.87,0.21,0.28,0.17,BRICK)
			continue
		_box(x, 1.64, z, bay * 0.73, 2.99, 0.21, wall.darkened(0.44))
		_box(x, 3.11, z, bay * 0.82, 0.21, 0.56, trim)
		for side: float in SIDES:
			var offset := x + side * bay * 0.18
			_box(offset, 1.61, z, bay * 0.33, 2.78, 0.26, wall)
			_box(offset, 1.61, z + 0.16, Vector2(bay * 0.31, 2.57).length(), 0.16, 0.12,
					trim, Basis(Vector3.BACK, -side * atan2(2.57, bay * 0.31)))
			_box(x + side * bay * 0.42, h * 0.5, z, 0.13, h, 0.27, trim)
		if snow:
			_box(x, 3.59, z, bay * 0.81, 0.56, 0.14, GLASS)
			_box(x, 3.59, z, 0.11, 0.56, 0.19, TRIM)
		else:
			for j in 3:
				_box(x + (j - 1) * 0.48, 0.56, -z, 0.45, 0.72, 0.87, Color("d39f46"))
	if not arched and not hip and not torn:
		for side: float in SIDES:
			_box(_w * side * 0.5, h + rise * 0.31, 0, 0.14, 0.98, 1.29, SOOT)
			_box(_w * side * 0.5, h + rise * 0.31, 0, 0.18, 0.98, 0.12, trim)
	_origin = center
	_w = width


# Carve a lower bay from one end of the original solid footprint. The
# timber stack fills the recess up to the street, leaving no false passage.
# The caller builds the taller house in the remaining local frame.
func _service_bay(h: float, wall: Color, trim: Color, snow: bool, glazed: bool) -> void:
	var sign_x := 1.0 if _v%2 else -1.0
	var span := minf(minf(_w-5.55,4.08),_w*(0.25+0.03*(_v%4)))
	var x := sign_x*(_w-span)*0.5
	var z := _d*0.5
	var tint := wall.lerp(TIMBER,0.57)
	var pitch := Basis(Vector3.BACK,-sign_x*atan2(0.85,span))
	var cap := minf(3.26,h-0.83)
	var inset := 0.12 if glazed else 0.79
	_box(x,(cap-0.49)*0.5,-inset*0.5,span,cap-0.49,_d-inset,tint)
	var rake := Basis(Vector3(1,-sign_x*0.85/span,0),Vector3.UP,Vector3.BACK)
	_box(x,cap-0.48,0,span+0.055,0.96,_d+0.06,tint,rake)
	var run := Vector2(span,0.85).length()+0.29
	_box(x,cap+0.06,0,run,0.23,_d+0.49,IRON if snow else TIMBER,pitch)
	if snow:
		_box(x,cap+0.22,0,run+0.04,0.14,_d+0.4,SNOW,pitch)
	for side: float in SIDES:
		var post := x+side*(span*0.5-0.1)
		var top := cap-side*sign_x*0.42
		_box(post,top*0.5,z-0.04,0.2,top,0.22,trim)
		_box(post,top*0.5,-z,0.15,top,0.17,TIMBER)
	if glazed:
		_box(x,1.48,z-0.08,span-0.38,0.84,0.15,GLASS)
		_box(x,1.48,z,0.12,0.87,0.11,trim)
		_box(x,1.06,z,span-0.31,0.14,0.34,SNOW if snow else trim)
	else:
		_box(x,0.88,z-0.39,span-0.28,1.57,0.72,TIMBER)
		var logs := maxi(3,floori((span-0.29)/0.39))
		for row in 4:
			for i in logs:
				var offset := (i+0.5-logs*0.5)*(span-0.32)/logs
				var end := Vector3(x+offset,0.43+row*0.36,z-0.29)
				batch.cylinder(_origin+_frame*end,0.185,0.68,PINE.darkened(0.09*((i+row*2)%4)),_frame*Basis(Vector3.RIGHT,PI/2))
		_box(x,1.76,z,span,0.17,0.22,trim)
	_origin -= _frame.x*(sign_x*span*0.5)
	_w -= span
