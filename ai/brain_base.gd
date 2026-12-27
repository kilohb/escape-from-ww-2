extends RefCounted

# One instance per squad per round. Called every 0.2 s with a read-only
# snapshot. Coordinates are world Vector3s (metres, Y up), time in seconds.
# No nodes, physics calls or shared combat state in a brain.
#
# state.squad: own soldiers in slot order, including casualties:
#   id: int (match-wide), slot: int (team index), position: Vector3,
#   manual, is_commander (slot 0), is_lookout, braced (low support), in_cover (crouched on it): bool,
#   grenades, flashes, smokes: int, grenade_cd, flash_cd, smoke_cd: float, reloading: bool,
#   casualty_age: seconds since down/death, INF while fit.
#   aid_pos: Vector3, rescue rendezvous. Null while exposed to recent fire or moving manually.
#   attack_axis: Vector3 (this soldier's lane for a split assault).
#   live_grenades: Array[Vector3] noticed by this soldier, until detonation.
#   contacts: enemies seen personally, facing: horizontal unit Vector3.
#   contacts[].blocked: true if a prone-only gun cannot reach head or torso from here.
#   heard_from: last enemy gunshot origin within 22 m, heard_age: seconds or INF,
#   condition: ready/down/stun/dead, ammo, kits, vest, helmet: int,
#   weapon: int (index in WeaponData.GUNS), motion, heat: float [0, 1],
#   suppression: float [0, 1], visible: Array of enemy IDs in own sight.
#   suppressed_from: last near-shot origin (Vector3.ZERO if none), suppressed_age: seconds or INF.
# state.enemies: shared contacts with id, position, condition, suppression, in_cover (near low cover).
# Both sides share contacts after 1 s of continuous sight or a shot at the target.
# state.alarm: bool, alarm_pos: Vector3 (reported sighting), alarm_age: seconds or INF.
# state.attack_axis: approach for attackers, reported bearing or ZERO for defenders.
# state.lookout_pos, ruin_pos: Vector3 (ZERO on mirror), patrol_points: Array[Vector3].
# state.smokes: Array of active {position: Vector3, radius: float, remaining: float}.
# state.last_seen: enemy ID -> last observed position. Only blind suppression can use it.
# state.last_seen_age: enemy ID -> seconds since the last shared sighting.
# state.covers: Array of known cover positions.
# state.safe_covers: Array[Vector3] screened at crouch height against current or recent threats (3 s).
# state.objective: centre, state.radius: float, state.remaining: float,
# state.attacking: bool, state.held: float. Hold a local majority for 15 s within 120 s.
#
# Return a Dictionary keyed by ready AI soldier ID. Each intent has:
#   move_target: Vector3 (own position to stop, preserve the Y of elevated posts)
#   stance: "stand" / "crouch" / "prone"
#   fire_target: int (one of that soldier's visible IDs, or -1 to hold fire)
#   suppress_id: optional last sighting obscured by smoke, never a live target lock
#   delay: optional float, defer this shot by up to 0.2 s within the decision interval
#   order: "attack" / "defend" / "ambush"
#   throw_target, flash_target, smoke_target: optional Vector3 or null (one grenade per order)
#   peek: bool (hold exposed overwatch), watch_target: optional Vector3 while idle
# Set fire_target = -1 when the casualty reaches the rendezvous to give aid.
func decide(_state: Dictionary) -> Dictionary:
	return {}

# Beyond this range keep closing under fire.
const HOLD_RANGE := {"rifle": 23, "semi": 21, "smg": 9, "shotgun": 6, "sniper": 45, "lmg": 35, "pistol": 8}
const Guns := preload("res://weapon_data.gd")
const Toss := preload("res://field_throw.gd")
var _focus := {}
var _listening := {}
var _next_smoke := INF
var _next_frag := INF
var _watch_start := INF

