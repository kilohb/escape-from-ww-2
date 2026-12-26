extends "res://ai/brain_base.gd"

# ds_max — independent squad brain written directly on brain_base.
# Human tempo: per-soldier staggered reactions, role hold ranges and dwell,
# burst cadence, braced peek or prone fire, cover-clearing frags, dodge, rescue.

const Guns := preload("res://weapon_data.gd")
const HOLD := [25.0, 10.0, 44.0, 27.0] # Kar, MP40, scoped Kar, LMG
const DWELL := [Vector2(2.4, 4.4), Vector2(0.5, 1.1), Vector2(4.0, 6.5), Vector2(2.8, 5.0)]
const REACT := [Vector2(0.30, 0.62), Vector2(0.20, 0.42), Vector2(0.44, 0.80), Vector2(0.34, 0.64)]
const BURST := [0.0, 0.34, 0.0, 0.50]
const CYCLE := [0.0, 0.92, 0.0, 1.12]
# Prepared posts per slot: braced ground inside the village ring, rim of the
# mirror ring, and two overwatch spots per map for the scoped rifles.
const ATK_V := [
	Vector3(-2.75, 0, -1.75), Vector3(-2.25, 0, -2.25), Vector3(-3.25, 0, -2.0), Vector3(-2.5, 0, -2.75),
	Vector3(-16.96, 0, -4.67), Vector3(-3.5, 0, -1.5), Vector3(-2.25, 0, -3.0), Vector3(2.25, 0, 3.0),
	Vector3(-3.0, 0, -1.5), Vector3(-9.52, 0, 6.14)]
const DEF_V := [
	Vector3(-3.0, 0, -2.0), Vector3(2.25, 0, 3.0), Vector3(-3.25, 0, -1.5), Vector3(-2.5, 0, -3.0),
	Vector3(4.37, 0, 5.26), Vector3(-2.75, 0, -2.75), Vector3(-3.5, 0, -1.25), Vector3(-2.25, 0, -2.75),
	Vector3(-3.0, 0, -2.5), Vector3(2.5, 0, 3.0)]
const ATK_M := [
	Vector3(-2.75, 0, -1.75), Vector3(-1.25, 0, 1.5), Vector3(-3.0, 0, -1.25), Vector3(-2.0, 0, -3.0),
	Vector3(-17.0, 0, 10.0), Vector3(-1.75, 0, -2.25), Vector3(-1.0, 0, 0.5), Vector3(-2.25, 0, -2.75),
	Vector3(-2.0, 0, 3.0), Vector3(-24.0, 0, -3.8)]
const DEF_M := [
	Vector3(2.5, 0, 1.75), Vector3(1.25, 0, 0.75), Vector3(2.75, 0, -1.25), Vector3(2.25, 0, -3.0),
	Vector3(2.25, 0, 3.25), Vector3(1.25, 0, 2.25), Vector3(2.0, 0, 1.0), Vector3(1.5, 0, -2.5),
	Vector3(2.0, 0, 3.0), Vector3(1.5, 0, -1.75)]
const OVER_V := [Vector3(-16.96, 0, -4.67), Vector3(-9.52, 0, 6.14)]
const OVER_M := [Vector3(-17.0, 0, 10.0), Vector3(-24.0, 0, -3.8)]

var _focus := {}
var _arrived := {}
var _last_throw := -9.0

