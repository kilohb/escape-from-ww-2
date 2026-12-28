extends Node3D

const Fighter := preload("res://ai/fighter.gd")
const Data := preload("res://weapon_data.gd")
const Kit := preload("res://loadout/loadout_db.gd")
const Throw := preload("res://campaign/skirmish/throws.gd")
const AI_ACCURACY := preload("res://ai/battle.gd").AI_ACCURACY
const THROW_KEYS := {"throw_target":"grenade","smoke_target":"smoke","flash_target":"flash"}
const DANGER_SQ := 5.0*5.0

const Builder := preload("res://campaign/map_builder.gd")
const Sounds := preload("res://weapon_audio.gd")

var level: Builder
var terrain := preload("res://campaign/skirmish/terrain.gd").new()
var sounds: Sounds
var thrower: Throw
var orders := preload("res://campaign/skirmish/orders.gd").new()
var guns := preload("res://campaign/skirmish/guns.gd").new()
var fighters: Array[Fighter] = []
var player: Fighter
var rng := RandomNumberGenerator.new()
var elapsed := 0.0
var first_fire := [-1.0,-1.0]
var hits := [0,0]
var tracers: Array[Dictionary] = []
var aim := Vector3.ZERO
var trigger := false
var player_move := Vector2.ZERO
var _grenades: Array[Vector3] = []
var _bottles := {}
var _life := {}
var _leaving := {}
var _nearest_fuse := {}


func setup_combat() -> void:
	terrain.setup(level,self)
	sounds = Sounds.new()
	thrower = Throw.new()
	add_child(sounds)
	add_child(thrower)
	thrower.terrain = terrain
	thrower.burst.connect(_burst)
	thrower.landed.connect(func(p,_shell): sounds.grenade_landed(p))


func sight_range(u: Fighter) -> float:
	var seat := guns.mounted(u)
	if not seat: return Data.GUNS[u.weapon].sight_range
	if u!=player: return 36.0
	return 38.0 if seat.kind=="mortar_pit" else 45.0


func visible_enemy(u: Fighter, v: Fighter, ignore_cone := false) -> bool:
	if not v or v.side==u.side or v.condition!="ready" or u.condition!="ready":
		return false
	var seat := guns.mounted(u)
	var d: Vector3 = v.position-seat.get("pos",u.position)
	if seat: d.y = 0
	var reach := sight_range(u)
	if d.length_squared()>reach*reach:
		return false
	d.y = 0
	if not ignore_cone and d.length_squared()>3.8*3.8 and -u.avatar.basis.z.dot(d)<d.length()*0.258819:
		return false
	var eye: Vector3 = u.avatar.head_center()
	var head: Vector3 = v.avatar.head_center()
	return not thrower.obscured(eye,head) and (terrain.clear(eye,head) or terrain.clear(eye,v.avatar.body_center()))


func new_life(u: Fighter) -> void:
	_life[u.id] = _life.get(u.id,0)+1
	_leaving.erase(u.id)
	_nearest_fuse.erase(u.id)
	u.live_grenades.clear()
	u.avatar.stop_dive()
	u.avatar.dive_cd = 0


# Never send a replacement to an incoming impact. Existing crew only get
# the information their own reaction clock has delivered.
func danger_at(p: Vector3, include_shells := false) -> bool:
	for point in _grenades:
		if point.distance_squared_to(p)<=DANGER_SQ:
			return true
	if include_shells:
		for shell in guns.shells:
			if shell.left<=guns.WARNING and shell.point.distance_squared_to(p)<=DANGER_SQ:
				return true
	return thrower.in_fire(p)


func danger(u: Fighter) -> bool:
	return not u.live_grenades.is_empty() or _leaving.has(u.id) or thrower.in_fire(u.position)


func dismounting(u: Fighter) -> bool:
	return u!=player and _leaving.get(u.id,0)>0 and not danger_at(u.position)


static func reaction_delay(roll: float, t: float) -> float:
	if roll<0.25: return lerpf(0.25,0.40,t)
	if roll<0.65: return lerpf(0.80,1.20,t)
	return INF


# Store the remaining fuse at which the soldier will react. Leaving and
# re-entering the radius cannot reroll, and the shell owns the record.
func _noticed(u: Fighter, shell: Dictionary) -> bool:
	var key := Vector3i(shell.id,u.id,_life[u.id])
	var reactions: Dictionary = shell.get_or_add("reactions",{})
	if not reactions.has(key):
		reactions[key] = shell.left-reaction_delay(rng.randf(),rng.randf())
	return shell.left<=reactions[key]


