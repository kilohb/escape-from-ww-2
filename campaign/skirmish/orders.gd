extends RefCounted

## One infantry brain per fire team. A team decides every 200 ms, out of
## phase with the other three. Positions and shot times never cross sectors.
const Brain := preload("res://campaign/skirmish/brain.gd")
const Fighter := preload("res://ai/fighter.gd")
const CELL := 32.0
const CONTACT := 3.0
const MIN_ORDER := 5.0
const COLUMN := 5
const SPACING := 1.35
const HQ := [Vector3(-46,0,24),Vector3(214,0,-8)]
const REAR := [Vector3(-19,0,24),Vector3(188,0,-8)]
const QUIET := 10.0

var squads: Array[Dictionary] = []
var _game
var _buckets := {}
var _cover_cells := {}
var _marks := [{},{},{},{}] # Separate 5 s mortar observations by side and sector.
var _zones: Array[Dictionary] = []
var _next := 0.05
var _sensors := {}
var _checked := {}
var _safe: Array[Vector3] = []
var _batch := 0
var _marching := {}
var _last_fire := [-INF,-INF]
# East HQ to the town, then the shared westbound road to the bridge.
var _relief := PackedVector3Array([Vector3(194,0,-8),Vector3(160,0,-8)])


func setup(game) -> void:
	_game = game
	for p: Vector3 in game.terrain.covers:
		_cover_cells.get_or_add(_cell(p),[]).append(p)
	for site in game.sites:
		_zones.append(game.level.zone_combat_data[site.id])
	for p: Vector3 in _zones[1].routes.z_bridge:
		if _relief[-1].distance_squared_to(p)>35*35:
			_relief.append(game.terrain.nearest(_relief[-1].lerp(p,0.5)))
		_relief.append(p)
	for i in 4:
		var q := {"id":i,"side":i/2,"site":int(i==3),"order":"","entry":0,"cursor":0,
				"route":PackedVector3Array(),"issued":-INF,"review":0.0,"brain":Brain.new(),
				"progress":0.0,"advanced":0.0,"seen":{},"time":{},"bearing":Vector3.ZERO,"rally":{}}
		squads.append(q)
		_issue(q,"ATTACK" if i<2 else "DEFEND",q.site,0)
	_index()


func squad(u: Fighter) -> Dictionary:
	return squads[u.id/COLUMN]


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))


func _index() -> void:
	_buckets.clear()
	for u in _game.fighters:
		if u.condition != "dead":
			_buckets.get_or_add(_cell(u.position),[]).append(u)


func nearby(point: Vector3, radius: float) -> Array:
	var result := []
	# At most 50 ms since the last index. Include boundary crossers, then
	# check the current position rather than a quantised grid coordinate.
	var pad := Vector3.ONE * (radius+0.5)
	var lo := _cell(point-pad)
	var hi := _cell(point+pad)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for u: Fighter in _buckets.get(Vector2i(x,z),[]):
				var d := point-u.position
				if d.x*d.x+d.z*d.z<=radius*radius and u.condition!="dead":
					result.append(u)
	return result


func _sector(p: Vector3) -> int:
	# On the connecting road, keep reports local to the nearer perimeter.
	var pos := Vector2(p.x,p.z)
	var bridge: Rect2 = _game.sites[0].bounds
	var town: Rect2 = _game.sites[1].bounds
	return int(pos.distance_squared_to(pos.clamp(town.position,town.end)) <
			pos.distance_squared_to(pos.clamp(bridge.position,bridge.end)))


func engagement(p: Vector3) -> void:
	for i in _game.sites.size():
		if _game.sites[i].bounds.has_point(Vector2(p.x,p.z)):
			_last_fire[i] = _game.elapsed


func _secure(side: int) -> bool:
	# The only forward depots in this slice are the captured bridge for
	# the attackers and the back of town for the defending bridge detail.
	var site: Dictionary = _game.sites[side]
	if site.owner!=side or site.get("moving",false) or _game.elapsed-_last_fire[side]<QUIET:
		return false
	for enemy: Fighter in _game.fighters:
		if enemy.side!=side and enemy.condition!="dead" and _game.in_zone(site,enemy.position):
			return false
	return true


