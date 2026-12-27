extends CharacterBody3D

const Terrain := preload("res://campaign/terrain.gd")
const Builder := preload("res://campaign/map_builder.gd")
const Unit := preload("res://field_unit.gd")
const SPEED := Unit.RUN_SPEED
const SWIM_DEPTH := 1.05
const SWIM_SPEED := 2.0

var avatar := preload("res://campaign/scout_motion.gd").new()
var _slung := MeshInstance3D.new()
var mounted: Dictionary = {}
var platform: Dictionary
# Only the roof directly under a second ladder can be a return surface.
var lower: Dictionary
var _descending := false
var climbing: Dictionary
var wet := false
var swimming := false
var falling := false
var ladder_axis := 0.0
var _latched := false
var recovery := 0.0
var _direction := Vector2.ZERO
var _progress := 0.0
var _duration := 0.0
var _apex := 0.0
var _start: Vector3
var _end: Vector3
var _lip: Vector3


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	motion_mode = MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	collision_layer = 0
	collision_mask = 1
	var hull := CylinderShape3D.new()
	hull.radius = Builder.RADIUS
	hull.height = 1.78
	var shape := CollisionShape3D.new()
	shape.shape = hull
	add_child(shape)
	shape.position.y = hull.height / 2
	add_child(avatar)
	avatar.set_gear("ally", 1, 0)
	# Use the existing weapon mesh once on the pack when both hands are busy.
	_slung.mesh = (avatar._rifle as MeshInstance3D).mesh
	_slung.basis = Basis(Vector3.BACK,-0.69)*Basis(Vector3.RIGHT,PI*0.5)
	_slung.position = Vector3(-0.16,0.11,0.515)
	_slung.visible = false
	avatar._body.add_child(_slung)
	var silhouette := ShaderMaterial.new()
	silhouette.shader = preload("res://campaign/scout_silhouette.gdshader")
	for part in avatar.find_children("*","MeshInstance3D",true,false):
		part.material_overlay = silhouette


func feet() -> Vector2:
	return Vector2(position.x,position.z)


func land(map: Builder, focus: Vector2) -> void:
	leave_mount()
	lower = {}
	_descending = false
	platform = {}
	climbing = {}
	falling = false
	ladder_axis = 0.0
	recovery = 0.0
	_direction = Vector2.ZERO
	avatar.condition = "ready"
	avatar.action = ""
	_slung.visible = false
	avatar.vault_phase = 0
	avatar.climbing = false
	velocity = Vector3.ZERO
	_ground_step(map,map.landing(focus))
	visible = true
	_pose(0.3,false)
	reset_physics_interpolation()


func _ground_step(map: Builder, p: Vector2) -> void:
	var depth := map.swim_depth(p)
	swimming = depth >= SWIM_DEPTH
	wet = not swimming and map.wading(p)
	position = Terrain.world(p,map.ground.height_at(p)+maxf(0,depth-SWIM_DEPTH))


func nearby_mount(map: Builder) -> Dictionary:
	if mounted or platform or climbing or falling or swimming or recovery > 0:
		return {}
	var p := feet()
	var nearest := 1.8 * 1.8
	var match_seat := {}
	for item in map.emplacements:
		if item.kind not in ["mg_nest","mortar_pit"]:
			continue
		var seat := Vector2(item.seat_pos.x,item.seat_pos.z)
		var d := p.distance_squared_to(seat)
		if d <= nearest and map.clear_span(p,seat,Rect2()):
			nearest = d
			match_seat = item
	return match_seat


func use_mount(map: Builder) -> bool:
	if mounted:
		leave_mount()
		return true
	mounted = nearby_mount(map)
	if not mounted:
		return false
	velocity = Vector3.ZERO
	_ground_step(map,Vector2(mounted.seat_pos.x,mounted.seat_pos.z))
	avatar.action = ""
	avatar.vault_phase = 0
	_pose(0.3,false)
	reset_physics_interpolation()
	return true


func leave_mount() -> void:
	if mounted:
		mounted = {}
		_pose(0.0,false)


