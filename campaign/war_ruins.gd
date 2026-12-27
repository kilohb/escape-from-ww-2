extends RefCounted

## A roofless plot. Wall lengths are also the physical cover and map symbols.
## Nothing can stand beneath the surviving floor, which rests on a rubble bank.
const Terrain := preload("res://campaign/terrain.gd")
const Batch := preload("res://campaign/landmark_batch.gd")
const CHAR := Color("372e28")
const CHALK := Color("bcaa91")
const SNOW := Color("ccd8df")
const THICK := 0.46

var _batch: Batch
var _ground: Terrain
var _rng := RandomNumberGenerator.new()
var _walls: Array[Rect2]
var _vaults: Array[Rect2]
var _snow: bool
var _ash: bool
var _brick: Color
var _face: Color


func build(batch: Batch, ground: Terrain, lot: Rect2, weather: String, raised: bool, vaults: Array[Rect2]) -> Dictionary:
	_ground = ground
	_batch = batch
	_walls = []
	_vaults = vaults
	_rng.seed = hash(lot.position)
	_snow = weather == "snow"
	_ash = weather == "ash"
	_brick = Color("934e36").lerp(CHAR,_rng.randf_range(0.16,0.63))
	if _snow:
		_brick = Color("686056").lerp(CHAR,_rng.randf_range(0.08,0.57))
	_face = _brick.lerp(CHALK,_rng.randf_range(0.14,0.39 if _ash else 0.68))
	var nw := lot.position
	var se := lot.end
	var ne := Vector2(se.x,nw.y)
	var sw := Vector2(nw.x,se.y)
	var entry := sw.lerp(se,_rng.randf_range(0.29,0.71))
	var breach := nw.lerp(ne,_rng.randf_range(0.26,0.74))
	var deck := {}
	var west := _rng.randf() < 0.5
	if raised:
		# Put the stair opening opposite the surviving corner. The other half
		# remains a through route even when somebody is climbing.
		var width := clampf(lot.size.x*_rng.randf_range(0.4,0.56),3.9,7.3)
		var depth := clampf(lot.size.y*_rng.randf_range(0.38,0.58),2.7,5.4)
		var pos := nw if west else ne-Vector2.RIGHT*width
		deck = _terrace(Rect2(pos,Vector2(width,depth)),west)
		entry.x = deck.foot.x
		breach.x = (pos.x+width+se.x)*0.5 if west else (nw.x+pos.x)*0.5
		if west:
			nw.x += width
		else:
			ne.x -= width
	# Keep one unobstructed way through to the street, even on a narrow half-lot.
	var half_gate := minf(_rng.randf_range(1.78,2.42),minf(entry.x-sw.x,se.x-entry.x))
	entry.x = clampf(entry.x,sw.x+half_gate,se.x-half_gate)
	var inset := Vector2.UP*THICK
	_wall(sw+inset,entry+inset-Vector2.RIGHT*half_gate,true)
	_wall(se+inset,entry+inset+Vector2.RIGHT*half_gate,_rng.randf() < 0.56)
	_wall(nw,breach-Vector2.RIGHT*1.38,false)
	_wall(ne,breach+Vector2.RIGHT*1.38,_rng.randf() < 0.35)
	# A return wall protects one flank. The opposite side is torn open.
	for left: bool in [true,false]:
		if raised and west == left:
			continue
		var x := lot.position.x if left else se.x-THICK
		var corner := Vector2(x,lot.position.y+THICK)
		var end := Vector2(x,se.y-THICK)
		var split := corner.lerp(end,_rng.randf_range(0.34,0.69))
		var gap := 1.48 if west == left or raised or _rng.randf() < 0.4 else 0.0
		if split.y-gap > corner.y:
			_wall(corner,split-Vector2.DOWN*gap,false)
		if split.y+gap < end.y:
			_wall(end,split+Vector2.DOWN*gap,true)
	if not raised and lot.size.x > 12 and lot.size.y > 6.2:
		var divider := nw.lerp(ne,0.29 if breach.x > lot.get_center().x else 0.71)
		divider.y += THICK
		_wall(divider,divider+Vector2.DOWN*lot.size.y*0.39,true)
	var pin := entry+Vector2.UP*1.2
	return {"rect":lot,"style":"ruin","walls":_walls,"deck":deck,"entry":deck.get("foot",pin)}


