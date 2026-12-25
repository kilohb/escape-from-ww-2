extends "res://field.gd"

const Fighter := preload("res://ai/fighter.gd")
const Village := preload("res://ai/village_map.gd")
const Guns := preload("res://weapon_data.gd")
const LIMIT := 90.0
const HOLD := 3.0
const SIGHT := 45.0

var map: Village
var fighters: Array[Fighter] = []
var brains: Array
var random := RandomNumberGenerator.new()
var last_seen := [{}, {}]
var remaining := LIMIT
var held := 0.0
var winner := -1
var first_fire := -1.0
var rescues := 0
var strength := [0, 0]
var _next_decision := 0.0
var _first := 0

func start(terrain: Village, teams: Array, match_seed: int, controller = null, size := 5) -> void:
	map = terrain
	brains = teams
	random.seed = match_seed
	game = controller
	started = true
	_first = match_seed % 2
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(thrower)
	thrower.burst.connect(_burst)
	for side in 2:
		for slot in size:
			var u := Fighter.new()
			fighters.append(u)
			add_child(u)
			u.position = map.spawn(side, slot)
			if game and not game.spectating and side == 0 and slot == 0:
				me = u
				game.player.position = u.position
				u.deploy(0, random, game.avatar)
			else:
				units.append(u)
				u.deploy(side * 5 + slot, random)
				if game:
					u.died.connect(_on_death.bind(u))
		strength[side] = size

# The arena runs the same two phases as the playable scene, without player input in between.
func _physics_process(dt: float) -> void:
	if not game and winner < 0:
		advance(dt, false)
		act(dt)

func advance(dt: float, moving: bool) -> void:
	if me:
		super.advance(dt, moving)
		me.nav.avoidance_enabled = me.condition == "ready"
	else:
		for u in fighters:
			u.tick(dt)
	for u in fighters:
		u.suppression = maxf(0, u.suppression - dt * 0.24)

func _sees(u: Fighter, target: Fighter) -> bool:
	if u.condition != "ready" or target.condition == "dead" or u.side == target.side:
		return false
	if u.position.distance_squared_to(target.position) > SIGHT * SIGHT:
		return false
	if u == me:
		return target.visible
	# Keep the viewpoint behind the wall even when a prone head protrudes.
	var eye := u.position
	eye.y = u.avatar.head_center().y
	return _clear(eye, target.avatar.body_center()) or _clear(eye, target.avatar.head_center())

func snapshot(side: int) -> Dictionary:
	var squad := []
	var enemies := []
	var seen := {}
	for u in fighters:
		if u.side != side:
			continue
		var visible: Array[int] = []
		for other in fighters:
			if _sees(u, other):
				visible.append(other.id)
				seen[other.id] = other
		squad.append({"id": u.id, "position": u.position, "condition": u.condition,
			"weapon": game.weapon if u == me else u.weapon, "manual": u == me,
			"kits": stock.medkit if u == me else u.kits,
			"ammo": game.ammo[game.weapon] if u == me else u.ammo, "visible": visible,
			"suppression": u.suppression, "vest": u.vest, "helmet": u.helmet})
	for u: Fighter in seen.values():
		last_seen[side][u.id] = u.position
		enemies.append({"id": u.id, "position": u.position, "condition": u.condition})
	var state := {"squad": squad, "enemies": enemies, "last_seen": last_seen[side].duplicate(),
		"covers": map.covers.duplicate(), "objective": Vector3.ZERO, "radius": Village.RADIUS,
		"remaining": remaining, "attacking": side == 0}
	_freeze(state)
	return state

func _freeze(value: Variant) -> void:
	if value is Dictionary or value is Array:
		for child in (value.values() if value is Dictionary else value):
			_freeze(child)
		value.make_read_only()

func _decide(side: int) -> void:
	var state := snapshot(side)
	var orders: Dictionary = brains[side].decide(state)
	for u in fighters:
		if u.side != side or u == me:
			continue
		var order = orders.get(u.id)
		u.intent = {}
		if not order is Dictionary:
			continue
		var goal = order.get("move_target")
		if goal is Vector3 and goal.is_finite():
			u.intent.move_target = Vector3(goal.x, 0, goal.z)
		if order.get("stance") in ["stand", "crouch", "prone"]:
			u.intent.stance = order.stance
		if order.get("order") in ["attack", "defend", "ambush"]:
			u.intent.order = order.order
		var id = order.get("fire_target")
		if id is int and id in state.squad[u.id % 5].visible:
			u.intent.fire_target = fighters[id % 5 + (fighters.size() >> 1) * (1 - side)]

