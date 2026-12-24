extends Node3D

const SPAWN := Vector3(0, 0, 3.65)
const PITCH := 52.0
const MAG := [5, 30]
const RESERVE := [30, 90]
const RELOAD := [1.4, 1.65]
const RATE := [0.59, 0.095]
const FLASH := Color("ffde82")
const MAX_RANGE := 32.0

var player := CharacterBody3D.new()
var avatar := preload("res://art_motion.gd").new()
var props := preload("res://range_props.gd").new()
var camera := Camera3D.new()
var hud := preload("res://hud.gd").new()
var weapon := 0
var ammo := MAG.duplicate()
var reserve := RESERVE.duplicate()
var crouching := false
var moving_targets := false
var motion_time := 0.0
var paused := false
var elapsed := 0.0
var shots := 0
var hits := 0
var best := [0.0, 0.0]
var cooldown := 0.0
var heat := 0.0
var kick := 0.0
var reload_time := 0.0
var hit_time := 0.0
var flash_time := 0.0
var trigger := false
var tapped := false
var aim := Vector3.ZERO
var origin := Vector3.ZERO
var aim_dir := Vector3.FORWARD
var endpoint := Vector3.ZERO
var blocked := false
var on_target := false
var spread := 0.0
var zoom := 27.5
var mouse := Vector2.ZERO
var pointer_seen := false
var rng := RandomNumberGenerator.new()
var impacts: Array[MeshInstance3D] = []
var start_in_field := true
var field
var armor_level := 1
var difficulty := 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_title("ESCAPE FROM WW2   /   ALPHA 01.2")
	_lighting()
	add_child(preload("res://scenery.gd").new())
	add_child(props)
	add_child(player)
	player.position = SPAWN
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.collision_layer = 8
	player.collision_mask = 1 | 4
	var hit := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.height = 1.78
	shape.radius = 0.425
	hit.shape = shape
	player.add_child(hit)
	hit.position.y = shape.height / 2
	player.add_child(avatar)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.5
	camera.far = 70
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = zoom
	camera.rotation_degrees.x = -PITCH
	add_child(camera)
	_move_camera(1.0)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	rng.randomize()
	if start_in_field:
		switch_mode(true)

func _lighting() -> void:
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("c8d4c5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e4edff")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.83
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.1
	sky.environment = env
	add_child(sky)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.light_color = Color("ffebca")
	sun.light_energy = 1.08
	sun.position = Vector3(-12, 15, -8)
	sun.look_at(Vector3.ZERO)
	sun.shadow_enabled = true
	sun.shadow_normal_bias = 0.65
	sun.shadow_blur = 1.25
	sun.directional_shadow_max_distance = 51
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

func _move_camera(dt: float) -> void:
	# Keep the nearest targets in view without making the camera follow the reticle.
	var size := get_viewport().get_visible_rect().size
	var target_width := zoom * maxf(1.0, size.aspect() / 1.78)
	camera.size = lerpf(camera.size, target_width, minf(1, dt * 10))
	var focus := player.position * 0.9
	focus.z -= lerpf(0.4, 4.46, clampf((zoom - 12) / 15.5, 0, 1))
	var desired := focus + camera.basis.z * 32.0
	camera.position = camera.position.lerp(desired, minf(1, dt * 11))

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse = e.position
		pointer_seen = true
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE or e.keycode == KEY_F1:
			_pause(not paused)
			return
		if e.keycode == KEY_F11:
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if paused:
			return
		match e.keycode:
			KEY_F2:
				switch_mode(field == null)
				return
			KEY_T:
				switch_mode(field != null)
				return
			KEY_B, KEY_F3:
				if field:
					if e.keycode == KEY_B:
						armor_level = (armor_level + 1) % 3
					else:
						difficulty = (difficulty + 1) % 3
					switch_mode(true)
				return
			KEY_SPACE:
				if not field:
					restart(not moving_targets)
				return
		if field and field.me.condition != "ready":
			return
		match e.keycode:
			KEY_1: select_weapon(0)
			KEY_2: select_weapon(1)
			KEY_R:
				if not field or not field.equipped:
					reload()
			_:
				if field:
					field.key_pressed(e.keycode)
	if e is InputEventMouseButton and not paused:
		pointer_seen = true
		mouse = e.position
		if e.button_index == MOUSE_BUTTON_LEFT:
			trigger = e.pressed
			if trigger:
				tapped = true
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom + (-2.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 2.0), 12, 30)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and DisplayServer.get_name() != "headless":
		_pause(true)
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		trigger = false
		tapped = false

