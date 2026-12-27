extends Node3D

## Shared construction pieces. Positions use map coordinates in metres.
## Buildings, cover and their movement footprints come from the same calls.
const Batch := preload("res://campaign/landmark_batch.gd")
const Yard := preload("res://campaign/landmark_yard.gdshader")
enum Surface { GRAVEL, PAVERS, SLAB }
const WOOD := Color("865943")
const BEAM := Color("583d32")
const OAK := Color("c18d52")
const LINEN := Color("eadbb2")
const SLATE := Color("495a61")
const IRON := Color("333d40")
const GLASS := Color("2b454f")
const BRICK := Color("a2513c")
const COPPER := Color("3e807d")
const RUST := Color("b26339")
const STONE := Color("99958a")
const SAND := Color("baaa83")
const ICE := Color("e3f2f4")
const ARMY := Color("657050")
const GOLD := Color("efb34b")
const RED := Color("d53e29")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SIGNS := {"axis": Color("535d59"), "allies": Color("28548c"), "comintern": Batch.Insignia.RED}

var blockers: Array[Rect2] = []
var yards: Array[Rect2] = []
var vaults: Array[Rect2] = []
var platforms: Array[Dictionary] = []
var roofs: Array[Dictionary] = []
var _snow := false
var _ash := false
var _site: Node3D
var _yards := Batch.new()
var _yard_material := ShaderMaterial.new()
var _static := Batch.new()
var _moving := Batch.new()
var _weathering: ShaderMaterial
var _art := _static


func _yard(p: Vector3, w: float, d: float, style := Surface.GRAVEL) -> void:
	yards.append(_rect(p, w, d))
	var palette := ["a98961", "998d77", "857e6f"]
	if _snow:
		palette = ["a4b5bc", "93a3ad", "798c96"]
	elif _ash:
		palette = ["58463e", "46413f", "4b4848"]
	var tone := Color(palette[style]).srgb_to_linear()
	tone.a = 1.0 if p.y > 0.02 else 0.17 + style * 0.33
	_yards.box(p + Y * (0.004 + style * 0.005), Vector3(w, 0.01, d), tone)


func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _rect(p: Vector3, w: float, d: float) -> Rect2:
	var size := Vector2(w, d)
	return Rect2(_xz(p) - size * 0.5, size)


func _block(p: Vector3, w: float, d: float) -> void:
	blockers.append(_rect(p, w, d))


# Fit round foundations with short chords instead of blocking the corners
# of a square. The same pieces feed the character and navigation mesh.
func _round_block(p: Vector3, radius: float) -> void:
	var n := ceili(radius * 2.5)
	var width := 2.0 * radius / n
	for i in n:
		var t := (i + 0.5) * width - radius
		_block(p + Z*t, sqrt(radius*radius-t*t)*2.0, width)


