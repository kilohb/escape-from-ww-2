extends Node3D

const Soldier := preload("res://field_unit.gd")
const KITS := ["medkit", "grenade", "flash"]
const HIT_MASK := Soldier.NPC | Soldier.PRONE
const AID_RADIUS := 2.2
var game
var level := 1
var difficulty := 1
var me: Soldier
var units: Array[Soldier] = []
var unseen: Array[RID] = []
var show_hitboxes := false
const NEAR_SIGHT := 3.8
var medic: Soldier
var exp := 0
var rp := 0
var notice := ""
var notice_left := 0.0
var kit := "medkit"
var equipped := false
var stock := {"medkit": 3, "grenade": 2, "flash": 2}
var progress := 0.0
var patients: Array[Soldier] = []
var aid_held := false
var medic_time := 0.0
var target_point := Vector3.ZERO
var thrower := preload("res://field_throw.gd").new()
var melee_pending := false
var started := false
var swing_left := 0.0
var toss_left := 0.0

func setup(controller, armor: int, mode: int) -> void:
	game = controller
	level = armor
	difficulty = mode
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(thrower)
	thrower.burst.connect(_burst)
	me = Soldier.new()
	add_child(me)
	me.position = game.player.position
	me.setup("player", level, game.avatar)
	# Each training station is reachable without firing a shot.
	_spawn("ally", Vector3(1.60, 0, 4.15), 0, -0.95, true)
	_spawn("enemy", Vector3(5.25, 0, 4.15), 0, 0.5, true)
	_spawn("enemy", Vector3(-3.25, 0, 3.65), 0, PI/2)
	_spawn("enemy", Vector3(2.9, 0, -4.4), 1, -PI/2)
	_spawn("enemy", Vector3(-8.5, 0, -4.3), 2, 0)
	medic = _spawn("medic", Vector3(-4.55, 0, 6.10), 1, -0.65)
	medic.avatar.item = "medkit"
	_spawn("ally", Vector3(1.50, 0, 2.45), 0, -1.25, true)
	# The northern patrol can be spotted from spawn with the two rifle sights.
	_spawn("enemy", Vector3(-3.8, 0, -14), 0, PI)
	_spawn("enemy", Vector3(2.8, 0, -32), 1, PI)
	_spawn("enemy", Vector3(-18.5, 0, -7.5), 0, -PI/2)
	_spawn("enemy", Vector3(19, 0, 9), 0, PI/2)
	me.sync_pose()

func _spawn(team: String, pos: Vector3, tier: int, yaw: float, injured := false) -> Soldier:
	var unit := Soldier.new()
	add_child(unit)
	unit.position = pos
	unit.setup(team, tier)
	unit.avatar.rotation.y = yaw
	units.append(unit)
	unit.died.connect(_on_death.bind(unit))
	if injured:
		unit.down(false)
		unit.grace = 0.0
	_pose(unit, 0.2)
	return unit

func _on_death(unit: Soldier) -> void:
	if unit.team == "enemy" and unit.player_credit:
		exp += 100
		say("擊殺   +100 EXP")

func say(text: String, duration := 1.65) -> void:
	notice = text
	notice_left = duration

func cancel_treatment() -> void:
	aid_held = false
	progress = 0
	game.avatar.treating = false

func equip(value: bool) -> void:
	if value or game.reload_time > 0 or game.sounds.cycle.time_left > 0:
		game.sounds.cancel_handling()
	cancel_treatment()
	equipped = value
	game.observing = false
	game.avatar.item = kit if value else ""
	game.reload_time = 0
	game.trigger = false
	game.tapped = false

func key_pressed(key: Key) -> void:
	if me.condition != "ready":
		return
	match key:
		KEY_3:
			equip(true)
		KEY_Q:
			kit = KITS[(KITS.find(kit) + 1) % KITS.size()]
			equip(true)
		KEY_V:
			melee_pending = true

func advance(dt: float, moving: bool) -> void:
	notice_left = maxf(0, notice_left - dt)
	if notice_left == 0:
		notice = ""
	started = started or moving or game.trigger or game.tapped or melee_pending
	if started:
		for unit in units:
			unit.tick(dt)
	me.tick(dt)
	swing_left = maxf(0, swing_left - dt)
	toss_left = maxf(0, toss_left - dt)
	me.avatar.swing = swing_left / 0.32
	me.avatar.toss = toss_left / 0.32
	if me.condition != "ready":
		equip(false)
		melee_pending = false