func _can_aim(u: Dictionary, distance: float) -> bool:
	var role: String = Guns.GUNS[u.weapon].role
	match role:
		"shotgun": return distance <= 12
		"smg", "pistol": return distance <= 20
		"semi", "rifle": return distance <= HOLD_RANGE[role] or u.motion <= 0.5
		"sniper":
			if distance > 25 and u.motion > 0:
				return false
			return Guns.chance(u.weapon, distance, false, u.motion, u.heat, u.braced) >= 0.35
	return true

func _fire(u: Dictionary, target: Dictionary, elapsed: float, pace: float, distance: float) -> int:
	if not target or not u.ammo:
		return -1
	var gun: Dictionary = Guns.GUNS[u.weapon]
	var pause := 0.8 + 0.5 * pace
	if gun.automatic:
		var burst := 0.8 if gun.role == "lmg" else 0.45
		if fmod(elapsed, burst + pause) >= burst:
			return -1
	else:
		# Count real trigger pulls. A blocked shot must not start an observation pause.
		var f: Dictionary = _focus[u.id]
		if u.ammo < f.get("ammo", u.ammo):
			if gun.role in ["semi", "pistol"]:
				f.rounds = (f.get("rounds", 0) + 1) % (2 if pace < 0.5 else 3)
				if f.rounds:
					pause = 0.4
			else:
				pause = 0.9 + 0.6 * pace
			f.resume = f.poll - pause
		f.ammo = u.ammo
		f.poll = f.seen
		if f.seen > f.get("resume", INF) + 0.00001:
			return -1
	return target.id if elapsed > -0.2 and _can_aim(u, distance) else -1

func _dodge(pos: Vector3, live: Array) -> Vector3:
	# Allow one decision interval of travel before returning.
	var dest := pos
	var nearest := 4.7
	for bomb: Vector3 in live:
		var away := pos - bomb
		if absf(away.y) > Toss.FRAG_RADIUS:
			continue
		away.y = 0
		if away.length() < nearest:
			nearest = away.length()
			dest = pos + (away.normalized() if nearest > 0.01 else Vector3.BACK) * 5.0
	return dest

func _pinned(u: Dictionary, state: Dictionary) -> bool:
	if not state.attacking:
		return u.suppression >= 0.42 or u.suppressed_age < 0.65
	if state.remaining < 28:
		return u.suppression >= 0.65
	return u.suppression >= 0.35 or u.suppressed_age < 1.2 or state.squad.any(func(a):
		return a.get("casualty_age", INF) < 3 and u.position.distance_squared_to(a.position) <= 100)

func _breach(state: Dictionary, u: Dictionary) -> bool:
	if not state.attacking:
		return false
	if state.remaining < 28:
		return true
	var distance: float = u.position.distance_to(state.objective)
	if distance > 15:
		return false
	# Keep covering the evacuation instead of rushing through smoke alone.
	if state.squad.any(func(a):
			return a.condition == "down" and a.get("casualty_age", INF) < 8 and u.position.distance_squared_to(a.position) <= 100):
		return false
	return state.get("smokes", []).any(func(s):
		var near := Geometry3D.get_closest_point_to_segment(s.position, u.position, state.objective)
		return near != u.position and Toss.blocks(s, u.position, state.objective)) or \
		u.get("contacts", state.enemies).any(func(e): return e.condition != "ready" or e.get("suppression", 0) >= 0.65)

# Reserve separate sandbags beyond the gates. The slow gunner takes the near post last.
const MIRROR_POSTS := [Vector3(7,0,-6.5), Vector3(4,0,-5.5), Vector3(4,0,5.5),
	Vector3(7,0,2.5), Vector3(7,0,6.5), Vector3(7,0,-2.5)]

func _mirror_post(state: Dictionary, u: Dictionary) -> Vector3:
	if state.attacking or state.held > 0 or state.get("lookout_pos") != Vector3.ZERO or u.slot >= MIRROR_POSTS.size():
		return Vector3.INF
	return MIRROR_POSTS[u.slot]