func entrance(map: Builder) -> Dictionary:
	if mounted or climbing or recovery > 0 or swimming:
		return {}
	var p := feet()
	if platform:
		if platform.has("upper"):
			var offset: Vector2 = p-platform.upper.grip
			var face: Vector2 = platform.upper.face
			if absf(offset.dot(face.orthogonal())) <= 1.06 and offset.dot(face) >= 0 and offset.dot(face) <= 1.78:
				return platform.upper
		if platform.type == "ladder" and p.distance_to(platform.top) < 1.3:
			return platform
		if platform.has("approach"):
			var distance: float = (p.x-platform.approach.x)*platform.inward
			# Trusses protect the sides except at the broken end.
			if distance < 54:
				return {}
		return _edge(map,platform,p,true)
	# Adjacent platforms (especially parallel railcars) can both be within
	# reach. Give the player the one they are trying to move towards.
	var choice := map.crossing(p,_direction)
	var best := _cost(p,choice.grip) if choice else INF
	for deck in map.landmarks.platforms:
		if not deck.rect.grow(2.1).has_point(p):
			continue
		var option: Dictionary = deck
		var lip: Vector2 = deck.get("grip",deck.foot+Vector2.UP*1.12)
		if deck.type == "ladder":
			var wall: Rect2 = deck.get("ladder_wall",deck.get("rim",deck.rect.grow(0.29)))
			var face: Vector2 = deck.get("face",Vector2.DOWN)
			var offset := p-lip
			if offset.length() > 1.78 or offset.dot(face)<0 or absf(offset.dot(face.orthogonal()))>1.18 or not map.clear_span(p,lip,wall):
				continue
		else:
			option = _edge(map,deck,p,false)
			if not option:
				continue
			lip = option.grip
		var score := _cost(p,lip)
		if score < best:
			best = score
			choice = option
	return choice


func _cost(p: Vector2, grip: Vector2) -> float:
	return p.distance_to(grip)-_direction.dot(p.direction_to(grip))*0.76


# Project onto each edge, keeping both feet on the usable part of the roof.
# A corner can have two valid edges. Prefer the direction of travel, then
# the closest edge, and skip landings blocked by a wall or deep water.
func _edge(map: Builder, deck: Dictionary, p: Vector2, down: bool) -> Dictionary:
	var rim: Rect2 = deck.get("rim",deck.rect.grow(0.29))
	var floor_area: Rect2 = deck.rect.grow(-Builder.RADIUS)
	var along := p.clamp(floor_area.position,floor_area.end)
	var result := {}
	var best := INF
	for normal: Vector2 in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		var edge := rim.get_center()+normal*rim.size*0.5
		var distance := (p-edge).dot(normal) * (-1.0 if down else 1.0)
		var side := normal.orthogonal()
		if distance < 0.0 or distance > 1.55 or absf((p-along).dot(side)) > 1.0:
			continue
		var lip := edge+side*(along-edge).dot(side)
		if down and deck.has("no_drop") and deck.no_drop.has_point(lip):
			continue
		var score := _cost(p,lip)
		if score >= best:
			continue
		var foot := lip+normal*1.12 if down else p
		var street := false
		if down and lower:
			# Prefer the first roof. Only a narrow shelf can be cleared
			# completely, and the street below must have a clear landing.
			if not map.deck_clear(lower,foot):
				foot = lip+normal*0.64
				if not map.deck_clear(lower,foot):
					var base: Rect2 = lower.rim
					var shelf := (base.get_center()+normal*base.size*0.5-lip).dot(normal)
					if shelf > 1.0:
						continue
					foot = lip+normal*(shelf+0.84)
					if not map.walkable(foot,0.04) or not map.clear_span(foot,p,base):
						continue
					street = true
		else:
			if down and not map.walkable(foot,0.04):
				# In a narrow alley a shorter landing may still clear the parapet.
				foot = lip+normal*0.63
				if not map.walkable(foot,0.04):
					continue
			if not map.clear_span(foot,p if down else lip,rim):
				continue
		var top := (lip-normal*1.18).clamp(floor_area.position,floor_area.end)
		if not down and not map.deck_clear(deck,top):
			continue
		result = {"type":"drop" if down else deck.type,"deck":deck,"foot":foot,"top":top,
				"grip":lip,"base_y":deck.base_y,"height":deck.height,"street":street}
		best = score
	return result


