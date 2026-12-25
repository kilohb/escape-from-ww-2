extends "res://ai/brain_base.gd"

const Guns := preload("res://weapon_data.gd")
# Kar, MP 40, scoped Kar, LMG. Beyond this range keep closing under fire.
const HOLD_RANGE := [23.0, 9.0, 45.0, 32.0]
const DWELL := [Vector2(3, 5), Vector2(0.5, 1.5), Vector2(6, 10), Vector2(4, 7)]
var _focus := {}
var _arrived := {}

func decide(state: Dictionary) -> Dictionary:
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var recent: bool = state.last_seen_age.values().any(func(age): return age <= 3.0)
	var order := _order(state, recent)
	var medics := _rescue(state.squad, ready)
	var late: bool = state.attacking and state.remaining < 30 and state.held == 0
	var secured: bool = state.held > 0 and ready.filter(func(u): return u.position.distance_to(state.objective) <= state.radius).size() >= 2
	var guns := ready.filter(func(u): return u.weapon == 3 and u.ammo > 0 and u.id not in medics)
	var guard: int = -1
	if late and recent and ready.size() > 1:
		guard = guns[0].id if guns else ready[floori(state.remaining / 3.0) % ready.size()].id
	var intents := {}
	var reserved := []
	var volley := false
	for u in ready:
		var pos: Vector3 = u.position
		var w: int = u.weapon
		var pace := fmod((u.id + 1) * 0.618034, 1.0)
		var dest := _post(state, u.slot, pos, order)
		var target := _contact(u, state.enemies)
		var distance := INF if not target else pos.distance_to(target.position)
		var elapsed := _reaction(u.id, target, state.remaining, pace)
		var fire: int = target.id if target and u.ammo and elapsed > -0.2 else -1
		if (w == 1 and distance > 20) or (w == 2 and Guns.chance(w, distance, false, u.motion, u.heat, u.braced) < 0.35):
			fire = -1
		if w in [1, 3] and elapsed > 0 and fmod(elapsed, 0.78 + pace * 0.3) > (0.33 if w == 1 else 0.52):
			fire = -1
		var stance := "stand"
		var peek := false
		var grenade = null
		var danger := _dodge(pos, state.live_grenades)
		var pinned: bool = u.suppression >= 0.45 or u.suppressed_age < 0.65
		var engaged: bool = target or pinned or (recent and pos.distance_to(state.objective) < 12)
		var garrison: bool = not state.attacking and u.braced and not recent and state.held == 0 and pos.distance_to(state.objective) < 8
		var hold: bool = engaged and (u.braced or distance <= HOLD_RANGE[w])
		if not hold:
			_arrived.erase(u.id)
		elif not _arrived.has(u.id):
			_arrived[u.id] = state.remaining
		var dwell: Vector2 = DWELL[w]
		var stay: bool = hold and _arrived[u.id] - state.remaining < lerpf(dwell.x, dwell.y, pace)
		if danger != pos or medics.has(u.id):
			dest = danger if danger != pos else medics[u.id]
			fire = -1
		elif garrison or pinned or u.id == guard or (stay and not late):
			dest = pos
			if pinned or (w != 1 and not u.braced):
				dest = _cover(u, state.safe_covers, reserved)
			if pos.distance_to(dest) >= 0.7:
				_arrived.erase(u.id)
			else:
				stance = "prone" if w == 3 and not u.braced else "crouch"
				peek = engaged and u.braced and u.suppression < 0.8
		elif order != "attack" and pos.distance_to(state.objective) <= state.radius * (2 if secured else 1):
			dest = pos
			stance = "prone" if w == 3 and not u.braced else "crouch"
		elif w == 1 and recent and absf(pos.x) > state.radius:
			dest = state.objective + Vector3(0, 0, -3 if pos.z < 0 else 3)
		elif ready.size() > 1 and absf(pos.x - state.objective.x) > 19 and (u.slot + floori((state.remaining + pace * 0.75) / 1.6)) % 2:
			dest = pos
		if fire >= 0 and elapsed >= 0.35 and not volley and u.grenades > 0 and u.grenade_cd <= 0.00001 and distance > 5 and distance <= 16:
			if (target.in_cover or distance <= 12) and not state.squad.any(func(ally):
					return ally.condition != "dead" and ally.position.distance_to(target.position) <= 4.0):
				grenade = target.position
				volley = true
		intents[u.id] = {"move_target": dest, "stance": stance, "fire_target": fire, "order": order,
			"throw_target": grenade, "peek": peek, "delay": maxf(0, -elapsed)}
	return intents

