extends RefCounted

## Ammunition and heat belong to the emplacement. A relief gunner inherits
## the previous belt, cooldown and barrel temperature.
const Fighter := preload("res://ai/fighter.gd")
const Weapons := preload("res://weapon_data.gd")
const MG := 5
const NEAR := 22.0
const FAR := 75.0
const WARNING := 1.6
const RELOAD := 3.5
const FRESH := 2.0
var game
var items: Array[Dictionary] = []
var shells: Array[Dictionary] = []
var _shell_id := 0
var _assign_in := 0.0
var _pressed := false


func setup(host) -> void:
	game = host
	for item in game.level.emplacements:
		if item.kind not in ["mg_nest","mortar_pit"] or item.site_id not in ["z_bridge","z_town"]:
			continue
		item.merge({"crew":null,"gunner":null,"ammo":Weapons.GUNS[MG].mag,"heat":0.0,
			"cooldown":0.0,"reload":0.0,"shots":0,"burst":0.0,"check":0.0,
			"target":Vector3.INF,"site":int(item.site_id=="z_town"),
			"revealed_until":0.0,"fired_by":-1},true)
		items.append(item)


func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


func target_factor(target: Fighter) -> float:
	return target.cover_factor(0.74 if target.braced else 1.0)


func mounted(u: Fighter) -> Dictionary:
	if u:
		for g in items:
			if g.gunner==u:
				return g
	return {}


func assigned(u: Fighter) -> Vector3:
	for g in items:
		if g.crew==u:
			return g.seat_pos
	return Vector3.INF


func leave(u: Fighter) -> void:
	for g in items:
		if g.crew==u:
			g.crew = null
			g.gunner = null
			g.burst = 0.0
			g.check = 0.0
			g.target = Vector3.INF


# Infantry acts after the guns. Release a casualty before rendering the frame.
func release_casualties() -> void:
	for g in items:
		if g.crew and g.crew.condition!="ready":
			leave(g.crew)


func _can_reach(u: Fighter, g: Dictionary) -> bool:
	return u.position.distance_squared_to(g.seat_pos)<=1.8*1.8 and game.level.clear_span(
		_flat(u.position),_flat(g.seat_pos),Rect2())


func _near(u: Fighter) -> Dictionary:
	if u.condition!="ready" or u.avatar.dive_left>0 or u.toss_left>0 or game.danger(u):
		return {}
	for g in items:
		if _can_reach(u,g) and not game.danger_at(g.seat_pos) and (not g.gunner or g.gunner.side==u.side):
			return g
	return {}


func use(u: Fighter) -> bool:
	if mounted(u):
		leave(u)
		return true
	var g := _near(u)
	if not g:
		return false
	leave(u)
	if g.crew:
		var old: Fighter = g.crew
		leave(old)
		# Exchange places when relieving a teammate. Never push the old
		# operator through the nest's tripod or its sandbag walls.
		if old.position.distance_squared_to(g.seat_pos)<0.5:
			old.position = u.position
			if old.position.distance_squared_to(g.seat_pos)<0.5:
				var back: Vector2 = -g.facing
				for i in 8:
					var d := back.rotated(i*TAU/8)
					var to: Vector3 = game.terrain.floor_at(g.seat_pos+Vector3(d.x,0,d.y))
					if game.terrain.valid(to) and game.level.clear_span(_flat(old.position),_flat(to),Rect2()):
						old.position = to
						break
			old.reset_physics_interpolation()
	_seat(g,u)
	return true


func _seat(g: Dictionary, u: Fighter) -> void:
	g.crew = u
	g.gunner = u
	u.position = g.seat_pos
	u.velocity = Vector3.ZERO
	u.avatar.treating = false
	u.avatar.stop_dive()
	u.crouched = g.kind=="mortar_pit"
	u.phase = Fighter.Peek.COVER
	u.avatar.crawling = false
	u.braced = true
	u.reset_physics_interpolation()
	if g.kind=="mg_nest" and u!=game.player:
		# The new gunner must settle before picking a target. Reload and
		# barrel timers continue while the crew changes.
		g.check = game.rng.randf_range(0.25,0.40)


func reload_box(u: Fighter) -> void:
	var g := mounted(u)
	var data: Dictionary = Weapons.GUNS[MG]
	if g and g.kind=="mg_nest" and g.reload<=0 and g.ammo<data.mag:
		g.reload = data.reload
		if u==game.player:
			game.sounds.load_rounds(data.role)