func climb(map: Builder) -> void:
	var target := entrance(map)
	if not target:
		return
	climbing = target
	_descending = not platform.is_empty() and (target.type == "drop" or target == platform)
	_latched = false
	ladder_axis = 0.0
	_progress = 0.0
	_start = position
	velocity = Vector3.ZERO
	var feet_at: Vector2 = target.foot
	var top_at: Vector2 = target.top
	var grip: Vector2 = target.get("grip",feet_at+Vector2.UP*1.12)
	_lip = Terrain.world(grip,target.base_y+target.height)
	_end = Terrain.world(top_at,_lip.y)
	if _descending:
		var landing: float = lower.base_y+lower.height if lower and not target.get("street",false) else map.ground.height_at(feet_at)+maxf(0,map.swim_depth(feet_at)-SWIM_DEPTH)
		_end = Terrain.world(feet_at,landing)
	elif target.type in ["vault","trench"]:
		_end.y = map.ground.height_at(top_at)
	var facing := feet_at-top_at
	avatar.action = target.type
	avatar.climbing = target.type == "ladder"
	if target.type in ["tram","wagon"] or (target.type == "drop" and platform.type in ["tram","wagon"]):
		# Square up to the edge even when approaching a corner diagonally.
		facing = grip-top_at
		avatar.rail_height = target.height
		if platform:
			avatar.action = "dismount"
	elif target.type == "drop":
		facing = -facing
	avatar.rotation.y = atan2(facing.x,facing.y)
	match avatar.action:
		"tram","wagon":
			_duration = 2.1
		"dismount":
			_duration = 1.6
		"ladder":
			_duration = 0.82+absf(_end.y-_start.y)/1.9
		"drop":
			_apex = 1.25 if platform.type in ["ladder","ruin"] else 0.28
			_duration = 0.38+sqrt(2.0*maxf(0.01,_apex+_start.y-_end.y)/9.81)
		"vault":
			_duration = 0.72
		"trench":
			_duration = 1.1 if target.outward else 0.7
		_:
			_duration = 1.06


func _advance(map: Builder, delta: float) -> void:
	if avatar.climbing:
		# Space only mounts the ladder. Once both feet are on the rungs
		# the keys move along the same path in either direction.
		if not _latched:
			var mount := (0.47 if _descending else 0.35)/_duration
			_progress = minf(_progress+delta/_duration,mount)
			_latched = _progress >= mount
		else:
			_progress += ladder_axis*(-1.0 if _descending else 1.0)*delta/_duration
			if _progress <= 0:
				position = _start
				_release(map)
				return
			_progress = minf(_progress,1)
	else:
		_progress = minf(_progress+delta/_duration,1.0)
	var t := _progress
	avatar.vault_phase = t
	avatar.vault_grip = _lip
	match avatar.action:
		"tram","wagon","dismount":
			position = avatar.car_motion(_start,_end)
		"fall":
			position = _start.lerp(_end,t*(1.4-0.4*t))
			position.y = lerpf(_start.y,_end.y,t*t)
		"transfer":
			position = _start.lerp(_end,t)
			position.y += 4.905*_duration*_duration*t*(1.0-t)
		"drop":
			var over := smoothstep(0.0,0.38,t*_duration)
			var fall := maxf(0.0,t*_duration-0.38)
			position = _start.lerp(_lip,over).lerp(_end,fall/(_duration-0.38))
			position.y = _start.y + _apex*over - 4.905*fall*fall
		"vault","trench":
			# A fence needs clearance for the boots above the grab point.
			if climbing.type == "vault":
				avatar.vault_grip.y -= 0.16
			var rise := smoothstep(0,0.39,t)*(1.0-smoothstep(0.63,1,t))
			position = _start.lerp(_end,smoothstep(0.10,0.90,t))
			position.y = lerpf(position.y,_lip.y,rise)
		"ladder":
			var low := _end if _descending else _start
			var high := _start if _descending else _end
			var elapsed := (1.0-t if _descending else t)*_duration
			var mount := smoothstep(0,0.35,elapsed)
			var dismount := smoothstep(_duration-0.47,_duration,elapsed)
			var rail := _lip+avatar.basis.z*0.25
			var rung := rail+avatar.basis.z*0.43
			rung.y = lerpf(low.y,high.y,clampf((elapsed-0.35)/(_duration-0.82),0,1))
			position = low.lerp(rung,mount).lerp(high,dismount)
			avatar.spacing = climbing.height/ceilf(climbing.height/0.39)
			rail.y = climbing.base_y+0.6*avatar.spacing
			avatar.rail_height = _lip.y-rail.y
			avatar.vault_grip = rail
			avatar.braced = mount*(1.0-dismount)
		_:
			# Hop to arm's reach, hold both hands at the lip while pulling
			# the chest up, then bring the knees and feet over together.
			var plant := _lip+avatar.basis.z*0.46
			var rise := maxf(0.0,_lip.y-_start.y-1.63)
			position = _start.lerp(plant,smoothstep(0,0.22,t)).lerp(_end,smoothstep(0.54,0.97,t))
			var launch := rise*smoothstep(0.05,0.22,t)
			position.y = lerpf(_start.y+launch,_lip.y,smoothstep(0.25,0.76,t))+0.09*sin(PI*smoothstep(0.2,1.0,t))
	if t < 1.0:
		return
	position = _end
	if avatar.action == "drop" and _start.y-_end.y > 2.5 and map.swim_depth(feet()) < SWIM_DEPTH:
		recovery = clampf((_start.y-_end.y)*0.34,1.25,3.5)
		avatar.condition = "stun"
	if climbing.type == "transfer":
		platform = climbing.deck
	elif lower:
		platform = {} if climbing.get("street",false) else lower
		lower = {}
	elif platform.has("upper") and climbing == platform.upper:
		lower = platform
		platform = climbing
	elif platform or climbing.type in ["vault","trench"]:
		platform = {}
	else:
		platform = climbing.get("deck",climbing)
	_release(map)


