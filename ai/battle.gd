extends "res://field.gd"

const Fighter := preload("res://ai/fighter.gd")
const Brain := preload("res://ai/brain.gd")
const Village := preload("res://ai/village_map.gd")
const Guns := preload("res://weapon_data.gd")
const AI_ACCURACY := 0.50
const THROWS := {"throw_target": "grenade", "smoke_target": "smoke", "flash_target": "flash"}
const LIMIT := 120.0
const HOLD := 15.0
const APPROACHES := ["random", "west", "north", "south", "split"]
const FORMATION := {"approach": "random", "attack": 5, "defend": 5, "attack_commander": 1, "defend_commander": 1}

var map: Village
var fighters: Array[Fighter] = []
var commanders: Array[Fighter] = []
var brains := [Brain.new(), Brain.new()]
var random := RandomNumberGenerator.new()
var last_seen := [{}, {}]
var last_seen_age := [{}, {}]
const THREAT_WINDOW := 3.0
var remaining := LIMIT
var held := 0.0
var winner := -1
var first_fire := -1.0
var rescues := 0
var throws := 0
var smoke_throws := 0
var flash_throws := 0
var dives := 0
var alarm := false
var alarm_pos := Vector3.ZERO
var alarm_age := INF
var aid_sheltered := false
var _reports := {} # (spotter ID, target ID) -> seconds left, zero while shared
var _warning_until: Dictionary[int, float] = {} # First shot at the player per shooter, on the match countdown.
var peek_rounds := 0
var strength := [0, 0]
var inside := [0, 0] # Ready attackers and defenders in the capture circle.
var _next_decision := 0.0
var _first := 0

static func formation_options(args: PackedStringArray) -> Dictionary:
	var options := FORMATION.duplicate()
	for arg in args:
		var pair := arg.trim_prefix("--").split("=", true, 1)
		var key := pair[0]
		if key not in options:
			continue
		if key == "approach":
			if pair.size() != 2 or pair[1] not in APPROACHES:
				return {}
			options[key] = pair[1]
			continue
		if pair.size() != 2 or not pair[1].is_valid_int():
			return {}
		var value := int(pair[1])
		if key.ends_with("_commander"):
			if value < 0 or value >= mini(Guns.PLAYABLE, Guns.GUNS.size()):
				return {}
		elif value < 1 or value > 12:
			return {}
		options[key] = value
	return options

func start(terrain: Village, match_seed: int, controller = null, options := FORMATION) -> void:
	map = terrain
	random.seed = match_seed
	if map.lookout_pos != Vector3.ZERO:
		var route: String = options.get("approach", "random")
		var draw: String = APPROACHES[random.randi_range(1, APPROACHES.size() - 1)]
		map.approach = draw if route == "random" else route
	game = controller
	started = true
	_first = match_seed & 1
	_start_thrower()
	thrower.landed.connect(_landed)
	var friendly_side: int = game.player_side if game and not game.spectating else 0
	for side in 2:
		var size: int = options.attack if side == 0 else options.defend
		var command_gun: int = options.attack_commander if side == 0 else options.defend_commander
		var playing: bool = game and not game.spectating and side == friendly_side
		if playing and game.demo_mode:
			command_gun = game.selected_gun
		var lookout := Fighter.lookout_slot(command_gun, size) if side == 1 and map.lookout_pos != Vector3.ZERO else -1
		var balcony := map.ruin_pos if side == 1 else Vector3.ZERO
		for slot in size:
			var u := Fighter.new()
			u.slot = slot
			u.side = side
			if side == 1 and map.lookout_pos != Vector3.ZERO:
				u.threatened.connect(_raise_alarm)
			u.id = fighters.size()
			fighters.append(u)
			if slot == 0:
				commanders.append(u)
			add_child(u)
			u.is_lookout = slot == lookout
			var post := slot
			if lookout > 0 and slot in [0, lookout]:
				post = lookout if slot == 0 else 0
			u.position = map.spawn(side, post, size)
			if playing and slot == 0:
				me = u
				game.select_weapon(command_gun)
				u.deploy(command_gun, random, game.avatar)
			else:
				units.append(u)
				u.deploy(command_gun, random, null, friendly_side)
				if not game or not game.demo_mode:
					# Keep the starting five's kit. Larger squads add one standard and one heavy vest.
					var tier := 2 if slot == 5 else (3 if slot == 8 else u.vest)
					u.equip_inventory(tier)
					var id := DB.ammo_id(u.weapon)
					var capacity: int = DB.ITEMS[id].stack
					for stack in ceili(float(Guns.GUNS[u.weapon].mag) / capacity):
						u.inventory.pack.append(DB.item(id, capacity))
				if game:
					u.died.connect(_on_death.bind(u))
			u.nav.terrain = map
			if u.is_lookout and Guns.GUNS[u.weapon].role == "sniper":
				u.position = map.lookout_pos
				u.avatar.rotation.y = -PI / 2
				u.crouched = true
				u.exposure = 0
				u._pose(0.2)
			elif u != me and balcony != Vector3.ZERO and not u.is_lookout and Guns.GUNS[u.weapon].role == "lmg":
				u.position = balcony
				balcony = Vector3.ZERO
				u.braced = Guns.braced(u)
			elif side == 0 and map.attack_axis(slot) != Vector3.LEFT:
				u.avatar.rotation.y = atan2(u.position.x, u.position.z)
				u.sync_pose()
			if u == me:
				game.player.position = u.position
				u.sync_pose()
		strength[side] = size

