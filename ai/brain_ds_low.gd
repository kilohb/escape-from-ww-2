extends "res://ai/brain_base.gd"

const Guns := preload("res://weapon_data.gd")
const FRAG := 15.7
const RANGE := [23.0, 9.0, 45.0, 32.0]
const DWELL := [3.0, 0.8, 7.0, 4.5]

var _focus := {}
var _pulse := {}
var _dwell := {}
var _track := {}
var _nade_next := {}
var _nade_last := {}
var _last_t := 999.0

func decide(state: Dictionary) -> Dictionary:
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var t: float = state.remaining
	if t > _last_t + 0.5:
		_focus.clear()
		_pulse.clear()
		_dwell.clear()
		_track.clear()
		_nade_next.clear()
		_nade_last.clear()
	_last_t = t
	_track_enemies(state)
	var recent: bool = state.last_seen_age.values().any(func(a): return a <= 2.8) or state.squad.any(func(u): return u.condition == "ready" and u.suppressed_age <= 3.0)
	var order: String = "attack" if state.attacking else ("ambush" if state.held > 0.0 and recent else "defend")
	var medics: Dictionary = {} if (state.attacking and recent and t >= 20.0) else _rescue(state.squad, ready, state.live_grenades)
	var used: Array = []
	var nades: int = 0
	var out := {}
	for u: Dictionary in ready:
		var id: int = u.id
		var pos: Vector3 = u.position
		var w: int = u.weapon
		var pace: float = fmod((id + 1) * 0.6180339, 1.0)
		var target: Dictionary = _target(u, state.enemies)
		var dist: float = 999.0 if target.is_empty() else pos.distance_to(target.position)
		var wait: float = _wait(id, target, t, pace)
		var entry: Vector3 = _entry(state, u.slot)
		var post: Vector3 = _grid(state, u.slot, 0.8, 1.05)
		var goal: Vector3 = entry if state.attacking else post
		var dest: Vector3 = pos
		if state.attacking:
			if pos.x < state.objective.x - 9.0:
				var half: float = -1.0 if u.slot < state.squad.size() / 2.0 else 1.0
				var close: bool = not target.is_empty() and (u.braced or dist <= RANGE[w])
				if close and _dwell_at(id, t) < DWELL[w] * (0.7 + 0.6 * pace):
					dest = pos
				elif absf(pos.x - state.objective.x) > 19.0 and (u.slot + floori((t + pace * 0.75) / 1.6)) % 2:
					dest = pos
				else:
					dest = state.objective + Vector3(-7.4, 0, half * (1.0 + 0.88 * (u.slot % 3)))
			else:
				dest = entry
		else:
			dest = post if pos.distance_to(post) >= 0.85 else pos
		var move: bool = dest.distance_to(pos) >= 0.15
		var danger: Vector3 = _danger(pos, state.live_grenades, goal, not state.attacking)
		var pinned: bool = u.suppression >= 0.55 or u.suppressed_age <= 0.55
		if danger != pos:
			dest = danger
			move = true
			medics.erase(id)
		elif medics.has(id):
			dest = medics[id]
			move = dest.distance_to(pos) >= 0.8
			if not move:
				dest = pos
		elif pinned and not move:
			var cover: Vector3 = _safe(pos, state.safe_covers, used, u.suppressed_from, u.suppressed_age, w)
			if cover != pos:
				dest = cover
				move = true
		var stance: String = "stand"
		var peek: bool = false
		if not move:
			dest = pos
			if u.braced:
				stance = "crouch"
				peek = (not target.is_empty() or recent) and u.suppression < 0.9
			elif w == 3:
				stance = "prone"
			else:
				stance = "stand"
		var burst: bool = _burst_ok(id, t, w, pace)
		var fire: int = -1
		var delay: float = 0.0
		var aim = null
		if not target.is_empty() and u.ammo > 0 and wait <= 0.2 and not medics.has(id):
			var ok: bool = false
			if w == 0:
				ok = dist <= 48.0
			elif w == 1:
				ok = dist <= 24.0
			elif w == 2:
				ok = dist <= 72.0 and u.motion < 0.7
			else:
				ok = dist <= 38.0 and not move and (u.braced or stance == "prone") and (u.motion < 0.85 or dist < 16.0)
			if (u.braced or burst) and ok:
				fire = target.id
				delay = clampf(wait, 0.0, 0.2)
			if nades == 0 and u.grenades > 0 and u.grenade_cd <= 0.00001 and dist > 5.0 and dist <= 15.6 and danger == pos:
				if (bool(target.get("in_cover", false)) or dist <= 12.0) and _due(_nade_next, id, t, 2.2) and _due(_nade_last, target.id, t, 1.7):
					var point: Vector3 = _aim(u, target, pos)
					if pos.distance_to(point) <= FRAG and not state.squad.any(func(a): return a.condition != "dead" and a.position.distance_to(point) <= 4.4):
						aim = point
						fire = -1
						delay = 0.0
						nades += 1
						_nade_next[id] = t - 2.2
						_nade_last[target.id] = t - 1.7
		out[id] = {"move_target": dest, "stance": stance, "fire_target": fire, "order": order,
			"throw_target": aim, "peek": peek, "delay": delay}
	return out

func _track_enemies(state: Dictionary) -> void:
	var t: float = state.remaining
	for e: Dictionary in state.enemies:
		if e.condition != "ready":
			continue
		var tr: Dictionary = _track.get(e.id, {})
		if tr.is_empty():
			tr = {"v": Vector3.ZERO}
		else:
			var dt: float = tr.t - t
			if dt > 0.05 and dt < 0.9:
				var v: Vector3 = (e.position - tr.p) / dt
				v.y = 0.0
				if v.length() < 7.0:
					tr.v = (tr.v as Vector3).lerp(v, 0.65)
		tr.p = e.position
		tr.t = t
		_track[e.id] = tr

