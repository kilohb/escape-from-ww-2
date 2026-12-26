extends "res://ai/brain_base.gd"
# Tactical brain: braced-pocket defence, concealed main lane + flank attack,
# role overwatch, staggered reaction/bursts, cover grenades, multi-bomb dodge.
const RANGE := [46.0, 20.0, 60.0, 40.0]
const V_MAIN := [Vector3(-29.8, 0, 0.2), Vector3(-23.8, 0, -5.8), Vector3(-23.3, 0, -6.8), Vector3(-21.8, 0, -5.7), Vector3(-18.5, 0, -1.8), Vector3(-16.3, 0, -1.8), Vector3(-14.8, 0, -3.3), Vector3(-12.8, 0, -3.3), Vector3(-10.3, 0, -2.8), Vector3(-9.8, 0, -2.3), Vector3(-8.8, 0, -2.3), Vector3(-6.3, 0, 0.2), Vector3(-4.8, 0, 0.5), Vector3(-3.8, 0, 0.5)]
const V_SOUTH := [Vector3(-45.5, 0, 0.8), Vector3(-36.0, 0, 0.4), Vector3(-30.0, 0, 1.5), Vector3(-26.5, 0, 4.8), Vector3(-23.5, 0, 6.3), Vector3(-20.5, 0, 6.0), Vector3(-17.5, 0, 5.0), Vector3(-14.0, 0, 4.3), Vector3(-12.5, 0, 4.5), Vector3(-10.5, 0, 4.0), Vector3(-9.0, 0, 3.2), Vector3(-8.0, 0, 1.8), Vector3(-6.8, 0, 0.3), Vector3(-4.8, 0, -0.2), Vector3(-3.5, 0, 0.4)]
const M_MAIN := [Vector3(-28.0, 0, 0.2), Vector3(-19.3, 0, 0.2), Vector3(-12.3, 0, -6.8), Vector3(-11.3, 0, -6.8), Vector3(-8.8, 0, -4.3), Vector3(-8.8, 0, -3.3), Vector3(-6.3, 0, -0.8), Vector3(-3.8, 0, -0.8)]
const M_SOUTH := [Vector3(-28.0, 0, 2.5), Vector3(-25.8, 0, 8.7), Vector3(-23.8, 0, 10.7), Vector3(-19.8, 0, 10.7), Vector3(-15.8, 0, 13.2), Vector3(-12.8, 0, 14.2), Vector3(-11.3, 0, 13.5), Vector3(-10.8, 0, 11.0), Vector3(-10.8, 0, 9.2), Vector3(-9.3, 0, 7.7), Vector3(-9.3, 0, 5.2), Vector3(-8.8, 0, 3.5), Vector3(-8.5, 0, 2.8), Vector3(-6.3, 0, 0.7), Vector3(-3.8, 0, 0.7)]
const VD := [Vector3(-5, 0, 2.5), Vector3(-2.15, 0, -3.1), Vector3(-1.6, 0, 0), Vector3(2, 0, 3.06), Vector3(-16.96, 0, -4.67)]
const MD := [Vector3(7, 0, 2.5), Vector3(2, 0, -2.2), Vector3(7, 0, -6.5), Vector3(7, 0, -2.5), Vector3(7, 0, 6.5)]
var _rt := {}; var _wp := {}; var _hold := {}; var _go := {}; var _next_throw := 999.0

