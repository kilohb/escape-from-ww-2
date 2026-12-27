extends RefCounted

## Sealed service wings. Keep the yard side inset from the parent wall
## on every axis so adjacent masonry never shares a visible face.
const Kit := preload("res://campaign/street_kit.gd")
const Y := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK


static func build(kit: Kit, ground, area: Rect2, kind: String, snow: bool, ash: bool) -> void:
	kit.foundation(area,Vector2.DOWN,0,ground)
	var b := kit.batch
	var w := area.size.x-0.12
	var d := area.size.y-0.12
	var wood := Kit.TIMBER if ash else Kit.PINE.darkened(0.25)
	var metal := Color("526466") if ash else Color("415758")
	var roof := Kit.SNOW if snow else metal
	var masonry := Kit.BRICK.darkened(0.23) if ash else Kit.STONE
	var wall := wood if kind in ["logs","loft","hoist"] else masonry
	var h := 1.31 if kind in ["grain","power"] else (2.81 if kind in ["saw","loft"] else 2.07)
	var p := kit._origin+Y*h
	kit._box(0,h*0.5,0,w,h,d,wall)
	for s: float in Kit.SIDES:
		kit._box(s*w*0.5,h*0.5,0,0.11,h*0.82,d*0.58,wall.darkened(0.34))
		kit._box(0,h*0.53,s*d*0.5,w*0.64,h*0.67,0.09,Kit.SOOT)
		kit._box(0,h*0.88,s*d*0.5,w*0.77,0.14,0.22,wood)
	match kind:
		"grain":
			var radius := minf(w,d)*0.44
			b.cone(p+Y*0.76,radius,1.58,wood,Basis(X,PI))
			b.cylinder(p+Y*2.11,radius,1.21,wood)
			for lift: float in [1.6,2.56]:
				b.cylinder(p+Y*lift,radius+0.09,0.15,Kit.IRON)
			b.cone(p+Y*3.01,radius+0.12,0.68,roof)
			b.beam(p+Y*0.97,p+Z*d*0.45,0.49,metal)
			b.box(p+Y*1.56,Vector3(0.25,0.29,d*0.77),Kit.IRON)
			for s: float in Kit.SIDES:
				for t: float in Kit.SIDES:
					b.box(p+Vector3(s*w*0.37,0.82,t*d*0.33),Vector3(0.22,1.81,0.22),Kit.IRON)
				b.box(p+Vector3(0,1.55,s*d*0.33),Vector3(w*0.87,0.22,0.23),Kit.IRON)
		"kiln":
			var throat := p+Vector3(-w*0.13,0,-d*0.13)
			for i in 4:
				b.cylinder(throat+Y*(0.21+i*0.46),1.01-i*0.12,0.49,masonry.darkened(i*0.057))
			b.cylinder(throat+Y*1.84,0.51,0.08,Kit.SOOT)
			for i in 5:
				var toe := X.rotated(Y,i*0.64)*0.56
				b.box(throat+toe+Y*(1.92+0.09*sin(i)),Vector3(0.21,0.38,0.33),Kit.BRICK,Basis(Y,i*0.64))
			b.cylinder(p+Vector3(w*0.09,0.34,d*0.34),0.4,w*0.66,masonry,Basis(Z,1.68))
		"hoist":
			var gold := Color("ae7435")
			var pivot := p+Vector3(-w*0.27,0.74,-d*0.13)
			var point := p+Vector3(w*0.34,2.35,d*0.31)
			b.box(pivot-Y*0.25,Vector3(1.07,1.21,1.04),gold)
			b.box(pivot+Y*0.45,Vector3(1.13,0.42,1.09),Kit.GLASS)
			b.box(pivot+Y*0.72,Vector3(1.24,0.16,1.17),roof)
			b.beam(pivot,point,0.28,gold)
			b.beam(pivot+Y*0.77,point,0.085,Kit.IRON)
			b.beam(point-Y*1.29,point,0.067,Kit.IRON)
			b.box(point-Y*1.37,Vector3(0.34,0.38,0.34),gold)
			b.cylinder(point,0.27,0.35,Kit.IRON,Basis(Z,PI/2))
			b.beam(point-Y*1.47,point-Y*1.84+X*0.19,0.12,Kit.IRON)
		"power":
			b.box(p+Y*0.72,Vector3(w*0.7,1.54,d*0.69),metal)
			for i in 7:
				b.box(p+Vector3(0,0.71,(i-3)*d*0.094),Vector3(w*0.88,1.34,0.12),Kit.IRON)
			b.box(p+Y*1.57,Vector3(w*0.79,0.19,d*0.76),roof)
			for i in 3:
				var insulator := p+X*(i-1)*w*0.25
				b.cylinder(insulator+Y*2.21,0.13,1.22,Kit.TRIM)
				for j in 3:
					b.cylinder(insulator+Y*(1.83+j*0.29),0.23,0.13,metal)
			b.box(p+Y*2.84,Vector3(w*0.72,0.17,0.19),Kit.BRICK)
		"saw":
			# Sheared gables leave a short glazed face to the north.
			var bay := d*0.5
			for s: float in Kit.SIDES:
				var ridge := p+Z*s*bay*0.5
				var frame := Basis(X,Vector3(0,1,-bay*0.28),Z)
				b.gable(ridge+Y*0.5-Z*bay*0.14,Vector3(w,1.0,bay),roof,frame)
				var slope := Basis(X,-atan2(1.0,bay*0.22))
				b.box(ridge+Y*0.53-Z*bay*0.39,Vector3(w+0.07,0.1,Vector2(1,bay*0.22).length()),Kit.GLASS,slope)
		"logs":
			b.box(p,Vector3(w-0.04,0.83,d-0.04),wood,Basis(X,Y,Vector3(0,-0.78/d,1)))
			b.box(p+Y*0.45,Vector3(w+0.24,0.18,d+0.23),roof,Basis(X,atan(0.78/d)))
			var count := maxi(4,ceili(w/0.97))
			var spacing := w*0.69/count
			for i in count:
				var q := p+X*(i-(count-1)*0.5)*spacing
				b.cylinder(q-Y*0.42,spacing*0.49,d+0.19,wood,Basis(X,PI/2))
				b.cylinder(q-Y*0.42,spacing*0.37,d+0.24,Kit.PINE,Basis(X,PI/2))
		"loft":
			var pitch := Basis(Y,PI/2)
			b.gable(p+Y*0.81,Vector3(d+0.19,1.69,w+0.22),Kit.SNOW if snow else Kit.BRICK,pitch)
			b.box(p+Y*0.66+Z*(d*0.5+0.12),Vector3(w*0.24,0.56,0.08),Kit.GLASS)
			b.box(p+Vector3(w*0.24,0.78,-d*0.21),Vector3(0.55,2.1,0.65),masonry)
