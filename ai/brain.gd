extends "res://ai/brain_base.gd"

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
	var reserved: Array[Vector3] = []
	var volley := false
	for u in ready:
		var pos: Vector3 = u.position
		var role: String = Guns.GUNS[u.weapon].role
		var support := role in ["sniper", "lmg"]
		var pace := fmod((u.id + 1) * 0.618034, 1.0)
		var rush := _breach(state, u)
		var dest := _approach(state, u, role, ready.size(), rush) if state.attacking else _post(state, u.slot, order)
		rush = rush and dest.distance_to(state.objective) <= state.radius
		var target := _pick_target(u, state)
		var watch: Vector3 = target.position if target else pos
		if not target and village_guard and state.alarm and state.alarm_age < 8:
			watch = state.alarm_pos
		elif not target and state.attacking and support and state.get("lookout_pos") == Vector3.ZERO:
			watch = state.objective
		var distance := INF if not target else pos.distance_to(target.position)
		var elapsed := _reaction(u, target, state.remaining, pace)
		var fire := _fire(u, target, elapsed, pace, distance)
		var stance := "stand"
		var peek := false
		var danger := _dodge(pos, u.live_grenades)
		var pinned := _pinned(u, state)
		var engaged: bool = target or pinned or ((recent or (state.attacking and u.braced)) and pos.distance_to(state.objective) < 12)
		var post := _mirror_post(state, u)
		var garrison: bool = u.braced and pos.distance_to(post) < 0.85
		var hold: bool = pinned or (u.ammo > 0 and engaged and (u.braced or distance <= HOLD_RANGE[role]))
		if not hold:
			_arrived.erase(u.id)
		elif not _arrived.has(u.id):
			_arrived[u.id] = state.remaining
		var dwell: Vector2 = DWELL[role]
		var stay: bool = hold and _arrived[u.id] - state.remaining < lerpf(dwell.x, dwell.y, pace)
		var hold_mg: bool = hold and role == "lmg" and u.ammo > 0 and not u.braced and not rush
		if danger != pos:
			dest = danger
			fire = -1
		elif medics.has(u.id):
			var aid: Dictionary = medics[u.id]
			dest = aid.point
			stance = "crouch" if aid.close or u.braced else "stand"
			peek = aid.guard and u.braced and not target.is_empty()
			if not aid.guard:
				fire = -1
		elif scans.has(u.id):
			intents[u.id] = scans[u.id]
			continue
		elif (u.id == balcony and not u.is_lookout) or _sentry(state, u, target, pinned):
			var post_watch := _overwatch(state, u, target)
			dest = post_watch[0]
			watch = post_watch[1]
			peek = u.braced
		elif quiet and not target and not pinned:
			var patrol := _watch(state, u)
			dest = patrol[0]
			watch = patrol[1]
			peek = u.braced and pos.distance_to(dest) < 0.8
		elif post.is_finite() and not pinned:
			dest = pos if garrison else post
			watch = target.position if target else state.objective
			stance = "crouch" if garrison else "stand"
			peek = garrison
		elif pinned or u.id == guard or hold_mg or (stay and not rush):
			# Keep a clear shot. Only shift to nearby support until pinned.
			var cover := pos if u.braced and not pinned else _best_cover(u, state, reserved, pinned)
			if pos.distance_to(cover) >= 0.7:
				dest = cover
				_arrived.erase(u.id)
			else:
				stance = "prone" if not u.braced and (role == "lmg" or (pinned and state.attacking)) else "crouch"
				# After the first shock crawl out of an exposed lane under sustained fire.
				if stance != "prone" or support or stay or u.suppression < 0.35:
					dest = pos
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
		reserved.append(dest)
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
	if u.slot == 1 or (u.slot == 5 and state.squad.size() >= 6):
		var route: Array = state.patrol_points
		var patrol: Dictionary = _patrol.get_or_add(u.id, {"index": 0 if u.slot == 1 else 3, "until": INF})
		var point: Vector3 = route[patrol.index]
		if pos.distance_to(point) < 0.85:
			if patrol.until == INF:
				patrol.until = state.remaining - 1.6
			if state.remaining > patrol.until:
				return [pos, pos + Vector3.LEFT.rotated(Vector3.UP, sin(state.remaining * 0.8 + u.slot) * 1.35)]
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

func _pick_target(u: Dictionary, state: Dictionary) -> Dictionary:
	var best := {}
	var best_score := INF
	var sticky: int = _focus.get(u.id, {}).get("id", -1)
	for e in u.get("contacts", state.enemies):
		if e.condition != "ready" or e.id not in u.visible or e.get("blocked", false):
			continue
		var d: float = u.position.distance_to(e.position)
		var score := d - (3.0 if e.id == sticky else 0.0) - (5.0 if e.position.distance_to(state.objective) <= state.radius + 2.0 else 0.0)
		if score < best_score:
			best_score = score
			best = e
	return best

func _best_cover(u: Dictionary, state: Dictionary, reserved: Array[Vector3], pinned: bool) -> Vector3:
	var best: Vector3 = u.position
	var best_cost := INF
	var max_d := 9.0 if not state.attacking else 5.5
	if not pinned and Guns.GUNS[u.weapon].role in ["lmg", "sniper"]:
		max_d = 1.2
	for p: Vector3 in state.safe_covers:
		var d: float = u.position.distance_to(p)
		if d > max_d or reserved.any(func(post): return post.distance_squared_to(p) < 1.0):
			continue
		var cost := d + 0.25 * p.distance_to(state.objective)
		if u.suppressed_age <= 3.0 and u.suppressed_from != Vector3.ZERO:
			cost += 0.6 * (u.position.distance_to(u.suppressed_from) - p.distance_to(u.suppressed_from))
		if cost < best_cost:
			best_cost = cost
			best = p
	return best
