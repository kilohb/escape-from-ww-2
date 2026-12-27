extends RefCounted

const Batch := preload("res://campaign/landmark_batch.gd")
const WALLS := [Rect2(-15,13,12.8,0.65),Rect2(2.2,13,12.8,0.65),Rect2(-15,20.35,30,0.65)]
const STONE := Color("d7bd93")
const MORTAR := Color("89755d")
const PATINA := Color("50857c")
const IRON := Color("303e40")
const RUST := Color("a45734")
const RIBS := [-14.8,-8.3,-2.46,2.46,8.3,14.8]
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK


static func build(b: Batch, lid: Batch) -> void:
	_channel(b)
	for wall: Rect2 in WALLS:
		var length := wall.size.x
		var p := Vector3(wall.get_center().x,0,wall.get_center().y)
		b.box(p+Y*0.43,Vector3(length,0.86,0.65),MORTAR.darkened(0.34))
		var upper := b if p.z<17 else lid
		upper.box(p+Y*1.73,Vector3(length,1.74,0.65),MORTAR)
		upper.box(p+Y*2.51,Vector3(length,0.22,0.84),STONE)
		var n := roundi(length/1.27)
		for i in n:
			var ashlar := p+X*length*((i+0.5)/n-0.5)
			b.box(ashlar+Y*0.68,Vector3(length/n-0.018,0.39,0.69),STONE.darkened(0.31+0.08*cos(i)))
		# Low feed pipes hug the inside wall, leaving the doorways clear.
		var pipe := p+Y*0.39+Z*(0.405 if p.z<17 else -0.405)
		b.cylinder(pipe,0.112,length-0.16,RUST,Basis(Z,PI/2))
		for i in range(0,n,2):
			var joint := pipe+X*length*((i+0.5)/n-0.5)
			b.cylinder(joint,0.152,0.133,IRON,Basis(Z,PI/2))
			b.box(joint,Vector3(0.09,0.44,0.14),IRON)
	for x: float in [-11.4,-5.3,4.8,10.3]:
		_grille(lid,Vector3(x,1.62,21.01))
	# Keep narrow piers in section as a reminder of the solid retaining wall.
	for x: float in RIBS:
		b.box(Vector3(x,1.68,20.68),Vector3(0.44,1.7,0.82),STONE.darkened(0.18))
	_vault(lid)


static func _channel(b: Batch) -> void:
	# Keep even the grate bars below the player's ground ring at 0.025 m.
	var p := Vector3(0,0,17)
	b.box(p-Y*0.035,Vector3(30,0.078,7.98),IRON)
	for s: float in [-1,1]:
		for row in 3:
			var n := 20+row%2
			var span := 30.0/n
			for i in n:
				var slab := p+Vector3((i+0.5)*span-15,-0.008,s*(1.37+row*0.815))
				var tint := Color("736f60").darkened(0.17+0.084*sin(i*4.32+row+s))
				b.box(slab,Vector3(span-0.027,0.041,0.799),tint)
		b.box(p+Z*s*0.897,Vector3(30,0.034,0.152),Color("93876c"))
	b.box(p,Vector3(29.98,0.016,1.65),Color("2e6464"))
	for i in 76:
		var wave := p+Vector3(13.6*sin(i*5.78),0.008,0.71*cos(i*4.73))
		b.rock(wave,Vector3(0.63+0.32*sin(i),0.009,0.085),Color("679e93"),Basis(Y,0.14*cos(i)))
	# Walkable iron drain covers at the mouths and at the north turn.
	for x: float in [-14.4,0,14.4]:
		for i in 9:
			b.box(p+Vector3(x+(i-4)*0.126,0,0),Vector3(0.071,0.04,1.74),IRON)
		for s: float in [-1,1]:
			b.box(p+Vector3(x,0,s*0.51),Vector3(1.12,0.032,0.081),RUST.darkened(0.25))


static func _grille(lid: Batch, p: Vector3) -> void:
	lid.cylinder(p,0.57,0.072,IRON,Basis(X,PI/2))
	lid.box(p-Y*0.31+Z*0.015,Vector3(1.11,0.63,0.086),IRON)
	for i in range(-2,3):
		lid.box(p+X*i*0.2+Z*0.086-Y*0.07,Vector3(0.051,1.1,0.062),PATINA.darkened(0.32))
	for i in range(-4,5):
		var arc := Basis(Z,i*PI/9)
		lid.box(p+arc.y*0.67+Z*0.052,Vector3(0.234,0.22,0.22),STONE.darkened(0.12*(i%2)),arc)
	for s: float in [-1,1]:
		lid.box(p+Vector3(s*0.67,-0.31,0.05),Vector3(0.22,0.63,0.21),STONE)


static func _vault(lid: Batch) -> void:
	# A shallow barrel vault on limestone ribs. The end ribs form the two open arches.
	var centre := Vector3(0,-0.9,17)
	for i in range(-5,6):
		var arc := Basis(X,i*0.152)
		var course := centre+arc.y*5.0
		var paint := PATINA.darkened(0.13+0.065*cos(i*2.15))
		if i < -3:
			for s: float in [-1,1]:
				lid.box(course+X*s*8.7,Vector3(12.6,0.34,0.794),paint,arc)
		else:
			lid.box(course,Vector3(30,0.34,0.794),paint,arc)
		for x: float in RIBS:
			lid.box(course+X*x,Vector3(0.45,0.58,0.81),STONE.darkened(0.08+0.05*sin(i+x)),arc)
	for x: float in RIBS:
		lid.box(Vector3(x,1.68,13.32),Vector3(0.44,1.7,0.82),STONE.darkened(0.18))
	# Raised portal joins the lower eave to the crown over the north entrance.
	var head := Vector3(0,3.52,13.66)
	lid.box(head,Vector3(5.54,0.24,1.92),STONE)
	for i in range(-8,9):
		var x := i*0.31
		var sill := 0.16+sqrt(9.61-x*x)
		lid.box(Vector3(x,(3.45+sill)*0.5,13.67),Vector3(0.31,3.45-sill,1.64),MORTAR)
		var arc := Basis(Z,-asin(x/3.1))
		lid.box(Vector3(x,sill,12.86),Vector3(0.34,0.36,0.31),STONE.darkened(0.06*abs(i%2)),arc)
	# The screw and handwheel above the gate mark the central path in plan view.
	var wheel := head+Y*0.69-Z*0.17
	lid.cylinder(head+Y*0.16-Z*0.17,0.41,0.24,IRON)
	lid.cylinder(wheel-Y*0.18,0.109,0.68,IRON)
	for i in 12:
		var radial := Basis(Y,i*TAU/12)
		lid.box(wheel+radial.z*0.69,Vector3(0.39,0.103,0.105),RUST,radial)
		if i%3==0:
			lid.beam(wheel,wheel+radial.z*0.69,0.08,IRON)