# The arena runs the same two phases as the playable scene, without player input in between.
func _physics_process(dt: float) -> void:
	if not game and winner < 0:
		advance(dt, false)
		act(dt)

func advance(dt: float, moving: bool) -> void:
	for ages in last_seen_age:
		for id in ages:
			ages[id] += dt
	for u in fighters:
		u.heard_age += dt
		u.casualty_age += dt
	alarm_age += dt
	for pair: Vector2i in _reports.keys():
		var observer := fighters[pair.x]
		var target := fighters[pair.y]
		if not _sees(observer, target):
			_reports.erase(pair)
		elif _reports[pair] > 0:
			_reports[pair] -= dt
			if _reports[pair] <= 0.00001:
				_share(observer, target)
	if me:
		super.advance(dt, moving)
		me.nav.avoidance_enabled = me.condition == "ready"
	else:
		if thrower.has_fire():
			thrower.tick_fire(dt, fighters)
		for u in fighters:
			u.tick(dt)

func _reaction_delay() -> float:
	var roll := random.randf()
	if roll < 0.30:
		return random.randf_range(0.25, 0.40)
	return random.randf_range(0.65, 0.90) if roll < 0.75 else INF

func _landed(point: Vector3, shell: MeshInstance3D) -> void:
	for u in fighters:
		if u == me or u.condition != "ready" or u.position.distance_to(point) > 4.7:
			continue
		var delay := _reaction_delay()
		if is_finite(delay):
			# A flash can detonate before this soldier notices it. Each shell owns its timer.
			var timer := shell.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			timer.tween_callback(_notice.bind(u, point, shell)).set_delay(delay)

func _notice(u: Fighter, point: Vector3, shell: MeshInstance3D) -> void:
	if winner >= 0 or u.condition != "ready" or u.position.distance_to(point) > 4.7:
		return
	var seen := u.live_grenades
	seen.append(point)
	shell.tree_exiting.connect(func(): seen.erase(point))
	if not u.nav.climb and u.avatar.can_dive(u):
		u.avatar.dive(u.position - point)
		u.avatar.treating = false
		u.treatment = 0
		dives += 1

func _share(u: Fighter, target: Fighter) -> void:
	_reports[Vector2i(u.id, target.id)] = 0.0
	last_seen[u.side][target.id] = target.position
	last_seen_age[u.side][target.id] = 0.0
	if u.side == 1:
		_raise_alarm(target.position)

func _raise_alarm(origin: Vector3) -> void:
	if alarm or map.lookout_pos == Vector3.ZERO:
		return
	alarm = true
	if game:
		game.sounds.alert.play()
	alarm_pos = origin
	alarm_age = 0

func _at_lookout(u: Fighter) -> bool:
	return map.lookout_pos != Vector3.ZERO and u.position.distance_to(map.lookout_pos) < 2.1

