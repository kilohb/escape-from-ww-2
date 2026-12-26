extends "res://ai/brain_base.gd"

const Guns := preload("res://weapon_data.gd")
const STOP_RANGE := {"rifle": 28, "semi": 23, "smg": 10, "shotgun": 7, "sniper": 45, "lmg": 35, "pistol": 8}
const DWELL := {"rifle": Vector2(2.8, 4.6), "semi": Vector2(2, 3.5), "smg": Vector2(0.4, 1.2),
	"shotgun": Vector2(0.3, 0.9), "sniper": Vector2(6, 9.5), "lmg": Vector2(4, 7), "pistol": Vector2(0.6, 1.6)}
var _focus := {}
var _hold_at := {}

func decide(state: Dictionary) -> Dictionary:
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var obj: Vector3 = state.objective
	var r: float = state.radius
	var recent: bool = state.last_seen_age.values().any(func(a): return a <= 3.5)
	var order := _order(state, ready, recent)
	var late: bool = state.attacking and state.held == 0 and state.remaining < 24.0
	var medics := {} if late else _rescue(state, ready)
	var in_ring: int = ready.filter(func(u): return u.position.distance_to(obj) <= r).size()
	var reserved: Array[Vector3] = []
	var intents := {}
	var tossed := false
	var balcony: Vector3 = state.get("ruin_pos", Vector3.ZERO) if not state.attacking and state.held == 0 else Vector3.ZERO
	for u in ready:
		var pos: Vector3 = u.position
		var role: String = Guns.GUNS[u.weapon].role
		var close := role in ["smg", "shotgun", "pistol"]
		var support := role in ["sniper", "lmg"]
		var pace := fmod((u.id + 3) * 0.618034, 1.0)
		var target := _pick_target(u, state)
		var dist := INF if not target else pos.distance_to(target.position)
		var elapsed := _react(u, target, state.remaining, pace)
		var fire: int = target.id if target and u.ammo > 0 and elapsed > -0.2 else -1
		if (close and dist > (12 if role == "shotgun" else 20)) or \
				(role == "sniper" and Guns.chance(u.weapon, dist, false, u.motion, u.heat, u.braced) < 0.30):
			fire = -1
		elif role == "smg" and fmod(elapsed, 0.78 + pace * 0.28) > 0.36:
			fire = -1
		elif role == "lmg" and fmod(elapsed, 1.0) >= 0.8:
			fire = -1
		var dest := _assign_move(u, state, order, in_ring, reserved, close)
		var stance := "stand"
		var peek := false
		var grenade = null
		var danger := _dodge(pos, state.live_grenades)
		var pinned: bool = u.suppression >= 0.42 or u.suppressed_age < 0.60
		var engaged: bool = not target.is_empty() or pinned or (recent and pos.distance_to(obj) < 13.0)
		var hold: bool = engaged and (u.braced or dist <= STOP_RANGE[role])
		if not hold:
			_hold_at.erase(u.id)
		elif not _hold_at.has(u.id):
			_hold_at[u.id] = state.remaining
		var dwell: Vector2 = DWELL[role]
		var stay: bool = hold and (_hold_at[u.id] - state.remaining) < lerpf(dwell.x, dwell.y, pace)
		var hold_mg: bool = hold and role == "lmg" and not u.braced
		var anchor: bool = (not state.attacking and u.braced and state.held == 0 and pos.distance_to(obj) < 10.0)
		var base_fire: bool = state.attacking and support and engaged and pos.distance_to(obj) < 28.0
		if danger != pos:
			dest = danger
			fire = -1
		elif medics.has(u.id):
			dest = medics[u.id]
			fire = -1
		elif u.get("is_lookout", false) and (not pinned or u.braced) and state.held == 0 and (role == "sniper" or (not state.alarm and not target)):
			dest = state.lookout_pos
		elif role == "lmg" and balcony != Vector3.ZERO and not u.is_lookout:
			dest = balcony
			balcony = Vector3.ZERO
			peek = u.braced
		elif anchor or pinned or hold_mg or (base_fire and not late) or (stay and not late):
			var c := pos if (u.braced or hold_mg) and not pinned else _best_cover(u, state, obj, reserved, pinned)
			if pos.distance_to(c) < 0.85:
				dest = pos
				stance = "prone" if role == "lmg" and not u.braced else "crouch"
				peek = engaged and u.braced and u.suppression < 0.82
			else:
				dest = c
		elif not target.is_empty() and (dist <= STOP_RANGE[role] or support) and (not late or pos.distance_to(obj) <= r):
			dest = pos
			stance = "prone" if role == "lmg" and not u.braced else "crouch"
			peek = u.braced and u.suppression < 0.82
		elif order != "attack" and pos.distance_to(obj) <= r * (1.9 if in_ring >= 2 else 1.0):
			dest = pos
			stance = "prone" if role == "lmg" and not u.braced else "crouch"
		if not tossed and danger == pos and not medics.has(u.id) and u.grenades > 0 and u.grenade_cd <= 0.0001:
			grenade = _pick_grenade(u, target, state, elapsed)
			tossed = grenade != null
		if not Guns.can_fire(u.weapon, stance == "prone", u.braced):
			fire = -1
		intents[u.id] = {"move_target": dest, "stance": stance, "fire_target": fire, "order": order,
			"throw_target": grenade, "peek": peek, "delay": maxf(0.0, -elapsed)}
	return intents