func _release(map: Builder) -> void:
	_descending = false
	wet = false
	swimming = false
	if not platform:
		_ground_step(map,feet())
	climbing = {}
	falling = false
	ladder_axis = 0.0
	avatar.vault_phase = 0
	avatar.climbing = false
	avatar.action = ""


# Keep the road under the span on its own layer. The two ends meet
# the ground at the toes of the embankments without a climb action.
func _rail_step(map: Builder, next: Vector2) -> void:
	var start: Vector2 = platform.approach
	var distance: float = (next.x-start.x)*platform.inward
	if distance <= 0.0 and map.walkable(next):
		platform = {}
		position = Terrain.world(next,map.ground.height_at(next))
		return
	var edge := 2.61 - Builder.RADIUS
	next.y = clampf(next.y,start.y-edge,start.y+edge)
	next.x = start.x+platform.inward*clampf(distance,0,66.0-0.29-Builder.RADIUS)
	var top: float = platform.base_y+platform.height
	position = Terrain.world(next,lerpf(platform.ground_y,top,clampf(distance/29.0,0,1)))


# Guard rails stop normal walking. Open decks let the centre of mass
# cross the actual lip, keeping the empty half-metre at each end usable.
func _deck_step(map: Builder, next: Vector2) -> void:
	var p := feet()
	var level: float = platform.base_y+platform.height
	if platform.type not in ["tram","wagon","cargo","ruin"]:
		position = Terrain.world(map.deck_step(platform,p,next),level)
		return
	var rim: Rect2 = platform.get("rim",platform.rect.grow(0.29))
	var area := rim.grow(-0.03)
	if platform.type == "ruin":
		# The remains of the back wall and one return form a parapet.
		area = area.grow_side(SIDE_TOP,-0.60)
		var wall: float = platform.get("wall_x",0.0)
		if wall and next.y < rim.end.y-rim.size.y*0.34+Builder.RADIUS:
			var inset := area.grow_side(SIDE_LEFT if wall < 0 else SIDE_RIGHT,-0.60)
			if p.x < inset.position.x or p.x > inset.end.x:
				next.y = p.y
			else:
				area = inset
	var stop := next.clamp(area.position,area.end)
	position = Terrain.world(stop,level)
	if next == stop:
		return
	for normal: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		if (next-stop).dot(normal)>0 and (stop-rim.get_center()).dot(normal) > rim.size.dot(normal.abs())*0.5-0.05:
			if _walk_off(map,stop,normal,rim):
				return


func _walk_off(map: Builder, lip: Vector2, normal: Vector2, rim: Rect2) -> bool:
	var v := Vector2(velocity.x,velocity.z)
	if platform.type in ["wagon","tram"] and v.dot(normal) > 3.5 and _cross_coupling(map,lip,normal,rim):
		return true
	var drop: float = platform.height
	var travel := v*sqrt(2.0*drop/9.81)*0.72
	travel += normal*maxf(0,0.58-travel.dot(normal))
	# Find the longest clear path near a second carriage or courtyard
	# wall. Never slide the scout sideways through a blocked corner.
	for scale: float in [1.0,0.72,0.45,0.0]:
		var to := lip+(normal*0.52).lerp(travel,scale)
		if not map.walkable(to,0.04) or not map.clear_span(lip,to,rim):
			continue
		var ground := map.ground.height_at(to)+maxf(0,map.swim_depth(to)-SWIM_DEPTH)
		if ground > position.y+0.12:
			continue
		_start = position
		_end = Terrain.world(to,ground)
		_lip = position
		_duration = sqrt(2.0*maxf(0.04,_start.y-ground)/9.81)
		_progress = 0.0
		climbing = {"type":"drop","foot":to,"deck":platform}
		falling = true
		avatar.action = "fall"
		velocity = Vector3.ZERO
		return true
	return false