func _clear_spawn(u: Fighter,p: Vector3) -> bool:
	if not _game.terrain.valid(p) or _game.danger_at(p):
		return false
	for shell in _game.guns.shells:
		if p.distance_squared_to(shell.point)<25:
			return false
	for v: Fighter in _game.fighters:
		if v==u or v.condition=="dead": continue
		var d := p.distance_squared_to(v.position)
		if d<1: return false
		if v.side==u.side or v.condition!="ready": continue
		var reach: float = _game.sight_range(v)
		if d<100 or (d<=reach*reach and _game.terrain.clear(v.avatar.head_center(),p+Vector3.UP*1.4)):
			return false
	return true


func rear_spawn(u: Fighter) -> Vector3:
	var side := u.side
	var hq: Vector3 = HQ[side]
	var posts := [hq,hq+Vector3.BACK*18,hq+Vector3.FORWARD*18]
	if (side==0 or squad(u).site==0) and _secure(side):
		posts.push_front(REAR[side])
	var offset := Vector3((u.slot/COLUMN)*3*(2*side-1),0,(u.slot%COLUMN-2)*2)
	for post: Vector3 in posts:
		var p: Vector3 = _game.terrain.nearest(post+offset)
		if not _clear_spawn(u,p): continue
		_marching[u.id] = 0
		squad(u).rally.erase(u.id)
		if _sensors.has(u.id): _sensors[u.id] = []
		return p
	# A camped HQ costs time, never a reserve ticket.
	return Vector3.INF


func gunshot(u: Fighter) -> void:
	engagement(u.position)
	var local := _sector(u.position)
	for v: Fighter in nearby(u.position,22.0):
		if v.side!=u.side and v.condition=="ready" and _sector(v.position)==local:
			v.heard_age = 0.0
			v.heard_from = u.position


func report(observer: Fighter, enemy: Fighter) -> void:
	if observer.side==enemy.side or observer.condition!="ready": return
	var q := squad(observer)
	var local := _sector(observer.position)
	var marks: Dictionary = _marks[observer.side*2+local]
	if enemy.condition!="ready":
		for key in marks.keys():
			if key.y==enemy.id: marks.erase(key)
		q.seen.erase(enemy.id)
		q.time.erase(enemy.id)
		return
	# Retain each witness separately. A gunner's own later observation
	# cannot replace a spotter's fix or refresh the life of that fix.
	marks[Vector2i(observer.id,enemy.id)] = {"pos":enemy.position,"at":_game.elapsed,
			"mg":_game.guns.mounted(enemy).get("kind")=="mg_nest"}
	if local == q.site:
		q.seen[enemy.id] = enemy.position
		q.time[enemy.id] = _game.elapsed
		q.bearing = observer.position.direction_to(enemy.position).snapped(Vector3.ONE*0.5).normalized()


func sightings(u: Fighter) -> Array[Dictionary]:
	var marks: Dictionary = _marks[u.side*2+_sector(u.position)]
	var latest := {}
	for pair: Vector2i in marks:
		if pair.x==u.id: continue
		var mark: Dictionary = marks[pair]
		# The 2 s fire window and 5 s display window include the last tick.
		var age := snappedf(_game.elapsed-mark.at,0.000001)
		if age>5.0 or (latest.has(pair.y) and latest[pair.y].age<=age): continue
		latest[pair.y] = {"observer_id":pair.x,"target_id":pair.y,
				"pos":mark.pos,"age":age,"mg":mark.mg}
	var reports: Array[Dictionary] = []
	reports.assign(latest.values())
	return reports


func tick(dt: float) -> void:
	for u: Fighter in _game.fighters:
		if u.heard_age!=INF:
			u.heard_age += dt
			if u.heard_age>=CONTACT or _sector(u.position)!=_sector(u.heard_from):
				u.heard_age = INF
				u.heard_from = Vector3.ZERO
	for q in squads:
		for id in q.time.keys():
			if _game.elapsed-q.time[id]>=CONTACT:
				q.time.erase(id)
				q.seen.erase(id)
	# At 60 Hz, budget the expensive sight and cover rays across 2+2+1
	# soldiers. Each team still receives a joint decision every 200 ms.
	if _sensors.is_empty():
		_index()
		_checked.clear()
		_safe.clear()
		var team := squads[_batch]
		var other: int = (team.id^1)*COLUMN
		for id in range(other,other+COLUMN):
			var ally: Fighter = _game.fighters[id]
			_checked[ally.intent.get("move_target",ally.position)] = true
	_next -= minf(dt,0.2/squads.size())
	var end := COLUMN if _next<=0.00001 else mini(COLUMN,_sensors.size()+2)
	for slot in range(_sensors.size(),end):
		_sense(_game.fighters[_batch*COLUMN+slot])
	if _next<=0.00001:
		_next += 0.2 / squads.size()
		var marks: Dictionary = _marks[_batch]
		for id in marks.keys():
			if _game.elapsed-marks[id].at>5.000001:
				marks.erase(id)
		_decide(squads[_batch])
		_sensors.clear()
		_batch = (_batch+1)%squads.size()