# Pair each breacher with a rifle. Far and near posts are relative to that pair's approach.
func _approach(state: Dictionary, u: Dictionary, role: String, ready: int, rush: bool) -> Vector3:
	var axis: Vector3 = u.get("attack_axis", Vector3.LEFT)
	var flank := axis.cross(Vector3.UP)
	var obj: Vector3 = state.objective
	var depth := axis.dot(u.position - obj)
	var wing := 1 if u.slot in [0, 1, 4, 6, 7, 11] else -1
	var lead: bool = u.slot in [1, 2, 6, 8]
	var reserve: bool = u.slot >= 6
	var support: bool = u.slot != 0 and role in ["lmg", "sniper"]
	# Cover the two openings alongside the barn, even when the lead pair enters smoke.
	if support and state.get("lookout_pos") == Vector3.ZERO and depth > 8.5 and ready >= 4 and u.ammo and state.remaining >= 28 and state.held == 0:
		return obj + axis * (10 if reserve else 11.2) + flank * wing * (2.5 if role == "lmg" else 3.2)
	if not rush and state.held == 0:
		if depth > 15:
			if not support:
				return obj + axis * (11 if lead else 13) + flank * wing * (12 if lead != reserve else 9)
			# Once the lead pair closes, leave a blind post and support their lane.
			var blocked: bool = u.get("contacts", []).any(func(e): return e.get("blocked", false))
			if ready < 4 or not u.ammo or blocked or (u.visible.is_empty() and state.squad.any(func(a):
					return a.condition == "ready" and a.position.distance_to(obj) < 13)):
				return obj + axis * 11 + flank * wing * (8 if reserve else 5)
			var lane := 3.0 if role == "lmg" else 6.0
			if axis == Vector3.LEFT and not reserve:
				lane = 2.5 if role == "lmg" else 7.5 # Straddle the western copse.
			var post := obj + axis * 18.5 + flank * (1 if reserve else -1) * lane
			for cover: Vector3 in state.covers:
				if cover.distance_to(post) <= 1.4:
					return cover
			return post
		if depth > 8.5:
			if support:
				return obj + axis * 7 + flank * wing * (3.5 if reserve else 1.5)
			if not lead and state.get("lookout_pos") == Vector3.ZERO:
				return obj + axis * 7 + flank * wing * (2.5 if reserve else 6.5)
			return obj + axis * (5.8 if lead else 8.2) + flank * wing * ((5 if lead else 6) + (2 if reserve else 0))
		if depth > state.radius and u.get("contacts", state.enemies).any(func(e): return e.condition == "ready" and e.in_cover):
			return u.position
	var row := -1.8 if lead else (1.8 if u.slot in [3, 4, 10, 11] else 0.0)
	return obj + axis * row + flank * wing * (2.8 if reserve else 1.2)

func _safe(squad: Array, point: Vector3, flash: bool) -> bool:
	return not squad.any(func(a):
		return a.condition != "dead" and not Toss.blast_safe(point - a.position, flash, a.condition == "down"))

# After contact, one buddy covers while the other advances low. Break cover for the breach.
func _bound(state: Dictionary, u: Dictionary, pace: float, intent: Dictionary) -> void:
	if state.get("lookout_pos") == Vector3.ZERO and Guns.GUNS[u.weapon].role in ["lmg", "sniper"]:
		return
	var distance: float = u.position.distance_to(state.objective)
	var contact: bool = not state.last_seen_age.is_empty() or distance < 15
	if state.held > 0 or distance <= state.radius or (not contact and distance > 20):
		return
	intent.stance = "crouch"
	intent.peek = u.braced and not u.visible.is_empty()
	if contact and (u.slot + floori((state.remaining + pace * 0.75) / 1.6)) % 2:
		intent.move_target = u.position
		intent.peek = u.braced