func _pause(value: bool) -> void:
	paused = value
	if field:
		field.cancel_treatment()
		field.melee_pending = false
	trigger = false
	tapped = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_HIDDEN
	get_tree().paused = paused
	hud.queue_redraw()

func select_weapon(slot: int) -> void:
	if field and field.equipped:
		field.equip(false)
		cooldown = maxf(cooldown, 0.18)
	if slot == weapon:
		return
	weapon = slot
	reload_time = 0
	heat = 0
	kick = 0
	cooldown = maxf(cooldown, 0.18)

func reload() -> void:
	if reload_time <= 0 and ammo[weapon] < MAG[weapon] and reserve[weapon] > 0:
		reload_time = RELOAD[weapon]

func switch_mode(active: bool) -> void:
	if field:
		remove_child(field)
		field.queue_free()
		field = null
	avatar.condition = "ready"
	avatar.item = ""
	avatar.treating = false
	avatar.swing = 0
	avatar.toss = 0
	avatar.set_gear("player", 1, 0)
	restart(moving_targets)
	props.enable_targets(not active)
	player.collision_mask = 1 | 4
	if active:
		player.collision_mask |= 16
		field = preload("res://field.gd").new()
		add_child(field)
		field.setup(self, armor_level, difficulty)
		zoom = 23.5
		_move_camera(1.0)

func restart(moving: bool) -> void:
	moving_targets = moving
	motion_time = 0
	props.reset(moving)
	for mark in impacts:
		mark.queue_free()
	impacts.clear()
	props.set_swing(0, moving)
	player.position = SPAWN
	player.velocity = Vector3.ZERO
	ammo = MAG.duplicate()
	reserve = RESERVE.duplicate()
	elapsed = 0
	shots = 0
	hits = 0
	cooldown = 0
	reload_time = 0
	kick = 0
	heat = 0
	hit_time = 0
	flash_time = 0
	trigger = false
	tapped = false
	zoom = 27.5
	_move_camera(1.0)

func _physics_process(dt: float) -> void:
	if paused:
		return
	var finished: bool = not field and hits == props.plates.size()
	var direction := Vector3(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), 0,
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))).normalized()
	if field:
		field.advance(dt, direction != Vector3.ZERO)
	crouching = Input.is_key_pressed(KEY_CTRL) and (not field or field.me.condition == "ready")
	var speed := 2.1 if crouching else 4.55
	if field and field.me.condition != "ready":
		speed = 1.15 if field.me.condition == "down" else 0.0
	player.velocity = direction * speed
	player.move_and_slide()
	player.position.y = 0.0
	_move_camera(dt)
	if not finished and not field:
		if shots > 0:
			elapsed += dt
		if moving_targets:
			motion_time += dt
			props.set_swing(motion_time, true)
	kick = move_toward(kick, 0, dt * 6.3)
	heat = move_toward(heat, 0, dt * 0.84)
	cooldown = maxf(0, cooldown - dt)
	hit_time = maxf(0, hit_time - dt)
	flash_time = maxf(0, flash_time - dt)
	if reload_time > 0:
		reload_time = maxf(0, reload_time - dt)
		if reload_time == 0:
			var added := mini(MAG[weapon] - ammo[weapon], reserve[weapon])
			ammo[weapon] += added
			reserve[weapon] -= added
	if not pointer_seen:
		mouse = camera.unproject_position(Vector3(0, 1.29, -3.6))
	_aim_at_cursor(dt)
	if field:
		field.interact(dt)
	var armed: bool = not field or (field.me.condition == "ready" and not field.equipped)
	if armed and not finished and (tapped or trigger) and cooldown <= 0 and reload_time <= 0:
		if ammo[weapon] > 0:
			fire()
	if field:
		field.act(dt)
	tapped = false
	hud.queue_redraw()