func status(u: Fighter) -> String:
	if not u:
		return ""
	var g := mounted(u)
	if not g:
		g = _near(u)
		if not g:
			return ""
		return "E  操作" + ("重機槍" if g.kind=="mg_nest" else "迫擊炮")
	if g.kind=="mg_nest":
		var belt := "換箱 %.1f s"%g.reload if g.reload>0 else "%d / 50　R 換箱"%g.ammo
		return "MG 34　±55°　%s　E 離座"%belt
	var distance := _flat(game.aim-g.pos).length()
	var ready := "左鍵發射" if g.cooldown<=0 else "裝填 %.1f s"%g.cooldown
	return "迫擊炮　%.1f m　%s　E 離座"%[distance,ready if distance>=NEAR and distance<=FAR else "射程 22–75 m"]


func _defending(u: Fighter, g: Dictionary) -> bool:
	var team: Dictionary = game.orders.squad(u)
	return u.side==1 and team.order=="DEFEND" and team.site==g.site and game.sites[g.site].owner==u.side


func _assign(g: Dictionary) -> void:
	if game.danger_at(g.seat_pos,true):
		return
	for other in items:
		if other.site==g.site and other.kind==g.kind and other.crew:
			return
	var best := INF
	var candidate: Fighter
	for u: Fighter in game.fighters:
		if u==game.player or u.side!=1 or u.condition!="ready" or not _defending(u,g):
			continue
		if assigned(u).is_finite() or game.danger(u) or u.avatar.treating or u.toss_left>0:
			continue
		var cost := u.position.distance_to(g.seat_pos)
		if g.kind=="mg_nest":
			cost += 0 if u.weapon==MG else (12 if Weapons.GUNS[u.weapon].role=="rifle" else 18)
		if cost<best:
			best = cost
			candidate = u
	g.crew = candidate


func tick(dt: float, pulse := false) -> void:
	_pressed = game.trigger or pulse
	_assign_in -= dt
	for g in items:
		g.cooldown = Weapons.cooldown_step(g.cooldown,dt)
		g.heat = maxf(0,g.heat-dt*Weapons.COOLING)
		if g.reload>0:
			g.reload = maxf(0,g.reload-dt)
			if g.reload<=0.00001:
				g.reload = 0.0
				g.ammo = Weapons.GUNS[MG].mag
		if not g.crew and _assign_in<=0:
			_assign(g)
		var u: Fighter = g.crew
		if not u:
			continue
		var abandon := not _defending(u,g)
		if u==game.player:
			abandon = game.player_move!=Vector2.ZERO or not g.gunner
		if abandon or u.condition!="ready":
			leave(u)
			continue
		if g.gunner and game.dismounting(u):
			continue
		if game.danger(u) or game.danger_at(g.seat_pos,not g.gunner):
			leave(u)
			continue
		if not g.gunner:
			if not _can_reach(u,g) or u.avatar.dive_left>0 or u.toss_left>0:
				continue
			_seat(g,u)
		else:
			g.check -= dt
		if g.kind=="mg_nest":
			_machine_gun(g,u,dt)
		else:
			_mortar(g,u)
	if _assign_in<=0:
		_assign_in = 0.5


func _direct(g: Dictionary,u: Fighter) -> Vector3:
	var nearest: float = game.sight_range(u)
	var point := Vector3.INF
	for v: Fighter in game.orders.nearby(g.pos,nearest):
		if v.side==u.side or v.condition!="ready":
			continue
		var offset := _flat(v.position-g.pos)
		if offset.length()>nearest or absf(g.facing.angle_to(offset))>deg_to_rad(g.arc_deg):
			continue
		if not game.visible_enemy(u,v,true):
			continue
		nearest = offset.length()
		point = v.torso_aim_from(g.pos)
	return point


func _machine_gun(g: Dictionary, u: Fighter, dt: float) -> void:
	var human: bool = u==game.player
	if human:
		g.target = game.aim + Vector3.UP*1.1
	elif g.check<=0:
		g.target = _direct(g,u)
		g.check = 0.2
	if not g.target.is_finite():
		g.burst = 0.0
		return
	var aim: Vector3 = g.target-g.pos
	g.turret.aim(_flat(aim))
	if human:
		if not _pressed:
			return
	else:
		# Mirror the LMG bursts and pause rhythm used by the infantry brain.
		var pace := fmod((u.id+1)*0.618034,1.0)
		g.burst = fmod(g.burst+dt,1.6+0.5*pace)
		if g.burst>=0.8:
			return
	if g.cooldown>0 or g.reload>0:
		return
	var start: Vector3 = g.muzzle_pos
	var distance := maxf(1.0,_flat(aim).length()-start.distance_to(g.pos))
	var end := start + Vector3(g.heading.x*distance,aim.y,g.heading.y*distance)
	var chance := Weapons.chance(MG,distance,false,0,g.heat,true)
	game.round_shot(u,MG,start,end,chance*(1.0 if human else game.AI_ACCURACY))
	g.shots += 1
	g.ammo -= 1
	g.cooldown += Weapons.GUNS[MG].rate
	g.heat = minf(1,g.heat+Weapons.GUNS[MG].heat)
	if g.ammo==0:
		reload_box(u)