func decide(state: Dictionary) -> Dictionary:
	var T: float = state.remaining; var atk: bool = state.attacking; var vil: bool = state.covers.size() < 20; var all: int = state.squad.size()
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var En := {}; for e in state.enemies: En[e.id] = e
	var recent: bool = state.last_seen_age.values().any(func(a): return a <= 3.0)
	var ia: int = state.enemies.filter(func(e): return e.condition == "ready" and e.position.length_squared() <= state.radius * state.radius).size()
	var idef: int = ready.filter(func(u): return u.position.length_squared() <= state.radius * state.radius).size()
	var alarm: bool = ia > idef or state.held > 0.0 or T < 15.0
	var ord: String = "attack" if atk else "defend"
	var focus: int = _focus(state, ready); var intents := {}; var thrown := false
	for u in ready:
		var pos: Vector3 = u.position; var w: int = u.weapon
		var pace: float = fposmod((u.id + 1) * 0.618034 + u.slot * 0.173, 1.0)
		var target: Dictionary = _pick(u, En, focus)
		var tdist: float = INF if target.is_empty() else pos.distance_to(target.position)
		var at: float = _react(u.id, target, T, pace)
		var d: float = _trigger(w, pace, at - T) if not target.is_empty() and u.ammo > 0 and tdist <= RANGE[w] else -1.0
		var fire: int = target.id if d >= 0.0 else -1
		var delay: float = maxf(d, 0.0)
		if fire >= 0 and w != 1 and u.motion > (0.42 if w == 3 else 0.28): fire = -1
		var dest: Vector3 = pos; var stance := "stand"; var peek := false
		var main: bool = all <= 6 or not (u.slot in ([6, 7, 8] if vil else [6, 7, 8, 9]))
		var fa: float = (-PI / 2 if main else PI / 2) + (pace - 0.5) * 1.7
		var finalp: Vector3 = state.objective + Vector3(cos(fa) * 2.5, 0, sin(fa) * 2.5)
		if atk:
			if w in [2, 3]:
				var station: Vector3 = (Vector3(-19.4, 0, -4.35) if vil else Vector3(-24.0, 0, -3.8)) if w == 2 else ((Vector3(-18.84, 0, -5.33) if u.slot == 3 else Vector3(-4.35, 0, -4.22)) if vil else (Vector3(-7.0, 0, -6.5) if u.slot == 3 else Vector3(-7.0, 0, 6.5)))
				var pushing: bool = (T < 62.0 or state.held > 0.0) if w == 2 else (T < 63.0 or state.held > 0.0 or (not recent and T < 73.0))
				if pushing:
					if pos.distance_to(finalp) > 1.2: dest = finalp; stance = "stand"
					else: dest = pos; stance = "prone"
				elif pos.distance_to(station) > 0.8: dest = station; stance = "stand"
				else: dest = pos; stance = "crouch"; peek = true
			else:
				var rte: Array = (V_MAIN if main else V_SOUTH) if vil else (M_MAIN if main else M_SOUTH)
				if _hold.has(u.id) and T <= _hold[u.id]:
					_hold.erase(u.id); _go[u.id] = T - (0.55 + 0.7 * pace)
				var holding: bool = _hold.has(u.id) and T > _hold[u.id] and not target.is_empty() and target.condition == "ready"
				if not holding: _hold.erase(u.id)
				var in_pocket: bool = vil and main and u.slot == 1
				var goal: Vector3 = Vector3(-2.7, 0, -2.65) if in_pocket else finalp
				if holding or pos.distance_to(goal) < (0.7 if in_pocket else 1.2):
					dest = pos; stance = "crouch" if u.braced else "prone"; peek = u.braced
				elif not target.is_empty() and tdist <= (16.0 if w == 0 else 11.0) and T <= _go.get(u.id, T):
					_hold[u.id] = T - (0.8 + 1.2 * pace); dest = pos; stance = "crouch" if u.braced else "prone"; peek = u.braced
				else:
					dest = goal if _wp.get(u.id, 0) >= rte.size() else _next_wp(u, rte, pos); stance = "stand"
		else:
			var ex: float = (140.0 if vil else -20.0) + (70.0 if vil else 48.0) * (u.slot - 5)
			var post: Vector3 = ((VD if vil else MD)[u.slot] if u.slot < 5 else state.objective + Vector3(cos(deg_to_rad(ex)), 0, sin(deg_to_rad(ex))) * 2.9)
			if alarm and ((vil and u.slot == 0) or (not vil and u.slot in [0, 2])):
				post = Vector3(-2.7, 0, 0.6) if vil else (Vector3(2.2, 0, 2.2) if u.slot == 0 else Vector3(0.6, 0, 0.6))
			if pos.distance_to(post) > 0.55: dest = post; stance = "stand"
			else:
				dest = pos
				if u.braced: stance = "crouch"; peek = true
				else: stance = "prone"
		var esc: Vector3 = _bomb_escape(pos, state.live_grenades)
		if esc != pos:
			dest = esc; stance = "stand"; peek = false; _hold.erase(u.id)
			if w != 1: fire = -1
		if not thrown and u.grenades > 0 and u.grenade_cd <= 0.00001 and T <= _next_throw and not target.is_empty() and esc == pos:
			var gp: Variant = _frag(u, state, target)
			if gp != null:
				thrown = true; _next_throw = T - (0.55 + 0.35 * pace)
				intents[u.id] = {"move_target": dest, "stance": stance, "fire_target": -1, "order": ord, "throw_target": gp, "peek": false, "delay": 0.0}
				continue
		intents[u.id] = {"move_target": dest, "stance": stance, "fire_target": fire, "order": ord, "peek": peek, "delay": delay}
	return intents

