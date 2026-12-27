extends RefCounted

const Batch := preload("res://campaign/landmark_batch.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const STONE := Color("e1caa0")
const TIMBER := Color("593e30")
const SHADE := Color("293534")
const TEAL := Color("327471")
const TILE := Color("ad5036")


static func build(b: Batch, lot: Rect2, style: String, seed_id: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_id
	var p := Vector3(lot.get_center().x,0,lot.get_center().y)
	var w := lot.size.x
	var d := lot.size.y
	# The same seed is used on both town walls. Offset the western skyline.
	var profile := posmod(seed_id+(2 if p.x < -43.0 else 0),7)
	var h := rng.randf_range(3.65,4.22)
	var plaster := Color("b86e4f").lerp(Color("efcc93"),rng.randf())
	var shutters := Color("416355") if seed_id%2 else Color("565563")
	match style:
		"chapel":
			plaster = Color("e8d4a6")
			h = 4.5
		"works":
			plaster = Color("a25e41").lerp(Color("969689"),profile*0.15)
			h = 4.32
		"fish":
			plaster = Color("85b0a3")
			shutters = TEAL
	b.box(p+Y*h*0.5,Vector3(w,h,d),plaster)
	b.box(p+Y*0.3,Vector3(w+0.09,0.6,d+0.09),plaster.darkened(0.34))
	b.box(p+Y*(h-0.1),Vector3(w+0.22,0.24,d+0.22),STONE)
	var front := p+Z*d*0.5
	var industrial := style == "works"
	if industrial:
		for s: float in [-1,1]:
			var panel := front+X*s*0.96+Z*0.08
			b.box(panel+Y*1.48,Vector3(1.9,2.96,0.14),TEAL.darkened(0.3))
			b.beam(panel+Vector3(-0.86,0.1,0.11),panel+Vector3(0.86,2.86,0.11),0.14,TEAL)
		b.box(front+Y*3.03+Z*0.12,Vector3(4.72,0.16,0.24),SHADE)
	else:
		_arch(b,front,Color("975b35").lerp(Color("657667"),rng.randf()))
	for s: float in [-1,1]:
		var facing := Basis(Y,s*PI/2)
		var bays := maxi(2,roundi(d/3.2))
		for i in bays:
			var side := p+X*w*s*0.5+Z*d*((i+0.5)/bays-0.5)
			if style == "chapel":
				b.box(side+Y*1.97,Vector3(0.75,3.94,0.37),STONE,facing)
			else:
				_window(b,side,facing,shutters,industrial)
		var window := front+X*s*w*0.37
		if style == "chapel" and s>0:
			continue
		_window(b,window,Basis.IDENTITY,shutters,industrial)
		if profile in [0,3,4] and s == (1 if profile%2 else -1):
			for i in 3:
				var board := window+Vector3(0,(2.3 if industrial else 1.58)+i*0.37,0.28+i*0.056)
				b.box(board,Vector3(1.85,0.21,0.09),Color("a47a51").darkened(0.15*i),
					Basis(Z,rng.randf_range(-0.36,0.32)))
	# Shrapnel spalls in the plaster, clustered around one corner.
	var scar := front+X*(w*0.5-0.44)*signf(rng.randf()-0.5)+Y*rng.randf_range(1.0,2.2)
	for i in 8:
		var chip := scar+Vector3(rng.randf_range(-0.36,0.36),rng.randf_range(-0.48,0.48),0.018)
		b.rock(chip,Vector3(0.27,0.16,0.065),plaster.darkened(0.33),Basis(Z,i*2.4))
		b.rock(chip+Z*0.04,Vector3(0.11,0.09,0.04),TIMBER)
	var base := p+Y*(h+0.01)
	if style == "chapel":
		_tiled(b,base,d,w,1.48,Basis(Y,PI/2),false,Color("b56647"))
		_bell(b,front+Vector3(w*0.5-1.54,0,-1.32))
		return 8.0
	if industrial:
		return _works(b,base,w,d,profile)
	if style == "inn":
		var canvas := Color("a23627") if profile%2 else Color("ab712e")
		if w>14:
			for s: float in [-1,1]:
				_awning(b,front+X*s*w*0.26,w*0.31,canvas)
		else:
			_awning(b,front,minf(6.1,w*0.64),canvas)
	if style == "fish":
		_awning(b,front,minf(6.1,w*0.64),TEAL)
		if profile == 0:
			_tiled(b,base,w,d,1.28,Basis.IDENTITY,false,TEAL)
			_damage(b,base+Vector3(w*0.19,0.64,d*0.25+0.115),Basis(X,atan2(1.28,d*0.5+0.23)),rng)
			return base.y+1.35
		for s: float in [-1,1]:
			var bay := base+X*s*w*0.25
			b.gable(bay+Y*0.55,Vector3(d+0.48,1.1,w*0.5),TEAL,Basis(Y,PI/2))
			b.box(bay+Y*1.1,Vector3(0.17,0.12,d+0.51),STONE)
			for i in 5:
				var seam := bay+Z*d*(i*0.23-0.46)
				for end: float in [-1,1]:
					b.beam(seam+Y*1.1,seam+X*w*end*0.25,0.084,TEAL.darkened(0.27))
		return base.y+1.16
	var hip := style == "villa" and profile != 4
	var along_z := d>w and profile%2 == 0
	var turn := Basis(Y,PI/2) if along_z else Basis.IDENTITY
	var length := d if along_z else w
	var depth := w if along_z else d
	var clay := TILE.lerp(Color("8d654b"),profile*0.15)
	if profile == 3 and hip:
		# An older pitched side wing survives the rebuilding of the manor.
		_tiled(b,base-X*w*0.17,w*0.66,d,1.56,Basis.IDENTITY,true,clay)
		_tiled(b,base+X*w*0.33,d,w*0.34,1.12,Basis(Y,PI/2),false,TILE)
	else:
		_tiled(b,base,length,depth,1.43,turn,hip,clay)
		var slope := turn*Basis(X,atan2(1.43,depth*0.5+0.23))
		var face := base+turn*Vector3(-0.12*length,0.57,(depth+0.46)*0.3)
		if profile == 4:
			# Storm patch on the east villa, held down with wooden battens.
			b.box(face+slope.y*0.084,Vector3(3.16,0.094,1.87),Color("635943"),slope)
			for i in 3:
				b.box(face+slope.y*0.164+slope.x*(i-1)*1.26,Vector3(0.109,0.08,2.1),TIMBER,slope)
		elif profile in [3,6]:
			_damage(b,face,slope,rng)
		elif profile in [1,2,5]:
			_dormer(b,face,turn,shutters)
	var flue := base+turn*Vector3(length*(0.21 if seed_id%2 else -0.21),0,-0.62)
	b.box(flue+Y*0.92,Vector3(0.56,1.84,0.62),plaster.darkened(0.12))
	b.box(flue+Y*1.9,Vector3(0.75,0.15,0.79),TILE.darkened(0.22))
	b.box(flue+Y*1.98,Vector3(0.4,0.05,0.44),SHADE)
	return base.y+2.005


static func _arch(b: Batch, p: Vector3, paint: Color) -> void:
	var crown := p+Y*1.86
	b.cylinder(crown+Z*0.046,0.89,0.1,paint,Basis(X,PI/2))
	b.box(p+Y*0.93+Z*0.08,Vector3(1.74,1.86,0.12),paint)
	for i in 7:
		var x := (i-3)*0.24
		var height := 1.83+sqrt(0.75-x*x)
		b.box(p+Vector3(x,height*0.5,0.15),Vector3(0.227,height,0.049),paint.lightened(0.085*(i%3)))
	for s: float in [-1,1]:
		b.box(p+Vector3(s*0.97,0.93,0.12),Vector3(0.22,1.86,0.25),STONE)
		b.box(p+Vector3(0,1+s*0.57,0.21),Vector3(1.68,0.108,0.07),TIMBER)
		b.cylinder(p+Vector3(0.18*s,1.07,0.21),0.075,0.12,Color("d9a456"),Basis(X,PI/2))
	b.box(p+Vector3(0,1.36,0.18),Vector3(0.046,2.72,0.07),TIMBER)
	for i in 9:
		var turn := Basis(Z,(i-4)*PI/9)
		b.box(crown+turn.y*0.97+Z*0.12,Vector3(0.342,0.26,0.27),STONE.darkened(0.08*(i%2)),turn)


static func _window(b: Batch, p: Vector3, turn: Basis, paint: Color, factory: bool) -> void:
	var sill := p+Y*(2.66 if factory else 1.92)+turn.z*0.032
	b.box(sill,Vector3(1.34,1.33,0.092),SHADE,turn)
	b.box(sill+turn.z*0.08,Vector3(0.066,1.34,0.06),STONE,turn)
	b.box(sill-Y*0.72,Vector3(1.52,0.13,0.32),STONE,turn)
	for s: float in [-1,1]:
		if factory:
			b.box(sill+turn.z*0.079+Y*s*0.23,Vector3(1.33,0.065,0.05),TIMBER,turn)
		else:
			var leaf := sill+turn.x*s*0.68+turn.z*0.1
			b.box(leaf,Vector3(0.39,1.29,0.13),paint,turn)
			for i in 4:
				b.box(leaf+Y*(i-1.5)*0.28+turn.z*0.078,Vector3(0.34,0.068,0.044),paint.darkened(0.35),turn)


static func _awning(b: Batch, p: Vector3, width: float, canvas: Color) -> void:
	for i in 11:
		var paint := STONE if i%2 else canvas
		var cloth := p+X*(i-5)*width/11
		b.box(cloth+Y*2.87+Z*0.68,Vector3(width/11,0.086,1.52),paint,Basis(X,0.39))
		b.box(cloth+Y*2.46+Z*1.38,Vector3(width/11,0.26,0.09),paint)
	var sign_pos := p+Y*2.53+Z*1.48
	b.box(sign_pos,Vector3(1.74,0.65,0.17),SHADE)
	if canvas == TEAL:
		b.rock(sign_pos+Z*0.15,Vector3(0.89,0.39,0.13),STONE)
		b.cone(sign_pos+Z*0.15-X*0.53,0.21,0.32,STONE,Basis(Z,-PI/2))
	else:
		b.box(sign_pos+Z*0.12,Vector3(0.46,0.45,0.13),Color("dd9638"))
		b.box(sign_pos+Z*0.15+Y*0.18,Vector3(0.52,0.11,0.15),STONE)
		b.box(sign_pos+Z*0.1+X*0.29,Vector3(0.18,0.24,0.06),STONE)


static func _tiled(b: Batch, p: Vector3, w: float, d: float, rise: float, turn: Basis, hip: bool, clay: Color) -> void:
	var size := Vector3(w+0.46,rise,d+0.46)
	if hip:
		b.hip(p+Y*rise*0.5,size,clay,turn)
	else:
		b.gable(p+Y*rise*0.5,size,clay,turn)
	var ridge := size.x*(0.46 if hip else 1.0)
	b.box(p+Y*rise,Vector3(ridge,0.14,0.22),clay.lightened(0.15),turn)
	if hip:
		for side: float in [-1,1]:
			var tip := p+turn.x*ridge*side*0.5+Y*rise
			for end: float in [-1,1]:
				b.beam(tip,p+turn*Vector3(size.x*side*0.5,0,size.z*end*0.5),0.116,clay.lightened(0.13))


static func _dormer(b: Batch, p: Vector3, turn: Basis, paint: Color) -> void:
	var face := p+turn.z*0.52
	b.box(p+Y*0.24,Vector3(1.78,1.08,1.23),STONE,turn)
	b.box(face+Y*0.4+turn.z*0.13,Vector3(1.24,0.64,0.1),SHADE,turn)
	for i in 3:
		b.box(face+Y*(0.22+i*0.18)+turn.z*0.21,Vector3(1.19,0.085,0.11),paint,turn)
	b.gable(p+Y*1.03,Vector3(1.56,0.59,2.12),paint,turn*Basis(Y,PI/2))


static func _damage(b: Batch, p: Vector3, slope: Basis, rng: RandomNumberGenerator) -> void:
	# Charred decking follows the pitch. The exposed rafters break off at the eave.
	slope = slope*Basis(Y,rng.randf_range(-0.18,0.25))
	b.rock(p,Vector3(3.54,0.23,2.34),Color("443129"),slope)
	for i in 5:
		var rafter := p+slope*Vector3((i-2)*0.53,0.126,rng.randf_range(-0.23,0.22))
		var wood := TIMBER.lightened(rng.randf_range(0.0,0.26))
		b.box(rafter,Vector3(0.153,0.17,rng.randf_range(1.28,2.38)),wood,slope*Basis(Y,0.09*i-0.2))
	b.box(p+slope.y*0.24,Vector3(2.47,0.16,0.19),TIMBER,slope*Basis(Y,0.39))
	for i in 22:
		var rim := Vector3(cos(i*2.4)*1.62,0.06,sin(i*2.4)*0.97)*rng.randf_range(0.83,1.25)
		var chip := p+slope*(rim+Vector3(rng.randfn(0,0.19),0,rng.randfn(0,0.16)))
		var tile := TILE.lightened(rng.randf_range(0.01,0.27)) if i%3 else Color("ad906e")
		b.rock(chip,Vector3(0.39,0.21,0.32),tile,slope*Basis(Y,i*1.41))


static func _bell(b: Batch, p: Vector3) -> void:
	var bronze := Color("cf963b")
	b.box(p+Y*2.62,Vector3(2.82,5.24,2.82),STONE)
	for i in 2:
		b.box(p+Y*(5.18+i*1.38),Vector3(3.01,0.18,3.01),STONE.darkened(0.1))
		for j in 2:
			b.box(p+Vector3(i*2.26-1.13,5.88,j*2.26-1.13),Vector3(0.56,1.39,0.56),STONE)
	b.cylinder(p+Vector3(0,6.28,0.53),0.11,0.55,TIMBER)
	b.cone(p+Vector3(0,5.85,0.53),0.61,0.98,bronze)
	b.cylinder(p+Vector3(0,5.45,0.53),0.63,0.18,Color("926427"))
	b.cone(p+Y*7.05,1.65,0.86,TEAL)
	b.box(p+Y*7.59,Vector3(0.14,0.82,0.15),bronze)
	b.box(p+Y*7.76,Vector3(0.69,0.14,0.16),bronze)
	var clock := p+Vector3(0,3.82,1.44)
	b.cylinder(clock,0.98,0.14,TIMBER,Basis(X,PI/2))
	b.cylinder(clock+Z*0.091,0.84,0.09,Color("ecd398"),Basis(X,PI/2))
	b.beam(clock+Z*0.18,clock+Vector3(-0.55,0.26,0.18),0.092,SHADE)
	b.beam(clock+Z*0.18,clock+Vector3(0.22,0.49,0.18),0.11,SHADE)


static func _works(b: Batch, p: Vector3, w: float, d: float, profile: int) -> float:
	if profile in [1,3,4]:
		var across := profile == 4
		var frame := Basis(Y,PI/2) if across else Basis.IDENTITY
		_sawtooth(b,p,d if across else w,w if across else d,frame)
		return p.y+1.32
	var roof := Color("576b6b") if profile == 6 else Color("856351")
	b.gable(p+Y*0.56,Vector3(w+0.26,1.12,d+0.3),roof)
	var slope := Basis(X,atan2(1.12,d*0.5+0.15))
	for i in 4:
		var pane := p+Vector3(w*(i-1.5)*0.151,0.576,d*0.25)
		b.box(pane,Vector3(w*0.15,0.15,d*0.28),SHADE,slope)
		b.box(pane+slope.y*0.1,Vector3(w*0.14,0.08,d*0.25),Color("688990"),slope)
	if profile == 6:
		b.box(p+Y*1.23,Vector3(w*0.83,0.64,1.64),SHADE)
		b.gable(p+Y*1.79,Vector3(w*0.87,0.53,1.95),TEAL)
		return p.y+2.055
	var stack := p+Vector3(-w*0.31,0,-d*0.29)
	b.cylinder(stack+Y*1.4,0.59,2.8,Color("98492f"))
	b.cylinder(stack+Y*2.84,0.72,0.23,TIMBER)
	b.cylinder(stack+Y*2.94,0.49,0.11,Color("271f1c"))
	return p.y+2.995


static func _sawtooth(b: Batch, p: Vector3, w: float, d: float, turn: Basis) -> void:
	var bays := maxi(2,roundi(d/4.2))
	var span := d/bays
	var frame := turn*Basis(X,Vector3(0,1,span*0.26/1.25),Z)
	var pitch := turn*Basis(X,atan2(1.25,span*0.24))
	for i in bays:
		var bay := p+turn.z*((i+0.5)*span-d*0.5)
		b.gable(bay+Y*0.625+turn.z*span*0.13,Vector3(w+0.3,1.25,span),Color("5f655e"),frame)
		var glass := bay+turn.z*span*0.38+Y*0.64
		var pane := Vector2(1.25,span*0.24).length()
		b.box(glass,Vector3(w+0.26,0.08,pane),Color("71989d"),pitch)
		for j in 6:
			b.box(glass+turn.x*w*(j*0.2-0.5),Vector3(0.1,0.16,pane),SHADE,pitch)
		b.box(bay+Y*1.25+turn.z*span*0.26,Vector3(w+0.32,0.14,0.16),SHADE,turn)