func _grid(state: Dictionary, slot: int, x0: float, dx: float) -> Vector3:
	var n: int = state.squad.size()
	var cols: int = ceili(float(n) / 5.0)
	var rows: int = ceili(float(n) / cols)
	var col: int = slot % cols
	var row: int = floori(float(slot) / cols)
	var z: float = (row - (rows - 1) * 0.5) * 1.32
	return state.objective + Vector3(x0 + col * dx, 0, z)

func _entry(state: Dictionary, slot: int) -> Vector3:
	return _grid(state, slot, -0.25, -1.05)

func _target(u: Dictionary, enemies: Array) -> Dictionary:
	var pick: Dictionary = {}
	var prev: int = int(_focus.get(u.id, {}).get("enemy", -1))
	var best: float = INF
	for e: Dictionary in enemies:
		if e.condition != "ready" or e.id not in u.visible:
			continue
		if e.id == prev:
			return e
		var d: float = u.position.distance_to(e.position)
		if d < best:
			best = d
			pick = e
	return pick

func _wait(id: int, target: Dictionary, t: float, pace: float) -> float:
	if target.is_empty():
		return INF
	var f: Dictionary = _focus.get(id, {})
	if f.is_empty() or f.seen - t > 1.35:
		f = {"at": t - 0.24 - 0.38 * pace, "seen": t, "enemy": target.id}
		_focus[id] = f
	f.seen = t
	f.enemy = target.id
	return t - f.at

func _burst_ok(id: int, t: float, w: int, pace: float) -> bool:
	if w == 0 or w == 2:
		return true
	var win: float = (0.34 + 0.2 * pace) if w == 1 else (0.42 + 0.16 * pace)
	var gap: float = (0.42 + 0.4 * pace) if w == 1 else (0.32 + 0.28 * pace)
	var p: Array = _pulse.get(id, [])
	if p.is_empty():
		_pulse[id] = [t - win, t - win - gap]
		return true
	if t >= p[0]:
		return true
	if t <= p[1]:
		p[0] = t - win
		p[1] = t - win - gap
		return true
	return false

func _danger(pos: Vector3, live: Array, goal: Vector3, defend: bool) -> Vector3:
	var bomb := Vector3.ZERO
	var near: float = 5.1
	for b: Vector3 in live:
		var d: float = Vector2(pos.x - b.x, pos.z - b.z).length()
		if d < near:
			near = d
			bomb = b
	if near >= 5.1:
		return pos
	var away: Vector3 = pos - bomb
	away.y = 0.0
	var best: Vector3 = pos + (away.normalized() if away.length() > 0.01 else Vector3.BACK) * 4.8
	best.y = 0.0
	var best_cost: float = INF
	for k in 16:
		var ang: float = TAU * k / 16.0
		var cand: Vector3 = pos + Vector3(cos(ang), 0, sin(ang)) * 4.4
		var bd: float = Vector2(cand.x - bomb.x, cand.z - bomb.z).length()
		if bd < 4.7:
			continue
		var cost: float = cand.distance_to(goal) + (12.0 if defend and cand.length() > 4.0 else 0.0)
		if cost < best_cost:
			best_cost = cost
			best = cand
	return best

func _dwell_at(id: int, t: float) -> float:
	var d: Array = _dwell.get(id, [])
	if d.is_empty():
		_dwell[id] = [t]
		return 0.0
	return d[0] - t

func _safe(pos: Vector3, safe: Array, used: Array, threat: Vector3, age: float, w: int) -> Vector3:
	for c: Vector3 in safe:
		if pos.distance_to(c) < 0.8:
			used.append(c)
			return pos
	var best: Vector3 = pos
	var score: float = 4.8 if w == 3 else 4.0
	for c: Vector3 in safe:
		if c in used:
			continue
		var d: float = pos.distance_to(c)
		if age <= 3.0:
			d += 0.35 * maxf(0.0, 6.0 - c.distance_to(threat))
		if d < score:
			score = d
			best = c
	if best != pos:
		used.append(best)
	return best

func _aim(u: Dictionary, target: Dictionary, pos: Vector3) -> Vector3:
	var tp: Vector3 = target.position
	if bool(target.get("in_cover", false)):
		return tp + (pos - tp).normalized() * 0.35
	var v: Vector3 = _track.get(target.id, {}).get("v", Vector3.ZERO)
	var lead: Vector3 = v * (1.15 + 0.045 * pos.distance_to(tp))
	return tp + lead.limit_length(6.0)

func _due(d: Dictionary, id: int, t: float, gap: float) -> bool:
	return t <= d.get(id, 999.0) or is_equal_approx(float(d.get(id, -999.0)), t - gap)

func _rescue(squad: Array, ready: Array, live: Array) -> Dictionary:
	var out := {}
	for c: Dictionary in squad:
		if c.condition != "down":
			continue
		if live.any(func(b): return b.distance_to(c.position) < 4.8):
			continue
		var pick: int = -1
		var best: float = 8.5
		for u: Dictionary in ready:
			if u.kits <= 0 or out.has(u.id) or u.suppressed_age < 0.5:
				continue
			var d: float = u.position.distance_to(c.position)
			if d < best:
				best = d
				pick = u.id
		if pick >= 0:
			out[pick] = c.position
	return out