func _sees(u: Fighter, target: Fighter) -> bool:
	if u.condition != "ready" or target.condition == "dead" or u.side == target.side:
		return false
	if u == me:
		return target.visible
	var on_watch: bool = u.side == 1 and _at_lookout(u) \
		and not u.nav.climb and not u.avatar.is_crouched() and not u.avatar.low_profile()
	var sight := 60.0 if on_watch else Guns.NORMAL_SIGHT
	if target == me and not alarm and not u.alert and u.side == 1 and u.slot in [1, 5] \
			and not u.is_lookout and map.lookout_pos != Vector3.ZERO and not on_watch \
			and u.heard_age >= 2.2 and u.suppressed_age >= THREAT_WINDOW and not _reports.has(Vector2i(u.id, target.id)):
		sight *= target.recon_factor()
	if u.position.distance_squared_to(target.position) > sight * sight:
		return false
	var flat := target.position - u.position
	flat.y = 0
	var distance := flat.length()
	var near := 6.0 if u.suppressed_age < 2.0 else NEAR_SIGHT
	if distance > near and -u.avatar.basis.z.dot(flat) < distance * cos(deg_to_rad(75.0)):
		return false
	# Keep the viewpoint behind the wall even when a prone head protrudes.
	var eye := u.position
	eye.y = u.avatar.head_center().y
	return _vision_clear(eye, target, distance)

func _contact(u: Fighter) -> Dictionary:
	return {"id": u.id, "position": u.position, "condition": u.condition, "in_cover": Guns.braced(u),
		"suppression": u.suppression}

func snapshot(side: int) -> Dictionary:
	var broadcast := side == 1 and alarm
	var axis := map.attack_axis() if side == 0 else Vector3(alarm_pos.x, 0, alarm_pos.z).normalized()
	var squad := []
	var enemies := []
	var seen := {}
	var threats: Array[Vector3] = []
	for u in fighters:
		if u.side != side:
			continue
		if u.condition == "ready" and u.suppressed_age <= THREAT_WINDOW and u.suppressed_from not in threats:
			threats.append(u.suppressed_from)
		var visible: Array[int] = []
		var contacts := []
		u.braced = Guns.braced(u)
		var needs_prone: bool = not u.braced and Guns.GUNS[u.weapon].get("needs_support", false)
		for other in fighters:
			var pair := Vector2i(u.id, other.id)
			if _sees(u, other):
				visible.append(other.id)
				var contact := _contact(other)
				if needs_prone:
					# A visible enemy may be behind a fence from the deployed gun's height.
					var bore: Vector3 = u.position + Vector3.UP * u.avatar.PRONE_BORE
					contact.blocked = not _clear(bore, other.avatar.head_center()) and not _clear(bore, other.torso_aim_from(bore))
				contacts.append(contact)
				if _reports.get_or_add(pair, 1.0) == 0:
					seen[other.id] = other
			else:
				_reports.erase(pair)
		var aid: Variant = u.position
		if u.condition == "down":
			if u != me and not u.nav.climb:
				if not u.aid_pos.is_finite():
					u.aid_pos = _aid_post(u)
				aid = u.aid_pos
			# Do not send a medic into the firing lane, or chase a crawling player.
			# The HUD tracks that same line until rescue.
			var recent := u.suppressed_age <= THREAT_WINDOW
			var known := recent or (u == me and u.suppressed_age <= u.casualty_age + THREAT_WINDOW)
			var sheltered := known and not _clear(u.suppressed_from, aid + Vector3.UP * 0.9)
			if u == me:
				aid_sheltered = sheltered if known else u.braced
			if (recent and not sheltered) or (u == me and not u.velocity.is_zero_approx()) \
					or thrower.in_fire(u.position) or thrower.in_fire(aid):
				aid = null
		elif u == me:
			aid_sheltered = false
		squad.append({"id": u.id, "slot": u.slot, "position": u.position, "condition": u.condition,
			"aid_pos": aid,
			"facing": -u.avatar.basis.z,
			"is_commander": u.slot == 0, "is_lookout": u.is_lookout, "braced": u.braced,
			"in_cover": u.braced and u.avatar.is_crouched(),
			"grenades": stock.grenade if u == me else u.grenades, "grenade_cd": u.grenade_cd,
			"live_grenades": u.live_grenades.duplicate(),
			"flashes": stock.flash if u == me else u.flashes, "flash_cd": u.flash_cd, "casualty_age": u.casualty_age,
			"smokes": stock.smoke if u == me else u.smokes, "smoke_cd": u.smoke_cd,
			"reloading": game.reload_time > 0 if u == me else u.reload_left > 0,
			"contacts": contacts, "attack_axis": map.attack_axis(u.slot) if side == 0 else axis,
			"heard_from": u.heard_from, "heard_age": u.heard_age,
			"weapon": game.weapon if u == me else u.weapon, "manual": u == me,
			"kits": stock.medkit if u == me else u.kits,
			"ammo": game.ammo[game.weapon] if u == me else u.ammo, "visible": visible,
			"motion": game.stance_motion if u == me else u.motion, "heat": game.heat if u == me else u.heat,
			"suppressed_from": u.suppressed_from, "suppressed_age": u.suppressed_age,
			"suppression": u.suppression, "vest": u.vest, "helmet": u.helmet})
	for u: Fighter in seen.values():
		last_seen[side][u.id] = u.position
		last_seen_age[side][u.id] = 0.0
		if u.condition == "ready":
			threats.append(u.position + Vector3.UP * 1.45)
		enemies.append(_contact(u))
	if threats.is_empty():
		for id in last_seen_age[side]:
			if id not in seen and last_seen_age[side][id] <= THREAT_WINDOW:
				threats.append(last_seen[side][id] + Vector3.UP * 1.45)
	var state := {"squad": squad, "enemies": enemies, "last_seen": last_seen[side].duplicate(),
		"last_seen_age": last_seen_age[side].duplicate(), "safe_covers": _safe_covers(threats),
		"covers": map.covers.duplicate(), "objective": Vector3.ZERO, "radius": Village.RADIUS,
		"remaining": remaining, "attacking": side == 0, "held": held,
		"attack_axis": axis, "lookout_pos": map.lookout_pos, "ruin_pos": map.ruin_pos, "patrol_points": map.patrol_points.duplicate(),
		"alarm": broadcast, "alarm_pos": alarm_pos if broadcast else Vector3.ZERO,
		"alarm_age": alarm_age if broadcast else INF, "smokes": thrower.active_smokes().duplicate(true)}
	_freeze(state)
	return state

