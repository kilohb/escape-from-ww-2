extends "res://campaign/landmark_kit.gd"

const Mount := preload("res://campaign/emplacement.gd")
var emplacements: Array[Dictionary] = []

## Single-storey interiors. The optional wing joins the main hall through
## an internal opening and shares the same roof fade and ground level.
# A single marked entrance faces the camera. Keep its centre aisle open.
func _hall(p: Vector3, w: float, d: float, kind: String, bay := 0,
		wing := Vector2.ZERO, shift := 0.0) -> void:
	# Width is signed to put the wing on the east or west wall. The front
	# door stays on the main axis even when the overall outline is asymmetric.
	var wing_side := signf(wing.x)
	var width := absf(wing.x)
	var bay_center := p + Vector3(wing_side * (w + width) * 0.5, 0, shift)
	var bunker := kind == "bunker"
	var factory := kind == "factory" or kind == "depot"
	var h := 3.34 if bunker else (7.6 if factory else 4.38)
	var wall := STONE if bunker else (BRICK if factory or kind == "barn" else WOOD)
	match kind:
		"fob": wall = Color("b69a71")
		"landing_pier": wall = Color("893e31")
		"ferry_fob": wall = Color("693e31")
		"sawmill":
			h = 4.12
			wall = Color("834734")
		"port_store":
			h = 6.74
			wall = Color("486372")
		"rail_goods":
			wall = Color("6a583a") if _snow else Color("b29671")
			h = 3.92 if _snow else 5.84
		"warehouse": h = 4.9
		"barn": h = 5.1
		"river_store":
			h = 3.84
			wall = Color("78554a")
	if factory:
		h = 6.25 if kind=="depot" else [5.88, 7.48, 7.78][bay]
		wall = Color("5d7368") if kind=="depot" else [Color("8e4939"), Color("954832"), Color("776754")][bay]
	var opening := minf(w * 0.36, 7.6)
	var half := (w - opening) * 0.5
	var front := p + Z * (d * 0.5 - 0.23)
	var back := p - Z * (d * 0.5 - 0.23)
	_foundation(p, w, d)
	_yard(p + Y * 0.03, w, d, Surface.SLAB)
	# The back stays closed when the roof and tall wall panels fade.
	_solid(back,w,1.09,0.46,wall)
	_box(back+Y*0.26,w,0.52,0.61,SLATE)
	var threshold := front+Z*0.42
	_box(threshold+Y*0.056,opening,0.08,0.82,IRON)
	for i in floori(opening/0.52):
		var x := (i-0.5*(floori(opening/0.52)-1))*0.52
		_box(threshold+Vector3(x,0.104,0),0.25,0.022,0.67,GOLD.darkened(0.09*(i%3)),Basis(Y,-0.39))
	for s: float in [-1, 1]:
		var edge := p + X * ((w * 0.5 - 0.23) * s)
		if s == wing_side:
			# Leave the full connection free, including the skirting.
			for end: float in [-1, 1]:
				var length := (d - wing.y) * 0.5 - end * shift
				var section := edge + Z * (end * (d - 0.92 - length) * 0.5)
				_solid(section, 0.46, 1.14, length, wall)
				_box(section + Y * 0.26, 0.61, 0.52, length, SLATE)
		else:
			_solid(edge, 0.46, 1.14, d - 0.92, wall)
			_box(edge + Y * 0.26, 0.61, 0.52, d, SLATE)
		var panel := front + X * (s * (w + opening) * 0.25)
		_solid(panel, half, 1.09, 0.46, wall)
		_box(panel + Y * 0.26, half, 0.52, 0.61, SLATE)
		var jamb := front + X * (s * (opening * 0.5 + 0.16))
		_box(jamb + Y * 0.54, 0.31, 1.08, 0.62, IRON)
		for i in 3:
			_box(jamb + Y * (0.18 + i * 0.31), 0.32, 0.12, 0.64, GOLD)
		if not bunker:
			_box(p + X * (s * opening * 0.45) + Y * 0.06, 0.11, 0.04, d - 1.2, GOLD)
	if bunker:
		var mg := p + Vector3(-w * 0.5 + 1.28, 1.38, 0)
		for end in [-1.0, 1.0]:
			_art.beam(mg, mg + Vector3(-0.14, -1.34, end * 0.62), 0.096, IRON)
		_art.beam(mg, mg + Vector3(1.21, -1.34, 0), 0.096, IRON)
		var turret := Mount.create(_site,emplacements,"bunker_mg",_site.name,mg,Vector2.LEFT,
				55.0,mg+Vector3(1.63,-1.38,0),mg-X*2.555,_site.position)
		var weapon := Batch.new()
		weapon.box(Vector3.ZERO,Vector3(1.11,0.23,0.34),ARMY)
		weapon.box(X*0.61,Vector3(0.47,0.18,0.19),BEAM)
		weapon.cylinder(Z*0.21,0.19,0.16,SLATE,Basis(X,PI*0.5))
		weapon.cylinder(-X*1.43,0.089,2.43,IRON,Basis(Z,PI*0.5))
		weapon.cylinder(-X*2.44,0.13,0.23,SLATE,Basis(Z,PI*0.5))
		weapon.flush(turret)
		for i in 14:
			_box(mg + Vector3(0.37 + sin(2.01 * i) * 0.69, -1.31, 0.64 + cos(i * 6) * 0.68),
					0.16, 0.04, 0.049, OAK, Basis(Y, sin(i * 4)))
		_block(mg, 1.56, 1.27)
		var plan := back + Vector3(-(w + opening) * 0.25, 1.84, 0.31)
		_box(plan - Z * 0.12, 2.62, 1.83, 0.2, SLATE)
		_box(plan, 2.48, 1.61, 0.06, BEAM)
		_box(plan + Z * 0.04, 2.32, 1.43, 0.04, LINEN)
		for i in 4:
			_box(plan + Vector3(-0.86 + 0.52 * i, sin(i * 1.63) * 0.33, 0.076), 0.53, 0.061, 0.05, RED, Basis(Z, cos(i)))
		for i in 6:
			_box(p + Vector3(w * 0.34, 0.078, i * 0.43 + 0.7), 1.93, 0.058, 0.38, WOOD)
		_crate(p + Vector3(w * 0.32, 0.05, -d * 0.27), ARMY, true)
		_crate(p + Vector3(w * 0.32, 0.05, -d * 0.27 + 1.36), ARMY)
	elif kind == "depot":
		_tram_shop(p, d)
	elif factory:
		_workfloor(p, w, d, bay, wing_side)
	elif wing_side:
		_store_floor(p, w, d, kind, wing_side)
	else:
		for i in 3:
			_crate(p + Vector3(-w * 0.32, 0.05, (i - 1) * 1.32), OAK if i % 2 else ARMY, i == 2)
		_drums(p + Vector3(w * 0.29, 0.05, -d * 0.24))
	if wing_side:
		_wing_floor(bay_center, width, wing.y, wing_side, kind, wall)
	var press := kind == "factory" and bay == 1
	var intake := p + Vector3(-12.73, 0, d * 0.5 + 2.82)
	if press:
		_foundation(intake, 6.72, 5.64)
		_solid(intake, 6.72, 1.08, 5.64, SLATE)
	var roof := _part("Cutaway")
	if press:
		_intake(intake)
	roof.add_to_group("cutaway_roof")
	var outside := Z * (d * 0.5 + 1.0)
	var room := {"rect": _rect(p,w,d), "node":roof, "door":_xz(p+outside),
			"base_y":_site.position.y, "roof_y":_site.position.y+h}
	roofs.append(room)
	if wing_side:
		room.wing = _rect(bay_center, width, wing.y)
		_wing_upper(bay_center, width, wing.y, wing_side, h, kind, wall)
	_box(back+Y*((h+1.09)*0.5),w,h-1.09,0.46,wall)
	for s: float in [-1, 1]:
		var edge := p + X * ((w * 0.5 - 0.23) * s)
		var panel := front + X * (s * (w + opening) * 0.25)
		var base := 1.94 if bunker else 1.14
		if s == wing_side:
			for end: float in [-1, 1]:
				var length := (d - wing.y) * 0.5 - end * shift
				var jamb := edge + Z * (end * (d - 0.92 - length) * 0.5)
				_box(jamb + Y * ((h + base) * 0.5), 0.46, h - base, length, wall)
			var clearance := minf(3.2, h - 0.76)
			_box(edge + Z * shift + Y * ((h + clearance) * 0.5), 0.46, h - clearance, wing.y - 0.92, wall)
		else:
			_box(edge + Y * ((h + base) * 0.5), 0.46, h - base, d - 0.92, wall)
		var upper := front + Y * ((h + 1.09) * 0.5)
		_box(upper + X * (s * (w + opening) * 0.25), half, h - 1.09, 0.46, wall)
		_box(upper + X * (s * (opening * 0.5 + 0.16)), 0.31, h - 1.09, 0.62, IRON)
		if factory:
			var beam := front+Vector3(s*(opening*0.5+0.16),h*0.35,0.34)
			_box(beam,0.33,h*0.70,0.15,GOLD.darkened(0.21))
			_box(beam+Y*(h*0.28)+Z*0.17,0.57,0.39,0.33,IRON)
			_box(beam+Y*(h*0.28)+Z*0.36,0.42,0.24,0.09,LINEN)
			_box(back+Vector3(s*w*0.27,h*0.62,-0.25),w*0.31,h*0.23,0.12,GLASS)
			for i in 5:
				_box(back+Vector3(s*w*0.27+(i-2)*w*0.053,h*0.62,-0.32),0.085,h*0.24,0.092,IRON)
		if bunker:
			for end: float in [-1, 1]:
				_box(edge + Vector3(0, 1.54, end * (d * 0.25 + 0.6)), 0.5, 0.8, d * 0.5 - 2.06, wall)
			_box(panel + Vector3(0, 1.54, 0.25), half * 0.67, 0.57, 0.1, IRON)
		else:
			var panes := 0 if kind in ["barn", "sawmill", "port_store"] else ceili(half / 3.8)
			if kind == "factory" and bay == 2:
				panes = 0
				_assembly_front(panel, half, h)
			for i in panes:
				var off := (float(i) + 0.5) * half / panes
				var pane := front + Vector3(s * (opening * 0.5 + off), h * 0.6, 0.26)
				if (factory or kind == "ferry_fob") and posmod(i + int(s) + bay, 3) == 0:
					_blasted_window(pane, 1, 2.2, h * 0.34)
				else:
					_window(pane, 2.2, h * 0.34, STONE)
				if factory:
					_box(front + Vector3(s * (opening * 0.5 + off), h * 0.73, 0.33), 2.24, 0.12, 0.14, IRON)
					_box(front + Vector3(s * (opening * 0.5 + off), h * 0.32, 0.3), 2.98, 0.18, 0.13, BRICK.darkened(0.32))
			for i in (0 if s == wing_side else 5):
				_box(edge + Vector3(0, h * 0.5, (i - 2) * (d - 1.12) * 0.25), 0.65, h, 0.39, IRON)
			for i in (0 if s == wing_side else 4):
				var slot := edge + Vector3(0, h * 0.64, (i - 1.5) * (d - 1.12) * 0.25)
				_box(slot, 0.55, h * 0.42, d * 0.16, GLASS)
				_box(slot, 0.58, 0.13, d * 0.16, STONE)
				_box(slot, 0.57, h * 0.42, 0.13, STONE)
			_box(front + Vector3(s * (w + opening) * 0.25, h * 0.87, 0.24), half, 0.33, 0.29, SLATE)
	if wing_side and not factory:
		_work_front(front, w, h, opening, kind)
	var lintel := h * (0.29 if factory else 0.21)
	_box(front + Y * (h - lintel * 0.5), opening, lintel, 0.49, wall)
	_box(front+Vector3(0,h-lintel,0.32),opening+0.72,0.23,0.22,IRON)
	if bunker:
		_box(p + Y * (h + 0.21), w + 0.9, 0.58, d + 0.9, STONE.darkened(0.12))
		_box(p + Y * (h + 0.51), w + 0.41, 0.11, d + 0.33, ICE if _snow else ARMY)
		for i in 11:
			var q := p + Vector3(0.31 * w * sin(i * 2.31), h + 0.565, d * 0.29 * cos(i * 0.71))
			_art.rock(q, Vector3(3.29, 0.06, 1.84), (ICE if _snow else ARMY).darkened(0.06 + 0.09 * (i % 3)))
		for i in 3:
			var mast := p + Vector3(w * 0.35 + i * 0.21, h + 0.59, -d * 0.26)
			var antenna := 2.58 + i * 0.91
			_art.cylinder(mast + Y * antenna * 0.5, 0.056, antenna, IRON)
			_art.cylinder(mast + Y * antenna, 0.078, 0.24, GOLD)
		for i in 4:
			_box(p + Vector3(i * 0.42 - 0.6, h + 0.69, 0), 0.26, 0.17, 2.53, IRON)
		_art.cylinder(p + Vector3(w * 0.28, h + 0.61, d * 0.26), 0.82, 0.21, SLATE)
		_art.cylinder(p + Vector3(w * 0.28, h + 0.78, d * 0.26), 0.67, 0.11, IRON)
		for s: float in [-1, 1]:
			for j in 5:
				_box(p + Vector3(s * (w * 0.5 - 0.4), h + 0.73, j - 2), 0.71, 0.33, 0.97, SAND)
				_box(p + Vector3(s * (j * 0.77 + 0.41), h + 0.73, -d * 0.5 + 0.52), 0.73, 0.33, 0.67, SAND)
	elif factory:
		# The service pipes run along the sealed back wall.
		for row in 2:
			var pipe := back + Vector3(0, 3.46 + row * 0.62, 0.45)
			_art.cylinder(pipe, 0.17, w - 2.1, COPPER if row == 0 else STONE, Basis(Z, PI * 0.5))
			for i in 8:
				_art.cylinder(pipe + X * ((i - 3.5) * w * 0.11), 0.25, 0.17, IRON, Basis(Z, PI * 0.5))
		var tile: Color = [Color("5d6967"), SLATE, Color("714a37")][bay]
		if kind == "factory" and bay == 0:
			_boiler_vault(p+Y*h,w,d)
		elif press:
			_press_nave(p+Y*h,w,d,wall)
		else:
			var count := 1 if kind == "depot" else 4
			var depth := d / count
			var rise := minf(depth * 0.26,2.62)
			for i in count:
				var q := p + Vector3(0, h, (i - (count - 1) * 0.5) * depth)
				_pitch(q, w, rise, depth, tile, wall)
				for side in [-1, 1]:
					var rot := Basis(X, atan2(rise, depth * 0.5) * side)
					var pane := q + Vector3(0, rise * 0.5, depth * 0.25 * side) + rot.y * 0.26
					_box(pane, w * 0.69, 0.11, 1.62, Color("67858a"), rot)
					for j in 11:
						var divider := pane + X * (w * (j - 5) * 0.068) + rot.y * 0.09
						_box(divider, 0.13, 0.12, 1.67, IRON, rot)
						if (j * 7 + bay * 2 + i) % 9 == 2 and j < 10:
							_box(divider + X * (w * 0.033), w * 0.057, 0.07, 1.56, tile.darkened(0.23), rot)
					if side > 0 and i == 2 and kind == "factory":
						var hit := pane + X * (w * (bay - 1) * 0.21) + rot.y * 0.12
						var span := 2.79
						_art.rock(hit, Vector3(span + 1.49, 0.43, 3.26), tile.darkened(0.45), rot)
						_art.rock(hit + rot.y * 0.11, Vector3(span, 0.36, 2.29), Color("231f1e"), rot)
						for j in 4:
							var rib := hit + rot * Vector3((j - 1.5) * span * 0.23, 0.24, 0.24 * sin(j))
							_box(rib, 0.14, 0.14, 2.59, RUST, rot * Basis(Y, sin(j) * 0.3))
				for side: float in [-1, 1]:
					var vent := q + X * w * 0.42 * side + Y * rise
					if bay == 2 and i%2 == 0:
						_box(vent+Y*0.46,1.97,1.15,1.48,BEAM)
						_box(vent+Y*1.09,2.14,0.16,1.66,IRON)
						continue
					_art.cylinder(vent, 0.82, 1.99, RUST if bay == 2 else STONE)
					_art.cone(vent + Y * 1.37, 1.21, 0.83, IRON)
		_box(front + Vector3(0, h * 0.71, 0.66), opening + 0.64, 0.19, 1.63, tile)
		if kind=="depot":
			var disc := front+Vector3(0,h-0.34,0.51)
			_art.cylinder(disc,1.49,0.32,LINEN,Basis(X,PI*0.5))
			_art.cylinder(disc,1.3,0.38,RED.darkened(0.24),Basis(X,PI*0.5))
			_box(disc+Vector3(0,0.56,0.21),1.62,0.34,0.12,LINEN)
			_box(disc+Vector3(0,-0.23,0.21),0.33,1.28,0.12,LINEN)
		else:
			_box(front + Vector3(0, h - 1, 0.25), 5.8, 1.84, 0.1, IRON)
			for i in bay + 1:
				_box(front + Vector3((i - bay * 0.5) * 0.89, h - 1, 0.36), 0.47, 1.24, 0.12, GOLD)
	elif kind == "ferry_fob":
		# River landing. A shell has stripped the middle of the freight shed.
		for i in 9:
			var rib := p+Vector3((i-4)*1.57,h,0)
			for side: float in [-1,1]:
				var end := rib+Z*side*d*0.51
				var ridge := rib+Y*1.86
				var torn := i in [2,3,4] and side>0
				var tip := end.lerp(ridge,0.21+0.14*(i%3)) if torn else ridge
				_art.beam(end,tip,0.17,IRON)
				var sheet := Basis(X,side*atan2(1.86,d*0.51))
				if not torn or i!=3:
					_box(end.lerp(tip,0.5)+sheet.y*0.124,1.54,0.13,end.distance_to(tip),
						Color("573e34").darkened(0.08*(i%4)) if i%3 else Color("423735"),sheet)
					if torn:
						_art.beam(tip,tip+Vector3(0.26,0.32,-0.72),0.11,RUST)
					for k in 3:
						var seam := end.lerp(tip,0.5)+sheet.y*0.19+X*((k-1)*0.48)
						_box(seam,0.045,0.042,end.distance_to(tip),SLATE.darkened(0.32),sheet)
			_art.beam(rib-Z*d*0.5,rib+Z*d*0.5,0.15,IRON)
		_box(p+Y*(h+1.99),w+0.47,0.18,0.42,IRON)
		_box(front+Y*(h-0.86)+Z*0.71,opening+1.8,0.17,1.68,SLATE,Basis(X,0.09))
	elif kind == "landing_pier":
		# The steep double ridge is readable even under fresh snow.
		for side: float in [-1,1]:
			var ridge := p+Vector3(side*w*0.25,h,0)
			_art.gable(ridge+Y*1.53,Vector3(d,3.06,w*0.5),wall,Basis(Y,PI*0.5))
			for pitch: float in [-1,1]:
				var slope := Basis(Z,-pitch*atan2(3.06,w*0.25))
				var mid := ridge+Vector3(pitch*w*0.125,1.53,0)
				_box(mid,4.65,0.24,d+0.84,BEAM,slope)
				_box(mid+slope.y*0.16,4.56,0.14,d+0.75,ICE.darkened(0.08),slope)
				for k in 13:
					var bank := mid+slope*Vector3(pitch*(1.69+0.35*cos(k*1.21)),0.231,(k-6)*0.74)
					_art.rock(bank,Vector3(1.1+0.42*sin(k),0.22,1.11),ICE,slope)
			_box(ridge+Y*3.27,0.29,0.26,d+0.91,SLATE)
			_box(ridge+Vector3(0,1.13,d*0.5),1.52,1.69,0.21,BEAM)
			for i in 6:
				_box(ridge+Vector3(0,0.52+i*0.25,d*0.5+0.13),1.3,0.078,0.11,LINEN)
	elif kind in ["sawmill", "port_store", "rail_goods", "river_store"]:
		_freight_roof(p + Y * h, w, d, kind, wall)
	elif kind == "fob":
		_pitch(p+Y*h,w,2.32,d,BRICK.darkened(0.16),wall)
		var stack := p+Vector3(4.64,h+2.43,-1.47)
		_box(stack,1.04,2.91,0.89,BRICK)
		_box(stack+Y*1.37,1.23,0.37,1.13,STONE)
		_box(stack+Y*1.56,0.74,0.03,0.63,IRON)
		_net(p+Vector3(-2.5,h+2.94,0),Vector2(7.61,5.23),kind.hash())
	else:
		_pitch(p + Y * h, w, d * 0.28, d, BRICK if kind == "barn" else SLATE, wall)
	_finish(roof)