func _reaction(id: int, target: Dictionary, time: float, pace: float) -> float:
	if not target:
		return 0
	var focus: Dictionary = _focus.get(id, {})
	if not focus or focus.id != target.id or focus.seen - time > 1.6:
		focus = {"id": target.id, "at": time - 0.25 - 0.3 * pace}
		_focus[id] = focus
	focus.seen = time
	return focus.at - time

func _dodge(pos: Vector3, live: Array) -> Vector3:
	var nearest := 4.7 # Allow one decision interval of travel before returning.
	var dest := pos
	for bomb: Vector3 in live:
		var away := pos - bomb
		away.y = 0
		if away.length() < nearest:
			nearest = away.length()
			dest = pos + (away.normalized() if nearest > 0.01 else Vector3.BACK) * 5.0
	return dest

func _order(state: Dictionary, recent: bool) -> String:
	var inside := func(u): return u.condition == "ready" and u.position.distance_to(state.objective) <= state.radius
	var margin: int = state.squad.filter(inside).size() - state.enemies.filter(inside).size()
	if margin < 0 or (state.attacking and margin == 0):
		return "attack"
	return "ambush" if margin > 0 and state.enemies.is_empty() and recent else "defend"

func _post(state: Dictionary, slot: int, pos: Vector3, order: String) -> Vector3:
	var side := -1.0 if state.attacking else 1.0
	var centre: Vector3 = state.objective
	if (pos.x - centre.x) * side > 9.0:
		var lane := -1.0 if slot < state.squad.size() / 2.0 else 1.0
		return centre + Vector3(side * 7.4, 0, lane * (1.0 + 0.88 * (slot % 3)))
	var columns := ceili(state.squad.size() / 5.0)
	var rows := ceili(float(state.squad.size()) / columns)
	var depth := 0.25 if order == "attack" else 0.8
	return centre + Vector3(side * (depth + (slot % columns) * 1.05), 0, (floorf(float(slot) / columns) - (rows-1)*0.5) * 1.32)

func _contact(unit: Dictionary, enemies: Array) -> Dictionary:
	var seen := enemies.filter(func(e): return e.condition == "ready" and e.id in unit.visible)
	for e in seen:
		if e.id == _focus.get(unit.id, {}).get("id", -1):
			return e
	return seen.reduce(func(a, b): return b if unit.position.distance_to(b.position) < unit.position.distance_to(a.position) else a) if seen else {}

func _cover(u: Dictionary, covers: Array, reserved: Array) -> Vector3:
	var best: Vector3 = u.position
	var nearest := 7.0 if u.weapon == 3 else 4.5
	for p: Vector3 in covers:
		var distance: float = u.position.distance_to(p)
		if u.suppressed_age <= 3:
			distance += 0.6 * (u.position.distance_to(u.suppressed_from) - p.distance_to(u.suppressed_from))
		if distance < nearest and p not in reserved:
			best = p
			nearest = distance
	reserved.append(best)
	return best

func _rescue(squad: Array, ready: Array) -> Dictionary:
	var medics := {}
	for casualty in squad.filter(func(u): return u.condition == "down"):
		var nearest := 10.0
		var medic := -1
		for unit in ready:
			var distance: float = unit.position.distance_to(casualty.position)
			if distance < nearest and unit.get("kits", 1) > 0 and not medics.has(unit.id):
				nearest = distance
				medic = unit.id
		if medic >= 0:
			medics[medic] = casualty.position
	return medics
