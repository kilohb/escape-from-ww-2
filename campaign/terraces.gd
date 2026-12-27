extends RefCounted

## Solid service buildings under two outdoor fighting positions. The lower
## roof owns the upper one. Only its street entrance belongs to the ground graph.
const Kit := preload("res://campaign/street_kit.gd")
const Y := Vector3.UP

const Wings := preload("res://campaign/terrace_wings.gd")
const N := Vector2.UP
const S := Vector2.DOWN
const W := Vector2.LEFT
const E := Vector2.RIGHT
enum { FARM, SIGNAL, FORT, TIMBER, SALT, QUARTERS, POWER, FOUNDRY, BOMB, RELAY }

# Positions are relative to each building's NW corner. S*4 means four
# metres along its south wall, E*2 means two metres down the east wall.
# Two ladders, then the two protected edges. Wings use signed width
# (west/east), or depth at the north end of a long riverside plot.
static func _lot(role: int, cabin: Rect2, first: Vector2, second: Vector2,
		low: Vector2, high: Vector2, kind := "", span := 0.0) -> Dictionary:
	return {"role":role,"cabin":cabin,"first":first,"second":second,
			"low":low,"high":high,"kind":kind,"span":span}


static var SITES := {
	"autumn":{
		Vector2i(-96,-43): _lot(FARM,Rect2(3.4,0.46,3.8,4.15),S*1.65,W*1.48,N*1.55,S*2.25,"grain",3.35),
		# The birch tower already watches the northern rail approach.
		Vector2i(-204,-74): _lot(SIGNAL,Rect2(0.38,0.36,7.48,3.22),S*11.15,E*1.46,E*1.7,S*2.35),
		Vector2i(-154,213): _lot(TIMBER,Rect2(0.55,0.4,5.6,3.12),E*5.4,S*2.2,S*6.4,N*2.9,"logs",-3.7),
		Vector2i(145,-79): _lot(FORT,Rect2(4.55,0.55,7.95,4.4),S*1.55,W*1.35,W*2.3,N*5.9),
		Vector2i(224,42): _lot(QUARTERS,Rect2(0.45,0.4,4.5,3.25),E*5.65,S*1.5,N*6.8,W*1.68,"loft",-3.55),
		Vector2i(289,-16): _lot(POWER,Rect2(5.3,0.54,5.98,4.25),W*5.76,S*3.92,N*2.12,E*1.69,"power",4.3),
	},
	"snow":{
		Vector2i(-174,114): _lot(TIMBER,Rect2(4.2,0.52,5.12,5.65),S*1.38,W*1.53,W*1.8,N*3.05,"logs",4.1),
		Vector2i(-73,174): _lot(FORT,Rect2(0.56,0.41,10.1,3.7),E*6.07,S*3.8,S*10.9,N*3.29),
		Vector2i(152,235): _lot(SALT,Rect2(0.41,0.38,3.86,5.46),E*5.84,E*1.34,S*5.93,N*1.88,"hoist",-3.9),
		Vector2i(210,23): _lot(QUARTERS,Rect2(3.9,0.43,4.3,3.44),W*6.1,S*2.66,W*2.22,N*1.8,"loft",3.35),
		# Leave the train side exposed and the ore yard's east end open.
		Vector2i(253,-77): _lot(SIGNAL,Rect2(0.49,0.46,5.32,4.76),S*9.14,E*1.67,N*8.14,W*2.86),
		Vector2i(340,-213): _lot(FOUNDRY,Rect2(5.7,0.62,4.38,3.88),W*4.85,W*2.0,S*4.68,N*1.27,"saw",5.2),
	},
	"ash":{
		Vector2i(84,-34): _lot(BOMB,Rect2(4.45,0.63,6.8,4.5),W*7.92,S*4.12,S*4.12,N*4.31,"loft",4.3),
		Vector2i(425,-123): _lot(SALT,Rect2(0.71,1.52,5.45,7.54),S*8.15,E*2.7,S*2.12,W*4.14,"hoist",6.2),
		Vector2i(383,-28): _lot(SIGNAL,Rect2(6.57,1.95,11.4,4.85),W*1.39,W*3.19,S*3.47,N*7.28),
		Vector2i(-294,-122): _lot(POWER,Rect2(0.75,0.58,6.68,8.3),E*11.85,E*3.2,S*5.09,N*4.55,"power",5.55),
		Vector2i(-187,-136): _lot(FOUNDRY,Rect2(7.5,0.64,8.15,3.75),S*1.6,S*2.48,N*4.3,E*1.55,"saw",-7.35),
		Vector2i(150,25): _lot(QUARTERS,Rect2(0.44,0.43,7.55,3.18),S*10.3,E*1.38,S*2.35,N*2.09,"loft",4.36),
		# The silo and the department store cover the inner streets.
		Vector2i(161,180): _lot(FARM,Rect2(3.65,2.99,5.62,4.3),S*1.65,W*1.38,E*1.36,S*3.77),
		Vector2i(-200,213): _lot(FORT,Rect2(0.82,0.55,9.02,4.8),S*14.87,E*1.51,E*2.32,S*3.2,"kiln",-4.65),
		Vector2i(-391,-34): _lot(BOMB,Rect2(0.58,0.43,5.05,4.44),E*6.88,S*1.79,S*6.8,N*3.45,"kiln",-6.8),
		Vector2i(-248,305): _lot(RELAY,Rect2(6.5,0.36,8.64,3.56),W*1.85,W*2.39,S*4.32,E*1.95,"power",5.24),
		Vector2i(39,304): _lot(TIMBER,Rect2(5.31,0.57,5.17,5.12),W*2.05,W*3.82,S*3.12,E*2.83,"logs",5.88)
	}
}