func _threat(u: Fighter, p: Vector3, fuse := INF) -> void:
	if u.live_grenades.is_empty() or u.position.distance_squared_to(p)<u.position.distance_squared_to(u.live_grenades[0]):
		u.live_grenades.push_front(p)
		_nearest_fuse[u.id] = fuse
	else:
		u.live_grenades.append(p)


func hazards(dt: float) -> void:
	_grenades.assign(thrower.live_grenades)
	if thrower.has_fire():
		thrower.tick_fire(dt,fighters)
	for u in fighters:
		u.avatar.dive_cd = maxf(0,u.avatar.dive_cd-dt)
		u.live_grenades.clear()
		if _leaving.has(u.id):
			if u==player or not guns.mounted(u) or u.condition!="ready":
				_leaving.erase(u.id)
			else:
				_leaving[u.id] = maxf(0,_leaving[u.id]-dt)
		if u.condition=="dead": continue
		for p in _grenades:
			if u.position.distance_squared_to(p)<=DANGER_SQ:
				_threat(u,p)
		if u==player: continue
		for shell in guns.shells:
			if shell.left>guns.WARNING or u.position.distance_squared_to(shell.point)>DANGER_SQ:
				continue
			if not _noticed(u,shell): continue
			_threat(u,shell.point,shell.left)
			if not _leaving.has(u.id) and guns.mounted(u).get("kind")=="mg_nest":
				_leaving[u.id] = rng.randf_range(0.4,0.6)
	while tracers and tracers[0].end_time<=elapsed:
		tracers.pop_front()


# Prefer straight away from the closest threat. If that runs into a wall
# or a second explosion, pick a clear oblique step away from both.
func _escape(u: Fighter) -> Vector3:
	var away := u.position-u.live_grenades[0]
	away.y = 0
	away = away.normalized() if not away.is_zero_approx() else Vector3.RIGHT
	var best := -1.0
	var direction := Vector3.ZERO
	for turn in [0,1,-1,2,-2]:
		var d := away.rotated(Vector3.UP,turn*PI/4)
		var probe := u.position+d*1.5
		if not terrain.valid(u.position+d*0.4) or not terrain.valid(probe) or thrower.in_fire(probe):
			continue
		if u.live_grenades.size()==1: return d
		var clearance := INF
		for p in u.live_grenades:
			clearance = minf(clearance,probe.distance_squared_to(p))
		if clearance>best:
			direction = d
			best = clearance
	return direction


func evade(u: Fighter, dt: float) -> bool:
	var model = u.avatar
	if model.dive_left<=0 and not danger(u): return false
	u.avatar.treating = false
	u.treatment = 0
	u.motion = 1
	u.crouched = false
	u.phase = Fighter.Peek.COVER
	if model.dive_left<=0:
		var speed: float = Fighter.RUN_SPEED*Data.GUNS[u.weapon].get("speed",1.0)
		var fire := thrower.fire_escape(u.position)
		if fire.is_finite():
			model.crawling = false
			terrain.move(u,fire,speed,dt)
			return true
		if u.live_grenades.is_empty(): return false
		var d := _escape(u)
		var fuse: float = _nearest_fuse[u.id]
		var run := not is_finite(fuse) or (fuse>0.60 and not d.is_zero_approx()
				and (u.position+d*speed*fuse).distance_to(u.live_grenades[0])>Throw.FRAG_RADIUS)
		if run:
			model.crawling = false
			terrain.steer(u,d,speed,dt)
			if not d.is_zero_approx(): model.rotation.y = atan2(-d.x,-d.z)
			return true
		# The village dive checks absolute world Y. Campaign decks, roads
		# and trenches all use the local surface instead.
		if not d.is_zero_approx() and not model.crawling and model.dive_cd<=0 and absf(u.position.y-terrain.floor_at(u.position).y)<=0.25:
			model.dive(d)
		else:
			model.crawling = true
			terrain.steer(u,d,Fighter.CRAWL_SPEED,dt)
			return true
	# Reuse the infantry pose and slide profile, but sweep the campaign's
	# walk grid instead of moving in a horizontal plane at takeoff height.
	var slide := clampf(model.dive_left-model.RECOVERY,0,dt)
	model.dive_left = maxf(0,model.dive_left-dt)
	terrain.steer(u,model._dive_dir,2.2/model.DIVE_TIME*slide/dt,dt)
	var arc := sin(PI*maxf(0,model.dive_left-model.RECOVERY)/model.DIVE_TIME)
	model.position.y = 0.22*arc
	model.rotation.x = -0.18*arc
	if model.dive_left<=0.00001: model.stop_dive()
	return true