func interact(dt: float) -> void:
	me.position = game.player.position
	me.sync_pose()
	patients.clear()
	if me.condition != "ready":
		return
	for unit in units:
		if unit.condition == "down" and _reachable(unit, AID_RADIUS):
			patients.append(unit)
	if melee_pending:
		melee_pending = false
		if game.cooldown <= 0:
			_melee()
		return
	if not equipped:
		return
	var desired := _ground_aim()
	if kit != "medkit":
		target_point = thrower.landing(game.origin, desired)
	if not game.trigger and not game.tapped:
		cancel_treatment()
		return
	if stock[kit] == 0:
		if game.tapped:
			say("副手已用完　Q 切換")
		return
	if game.cooldown > 0:
		return
	if kit == "medkit":
		_treat(dt)
	elif game.tapped:
		thrower.launch(game.origin, desired, kit)
		stock[kit] -= 1
		toss_left = 0.32
		game.cooldown = 0.6

func _ground_aim() -> Vector3:
	var start: Vector3 = game.camera.project_ray_origin(game.mouse)
	var dir: Vector3 = game.camera.project_ray_normal(game.mouse)
	return start - dir * (start.y / dir.y)

func _clear(a: Vector3, b: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a, b, 1)
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func update_sight() -> void:
	# Hide enemy models and markers together. Blind fire still uses physical
	# colliders, while aiming feedback ignores anything the player cannot see.
	var forward: Vector3 = game.sight_direction()
	var boundary := cos(deg_to_rad(game.sight_angle() * 0.5))
	var eye: Vector3 = game.avatar.head_center()
	unseen.clear()
	for unit in units:
		if unit.team != "enemy":
			continue
		var delta: Vector3 = unit.position - game.player.position
		var distance := delta.length()
		var in_view: bool = distance <= NEAR_SIGHT or (
			distance <= game.sight_range() and delta.dot(forward) >= distance * boundary)
		unit.visible = in_view and (_clear(eye, unit.avatar.head_center()) or _clear(eye, unit.avatar.body_center()))
		if not unit.visible:
			unseen.append(unit.get_rid())

func _reachable(unit: Soldier, reach: float) -> bool:
	return me.position.distance_to(unit.position) <= reach and _clear(
		me.position + Vector3.UP * 0.65, unit.position + Vector3.UP * 0.65)

func _treat(dt: float) -> void:
	# A kit covers all reachable casualties around the player in one use.
	if game.tapped:
		aid_held = true
		if patients.is_empty():
			say("行近傷兵，再按住左鍵")
	if not aid_held or patients.is_empty():
		cancel_treatment()
		return
	game.avatar.treating = true
	progress += dt / 1.5
	if progress < 0.9999:
		return
	var friendly := 0
	for unit in patients:
		unit.revive()
		if unit.team != "enemy":
			friendly += 1
	stock.medkit -= 1
	exp += 50 * friendly
	rp += 25 * friendly
	var result := "救起友軍 × %d   +%d EXP   +%d RP" % [friendly, 50 * friendly, 25 * friendly] if friendly else ""
	if friendly < patients.size():
		result += "   敵軍恢復戰鬥！"
	say(result)
	patients.clear()
	cancel_treatment()

func _melee() -> void:
	equip(false)
	game.cooldown = 0.52
	swing_left = 0.32
	var forward: Vector3 = -game.avatar.basis.z
	var best: Soldier
	var best_angle := 0.48
	for unit in units:
		if unit.team != "enemy" or unit.condition == "dead" or not _reachable(unit, 1.95):
			continue
		var toward := me.position.direction_to(unit.position)
		if toward.dot(forward) > best_angle:
			best = unit
			best_angle = toward.dot(forward)
	if not best:
		say("近戰落空", 0.7)
		return
	var behind: bool = (-best.avatar.basis.z).dot(best.position.direction_to(me.position)) < -0.25
	var silent: bool = behind and not best.alert and best.condition == "ready"
	_strike(best, 125, false, silent)
	if silent:
		say("無聲擊殺   +100 EXP")

func _strike(unit: Soldier, amount: float, head: bool, silent := false) -> void:
	if unit.team != "enemy":
		return
	var result := unit.hit(amount, head, true, silent)
	if result == "":
		return
	game.hit_time = 0.18
	if unit.condition == "dead":
		if head:
			say("爆頭擊殺   +100 EXP")
	else:
		say(result, 0.95)
		_alert(unit)

func _alert(unit: Soldier) -> void:
	if not unit.alert and unit.team == "enemy" and unit.condition != "dead":
		unit.alert = true
		unit.fire_delay = [1.8, 1.3, 0.9][difficulty]