static func _edge(area: Rect2, anchor: Vector2) -> Vector2:
	var side := anchor.normalized()
	return area.position+area.size*side.max(Vector2.ZERO)+anchor.orthogonal().abs()


static func floor_plan(area: Rect2, level: float, step: float, entry: Vector2) -> Dictionary:
	var lip := _edge(area,entry)
	var face := entry.normalized()
	return {"type":"ladder","rim":area,"rect":area.grow(-0.29),"base_y":level,"height":step,
			"grip":lip,"face":face,"foot":lip+face*1.12,"top":lip-face*1.18,"cover":[]}


static func plan(area: Rect2, terrain, seed: int, site: Dictionary) -> Dictionary:
	var wing := Rect2()
	var porch := Vector2.ZERO
	if site.span != 0.0:
		var north := area.size.y > area.size.x
		var side := N if north else E*signf(site.span)
		var front := E if north else S
		var cut := absf(site.span)*side.abs()
		var recess := front*minf(3.8,area.size.dot(front)*0.36)
		var pos := area.position+(area.size-cut)*side.max(Vector2.ZERO)
		wing = Rect2(pos,cut+front*area.size.dot(front)-recess)
		porch = wing.get_center()+front*wing.size*0.5+recess*0.55
		area.position += cut*(-side).max(Vector2.ZERO)
		area.size -= cut
	var lower := floor_plan(area,0,3.46+0.22*((seed+site.role)%5),site.first)
	lower.base_y = terrain.height_at(lower.foot)
	lower.wing = wing
	lower.porch = porch
	var room: Rect2 = site.cabin
	room.position += area.position
	lower.upper = floor_plan(room,lower.base_y+lower.height,2.66+0.23*(seed%3),site.second)
	return lower