func decide(state: Dictionary) -> Dictionary:
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var now: float = 90.0 - state.remaining
	var mirror: bool = state.covers.size() > 20
	var seen := {}
	for e in state.enemies:
		if e.condition == "ready":
			seen[e.id] = e
	var recent := 99.0
	for age in state.last_seen_age.values():
		recent = minf(recent, age)
	var medics := {}
	for c in state.squad:
		if c.condition != "down":
			continue
		var bid := -1
		var bd := 9.0
		for u in ready:
			if u.kits > 0 and not medics.has(u.id):
				var d: float = u.position.distance_to(c.position)
				if d < bd:
					bd = d
					bid = u.id
		if bid >= 0:
			medics[bid] = c.position
	var inside_def := 0
	if not state.attacking:
		for u in ready:
			if u.position.length() <= state.radius:
				inside_def += 1
	var intents := {}
	var threw := false
	for u in ready:
		var pos: Vector3 = u.position
		var w: int = u.weapon
		var pace: float = fposmod(u.id * 0.6180339 + 0.271, 1.0)
		var f: Dictionary = _focus.get(u.id, {})
		var target := {}
		if not u.visible.is_empty():
			for id in u.visible:
				if seen.has(id) and (target.is_empty() or id == f.get("id", -1) or pos.distance_to(seen[id].position) < pos.distance_to(target.position)):
					target = seen[id]
		var elapsed := -9.0
		if not target.is_empty():
			var prior: float = f.get("seen", -99.0)
			if f.is_empty() or (f.get("id", -1) != target.id and now - prior > 1.0) or now - prior > 1.6:
				var rr: Vector2 = REACT[w]
				f = {"id": target.id, "at": now + lerpf(rr.x, rr.y, pace), "seen": now}
			else:
				if f.get("id", -1) != target.id:
					f.id = target.id
					f.at = maxf(f.at, now + 0.08 + 0.10 * pace)
				f.seen = now
			_focus[u.id] = f
			elapsed = now - f.at
		var dist: float = 999.0 if target.is_empty() else pos.distance_to(target.position)
		var posts: Array = (ATK_M if mirror else ATK_V) if state.attacking else (DEF_M if mirror else DEF_V)
		var post: Vector3 = posts[u.slot % posts.size()]
		if w == 2:
			post = (OVER_M if mirror else OVER_V)[0 if u.slot < 8 else 1]
		var at_post: bool = pos.distance_to(post) < 0.6
		# Defenders keep at least three bodies in the ring: the outside man fills in.
		if not state.attacking and inside_def < 3 and u.slot == 4 and not at_post:
			post = (DEF_M if mirror else DEF_V)[(u.slot + 3) % (DEF_M if mirror else DEF_V).size()]
		var dest := post
		var stance := "stand"
		var peek := false
		var fire := -1
		var delay := 0.0
		var throw_at = null
		var dng := Vector3.INF
		var dn := 5.8
		for g: Vector3 in state.live_grenades:
			var gd: float = Vector2(pos.x - g.x, pos.z - g.z).length()
			if gd < dn:
				dn = gd
				var av := Vector3(pos.x - g.x, 0, pos.z - g.z)
				dng = pos + (av.normalized() if av.length() > 0.01 else Vector3.RIGHT) * 6.2
		var mpt = medics.get(u.id, Vector3.INF)
		if dng != Vector3.INF:
			dest = dng
		elif mpt != Vector3.INF:
			dest = mpt
		else:
			var hold: bool = at_post
			if state.attacking:
				hold = at_post or (not target.is_empty() if w == 2 else dist <= HOLD[w])
			if hold:
				if not _arrived.has(u.id):
					_arrived[u.id] = now
			else:
				_arrived.erase(u.id)
			var stay: bool = hold and (at_post or now - _arrived.get(u.id, now) < lerpf(DWELL[w].x, DWELL[w].y, pace))
			if stay:
				dest = pos
				if u.braced:
					stance = "crouch"
					peek = (not target.is_empty() or recent < 1.0) and u.suppression < 0.9
				elif w != 1:
					stance = "prone"
			if stay and not target.is_empty() and u.ammo > 0 and elapsed >= -0.2:
				var allow := true
				if w == 1 and dist > 18.0:
					allow = false
				if w != 1 and u.motion > 0.45:
					allow = false
				if (w == 1 or w == 3) and not (u.braced and peek):
					allow = fmod(maxf(elapsed, 0.0) + pace * CYCLE[w], CYCLE[w]) < BURST[w]
				if allow:
					fire = target.id
					delay = maxf(0.0, -elapsed)
			if (stay or state.attacking) and not threw and not target.is_empty() and u.grenades > 0 and u.grenade_cd <= 0.00001 and now - _last_throw > 0.45 and elapsed >= 0.3 and dist >= 4.8 and dist <= 15.0 and (target.in_cover or dist <= 10.5) and _safe_spot(target.position, state.squad):
				throw_at = target.position
				_last_throw = now
				threw = true
				fire = -1
		intents[u.id] = {"move_target": dest, "stance": stance, "fire_target": fire,
			"order": "attack" if state.attacking else ("defend" if recent < 2.5 else "ambush"),
			"throw_target": throw_at, "peek": peek, "delay": delay}
	return intents

func _safe_spot(point: Vector3, squad: Array) -> bool:
	for a in squad:
		if a.condition != "dead" and a.position.distance_to(point) <= 4.25:
			return false
	return true