# The boiler works has a longitudinal iron vault. Torn sheets expose the
# truss ties and the plant below, without introducing a second floor.
func _boiler_vault(p: Vector3, w: float, d: float) -> void:
	var bays := 14
	var rise := 4.25
	var tile := Color("536363")
	for i in bays:
		var a := 2.0 * i / bays - 1.0
		var b := 2.0 * (i + 1) / bays - 1.0
		var start := Vector3(a * w * 0.5, rise * (1.0-a*a), 0)
		var end := Vector3(b * w * 0.5, rise * (1.0-b*b), 0)
		var crown := p + (start + end) * 0.5
		var roll := Basis(Z, atan2(end.y-start.y, end.x-start.x))
		var span := start.distance_to(end)
		var skin := tile.lerp(IRON, 0.22+0.14*sin(1.98*i))
		# The blast came through the west shoulder of the vault.
		var gap: float = [4.4,7.1,5.6,2.2][i-2] if i in [2,3,4,5] else 0.0
		var ridge := crown + roll.y*0.15
		if gap > 0:
			for side: float in [-1,1]:
				var edge := side * (0.5*d+0.39)
				var cut := 2.12 + 0.5 * gap * side
				var lip := ridge + Z * cut
				_box(ridge+Z*((edge+cut)*0.5),span+0.04,0.18,absf(edge-cut),skin,roll)
				_box(lip+Y*0.18,span*0.94,0.12,1.16,RUST,roll*Basis(X,-side*0.46))
		else:
			_box(ridge,span+0.04,0.18,d+0.78,skin,roll)
		for rib in 6:
			var offset := Z*d*(rib*0.2-0.5)
			_box(crown+offset,span+0.09,0.38,0.21,IRON,roll)
			if gap > 0 and rib in [2,3]:
				_art.beam(p+offset+start,crown+offset-Y*0.87,0.14,RUST)
				_art.beam(p+offset+end,crown+offset-Y*0.87,0.14,RUST)
		for side: float in [-1,1]:
			var bar := p+start+Z*side*(d*0.5+0.13)
			if start.y > 0:
				_box(bar-Y*start.y*0.5,0.14,start.y,0.25,IRON)
			_box(crown+Vector3(0,-(crown.y-p.y)*0.5,side*(d*0.5-0.09)),
					w/bays, crown.y-p.y,0.19,GLASS if i != 4 else BEAM)
	for side: float in [-1,1]:
		_box(p+Z*side*(d*0.5+0.17),w+0.42,0.41,0.53,IRON)
		var sill := p+Z*side*(d*0.5+0.25)
		for i in 9:
			var u := (i-4)*0.19
			_art.beam(sill,sill+Vector3(u*w*0.5,rise*(1.0-u*u),0),0.11,STONE)
	# A vented lantern, short of the blown-out panels.
	_box(p+Y*(rise+0.48),3.82,0.85,d*0.78,IRON)
	_box(p+Y*(rise+0.98),4.28,0.22,d*0.82,RUST)
	for i in 9:
		_box(p+Vector3(0,rise+0.47,d*0.082*(i-4)),3.92,0.54,1.37,BEAM)