func _issue(q: Dictionary, order: String, site: int, entry: int) -> void:
	if q.order==order and q.site==site and q.entry==entry:
		return
	var path := PackedVector3Array()
	var zone := _zones[site]
	var transfer: bool = site!=q.site
	var cursor := 0
	if transfer:
		for id in range(q.id*COLUMN,(q.id+1)*COLUMN):
			if _marching.has(id): _marching[id] = 0
		q.seen.clear()
		q.time.clear()
		q.bearing = Vector3.ZERO
		q.site = site
		q.progress = _game.sites[site].score
	# Replacements march from the bridge even after a change of orders
	# in town. Veterans can rejoin at the gate without retracing the link.
	if transfer or (site==1 and q.side==0):
		path = _zones[1-site].routes[_game.sites[site].id].duplicate()
		path.resize(path.size()-1)
		var gate: Vector3 = zone.entries[entry].pos
		if path[-1].distance_squared_to(gate)>40*40:
			path.append(_game.terrain.nearest(path[-1].lerp(gate,0.5)))
		if not transfer:
			cursor = path.size()
	if order in ["ATTACK","FLANK"] or not path.is_empty():
		path.append_array(zone.entries[entry].path)
	q.rally.clear()
	q.route = path
	q.cursor = cursor
	q.entry = entry
	q.issued = _game.elapsed
	q.advanced = _game.elapsed
	q.order = order


func _review(q: Dictionary, ready: int) -> void:
	var now: float = _game.elapsed
	q.review = now+1
	var score: float = _game.sites[q.site].score
	if score > q.progress:
		q.advanced = now
	q.progress = score
	if now-q.issued < MIN_ORDER:
		return
	if ready<=2 and _game.reserves[q.side]>0:
		_issue(q,"RETREAT",q.site,q.entry)
		return
	var front := int(_game.sites[0].owner==0)
	if q.side==1:
		# Only a sector request is broadcast. No distant enemy coordinates.
		var reinforce: bool = squads[2].order=="RETREAT" or _game.sites[0].score>=45 or (q.site==0 and _game.sites[0].score>0)
		var site := front if q.id==2 or reinforce else 1
		_issue(q,"DEFEND",site,1 if site==0 else 0)
	elif q.site!=front or q.order=="RETREAT":
		_issue(q,"ATTACK",front,0)
	elif q.id==1 and now-q.advanced>=30:
		_issue(q,"FLANK" if q.entry==0 else "ATTACK",front,2 if q.entry==0 else 0)


func _advance(q: Dictionary, members: Array) -> void:
	var route: PackedVector3Array = q.route
	while q.cursor<route.size()-1:
		var p := route[q.cursor]
		var forward := p.direction_to(route[q.cursor+1])
		var arrived := 0
		for u: Fighter in members:
			if u.condition=="ready" and u!=_game.player and (p.distance_squared_to(u.position)<25 or (q.order!="FLANK" and (u.position-p).dot(forward)>=0)):
				arrived += 1
		if arrived==0:
			break
		q.cursor += 1