func _wall(a: Vector2, b: Vector2, low: bool) -> void:
	var span := a.distance_to(b)
	if span < 0.85:
		return
	var size := (b-a).abs()
	var across := size.x > 0
	var normal := Vector2.DOWN if across else Vector2.RIGHT
	var count := maxi(1,roundi(span/_rng.randf_range(0.92,1.62)))
	# At a breach the last course can be vaulted even when the return is
	# several metres high. Classify each continuous span, not the entire wall.
	var sill := count if low else (maxi(1,roundi(count*0.31)) if span > 2.2 else 0)
	var standing := count-sill
	var cut := a.lerp(b,float(standing)/count)
	if standing > 0:
		_walls.append(Rect2(a.min(cut),(a-cut).abs()+normal*THICK))
	if sill > 0:
		var cover := Rect2(cut.min(b),(cut-b).abs()+normal*THICK)
		_walls.append(cover)
		_vaults.append(cover)
	var width := span/count
	var height := _rng.randf_range(2.65,4.26)
	var base := _rng.randf_range(0.64,0.92)
	var rot := Basis.IDENTITY if across else Basis(Vector3.UP,PI*0.5)
	for i in count:
		var t := (i+0.5)/count
		var at := a.lerp(b,t)+normal*THICK*0.5
		var y := _ground.height_at(at)
		var short := i >= standing
		var h := base+_rng.randf_range(-0.15,0.11) if short else lerpf(height,2.16,t*t)+_rng.randf_range(-0.09,0.34)
		var p := Terrain.world(at,y)
		var material := _face.lerp(_brick,_rng.randf_range(0.0,0.28))
		if h >= 2.36 and width > 1.16 and _rng.randf() < 0.58:
			# A punched-out window retains a chipped sill, jambs and a charred header.
			_batch.box(p+Vector3.UP*0.22,Vector3(width,1.4,THICK),material,rot)
			for s: float in [-1.0,1.0]:
				_batch.box(p+rot.x*(width-0.22)*s*0.5+Vector3.UP*1.52,Vector3(0.22,1.2,THICK+0.012),_brick,rot)
			_batch.box(p+Vector3.UP*(h+2.12)*0.5,Vector3(width,h-2.12,THICK),material,rot)
			_batch.box(p+Vector3.UP*2.09,Vector3(width,0.16,THICK+0.07),CHAR,rot)
		else:
			_batch.box(p+Vector3.UP*(h-0.48)*0.5,Vector3(width,h+0.48,THICK),material,rot)
		# Tear the crest back in the direction of the shell opening. Splinters
		# at the lip lean into the missing bay rather than a flat skyline.
		var cap := p+Vector3.UP*h
		var stub := _rng.randf_range(0.12,0.22 if short else 0.47)
		var fracture := rot*Basis(Vector3.BACK,_rng.randf_range(-0.17,0.17))
		var piece := width*_rng.randf_range(0.32,0.95)
		_batch.box(cap+Vector3.UP*(stub*0.31),Vector3(piece,stub,THICK*0.93),_brick,fracture)
		if not short:
			var side := Terrain.world(b.direction_to(a),0)
			var shell := cap+side*width*0.31
			_batch.rock(shell,Vector3(width*0.64,stub*2.32,THICK*1.04),_face,fracture)
			if _rng.randf() < 0.55:
				var joist := p+Vector3.UP*minf(2.32,h-0.26)
				var snap := joist+rot.z*_rng.randf_range(-1.18,1.19)+side*0.36
				snap.y -= _rng.randf_range(0.15,0.69)
				_batch.beam(joist,snap,0.14,CHAR)
		if _snow:
			_batch.box(cap+Vector3.UP*(stub*0.81),Vector3(piece+0.08,0.085,THICK+0.06),SNOW,fracture)
		if not short and i == 0:
			# Remains of local construction survive the blast in the corners.
			if _ash:
				for bar in 3:
					var root := cap+rot.x*(bar-1)*0.19
					var bend := root+Vector3.UP*_rng.randf_range(0.38,0.98)
					_batch.beam(root,bend,0.055,CHAR)
					_batch.beam(bend,bend+rot.z*_rng.randf_range(-0.34,0.36)+Vector3.UP*0.19,0.055,CHAR)
			elif _snow:
				_batch.beam(p,cap+rot.x*0.22+Vector3.UP*0.63,0.26,CHAR)
			elif width > 1.18:
				_batch.box(cap+Vector3.UP*0.32,Vector3(0.57,0.74,THICK),_brick)
				_batch.box(cap+Vector3.UP*0.67,Vector3(0.64,0.18,THICK+0.11),CHAR)
		if i == count-1 or _rng.randf() < 0.38:
			_spill(at,rot.z)


