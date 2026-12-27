extends "res://ai/battle.gd"

const Sites := preload("res://campaign/quay/sites.gd")
const Orders := preload("res://campaign/quay/orders.gd")
var target_site := 0
var captured := -1
var site_time := [0.0, 0.0]
var _alert_site := -1
var _alert_until := 0.0

func _init() -> void:
	brains = [Orders.new(), Orders.new()]

# Only a reported contact or a public capture can pull the centre reserve.
# Do not pass the attackers' private route selection to the defending side.
func snapshot(side: int) -> Dictionary:
	var state := super.snapshot(side).duplicate()
	if side == 0:
		state.site = target_site
		state.routes = Sites.ROUTES[target_site]
	else:
		var seen := -1
		var nearest := 13.0
		for enemy in state.enemies:
			if enemy.condition != "ready":
				continue
			for i in 2:
				var distance: float = enemy.position.distance_to(Sites.CENTRES[i])
				if distance < nearest:
					seen = i
					nearest = distance
		if held > 0:
			seen = site_time.find(held)
		if seen >= 0:
			_alert_site = seen
			_alert_until = remaining-3.5
		elif remaining < _alert_until:
			_alert_site = -1
		state.site = _alert_site
		state.posts = Sites.POSTS.duplicate()
		if _alert_site >= 0:
			var centre: Vector3 = Sites.CENTRES[_alert_site]
			state.posts[0] = centre+Vector3.RIGHT*0.45
			# Commit a second responder only on a sustained capture.
			if site_time[_alert_site] > 1.5:
				state.posts[3 if _alert_site == 0 else 1] = centre+Vector3(1.8,0,0.6)
	state.objective = Sites.CENTRES[state.site] if state.site >= 0 else Sites.POSTS[0]
	state.held = site_time[state.site] if state.site >= 0 else 0.0
	return state

func _score(dt: float) -> void:
	var lead := [0,0]
	strength = [0,0]
	for u in fighters:
		if u.condition != "ready":
			continue
		strength[u.side] += 1
		for i in 2:
			if u.position.distance_squared_to(Sites.CENTRES[i]) <= Village.RADIUS * Village.RADIUS:
				lead[i] += 1 if u.side == 0 else -1
	for i in 2:
		site_time[i] = site_time[i]+minf(dt,remaining) if lead[i]>0 else 0.0
	held = maxf(site_time[0],site_time[1])
	remaining = maxf(0, remaining - dt)
	if held >= HOLD - 0.00001:
		captured = site_time.find(held)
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

# Shared with the quay geometry. Coordinates are X/Z, with both ladders facing south.
const FLOORS := [Rect2(-28, -15, 12, 10), Rect2(-27.5, -14.55, 5.25, 5.55)]
const HEIGHTS := [3.46, 6.22]
const LIPS := [Vector2(-19, -5), Vector2(-25.2, -9)]

var _ladder := -1
var _mount := -1.0
var _bottom := Vector3.ZERO
var _top := Vector3.ZERO

# Skip the training village's hard-coded tower entrances when checking ground fences.
func _at_entrance(_pressed: bool) -> bool:
	return false

func move_vault(dt: float, direction: Vector3) -> bool:
	var body: CharacterBody3D = game.player
	if vaulting and _ladder < 0:
		return super.move_vault(dt, direction)
	vault_hint = ""
	var floor_index := -1
	for i in HEIGHTS.size():
		if is_equal_approx(body.position.y, HEIGHTS[i]):
			floor_index = i
	if _ladder < 0 and me.condition == "ready" and swing_left <= 0 and toss_left <= 0:
		_check_ladder(body, floor_index)
	if _ladder >= 0:
		vault_pending = false
		_step_ladder(body, dt, -signf(direction.z))
		return true
	if floor_index < 0:
		if vault_hint.is_empty():
			return super.move_vault(dt, direction)
		vault_pending = false
		return false

	# Keep the hull inside the parapet openings. Physical walls limit movement
	# around the smaller upper building and its cover.
	vault_pending = false
	var deck: Rect2 = FLOORS[floor_index].grow(-0.44)
	body.velocity = direction * game.roof_speed()
	body.move_and_slide()
	body.position = Vector3(clampf(body.position.x, deck.position.x, deck.end.x),
		HEIGHTS[floor_index], clampf(body.position.z, deck.position.y, deck.end.y))
	return true