func act(dt: float) -> void:
	if NavigationServer3D.map_get_iteration_id(map.region.get_navigation_map()) == 0:
		return
	if _next_decision <= 0.00001:
		_decide(0)
		_decide(1)
		_next_decision += 0.2
	_next_decision -= dt
	# Alternate first shot within each pair of physics ticks.
	for i in fighters.size():
		var u := fighters[(i + _first * (fighters.size() >> 1)) % fighters.size()]
		if u == me:
			continue
		var target: Fighter = u.intent.get("fire_target")
		if target and not _sees(u, target):
			target = null
		_aid(u, dt, target == null)
		u.follow(dt, target.position if target else u.position, target != null)
		if target and u.ammo > 0 and u.fire_delay <= 0:
			_shoot(u, target)
	_first = 1 - _first
	_score(dt)

func _aid(u: Fighter, dt: float, free: bool) -> void:
	var nearby := []
	var ally := false
	if free and u.kits > 0 and u.condition == "ready":
		for other in fighters:
			if other.condition != "down" or other.position.distance_to(u.position) > AID_RADIUS:
				continue
			if _clear(u.position + Vector3.UP * 0.65, other.position + Vector3.UP * 0.65):
				nearby.append(other)
				ally = ally or other.side == u.side
	u.avatar.treating = ally
	u.treatment = u.treatment + dt if ally else 0.0
	if u.treatment >= 1.49999:
		for other in nearby:
			other.revive()
			rescues += 1
		u.kits -= 1
		u.treatment = 0
		u.avatar.treating = false

func _shoot(u: Fighter, target: Fighter) -> void:
	var distance := u.position.distance_to(target.position)
	var chance := Guns.chance(u.weapon, distance, u.avatar.low_profile(), u.motion, u.heat)
	if chance <= 0:
		return
	var start: Vector3 = u.position + Vector3.UP * u.avatar.bore_height(u.crouched)
	var aim := target.torso_aim_from(start)
	if not _clear(start, aim) or random.randf() < 0.12:
		aim = target.avatar.head_center()
		if not _clear(start, aim):
			u.expose = 0.8
			return
	var gun: Dictionary = Guns.GUNS[u.weapon]
	if target.avatar.low_profile():
		chance *= 0.75
	if random.randf() >= chance:
		aim += start.direction_to(aim).cross(Vector3.UP) * (1.2 if random.randf() > 0.5 else -1.2)
	var end := start + start.direction_to(aim) * 85.0
	var ray := PhysicsRayQueryParameters3D.create(start, end, 1 | HIT_MASK | Soldier.PLAYER)
	ray.exclude = [u.get_rid()]
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var victim := hit.get("collider") as Fighter
	if victim and victim.side == u.side:
		return
	end = hit.get("position", end)
	u.fire_delay += gun.rate
	u.ammo -= 1
	u.shots += 1
	u.muzzle_kick = 1
	u.heat = minf(1, u.heat + gun.heat)
	_suppress(u.side, start, end)
	if victim and victim.position.distance_to(u.position) <= gun.max_range:
		var head: bool = hit.shape == 0
		victim.hit(gun.head_damage if head else gun.damage, head, false, false, gun.armor_power, gun.get("heavy", false))
	if game:
		if AudioServer.get_driver_name() != "Dummy":
			game.sounds.enemy_fire(start)
		game._tracer(start if u.visible else end.move_toward(start, 2.0), end)
		if hit and not victim:
			game._sparks(end, false)

func _alert(unit: Soldier) -> void:
	# A player shot can break stealth, but never reset a combatant's weapon cycle.
	if unit.team == "enemy":
		unit.alert = true

func gunshot(actual: Dictionary) -> void:
	super.gunshot(actual)
	_suppress(0, game.origin, actual.position)

func _suppress(side: int, start: Vector3, end: Vector3) -> void:
	if first_fire < 0:
		first_fire = LIMIT - remaining
	if end.is_equal_approx(start):
		return
	for u in fighters:
		if u.side == side or u.condition != "ready":
			continue
		var body: Vector3 = u.avatar.body_center()
		var near := Geometry3D.get_closest_point_to_segment(body, start, end)
		if near.distance_squared_to(body) <= 4.0 and _clear(near, body):
			u.suppression = minf(1.0, u.suppression + 0.34)

func _score(dt: float) -> void:
	var inside := [0, 0]
	strength = [0, 0]
	for u in fighters:
		if u.condition == "ready":
			strength[u.side] += 1
			if u.position.length_squared() <= Village.RADIUS * Village.RADIUS:
				inside[u.side] += 1
	held = held + minf(dt, remaining) if inside[0] > inside[1] else 0.0
	remaining = maxf(0, remaining - dt)
	if held >= HOLD - 0.00001:
		winner = 0
	elif remaining <= 0.00001 or (strength[0] == 0 and not fighters.any(
			func(u): return u.side == 0 and u.condition == "stun")):
		winner = 1
	if winner >= 0:
		thrower.process_mode = Node.PROCESS_MODE_DISABLED
		for u in fighters:
			u.nav.avoidance_enabled = false
