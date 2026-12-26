extends "res://ai/brain_base.gd"
# DS High: independent squad brain — staggered human reactions, focused fire,
# role-aware bursts, staging cover, grenade clearing, bomb dodges and revives.
var _mem := {}
func decide(state: Dictionary) -> Dictionary:
	var now: float = 90.0 - state.remaining
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	if ready.is_empty(): return {}
	var foes: Dictionary = {}
	for e in state.enemies: foes[e.id] = e
	var focus: int = _focus(ready, state.enemies)
	var bombs: Array = state.live_grenades
	var village: bool = state.covers.size() == 14
	var total: int = state.squad.size()
	var lmg_slot: int = -1; var over_id: int = -1
	for r in ready:
		if r.weapon == 3:
			lmg_slot = r.slot
			if state.attacking and village: over_id = r.id
			break
	var medic: Dictionary = _rescue(state.squad, ready, -2 if state.attacking and not village else over_id)
	var out: Dictionary = {}
	for u in ready:
		var pos: Vector3 = u.position; var w: int = u.weapon; var mem: Dictionary = _mem.get_or_add(u.id, {})
		var pace: float = fposmod((u.id * 13 + u.slot * 7 + 3) * 0.6180339, 1.0)
		var goal: Vector3 = _post(state, u, total)
		var tid: int = _target(u, foes, focus)
		var tp: Vector3 = foes[tid].position if tid >= 0 else pos; var dist: float = pos.distance_to(tp) if tid >= 0 else INF
		var rt: float = _react(u, tid, now, pace, mem)
		var eng: bool = _eng(u, tid, dist, goal, rt, now)
		var over: bool = state.attacking and village and w == 3 and u.slot == lmg_slot
		var dest: Vector3 = goal; var stance: String = "stand"; var peek: bool = false; var fire: int = -1; var toss: Variant = null
		var danger: Vector3 = _dodge(pos, bombs, state.covers)
		if danger != pos: dest = danger
		elif medic.has(u.id): dest = medic[u.id]
		elif state.attacking:
			if over: dest = state.covers[8] if pos.distance_to(state.covers[8]) > 0.7 else pos
			else:
				var go: bool = mem.get("go", false)
				if not go:
					var stage: Vector3
					if village:
						stage = Vector3(-16.2, 0, clampf((u.slot - (total - 1) * 0.5) * 0.5, -2.2, 2.2))
						go = pos.distance_to(stage) <= 1.25 or pos.x >= -13.0
						if not go: dest = stage
					elif total == 5:
						stage = state.covers[[1, 5, 11, 3, 13][u.slot % 5]]
						dest = stage
						if pos.distance_to(stage) <= 1.0:
							if not mem.has("at"): mem.at = now
							go = now - mem.at >= 0.8 + 0.45 * pace + [0.25, 0.0, 0.15, 0.5, 0.3][w]
					else: go = true
					mem.go = go
				if go: dest = goal if pos.distance_to(goal) > 0.8 else pos
			if w == 3 and dest == pos and not u.braced: stance = "prone"
		else:
			if pos.distance_to(goal) <= 0.65:
				dest = pos
				if w == 3 and not u.braced: stance = "prone"
			else: dest = goal
		if danger == pos and not medic.has(u.id):
			if u.braced and dest.distance_to(pos) < 0.55 and not (over and w == 3):
				stance = "crouch"
				if tid >= 0: peek = true
			if eng and tid >= 0:
				fire = tid
				toss = _grenade(u, foes[tid], pos, dist, state, now, rt)
				if toss != null: fire = -1
				if not _burst_ok(w, now, pace): fire = -1
		var delay: float = clampf(rt - now, 0.0, 0.2) if fire >= 0 else 0.0
		out[u.id] = {"move_target": dest, "stance": stance, "fire_target": fire, "order": "attack" if state.attacking else "defend", "peek": peek, "throw_target": toss, "delay": delay}
	return out
func _post(state: Dictionary, u: Dictionary, n: int) -> Vector3:
	var c: Vector3 = state.objective
	if state.attacking:
		var cols: int = 2 if n <= 6 else 3
		var rows: int = ceili(float(n) / cols)
		return c + Vector3(-2.65 + (u.slot % cols) * 1.75, 0, (floori(float(u.slot) / cols) - (rows - 1) * 0.5) * 1.32)
	if state.covers.size() == 14 and n <= 5 and u.slot == 3: return c + Vector3(0.7, 0, 0.3)
	if state.covers.size() != 14 and n <= 5:
		return c + [Vector3(0, 0, -3.15), Vector3(2.8, 0, -2.0), Vector3(0.2, 0, 3.2), Vector3(3.4, 0, 0), Vector3(2.8, 0, 2.0)][u.slot]
	var ang: float = -PI * 0.5 + TAU * float(u.slot) / float(maxi(n, 1))
	return c + Vector3(cos(ang), 0, sin(ang)) * (3.15 if n <= 6 else 2.9)