func _break_smoke(state: Dictionary, u: Dictionary, intent: Dictionary) -> bool:
	if Guns.DEMO or state.remaining > _next_frag or u.get("reloading", false):
		return false
	for id in state.last_seen:
		if id in u.visible or state.last_seen_age[id] >= 3.0:
			continue
		var point: Vector3 = state.last_seen[id]
		for smoke in state.get("smokes", []):
			var eyes := Vector3.UP * 1.2
			if not Toss.blocks(smoke, u.position + eyes, point + eyes):
				continue
			var cut := Geometry3D.get_closest_point_to_segment(smoke.position, u.position, point)
			var cooled: bool = smoke.get("cut_at", INF) - smoke.remaining >= 5
			if cooled and u.grenades and u.grenade_cd <= 0 and u.position.distance_to(cut) <= Toss.FRAG_RANGE and _safe(state.squad, cut, false):
				intent.throw_target = cut
			elif u.ammo and u.position.distance_to(point) <= Guns.GUNS[u.weapon].max_range:
				intent.suppress_id = id
			else:
				continue
			intent.watch_target = point
			_next_frag = state.remaining - 2.2
			return true
	return false

func _prepare(state: Dictionary, u: Dictionary, target: Dictionary, elapsed: float, intent: Dictionary, volley: bool) -> bool:
	var pos: Vector3 = u.position
	var d := pos.distance_to(target.position) if target else INF
	if not target and not volley and state.get("smokes", []) and _break_smoke(state, u, intent):
		return true
	if not volley and u.get("flashes", 0) and u.get("flash_cd", 0) <= 0.00001:
		if d <= Toss.REACH.flash and (target.in_cover or d <= 12 or u.get("contacts", state.enemies).any(func(e):
				return e.id != target.id and e.condition == "ready" and e.position.distance_to(target.position) <= Toss.FLASH_RADIUS)):
			if elapsed >= 0.1 and _safe(state.squad, target.position, true):
				intent.flash_target = target.position
				return true
		elif not target:
			for id in state.last_seen:
				var point: Vector3 = state.last_seen[id]
				if state.last_seen_age[id] < 2.5 and id not in u.visible and pos.distance_to(point) <= Toss.REACH.flash and _safe(state.squad, point, true):
					intent.flash_target = point
					return true
	if not volley and d > 5 and d <= Toss.FRAG_RANGE and u.grenades and u.grenade_cd <= 0.00001 and elapsed >= 0.35:
		if state.remaining <= _next_frag and (target.in_cover or d <= 12) and _safe(state.squad, target.position, false):
			intent.throw_target = target.position
			_next_frag = state.remaining - 2.2 # Let the previous frag land and detonate.
			return true
	if state.attacking and u.get("smokes", 0) and state.remaining <= _next_smoke and u.smoke_cd <= 0 and not u.reloading and d > 14:
		var depth := pos.distance_to(state.objective)
		if depth > 14 and (depth < 30 or u.suppressed_age < 1.2):
			# Screen the thrower's lane, leaving the other flank free to cover it.
			var screen := pos.move_toward(state.objective, minf(13, depth - 5))
			var flank := Vector3.UP.cross(u.attack_axis)
			screen += flank * 4 * signf((pos - state.objective).dot(flank))
			if not state.smokes.any(func(s): return screen.distance_to(s.position) < 8):
				intent.smoke_target = screen
				_next_smoke = state.remaining - 6.0
	return volley

# Offsets from the west post. Keep the southern step clear of the ladder opening.
const TOWER_STEPS := [Vector3.ZERO, Vector3(0.4, 0, -1), Vector3(-0.08, 0, 1)]

func _sentry(state: Dictionary, u: Dictionary, target: Dictionary, pinned: bool) -> bool:
	return u.get("is_lookout", false) and state.held == 0 and (not pinned or u.braced) and \
		(Guns.GUNS[u.weapon].role == "sniper" or (not state.alarm and not target))

func _overwatch(state: Dictionary, u: Dictionary, target: Dictionary) -> Array[Vector3]:
	var watch: Vector3 = target.position if target else (state.alarm_pos if state.alarm else state.objective)
	if not u.is_lookout:
		var wall: Vector3 = state.ruin_pos
		var axis: Vector3 = state.attack_axis
		if state.alarm and absf(axis.z) > absf(axis.x):
			wall += Vector3(0.55, 0, -1.65) if axis.z < 0 else Vector3(0.45, 0, 1.7)
		return [wall, watch]
	var west: Vector3 = state.lookout_pos
	if u.position.y != west.y:
		_watch_start = INF
		return [west, watch]
	if target or (state.alarm and state.alarm_age < 8):
		_watch_start = INF
		return [u.position if u.position.x < west.x + 0.5 else west, watch]
	if _watch_start == INF:
		_watch_start = state.remaining
	var step: Vector3 = TOWER_STEPS[floori((_watch_start - state.remaining) / 4.2) % TOWER_STEPS.size()]
	return [west + step, west + Vector3(-6, 0, step.z * 18)]