func _aid_post(u: Fighter) -> Vector3:
	# Pick once while the direction of fire is still known. Never crawl onto a ladder.
	var origin := u.heard_from if u.heard_age <= THREAT_WINDOW else Vector3.ZERO
	if u.suppressed_age <= THREAT_WINDOW:
		origin = u.suppressed_from
	var height := Vector3.UP * 0.9
	var best := u.position
	if best.y > 0 or (origin != Vector3.ZERO and not _clear(origin, best + height)):
		return best
	var shortest := 8.0
	for point in map.covers:
		if u.position.distance_to(point) >= shortest or (origin != Vector3.ZERO and _clear(origin, point + height)):
			continue
		var path := NavigationServer3D.map_get_path(map.region.get_navigation_map(), u.position, point, true)
		if path.is_empty() or path[-1].distance_to(point) > 0.45:
			continue
		var distance := 0.0
		for i in range(1, path.size()):
			distance += path[i - 1].distance_to(path[i])
		if distance < shortest:
			shortest = distance
			best = point
	return best

func _safe_covers(threats: Array[Vector3]) -> Array[Vector3]:
	var safe: Array[Vector3] = []
	if not threats.is_empty():
		for point in map.covers:
			# Test the top of a crouching soldier against every known firing line.
			if not threats.any(func(origin): return _clear(origin, point + Vector3.UP * 0.9)):
				safe.append(point)
	return safe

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
		if not alarm and u.is_lookout and remaining > LIMIT - 1.5 and u.position == map.lookout_pos:
			u.intent = {"stance": "crouch", "watch_target": u.position + Vector3.RIGHT}
			continue
		var order = orders.get(u.id)
		u.intent = {}
		if not order is Dictionary:
			continue
		var goal = order.get("move_target")
		if goal is Vector3 and goal.is_finite():
			# A dodge beyond the parapet must route downstairs.
			if goal.y != 0 and not Climb.on_deck(goal):
				goal.y = 0
			u.intent.move_target = goal
		if order.get("stance") in ["stand", "crouch", "prone"]:
			u.intent.stance = order.stance
		var id = order.get("fire_target")
		if id is int and id in state.squad[u.slot].visible:
			u.intent.fire_target = fighters[id]
			if order.get("delay") is float:
				u.fire_delay = maxf(u.fire_delay, clampf(order.delay, 0, 0.2))
		elif order.has("suppress_id") and not Guns.DEMO:
			var mark = order.suppress_id
			if mark in last_seen[side] and mark not in state.squad[u.slot].visible and last_seen_age[side][mark] < 3:
				u.intent.suppress_point = last_seen[side][mark]
				u.intent.suppress_until = remaining - minf(0.2, 3.0 - last_seen_age[side][mark])
		u.intent.peek = order.get("peek") == true
		for key in ["throw_target", "smoke_target", "flash_target", "watch_target"]:
			var point = order.get(key)
			if point is Vector3 and point.is_finite():
				u.intent[key] = point if key != "watch_target" and Climb.on_deck(point) else Vector3(point.x, 0, point.z)
				if key in THROWS:
					u.intent.toss = key

