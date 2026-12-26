extends "res://ai/brain_base.gd"

# Beyond this range keep closing under fire.
const HOLD_RANGE := {"rifle": 23, "semi": 21, "smg": 9, "shotgun": 6, "sniper": 45, "lmg": 35, "pistol": 8}
const DWELL := {"rifle": Vector2(3, 5), "semi": Vector2(2.5, 4), "smg": Vector2(0.5, 1.5),
	"shotgun": Vector2(0.4, 1.0), "sniper": Vector2(6, 10), "lmg": Vector2(4, 7), "pistol": Vector2(1, 2)}
var _arrived := {}
var _patrol := {}

func decide(state: Dictionary) -> Dictionary:
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var recent: bool = state.last_seen_age.values().any(func(age): return age <= 3.0)
	var order := _order(state, recent)
	var late: bool = state.attacking and state.remaining < 28 and state.held == 0
	var medics := {} if late else _rescue(state, ready)
	var scans := _listen(ready, state, order, medics, recent)
	var secured: bool = state.held > 0 and ready.filter(func(u): return u.position.distance_to(state.objective) <= state.radius).size() >= 2
	var guns := ready.filter(func(u): return Guns.GUNS[u.weapon].role == "lmg" and u.ammo > 0 and u.id not in medics)
	var guard: int = -1
	if late and recent and ready.size() > 1 and guns and guns[0].braced:
		guard = guns[0].id
	var village_guard: bool = not state.attacking and state.get("lookout_pos", Vector3.ZERO) != Vector3.ZERO
	var balcony: int = guns[0].id if village_guard and guns and state.held == 0 else -1
	var quiet: bool = village_guard and not state.alarm
	var intents := {}
	var reserved := []
	var volley := false
	for u in ready:
		var pos: Vector3 = u.position
		var role: String = Guns.GUNS[u.weapon].role
		var close := role in ["smg", "shotgun", "pistol"]
		var pace := fmod((u.id + 1) * 0.618034, 1.0)
		var rush := _breach(state, u)
		var dest := _approach(state, u, role, ready.size(), rush) if state.attacking else _post(state, u.slot, order)
		rush = rush and dest.distance_to(state.objective) <= state.radius
		var target := _contact(u, u.get("contacts", state.enemies))
		var watch: Vector3 = state.alarm_pos if village_guard and state.alarm and state.alarm_age < 8 else pos
		if state.attacking and state.get("lookout_pos") == Vector3.ZERO and role in ["lmg", "sniper"]:
			watch = target.position if target else state.objective
		var distance := INF if not target else pos.distance_to(target.position)
		var elapsed := _reaction(u, target, state.remaining, pace, 0.25 + 0.30 * pace, 1.6)
		var fire := _fire(u, target, elapsed, pace, distance, HOLD_RANGE, 0.35)
		var stance := "stand"
		var peek := false
		var danger := _dodge(pos, state.live_grenades)
		var pinned := _pinned(u, state)
		var engaged: bool = target or pinned or ((recent or (state.attacking and u.braced)) and pos.distance_to(state.objective) < 12)
		var post := _mirror_post(state, u)
		var garrison: bool = u.braced and pos.distance_to(post) < 0.85
		var hold: bool = u.ammo > 0 and engaged and (u.braced or distance <= HOLD_RANGE[role])
		if not hold:
			_arrived.erase(u.id)
		elif not _arrived.has(u.id):
			_arrived[u.id] = state.remaining
		var dwell: Vector2 = DWELL[role]
		var stay: bool = hold and _arrived[u.id] - state.remaining < lerpf(dwell.x, dwell.y, pace)
		var hold_mg: bool = hold and role == "lmg" and not u.braced and not rush
		if danger != pos:
			dest = danger
			fire = -1
		elif medics.has(u.id) and not pinned:
			var aid: Dictionary = medics[u.id]
			dest = aid.point
			stance = "crouch" if aid.close or u.braced else "stand"
			peek = aid.guard and u.braced and not target.is_empty()
			if not aid.guard:
				fire = -1
		elif scans.has(u.id):
			intents[u.id] = scans[u.id]
			continue
		elif u.id == balcony and not u.is_lookout:
			dest = state.ruin_pos
			watch = target.position if target else state.objective
			peek = u.braced
		elif quiet and not target and not pinned:
			var patrol := _watch(state, u)
			dest = patrol[0]
			watch = patrol[1]
			peek = u.braced and pos.distance_to(dest) < 0.8
		elif village_guard and u.is_lookout and role == "sniper" and (not pinned or u.braced) and state.held == 0:
			dest = state.lookout_pos
			watch = target.position if target else _scan(u, state.remaining)
			peek = u.braced
		elif post.is_finite() and not pinned:
			dest = pos if garrison else post
			watch = target.position if target else state.objective
			stance = "crouch" if garrison else "stand"
			peek = garrison
		elif pinned or u.id == guard or hold_mg or (stay and not rush):
			dest = pos
			if pinned or (not close and not u.braced):
				# Keep a clear shot. Only shift to nearby support until pinned.
				dest = _cover(u, state.safe_covers, reserved, 1.2 if not pinned and role in ["lmg", "sniper"] else 4.5)
			if pos.distance_to(dest) >= 0.7:
				_arrived.erase(u.id)
			else:
				stance = "prone" if not u.braced and (role == "lmg" or (pinned and state.attacking)) else "crouch"
				peek = engaged and u.braced
				if peek and state.attacking and not target:
					watch = state.objective
		elif village_guard and not target and state.held == 0 and state.alarm_age < 8:
			var sector: Vector3 = state.attack_axis * (3.0 if u.slot % 2 else 1.5)
			dest = state.objective + sector + Vector3.UP.cross(state.attack_axis) * ((u.slot % 3) - 1) * 1.8
			if u.braced and pos.distance_to(dest) < 3:
				dest = pos
				peek = true
		elif order != "attack" and pos.distance_to(state.objective) <= state.radius * (2 if secured else 1):
			dest = pos
			stance = "prone" if role == "lmg" and not u.braced else "crouch"
			peek = u.braced and engaged
		if not Guns.can_fire(u.weapon, stance == "prone", u.braced):
			fire = -1
		intents[u.id] = {"move_target": dest, "watch_target": watch, "stance": stance, "fire_target": fire,
			"order": order, "throw_target": null, "peek": peek, "delay": maxf(0, -elapsed)}
		if danger == pos and u.id not in medics:
			if state.attacking and not rush and not pinned and ready.size() > 1 and dest != pos:
				_bound(state, u, pace, intents[u.id])
			volley = _prepare(state, u, target, elapsed, intents[u.id], volley)
	return intents