# A high press nave rises between two low service aisles. The cantilever
# hangs over the one exterior threshold and leaves the centre aisle free.
func _press_nave(p: Vector3, w: float, d: float, wall: Color) -> void:
	var span := w*0.47
	var run := (w-span)*0.5
	var rise := 5.34
	var crown := p + Y*rise
	_box(p+Y*rise*0.5,span,rise,d,wall.darkened(0.19))
	for side: float in [-1,1]:
		var shelf := p+X*side*(span+run)*0.5
		var slope := Basis(Z,-side*0.177)
		_box(shelf+Y*0.82,run+0.76,0.28,d+0.49,SLATE,slope)
		for i in 9:
			_box(shelf+Vector3(0,0.99,(i-4)*d*0.123),run+0.75,0.14,0.14,IRON,slope)
		var edge := p + X*side*(span*0.5+0.03)
		_box(edge+Y*3.32,0.23,2.43,d-0.33,GLASS)
		for i in 9:
			_box(edge+Vector3(0.07*side,3.48,(i-4)*d*0.122),0.37,3.56,0.26,STONE)
		var face := p + Z*side*(d*0.5+0.09)
		_box(face+Y*2.8,span-0.73,3.96,0.34,GLASS)
		for i in 10:
			var post := face+X*(i-4.5)*(span-0.64)/9.0
			_box(post+Y*2.62,0.18,rise,0.48,STONE)
			if i in [0,3,6,9]:
				_box(post+Y*1.69,0.47,7.22,0.61,BRICK)
		for i in 3:
			_box(face+Y*(1.02+i*1.69),span-0.19,0.11,0.54,IRON)
	_pitch(crown,span,2.22,d,Color("494f50"),wall)
	var jib := p+Z*(d*0.5)
	for side: float in [-1,1]:
		var base := jib+X*side*4.18
		var tip := base+Z*5.32
		_art.beam(base,tip,0.38,RUST)
		_art.beam(base+Y*3.8,tip,0.18,IRON)
	_box(jib+Z*4.73,9.1,0.63,0.45,RUST)
	var carriage := jib+Vector3(-2.35,-0.45,4.73)
	_box(carriage,1.23,0.76,0.94,IRON)
	_art.cylinder(carriage-Y*0.94,0.069,1.45,IRON)
	_art.cylinder(carriage-Y*1.73,0.33,0.39,GOLD,Basis(X,PI*0.5))