static func build(kit: Kit, ground, lower: Dictionary, variant: int, weather: String, site: Dictionary) -> void:
	var role: int = site.role
	var area: Rect2 = lower.rim
	var upper: Dictionary = lower.upper
	if lower.wing.has_area():
		Wings.build(kit,ground,lower.wing,site.kind,weather=="snow",weather=="ash")
	var snow := weather == "snow"
	var ash := weather == "ash"
	var stain := float(variant%5)*0.12
	var stone := Kit.BRICK.lerp(Kit.STONE,0.22+stain) if ash else Kit.STONE.lerp(Kit.TRIM,stain)
	var wood := Kit.TIMBER.lerp(Kit.PINE,stain)
	var siding := Kit.IRON.lerp(Kit.BRICK,stain) if ash else wood
	match role:
		SALT: stone = Color("813c2d") if snow else Color("625447")
		SIGNAL: siding = Color("904135")
		QUARTERS: stone = Color("a98c62") if snow else Color("b3a183")
		TIMBER: stone = Color("614333")
		FORT: stone = Color("606256")
		POWER: siding = Color("416261")
		FOUNDRY: stone = Color("484849")
		BOMB: stone = Color("683e33")
		RELAY: stone = Color("655c51")
	# A continuous skirt follows the slope. The small building on top is
	# solid, and its actual footprint also keeps feet out of the walls.
	kit.foundation(area,Vector2.DOWN,variant,ground)
	for level: Dictionary in [lower,upper]:
		var large: bool = level == lower
		var r: Rect2 = level.rim
		var base: float = level.base_y
		var top: float = base+level.height
		var w := r.size.x
		var d := r.size.y
		var wall := stone if large else siding
		var p := Vector3(r.get_center().x,top,r.get_center().y)
		var height: float = level.height+(2.85 if large else 0.0)
		kit.batch.ladder(Vector3(level.grip.x,base,level.grip.y),level.height,level.face,Kit.PINE if role in [FARM,TIMBER,SALT] else Color("bcad93"))
		kit.batch.box(p-Y*(height+0.12)*0.5,Vector3(w,height-0.12,d),wall)
		kit.batch.box(p-Y*0.11,Vector3(w+0.12,0.2,d+0.12),Kit.IRON)
		kit.batch.box(p-Y*0.04,Vector3(w,0.08,d),Kit.SNOW if snow else Kit.STONE.darkened(0.32))
		var bays := maxi(2,roundi(w/(3.66 if role in [FORT, FOUNDRY, POWER, SALT] else 2.53)))
		if role in [POWER, SIGNAL, FORT]:
			kit.batch.box(p-Y*0.27,Vector3(w+0.31,0.19,d+0.32),wall.darkened(0.24))
		elif role in [BOMB, TIMBER, QUARTERS]:
			for k in 4:
				var cx := (1 if k%2 else -1)*(w-0.12)*0.5
				var cz := (1 if k>1 else -1)*(d-0.12)*0.5
				kit.batch.box(p+Vector3(cx,-level.height*0.5,cz),Vector3(0.37,level.height+0.17,0.37),wood if not ash else Kit.STONE)
		var span := (w-0.48)/bays
		# Lower loading doors, upper observation slits and braced end walls.
		for i in bays:
			var panel := p+Vector3((i+0.5-bays*0.5)*span,-1.06,d*0.5)
			var ladder: bool = level.face == S and absf(panel.x-level.grip.x) < 0.5*span+0.64
			if role == RELAY:
				var frame := panel+Vector3.BACK*0.12-Y*0.26
				kit.batch.box(frame,Vector3(span-0.25,1.61,0.16),Kit.GLASS)
				for half in [-1,1]:
					var diagonal := Vector3(half*(span*0.5-0.05),0.96,0)
					kit.batch.beam(frame-diagonal+Vector3.BACK*0.14,frame+diagonal+Vector3.BACK*0.14,0.14,Kit.IRON)
				if large:
					kit.batch.box(frame-Y*1.4,Vector3(span-0.09,0.81,0.31),Kit.BRICK)
			elif role in [SIGNAL, FORT]:
				var glazed := role == SIGNAL
				var tint := Kit.GLASS if glazed else Kit.SOOT
				kit.batch.box(panel+Y*0.13,Vector3(span-0.19,1.28 if glazed else 0.34,0.1),tint)
				if glazed:
					kit.batch.box(panel+Y*0.13,Vector3(0.084,1.36,0.19),wood)
				if role == FORT and large and not ladder:
					var foot := panel+Vector3(span*0.31,-level.height+1.14,0.46)
					kit.batch.beam(foot,panel+Vector3(span*0.31,0.27,0.06),0.53,stone.darkened(0.24))
				if not ladder:
					kit.batch.box(panel+Y*0.91,Vector3(span,0.16,0.65),Kit.SNOW if snow else stone.lightened(0.12))
			elif role in [TIMBER, FARM, SALT] and large and not ladder:
				# Recessed loading doors under a pitched rain hood.
				var door := panel-Y*0.69
				kit.batch.box(door,Vector3(span-0.19,2.85,0.13),wood.darkened(0.3))
				for flank: float in [-1,1]:
					var brace := Vector3(span*0.41,flank*1.18,0)
					kit.batch.beam(door-brace+Vector3.BACK*0.14,door+brace+Vector3.BACK*0.14,0.095,Kit.PINE)
				var hood := door+Vector3(0,1.67,0.37)
				kit.batch.box(hood,Vector3(span,0.17,0.98),Kit.SNOW if snow else Kit.IRON,Basis(Vector3.RIGHT,0.22))
			elif role in [POWER,FOUNDRY]:
				var intake := panel-Y*(0.51 if large else 0.14)
				kit.batch.box(intake,Vector3(span-0.27,1.95,0.09),Kit.IRON)
				for k in 6:
					kit.batch.box(intake+Vector3(0,k*0.29-0.71,0.079),Vector3(span-0.42,0.13,0.14),siding.lightened(0.11))
			else:
				var tint := Kit.SOOT if role==BOMB else Kit.GLASS
				kit.batch.box(panel,Vector3(span*0.65,1.19,0.11),tint)
				kit.batch.box(panel,Vector3(0.11,1.23,0.19),wood)
				kit.batch.box(panel-Y*0.61,Vector3(span*0.76,0.12,0.22),Kit.SNOW if snow else Kit.IRON)
				if role==BOMB:
					kit.batch.box(panel+Vector3.BACK*0.09,Vector3(span*0.77,0.26,0.08),wood,Basis(Vector3.BACK,0.41*sin(i+variant)))
				elif large:
					kit.batch.box(panel-Y*1.53,Vector3(span*0.64,0.92,0.16),wood.darkened(0.26))
			kit.batch.box(panel+Vector3(span*0.5,0.02,0),Vector3(0.16,1.79,0.19),wall.darkened(0.35))
		for sign_x: float in [-1,1]:
			var end := p+Vector3(sign_x*w*0.5,-1.02,0)
			var count := ceili(d/3.7)
			for j in count:
				var mid := end+Vector3.BACK*(j+0.5-count*0.5)*d/count
				if level.face.x == sign_x and absf(mid.z-level.grip.y)<d/count*0.5+0.6:
					continue
				if large:
					kit.batch.box(mid-Y*1.28,Vector3(0.28,3.76,0.32),wall.darkened(0.32))
				if role in [SIGNAL,QUARTERS,SALT]:
					kit.batch.box(mid,Vector3(0.08,1.15,d/count-0.48),Kit.GLASS)
					kit.batch.box(mid+Y*0.62,Vector3(0.45,0.18,d/count-0.04),Kit.SNOW if snow else wood)
				elif role in [POWER,FOUNDRY]:
					var pipe := mid+Vector3(sign_x*0.12,0.32,0)
					kit.batch.cylinder(pipe,0.21,d/count,Color("974d33"),Basis(Vector3.RIGHT,PI/2))
					kit.batch.cylinder(pipe,0.254,0.23,Kit.IRON,Basis(Vector3.RIGHT,PI/2))
				elif role==FORT:
					kit.batch.box(mid,Vector3(0.07,0.33,d/count-0.59),Kit.SOOT)
				else:
					var beam := Vector3(0,0.72,0.44*d/count)
					kit.batch.beam(mid-beam,mid+beam,0.15,Kit.IRON if ash else wood)
					if role==TIMBER:
						beam.y *= -1.0
						kit.batch.beam(mid-beam,mid+beam,0.14,wood)
		# Worn, flush repair plates on the industrial decks and a timber
		# walkway on the wharf. Leave the roof outline readable from above.
		if large and role in [BOMB, SALT, TIMBER, RELAY, FOUNDRY]:
			var plank := role in [SALT,TIMBER]
			var tile := 0.28 if plank else 0.75
			var run := floori((w-1.6)/tile)
			for j in run:
				var t := (j+0.5-run*0.5)*tile
				var along := p+Vector3(t,0.032,0.5*d-1.21)
				var sheet := Kit.PINE.darkened(0.34) if plank else Kit.IRON.lerp(Kit.BRICK,0.22)
				if snow: sheet = sheet.lerp(Kit.SNOW,0.55)
				if not plank and (j+variant)%7>3: continue
				kit.batch.box(along,Vector3(tile-0.026,0.044,1.49+sin(j)*0.115),sheet.darkened(0.09+0.08*cos(j*1.4)),Basis(Y,0.011*sin(j)))
		# A low curb marks the outer edge.
		for sign_x: float in [-1,1]:
			kit.batch.box(p+Vector3(sign_x*(w*0.5-0.08),0.076,0),Vector3(0.16,0.17,d),stone)
		var seam_count := floori(w/(1.4 if ash else 0.88))
		for i in range(1,seam_count):
			var strip := p+Vector3(w*(float(i)/seam_count-0.5),0.006,0)
			if not snow:
				kit.batch.box(strip,Vector3(0.036,0.016,d-0.08),Kit.IRON)
			elif i%3==1:
				kit.batch.box(strip,Vector3(0.21,0.017,d-0.25),Color("cad3d2"))
	# Only these two edges get protected positions. The rest stay exposed.
	_defence(kit,lower,site.low,role,snow,variant)
	_defence(kit,upper,site.high,role,snow,variant+1)
	_profile(kit,upper,role,snow,ash)