func _goal(q: Dictionary, u: Fighter, target: Vector3) -> Vector3:
	if q.order=="RETREAT" and not _marching.has(u.id):
		if q.rally.has(u.id):
			return q.rally[u.id]
		var fallback := Vector3.LEFT if q.side==0 else Vector3.RIGHT
		var best: Vector3 = u.position+fallback*10
		var distance := INF
		for p: Vector3 in _near_cover(u.position,32):
			var d := u.position.distance_squared_to(p)
			if d<distance and (p-u.position).dot(fallback)>=0:
				distance = d
				best = p
		q.rally[u.id] = _game.terrain.nearest(best)
		return q.rally[u.id]
	var route: PackedVector3Array = q.route
	var wing := float(u.slot%COLUMN)-2.0
	var offset := Vector3(SPACING if q.side==1 else -SPACING,0,wing*SPACING)
	if q.id%2==1:
		offset.x *= -1
	if q.side==0 and _marching.has(u.id):
		var gate: Vector3 = _zones[0].entries[0].pos
		if u.position.x < gate.x-0.5:
			return _game.terrain.nearest(gate+Vector3.BACK*offset.z)
	if q.side==1 and q.site==1 and u.slot%COLUMN>=3:
		target = _game.sites[1].points[1]
	var post: Vector3 = _game.terrain.nearest(target+offset)
	if post.distance_squared_to(target)>4*4:
		post = _game.terrain.nearest(target+offset*0.5)
	if q.side==1 and u.position.x>target.x:
		# A fresh defender can be east of the flag while the rest of the
		# squad is still following the west-to-east transfer route.
		if u.position.distance_squared_to(post)>40*40:
			for bend: Vector3 in _relief:
				if u.position.x>bend.x+3:
					return _game.terrain.nearest(bend+offset)
		return post
	# A late replacement follows the same bends, up to the squad cursor.
	# Nearest-point shortcuts can skip the southern town gate.
	var i := mini(_marching.get(u.id,q.cursor),q.cursor)
	while i<route.size()-1:
		var lateral := Vector3.UP.cross(route[i].direction_to(route[i+1]))
		var lane := wing*1.25 + (0.43 if q.id%2 else -0.43)
		var bend: Vector3 = _game.terrain.nearest(route[i]+lateral*lane)
		if i==q.cursor or u.position.distance_squared_to(bend)>2*2:
			return bend
		i += 1
		_marching[u.id] = i
	return post


func _sense(u: Fighter) -> void:
	var contacts := []
	_sensors[u.id] = contacts
	if u.condition!="ready":
		return
	var nearest := INF
	var threat := Vector3.ZERO
	var origin: Vector3 = _game.guns.mounted(u).get("pos",u.position)
	for v: Fighter in nearby(origin,_game.sight_range(u)):
		if v.side==u.side or not _game.visible_enemy(u,v):
			continue
		report(u,v)
		contacts.append({"id":v.id,"position":v.position,"condition":v.condition,
				"in_cover":v.braced,"suppression":v.suppression})
		var d := u.position.distance_squared_to(v.position)
		if d<nearest:
			nearest = d
			threat = v.position
	if nearest<INF and u!=_game.player and not _game.guns.mounted(u):
		_find_cover(u,threat)


func _snapshot(q: Dictionary, u: Fighter, enemies: Dictionary, goal: Vector3) -> Dictionary:
	var site: Dictionary = _game.sites[q.site]
	var inside: bool = u.condition=="ready" and _game.in_zone(site,u.position)
	var contacts: Array = _sensors[u.id]
	var visible := []
	for e in contacts:
		e.inside = _game.in_zone(site,e.position)
		visible.append(e.id)
		enemies[e.id] = e
	var axis := Vector3.LEFT if q.side==0 else Vector3.RIGHT
	var danger: bool = _game.danger(u)
	# The bridge mortar sits behind the capture line. Keep its crew on
	# station without counting them or pulling reserves out of another sector.
	var seat := Vector3.INF
	if q.order=="DEFEND" and not danger and _sector(u.position)==q.site:
		var assigned: Vector3 = _game.guns.assigned(u)
		if inside or u.position.distance_squared_to(assigned)<=40*40:
			seat = assigned
	return {"id":u.id,"slot":u.slot%COLUMN,"position":u.position,"condition":u.condition,"inside":inside,
			"manual":u==_game.player or seat.is_finite(),"goal":goal,"seat":seat,"danger":danger,
			"contacts":contacts,"visible":visible,"heard_from":u.heard_from,"heard_age":u.heard_age,
			"facing":-u.avatar.basis.z,"attack_axis":axis,"is_lookout":false,"braced":u.braced,
			"weapon":u.weapon,"ammo":u.ammo,"motion":u.motion,"heat":u.heat,"reloading":u.reload_left>0,
			"grenades":u.grenades,"grenade_cd":u.grenade_cd,"live_grenades":u.live_grenades,
			"smokes":u.smokes,"smoke_cd":u.smoke_cd,"flashes":u.flashes,"flash_cd":u.flash_cd,
			"casualty_age":u.casualty_age,"kits":u.kits,"aid_pos":null if danger else u.position,
			"suppressed_from":u.suppressed_from,"suppressed_age":u.suppressed_age,"suppression":u.suppression}