# Tall strip glazing and a suspended loading canopy on the final assembly line.
func _assembly_front(panel: Vector3, span: float, h: float) -> void:
	var width := span - 1.42
	var glass := panel + Vector3(0, h * 0.55, 0.32)
	_box(glass, width, h * 0.55, 0.14, GLASS)
	for row in 5:
		_box(glass + Vector3(0, (row - 2) * h * 0.136, 0.099), width, 0.09, 0.12, IRON)
	for i in 7:
		var post := glass + X * (width * (i / 6.0 - 0.5))
		_box(post + Z * 0.15, 0.15, h * 0.57, 0.18, SLATE)
		if i % 3 == 0:
			var foot := panel + Vector3(post.x - panel.x, 0, 0.44)
			_box(foot + Y * h * 0.5, 0.35, h, 0.55, BRICK.darkened(0.22))
			var tip := foot + Vector3(0, h * 0.45, 2.84)
			_art.beam(foot + Y * h * 0.82, tip, 0.089, IRON)
			_art.beam(foot + Y * h * 0.49, tip, 0.18, IRON)
	var shade := panel + Vector3(0, h * 0.47 + 0.13, 1.94)
	_box(shade, width + 0.42, 0.15, 3.1, SLATE, Basis(X, 0.11))
	_box(shade + Vector3(0,-0.16,1.56), width + 0.47, 0.23, 0.13, RUST)


func _store_floor(p: Vector3, w: float, d: float, kind: String, side: float) -> void:
	# Form a work island opposite the side passage and leave the axis clear.
	var line := p - X * side * (w * 0.5 - 2.25)
	if kind == "sawmill" or kind == "barn":
		_solid(line, 1.6, 0.78, d * 0.57, BEAM)
		vaults.append(blockers.back())
		for i in 9:
			var axle := line + Vector3(0, 0.9, (i - 4) * d * 0.06)
			_art.cylinder(axle, 0.17, 1.74, IRON, Basis(Z, PI * 0.5))
		if kind == "sawmill":
			_art.cylinder(line + Y * 1.07, 0.79, 0.14, STONE, Basis(Z, PI * 0.5))
			_box(line + Vector3(0.46, 1.18, -0.41), 0.58, 0.23, d * 0.4, OAK)
		else:
			for i in 3:
				_box(line + Vector3(0, 1.46, (i - 1) * 1.76), 1.24, 0.86, 1.42, SAND)
	elif kind == "rail_goods":
		var bench := line - Z * 0.57
		_solid(bench, 1.35, 1.03, d * 0.57, OAK)
		vaults.append(blockers.back())
		for i in 4:
			var parcel := bench + Vector3(0, 1.27, (i - 1.5) * d * 0.12)
			_box(parcel, 0.93, 0.48, 0.79, ARMY if i % 2 else SAND)
			_box(parcel + Y * 0.24, 0.16, 0.04, 0.79, LINEN)
		_crate(line + Z * (d * 0.34), ARMY, true)
	elif kind == "port_store":
		# Dockside cable reels and a split consignment leave a path between them.
		for i in 2:
			var spool := line + Vector3(3.03 * i, 0, -3.71 + i * 0.64)
			_block(spool, 1.83, 2.34)
			var axle := spool + Y * 1.18
			var turn := Basis(Z, PI * 0.5)
			_art.cylinder(axle, 0.87, 1.53, IRON, turn)
			for s: float in [-1,1]:
				_art.cylinder(axle + X * (s * 0.82), 1.17, 0.16, WOOD if i else OAK, turn)
			_art.cylinder(axle, 0.34, 1.91, SLATE, turn)
		for i in 4:
			_crate(line + Vector3(i % 2 * 1.53, 0.05, 2.1 + floorf(i * 0.5) * 1.32), OAK if i else ARMY)
		_drums(p + Vector3(5.97, 0.05, 5.12))
	elif kind == "river_store":
		_drums(line - Z * 2.4)
		_crate(line + Z * 1.7, OAK)
		_crate(line + Z * 3.1, ARMY, true)
	else:
		for i in 2:
			_crate(line + Z * (d * (0.22 - 0.14 * i)), OAK)
		_drums(line - Z * (d * 0.23))
	for s: float in [-1, 1]:
		_box(p + Vector3(s * 1.28, 0.068, -d * 0.1), 0.13, 0.02, d * 0.49, STONE)


