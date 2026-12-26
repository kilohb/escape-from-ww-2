extends RefCounted

# One instance per squad per round. Called every 0.2 s with a read-only
# snapshot. Coordinates are world Vector3s (metres, Y up), time in seconds.
# No nodes, physics calls or shared combat state in a brain.
#
# state.squad: own soldiers in slot order, including casualties:
#   id: int (match-wide), slot: int (team index), position: Vector3,
#   manual, is_commander (slot 0), is_lookout, braced (low support), in_cover (crouched on it): bool,
#   grenades, flashes, smokes: int, grenade_cd (frag/flash), smoke_cd: float, reloading: bool,
#   casualty_age: seconds since down/death, INF while fit.
#   attack_axis: Vector3 (this soldier's lane for a split assault).
#   contacts: enemies seen personally, facing: horizontal unit Vector3.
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
# state.last_seen: enemy ID -> last observed position. Never a fire solution.
# state.last_seen_age: enemy ID -> seconds since the last shared sighting.
# state.covers: Array of known cover positions.
# state.safe_covers: Array[Vector3] screened at crouch height against current or recent threats (3 s).
# state.live_grenades: Array of Vector3 explosion points from touchdown to detonation.
# state.objective: centre, state.radius: float, state.remaining: float,
# state.attacking: bool, state.held: float. Hold a local majority for 15 s within 90 s.
#
# Return a Dictionary keyed by ready AI soldier ID. Each intent has:
#   move_target: Vector3 (own position to stop, preserve the Y of elevated posts)
#   stance: "stand" / "crouch" / "prone"
#   fire_target: int (one of that soldier's visible IDs, or -1 to hold fire)
#   delay: optional float, defer this shot by up to 0.2 s within the decision interval
#   order: "attack" / "defend" / "ambush"
#   throw_target, flash_target, smoke_target: optional Vector3 or null (one grenade per order)
#   peek: bool (hold exposed overwatch), watch_target: optional Vector3 while idle
# Approach a downed ally standing with fire_target = -1 to give aid.
func decide(_state: Dictionary) -> Dictionary:
	return {}

const Guns := preload("res://weapon_data.gd")
const Toss := preload("res://field_throw.gd")
var _focus := {}
var _listening := {}
var _next_smoke := INF

func _can_aim(u: Dictionary, distance: float, hold: Dictionary, min_scope: float) -> bool:
	var role: String = Guns.GUNS[u.weapon].role
	match role:
		"shotgun": return distance <= 12
		"smg", "pistol": return distance <= 20
		"semi", "rifle": return distance <= hold[role] or u.motion <= 0.5
		"sniper":
			if distance > 25 and u.motion > 0:
				return false
			return Guns.chance(u.weapon, distance, false, u.motion, u.heat, u.braced) >= min_scope
	return true

func _dodge(pos: Vector3, live: Array, nearest := 4.7, step := 5.0) -> Vector3:
	# Allow one decision interval of travel before returning.
	var dest := pos
	for bomb: Vector3 in live:
		var away := pos - bomb
		if absf(away.y) > Toss.FRAG_RADIUS:
			continue
		away.y = 0
		if away.length() < nearest:
			nearest = away.length()
			dest = pos + (away.normalized() if nearest > 0.01 else Vector3.BACK) * step
	return dest

func _pinned(u: Dictionary, state: Dictionary) -> bool:
	if not state.attacking:
		return u.suppression >= 0.42 or u.suppressed_age < 0.65
	return u.suppression >= 0.35 or u.suppressed_age < 1.2 or state.squad.any(func(a):
		return a.get("casualty_age", INF) < 3 and u.position.distance_squared_to(a.position) <= 100)

func _breach(state: Dictionary, u: Dictionary) -> bool:
	if not state.attacking:
		return false
	if state.remaining < 28:
		return true
	if u.position.distance_to(state.objective) > 15:
		return false
	return state.get("smokes", []).any(func(s): return s.position.distance_to(u.position) < 10) or \
		u.get("contacts", state.enemies).any(func(e): return e.condition != "ready" or e.get("suppression", 0) >= 0.65)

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
	if not rush and state.held == 0:
		if depth > 15:
			if not support:
				return obj + axis * (11 if lead else 13) + flank * wing * (12 if lead != reserve else 9)
			if ready < 4 or not u.ammo:
				return obj + axis * 11 + flank * wing * (5 if reserve else 2)
			var post := obj + axis * 18.5 + flank * (1 if reserve else -1) * (3 if role == "lmg" else 6)
			for cover: Vector3 in state.covers:
				if cover.distance_to(post) <= 1.4:
					return cover
			return post
		if depth > 8.5:
			if support:
				return obj + axis * 7 + flank * wing * (3.5 if reserve else 1.5)
			return obj + axis * (5.8 if lead else 8.2) + flank * wing * ((5 if lead else 6) + (2 if reserve else 0))
		if depth > state.radius and u.get("contacts", state.enemies).any(func(e): return e.condition == "ready" and e.in_cover):
			return u.position
	var row := -1.8 if lead else (1.8 if u.slot in [3, 4, 10, 11] else 0.0)
	return obj + axis * row + flank * wing * (2.8 if reserve else 1.2)

func _prepare(state: Dictionary, u: Dictionary, target: Dictionary, elapsed: float, intent: Dictionary, volley: bool) -> bool:
	var pos: Vector3 = u.position
	var d := pos.distance_to(target.position) if target else INF
	if not volley and target and d > 5 and d <= Toss.FRAG_RANGE and u.grenade_cd <= 0.00001:
		var flash: bool = u.get("flashes", 0) > 0 and d <= Toss.REACH.flash
		if (flash or u.grenades > 0) and (target.in_cover or d <= 12) and not state.squad.any(func(a):
				return a.condition != "dead" and not Toss.blast_safe(target.position - a.position, flash)):
			if flash and state.remaining >= 28 and not _pinned(u, state):
				intent.move_target = pos
				intent.watch_target = target.position
			if elapsed >= (0.1 if flash else 0.35):
				intent["flash_target" if flash else "throw_target"] = target.position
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

func _scan(u: Dictionary, time: float) -> Vector3:
	return u.position + Vector3.LEFT.rotated(Vector3.UP, sin(time * 0.8 + u.slot) * 1.35)

func _reaction(u: Dictionary, target: Dictionary, time: float, pace: float, normal: float, timeout: float) -> float:
	if not target:
		if _focus.has(u.id):
			_focus[u.id].id = -1
		return 0
	var f: Dictionary = _focus.get_or_add(u.id, {})
	var fresh: bool = not f or f.seen - time > timeout
	if fresh or f.id != target.id:
		var offset: Vector3 = target.position - u.position
		offset.y = 0
		# A deployed gun has to reacquire when traversing to a different soldier.
		if u.get("facing", offset.normalized()).dot(offset) < offset.length() * 0.5:
			f.at = time - 0.45 - 0.35 * pace
		elif fresh or Guns.GUNS[u.weapon].get("needs_support", false):
			f.at = time - normal
	f.id = target.id
	f.seen = time
	return f.at - time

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