func gunshot(actual: Dictionary) -> void:
	if actual.collider is Soldier:
		var head: bool = actual.shape == 0
		var damage := (150 if head else 100) if game.weapon == 0 else (105 if head else 34)
		_strike(actual.collider, damage, head)
	_noise(me.position, 11.0)

func _noise(source: Vector3, reach: float) -> void:
	for unit in units:
		if source.distance_to(unit.position) <= reach:
			_alert(unit)

func _burst(point: Vector3, kind: String) -> void:
	var flash := kind == "flash"
	_noise(point, 12.0)
	for unit in units + [me]:
		if unit.team not in ["player", "enemy"] or unit.condition == "dead":
			continue
		if point.distance_to(unit.position) > (4.1 if flash else 3.2):
			continue
		if not _clear(point, unit.avatar.body_center()):
			continue
		if flash:
			unit.stun(2.5)
		elif unit == me:
			me.hit(175 * _incoming(), false, false)
		else:
			_strike(unit, 200, false)

func _incoming() -> float:
	return 0.6 if difficulty == 0 else 1.0

func _pose(unit: Soldier, dt: float) -> void:
	unit.avatar.update_pose(dt, unit.avatar.basis.inverse() * unit.velocity,
		false, false, unit.muzzle_kick, false)
	unit.sync_pose()

func act(dt: float) -> void:
	for unit in units:
		if unit == medic:
			_rescue(dt)
		elif unit.team == "enemy" and unit.condition == "ready" and started and me.condition == "ready":
			_guard(unit)
		_pose(unit, dt)

func _guard(unit: Soldier) -> void:
	var delta := me.position - unit.position
	var distance := delta.length()
	if distance > 13.0 or distance < 0.01:
		return
	var eye: Vector3 = unit.avatar.head_center()
	var face: Vector3 = me.avatar.head_center()
	if not unit.alert:
		var facing: Vector3 = -unit.avatar.basis.z
		if distance > (4.0 if game.crouching else 7.0) or facing.dot(delta.normalized()) < 0.48:
			return
		if not _clear(eye, face):
			return
		_alert(unit)
	if not _clear(eye, face):
		return
	unit.avatar.rotation.y = atan2(-delta.x, -delta.z)
	if unit.fire_delay > 0:
		return
	unit.fire_delay = [2.5, 2.1, 1.7][difficulty]
	unit.muzzle_kick = 1
	var start: Vector3 = unit.position + Vector3.UP * unit.avatar.STANDING_BORE
	var aim: Vector3 = face if game.rng.randf() < 0.12 else me.avatar.body_center()
	var error: float = [0.105, 0.065, 0.045][difficulty] * distance
	aim += Vector3(game.rng.randf_range(-error, error), game.rng.randf_range(-error, error),
		game.rng.randf_range(-error, error))
	var end := start + start.direction_to(aim) * (distance + 1.5)
	var query := PhysicsRayQueryParameters3D.create(start, end, 1 | Soldier.PLAYER)
	query.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var impact: Vector3 = hit.get("position", end)
	game.sounds.enemy_fire(start)
	game._tracer(start if unit.visible else impact.move_toward(start, 2.0), impact)
	if hit.get("collider") and hit.collider.collision_layer == 1:
		game._sparks(impact, false)
	if hit.get("collider") == me:
		var head: bool = hit.shape == 0
		var result := me.hit((150 if head else 100) * _incoming(), head, false)
		say("中彈　" + result, 0.9)

func _rescue(dt: float) -> void:
	medic.velocity = Vector3.ZERO
	medic.avatar.treating = false
	var distance := medic.position.distance_to(me.position)
	if me.condition != "down" or distance > 6.0 or not _clear(
			medic.position + Vector3.UP * 0.5, me.position + Vector3.UP * 0.5):
		medic_time = 0
		return
	var toward := medic.position.direction_to(me.position)
	medic.avatar.rotation.y = atan2(-toward.x, -toward.z)
	if distance > 1.5:
		medic_time = 0
		medic.velocity = toward * 3.0
		medic.move_and_slide()
		medic.position.y = 0.0
		return
	medic.avatar.treating = true
	medic_time += dt
	if medic_time >= 2.0:
		me.revive()
		for unit in units:
			if unit.team == "enemy" and unit.alert:
				unit.fire_delay = maxf(unit.fire_delay, 1.3)
		medic_time = 0
		say("救護兵已救起你")
