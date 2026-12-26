extends "res://ai/brain_base.gd"

const Guns := preload("res://weapon_data.gd")
# Beyond this range keep closing under fire.
const HOLD_RANGE := {"rifle": 23, "semi": 21, "smg": 9, "shotgun": 6, "sniper": 45, "lmg": 35, "pistol": 8}
const DWELL := {"rifle": Vector2(3, 5), "semi": Vector2(2.5, 4), "smg": Vector2(0.5, 1.5),
	"shotgun": Vector2(0.4, 1.0), "sniper": Vector2(6, 10), "lmg": Vector2(4, 7), "pistol": Vector2(1, 2)}
var _focus := {}
var _arrived := {}
var _patrol := {}
var _next_smoke := INF

func decide(state: Dictionary) -> Dictionary:
	var ready: Array = state.squad.filter(func(u): return u.condition == "ready" and not u.manual)
	var recent: bool = state.last_seen_age.values().any(func(age): return age <= 3.0)
	var order := _order(state, recent)
	var medics := _rescue(state.squad, ready)
	var late: bool = state.attacking and state.remaining < 30 and state.held == 0
	var secured: bool = state.held > 0 and ready.filter(func(u): return u.position.distance_to(state.objective) <= state.radius).size() >= 2
	var guns := ready.filter(func(u): return Guns.GUNS[u.weapon].role == "lmg" and u.ammo > 0 and u.id not in medics)
	var guard: int = -1
	if late and recent and ready.size() > 1:
		guard = guns[0].id if guns else ready[floori(state.remaining / 3.0) % ready.size()].id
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
		var axis: Vector3 = u.get("attack_axis", Vector3.LEFT) if state.attacking else Vector3.LEFT
		var flank := Vector3.UP.cross(axis)
		var dest := _post(state, u.slot, pos, order, axis, flank)
		var target := _contact(u, u.contacts if quiet else state.enemies)
		var watch: Vector3 = state.alarm_pos if village_guard and state.alarm and state.alarm_age < 8 else pos
		var distance := INF if not target else pos.distance_to(target.position)
		var elapsed := _reaction(u, target, state.remaining, pace)
		var fire: int = target.id if target and u.ammo and elapsed > -0.2 else -1
		if (close and distance > (12 if role == "shotgun" else 20)) or \
				(role == "sniper" and Guns.chance(u.weapon, distance, false, u.motion, u.heat, u.braced) < 0.35):
			fire = -1
		elif role == "smg" and fmod(elapsed, 0.78 + pace * 0.3) > 0.33:
			fire = -1
		elif role == "lmg" and fmod(elapsed, 1.0) >= 0.8:
			fire = -1
		var stance := "stand"
		var peek := false
		var grenade = null
		var danger := _dodge(pos, state.live_grenades)
		var pinned: bool = u.suppression >= 0.45 or u.suppressed_age < 0.65
		var engaged: bool = target or pinned or (recent and pos.distance_to(state.objective) < 12)
		var garrison: bool = not state.attacking and u.braced and not recent and state.held == 0 and pos.distance_to(state.objective) < 8
		var hold: bool = engaged and (u.braced or distance <= HOLD_RANGE[role])
		if not hold:
			_arrived.erase(u.id)
		elif not _arrived.has(u.id):
			_arrived[u.id] = state.remaining
		var dwell: Vector2 = DWELL[role]
		var stay: bool = hold and _arrived[u.id] - state.remaining < lerpf(dwell.x, dwell.y, pace)
		var hold_mg: bool = hold and role == "lmg" and not u.braced
		if danger != pos or medics.has(u.id):
			dest = danger if danger != pos else medics[u.id]
			fire = -1
		elif u.id == balcony and not u.is_lookout:
			dest = state.ruin_pos
			watch = state.objective
			peek = u.braced
		elif quiet and not target and not pinned:
			var post := _watch(state, u)
			dest = post[0]
			watch = post[1]
			peek = u.braced and pos.distance_to(dest) < 0.8
		elif village_guard and u.is_lookout and role == "sniper" and (not pinned or u.braced) and state.held == 0:
			dest = state.lookout_pos
			if target:
				watch = target.position
		elif (garrison and not village_guard) or pinned or u.id == guard or hold_mg or (stay and not late):
			dest = pos
			if pinned or (not close and not u.braced):
				# Keep a clear shot. Only shift to nearby support until pinned.
				dest = _cover(u, state.safe_covers, reserved, 1.2 if not pinned and role in ["lmg", "sniper"] else 4.5)
			if pos.distance_to(dest) >= 0.7:
				_arrived.erase(u.id)
			else:
				stance = "prone" if role == "lmg" and not u.braced else "crouch"
				peek = engaged and u.braced
		elif village_guard and not target and state.held == 0 and state.alarm_age < 8:
			var sector: Vector3 = state.attack_axis * (3.0 if u.slot % 2 else 1.5)
			dest = state.objective + sector + Vector3.UP.cross(state.attack_axis) * ((u.slot % 3) - 1) * 1.8
			if u.braced and pos.distance_to(dest) < 3:
				dest = pos
				peek = true
		elif order != "attack" and pos.distance_to(state.objective) <= state.radius * (2 if secured else 1):
			dest = pos
			stance = "prone" if role == "lmg" and not u.braced else "crouch"
		# Keep support with the lead pair until there is a threat to cover.
		elif recent and ready.size() > 1 and absf((pos - state.objective).dot(axis)) > 19 and (u.slot + floori((state.remaining + pace * 0.75) / 1.6)) % 2:
			dest = pos
		elif close and recent and absf(pos.dot(axis)) > state.radius:
			var width := 1.8 if role == "shotgun" else 3.0
			dest = state.objective + flank * (-width if pos.dot(flank) < 0 else width)
		if fire >= 0 and elapsed >= 0.35 and not volley and u.grenades > 0 and u.grenade_cd <= 0.00001 and distance > 5 and distance <= 16:
			if (target.in_cover or distance <= 12) and not state.squad.any(func(ally):
					return ally.condition != "dead" and ally.position.distance_to(target.position) <= 4.0):
				grenade = target.position
				volley = true
		var smoke = null
		if state.attacking and u.get("smokes", 0) and state.remaining <= _next_smoke and u.smoke_cd <= 0 and not u.reloading \
				and not grenade and danger == pos and u.id not in medics and distance > 14:
			var depth := pos.distance_to(state.objective)
			if depth > 14 and (depth < 35 or pinned):
				# Screen the flank before the squad rounds the farm.
				var screen := pos.move_toward(state.objective, minf(13, depth - 5))
				if not target or depth > 25:
					screen += flank * 6
				if not state.smokes.any(func(s): return screen.distance_to(s.position) < 8):
					smoke = screen
					_next_smoke = state.remaining - 6.0
		if not Guns.can_fire(u.weapon, stance == "prone", u.braced):
			fire = -1
		intents[u.id] = {"move_target": dest, "watch_target": watch, "stance": stance, "fire_target": fire,
			"order": order, "throw_target": grenade, "smoke_target": smoke, "peek": peek, "delay": maxf(0, -elapsed)}
	return intents