func roof_at(p: Vector3) -> Dictionary:
	var xz := Vector2(p.x,p.z)
	for room in level.landmarks.roofs:
		if room.rect.has_point(xz) or (room.has("wing") and room.wing.has_point(xz)):
			return room
	return {}


func blast(p: Vector3, credit: bool) -> void:
	# A cutaway is purely visual. A round striking a roof never detonates
	# on the floor below or clears smoke inside the building.
	var room := roof_at(p)
	if room:
		p.y = room.roof_y
		orders.engagement(p)
		sounds.explosion(p,"grenade")
		thrower.rocket_fx(p)
		return
	thrower._impact(p+Vector3.UP*0.12,"mortar",credit)


func _burst(p: Vector3, kind: String, credit: bool) -> void:
	orders.engagement(p)
	sounds.explosion(p,"grenade" if kind=="mortar" else kind)
	var flash := kind=="flash"
	var source := p+Vector3.UP*0.55 if flash else p
	for u in fighters:
		if u.condition=="dead":
			continue
		var distance := Throw.blast_distance(p-u.position)
		if distance > (Throw.FLASH_RADIUS if flash else Throw.FRAG_RADIUS):
			continue
		if kind=="mortar" and roof_at(u.position): continue
		if not terrain.clear(source,u.avatar.body_center()) and not terrain.clear(source,u.avatar.head_center()):
			continue
		if flash:
			u.stun(1.5 if u==player else 2.5)
			continue
		u.suppress(p,1.0)
		var credited := credit and player!=null and player.side!=u.side
		if distance>=1.8 and u.avatar.low_profile():
			u.stun(0.8)
		elif distance<=2.0:
			u.hit(false,credited,false,2.0,true)
		elif u.condition!="down":
			if u.vest:
				u.hit(false,credited)
			else:
				u.down(credited)


func toss(u: Fighter, point: Vector3, kind: String) -> bool:
	if not point.is_finite() or u.condition!="ready" or guns.mounted(u) or u.toss_left>0 or u.reload_left>0:
		return false
	var start := u.position+Vector3.UP*1.24
	if u!=player:
		var land := thrower.landing(start,point,kind)
		for friend in fighters:
			if friend.side==u.side and friend.condition!="dead" and not Throw.blast_safe(land-friend.position,kind=="flash",friend.condition=="down"):
				return false
	match kind:
		"smoke":
			if u.smokes<=0 or u.smoke_cd>0: return false
			u.smokes -= 1
			u.smoke_cd = 8
		"flash":
			if u.flashes<=0 or u.flash_cd>0: return false
			u.flashes -= 1
			u.flash_cd = 6
		"molotov":
			if not _bottles.get(u.id,false): return false
			_bottles[u.id] = false
		"grenade":
			if u.grenades<=0 or u.grenade_cd>0: return false
			u.grenades -= 1
			u.grenade_cd = 6
	u.toss_left = 0.32
	thrower.launch(start,point,kind,u==player)
	return true


func _suppress(u: Fighter, start: Vector3, end: Vector3, gun: Dictionary, suppressed: Dictionary) -> void:
	if end.is_equal_approx(start):
		return
	for v in fighters:
		if v.side==u.side or v.condition!="ready" or suppressed.has(v.id):
			continue
		var target: Vector3 = v.avatar.body_center()
		var near := Geometry3D.get_closest_point_to_segment(target,start,end)
		if near.distance_squared_to(target)<=4 and terrain.clear(near,target):
			v.suppress(start,0.34*gun.get("suppression",1.0))
			suppressed[v.id] = true