func _react(u: Dictionary, target: Dictionary, time: float, pace: float) -> float:
	if target.is_empty():
		return 0.0
	var f: Dictionary = _focus.get_or_add(u.id, {})
	if f.is_empty() or f.seen - time > 1.7 or (f.id != target.id and Guns.GUNS[u.weapon].get("needs_support", false)):
		f.at = time - (0.22 + 0.26 * pace)
	f.id = target.id
	f.seen = time
	return f.at - time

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
	for e in u.contacts if u.get("contacts") else state.enemies:
		if e.condition != "ready" or e.id not in u.visible:
			continue
		var d: float = u.position.distance_to(e.position)
		var score := d - (3.0 if e.id == sticky else 0.0) - (5.0 if e.position.distance_to(state.objective) <= state.radius + 2.0 else 0.0)
		if score < best_score:
			best_score = score
			best = e
	return best

func _assign_move(u: Dictionary, state: Dictionary, order: String, in_ring: int, reserved: Array[Vector3], close: bool) -> Vector3:
	var obj: Vector3 = state.objective
	var pos: Vector3 = u.position
	var side := -1.0 if state.attacking else 1.0
	if not state.attacking:
		if state.held > 0 and in_ring == 0:
			return obj + Vector3(0.4, 0, (u.slot % 3 - 1) * 1.1)
		if u.braced and pos.distance_to(obj) < 10.0:
			return pos
		var c := _best_cover(u, state, obj, reserved, false)
		if c != pos and c.distance_to(obj) <= 10.5 and pos.distance_to(c) <= 8.0:
			return c
		return obj + Vector3(0.8, 0, (u.slot % 3 - 1) * 1.2) if pos.distance_to(obj) > 5.0 else pos
	var lane := -1.0 if u.slot < state.squad.size() * 0.5 else 1.0
	if (pos.x - obj.x) * side > 9.0:
		return obj + Vector3(side * 7.4, 0, lane * (1.2 + 0.9 * (u.slot % 3)))
	if close and pos.distance_to(obj) > state.radius + 0.8:
		return obj + Vector3(-0.5, 0, lane * (1.3 if Guns.GUNS[u.weapon].role == "shotgun" else 2.2))
	if in_ring >= 2 and state.held > 0:
		var screen := _best_cover(u, state, obj, reserved, false)
		if screen != pos and screen.distance_to(obj) <= 9.5:
			return screen
	var cols := ceili(state.squad.size() / 5.0)
	var rows := ceili(float(state.squad.size()) / cols)
	var depth := 0.25 if order == "attack" else 0.8
	return obj + Vector3(side * (depth + (u.slot % cols) * 1.05), 0, (floorf(float(u.slot) / cols) - (rows - 1) * 0.5) * 1.28)

func _best_cover(u: Dictionary, state: Dictionary, anchor: Vector3, reserved: Array[Vector3], safe_only: bool) -> Vector3:
	var pool: Array = state.safe_covers if not state.safe_covers.is_empty() else ([] if safe_only else state.covers)
	var best: Vector3 = u.position
	var best_cost := INF
	var max_d := 9.0 if Guns.GUNS[u.weapon].role == "lmg" or not state.attacking else 5.5
	for p: Vector3 in pool:
		var d: float = u.position.distance_to(p)
		if d > max_d or p in reserved:
			continue
		var cost := d + 0.25 * p.distance_to(anchor)
		if u.suppressed_age <= 3.0 and u.suppressed_from != Vector3.ZERO:
			cost += 0.6 * (u.position.distance_to(u.suppressed_from) - p.distance_to(u.suppressed_from))
		if cost < best_cost:
			best_cost = cost
			best = p
	if best != u.position:
		reserved.append(best)
	return best

func _pick_grenade(u: Dictionary, target: Dictionary, state: Dictionary, elapsed: float) -> Variant:
	var candidates: Array[Vector3] = []
	if not target.is_empty() and elapsed >= 0.25 and (target.in_cover or u.position.distance_to(target.position) <= 13.0):
		candidates.append(target.position)
	for id in state.last_seen:
		if state.last_seen_age.get(id, 99.0) <= 3.5:
			candidates.append(state.last_seen[id])
	for pt in candidates:
		var d: float = u.position.distance_to(pt)
		if d < 5.5 or d > 15.5:
			continue
		if not state.squad.any(func(a): return a.condition != "dead" and a.position.distance_to(pt) <= 4.3):
			return pt
	return null

func _dodge(pos: Vector3, live: Array) -> Vector3:
	var best := pos
	var nearest := 4.8
	for b: Vector3 in live:
		var away := pos - b
		if absf(away.y) > 3.5:
			continue
		away.y = 0.0
		if away.length() < nearest:
			nearest = away.length()
			best = pos + (away.normalized() if nearest > 0.01 else Vector3.BACK) * 5.2
	return best

func _rescue(state: Dictionary, ready: Array) -> Dictionary:
	var medics := {}
	for c in state.squad.filter(func(u): return u.condition == "down"):
		if state.enemies.any(func(e): return e.condition == "ready" and e.position.distance_to(c.position) < 8.5):
			continue
		var best_d := 10.5
		var pick := -1
		for u in ready:
			var d: float = u.position.distance_to(c.position)
			if d < best_d and u.get("kits", 0) > 0 and u.suppression < 0.55 and not medics.has(u.id):
				best_d = d
				pick = u.id
		if pick >= 0:
			medics[pick] = c.position
	return medics