func _throw(u: Fighter, point: Vector3, kind := "grenade") -> void:
	if u.condition != "ready" or u.nav.climb or u.avatar.dive_left > 0 or u.avatar.treating or u.toss_left > 0 or u.reload_left > 0:
		return
	if u.position.distance_to(point) > Throw.REACH[kind]:
		return
	var start := u.position + Vector3.UP * 1.35
	if kind == "smoke":
		if u.smokes <= 0 or u.smoke_cd > 0:
			return
		u.smokes -= 1
		u.smoke_cd = 6.0
		smoke_throws += 1
	else:
		var flash := kind == "flash"
		if (u.flashes if flash else u.grenades) <= 0 or (u.flash_cd if flash else u.grenade_cd) > 0.00001:
			return
		var rest := thrower.landing(start, point, kind)
		if rest.distance_to(point) > 2.0 or not Throw.blast_safe(rest - u.position, flash) or not safe_throw(rest, u, flash):
			return
		if flash:
			u.flashes -= 1
			u.flash_cd = 6.0
			flash_throws += 1
		else:
			u.grenades -= 1
			u.grenade_cd = 6.0
			throws += 1
	thrower.launch(start, point, kind, false)
	u.toss_left = 0.32

func act(dt: float) -> void:
	var nav_map := map.region.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0 or not NavigationServer3D.map_get_closest_point_owner(nav_map, Vector3.ZERO).is_valid():
		return
	if _next_decision <= 0.00001:
		_decide(0)
		_decide(1)
		_next_decision += 0.2
	_next_decision -= dt
	medic_time = 0.0
	# Alternate first shot within each pair of physics ticks.
	for i in fighters.size():
		var u := fighters[(i + commanders[_first].id) % fighters.size()]
		if u == me:
			continue
		if u.avatar.dive_left > 0:
			u.follow(dt, u.position, false)
			continue
		var escape := thrower.fire_escape(u.position) if u.condition == "ready" else Vector3.INF
		if escape.is_finite():
			if escape.y != 0 and not Climb.on_deck(escape):
				escape.y = 0
			u.intent = {"evacuate": true, "move_target": escape}
			u.braced = false
			u.avatar.treating = false
			u.treatment = 0.0
			u.follow(dt, escape, false)
			continue
		var target: Fighter = u.intent.get("fire_target")
		if target and not _sees(u, target):
			target = null
		var key: String = u.intent.get("toss", "")
		var toss: Vector3 = u.intent.get(key, Vector3.INF)
		_aid(u, dt, not u.nav.climb and target == null and not toss.is_finite() and u.toss_left <= 0 and not u.live_grenades.any(
			func(bomb): return u.position.distance_to(bomb) < 4.7))
		if toss.is_finite():
			u.follow(dt, toss, true)
			if u.facing(toss):
				_throw(u, toss, THROWS[key])
				u.intent.erase(key)
			continue
		if remaining > u.intent.get("suppress_until", INF):
			var point: Vector3 = u.intent.suppress_point
			if thrower.obscured(u.position + Vector3.UP * 1.2, point + Vector3.UP * 1.2):
				u.follow(dt, point, true)
				if u.facing(point):
					_shoot(u, null, point)
				continue
		u.follow(dt, target.position if target else u.position, target != null)
		if target and u.facing(target.position):
			_shoot(u, target)
	_first = 1 - _first
	_score(dt)