# Keep a clear entrance. Sliding leaves, railway canopies and quay braces
# occupy the solid panels to its sides and disappear with the tall walls.
func _work_front(p: Vector3, w: float, h: float, opening: float, kind: String) -> void:
	var panel := (w - opening) * 0.5
	for s: float in [-1, 1]:
		var at := p + Vector3(s * (opening + panel) * 0.5, 0, 0.33)
		match kind:
			"barn", "sawmill":
				var height := h * 0.74
				var plank := (panel - 0.53) / 6.0
				for i in 6:
					var tint := Color("843f2e") if kind == "sawmill" else BEAM
					_box(at + Vector3((i-2.5)*plank, height*0.5+0.16, 0), plank-0.017, height, 0.16, tint.lightened((i%3)*0.055))
				var lo := at + Y * 0.39 + Z * 0.13
				var hi := lo + Y * (height - 0.49)
				for end: float in [-1,1]:
					var offset := X * (panel - 0.66) * 0.5 * end
					_art.beam(lo + offset, hi - offset, 0.127, OAK)
				_box(hi + Y * 0.26, panel - 0.25, 0.18, 0.29, IRON)
			"port_store":
				_box(at + Y * 3.5, panel - 0.81, 4.97, 0.22, SLATE)
				for i in 5:
					_box(at + Vector3(0, 3.17 + i * 0.54, 0.14), panel - 1.02, 0.42, 0.09, GLASS)
				for end: float in [-1,1]:
					var foot := at + Vector3(end * (panel * 0.5 - 0.57), 0.41, 0.31)
					_box(foot + Y * 2.98, 0.36, 6.05, 0.46, IRON)
					_art.beam(foot + Y * 0.85, at + Vector3(0, 3.26, 0.31), 0.17, RUST)
			"rail_goods":
				for end: float in [-1,1]:
					var post := at + X * (panel * 0.5 - 0.39) * end
					_box(post + Y * h * 0.5, 0.38, h, 0.35, BRICK if not _snow else OAK)
					_art.beam(post + Y * (h * 0.6), post + Vector3(0, h * 0.77, 1.37), 0.13, IRON)
				_box(at + Vector3(0,h*0.81,0.86),panel,0.19,2.09,ICE if _snow else COPPER,Basis(X,0.12))
			"river_store":
				for i in 3:
					_box(at + Vector3(0, 1.49+0.62*i, 0.21 + 0.12*i), panel*0.84, 0.22, 0.14,
							BEAM if i%2 else WOOD, Basis(Z, sin(i*2.44+s)*0.43))


# The apron and three outside walls have physical footprints. The fourth
# edge opens directly into the hall, leaving the original front door unique.
func _wing_floor(p: Vector3, w: float, d: float, side: float, kind: String, wall: Color) -> void:
	_foundation(p, w, d)
	_yard(p + Y * 0.03, w, d, Surface.SLAB)
	var end := p + X * (side * (w * 0.5 - 0.23))
	_solid(end, 0.46, 1.14, d, wall)
	for s: float in [-1, 1]:
		_solid(p + Vector3(-side * 0.23, 0, s * (d * 0.5 - 0.23)), w - 0.46, 1.14, 0.46, wall)
	var bench := end - X * side * 1.19
	var depot := kind in ["depot", "factory", "sawmill"]
	var span := minf(d * 0.58, 6.8)
	_solid(bench, 1.12, 0.97, span, IRON if depot else WOOD)
	vaults.append(blockers.back())
	_box(bench + Y * 0.99, 1.26, 0.14, span + 0.06, STONE if depot else OAK)
	for i in 4:
		var item := bench + Vector3(sin(i * 2.8) * 0.12, 1.19, (i - 1.5) * span * 0.23)
		if kind == "barn" or kind == "river_store":
			_art.rock(item + Y * 0.09, Vector3(0.9, 0.58, 0.77), SAND if i % 2 else LINEN, Basis(Y, i * 1.8))
			_art.cylinder(item + Y * 0.39, 0.12, 0.14, OAK)
		elif kind == "sawmill":
			var thickness := 0.21 + i * 0.075
			var plinth := item - Y * 0.13
			_box(plinth + Y * (thickness * 0.5), 0.76, thickness, 0.77, WOOD)
			_art.cylinder(plinth + Y * (thickness + 0.026), 0.36, 0.055, STONE)
		elif depot:
			_art.cylinder(item, 0.36, 0.27, RUST if i == 2 else SLATE)
			_art.cylinder(item + Y * 0.18, 0.17, 0.18, IRON)
		else:
			_box(item, 0.61, 0.26, 0.52, SAND if i % 2 else ARMY, Basis(Y, 0.23 * i))
	# Painted lips border the passage, never a second exterior threshold.
	for s: float in [-1, 1]:
		_box(p + Vector3(-side * w * 0.28, 0.066, s * (d * 0.5 - 0.69)), w * 0.52, 0.02, 0.18, SAND)


func _wing_upper(p: Vector3, w: float, d: float, side: float, h: float, kind: String, wall: Color) -> void:
	var mill := kind in ["barn", "sawmill"]
	var shop := kind in ["factory", "depot"]
	var eaves := minf(h - 0.37, 4.38 if shop else 3.47)
	var tint := WOOD if mill else wall.darkened(0.18)
	var top := p + Y * eaves
	var mid := (eaves + 1.14) * 0.5
	_box(p + Vector3(side * (w * 0.5 - 0.23), mid, 0), 0.46, eaves - 1.14, d, tint)
	for s: float in [-1, 1]:
		var face := p + Z * s * (d * 0.5 - 0.23)
		_box(face - X * side * 0.23 + Y * mid, w - 0.46, eaves - 1.14, 0.46, tint)
		var strip := face + Vector3(0, mid, s * 0.24)
		_box(strip, w - 0.82, 1.22, 0.11, BEAM if mill else GLASS)
		var n := ceili(w / (1.36 if mill else 0.97))
		for i in n + 1:
			_box(strip + X * ((w - 0.96) * (float(i) / n - 0.5)), 0.12, 1.32, 0.21, OAK if mill else IRON)
		_box(strip - Y * 0.69, w - 0.52, 0.15, 0.44, STONE)
	if shop:
		# Low maintenance bay with a raised glazed monitor and exposed trusses.
		_box(top, w + 0.41, 0.22, d + 0.38, SLATE)
		var light := top + Y * 0.59
		_box(light, w * 0.57, 1.05, d * 0.78, GLASS)
		for i in 6:
			_box(light + Z * (i - 2.5) * d * 0.15, w * 0.59, 1.17, 0.17, IRON)
		var cap := light + Y * 0.62
		_box(cap, w * 0.65, 0.23, d * 0.82, RUST if kind == "factory" else COPPER)
		for i in 6:
			_box(cap + Vector3(0, 0.13, (i - 2.5) * d * 0.15), w * 0.67, 0.09, 0.13, IRON)
		if side < 0:
			# Foundry exhaust rises above the low boiler house, turning into the furnaces.
			for i in 2:
				var elbow := cap + Vector3(-1.21, 2.44, (i - 0.5) * d * 0.39)
				_art.cylinder(elbow - Y * 1.29, 0.59, 2.68, SLATE)
				_art.cylinder(elbow + X * 3.17, 0.56, 6.34, SLATE, Basis(Z, PI * 0.5))
				_art.cylinder(elbow + X * 6.34 - Y * 1.43, 0.56, 3.02, SLATE)
				for j in 4:
					_art.cylinder(elbow + X * (j * 1.78 + 0.51), 0.64, 0.17, RUST, Basis(Z, PI * 0.5))
				_art.cylinder(elbow, 0.74, 1.32, IRON)
				_art.cylinder(elbow + X * 6.34, 0.71, 1.29, IRON)
	elif mill or kind == "rail_goods" and not _snow:
		# Cross gable faces the street instead of following the main ridge.
		var rise := minf(1.94, w * 0.32)
		_art.gable(top + Y * rise * 0.5, Vector3(d, rise, w), tint, Basis(Y, PI * 0.5))
		for s: float in [-1, 1]:
			var slope := Basis(Z, -s * atan2(rise, w * 0.5))
			var center := top + Vector3(s * w * 0.25, rise * 0.5, 0)
			var length := Vector2(w * 0.5, rise).length() + 0.31
			_box(center, length, 0.21, d + 0.61, BEAM if mill else COPPER, slope)
			if _snow:
				_box(center + slope.y * 0.15, length - 0.1, 0.18, d + 0.41, ICE, slope)
		_box(top + Y * (rise + 0.08), 0.24, 0.22, d + 0.64, IRON)
	else:
		# Stepped masonry parapet and a pair of damaged roof vents.
		_box(top, w + 0.34, 0.25, d + 0.32, SLATE)
		if _snow:
			_box(top + Y * 0.17, w, 0.16, d, ICE)
		for s: float in [-1, 1]:
			_box(top + Vector3(0, 0.25, s * (d * 0.5 - 0.12)), w, 0.44, 0.24, tint)
			var vent := top + Vector3(side * w * 0.17, 0.52, d * s * 0.21)
			_art.cylinder(vent, 0.48, 0.91, IRON)
			_art.cone(vent + Y * 0.61, 0.67, 0.42, ICE if _snow else RUST)