# Scenery includes the true trench profile. Soldiers use the same moving head
# and body volumes as the range. Only the first hit on a clear segment counts.
func round_shot(u: Fighter, weapon: int, start: Vector3, aim_point: Vector3, chance: float) -> void:
	var gun: Dictionary = Data.GUNS[weapon]
	var volley := {}
	var suppressed := {}
	var space := get_world_3d().direct_space_state
	var cone := start.direction_to(aim_point)
	if cone.is_zero_approx():
		return
	var ray := PhysicsRayQueryParameters3D.create(start,aim_point,Fighter.NPC|Fighter.PRONE|Fighter.PLAYER,[u.get_rid()])
	ray.hit_from_inside = true
	var mount := guns.mounted(u)
	var blocked := not mount and not terrain.clear(u.position+Vector3.UP*u.avatar.bore_height(u.crouched),start)
	for pellet in gun.get("pellets",1):
		var dir := cone
		if gun.has("pellets"):
			var offset := Data.pellet_offset(gun,rng)
			dir = dir.rotated(Vector3.UP,offset.x).rotated(u.avatar.basis.x,offset.y)
		elif rng.randf()>=chance:
			var spread := rng.randf_range(0.85,1.6)*(-1 if rng.randf()<0.5 else 1)
			dir = start.direction_to(aim_point+cone.cross(Vector3.UP)*spread)
		var end := start if blocked else terrain.clip(start,start+dir*gun.max_range)
		if end.is_equal_approx(start):
			continue
		ray.to = end
		var hit := space.intersect_ray(ray)
		var victim := hit.get("collider") as Fighter
		if victim:
			end = hit.position
			var odds := chance if gun.has("pellets") else 1.0
			# A mounted gun aims at a point. Apply cover to the soldier
			# actually struck, including manual fire and intercepted shots.
			if mount and mount.kind=="mg_nest":
				odds *= guns.target_factor(victim)
			if thrower.obscured(start,end):
				odds *= Throw.SMOKE_PENALTY
			if victim.side!=u.side and rng.randf()<odds:
				victim.collect_pellet(volley,hit.shape==0)
		orders.engagement(end)
		_suppress(u,start,end,gun,suppressed)
		tracers.append({"a":start,"b":end,"end_time":elapsed+0.085,"side":u.side})
	for victim: Fighter in volley.get("targets",{}):
		var h: Dictionary = volley.targets[victim]
		var power: float = mini(h.body,gun.get("layer_cap",1)) if gun.has("pellets") else gun.armor_power
		if not victim.hit(h.head,u==player,false,power,gun.get("heavy",false),u!=player,start).is_empty():
			hits[u.side] += 1
	if first_fire[u.side]<0:
		first_fire[u.side] = elapsed
	u.shots += 1
	u.muzzle_kick = 1
	if not gun.get("suppressed",false):
		orders.gunshot(u)
	else:
		orders.engagement(start)
	if AudioServer.get_driver_name()!="Dummy":
		if u==player:
			sounds.fired(gun.role,false)
		else:
			sounds.enemy_fire(start,gun.role)


func _fire(u: Fighter, target: Fighter, point: Vector3) -> void:
	if u.condition!="ready" or u.fire_delay>0 or u.ammo<=0 or u.reload_left>0 or u.toss_left>0 or u.avatar.treating:
		return
	if not Data.can_fire(u.weapon,u.avatar.low_profile(),u.braced) or u.phase in [Fighter.Peek.LOWER,Fighter.Peek.RISE]:
		return
	var muzzle: Vector3 = u.avatar.muzzle_position()
	var start: Vector3 = u.position+Vector3.UP*u.avatar.bore_height(u.crouched)
	if target:
		if not u.facing(target.position) or not visible_enemy(u,target):
			return
		point = target.torso_aim_from(muzzle)
		if not terrain.clear(muzzle,point) or rng.randf()<0.12:
			point = target.avatar.head_center()
		if not terrain.clear(muzzle,point) or not terrain.clear(start,muzzle):
			return
	var gun: Dictionary = Data.GUNS[u.weapon]
	var dist := muzzle.distance_to(point)
	var odds := Data.chance(u.weapon,dist,u.avatar.low_profile(),u.motion,u.heat,u.braced,u.crouched)
	if u!=player:
		if odds<=0: return
		odds *= AI_ACCURACY
		if target:
			odds *= guns.target_factor(target)
	round_shot(u,u.weapon,muzzle,point,odds)
	u.fire_delay += gun.rate
	u.ammo -= 1
	u.heat = minf(1,u.heat+gun.heat)
	if not gun.automatic:
		u.intent.erase("fire_target")
