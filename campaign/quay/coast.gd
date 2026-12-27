extends RefCounted

const Batch := preload("res://campaign/landmark_batch.gd")
const SEA := -1.25
const IRON := Color("394341")
const RUST := Color("995637")
const OCHRE := Color("c48b42")
const WOOD := Color("78573e")
const FOAM := Color("c6e0d5")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK


static func build(b: Batch, parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 194307
	var water := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://campaign/quay/sea.gdshader")
	surface.material = mat
	surface.size = Vector2(200,61)
	water.mesh = surface
	water.position = Vector3(0,SEA,-61.5)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	b.box(Vector3(0,-0.96,-30.51),Vector3(200,1.76,1.02),Color("665f53"))
	for i in range(-48,48):
		var rim := Vector3(i*1.5+0.75,-0.06,-30.55)
		b.box(rim,Vector3(1.48,0.24,1.08),Color("b9aa8c").darkened(rng.randf_range(0,0.21)))
		if i%5==0:
			b.cylinder(rim+Y*0.31,0.16,0.39,IRON)
			b.cylinder(rim+Y*0.54,0.23,0.11,IRON)
		if i%2==0:
			b.box(rim-Z*0.52-Y*0.77,Vector3(0.25,1.67,0.29),WOOD)
	b.beam(Vector3(-29.7,SEA+1.16,-32.26),Vector3(-29.25,0.35,-30.55),0.066,WOOD)
	b.beam(Vector3(-21.3,SEA+1.16,-32.08),Vector3(-21.75,0.35,-30.55),0.066,WOOD)
	_boat(b,Vector3(-24,SEA,-34.1),false)
	_boat(b,Vector3(22,SEA,-39.2),true)
	_crane(b)


static func _hull(b: Batch, p: Vector3, turn: Basis, paint: Color, trim: Color) -> void:
	# Half-breadths along the keel. Continuous sheer strakes enclose the
	# transverse deck planks and sweep together at the stem.
	var plan := [Vector2(-7,0.88),Vector2(-6.43,1.59),Vector2(-5.4,1.98),
		Vector2(-3.28,2.09),Vector2(2.7,2.04),Vector2(4.58,1.77),
		Vector2(5.97,1.18),Vector2(7.24,0.04)]
	for i in range(1,plan.size()):
		var a: Vector2 = plan[i-1]
		var d: Vector2 = plan[i]-a
		var count := ceili(d.length()/0.25)
		for j in count:
			var plank := a+d*((j+0.5)/count)
			var tint := Color("947050").darkened(0.11+0.065*sin(plank.x*11.67))
			b.box(p+turn.x*plank.x+Y*0.73,Vector3(d.x/count,0.16,plank.y*2),tint,turn)
		for s: float in [-1,1]:
			var axis := (turn.x*d.x+turn.z*d.y*s).normalized()
			var frame := Basis(axis,Y,axis.cross(Y))
			var q := p+turn.x*(a.x+d.x*0.5)+turn.z*s*(a.y+d.y*0.5)
			b.box(q+Y*0.44,Vector3(d.length()+0.066,1.45,0.215),paint,frame)
			b.box(q+Y*0.23,Vector3(d.length()+0.05,0.22,0.233),RUST.darkened(0.29),frame)
			b.box(q+Y*1.18,Vector3(d.length()+0.08,0.106,0.249),trim,frame)
	b.box(p-turn.x*7+Y*0.44,Vector3(0.22,1.45,1.88),paint,turn)
	b.box(p-turn.x*7+Y*1.18,Vector3(0.25,0.106,1.94),trim,turn)


static func _boat(b: Batch, p: Vector3, fishing: bool) -> void:
	var turn := Basis(Y,-0.36 if fishing else 0.0)
	var bow := turn.x
	var side := turn.z
	var paint := Color("355672") if fishing else Color("405a4e")
	_hull(b,p,turn,paint,FOAM if fishing else Color("553e30"))
	for s: float in [-1,1]:
		for i in range(-2,3):
			var fender := p+bow*(i*1.94-0.94)+side*s*2.19
			b.cylinder(fender+Y*0.56,0.33,0.21,IRON,turn*Basis(X,PI/2))
			b.beam(fender+Y*0.84,fender+Y*1.23-side*s*0.16,0.059,WOOD)
	var cabin := p-bow*3.87+Y*1.58
	b.box(cabin,Vector3(2.69,1.61,2.75),Color("ded2aa") if fishing else WOOD,turn)
	b.box(cabin+Y*0.45,Vector3(2.76,0.57,2.81),Color("273c44"),turn)
	b.box(cabin+Y*0.89,Vector3(3.12,0.19,3.16),RUST if fishing else IRON,turn)
	b.cylinder(cabin-bow*0.94+Y*1.13,0.21,1.36,IRON)
	b.cylinder(cabin-bow*0.94+Y*1.83,0.25,0.076,RUST)
	for i in range(-1,2):
		b.box(cabin+bow*i*1.21+Y*0.45,Vector3(0.11,0.61,2.85),paint,turn)
	# A painted cork lifebuoy on the wheelhouse.
	var ring := cabin+bow*0.58+Y*1.07+side*0.46
	for i in 16:
		var radial := turn*Basis(Y,TAU*i/16)
		b.box(ring+radial.z*0.51,Vector3(0.212,0.18,0.19),FOAM if i%4==0 else Color("c54828"),radial)
	if fishing:
		var mast := p+bow*2.31
		var head := mast+Y*8.5
		b.beam(mast,head,0.18,WOOD)
		b.beam(head-Y*1.24-bow*2.2,head-Y*0.76+bow*2.2,0.13,WOOD)
		for s: float in [-1,1]:
			b.beam(head,p+Y*0.81+bow*s*6.01,0.042,IRON)
			b.sandbag(mast+side*s*1.08+Y*1.08,Vector3(3.4,0.87,1.17),Color("747954"),turn)
	else:
		# A lashed canvas load, exposed barrels and a coil on the foredeck.
		var cargo := p+X*0.44+Y*1.31
		b.box(cargo,Vector3(4.24,1.06,2.73),WOOD)
		b.hip(cargo+Y*0.84,Vector3(4.44,0.72,2.95),Color("767750"))
		b.box(cargo+Y*0.42,Vector3(4.43,0.17,2.96),Color("5d6241"))
		for s: float in [-1,1]:
			for i in range(-1,2):
				var ridge := cargo+Y*1.22+X*i
				var tie := cargo+X*i*1.52+Z*s*1.5+Y*0.52
				b.beam(ridge,tie,0.055,Color("b7945c"))
				b.beam(tie,tie-Y*1.01+Z*s*0.22,0.055,WOOD)
		for i in 3:
			var cask := p+X*(3.44+0.88*(i%2))+Z*(i*0.76-0.71)+Y*1.36
			b.cylinder(cask,0.437,1.11,WOOD)
			for h: float in [-0.41,0.48]:
				b.cylinder(cask+Y*h,0.46,0.092,IRON)
		for i in 28:
			var winding := Basis(Y,i*PI/7)
			b.box(p+X*5.62+Y*0.87+winding.z*(0.54-0.007*i),
				Vector3(0.25-0.003*i,0.124,0.114),Color("ba9868"),winding)


static func _crane(b: Batch) -> void:
	var base := Vector3(3,-0.85,-33.08)
	b.box(base,Vector3(6.4,1.92,4.4),Color("817862"))
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var foot := base+Vector3(s*2.51,0.91,t*1.61)
			b.beam(foot,base+Vector3(s*1.28,5.1,t*0.92),0.44,IRON)
			b.beam(foot,base+Vector3(-s*1.28,5.1,t*0.92),0.17,RUST)
	var pivot := base+Y*5.21
	b.cylinder(pivot,2.14,0.61,IRON)
	b.box(pivot+Y*1.42+X,Vector3(2.24,2.19,2.63),OCHRE)
	b.box(pivot+Y*1.85+X,Vector3(2.29,0.86,2.69),Color("29424b"))
	b.box(pivot+Y*2.57+X,Vector3(2.5,0.18,2.9),IRON)
	var tip := pivot+Vector3(-8.5,7.5,-9.7)
	var brace := Vector3(0.85,0,-0.74)
	for s: float in [-1,1]:
		b.beam(pivot+brace*s,tip+brace*s*0.38,0.24,OCHRE)
		b.beam(pivot+Y*4.5+Z*0.54,pivot+X*s*1.57,0.22,RUST)
	b.beam(pivot+Y*4.5+Z*0.54,tip,0.085,IRON)
	b.beam(tip-brace*0.4,tip+brace*0.4,0.27,IRON)
	for i in 12:
		var arm := pivot.lerp(tip,i/12.0)
		var rib := brace*(1.0-0.62*i/12.0)*(1 if i%2 else -1)
		b.beam(arm+rib,arm-rib+(tip-pivot)/12.0,0.139,RUST if i%4==0 else OCHRE)
	b.beam(tip,tip-Y*9.4,0.064,IRON)
	b.box(tip-Y*9.47,Vector3(0.66,0.8,0.5),OCHRE)
	b.beam(tip-Y*9.8,tip-Y*10.34+X*0.36,0.16,IRON)