# Eaves are local to the same cutaway as the clerestories and rooftop plant.
func _freight_roof(p: Vector3, w: float, d: float, kind: String, wall: Color) -> void:
	var front := p + Z * (d * 0.5)
	match kind:
		"sawmill":
			for side: float in [-1, 1]:
				_pitch(p + Z * (d * 0.25 * side), w, 2.08, d * 0.5, BEAM, wall)
			_box(p + Y * 0.51, w + 0.4, 0.23, 0.76, SLATE)
			# Sawdust duct crosses both ridges and turns into the separator.
			var hood := p + Vector3(w * 0.26, 2.77, -d * 0.25)
			_art.cylinder(hood, 1.09, 2.04, RUST)
			_art.cone(hood + Y * 1.47, 1.23, 0.97, ICE)
			_art.cylinder(hood + Z * (d * 0.25), 0.39, d * 0.5, IRON, Basis(X, PI * 0.5))
			_art.cylinder(hood + Z * (d * 0.5) - Y * 0.62, 0.44, 1.71, RUST)
			for j in 5:
				_box(front + Vector3((j - 2) * 1.31, 0.22, 0.15), 1.16, 0.41, 0.26, OAK)
		"port_store":
			_pitch(p, w, 2.74, d, SLATE, wall)
			var apex := p + Y * 2.74
			_box(apex, w * 0.7, 2.44, 3.12, BEAM)
			for i in 14:
				_box(apex + Vector3((i - 6.5) * w * 0.049, 0.42, 1.57), w * 0.043, 1.09, 0.11, GLASS)
			_box(apex + Y * 1.26, w * 0.73, 0.23, 3.47, IRON)
			_box(apex + Y * 1.42, w * 0.71, 0.16, 3.36, ICE)
			var slope := Basis(X, atan2(2.74, d * 0.5))
			var at := p + Vector3(0, 1.37, d * 0.25) + slope.y * 0.38
			for side: float in [-1, 1]:
				var pane := at + X * (w * 0.22 * side)
				_box(pane, w * 0.29, 0.12, 2.32, GLASS, slope)
				for i in 6:
					_box(pane + X * ((i - 2.5) * w * 0.056) + slope.y * 0.08, 0.12, 0.15, 2.48, IRON, slope)
		"rail_goods":
			_pitch(p, w, 2.28, d, SLATE, wall)
			if _snow:
				for i in 3:
					var vent := p + Vector3(-4.4 + i * 4.4, 2.65, 0)
					_art.cylinder(vent, 0.63, 1.42, RUST)
					_art.cone(vent + Y * 0.95, 0.86, 0.62, IRON)
			else:
				var office := front + Vector3(0, 0.92, -1.4)
				_box(office, 4.83, 2.47, 3.25, wall)
				_pitch(office + Y * 1.21, 4.97, 1.34, 3.4, COPPER, wall)
				_clock(office + Z * 1.7, 0.8)
		"river_store":
			_box(p, w + 0.54, 0.3, d + 0.4, IRON)
			_art.hip(p + Y * 1.32, Vector3(w + 0.6, 2.51, d + 0.46), RUST.darkened(0.21))
			_box(p + Y * 2.58, w * 0.48, 0.18, 0.28, IRON)
			var slope := Basis(X, atan2(2.51, d * 0.5 + 0.23))
			var breach := p + Vector3(-1.9, 1.32, d * 0.25) + slope.y * 0.14
			_art.rock(breach, Vector3(5.2, 0.31, 3.37), BEAM.darkened(0.58), slope)
			for i in 4:
				var rib := breach + slope * Vector3(i - 1.46, 0.21, 0.31 * sin(i * 1.5))
				_box(rib, 0.14, 0.14, 2.76, WOOD, slope * Basis(Y, i * 0.07))
	_box(front + Vector3(0, -0.5, 0.77), minf(w * 0.36, 7.6) + 1.14, 0.19, 1.73,
			ICE if _snow else COPPER, Basis(X, 0.15))


# The damaged tram is on jacks, with its wheelsets in the opposite bay.
# Keep the door axis and the cross passage to the parts counter unobstructed.
func _tram_shop(p: Vector3, d: float) -> void:
	var car := p - X * 6.6
	var enamel := Color("28685f")
	_block(car, 3.24, 11.4)
	for s: float in [-1, 1]:
		_box(car + Vector3(s * 0.94, 0.089, 0), 0.14, 0.08, d - 1.55, STONE)
		for end: float in [-1, 1]:
			var jack := car + Vector3(s * 1.15, 0, end * 4.08)
			_box(jack + Y * 0.36, 0.76, 0.74, 0.83, RUST)
			_box(jack + Y * 0.57, 0.83, 0.11, 0.87, GOLD)
		_box(car + Vector3(0, 1.51, s * 5.58), 3.14, 1.35, 0.26, enamel)
		_box(car + Vector3(0, 2.64, s * 5.58), 2.72, 0.92, 0.13, GLASS)
		for i in 7:
			if s > 0 and i in [2, 3, 4]:
				continue
			var side := car + Vector3(s * 1.48, 1.54, (i - 3) * 1.56)
			_box(side, 0.22, 1.19, 1.56, enamel)
			_box(side + Y * 0.58, 0.25, 0.16, 1.56, SAND)
			_box(side + Z * 0.73 + Y * 1.12, 0.14, 1.02, 0.13, LINEN)
	_box(car + Y * 0.89, 3.19, 0.39, 11.35, IRON)
	for i in 11:
		_box(car + Vector3(0, 1.13, i - 5), 2.85, 0.19, 0.95, WOOD.darkened((i % 3) * 0.09))
	for s: float in [-1, 1]:
		var rack := p + Vector3(6.7, 0, 5.29 * s)
		_solid(rack, 4.83, 0.37, 3.84, SLATE)
		for i in 2:
			var axle := rack + Vector3(0, 1.17, i * 1.94 - 0.97)
			_art.cylinder(axle, 0.19, 4.3, STONE, Basis(Z, PI * 0.5))
			for side: float in [-1, 1]:
				var wheel := axle + X * 1.57 * side
				_art.cylinder(wheel, 0.82, 0.41, IRON, Basis(Z, PI * 0.5))
				_art.cylinder(wheel, 0.45, 0.46, RUST, Basis(Z, PI * 0.5))
				_box(rack + Vector3(side * 2.17, 0.41, i * 1.94 - 0.97), 0.28, 0.11, 1.26, GOLD)
		_box(p + X * s * 2.64 + Y * 0.08, 0.14, 0.02, d - 1.28, SAND)
	_drums(p + Vector3(-10.8, 0, -6.8))
	_crate(p + Vector3(10.6, 0, 6.3), ARMY, true)