func _aim_at_cursor(dt: float) -> void:
	var ray := camera.project_ray_normal(mouse)
	var start := camera.project_ray_origin(mouse)
	var y := 0.78 if crouching else 1.32
	aim = start + ray * ((y - start.y) / ray.y)
	# A crouching shooter can still point upwards at a visible plate. Picking
	# the plate does not override the following muzzle obstruction check.
	var pick := PhysicsRayQueryParameters3D.create(start, start + ray * camera.far, (1 | field.HIT_MASK) if field else 2)
	var contact := get_world_3d().direct_space_state.intersect_ray(pick)
	if not contact.is_empty() and contact.collider.collision_layer != 1:
		aim = contact.position
	# Match the centre of the bore despite the small shoulder offset.
	var flat := aim - player.position
	flat.y = 0
	if field and field.me.condition != "ready":
		if player.velocity.length_squared() > 0.01:
			avatar.rotation.y = atan2(-player.velocity.x, -player.velocity.z)
	elif flat.length() > 0.2:
		avatar.rotation.y = atan2(-flat.x, -flat.z) + asin(0.13 / flat.length())
	avatar.update_pose(dt, avatar.basis.inverse() * player.velocity, crouching,
		weapon == 1, kick, reload_time > 0)
	# Gameplay ray stays stable while the visible gun kicks. Include the section
	# from the shoulder to the muzzle, so a barrel can't shoot through cover.
	origin = player.position + avatar.basis.x * 0.13 + Vector3.UP * y
	aim_dir = origin.direction_to(aim) if flat.length() > 0.2 else -avatar.basis.z
	var trace := shot_trace(0)
	endpoint = trace.position
	blocked = trace.collider != null and trace.collider.collision_layer == 1
	on_target = trace.collider != null and not blocked
	spread = (0.005 + heat * 0.038) if weapon == 0 else (0.016 + heat * 0.108)
	spread += player.velocity.length() * 0.005
	if crouching:
		spread *= 0.76
	if field and field.difficulty == 0:
		spread *= 0.7

func shot_trace(angle: float, elevation := 0.0) -> Dictionary:
	var dir := aim_dir.rotated(Vector3.UP, angle)
	if elevation != 0:
		dir = dir.rotated(avatar.basis.x, elevation)
	var end := origin + dir * MAX_RANGE
	var query := PhysicsRayQueryParameters3D.create(origin, end, (1 | field.HIT_MASK) if field else 3)
	query.hit_from_inside = true
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return {"position": end, "collider": null} if result.is_empty() else result

func fire() -> void:
	ammo[weapon] -= 1
	shots += 1
	cooldown = RATE[weapon]
	kick = 1
	flash_time = 0.065
	heat = minf(1.0, heat + (0.29 if weapon == 0 else 0.215))
	var actual := shot_trace(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread) if field else 0.0)
	var end: Vector3 = actual.position
	var start := avatar.muzzle_position()
	if origin.distance_to(end) > origin.distance_to(start):
		_tracer(start, end)
	if actual.collider != null:
		_sparks(end, actual.collider.collision_layer == 2)
		if actual.collider.collision_layer == 1:
			_impact(end)
	if field:
		field.gunshot(actual)
	elif actual.collider in props.plates:
		props.knock(actual.collider)
		hit_time = 0.21
		hits += 1
		if hits == props.plates.size():
			var index := int(moving_targets)
			if best[index] == 0 or elapsed < best[index]:
				best[index] = elapsed

func _impact(p: Vector3) -> void:
	# A short history of marks makes it possible to compare bursts with taps.
	if impacts.size() >= 36:
		impacts.pop_front().queue_free()
	var mark := MeshInstance3D.new()
	var pit := SphereMesh.new()
	pit.radius = 0.052
	pit.height = pit.radius * 2
	pit.radial_segments = 8
	pit.rings = 4
	pit.material = _glow(Color("41362a"))
	mark.mesh = pit
	add_child(mark)
	mark.position = p
	impacts.append(mark)

func _tracer(start: Vector3, end: Vector3) -> void:
	var beam := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.034, 0.034, start.distance_to(end))
	beam.mesh = shape
	beam.material_override = _glow(FLASH)
	add_child(beam)
	beam.position = (start + end) / 2
	beam.look_at(end)
	var tween := beam.create_tween()
	tween.tween_property(beam, "transparency", 1.0, 0.095)
	tween.tween_callback(beam.queue_free)

func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

func _sparks(p: Vector3, scored: bool) -> void:
	var chips := CPUParticles3D.new()
	chips.amount = 15 if scored else 8
	chips.one_shot = true
	chips.lifetime = 0.38
	chips.explosiveness = 1.0
	chips.gravity = Vector3.DOWN * 14.0
	chips.direction = Vector3.UP
	chips.spread = 78
	chips.initial_velocity_min = 1.4
	chips.initial_velocity_max = 4.3
	var shape := BoxMesh.new()
	shape.size = Vector3(0.055, 0.11, 0.05)
	shape.material = _glow(FLASH if scored else Color("efc592"))
	chips.mesh = shape
	chips.finished.connect(chips.queue_free)
	add_child(chips)
	chips.position = p
	chips.emitting = true
