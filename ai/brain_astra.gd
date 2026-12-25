extends "res://ai/brain_base.gd"

# Kar, MP 40, scoped Kar, LMG. Beyond this range keep closing under fire.
const HOLD_RANGE := [23.0, 9.0, 45.0, 32.0]

func decide(state: Dictionary) -> Dictionary:
	var ready := []
	for unit in state.squad:
		if unit.condition == "ready" and not unit.manual:
			ready.append(unit)
	var order := _order(state)
	var controlling: bool = state.attacking == (state.held > 0)
	var urgent: bool = state.attacking and state.remaining < 30.0
	var medics := {} if urgent else _rescue(state.squad, ready)
	var intents := {}
	var reserved := []
	var volley := false
	for unit in ready:
		var slot: int = unit.slot
		var dest := _post(state, slot, unit.position, order)
		var target := _contact(unit, state.enemies)
		var distance: float = INF if not target else unit.position.distance_to(target.position)
		var fire: int = -1 if not target or unit.ammo <= 0 else target.id
		var stance := "stand"
		var peek := false
		var grenade = null
		var hold: bool = distance <= HOLD_RANGE[unit.weapon] and fire != -1
		var support: bool = state.remaining > 76 or unit.weapon == 3 or controlling
		var to_centre: float = unit.position.distance_to(state.objective)
		var danger := _dodge(unit.position, state.live_grenades)
		if unit.weapon == 1 and distance > 20.0:
			fire = -1
		if danger != unit.position:
			dest = danger
			fire = -1
		elif medics.has(unit.id):
			dest = medics[unit.id]
			fire = -1
		elif unit.braced and not urgent and (hold or unit.suppression >= 0.45 or
				(support and to_centre < 12.0 and not state.last_seen.is_empty())):
			dest = unit.position
			stance = "crouch"
			peek = unit.suppression < 0.8
		elif unit.suppression >= 0.45 and not urgent:
			dest = _cover(unit.position, state.covers, reserved)
			if unit.position.distance_to(dest) < 0.8:
				stance = "crouch"
		elif hold and (not urgent or to_centre <= state.radius):
			dest = unit.position
			stance = "prone" if unit.weapon == 3 else "crouch"
		elif order != "attack" and to_centre < state.radius - 1.0:
			# Once established, hold the square instead of crossing other soldiers for an exact post.
			dest = unit.position
			stance = "crouch"
		elif not urgent and ready.size() > 1 and _overwatch(slot, state, unit.position):
			dest = unit.position
		if fire >= 0 and not volley and unit.grenades > 0 and unit.grenade_cd <= 0.00001 and distance > 5.0 and distance <= 16.0:
			if (target.in_cover or distance <= 12.0) and not state.squad.any(func(ally):
					return ally.condition != "dead" and ally.position.distance_to(target.position) <= 4.0):
				grenade = target.position
				volley = true
		intents[unit.id] = {"move_target": dest, "stance": stance, "fire_target": fire, "order": order,
			"throw_target": grenade, "peek": peek}
	return intents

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

func _order(state: Dictionary) -> String:
	var margin := 0
	for unit in state.squad:
		if unit.condition == "ready" and unit.position.distance_to(state.objective) <= state.radius:
			margin += 1
	for enemy in state.enemies:
		if enemy.condition == "ready" and enemy.position.distance_to(state.objective) <= state.radius:
			margin -= 1
	if margin < 0 or (state.attacking and margin == 0):
		return "attack"
	if margin > 0 and state.enemies.is_empty() and not state.last_seen.is_empty():
		return "ambush"
	return "defend"

func _post(state: Dictionary, slot: int, pos: Vector3, order: String) -> Vector3:
	var side := -1.0 if state.attacking else 1.0
	var centre: Vector3 = state.objective
	# Split around the farmhouses. Clear the choke before turning in.
	if (pos.x - centre.x) * side > 9.0:
		var lane := -1.0 if slot < state.squad.size() / 2.0 else 1.0
		return centre + Vector3(side * 7.4, 0, lane * (1.0 + 0.88 * (slot % 3)))
	var rows := mini(state.squad.size(), 5)
	var depth := 0.25 if order == "attack" else 0.8
	return centre + Vector3(side * (depth + floorf(float(slot) / rows) * 1.05), 0, (slot % rows - (rows-1)*0.5) * 1.32)

func _overwatch(slot: int, state: Dictionary, pos: Vector3) -> bool:
	# Alternate bounds, keeping the door and the capture circle moving.
	var x := absf(pos.x - state.objective.x)
	return x > 19.0 and (slot + floori(state.remaining / 1.6)) % 2 == 1

func _contact(unit: Dictionary, enemies: Array) -> Dictionary:
	var best := {}
	var nearest := INF
	for enemy in enemies:
		if enemy.id not in unit.visible or enemy.condition != "ready":
			continue
		var distance: float = unit.position.distance_to(enemy.position)
		if distance < nearest:
			best = enemy
			nearest = distance
	return best

func _cover(pos: Vector3, covers: Array, reserved: Array) -> Vector3:
	var best := pos
	var nearest := 8.0
	for point: Vector3 in covers:
		var distance := pos.distance_to(point)
		if distance < nearest and point not in reserved:
			best = point
			nearest = distance
	reserved.append(best)
	return best

func _rescue(squad: Array, ready: Array) -> Dictionary:
	var medics := {}
	for casualty in squad:
		if casualty.condition != "down":
			continue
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