# Press shop intake on the street side. The low plinth stays when the
# upper bulk disappears, so the visible return wall matches the collision.
func _intake(p: Vector3) -> void:
	_box(p + Y * 6.62, 6.72, 11.08, 5.64, Color("71352a"))
	_box(p + Y * 12.28, 7.27, 0.36, 6.17, STONE)
	_box(p + Y * 12.54, 6.82, 0.23, 5.86, IRON)
	for s: float in [-1, 1]:
		var post := p + X * 2.94 * s
		_box(post + Vector3(0, 6.69, 2.84), 0.58, 11.22, 0.44, BRICK)
		_box(post + Vector3(0.46 * s, 7.83, 0), 0.19, 6.23, 3.8, GLASS)
		for i in 5:
			_box(post + Vector3(0.46 * s, 5.41 + i * 1.22, 0), 0.27, 0.13, 3.84, STONE)
		var duct := p + Vector3(1.41 * s, 12.82, 0)
		_art.cylinder(duct, 0.92, 2.56, SLATE)
		_art.cylinder(duct + Y * 1.27, 1.02, 0.21, RUST)
		_art.cylinder(duct + Y * 1.41, 0.77, 0.12, IRON)
	_box(p + Vector3(0, 8.79, 2.85), 4.97, 4.66, 0.23, IRON)
	for i in 9:
		_box(p + Vector3(0, 6.81 + 0.49 * i, 3.01), 4.68, 0.13, 0.48, STONE, Basis(X, 0.46))
	_box(p + Vector3(0, 3.22, 2.91), 3.27, 2.82, 0.24, GLASS)
	for i in 4:
		_box(p + Vector3(i - 1.5, 3.22, 3.05), 0.12, 2.9, 0.16, IRON)


# The three bays are linked by the manufacturing process. Leave the
# transfer aisle clear of machines, including the route into each side bay.
func _casting(p: Vector3, side: float, end: float) -> void:
	if side < 0:
		# Firebrick furnace and its iron throat.
		var h := 3.45 if end < 0 else 2.53
		_solid(p, 4.8, h, 3.29, BRICK.darkened(0.32))
		for x: float in [-2.18, 2.18]:
			_box(p + Vector3(x, h * 0.5, 0), 0.27, h + 0.17, 3.47, IRON)
		for i in 2:
			_box(p + Vector3(0, 0.43 + i * (h - 0.76), 0), 4.93, 0.19, 3.39, SLATE)
		_box(p + Vector3(0, 0.89, 1.72), 2.21, 1.34, 0.21, IRON.darkened(0.66))
		_art.cylinder(p + Y * (h + 0.26), 1.23, 0.56, IRON)
		_art.cylinder(p + Y * (h + 0.54), 0.95, 0.1, Color("1e1715"))
		return
	# Suspended ladle in its cradle, with a dark slag crust.
	_solid(p, 4.42, 0.43, 3.29, SLATE)
	for x: float in [-1.95, 1.95]:
		_box(p + Vector3(x, 1.36, 0), 0.38, 2.31, 1.26, RUST)
	_art.cylinder(p + Y * 2.16, 0.25, 4.65, STONE, Basis(Z, PI * 0.5))
	var tilt := Basis(X, 0.39 if end > 0 else -0.05)
	var drum := p + Y * 1.88
	_art.cylinder(drum, 1.43, 2.12, IRON, tilt)
	for y: float in [-0.7, 0.92]:
		_art.cylinder(drum + tilt.y * y, 1.54, 0.29, RUST.darkened(0.25), tilt)
	_art.cylinder(drum + tilt.y * 1.09, 1.29, 0.12, Color("211a18"), tilt)


# Cut blanks waiting for the press, stacked low on transverse sleepers.
func _blanks(p: Vector3) -> void:
	_block(p, 5.94, 2.46)
	for side: float in [-1, 1]:
		_box(p + Vector3(side * 2.05, 0.25, 0), 0.39, 0.4, 2.46, BEAM)
	for i in 7:
		_box(p + Vector3(0.18 * sin(i * 1.7), 0.51 + 0.145 * i, 0), 5.52, 0.14, 2.18,
				SLATE.lerp(RUST, 0.09 * (i % 4)), Basis(Y, 0.037 * cos(i * 2.7)))


func _stamp(p: Vector3) -> void:
	_solid(p, 5.73, 0.87, 3.4, IRON)
	for x: float in [-2.24, 2.24]:
		_box(p + Vector3(x, 2.34, 0), 0.69, 3.74, 2.03, COPPER.darkened(0.31))
		_art.cylinder(p + Vector3(x, 2.39, 1.17), 0.16, 3.49, STONE)
	_box(p + Y * 4.27, 5.53, 0.92, 2.51, COPPER)
	_box(p + Y * 1.09, 3.32, 0.49, 2.69, STONE)
	_art.cylinder(p + Y * 3.51, 0.78, 1.93, SLATE)
	_box(p + Y * 2.53, 3.23, 0.54, 2.21, RUST)
	for i in 5:
		_box(p + Vector3(i * 0.58 - 1.18, 2.53, 1.11), 0.2, 0.56, 0.07, GOLD, Basis(Z, -0.53))