func _aid(u: Fighter, dt: float, free: bool) -> void:
	var nearby := []
	var ally := false
	if free and u.kits > 0 and u.condition == "ready" and not thrower.in_fire(u.position):
		for other in fighters:
			if other.condition != "down" or other.position.distance_to(u.position) > AID_RADIUS or thrower.in_fire(other.position):
				continue
			if _clear(u.position + Vector3.UP * 0.65, other.position + Vector3.UP * 0.65):
				nearby.append(other)
				# Don't stop a retreat to cover just because it passes a casualty.
				var waiting := other.velocity.is_zero_approx() if other == me else other.position.distance_to(other.aid_pos) <= 0.65
				ally = ally or (waiting and other.side == u.side and other.position.distance_to(u.intent.get("move_target", u.position)) <= AID_RADIUS)
	u.avatar.treating = ally
	u.treatment = u.treatment + dt if ally else 0.0
	if me in nearby and u.treatment > medic_time:
		medic_time = u.treatment
	if u.treatment >= 1.49999:
		if game and (game.spectating or u.side == me.side or me in nearby):
			game.sounds.alert.play()
		for other in nearby:
			other.revive()
			rescues += 1
		u.kits -= 1
		u.treatment = 0
		u.avatar.treating = false

func _profile(target: Fighter, head_only: bool) -> float:
	var factor := 0.45 if head_only or target.braced else 1.0
	var posture := 0.75 if target.avatar.low_profile() else 1.0
	if not Guns.DEMO:
		return target.cover_factor(factor * posture, not target.braced)
	if target.velocity.length_squared() > 3.5 * 3.5:
		factor *= 0.72
	return factor * posture