# A running step may cross the short coupling between two railcars.
# Keep the heading: grazing a corner must not snap the scout onto a roof.
func _cross_coupling(map: Builder, lip: Vector2, normal: Vector2, rim: Rect2) -> bool:
	for other in map.landmarks.platforms:
		if other.type not in ["tram","wagon"] or other == platform:
			continue
		var level: float = other.base_y+other.height
		if absf(level-position.y)>0.28:
			continue
		var roof: Rect2 = other.rim
		var gap := (roof.get_center()-rim.get_center()).dot(normal)-(rim.size+roof.size).dot(normal.abs())*0.5
		if gap < 0 or gap > 1.25:
			continue
		var heading := _direction/_direction.dot(normal)
		var to := lip+heading*(gap+0.71)
		if not map.deck_clear(other,to):
			continue
		var mid := lip+heading*(0.03+gap*0.5)
		if not map.clear_span(lip,mid,rim) or not map.clear_span(mid,to,roof):
			continue
		_start = position
		_end = Terrain.world(to,level)
		_duration = maxf(0.34,lip.distance_to(to)/SPEED)
		_progress = 0.0
		climbing = {"type":"transfer","deck":other,"height":other.height,"base_y":other.base_y}
		avatar.action = "transfer"
		return true
	return false


func step(map: Builder, delta: float, input: Vector2, aim: Vector2, crouch := false, ladder_input := 0.0) -> void:
	if mounted:
		if input.is_zero_approx():
			mounted.turret.aim(aim)
			_pose(delta,false)
			return
		leave_mount()
	if recovery > 0:
		recovery = maxf(0.0,recovery-delta)
		if recovery == 0:
			avatar.condition = "ready"
	elif climbing:
		ladder_axis = clampf(ladder_input,-1,1) if avatar.climbing else 0.0
		_advance(map,delta)
	else:
		var p := feet()
		if not input.is_zero_approx() or not aim.is_zero_approx():
			_direction = (aim if input.is_zero_approx() else input).normalized()
		if wet and map.swim_depth(p) > 0.5:
			crouch = false
		var speed := Unit.CROUCH_SPEED if crouch else SPEED
		velocity = Terrain.world(input.limit_length()*(SWIM_SPEED if swimming else speed*(0.75 if wet else 1.0)))
		if not platform:
			move_and_slide()
			var border := map.ground.bounds.grow(-Builder.RADIUS - 0.01)
			var spot := feet().clamp(border.position,border.end)
			_ground_step(map,spot)
			for span in map.landmarks.rail_decks:
				var u: float = (spot.x-span.approach.x)*span.inward
				if u >= 0 and u < 1.7 and absf(spot.y-span.approach.y) <= 2.61-Builder.RADIUS:
					platform = span
					swimming = false
					wet = false
					_rail_step(map,spot)
					break
		elif platform.has("approach"):
			_rail_step(map,p+Vector2(velocity.x,velocity.z)*delta)
		else:
			_deck_step(map,p + Vector2(velocity.x,velocity.z) * delta)
		velocity = Vector3.ZERO if falling else Terrain.world((feet() - p) / delta)
		if aim.length_squared() < 0.001 or swimming and not input.is_zero_approx():
			aim = input
		if aim.length_squared() > 0.001:
			avatar.rotation.y = atan2(-aim.x,-aim.y)
	_pose(delta,crouch)


func _pose(delta: float, crouch: bool) -> void:
	if swimming or avatar.action == "swim":
		avatar.paddle(delta,swimming,velocity.length()/SWIM_SPEED)
	var stance := 0.48 if mounted.get("kind") == "mortar_pit" else -1.0
	avatar.update_pose(delta,avatar.basis.inverse()*velocity,crouch and not climbing and not swimming,false,0.0,false,stance)
	_slung.visible = avatar.vault_phase > 0 or not mounted.is_empty()
	if mounted:
		avatar.operate(mounted)