static func scatter(distance: float) -> float:
	return maxf(2.0,remap(clampf(distance,NEAR,FAR),NEAR,FAR,1.4,3.3))


func solution(g: Dictionary,u: Fighter,point: Vector3) -> Dictionary:
	var distance := _flat(point-g.pos).length()
	var calibrated := false
	for mark in game.orders.sightings(u):
		if mark.age<=FRESH and _flat(mark.pos-point).length_squared()<=9.0:
			calibrated = true
			break
	var blind := not calibrated and distance>38.0
	return {"distance":distance,"calibrated":calibrated,"blind":blind,
		"scatter":scatter(distance)*(2.0 if blind else 1.0)}


func bearings(u: Fighter) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if u:
		for g in items:
			if g.fired_by!=u.side and game.elapsed<g.revealed_until:
				var angle := _flat(g.pos-u.position).angle()
				result.append(Vector2.from_angle(snappedf(angle,TAU/8)))
	return result


func _safe(side: int,p: Vector3,radius := 5.0) -> bool:
	for friend: Fighter in game.fighters:
		if friend.side==side and friend.condition!="dead" and _flat(friend.position-p).length_squared()<radius*radius:
			return false
	return true


func _cluster(g: Dictionary,u: Fighter) -> Vector3:
	# Last known ground positions only. A direct sighting replaces a report
	# of the same soldier, so one target cannot count as a group.
	var contacts := {}
	for mark in game.orders.sightings(u):
		if mark.age<=FRESH:
			contacts[mark.target_id] = mark
	for v: Fighter in game.orders.nearby(g.pos,game.sight_range(u)):
		if game.visible_enemy(u,v,true):
			contacts[v.id] = {"pos":v.position,"mg":mounted(v).get("kind")=="mg_nest"}
	return _priority(g,u,contacts.values())


func _priority(g: Dictionary,u: Fighter,contacts: Array) -> Vector3:
	var point := Vector3.INF
	var best := 0
	for report in contacts:
		var distance := _flat(report.pos-g.pos).length()
		if distance<NEAR or distance>FAR or game.roof_at(report.pos):
			continue
		if not _safe(u.side,report.pos,maxf(5.0,3.5+scatter(distance))):
			continue
		var count := 1 if report.mg else 0
		for other in contacts:
			count += int(_flat(report.pos-other.pos).length_squared()<=49)
		if count>best:
			point = report.pos
			best = count
	return point


func _mortar(g: Dictionary, u: Fighter) -> void:
	var human: bool = u==game.player
	if not human and (g.cooldown>0 or g.check>0):
		return
	g.check = 0.2
	var point: Vector3 = game.aim if human else _cluster(g,u)
	if not point.is_finite():
		return
	var offset := _flat(point-g.pos)
	g.turret.aim(offset)
	var distance := offset.length()
	if g.cooldown>0 or distance<NEAR or distance>FAR or (human and not _pressed):
		return
	var radius: float = solution(g,u,point).scatter if human else scatter(distance)
	var shift := Vector2.from_angle(game.rng.randf()*TAU)*sqrt(game.rng.randf())*radius
	var impact: Vector3 = game.terrain.floor_at(point+Vector3(shift.x,0,shift.y))
	if not human and not _safe(u.side,impact):
		return
	var flight := remap(distance,NEAR,FAR,2.4,3.5)
	var shell := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	shell.mesh = mesh
	game.add_child(shell)
	shell.position = g.muzzle_pos
	_shell_id += 1
	shells.append({"id":_shell_id,"point":impact,"left":flight,"duration":flight,"origin":g.muzzle_pos,
			"credit":human,"model":shell})
	g.cooldown = RELOAD
	g.fired_by = u.side
	g.revealed_until = game.elapsed+4.0
	g.shots += 1
	u.shots += 1
	game.orders.engagement(g.pos)
	if AudioServer.get_driver_name()!="Dummy":
		game.sounds.enemy_fire(g.muzzle_pos,"shotgun")


func _flights(dt: float) -> void:
	for i in range(shells.size()-1,-1,-1):
		var shell := shells[i]
		var left: float = shell.left
		shell.left -= dt
		if left>WARNING and shell.left<=WARNING+0.00001:
			shell.left = minf(shell.left,WARNING)
			game.sounds.alert.play()
		if shell.left<=0.00001:
			shell.model.queue_free()
			shells.remove_at(i)
			game.blast(shell.point,shell.credit)
		else:
			var t: float = 1.0-shell.left/shell.duration
			var arc: float = 0.5*9.81*(shell.duration-shell.left)*shell.left
			shell.model.position = shell.origin.lerp(shell.point,t)+Vector3.UP*arc