func _watch(state: Dictionary, u: Dictionary) -> Array[Vector3]:
	var pos: Vector3 = u.position
	if u.heard_age < 1.5:
		return [pos, u.heard_from]
	var scan := Vector3.LEFT.rotated(Vector3.UP, sin(state.remaining * 0.8 + u.slot) * 1.35)
	if u.is_lookout:
		return [state.lookout_pos, pos + scan]
	if u.slot == 1 or (u.slot == 5 and state.squad.size() >= 6):
		var route: Array = state.patrol_points
		var patrol: Dictionary = _patrol.get_or_add(u.id, {"index": 0 if u.slot == 1 else 3, "until": INF})
		var point: Vector3 = route[patrol.index]
		if pos.distance_to(point) < 0.85:
			if patrol.until == INF:
				patrol.until = state.remaining - 1.6
			if state.remaining > patrol.until:
				return [pos, pos + scan]
			patrol.index = (patrol.index + 1) % route.size()
			patrol.until = INF
		return [route[patrol.index], pos]
	var sector: Vector3 = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT][u.slot % 3]
	return [pos, pos + sector]

func _reaction(u: Dictionary, target: Dictionary, time: float, pace: float) -> float:
	if not target:
		return 0
	var focus: Dictionary = _focus.get_or_add(u.id, {})
	# A deployed gun has to reacquire when traversing to a different soldier.
	if not focus or focus.seen - time > 1.6 or (focus.id != target.id and Guns.GUNS[u.weapon].get("needs_support", false)):
		focus.at = time - 0.25 - 0.3 * pace
	focus.id = target.id
	focus.seen = time
	return focus.at - time

func _dodge(pos: Vector3, live: Array) -> Vector3:
	var nearest := 4.7 # Allow one decision interval of travel before returning.
	var dest := pos
	for bomb: Vector3 in live:
		var away := pos - bomb
		if absf(away.y) > 3.5:
			continue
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

func _post(state: Dictionary, slot: int, pos: Vector3, order: String, axis: Vector3, flank: Vector3) -> Vector3:
	var side := axis if state.attacking else -axis
	var centre: Vector3 = state.objective
	if (pos - centre).dot(side) > 9.0:
		var lane := -1.0 if slot < state.squad.size() / 2.0 else 1.0
		return centre + side * 7.4 + flank * lane * (1.0 + 0.88 * (slot % 3))
	var columns := ceili(state.squad.size() / 5.0)
	var rows := ceili(float(state.squad.size()) / columns)
	var depth := 0.25 if order == "attack" else 0.8
	return centre + side * (depth + (slot % columns) * 1.05) + flank * (floorf(float(slot) / columns) - (rows-1)*0.5) * 1.32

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