# Keep equipment on an unused edge of the cabin, clear of both the
# climbing face and the defended side. No new standable level.
static func _profile(kit: Kit, deck: Dictionary, role: int, snow: bool, ash: bool) -> void:
	var b := kit.batch
	var room: Rect2 = deck.rim
	var normal := N
	if role == BOMB:
		normal = W if room.size.x>6.0 else E
	elif deck.outward == N and role != FORT:
		normal = -deck.face if deck.face != S else E
	var w := room.size.dot(normal.orthogonal().abs())
	var d := room.size.dot(normal.abs())
	var turn := Basis(Y,atan2(-normal.x,-normal.y))
	var mid := Vector3(room.get_center().x,deck.base_y+deck.height,room.get_center().y)
	var x := turn.x
	var back := mid-turn.z*(d*0.5+0.033)
	var edge := back+x*(w*0.5-0.53)
	var red := Color("98492f")
	var cap := Kit.SNOW if snow else Kit.IRON
	match role:
		SIGNAL:
			# Telegraph crossbars at the Volga, a pivoting semaphore at the railway.
			var mast := edge if not snow else back-x*(w*0.5-0.57)
			_block_drop(deck,mast,mast)
			b.cylinder(mast+Y*0.74,0.108,4.35,Kit.IRON)
			if ash:
				for h: float in [1.65,2.43]:
					b.box(mast+Y*h,Vector3(2.06,0.15,0.14),Kit.TIMBER,turn)
					for j in [-3,-1,1,3]:
						b.cylinder(mast+Y*(h+0.14)+x*j*0.29,0.08,0.26,Kit.TRIM)
			else:
				var angle := Basis(turn.z,0.35 if snow else -0.18)
				var pivot := mast+Y*2.55
				var arm := (angle*x)*(1 if snow else -1)
				b.box(pivot+arm*0.86,Vector3(2.09,0.39,0.14),red,angle*turn)
				b.box(pivot+arm*1.55,Vector3(0.31,0.41,0.16),Kit.TRIM,angle*turn)
				b.cylinder(pivot,0.23,0.25,Kit.SOOT,Basis(x,PI/2))
		FORT:
			# Armoured eyebrow and sloping bunker cheeks.
			b.box(back-Y*0.26,Vector3(w+0.46,0.48,0.51),cap)
			for side: float in Kit.SIDES:
				var cheek := mid+x*side*(w*0.5-0.21)
				b.box(cheek-Y*1.33+Vector3.FORWARD*(d*0.5-0.19),Vector3(0.69,2.71,0.68),Kit.STONE,Basis(Vector3.BACK,0.095*side))
		BOMB:
			# Stair-stepped stump, bare steel and loose courses at the blast corner.
			_block_drop(deck,edge,edge-x*3.18)
			for i in 7:
				var pos := edge-x*i*0.53
				var h := (1.64-0.22*i) if room.size.x>6.0 else (0.37+0.77*absf(sin(i*0.91)))
				b.box(pos+Y*(h*0.5-0.31),Vector3(0.525,h+0.62,0.38),Kit.BRICK.darkened(0.17+0.08*(i%3)),turn)
				b.box(pos+Y*h,Vector3(0.49,0.22,0.35),Kit.STONE,turn*Basis(Vector3.BACK,sin(i)*0.14))
			b.beam(edge-Y*0.85,edge+Y*2.37-x*0.48,0.09,Kit.IRON)
		RELAY:
			_block_drop(deck,back-x*2.4,back+x*2.4)
			for s: float in Kit.SIDES:
				var post := back+x*2.22*s
				b.beam(post-Y*1.6,post+Y*1.73,0.17,Kit.IRON)
				b.beam(post+Y*0.54,post-x*s*0.96+Y*1.47,0.12,Kit.STONE)
			b.beam(back-x*2.58+Y*1.51,back+x*2.58+Y*1.51,0.26,Kit.IRON)
			for i: int in [-1,0,1]:
				var insulator := back+x*i*1.07+Y*2.05
				b.cylinder(insulator,0.116,0.98,Kit.TRIM)
				for j in [-1,0,1]:
					b.cylinder(insulator+Y*j*0.23,0.215,0.13,Kit.STONE)
		POWER, FOUNDRY:
			var pipes := 1 if w<6 or not ash else 3
			for i in pipes:
				var root := edge-x*(i+0.42)*0.72
				_block_drop(deck,root,root)
				var h := (2.15 if role==FOUNDRY else 1.63)-i*0.38
				b.cylinder(root+Y*(h*0.5-1.06),0.24,h+2.12,red)
				for rise: float in [-1.55,0.32,h-0.14]:
					b.cylinder(root+Y*rise,0.29,0.15,Kit.IRON)
				b.cylinder(root+Y*h,0.196,0.025,Kit.SOOT)
				if role==POWER:
					b.cone(root+Y*(h+0.16),0.38,0.21,cap)
		QUARTERS:
			_block_drop(deck,edge,edge)
			b.box(edge+Y*0.03,Vector3(0.57,3.24,0.46),Kit.BRICK,turn)
			b.box(edge+Y*1.69,Vector3(0.72,0.24,0.58),cap,turn)
			for i in 2:
				b.cylinder(edge+x*(i-0.5)*0.37+Y*1.97,0.14,0.37,Kit.SOOT)
		TIMBER, SALT, FARM:
			# Lifting beams and a suspended pulley over the loading end.
			var end := back+Y*(1.67 if role==TIMBER else 1.05)
			_block_drop(deck,back-x*1.45,back+x*1.45)
			for s: float in Kit.SIDES:
				var leg := x*s*minf(1.34,w*0.35)
				b.beam(back+leg-Y*1.8,end+leg,0.19,Kit.TIMBER)
				b.beam(back+leg-Y*0.39,end+leg*0.45,0.13,Kit.PINE)
			b.beam(end-x*minf(w*0.47,1.68),end+x*minf(w*0.47,1.68),0.24,cap)
			b.cylinder(end-Y*0.27,0.29,0.21,Kit.IRON,Basis(x,PI/2))
			b.beam(end-Y*0.22,back-Y*1.86,0.052,Kit.SOOT)