func _reaction(u: Dictionary, target: Dictionary, time: float, pace: float) -> float:
	if not target:
		if _focus.has(u.id):
			_focus[u.id].id = -1
		return 0
	var f: Dictionary = _focus.get_or_add(u.id, {})
	var fresh: bool = not f or f.seen - time > 1.6
	if fresh or f.id != target.id:
		var offset: Vector3 = target.position - u.position
		offset.y = 0
		# A deployed gun has to reacquire when traversing to a different soldier.
		if u.get("facing", offset.normalized()).dot(offset) < offset.length() * 0.5:
			f.at = time - 0.45 - 0.35 * pace
		elif fresh or Guns.GUNS[u.weapon].get("needs_support", false):
			f.at = time - 0.25 - 0.30 * pace
	f.id = target.id
	f.seen = time
	return f.at - time

func _rescue(state: Dictionary, ready: Array) -> Dictionary:
	# Pair the closest available buddies first, regardless of squad slot order.
	var pairs := []
	for c in state.squad:
		if c.condition != "down" or c.get("aid_pos", c.position) == null:
			continue
		var point: Vector3 = c.get("aid_pos", c.position)
		if state.enemies.any(func(e): return e.condition == "ready" and e.position.distance_to(point) < 8.5):
			continue
		for u in ready:
			var d: float = u.position.distance_to(point)
			if d < 10.5 and u.kits > 0 and not _pinned(u, state):
				pairs.append({"medic": u.id, "patient": c.id, "position": c.position, "point": point, "distance": d})
	pairs.sort_custom(func(a, b): return a.distance < b.distance)
	var medics := {}
	var assigned := []
	for pair in pairs:
		if pair.medic in medics or pair.patient in assigned:
			continue
		assigned.append(pair.patient)
		var close: bool = pair.distance < 1.2
		medics[pair.medic] = {"point": pair.point, "close": close,
			"guard": close and pair.point.distance_to(pair.position) > 0.65}
	return medics

# One pause per burst. Only the nearest mobile listener leaves their post.
func _listen(ready: Array, state: Dictionary, order: String, medics: Dictionary, recent: bool) -> Dictionary:
	var scans := {}
	var time: float = state.remaining
	var scout := {}
	var nearest := INF
	for u in ready:
		if u.get("heard_age", INF) >= 2.2:
			_listening.erase(u.id)
			continue
		var age: float = _listening.get_or_add(u.id, time + u.heard_age) - time
		if age >= 2.2 or u.id in medics or _pinned(u, state) or u.contacts.any(func(e): return e.condition == "ready"):
			continue
		if not state.attacking and state.held == 0 and (u.is_lookout or (state.ruin_pos != Vector3.ZERO and Guns.GUNS[u.weapon].role == "lmg")):
			continue
		if state.attacking and (time < 28 or recent or state.held > 0 or u.position.distance_to(state.objective) <= 15):
			continue
		scans[u.id] = {"move_target": u.position, "watch_target": u.heard_from, "order": order, "fire_target": -1,
			"stance": "crouch" if age < 1 else "stand", "peek": age >= 1 and u.braced, "throw_target": null}
		if age < 1 or u.position.y > 0 or u.is_lookout or Guns.GUNS[u.weapon].role in ["lmg", "sniper"]:
			continue
		var d: float = u.position.distance_squared_to(u.heard_from)
		if d < nearest:
			nearest = d
			scout = scans[u.id]
	if scout:
		var point: Vector3 = scout.watch_target
		point.y = 0
		scout.move_target = scout.move_target.move_toward(point, 3.0)
	return scans
