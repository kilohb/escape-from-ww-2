extends "res://ai/brain_base.gd"

const STOP_RANGE := {"rifle": 28, "semi": 23, "smg": 10, "shotgun": 7, "sniper": 45, "lmg": 35, "pistol": 8}
const DWELL := {"rifle": Vector2(2.8, 4.6), "semi": Vector2(2, 3.5), "smg": Vector2(0.4, 1.2),
	"shotgun": Vector2(0.3, 0.9), "sniper": Vector2(6, 9.5), "lmg": Vector2(4, 7), "pistol": Vector2(0.6, 1.6)}
var _hold_at := {}

func decide(state: Dictionary) -> Dictionary:
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var obj: Vector3 = state.objective
	var r: float = state.radius
	var recent: bool = state.last_seen_age.values().any(func(a): return a <= 3.5)
	var order := _order(state, ready, recent)
	var late: bool = state.attacking and state.held == 0 and state.remaining < 28
	var medics := {} if late else _rescue(state, ready, true)
	var scans := _listen(ready, state, order, medics, recent)
	var in_ring: int = ready.filter(func(u): return u.position.distance_to(obj) <= r).size()
	var reserved: Array[Vector3] = []
	var intents := {}
	var tossed := false
	var balcony: Vector3 = state.get("ruin_pos", Vector3.ZERO) if not state.attacking and state.held == 0 else Vector3.ZERO
	for u in ready:
		var pos: Vector3 = u.position
		var role: String = Guns.GUNS[u.weapon].role
		var support := role in ["sniper", "lmg"]
		var pace := fmod((u.id + 3) * 0.618034, 1.0)
		var target := _pick_target(u, state)
		var dist := INF if not target else pos.distance_to(target.position)
		var elapsed := _reaction(u, target, state.remaining, pace, 0.22 + 0.26 * pace, 1.7)
		var fire := _fire(u, target, elapsed, pace, dist, STOP_RANGE, 0.30)
		var rush := _breach(state, u)
		var dest := _approach(state, u, role, ready.size(), rush) if state.attacking else pos
		rush = rush and dest.distance_to(obj) <= r
		var watch: Vector3 = target.position if target else pos
		if state.attacking and state.get("lookout_pos") == Vector3.ZERO and support and not target:
			watch = obj
		var stance := "stand"
		var peek := false
		var danger := _dodge(pos, state.live_grenades, 4.8, 5.2)
		var pinned := _pinned(u, state)
		var engaged: bool = not target.is_empty() or pinned or ((recent or (state.attacking and u.braced)) and pos.distance_to(obj) < 13.0)
		var hold: bool = pinned or (u.ammo > 0 and engaged and (u.braced or dist <= STOP_RANGE[role]))
		if not hold:
			_hold_at.erase(u.id)
		elif not _hold_at.has(u.id):
			_hold_at[u.id] = state.remaining
		var dwell: Vector2 = DWELL[role]
		var stay: bool = hold and (_hold_at[u.id] - state.remaining) < lerpf(dwell.x, dwell.y, pace)
		var hold_mg: bool = hold and role == "lmg" and u.ammo > 0 and not u.braced and not rush
		var post := _mirror_post(state, u)
		var anchor: bool = not state.attacking and u.braced and state.held == 0 and (
			pos.distance_to(post) < 0.85 or (state.get("lookout_pos", Vector3.ZERO) != Vector3.ZERO and pos.distance_to(obj) < 10))
		var base_fire: bool = state.attacking and support and target and u.ammo > 0 and pos.distance_to(obj) < 28.0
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
		elif u.get("is_lookout", false) and (not pinned or u.braced) and state.held == 0 and (role == "sniper" or (not state.alarm and not target)):
			dest = state.lookout_pos
			peek = u.braced
			if not target:
				watch = _scan(u, state.remaining)
		elif role == "lmg" and balcony != Vector3.ZERO and not u.is_lookout:
			dest = balcony
			balcony = Vector3.ZERO
			watch = target.position if target else obj
			peek = u.braced
		elif post.is_finite() and not anchor and not pinned:
			dest = post
		elif anchor or pinned or hold_mg or ((base_fire or stay) and not rush):
			var c := pos if (u.braced or hold_mg) and not pinned else _best_cover(u, state, reserved, pinned)
			if pos.distance_to(c) < 0.85:
				stance = "prone" if not u.braced and (role == "lmg" or (pinned and state.attacking)) else "crouch"
				# After the first shock crawl out of an exposed lane under sustained fire.
				if stance != "prone" or support or stay or u.suppression < 0.35:
					dest = pos
				peek = u.braced
				if peek and not target:
					watch = pos + obj.direction_to(pos) if anchor and state.get("lookout_pos", Vector3.ZERO) != Vector3.ZERO else obj
			else:
				dest = c
		elif order != "attack" and pos.distance_to(obj) <= r * (1.9 if in_ring >= 2 else 1.0):
			dest = pos
			stance = "prone" if role == "lmg" and not u.braced else "crouch"
			peek = u.braced and engaged
		elif not state.attacking:
			if state.held == 0:
				dest = _best_cover(u, state, reserved, false)
			if dest == pos:
				dest = obj + Vector3(0.8, 0, (u.slot % 3 - 1) * 1.2)
		reserved.append(dest)
		if not Guns.can_fire(u.weapon, stance == "prone", u.braced):
			fire = -1
		intents[u.id] = {"move_target": dest, "watch_target": watch, "stance": stance, "fire_target": fire, "order": order,
			"throw_target": null, "peek": peek, "delay": maxf(0.0, -elapsed)}
		if danger == pos and u.id not in medics:
			if state.attacking and not rush and not pinned and ready.size() > 1 and dest != pos:
				_bound(state, u, pace, intents[u.id])
			tossed = _prepare(state, u, target, elapsed, intents[u.id], tossed)
	return intents