func _workfloor(p: Vector3, w: float, d: float, bay: int, wing_side: float) -> void:
	var marker := p + Z * (d * 0.32)
	_box(marker + Y * 0.065, 0.42, 0.017, 2.23, LINEN)
	for s: float in [-1,1]:
		_box(marker + Vector3(s*0.44,0.07,0.73),0.38,0.021,1.34,LINEN,Basis(Y,-s*0.77))
	# Paint stops at the back wall. A bank of services replaces the exit arrow.
	for i in 3:
		var rack := p+Vector3((i-1)*1.43,0.52,0.4-d*0.5)
		_box(rack,1.31,1.04,0.34,SLATE)
		_box(rack+Z*0.19,1.22,0.92,0.08,COPPER if i==bay else IRON)
		_box(rack+Vector3(0,0.23,0.24),0.38,0.14,0.05,LINEN)
	for side: float in [-1, 1]:
		var row := p + X * (side * w * 0.29)
		_box(row + Y * 0.061, 9.54, 0.02, d * 0.78, SLATE.darkened(0.15))
		for i in 6:
			var seam := row + Vector3(0, 0.073, (i - 2.5) * d * 0.11)
			_box(seam, 9.52, 0.008, 0.046, IRON)
			for s: float in [-1, 1]:
				_box(seam + X * (s * 3.91), 1.34, 0.012, 0.25, SLATE)
		var scrap := row + Vector3(side * 3.61, 0.136, -side * 2.1)
		for i in 7:
			var bit := scrap + Vector3(0.67 * sin(i * 2.63), 0.01 * i, i * 0.61 - 1.83)
			_box(bit, 0.71, 0.081, 0.27, BEAM if i % 2 else IRON, Basis(Y, i * 1.66))
		for i in 3:
			var wheel := scrap + Vector3(-side * 0.61, 0.04, i * 1.01)
			_art.cylinder(wheel, 0.46, 0.21, IRON)
			_art.cylinder(wheel + Y * 0.11, 0.29, 0.04, RUST)
		var ends := p + X * (w * 0.5 - 0.51) * side
		for i in (0 if side == wing_side else 5):
			_box(ends + Vector3(0, 0.68, (i - 2) * (d - 1.19) * 0.25), 0.39, 1.33, 0.41, IRON)
		if bay == 2 or (bay == 1 and side > 0):
			_box(row + Y * 0.081, 8.91, 0.012, 0.09, SAND)
			for axis: float in [-1, 1]:
				_box(row + X * axis * 1.72 + Y * 0.084, 0.19, 0.024, d * 0.68, IRON)
				_box(row + X * axis * 1.72 + Y * 0.099, 0.09, 0.011, d * 0.68, STONE)
			for i in 8:
				_box(row + Vector3((i - 3.5) * 1.17, 0.084, d * 0.365), 0.64, 0.02, 0.86, GOLD, Basis(Y, 0.39))
		for end: float in [-1, 1]:
			var machine := row + Z * (end * d * 0.21)
			for i in 5:
				var spot := machine + Vector3(1.9 * sin(i * 3.73 + side * bay), 0.084, end * (1.74 + 0.68 * cos(i * 2.1)))
				_art.rock(spot, Vector3(1.72, 0.02, 1.42) / (i * 0.53 + 1.0), IRON.darkened(0.11))
			if bay == 0:
				_casting(machine + Vector3(side * end * 1.07, 0.07, side * 0.37), side, end)
			elif bay == 1 and side < 0:
				if end < 0:
					_stamp(machine - X * 1.31)
				else:
					_blanks(machine + X * 1.83 + Z * 1.23)
			elif bay == 2 and (side > 0 or end < 0):
				_tractor(machine + Vector3(0, 0.064, -0.95 if side < 0 else 0.63), side < 0, ARMY if end > 0 else RUST)
			else:
				_solid(machine, 5.4, 1.07, 2.61, COPPER)
				for x in [-1.86, 1.86]:
					_box(machine + Vector3(x, 1.74, 0), 0.8, 1.8, 1.21, IRON)
				_art.cylinder(machine + Y * 1.9, 0.71, 3.54, STONE, Basis(Z, PI * 0.5))
				for i in 3:
					_art.cylinder(machine + Vector3((i - 1) * 1.04, 1.9, 0), 0.76, 0.19, IRON, Basis(Z, PI * 0.5))
				_box(machine + Vector3(-1.84, 2.77, 0), 0.89, 0.29, 1.26, RUST)
				_box(machine + Vector3(1.82, 1.33, 1.09), 1.02, 0.68, 0.51, SLATE)
				for i in 3:
					_art.cylinder(machine + Vector3(1.53 + i * 0.28, 1.67, 1.11), 0.097, 0.14, [RED, LINEN, GOLD][i])
		_drums(p + Vector3(side * 5.68, 0.05, -d * 0.34))
		for i in (0 if side == wing_side else 3):
			_crate(p + Vector3(side * (w * 0.5 - 1.62), 0.05, -1.51 + i * 1.47),
					ARMY if i == 1 else OAK, side < 0 and i == 2)
		_box(p + Vector3(side * (w * 0.5 - 0.71), 1.6, -d * 0.5 + 0.8), 0.39, 3.1, 0.39, GOLD)


func _tractor(p: Vector3, stripped := false, paint := RUST) -> void:
	_block(p, 5.8, 3.25)
	_box(p + Y * 1.25, 5.51, 1.18, 2.58, paint)
	if stripped:
		_box(p+Vector3(-1.24,1.84,0),2.18,0.14,2.31,BEAM)
		for s: float in [-1,1]:
			for end: float in [-1,1]:
				var stub := p+Vector3(-1.24+0.96*s,1.8,1.12*end)
				_art.beam(stub,stub+Vector3(-0.28,0.89+0.32*s,0),0.105,IRON)
		_box(p+Vector3(-1.57,2.18,0.48),0.73,0.51,0.94,IRON)
		_box(p+Vector3(-1.84,2.14,-0.71),1.35,0.16,0.75,SLATE,Basis(Z,0.36))
	else:
		_box(p + Vector3(-1.24, 2.28, 0), 2.22, 1.12, 2.49, GLASS)
		_box(p + Vector3(-1.24, 2.88, 0), 2.37, 0.2, 2.74, paint)
		_box(p + Vector3(-1.24, 3.02, 0), 1.27, 0.1, 1.36, paint.darkened(0.24))
	_box(p + Vector3(1.22, 1.88, 0), 2.75, 0.11, 1.66, paint.lightened(0.11))
	for i in 6:
		_box(p + Vector3(1.48 + i * 0.16, 1.96, 0), 0.082, 0.067, 1.24, IRON)
	_art.cylinder(p + Vector3(1, 2.57, -0.78), 0.15, 1.77, IRON)
	_art.cylinder(p + Vector3(1, 3.36, -0.78), 0.19, 0.3, SLATE)
	for i in 4:
		_box(p + Vector3(2.77, 1.11 + i * 0.18, 0), 0.16, 0.09, 1.79, IRON)
	for side: float in [-1, 1]:
		var track := p + Z * (1.35 * side)
		_box(track + Y * 0.62, 5.16, 1.1, 0.61, IRON)
		_box(track + Y * 1.34, 5.4, 0.17, 0.76, paint.darkened(0.24))
		_box(track + Vector3(-1.23, 2.27, -0.11 * side), 0.13, 1.22, 0.14, paint)
		_box(track + Vector3(2.59, 1.59, -0.3 * side), 0.47, 0.26, 0.38, LINEN)
		for i in 5:
			var wheel := track + Vector3((i - 2) * 1.03, 0.6, side * 0.3)
			_art.cylinder(wheel, 0.43, 0.13, STONE, Basis(X, PI * 0.5))
			_art.cylinder(wheel + Z * (0.07 * side), 0.2, 0.18, IRON, Basis(X, PI * 0.5))


# Net pinned at the corners, tensioned across the ridge and torn along
# the leeward edge. Supports stand inside the existing shelter footprint.
func _net(center: Vector3, span: Vector2, salt: int) -> void:
	var patch := Color("596041") if not _ash else Color("54463d")
	if _snow:
		patch = Color("909c9a")
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var nx := ceili(span.x/0.76)
	var nz := ceili(span.y/0.66)
	var step := Vector2(span.x/nx,span.y/nz)
	for i in nx:
		var x := (i+0.5)*step.x-span.x*0.5
		var lost := rng.randi_range(0,2) if (i+salt)%5<2 else 0
		for j in nz-lost:
			if rng.randf()<0.12:
				continue
			var z := (j+0.5)*step.y-span.y*0.5
			var h := 0.58*cos(PI*z/span.y)-0.48*cos(PI*x/span.x)
			var turn := Basis(X,0.29*sin(PI*z/span.y))*Basis(Z,0.17*sin(PI*x/span.x))
			var tint := patch.lerp(BEAM if not _snow else SLATE,rng.randf_range(0.0,0.52))
			var at := center+Vector3(x,h+rng.randf_range(-0.05,0.05),z)
			_art.rock(at,Vector3(step.x*1.76,0.16,step.y*1.83),tint,turn)
			if j == nz-1-lost and rng.randf()<0.65:
				_art.beam(at,at+Vector3(rng.randf_range(-0.25,0.25),-rng.randf_range(0.23,1.1),0.27),0.15,tint)
	for side: float in [-1,1]:
		for z: float in [-0.5,0.5]:
			var end := center+Vector3(side*span.x*0.5,0.08,z*span.y)
			_art.beam(end,end-Y*2.41,0.095,WOOD)
			_art.beam(end,end-X*side*span.x*0.5-Y*0.54,0.048,SAND)


func _clock(p: Vector3, size := 1.0) -> void:
	_art.cylinder(p, 1.34 * size, 0.24, IRON, Basis(X, PI * 0.5))
	_art.cylinder(p + Z * 0.12, 1.16 * size, 0.12, LINEN, Basis(X, PI * 0.5))
	var pivot := p + Z * 0.22
	_art.beam(pivot, pivot + Vector3(-0.63, 0.39, 0) * size, 0.14, IRON)
	_art.beam(pivot, pivot + Vector3(0.39, 0.96, 0) * size, 0.11, IRON)