func _near_cover(point: Vector3, radius: float) -> Array[Vector3]:
	var lo := _cell(point-Vector3.ONE*radius)
	var hi := _cell(point+Vector3.ONE*radius)
	var places: Array[Vector3] = []
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for p: Vector3 in _cover_cells.get(Vector2i(x,z),[]):
				if p.distance_squared_to(point)<radius*radius:
					places.append(p)
	return places


# A crouch-height screen against the nearest immediate threat. Limit the
# rays per observer, reserve the other team's posts and share good cover.
func _find_cover(u: Fighter, threat: Vector3) -> void:
	if u.braced and u.suppression<0.35 and u.suppressed_age>=1.2:
		return
	var attempts := 0
	for p: Vector3 in _near_cover(u.position,5.5 if u.side==0 else 9.0):
		if _checked.has(p):
			continue
		_checked[p] = true
		if not _game.terrain.clear(threat+Vector3.UP*1.45,p+Vector3.UP*0.78):
			_safe.append(p)
			break
		attempts += 1
		if attempts==2:
			break


func _decide(q: Dictionary) -> void:
	var start: int = q.id*COLUMN
	var members: Array = _game.fighters.slice(start,start+COLUMN)
	if _game.elapsed>=q.review:
		var ready := 0
		for u: Fighter in members:
			ready += int(u.condition=="ready")
		_review(q,ready)
	_advance(q,members)
	var site: Dictionary = _game.sites[q.site]
	var entry: Dictionary = _zones[q.site].entries[q.entry]
	var objective: Vector3 = site.points[entry.capture_index]
	var soldiers := []
	var together := true
	var enemies := {}
	for u: Fighter in members:
		soldiers.append(_snapshot(q,u,enemies,_goal(q,u,objective)))
		if u.condition=="ready" and _sector(u.position)!=q.site:
			together = false
	var ages := {}
	# During staggered arrivals, each rifleman retains personal contacts.
	# Withhold shared positions until every active recipient is local.
	if together:
		for id in q.time:
			ages[id] = _game.elapsed-q.time[id]
	# The shared infantry brain also uses radius to settle at a post.
	# Each outside file stands one spacing forward and two to the side.
	var state := {"squad":soldiers,"enemies":enemies.values() if together else [],"last_seen":q.seen if together else {},"last_seen_age":ages,
			"attacking":q.side==0,"remaining":_game.remaining,"held":site.score,"radius":SPACING*sqrt(5.0),
			"objective":objective,"lookout_pos":Vector3.ZERO,"ruin_pos":Vector3.ZERO,"alarm":false,
			"covers":_game.terrain.covers,"safe_covers":_safe,"smokes":_game.thrower.active_smokes()}
	var intents: Dictionary = q.brain.decide(state)
	for u: Fighter in members:
		if u==_game.player or u.condition!="ready":
			continue
		var own: Dictionary = soldiers[u.slot%COLUMN]
		if _marching.has(u.id):
			if own.seat.is_finite() or (own.inside and (u.side==1 or _marching[u.id]>=q.route.size()-1)):
				_marching.erase(u.id)
			elif not own.contacts and not own.danger and own.heard_age>=CONTACT and u.suppressed_age>=CONTACT:
				# A distant squad's last contact cannot pin a fresh replacement.
				u.intent = {"move_target":own.goal,"stance":"stand","watch_target":own.goal}
				continue
		if own.seat.is_finite():
			u.intent = {"move_target":own.seat,"stance":"stand","fire_target":null,"watch_target":objective}
			continue
		var act: Dictionary = intents[u.id]
		var target: int = act.fire_target
		act.fire_target = _game.fighters[target] if target in own.visible else null
		if act.fire_target:
			u.fire_delay = maxf(u.fire_delay,clampf(act.get("delay",0.0),0,0.2))
		if act.has("suppress_id") and q.seen.has(act.suppress_id):
			act.suppress_point = q.seen[act.suppress_id]
		if not own.danger and q.order=="RETREAT":
			act.move_target = own.goal
			act.stance = "stand"
		if not own.contacts and own.heard_age>CONTACT and act.watch_target==u.position:
			if act.move_target.distance_squared_to(u.position)>1:
				act.watch_target = act.move_target
			else:
				var axis := Vector3.RIGHT if q.side==0 else Vector3.LEFT
				if q.bearing!=Vector3.ZERO and _sector(u.position)==q.site:
					axis = q.bearing
				var sector := axis.rotated(Vector3.UP,(own.slot-2)*0.55)
				act.watch_target = u.position+sector*16.0
		u.intent = act