func _shoot(u: Fighter, target: Fighter, blind := Vector3.INF) -> void:
	if not u.can_shoot():
		return
	var distance := u.position.distance_to(target.position if target else blind)
	var chance := AI_ACCURACY * Guns.chance(u.weapon, distance, u.avatar.low_profile(), u.motion, u.heat, u.braced, u.crouched)
	if chance <= 0:
		return
	var start: Vector3 = u.position + Vector3.UP * u.avatar.bore_height(u.crouched)
	var aim := target.torso_aim_from(start) if target else blind + Vector3.UP * 1.05
	var head_only := not _clear(start, aim)
	if not target and head_only:
		return
	if target and (head_only or random.randf() < 0.12):
		aim = target.avatar.head_center()
		if not _clear(start, aim):
			return
	var gun: Dictionary = Guns.GUNS[u.weapon]
	var warning: bool = target and target == me and distance > 22.0 and gun.role != "sniper" and not _at_lookout(u) \
		and remaining > _warning_until.get(u.id, -INF) + 0.00001
	if target:
		chance *= _profile(target, head_only)
	var ends := PackedVector3Array()
	var volley := {}
	var shotgun := gun.has("pellets") and not Guns.DEMO
	var struck := []
	for i in gun.get("pellets", 1):
		var dir := start.direction_to(aim)
		if gun.has("pellets"):
			var offset := Guns.pellet_offset(gun, random)
			dir = dir.rotated(Vector3.UP, offset.x).rotated(u.avatar.basis.x, offset.y)
		elif not warning and random.randf() >= chance:
			dir = start.direction_to(aim + dir.cross(Vector3.UP) * (1.2 if random.randf() > 0.5 else -1.2))
		var end := start + dir * 85.0
		if warning:
			# The ground has no shot collider. Land beside the player for visible dust and a near pass.
			var offset := random.randf_range(0.85, 1.4) * (1 if random.randf() > 0.5 else -1)
			end = target.position + dir.cross(Vector3.UP) * offset
		var ray := PhysicsRayQueryParameters3D.create(start, end, 1 | HIT_MASK | Soldier.PLAYER)
		ray.exclude = [u.get_rid()]
		if warning:
			ray.collision_mask &= ~Soldier.PLAYER
		ray.hit_from_inside = true
		var space := get_world_3d().direct_space_state
		var hit := space.intersect_ray(ray)
		var victim := hit.get("collider") as Fighter
		if victim and victim.side == u.side:
			continue
		# Apply the penalty once along the actual hit path, including stray hits.
		if victim:
			var odds := chance if gun.has("pellets") else 1.0
			if thrower.obscured(start, hit.position):
				odds *= thrower.SMOKE_PENALTY
			if odds < 1.0 and random.randf() >= odds:
				ray.collision_mask = 1
				hit = space.intersect_ray(ray)
				victim = null
		end = hit.get("position", end)
		if target and ends.is_empty() and _sees(u, target):
			_share(u, target)
		ends.append(end)
		_suppress(u.side, start, end, u.weapon, volley.get_or_add("suppressed", {}) if shotgun else {})
		if victim and victim.position.distance_to(u.position) <= gun.max_range:
			if shotgun:
				victim.collect_pellet(volley, hit.shape == 0)
				continue
			if gun.has("pellets"):
				victim.pellet_contact(struck)
			victim.hit(hit.shape == 0, false, false, gun.armor_power, gun.get("heavy", false), true, start)
		elif game and (hit or warning) and not victim:
			game._sparks(end, false)
	if ends.is_empty():
		return
	if shotgun:
		resolve_volley(volley, gun, false, start)
	if target and target == me:
		_warning_until.get_or_add(u.id, remaining - 1.5)
	u.fire_delay += gun.rate
	if not gun.automatic:
		u.intent.erase("fire_target")
	u.ammo -= 1
	u.shots += 1
	if u.phase == Fighter.Peek.FIRE:
		peek_rounds += 1
	u.muzzle_kick = 1
	u.heat = minf(1, u.heat + gun.heat)
	if game:
		if AudioServer.get_driver_name() != "Dummy":
			game.sounds.enemy_fire(start, gun.role)
		game._tracer(u.avatar.muzzle_position(), ends, gun.automatic and u.shots % 4 == 0, u.visible)

func _alert(unit: Soldier) -> void:
	# A player shot can break stealth, but never reset a combatant's weapon cycle.
	if unit.team == "enemy":
		unit.alert = true

func gunshot(actual: Dictionary) -> void:
	if game.on_target:
		var target := game.shot_trace(0, 0, true).collider as Fighter
		if target and _sees(me, target):
			_share(me, target)
	_suppress(me.side, game.origin, actual.position, game.weapon, actual.volley.get_or_add("suppressed", {}) if actual.has("volley") else {})
	super.gunshot(actual)

func _suppress(side: int, start: Vector3, end: Vector3, weapon := 0, suppressed := {}) -> void:
	if first_fire < 0:
		first_fire = LIMIT - remaining
	if end.is_equal_approx(start):
		return
	var amount: float = 0.34 * Guns.GUNS[weapon].get("suppression", 1.0)
	if commanders[1 - side].condition != "dead":
		amount *= 0.7
	for u in fighters:
		if u.side == side or u.condition != "ready" or u.id in suppressed:
			continue
		if not Guns.GUNS[weapon].get("suppressed", false) and u.position.distance_squared_to(start) <= 22 * 22:
			u.heard_from = start
			u.heard_age = 0.0
		var body: Vector3 = u.avatar.body_center()
		var near := Geometry3D.get_closest_point_to_segment(body, start, end)
		if near.distance_squared_to(body) <= 4.0 and _clear(near, body):
			u.suppress(start, amount)
			suppressed[u.id] = true

func _score(dt: float) -> void:
	inside.fill(0)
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
		if game:
			game.sounds.alert.play()
			game.sounds.music(false)
		thrower.process_mode = Node.PROCESS_MODE_DISABLED
		for u in fighters:
			u.nav.avoidance_enabled = false