func _spill(at: Vector2, normal: Vector3) -> void:
	# Small fragments fall clear of the sill. Keep the walkable breaches low.
	for i in _rng.randi_range(4,8):
		var offset := normal*_rng.randf_range(0.27,1.1)
		var q := at+Vector2(offset.x,offset.z).rotated(_rng.randf_range(-0.72,0.72))*(1 if i%2 else -1)
		var pos := Terrain.world(q,_ground.height_at(q)+0.035)
		var yaw := Basis(Vector3.UP,_rng.randf_range(-PI,PI))
		var length := _rng.randf_range(0.18,0.67)
		if i == 0:
			_batch.box(pos,Vector3(1.48,0.13,0.15),CHAR,yaw)
		else:
			_batch.rock(pos,Vector3(length,0.27,length*0.79),_brick.lerp(_face,_rng.randf()),yaw)


func _terrace(area: Rect2, west: bool) -> Dictionary:
	_walls.append(area)
	var c := area.get_center()
	var edge := Vector2(c.x,area.end.y)
	var foot := edge+Vector2.DOWN*1.12
	var base := _ground.height_at(foot)
	var level := base+1.6
	var w := area.size.x
	var d := area.size.y
	var sign_x := -1.0 if west else 1.0
	var top := Terrain.world(c,level)
	_batch.box(top-Vector3.UP*1.39,Vector3(w-0.25,2.42,d-0.26),_brick)
	var joists := ceili(w/0.91)
	for i in joists:
		var x := w*((i+0.5)/joists-0.5)
		var plank := _face.lerp(CHAR,_rng.randf_range(0.1,0.41))
		_batch.box(top+Vector3(x,-0.13,0),Vector3(w/joists-0.022,0.26,d),plank)
		var lip := top+Vector3(x,-0.51,d*0.5)
		_batch.rock(lip-Vector3.UP*0.38,Vector3(w/joists*1.33,1.35,0.6),_brick)
		_batch.box(lip+Vector3.UP*0.21,Vector3(0.16,0.21,0.34),CHAR)
		if i != floori(joists*0.5):
			var cap := _rng.randf_range(0.4,1.16)
			_batch.box(top+Vector3(x,cap/2,-d*0.5+0.17),Vector3(w/joists,cap,0.34),_face)
			if _snow:
				_batch.box(top+Vector3(x,cap,-d*0.5+0.17),Vector3(w/joists,0.11,0.41),SNOW)
	_batch.box(top+Vector3(sign_x*(w/2-0.17),0.36,-d*0.17),Vector3(0.34,0.72,d*0.66),_brick)
	# The handhold is the splintered edge of the surviving floor itself.
	for i in 3:
		var lip := top+Vector3((i-1)*0.49,-0.13,d*0.5+0.04)
		_batch.rock(lip,Vector3(0.68,0.23,0.24),_face.lerp(CHALK,0.39),Basis(Vector3.UP,i*0.3))
	return {"rect":area.grow(-0.29),"height":1.6,"base_y":base,
			"foot":foot,"top":edge-Vector2.DOWN*1.18,"type":"ruin","wall_x":sign_x}