func _watch(state: Dictionary, u: Dictionary) -> Array[Vector3]:
	var pos: Vector3 = u.position
	if u.is_lookout:
		return [state.lookout_pos, _scan(u, state.remaining)]
	if u.slot == 1 or (u.slot == 5 and state.squad.size() >= 6):
		var route: Array = state.patrol_points
		var patrol: Dictionary = _patrol.get_or_add(u.id, {"index": 0 if u.slot == 1 else 3, "until": INF})
		var point: Vector3 = route[patrol.index]
		if pos.distance_to(point) < 0.85:
			if patrol.until == INF:
				patrol.until = state.remaining - 1.6
			if state.remaining > patrol.until:
				return [pos, _scan(u, state.remaining)]
			patrol.index = (patrol.index + 1) % route.size()
			patrol.until = INF
		return [route[patrol.index], pos]
	# The commander trades posts with the sniper. Guard the actual approach.
	return [pos, pos + state.objective.direction_to(pos)]

func _order(state: Dictionary, recent: bool) -> String:
	var inside := func(u): return u.condition == "ready" and u.position.distance_to(state.objective) <= state.radius
	var margin: int = state.squad.filter(inside).size() - state.enemies.filter(inside).size()
	if margin < 0 or (state.attacking and margin == 0):
		return "attack"
	return "ambush" if margin > 0 and state.enemies.is_empty() and recent else "defend"

func _post(state: Dictionary, slot: int, order: String) -> Vector3:
	var columns := ceili(state.squad.size() / 5.0)
	var rows := ceili(float(state.squad.size()) / columns)
	var depth := 0.25 if order == "attack" else 0.8
	return state.objective + Vector3(depth + (slot % columns) * 1.05, 0, (floorf(float(slot) / columns) - (rows-1)*0.5) * 1.32)

func _contact(unit: Dictionary, enemies: Array) -> Dictionary:
	var seen := enemies.filter(func(e): return e.condition == "ready" and e.id in unit.visible)
	for e in seen:
		if e.id == _focus.get(unit.id, {}).get("id", -1):
			return e
	return seen.reduce(func(a, b): return b if unit.position.distance_to(b.position) < unit.position.distance_to(a.position) else a) if seen else {}

func _cover(u: Dictionary, covers: Array, reserved: Array, nearest: float) -> Vector3:
	var best: Vector3 = u.position
	for p: Vector3 in covers:
		var distance: float = u.position.distance_to(p)
		if u.suppressed_age <= 3:
			distance += 0.6 * (u.position.distance_to(u.suppressed_from) - p.distance_to(u.suppressed_from))
		if distance < nearest and p not in reserved:
			best = p
			nearest = distance
	reserved.append(best)
	return best