func _next_wp(u: Dictionary, route: Array, pos: Vector3) -> Vector3:
	var i: int = _wp.get(u.id, 0)
	while i < route.size() and pos.distance_to(route[i]) <= 1.7: i += 1
	_wp[u.id] = i
	return pos if i >= route.size() else route[i]

func _react(id: int, target: Dictionary, T: float, pace: float) -> float:
	if target.is_empty(): return T
	var m: Dictionary = _rt.get(id, {})
	if m.is_empty() or m.last - T > 1.8: m = {"at": T - (0.2 + 0.45 * pace), "last": T}
	else: m.last = T
	_rt[id] = m
	return m.at

func _trigger(w: int, pace: float, el: float) -> float:
	if el < -0.2: return -1.0
	if el < 0.0: return -el
	if w == 0 or w == 2: return 0.0
	var win: Vector2 = Vector2(0.28 + 0.24 * pace, 0.55 + 0.45 * pace) if w == 1 else Vector2(0.46 + 0.34 * pace, 0.55 + 0.40 * pace)
	var cyc: float = win.x + win.y; var ph: float = fposmod(el + 0.25 * pace, cyc)
	if ph < win.x: return 0.0
	return cyc - ph if ph > cyc - 0.2 else -1.0

func _focus(state: Dictionary, ready: Array) -> int:
	var best := -1; var bs := -INF
	for e in state.enemies:
		if e.condition != "ready": continue
		var cnt := 0
		for u in ready:
			if e.id in u.visible: cnt += 1
		if cnt == 0: continue
		var sc: float = cnt * 2.0 + (2.5 if e.position.length_squared() <= state.radius * state.radius else 0.0) - e.position.distance_to(state.objective) * 0.08 + (0.35 if e.in_cover else 0.0)
		if sc > bs: bs = sc; best = e.id
	return best

func _pick(u: Dictionary, En: Dictionary, focus: int) -> Dictionary:
	var best := {}; var bs := -INF; var fallback := {}; var bf := INF
	for id in u.visible:
		var e: Dictionary = En.get(id, {})
		if e.is_empty(): continue
		if e.condition == "ready":
			var sc: float = -u.position.distance_to(e.position) + (6.0 if e.id == focus else 0.0) + (2.0 if e.position.length_squared() <= 16.0 else 0.0)
			if sc > bs: bs = sc; best = e
		elif e.condition == "down":
			var dd: float = u.position.distance_to(e.position)
			if dd < bf: bf = dd; fallback = e
	return best if not best.is_empty() else fallback

func _bomb_escape(pos: Vector3, live: Array) -> Vector3:
	if not live.any(func(b): return Vector2(pos.x - b.x, pos.z - b.z).length() < 5.1): return pos
	var best := pos; var bs := -1.0
	for i in 8:
		var p: Vector3 = pos + Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)) * 5.6
		p.x = clampf(p.x, -29.0, 29.0); p.z = clampf(p.z, -14.0, 14.0)
		var md := 99.0
		for b: Vector3 in live: md = minf(md, Vector2(p.x - b.x, p.z - b.z).length())
		if md > bs: bs = md; best = p
	return best

func _frag(u: Dictionary, state: Dictionary, target: Dictionary) -> Variant:
	var p: Vector3 = target.position
	var dd: float = u.position.distance_to(p)
	if dd < 5.1 or dd > 15.2: return null
	var cnt: int = state.enemies.filter(func(e): return e.condition == "ready" and e.position.distance_to(p) <= 2.8).size()
	if cnt < 2 and not target.in_cover and p.length() > state.radius: return null
	if state.squad.any(func(a): return a.id != u.id and a.condition != "dead" and a.position.distance_to(p) < 4.7): return null
	if state.live_grenades.any(func(b): return b.distance_to(p) < 4.0): return null
	return p