func _order(state: Dictionary, ready: Array, recent: bool) -> String:
	var mine: int = ready.filter(func(u): return u.position.distance_to(state.objective) <= state.radius).size()
	var theirs: int = state.enemies.filter(func(e): return e.condition == "ready" and e.position.distance_to(state.objective) <= state.radius).size()
	if mine < theirs or (state.attacking and mine == theirs):
		return "attack"
	return "ambush" if state.enemies.is_empty() and recent else "defend"

func _pick_target(u: Dictionary, state: Dictionary) -> Dictionary:
	var best := {}
	var best_score := INF
	var sticky: int = _focus.get(u.id, {}).get("id", -1)
	for e in u.get("contacts", state.enemies):
		if e.condition != "ready" or e.id not in u.visible:
			continue
		var d: float = u.position.distance_to(e.position)
		var score := d - (3.0 if e.id == sticky else 0.0) - (5.0 if e.position.distance_to(state.objective) <= state.radius + 2.0 else 0.0)
		if score < best_score:
			best_score = score
			best = e
	return best

func _best_cover(u: Dictionary, state: Dictionary, reserved: Array[Vector3], safe_only: bool) -> Vector3:
	var pool: Array = state.safe_covers if not state.safe_covers.is_empty() else ([] if safe_only else state.covers)
	var best: Vector3 = u.position
	var best_cost := INF
	var max_d := 9.0 if Guns.GUNS[u.weapon].role == "lmg" or not state.attacking else 5.5
	for p: Vector3 in pool:
		var d: float = u.position.distance_to(p)
		var depth := p.distance_to(state.objective)
		# A defender can choose a post from spawn. Under fire only use nearby shelter.
		var too_far := d > max_d if state.attacking or safe_only else depth > 10
		if too_far or reserved.any(func(post): return post.distance_squared_to(p) < 1.0):
			continue
		var cost := d + 0.25 * depth
		if u.suppressed_age <= 3.0 and u.suppressed_from != Vector3.ZERO:
			cost += 0.6 * (u.position.distance_to(u.suppressed_from) - p.distance_to(u.suppressed_from))
		if cost < best_cost:
			best_cost = cost
			best = p
	return best