# Match the Space prompt to the real lip. A short parapet can be vaulted,
# but the scout must move clear of chimney stacks, cables and broken walls.
static func _block_drop(deck: Dictionary, a: Vector3, b: Vector3) -> void:
	var area := Rect2(Vector2(a.x,a.z),Vector2.ZERO).expand(Vector2(b.x,b.z)).grow(0.61)
	deck.no_drop = area if not deck.has("no_drop") else deck.no_drop.merge(area)


static func _defence(kit: Kit, deck: Dictionary, mark: Vector2, role: int, snow: bool, variant: int) -> void:
	var face := mark.normalized()
	var across := face.orthogonal().abs()
	var edge: Rect2 = deck.rim
	var width := edge.size.dot(across)
	var distance := mark.length()
	var bags := role in [SALT, FARM, BOMB] or variant%3==0
	var timber := not bags and role in [QUARTERS,TIMBER]
	var limit := mini(6 if role in [FORT,FOUNDRY] else 5, floori(width*0.68/0.76))
	var count := clampi(floori((minf(distance,width-distance)-0.14)*2.0/0.76),2,maxi(2,limit))
	var mid := _edge(edge,mark)-face*0.29
	deck.outward = face
	deck.cover_height = 0.888 if bags else 0.85
	_panel(kit,deck,mid,face,count,snow,bags,timber)
	# Long fronts can carry a second short bay with a sight gap. Compact
	# emplacements get a return at the nearest corner if the ladder is clear.
	var toward := across*signf(width*0.5-distance)
	var room := maxf(distance,width-distance)-count*0.38
	if room > 4.2 and role in [FORT,SIGNAL,FOUNDRY,QUARTERS]:
		_panel(kit,deck,mid+toward*(count*0.38+2.2),face,2,snow,not bags,false)
	elif role in [BOMB,TIMBER,POWER] and minf(distance,width-distance) < count*0.38+1.0:
		var elbow := mid-toward*(minf(distance,width-distance)-0.31)-face*1.35
		_panel(kit,deck,elbow,-toward,2,snow,bags,timber)