func _part(label: String, p := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = p
	_site.add_child(node)
	_art = _moving
	return node


func _finish(node: Node3D) -> void:
	if node.is_in_group("cutaway_roof"):
		_moving.flush(node, _weathering)
	else:
		_moving.flush(node)
	_art = _static


func _box(p: Vector3, w: float, h: float, d: float, tint: Color, rot := Basis.IDENTITY) -> void:
	_art.box(p, Vector3(w, h, d), tint, rot)


func _solid(p: Vector3, w: float, h: float, d: float, tint: Color) -> void:
	if h > 1.5 and minf(w, d) > 1.0:
		_foundation(p, w, d)
	_box(p + Y * (h * 0.5), w, h, d, tint)
	_block(p, w, d)


func _foundation(p: Vector3, w: float, d: float) -> void:
	_box(p - Y * 0.7, w + 0.16, 1.42, d + 0.16, IRON if _ash else SLATE)


func _pitch(p: Vector3, w: float, rise: float, d: float, tile: Color, wall: Color) -> void:
	_art.gable(p + Y * (rise * 0.5), Vector3(w, rise, d), wall)
	var angle := atan2(rise, d * 0.5)
	var sheet := Vector2(rise, d * 0.5).length() + 0.44
	for side: float in [-1, 1]:
		var rot := Basis(X, side * angle)
		var mid := p + Vector3(0, rise * 0.5, d * 0.25 * side) + rot.y * 0.08
		_box(mid, w + 0.64, 0.21, sheet, tile, rot)
		if _snow:
			_box(mid + rot.y * 0.15, w + 0.45, 0.14, sheet - 0.44, ICE, rot)
			for i in ceili(w):
				var patch := mid + rot * Vector3(i - w * 0.5 + 0.5, 0.16, side * (sheet * 0.5 - 0.46))
				_box(patch, 0.97, 0.14, 0.53 + 0.33 * sin(i * 13.62), ICE, rot)
		else:
			var count := ceili(w / 1.4)
			for i in count + 1:
				_box(mid + X * (w * (float(i) / count - 0.5)) + rot.y * 0.13,
						0.08, 0.1, sheet, tile.lightened(0.15), rot)
	_box(p + Y * (rise + 0.22), w + 0.8, 0.24, 0.34, Color("9fbbd2") if _snow else tile.lightened(0.16))


func _window(p: Vector3, w: float, h: float, trim := LINEN) -> void:
	_box(p, w, h, 0.09, GLASS)
	_box(p, 0.075, h, 0.14, trim)
	_box(p, w, 0.07, 0.13, trim)
	_box(p - Y * h * 0.5, w + 0.21, 0.12, 0.22, trim)


func _blasted_window(p: Vector3, side: float, w: float, h: float) -> void:
	var soot := Color("2b2826")
	_box(p, w + 0.09, h, 0.12, soot)
	for i in 4:
		var rise := h * (0.35 + 0.29 * sin(i + p.x))
		var q := p + Vector3((i - 1.5) * w * 0.25, (h + rise) * 0.5, 0)
		_box(q, w * 0.25, rise, 0.078, soot.lerp(BRICK, 0.16 * i))
	_box(p + Z * side * 0.13, w * 1.21, 0.19, 0.1, WOOD, Basis(Z, side * 0.44))
	_box(p + Vector3(0.12, -h * 0.4, side * 0.16), w * 1.29, 0.17, 0.15, BEAM, Basis(Z, -side * 0.21))


func _cottage(p: Vector3, wall := LINEN, tile := BRICK, w := 8.0, d := 5.4) -> void:
	var seed_value := absi(hash(_site.position+p))
	var damage := seed_value%4
	var hip := seed_value%5<2
	var ridge := clampf(d*(0.26+0.037*(seed_value%6)),1.53,2.72)
	if _ash:
		wall = wall.lerp(BEAM, 0.49)
		tile = tile.darkened(0.39)
	_solid(p, w, 3.3, d, wall)
	_box(p + Y * 0.21, w + 0.1, 0.42, d + 0.09, STONE)
	for s: float in [-1, 1]:
		var front := p + Z * (d * 0.5 + 0.045) * s
		_box(front + Y * 1.12, 1.56, 2.24, 0.12, BEAM)
		_box(front + Y * 1.05, 1.29, 2.1, 0.16, WOOD)
		_box(front + Vector3(0.38, 1.12, s * 0.11), 0.19, 0.11, 0.12, GOLD)
		_box(front + Y * 0.11, 1.84, 0.22, 0.9, STONE)
		_box(front + Y * 2.31, 2.18, 0.19, 0.84, tile)
		_box(front + Y * 3.11, w, 0.21, 0.19, BEAM)
		var end := p + Vector3(s * w * 0.5, 1.8, 0)
		_box(end, 0.13, 1.44, 1.3, GLASS)
		_box(end, 0.18, 1.44, 0.086, LINEN)
		_box(end, 0.18, 0.091, 1.3, LINEN)
		if not hip:
			_box(end + Y * 2.01, 0.14, 0.61, 0.58, BEAM)
		for side: float in [-1, 1]:
			var window := front + Vector3(w * 0.29 * side, 1.69, 0)
			if _ash or (damage != 0 and side == (s if damage == 1 else -s)):
				_blasted_window(window, s, 1.29, 1.4)
			else:
				_window(window, 1.29, 1.4)
			for sign_side in [-1, 1]:
				var shutter := front + Vector3(w * 0.29 * side + sign_side * 0.86, 1.69, 0)
				_box(shutter, 0.35, 1.37, 0.17, tile.darkened(0.25))
			_box(front + Vector3(side * (w * 0.5 - 0.14), 1.65, 0), 0.25, 3.3, 0.15, BEAM)
	if hip:
		var roof := p+Y*(3.3+ridge*0.5)
		_box(p+Y*3.31,w+0.66,0.18,d+0.64,BEAM)
		_art.hip(roof,Vector3(w+0.65,ridge,d+0.62),tile)
		if _snow:
			_art.hip(roof+Y*0.16,Vector3(w+0.58,ridge,d+0.55),ICE)
		_box(p+Y*(3.38+ridge),w*0.51,0.28,0.32,BEAM)
	else:
		_pitch(p+Y*3.3,w,ridge,d,tile,wall)
	if _ash or damage>=2:
		var tilt := Basis(X,atan2(ridge,d*0.5))
		var side := -1.0 if seed_value%3 else 1.0
		var width := minf(w*0.31,2.91)
		var hit := p+Vector3(side*w*0.16,3.3+ridge*0.5,d*0.25)+tilt.y*(0.38 if _snow else 0.22)
		_box(hit,width,0.12,1.83,Color("3c302a"),tilt)
		for i in 4:
			_box(hit+tilt*Vector3((i-1.5)*width*0.23,0.089,0.29*sin(i*4.11)),
					0.12,0.106,1.89,WOOD,tilt*Basis(Y,0.15*sin(i)))
	elif w>7.1:
		var lintel := p+Vector3(-w*0.16,3.42+ridge*0.48,d*0.29)
		_box(lintel,1.92,1.26,1.26,wall)
		_box(lintel+Z*0.64,1.48,0.77,0.09,GLASS)
		_box(lintel+Y*0.69,2.17,0.21,1.64,ICE if _snow else SLATE)
	var flue := p+Vector3(w*(0.13 if hip else 0.3),2.91+ridge,-0.63)
	_box(flue, 0.76, 2.5, 0.79, BRICK)
	_box(flue + Y * 1.23, 1, 0.22, 1, BEAM)


func _crate(p: Vector3, tint := OAK, medical := false) -> void:
	_solid(p, 1.44, 0.98, 1.1, tint)
	vaults.append(blockers.back())
	for s: float in [-1, 1]:
		_box(p + Vector3(s * 0.5, 0.5, 0), 0.12, 1.03, 1.17, BEAM)
	if medical:
		_box(p + Y, 0.8, 0.05, 0.8, LINEN)
		_box(p + Y * 1.032, 0.58, 0.024, 0.17, RED)
		_box(p + Y * 1.035, 0.17, 0.03, 0.58, RED)
	else:
		_box(p + Y, 0.49, 0.05, 0.27, LINEN)
	for side: float in [-1, 1]:
		_box(p + Vector3(0, 0.28, 0.57 * side), 1.46, 0.12, 0.06, WOOD)
		_box(p + Vector3(0, 0.74, 0.57 * side), 1.46, 0.12, 0.06, WOOD)


func _drums(p: Vector3) -> void:
	_block(p, 2.44, 1.56)
	vaults.append(blockers.back())
	for i in 5:
		var q := p + Vector3(-0.83 + (i % 3) * 0.83 + (0.4 if i > 2 else 0.0), 0.58, 0.39 if i > 2 else -0.39)
		_art.cylinder(q, 0.38, 1.16, RUST if i % 2 else ARMY)
		for h in [-0.41, 0.41]:
			_art.cylinder(q + Y * h, 0.397, 0.073, IRON)


func _bags(p: Vector3, count := 6, across_z := false) -> void:
	var rot := Basis(Y, PI * 0.5) if across_z else Basis.IDENTITY
	var length := count * 0.95
	_block(p, 0.71 if across_z else length, length if across_z else 0.71)
	vaults.append(blockers.back())
	for row in 3:
		var n := count - row % 2
		for i in n:
			var q := p + rot.x * ((i - (n - 1) * 0.5) * 0.95) + Y * (0.18 + row * 0.295)
			var tint := SAND.darkened((i * 3 + row) % 5 * 0.036)
			var twist := rot * Basis(Y,0.13*sin(p.x+row+i*4.73))
			_art.sandbag(q,Vector3(1.07,0.394,0.73),tint,twist)
			if row == 2 and _snow:
				_art.sandbag(q+Y*0.14,Vector3(1.03,0.19,0.71),ICE,twist)


func _truck(p: Vector3, paint := ARMY) -> void:
	_block(p, 6.66, 2.68)
	_box(p + Y * 0.91, 6.6, 0.48, 2.45, IRON)
	_box(p + Vector3(-1.2, 1.68, 0), 4.03, 1.17, 2.46, paint)
	_box(p + Vector3(-1.2, 2.39, 0), 4.13, 0.92, 2.54, SAND.darkened(0.2))
	_box(p + Vector3(1.6, 1.54, 0), 1.49, 1.08, 2.42, paint)
	_box(p + Vector3(1.64, 2.29, 0), 1.4, 0.72, 2.24, GLASS)
	_box(p + Vector3(1.62, 2.74, 0), 1.74, 0.19, 2.55, ICE if _snow else paint)
	_box(p + Vector3(2.78, 1.46, 0), 1.14, 0.89, 2.08, paint)
	_box(p + Vector3(3.38, 1.48, 0), 0.08, 0.67, 1.18, IRON)
	for x in [-2.98, -1.2, 0.55]:
		_box(p + Vector3(x, 2.1, 0), 0.13, 1.56, 2.58, BEAM)
	for s: float in [-1, 1]:
		_box(p + Vector3(3.4, 1.55, s * 0.82), 0.21, 0.32, 0.32, LINEN)
		for x in [-2.35, -1.05, 2.29]:
			var hub := p + Vector3(x, 0.57, s * 1.19)
			_art.cylinder(hub, 0.58, 0.41, Color("252628"), Basis(X, PI * 0.5))
			_art.cylinder(hub + Z * (s * 0.22), 0.29, 0.08, paint, Basis(X, PI * 0.5))


func _flag(p: Vector3, faction: String) -> void:
	_art.cylinder(p + Y * 3.4, 0.1, 6.8, IRON)
	_art.rock(p + Y * 6.82, Vector3.ONE * 0.37, GOLD)
	var rot := Basis(X, -0.59)
	var q := p + Vector3(1.78, 5.56, 0)
	_box(q, 3.54, 2.23, 0.07, SIGNS[faction], rot)
	_box(q - X * 1.6, 0.18, 2.25, 0.12, LINEN, rot)
	if faction == "axis":
		for i in 2:
			var width := 0.65 if i == 0 else 0.36
			var col := Color.WHITE if i == 0 else Color("17191a")
			_box(q, width, 1.87, 0.1 + i * 0.05, col, rot)
			_box(q, 1.87, width, 0.11 + i * 0.05, col, rot)
	elif faction == "comintern":
		_art.hammer_sickle(q, 2.12, rot)
	else:
		for arm in 5:
			var star := rot * Basis(Z, arm * TAU / 5)
			_art.gable(q + star.y * 0.32, Vector3(0.12, 1.21, 0.79),
					Color.WHITE, star * Basis(Y, PI * 0.5))


func _platform(p: Vector3, w: float, d: float, height: float, ruin := false, overhead := false) -> void:
	if not overhead:
		_foundation(p, w, d)
		_block(p, w, d)
	var base := p + Z * (d * 0.5)
	platforms.append({
		"rect": _rect(p, w - 0.58, d - 0.58), "height": height, "base_y": _site.position.y,
		"foot": _xz(base + Z * 1.12), "top": _xz(base - Z * 1.18),
		"type": "ruin" if ruin else "ladder"
	})
	if overhead:
		_block(base+Z*0.24,1.2,0.12)
		platforms.back().overhead = true
		platforms.back().ladder_wall = blockers.back()
	if ruin:
		return
	_art.ladder(base, height)


func _railing(p: Vector3, w: float, d: float, tint := IRON) -> void:
	for s: float in [-1, 1]:
		# Knee walls on the flanks leave the ladder and the observation slit clear.
		for end: float in [-1, 1]:
			var q := p + Vector3(s * w * 0.5, 0.4, end * d * 0.32)
			_box(q, 0.35, 0.8, d * 0.36, WOOD if tint == WOOD else SLATE)
			_box(q + Y * 0.44, 0.42, 0.11, d * 0.36, ICE if _snow else SAND)
		_box(p + Vector3(s * (w * 0.25 + 0.57), 0.37, d * 0.5), w * 0.5 - 1.14, 0.74, 0.36, tint)
		if w > 7:
			for i in mini(5, floori(w * 0.35)):
				var foot := p + Vector3(s * (w * 0.5 - i * 0.91 - 0.59), 0, d * 0.5)
				_box(foot + Y * 0.89, 0.88, 0.28, 0.55, ICE if _snow else SAND.darkened(0.06 * (i % 3)))
				if i < 2:
					_box(foot + Y * 1.16, 0.86, 0.27, 0.54, SAND.darkened(0.09 * i))
		for z in [-0.5, 0, 0.5]:
			_box(p + Vector3(s * w * 0.5, 0.49, z * d), 0.16, 1.06, 0.16, tint)
		_box(p + Vector3(s * 1.14, 0.49, d * 0.5), 0.16, 1.06, 0.16, GOLD)
		for h in [0.45, 0.93]:
			_box(p + Vector3(s * w * 0.5, h, 0), 0.14, 0.13, d, tint)
			_box(p + Vector3(s * (w * 0.25 + 0.57), h, d * 0.5), w * 0.5 - 1.14, 0.13, 0.14, tint)
	for h in [0.45, 0.93]:
		_box(p + Vector3(0, h, -d * 0.5), w, 0.13, 0.14, tint)


# The walkable remnant is one slab. Leave the front and the middle clear
# for the mantle, with the tall silhouette confined to the broken rear wall.
enum { ROW_HOUSE, SHOP, LOFT, FOUNDRY }

func _ruin(p: Vector3, use := ROW_HOUSE) -> void:
	var w: float = [5.46,6.2,5.89,6.14][use]
	var d: float = [4.6,3.89,4.32,4.55][use]
	var wall: Color = [BRICK,SAND,BEAM,SLATE][use]
	var cap: Color = [STONE,SLATE,WOOD,IRON][use]
	_platform(p,w,d,1.6,true)
	_box(p+Y*0.715,w,1.43,d,wall.darkened(0.29))
	_box(p+Y*1.51,w+0.08,0.18,d+0.08,cap)
	var back := p+Vector3(0,1.6,-d*0.5+0.11)
	var salt := p.x+_site.position.z
	var sign_x := 1 if sin(salt)>0 else -1
	for i in 9:
		var x := (i-4)*w/9
		var q := back+X*x
		if use == LOFT:
			_box(q+Z*d*0.47+Y*0.014,w/9-0.03,0.032,d-0.04,OAK.darkened(0.26+0.13*sin(i)))
			if i%3==0:
				var stud := 1.31 if i==0 else 0.84
				_box(q+Y*(stud*0.5),0.23,stud,0.29,BEAM)
		elif use == FOUNDRY:
			var length := 0.55+0.39*cos(i*1.34)
			_art.beam(q,q+Vector3(0.14*sin(i),length,0.09),0.059,RUST)
			_box(q-Y*0.39+Z*d,0.24,0.87,0.16,IRON)
		else:
			var h: float = 0.23+1.37*pow(absf(x*2/w),1.7)+0.29*cos(i*2.1+salt)
			if use == SHOP and i in [0,1,6]:
				h += 1.3
			if h>0.11:
				_box(q+Y*h*0.5,w/9-0.012,h,0.33,wall.darkened(0.15+0.11*sin(i)))
		# The debris follows the missing edge, not a regular ring.
		var fragment := p+Vector3(sign_x*(w*0.5+0.56*sin(i*4.1)),0.11,(i-4)*d*0.13)
		_art.rock(fragment,Vector3(1.21+0.42*cos(i),0.46,0.84),wall.lerp(cap,(i%5)*0.2),Basis(Y,i))
	match use:
		SHOP:
			_box(back+Vector3(-0.41,1.46,0.14),4.8,0.39,0.29,BEAM,Basis(Z,-0.14))
			for i in 6:
				_box(back+Vector3(i*0.51-2.5,1.52-i*0.07,0.52),0.49,0.11,0.98,
						ARMY if i%2 else LINEN,Basis(X,0.38+0.14*sin(i)))
		LOFT:
			_art.beam(back-X*2.68+Y*0.93,back+X*1.83,0.21,OAK)
			for i in 5:
				_box(p+Vector3((i-2)*1.14,0.76,d*0.5),0.29,1.53,0.23,WOOD)
		FOUNDRY:
			_art.beam(back-X*2.91,back+X*2.27+Y*1.17,0.27,RUST)
			_art.cylinder(back+Vector3(1.37,0.39,0.12),0.4,3.26,SLATE,Basis(Z,PI*0.48))
		ROW_HOUSE:
			_box(back+Vector3(-1.97,0.93,0),0.85,2.17,0.6,BRICK.darkened(0.24))
			_box(back+Vector3(-1.97,2.03,0),0.98,0.17,0.75,IRON)


func _lookout(p: Vector3) -> void:
	const HEIGHT := 5.8
	_platform(p, 4.2, 4.2, HEIGHT)
	_box(p + Y * (HEIGHT-0.17), 4.45, 0.34, 4.46, OAK)
	for s: float in [-1, 1]:
		for t: float in [-1, 1]:
			_box(p + Vector3(s * 1.9, HEIGHT/2, t * 1.9), 0.33, HEIGHT, 0.33, BEAM)
			_art.beam(p + Vector3(s * 1.9, 0.14, t * 1.84), p + Vector3(s * 1.9, HEIGHT-0.24, -t * 1.84), 0.2, OAK)
			_art.beam(p + Vector3(t * 1.82, 0.14, s * 1.9), p + Vector3(-t * 1.82, HEIGHT-0.24, s * 1.9), 0.2, OAK)
			_box(p + Vector3(s * 1.9, 0.39, t * 1.9), 0.59, 1.06, 0.59, STONE)
		for j in 7:
			_box(p+Vector3(s*1.76,0.15+j*0.24,0),0.34,0.22,3.52,WOOD.lightened(0.03*(j%3)))
	_box(p+Y*0.7,3.5,1.4,3.42,WOOD)
	_railing(p + Y * HEIGHT, 4.16, 4.16, WOOD)


func _highrise(p: Vector3, w: float, h: float, d: float, wall := BRICK, style := "") -> void:
	if _ash:
		wall = wall.lerp(Color("503630"), 0.35)
	_platform(p, w, d, h)
	# Only the slab reaches the walking plane. A full-height wall box
	# puts another, differently coloured face at exactly the same depth.
	const SLAB := 0.32
	_box(p + Y * ((h-SLAB)*0.5), w, h-SLAB, d, wall)
	_box(p + Y * (h-SLAB*0.5), w+0.24, SLAB, d+0.24, SLATE if _ash else STONE)
	_roof_seams(p + Y * h, w, d)
	_frontage(p,w,h,d,style)
	for s: float in [-1, 1]:
		var riser := p + Vector3((w * 0.5 - 0.35) * s, h * 0.5, d * 0.5)
		_art.cylinder(riser, 0.15, h, IRON)
		_box(p + Vector3(s * w * 0.5, 0.88, 0), 0.25, 1.76, d, SLATE)
		if _ash:
			for i in 4:
				_box(p + Vector3(w * 0.5 * s, h * (0.3 + 0.12 * i), sin(i * 4.17) * d * 0.36),
						0.16, 0.74, 1.36, BRICK.darkened(0.31))
	for row in floori(h / 3.4):
		var y := row * 3.4 + 1.9
		_box(p + Y * (y - 1.55), w + 0.15, 0.21, d + 0.13, SLATE)
		for s: float in [-1, 1]:
			for i in floori(w / 2.85):
				var x := (i - (floori(w / 2.85) - 1.0) * 0.5) * 2.85
				if absf(x) > 0.92 or s < 0:
					var window := p + Vector3(x, y, s * (d * 0.5 + 0.04))
					if posmod(i + row * 3 + roundi(p.x), 5) <= 1:
						_blasted_window(window, s, 1.44, 1.88)
					else:
						_window(window, 1.44, 1.88, STONE)
			for z in [-0.27, 0, 0.27]:
				_box(p + Vector3(s * (w * 0.5 + 0.02), y, z * d), 0.08, 1.82, 1.45, GLASS)
	# Fractures and exposed brick follow the concrete sill. Leave the ladder
	# edge and all walkable apron space free of decorative obstructions.
	var chips := RandomNumberGenerator.new()
	chips.seed = hash(p)
	for j in 3:
		var side := chips.randf_range(-1,1)
		var hole := p+Vector3(signf(side)*w*(0.17+0.20*absf(side)),chips.randf_range(2.7,h-1.2),d*0.5+0.064)
		_art.rock(hole,Vector3(1.27,1.11,0.123),wall.darkened(0.58))
		for k in 18:
			var offset := Vector3(chips.randfn(0,0.56),chips.randfn(0,0.48),0.056)
			var r := chips.randf_range(0.04,0.18)
			_art.rock(hole+offset,Vector3(r*1.7,r,0.13),wall.lightened(0.23) if k%4==0 else IRON)
		var from := hole
		for k in 5:
			var to := from+Vector3(chips.randf_range(-0.43,0.39),-0.33,0)
			_art.beam(from,to,0.034,wall.darkened(0.62))
			from = to
	_railing(p + Y * h, w, d)


# Keep the whole walkable slab and the centre ladder clear. Features are
# mounted on the face and the outer edge of the parapet.
func _frontage(p: Vector3,w: float,h: float,d: float,style: String) -> void:
	var face := p + Z*d*0.5
	var outer := face - Z*d
	match style:
		"store":
			# The bombed department store still has one arcade and the bare
			# brackets of the other. A stepped stone cornice frames both.
			for s: float in [-1,1]:
				var center := face+X*(w*0.27*s)
				_box(center+Y*3.49+Z*0.48,w*0.42,0.24,1.29,SLATE)
				for j in 5:
					var post := center+X*((j-2)*w*0.098)
					_box(post+Y*1.8+Z*0.19,0.36,3.24,0.44,STONE)
					_art.beam(post+Vector3(0,2.56,0.31),post+Vector3(0,3.33,1.39),0.11,IRON)
					if s>0 or j==0:
						_box(post+Vector3(0,3.24,1.04),w*0.096,0.18,1.58,COPPER,Basis(X,0.16))
				_box(center+Y*(h-0.56)+Z*0.12,w*0.43,0.25,0.41,SAND)
				for i in 10:
					_box(center+Vector3((i-4.5)*0.86,h-0.81,0.14),0.29,0.32,0.33,STONE)
			var crest := outer+X*w*0.19
			for i in 5:
				var height := 1.09+0.45*(2-absi(i-2))
				var post := crest+Vector3((i-2)*1.13,h+height*0.5-0.23,-0.08)
				_box(post,1.12,height,0.35,STONE)
				_box(post+Y*(height*0.5+0.06),1.14,0.16,0.44,COPPER)
		"workers","laundry","exchange":
			var left := style == "workers"
			var end := -1.0 if left else 1.0
			var brick := BRICK.darkened(0.24)
			var side := p+X*end*(w*0.5+0.11)
			if style == "exchange":
				# A radio mast with the broken lead still hanging off it.
				var aerial := outer+Vector3(-w*0.42,h,0)
				_art.cylinder(aerial+Y*1.89,0.11,5.6,IRON)
				for i in 4:
					_box(aerial+Y*(i*0.48+2.74),2.51-i*0.3,0.08,0.08,IRON)
				_art.beam(aerial+Y*2.51,aerial+Vector3(3.22,0,-0.15),0.055,IRON)
				_art.beam(aerial+Y*1.24,aerial+Vector3(-1.08,-2.48,-0.24),0.069,BEAM)
			else:
				for i in range(1,floori(h/3.4)):
					var ledge := face+Vector3(end*w*0.29,i*3.4+0.32,0.49)
					var broken := left and i==1
					_box(ledge,3.38,0.17,1.21,STONE)
					if broken:
						_art.beam(ledge+X*1.55,ledge+Vector3(0.7,-0.89,0.74),0.12,IRON)
						continue
					for j in 6:
						_box(ledge+Vector3((j-2.5)*0.64,0.51,0.56),0.063,0.98,0.063,IRON)
					_box(ledge+Vector3(0,0.98,0.56),3.28,0.08,0.13,IRON)
					if not left:
						_box(ledge+Vector3(-0.4,0.60,0.64),1.42,0.8,0.08,ARMY)
				_box(side+Y*h*0.5,0.39,h,0.78,brick)
				var stack := side+Y*h
				_box(stack+Y*0.56,0.47,1.14,0.82,brick)
				_box(stack+Y*1.21,0.64,0.16,0.98,SLATE)


func _roof_seams(p: Vector3, w: float, d: float) -> void:
	for i in floori(w / 2):
		_box(p + Vector3((i + 0.5) * 2 - w * 0.5, 0.013, 0), 0.074, 0.035, d, IRON)
	for side: float in [-1, 1]:
		_box(p + Vector3(0, 0.02, side * (d * 0.5 - 0.61)), w, 0.044, 0.17, SAND)
		_box(p + Vector3(side * (w * 0.5 - 0.58), 0.02, 0), 0.17, 0.044, d, SAND)
