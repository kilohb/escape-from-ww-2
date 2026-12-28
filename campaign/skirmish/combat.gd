extends Node3D

const Fighter := preload("res://ai/fighter.gd")
const Data := preload("res://weapon_data.gd")
const Kit := preload("res://loadout/loadout_db.gd")
const Throw := preload("res://campaign/skirmish/throws.gd")
const AI_ACCURACY := preload("res://ai/battle.gd").AI_ACCURACY
const THROW_KEYS := {"throw_target":"grenade","smoke_target":"smoke","flash_target":"flash"}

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


func setup_combat() -> void:
	terrain.setup(level,self)
	sounds = Sounds.new()
	thrower = Throw.new()
	add_child(sounds)
	add_child(thrower)
	thrower.terrain = terrain
	thrower.burst.connect(_burst)
	thrower.landed.connect(func(p,_shell): sounds.grenade_landed(p))


func visible_enemy(u: Fighter, v: Fighter, ignore_cone := false) -> bool:
	if not v or v.side==u.side or v.condition!="ready" or u.condition!="ready":
		return false
	var d := v.position-u.position
	var reach: float = Data.GUNS[u.weapon].sight_range
	if d.length_squared()>reach*reach:
		return false
	d.y = 0
	if not ignore_cone and d.length_squared()>3.8*3.8 and -u.avatar.basis.z.dot(d)<d.length()*0.258819:
		return false
	var eye: Vector3 = u.avatar.head_center()
	var head: Vector3 = v.avatar.head_center()
	return not thrower.obscured(eye,head) and (terrain.clear(eye,head) or terrain.clear(eye,v.avatar.body_center()))


func danger_at(p: Vector3) -> bool:
	for point in _grenades:
		if point.distance_squared_to(p)<25.0:
			return true
	return thrower.in_fire(p)


func danger(u: Fighter) -> bool:
	return danger_at(u.position)


func hazards(dt: float) -> void:
	_grenades.assign(thrower.live_grenades)
	for shell in guns.shells:
		if shell.left<=2.0:
			_grenades.append(shell.point)
	if thrower.has_fire():
		thrower.tick_fire(dt,fighters)
	for u in fighters:
		u.live_grenades.clear()
		for p in _grenades:
			if u.position.distance_squared_to(p)<100:
				u.live_grenades.append(p)
	while tracers and tracers[0].end_time<=elapsed:
		tracers.pop_front()


func blast(p: Vector3, credit: bool) -> void:
	thrower._impact(p+Vector3.UP*0.12,"grenade",credit)


func _burst(p: Vector3, kind: String, credit: bool) -> void:
	sounds.explosion(p,kind)
	var flash := kind=="flash"
	var source := p+Vector3.UP*0.55 if flash else p
	for u in fighters:
		if u.condition=="dead":
			continue
		var distance := Throw.blast_distance(p-u.position)
		if distance > (Throw.FLASH_RADIUS if flash else Throw.FRAG_RADIUS):
			continue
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