static func _panel(kit: Kit, deck: Dictionary, mid: Vector2, face: Vector2, count: int, snow: bool, bags: bool, timber: bool) -> void:
	var across := face.orthogonal()
	var size := across.abs()*(count*0.76)+face.abs()*0.54
	var panel := Rect2(mid-size*0.5,size)
	if not deck.cover.is_empty():
		var clearance := panel.grow(0.91)
		if not deck.rim.encloses(panel) or clearance.has_point(deck.grip) or clearance.has_point(deck.top):
			return
		if deck.has("upper") and (clearance.intersects(deck.upper.rim) or clearance.has_point(deck.upper.foot)):
			return
	deck.cover.append(panel)
	var turn := Basis(Y,-across.angle())
	var p := Vector3(mid.x,deck.base_y+deck.height,mid.y)
	var width := count*0.76
	if bags:
		for row in 3:
			for i in count:
				var pos := p+turn.x*((i-0.5*(count-1))*0.76+0.062*(row%2))+Y*(0.15+row*0.279)
				kit.batch.sandbag(pos,Vector3(0.84,0.36,0.52),Kit.SNOW if snow and row==2 else Color("958368").darkened(0.045*i),turn*Basis(Y,0.079*sin(2*i+row)))
	elif timber:
		for row in 4:
			kit.batch.box(p+Y*(0.109+row*0.211),Vector3(width,0.208,0.34),Kit.SNOW if snow and row==3 else Kit.PINE.darkened(0.13+0.06*row),turn)
		for s: float in [-1,1]:
			kit.batch.box(p+Y*0.43+turn.x*s*(width*0.5-0.22),Vector3(0.16,0.88,0.52),Kit.TIMBER,turn)
	else:
		kit.batch.box(p+Y*0.38,Vector3(width,0.78,0.49),Kit.STONE,turn)
		for i in count:
			kit.batch.box(p+Y*0.79+turn.x*((i-0.5*(count-1))*0.76),Vector3(0.735,0.12,0.54),Kit.SNOW if snow else Kit.TRIM.darkened(0.06*(i%3)),turn)