func _check_ladder(body: CharacterBody3D, floor_index: int) -> void:
	for i in LIPS.size():
		var down := floor_index == i
		if not down and floor_index != i - 1:
			continue
		var lip: Vector2 = LIPS[i]
		var delta := Vector2(body.position.x, body.position.z) - lip
		var gap := -delta.y if down else delta.y
		if absf(delta.x) > 0.82 or gap < 0.35 or gap > 1.65:
			continue
		vault_hint = "Space 落梯" if down else "Space 爬梯"
		if not vault_pending:
			return
		_bottom = Vector3(lip.x, 0.0 if i == 0 else HEIGHTS[i - 1], lip.y + 1.0)
		_top = Vector3(lip.x, HEIGHTS[i], lip.y - 1.0)
		var query := PhysicsShapeQueryParameters3D.new()
		var hull := body.shape_owner_get_shape(body.get_shape_owners()[0], 0) as CylinderShape3D
		query.shape = hull
		query.transform.origin = (_bottom if down else _top) + Vector3.UP * (hull.height * 0.5 + 0.02)
		query.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			vault_hint = "落腳位受阻"
			return
		game.avatar.vault_grip = _bottom + Vector3.FORWARD * 0.85
		if down:
			_top = body.position
		else:
			_bottom = body.position
		_ladder = i
		_mount = 0.86 if down else 0.08
		vault_phase = float(down)
		vaulting = true
		melee_pending = false
		equip(equipped)
		return

func _step_ladder(body: CharacterBody3D, dt: float, axis: float) -> void:
	# Match the existing avatar's hand/foot animation at both ends.
	var step := dt * 1.8 * 0.78 / (_top.y - _bottom.y)
	if _mount >= 0:
		vault_phase = move_toward(vault_phase, _mount, step)
		if vault_phase == _mount:
			_mount = -1.0
	else:
		vault_phase = clampf(vault_phase + axis * step, 0, 1)
	body.velocity = Vector3.ZERO
	if me.condition != "ready" or vault_phase == 0 or vault_phase == 1:
		body.position = _top if vault_phase == 1 and me.condition == "ready" else _bottom
		game.avatar.climbing = false
		game.avatar.vault_phase = 0.0
		vault_hint = ""
		vaulting = false
		_ladder = -1
		return
	vault_hint = "W 上　S 落"
	game.avatar.rotation.y = 0
	game.avatar.crawling = false
	game.avatar.climbing = true
	game.avatar.vault_phase = vault_phase
	var rung: Vector3 = game.avatar.vault_grip + Vector3.BACK * 0.4
	rung.y = lerpf(_bottom.y, _top.y, clampf((vault_phase - 0.08) / 0.78, 0, 1))
	body.position = _bottom.lerp(rung, smoothstep(0, 0.08, vault_phase)).lerp(
		_top, smoothstep(0.86, 1, vault_phase))

# Grenades target the topmost walkable surface under the cursor. The inherited
# shot trace uses the player's actual stance and checks the physical parapets.
func _ground_aim() -> Vector3:
	var start: Vector3 = game.camera.project_ray_origin(game.mouse)
	var ray: Vector3 = game.camera.project_ray_normal(game.mouse)
	for i in [1, 0]:
		var y: float = HEIGHTS[i]
		var point := start + ray * ((y - start.y) / ray.y)
		if FLOORS[i].has_point(Vector2(point.x, point.z)):
			return point
	return start - ray * (start.y / ray.y)

func act(dt: float) -> void:
	if not game or not game.touring:
		super.act(dt)