func _focus(ready: Array, enemies: Array) -> int:
	var centroid: Vector3 = ready.reduce(func(a, u): return a + u.position, Vector3.ZERO) / maxi(ready.size(), 1)
	var best: int = -1; var best_score: float = -INF
	for e in enemies:
		if e.condition == "ready":
			var score: float = ready.filter(func(u): return e.id in u.visible).size() * 6.0 - centroid.distance_to(e.position) - 0.35 * e.position.distance_to(Vector3.ZERO)
			if score > best_score: best_score = score; best = e.id
	return best
func _target(u: Dictionary, foes: Dictionary, focus: int) -> int:
	var best: int = -1; var fallback: int = -1; var bd: float = INF; var fd: float = INF
	for e in foes.values():
		if e.id not in u.visible: continue
		var d: float = u.position.distance_to(e.position)
		if e.id == focus and e.condition != "down": return focus
		if e.condition == "down" and d < fd: fd = d; fallback = e.id
		elif e.condition != "down" and d < bd: bd = d; best = e.id
	return best if best >= 0 else fallback
func _react(u: Dictionary, tid: int, now: float, pace: float, mem: Dictionary) -> float:
	if tid < 0: return -INF
	if not mem.has("rt") or (mem.get("tid", -1) != tid and now - mem.get("seen", -99.0) > 1.6):
		mem.rt = now + 0.24 + 0.28 * pace + (0.12 if u.weapon == 2 else (0.07 if u.weapon in [0, 3] else 0.0))
	mem.tid = tid; mem.seen = now
	return mem.rt
func _eng(u: Dictionary, tid: int, dist: float, goal: Vector3, rt: float, now: float) -> bool:
	if tid < 0 or now < rt - 0.2: return false
	var w: int = u.weapon
	if w == 1: return dist <= 22.0
	if w == 0: return dist <= 33.0
	if w == 2: return dist <= 49.0 and u.motion < 0.8
	return dist <= 38.0 and (u.braced or (u.motion < 0.42 and u.position.distance_to(goal) < 0.9))
func _burst_ok(w: int, now: float, pace: float) -> bool:
	if w == 1: return fmod(now + pace * 1.1, 0.78 + 0.22 * pace) < 0.32 + 0.1 * pace
	if w == 3: return fmod(now + pace * 0.8, 0.95 + 0.25 * pace) < 0.5 + 0.18 * pace
	return true
func _grenade(u: Dictionary, e: Dictionary, pos: Vector3, dist: float, state: Dictionary, now: float, rt: float) -> Variant:
	if u.grenades <= 0 or u.grenade_cd > 0.00001 or now < rt + 0.25 or e.condition == "down": return null
	if dist < 5.8 or dist > 15.6 or (not e.in_cover and e.position.length() > state.radius + 4.0): return null
	for a in state.squad:
		if a.condition != "dead" and a.position.distance_to(e.position) <= 4.25: return null
	return e.position
func _dodge(pos: Vector3, bombs: Array, covers: Array) -> Vector3:
	var near: float = bombs.reduce(func(a, b): return minf(a, Vector2(pos.x - b.x, pos.z - b.z).length()), 5.0)
	if near >= 5.0: return pos
	var best: Vector3 = Vector3.INF; var best_d: float = 8.0
	for p: Vector3 in covers:
		var ok: bool = bombs.all(func(b): return Vector2(p.x - b.x, p.z - b.z).length() >= 4.35)
		var d: float = pos.distance_to(p)
		if ok and d < best_d: best_d = d; best = p
	if best.is_finite(): return best
	var away: Vector3 = Vector3.ZERO
	for b: Vector3 in bombs:
		var v: Vector3 = pos - b
		v.y = 0
		if v.length() < 6.2: away += v.normalized() / maxf(0.35, v.length())
	return pos + away.normalized() * 5.6 if away.length_squared() > 0.001 else pos
func _rescue(squad: Array, ready: Array, keep: int) -> Dictionary:
	var out: Dictionary = {}
	for c in squad:
		if c.condition != "down": continue
		var best: int = -1; var bd: float = 7.5
		for lmg_ok in [false, true]:
			for u in ready:
				if u.kits <= 0 or out.has(u.id) or u.id == keep or (u.weapon == 3 and (keep == -2 or not lmg_ok)) or (u.weapon != 3 and lmg_ok): continue
				var d: float = u.position.distance_to(c.position)
				if d < bd: bd = d; best = u.id
			if best >= 0: break
		if best >= 0: out[best] = c.position
	return out
