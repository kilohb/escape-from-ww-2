extends "res://ai/brain_astra.gd"

# Astra's squad plan, with local human timing, better cover choice and role bounds.
const READY_DELAY := [0.34, 0.0, 0.55, 0.42]
const PIN_THRESHOLD := 0.45
var _ready_at := {}
var _flanked := {}

func decide(state: Dictionary) -> Dictionary:
	var intents: Dictionary = super.decide(state)
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var medics: Dictionary = {} if state.attacking and state.remaining < 30.0 else _rescue(state.squad, ready)
	var reserved: Array = []
	for unit in ready:
		var it: Dictionary = intents[unit.id]
		var pos: Vector3 = unit.position
		var threat: Variant = _nearest_threat(unit, state)
		var bomb: bool = state.live_grenades.any(func(b): return b.distance_to(pos) < 4.7)
		if unit.suppression >= PIN_THRESHOLD and not bomb and not medics.has(unit.id):
			var shelter := _shelter(pos, state.covers, threat, reserved)
			it.move_target = shelter
			if shelter == pos:
				it.stance = "prone" if unit.weapon == 3 and not unit.braced else "crouch"
				it.peek = unit.braced and it.fire_target >= 0 and unit.suppression < 0.85
		if state.attacking and unit.weapon == 1 and it.fire_target < 0 and unit.suppression < PIN_THRESHOLD and not _flanked.has(unit.id) and not state.last_seen.is_empty() and state.remaining >= 30.0 and not bomb and not medics.has(unit.id):
			var spot := _flank_spot(unit, state)
			if spot.is_finite(): it.move_target = spot
		var moving: bool = it.move_target.distance_to(pos) > 0.42
		if moving:
			_ready_at.erase(unit.id)
			it.peek = false
			if unit.weapon != 1: it.fire_target = -1
		else:
			if not _ready_at.has(unit.id): _ready_at[unit.id] = state.remaining - READY_DELAY[unit.weapon]
			if state.remaining > _ready_at[unit.id] and not (unit.braced and it.peek): it.fire_target = -1
		intents[unit.id] = it
	return intents

func _shelter(pos: Vector3, covers: Array, threat: Variant, reserved: Array) -> Vector3:
	if covers.any(func(p): return pos.distance_to(p) < 0.7):
		reserved.append(covers.filter(func(p): return pos.distance_to(p) < 0.7)[0])
		return pos
	var best := pos
	var best_cost := INF
	for point: Vector3 in covers:
		if point in reserved or pos.distance_to(point) > 9.0: continue
		var cost: float = pos.distance_to(point) - (0.55 * clampf(point.distance_to(threat) - pos.distance_to(threat), -3.0, 5.0) if threat != null else 0.0)
		if cost < best_cost: best_cost = cost; best = point
	if best != pos: reserved.append(best)
	return best

func _nearest_threat(unit: Dictionary, state: Dictionary) -> Variant:
	var known: Array = state.enemies.filter(func(e): return e.condition == "ready").map(func(e): return e.position)
	if known.is_empty(): known = state.last_seen.values().filter(func(p): return p.distance_to(unit.position) < 24.0)
	return null if known.is_empty() else known.reduce(func(a: Vector3, b: Vector3) -> Vector3: return b if b.distance_to(unit.position) < a.distance_to(unit.position) else a)

func _flank_spot(unit: Dictionary, state: Dictionary) -> Vector3:
	var seen: Vector3 = state.last_seen.values().reduce(func(a, b): return b if b.distance_to(unit.position) < a.distance_to(unit.position) else a)
	if seen.distance_to(unit.position) > 20.0: return Vector3.INF
	var spot := seen + Vector3(0, 0, 3.0 if unit.slot % 2 == 0 else -3.0)
	if unit.position.distance_to(spot) < 0.9:
		_flanked[unit.id] = true
		return unit.position
	return spot
