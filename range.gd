extends Node3D

const SPAWN := Vector3(0, 0, 3.65)
const PITCH := 52.0
const MAG := [5, 30]
const RESERVE := [30, 90]
const RELOAD := [1.4, 1.65]
const RATE := [0.59, 0.095]
const FLASH := Color("ffde82")
const MAX_RANGE := 58.0
const Soldier := preload("res://field_unit.gd")
const VERSION := "ALPHA 01.3"
const VIEW_WIDTHS := [29.0, 35.0, 42.0]
const MAX_VIEW := 88.0

var player := CharacterBody3D.new()
var marker := Node3D.new()
var avatar := preload("res://art_motion.gd").new()
var props := preload("res://range_props.gd").new()
var camera := Camera3D.new()
var sounds := preload("res://weapon_audio.gd").new()
var listener := AudioListener3D.new()
var veil := MeshInstance3D.new()
var shade := ShaderMaterial.new()
var lens := ColorRect.new()
var glass := ShaderMaterial.new()
var lens_amount := 0.0
var look_phase := 0.0
var look_offset := Vector3.ZERO
var pan := Vector3.ZERO
var pan_start := Vector3.ZERO
var glass_start := 0.0
var raising := false
var view_width := 27.5
var view_preset := 0
var view_notice := 0.0
var pause_on_focus_loss := true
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
var best := [0.0, 0.0, 0.0, 0.0]
var long_range := false
var observing := false
var scoped := false
var stance_motion := 0.0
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
var no_hp := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_title("ESCAPE FROM WW2   /   " + VERSION)
	_lighting()
	var scenery := preload("res://scenery.gd").new()
	add_child(scenery)
	add_child(props)
	add_child(player)
	add_child(sounds)
	# Positional fire follows the soldier, independent of the 35 m camera pan.
	player.add_child(listener)
	listener.position.y = avatar.STANDING_BORE
	listener.make_current()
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
	# A thin rim stays legible on pale dirt. Both rings sit below the boots.
	add_child(marker)
	for rim in [true, false]:
		var ring := MeshInstance3D.new()
		var band := TorusMesh.new()
		band.inner_radius = 0.52 if rim else 0.55
		band.outer_radius = 0.65 if rim else 0.62
		band.rings = 56
		band.ring_segments = 6
		band.material = _glow(Color("143235") if rim else Color("70fff0"))
		ring.mesh = band
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.scale.y = 0.08
		ring.position.y = 0.025 if rim else 0.038
		marker.add_child(ring)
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
	# Read scene depth before drawing the lens or HUD so the mask follows roofs
	# and the ground independently, even with the camera tilted and panned.
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	veil.mesh = quad
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.position.z = -1
	shade.shader = preload("res://sight.gdshader")
	shade.set_shader_parameter("houses", scenery.houses)
	shade.set_shader_parameter("half_size", Vector2(scenery.BARN_SIZE.x, scenery.BARN_SIZE.z) * 0.5)
	veil.material_override = shade
	camera.add_child(veil)
	veil.hide()
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.shader = preload("res://scope.gdshader")
	lens.material = glass
	layer.add_child(lens)
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.hide()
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
	env.tonemap_exposure = 0.76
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

func sight_angle() -> float:
	return 120.0

func _move_camera(dt: float) -> void:
	var size := get_viewport().get_visible_rect().size
	var aspect_scale := maxf(1.0, size.aspect() / 1.78)
	view_width = lerpf(view_width, zoom, minf(1, dt * 11))
	# Keep distant targets equally readable from all three field views.
	var scope_width := maxf(12, minf(view_width, VIEW_WIDTHS[0]) * 0.78)
	var bias := 1.45 if field else 3.37
	var home := Vector3.FORWARD * bias * clampf((view_width - 12) / 15.5, 0, 1)
	var optical := weapon == 0 and scoped
	# A new press can interrupt a return, even with a different weapon.
	if observing != raising:
		raising = observing
		pan_start = pan
		glass_start = lens_amount
		look_phase = 0.0 if raising else 1.0
	if observing:
		# The mouse sets range and direction relative to the screen, never to
		# the panning camera. Only the initial raise uses the long ease.
		var offset := mouse - size * 0.5
		var axis := Vector3(offset.x, 0, offset.y / sin(deg_to_rad(PITCH)))
		var push := clampf((offset.length() / size.y - 0.015) / 0.365, 0, 1)
		var reach := 35.5 if optical else 29.0 - 18.0 * smoothstep(42.0, MAX_VIEW, view_width)
		var target := axis.normalized() * push * reach
		if optical:
			# Transfer the cursor's former off-centre distance to the pan so
			# that the centre crosshair can still reach the very same targets.
			target += axis * (scope_width * aspect_scale / size.x)
		if look_phase == 0:
			look_offset = target
		else:
			var tracking := look_offset.lerp(target, 1.0 - exp(-24.0 * dt))
			look_offset = look_offset.move_toward(tracking, 108.0 * dt)
		look_phase = minf(1.0, look_phase + dt / (0.55 if optical else 0.40))
		var ease_in := smoothstep(0.0, 1.0, look_phase)
		pan = pan_start.lerp(look_offset, ease_in)
		lens_amount = lerpf(glass_start, float(optical), ease_in)
	else:
		look_phase = maxf(0.0, look_phase - dt / 0.25)
		var ease_out := smoothstep(0.0, 1.0, look_phase)
		pan = home.lerp(pan_start, ease_out)
		lens_amount = glass_start * ease_out
	# Switching weapons also releases observation. Finish the same eased return.
	camera.size = lerpf(view_width, scope_width, lens_amount) * aspect_scale
	marker.position = Vector3(player.position.x, 0, player.position.z)
	marker.scale = Vector3.ONE * maxf(1.0, 20.0 * camera.size / size.x)
	camera.position = Vector3(player.position.x, avatar.STANDING_BORE, player.position.z) + camera.basis.z * 32.0 + pan
	lens.visible = lens_amount > 0.0
	if lens.visible:
		glass.set_shader_parameter("amount", lens_amount)
		glass.set_shader_parameter("aim_uv", reticle() / size)

func reticle() -> Vector2:
	var size := get_viewport().get_visible_rect().size
	var point := mouse.lerp(size * 0.5, lens_amount)
	# Kick after the shot. The crosshair and the next aim ray recover together.
	var rise := 9.0 if weapon == 1 else lerpf(15, 22, lens_amount)
	point.y = maxf(0, point.y - kick * kick * rise)
	return point

func sight_direction() -> Vector3:
	var height := avatar.bore_height(false)
	var offset := reticle() - camera.unproject_position(player.position + Vector3.UP * height)
	if offset.length() < 1.0:
		return -avatar.basis.z
	return Vector3(offset.x, 0, offset.y / sin(deg_to_rad(PITCH))).normalized()

func score_index() -> int:
	return int(moving_targets) + 2 * int(long_range)

func _shade_terrain() -> void:
	var direction := sight_direction()
	shade.set_shader_parameter("feet", Vector2(player.position.x, player.position.z))
	shade.set_shader_parameter("nearby", field.NEAR_SIGHT)
	shade.set_shader_parameter("facing", Vector2(direction.x, direction.z))
	shade.set_shader_parameter("edge", cos(deg_to_rad(sight_angle() * 0.5)))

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
			if e.keycode == KEY_C:
				hud.credits = not hud.credits
				hud.queue_redraw()
			return
		match e.keycode:
			KEY_F2:
				long_range = false
				switch_mode(field == null)
				return
			KEY_F4:
				long_range = not long_range
				switch_mode(false)
				return
			KEY_F6:
				if field:
					field.show_hitboxes = not field.show_hitboxes
				return
			KEY_F7:
				view_preset = (view_preset + 1) % VIEW_WIDTHS.size()
				zoom = _preset_width()
				view_notice = 2.5
				return
			KEY_F8:
				if field:
					no_hp = not no_hp
					switch_mode(true)
					field.say("無 HP 試玩" if no_hp else "原版 HP")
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
				if field:
					field.key_pressed(KEY_SPACE)
				else:
					restart(not moving_targets)
				return
		if field and (field.me.condition != "ready" or field.vaulting):
			return
		match e.keycode:
			KEY_X:
				avatar.crawling = not avatar.crawling
			KEY_CTRL:
				avatar.crawling = false
			KEY_1: select_weapon(0)
			KEY_2: select_weapon(1)
			KEY_F5:
				select_weapon(0)
				scoped = not scoped
				avatar.set_scope(scoped)
				observing = false
				cooldown = maxf(cooldown, 0.35)
			KEY_R:
				if not field or not field.equipped:
					reload()
			_:
				if field:
					field.key_pressed(e.keycode)
	if e is InputEventMouseButton and not paused:
		pointer_seen = true
		mouse = e.position
		if field and field.vaulting:
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			trigger = e.pressed
			if trigger:
				tapped = true
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			observing = e.pressed and (not field or (field.me.condition == "ready" and not field.equipped))
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			view_notice = 0.0
			var step := maxf(2.0, roundf(zoom * 0.09))
			zoom = clampf(zoom + (-step if e.button_index == MOUSE_BUTTON_WHEEL_UP else step), 12, MAX_VIEW)

func _preset_width() -> float:
	return 27.5 if not field and view_preset == 0 else VIEW_WIDTHS[view_preset]

func _notification(what: int) -> void:
	if not pause_on_focus_loss:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and DisplayServer.get_name() != "headless":
		_pause(true)
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		trigger = false
		tapped = false
		observing = false

func _pause(value: bool) -> void:
	paused = value
	hud.credits = false
	observing = false
	if field:
		field.cancel_treatment()
		field.melee_pending = false
		field.vault_pending = false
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
	observing = false
	tapped = false
	trigger = false
	weapon = slot
	sounds.cancel_handling()
	reload_time = 0
	heat = 0
	kick = 0
	cooldown = maxf(cooldown, 0.18)

func reload() -> void:
	if reload_time <= 0 and ammo[weapon] < MAG[weapon] and reserve[weapon] > 0:
		reload_time = RELOAD[weapon]
		sounds.load_rounds(weapon)

func switch_mode(active: bool) -> void:
	veil.visible = active
	if field:
		remove_child(field)
		field.queue_free()
		field = null
	avatar.condition = "ready"
	avatar.item = ""
	avatar.treating = false
	avatar.swing = 0
	avatar.toss = 0
	avatar.vault_phase = 0.0
	avatar.crawling = false
	avatar.set_gear("player", 1, 0)
	props.set_long_range(long_range)
	restart(moving_targets)
	props.enable_targets(not active)
	player.collision_mask = 1 | 4
	if active:
		player.collision_mask |= 16
		field = preload("res://field.gd").new()
		add_child(field)
		field.setup(self, armor_level, difficulty)
		zoom = _preset_width()
		_move_camera(1.0)

func restart(moving: bool) -> void:
	sounds.reset()
	moving_targets = moving
	observing = false
	stance_motion = 0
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
	view_notice = 0.0
	zoom = _preset_width()
	_move_camera(1.0)

func _physics_process(dt: float) -> void:
	if paused:
		return
	view_notice = maxf(0, view_notice - dt)
	var finished: bool = not field and hits == props.plates.size()
	var direction := Vector3(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), 0,
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))).normalized()
	if field:
		field.advance(dt, direction != Vector3.ZERO)
	if field and field.me.condition != "ready":
		avatar.crawling = false
	crouching = Input.is_key_pressed(KEY_CTRL) and not avatar.crawling and (not field or field.me.condition == "ready")
	var speed := 2.55 if Input.is_key_pressed(KEY_SHIFT) else 4.55
	if crouching:
		speed = 2.1
	elif avatar.crawling:
		speed = 1.05
	if observing:
		speed *= 0.87 if weapon == 1 else (0.38 if scoped else 0.66)
	if kick > 0:
		speed *= 0.91 if weapon == 1 else 0.64
	if field and field.me.condition != "ready":
		speed = 1.15 if field.me.condition == "down" else 0.0
	if not field or not field.move_vault(dt, direction):
		player.velocity = direction * speed
		player.move_and_slide()
		player.position.y = 0.0
	var settle := 0.15 if weapon == 1 else (0.65 if scoped else 0.4)
	# Taking a step spoils a steady shot immediately. Only accuracy eases back.
	stance_motion = maxf(player.velocity.length() / 4.55, stance_motion - dt / settle)
	kick = move_toward(kick, 0, dt * 6.3)
	_move_camera(dt)
	if not finished and not field:
		if shots > 0:
			elapsed += dt
		if moving_targets:
			motion_time += dt
			props.set_swing(motion_time, true)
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
	if field:
		field.update_sight()
		_shade_terrain()
	_aim_at_cursor(dt)
	if field:
		field.interact(dt)
	var armed: bool = not field or (field.me.condition == "ready" and not field.equipped and not field.vaulting)
	if armed and not finished and reload_time <= 0:
		if tapped and ammo[weapon] == 0:
			sounds.dry.play()
		elif (tapped or (trigger and weapon == 1)) and ammo[weapon] > 0 and cooldown <= 0:
			fire()
	if field:
		field.act(dt)
	tapped = false
	hud.queue_redraw()

func _aim_at_cursor(dt: float) -> void:
	var pixel := reticle()
	var ray := camera.project_ray_normal(pixel)
	var start := camera.project_ray_origin(pixel)
	var y := avatar.bore_height(crouching)
	aim = start + ray * ((y - start.y) / ray.y)
	# A crouching shooter can still point upwards at a visible plate. Picking
	# the plate does not override the following muzzle obstruction check.
	var pick := PhysicsRayQueryParameters3D.create(start, start + ray * camera.far, (1 | field.HIT_MASK) if field else 2)
	if field:
		pick.exclude = field.unseen
	var contact := get_world_3d().direct_space_state.intersect_ray(pick)
	if not contact.is_empty() and contact.collider.collision_layer != 1:
		aim = contact.position
		if contact.collider is Soldier:
			aim = contact.collider.aim_depth(contact, ray)
	# Match the centre of the bore despite the small shoulder offset.
	var flat := aim - player.position
	flat.y = 0
	if field and (field.vaulting or field.me.condition != "ready"):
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
	var trace := shot_trace(0, 0, true)
	endpoint = trace.position
	blocked = trace.collider != null and trace.collider.collision_layer == 1
	on_target = trace.collider != null and not blocked
	if weapon == 1:
		spread = (0.024 if observing else 0.030) + stance_motion * 0.009 + heat * 0.085
		# Distant targets stay visible. Beyond 20 m, groups open up quickly.
		spread += 0.039 * smoothstep(20.0, 30.0, origin.distance_to(aim))
	elif scoped:
		spread = (0.0088 if observing else 0.043) + stance_motion * 0.115 + heat * 0.057
	else:
		spread = (0.0165 if observing else 0.026) + stance_motion * 0.067 + heat * 0.048
	if crouching:
		spread *= 0.76
	if field and field.difficulty == 0:
		spread *= 0.7

func shot_trace(angle: float, elevation := 0.0, preview := false) -> Dictionary:
	var dir := aim_dir.rotated(Vector3.UP, angle)
	if elevation != 0:
		dir = dir.rotated(avatar.basis.x, elevation)
	var end := origin + dir * MAX_RANGE
	var query := PhysicsRayQueryParameters3D.create(origin, end, (1 | field.HIT_MASK) if field else 3)
	if preview and field:
		query.exclude = field.unseen
	query.hit_from_inside = true
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return {"position": end, "collider": null} if result.is_empty() else result

func fire() -> void:
	ammo[weapon] -= 1
	shots += 1
	cooldown = 1.0 if weapon == 0 and scoped else RATE[weapon]
	var actual: Dictionary
	if field and no_hp:
		actual = field.trial_shot(shot_trace(0), origin, true)
	else:
		actual = shot_trace(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
	kick = 1
	if lens.visible:
		glass.set_shader_parameter("aim_uv", reticle() / get_viewport().get_visible_rect().size)
	flash_time = 0.065
	heat = minf(1.0, heat + (0.29 if weapon == 0 else 0.215))
	var layer: int = actual.collider.collision_layer if actual.collider else 0
	sounds.fired(weapon, layer == 2)
	var end: Vector3 = actual.position
	var start := avatar.muzzle_position()
	if origin.distance_to(end) > origin.distance_to(start) + 1.0:
		_tracer(start, end, weapon == 0 or ammo[1] % 3 == 2)
	if layer == 1 or layer == 2:
		_sparks(end, layer == 2)
		if layer == 1:
			_impact(end)
	if field:
		field.gunshot(actual)
	elif layer == 2:
		props.knock(actual.collider)
		hit_time = 0.21
		hits += 1
		if hits == props.plates.size():
			var index := score_index()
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

func _tracer(start: Vector3, end: Vector3, has_tail := true) -> void:
	var distance := start.distance_to(end)
	# Unseen guards only expose the last two metres of incoming fire.
	if distance < 1.0:
		return
	# The inverted shell outlines the hot core even on pale sunlit ground.
	var pixel := camera.size / get_viewport().get_visible_rect().size.x
	var shell := CapsuleMesh.new()
	shell.radial_segments = 8
	shell.rings = 2
	shell.radius = 4.1 * pixel
	shell.height = 16.0 * pixel
	var rim := _glow(Color("29160c"))
	rim.cull_mode = BaseMaterial3D.CULL_FRONT
	shell.material = rim
	var bullet := MeshInstance3D.new()
	bullet.mesh = shell
	bullet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core := MeshInstance3D.new()
	core.mesh = shell
	core.material_override = _glow(Color("ffb72f"))
	core.scale = Vector3(0.6, 0.74, 0.6)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bullet.add_child(core)
	var tail := minf(18.0 * pixel, distance * 0.25) if has_tail else 0.0
	if has_tail:
		var taper := CylinderMesh.new()
		taper.radial_segments = 6
		taper.rings = 0
		taper.top_radius = 1.9 * pixel
		taper.bottom_radius = 0.0
		taper.height = tail
		taper.material = _glow(Color("ff9e2f"))
		var streak := MeshInstance3D.new()
		streak.mesh = taper
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streak.position.y = -(shell.height + tail) * 0.5
		bullet.add_child(streak)
	# The ray has already decided the hit. Keep the whole visual inside it.
	var direction := start.direction_to(end)
	var half := direction * (shell.height * 0.5)
	bullet.quaternion = Quaternion(Vector3.UP, direction)
	bullet.position = start + half + direction * tail
	add_child(bullet)
	var duration := clampf(distance / 160.0, 0.09, 0.18)
	var flight := bullet.create_tween()
	flight.tween_property(bullet, "position", end - half, duration)
	flight.tween_callback(bullet.queue_free)

func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

func _sparks(p: Vector3, scored: bool) -> void:
	var chips := CPUParticles3D.new()
	chips.amount = 10 if scored else 7
	chips.one_shot = true
	chips.lifetime = 0.24 if scored else 0.32
	chips.explosiveness = 1.0
	chips.gravity = Vector3.DOWN * 11.0
	chips.direction = Vector3.UP
	chips.spread = 82.0 if scored else 65.0
	chips.initial_velocity_min = 2.3 if scored else 0.8
	chips.initial_velocity_max = 5.2 if scored else 2.5
	chips.angular_velocity_max = 420.0
	chips.scale_amount_min = 0.45
	chips.scale_amount_curve = Curve.new()
	chips.scale_amount_curve.add_point(Vector2(0, 1))
	chips.scale_amount_curve.add_point(Vector2(1, 0))
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape := BoxMesh.new()
	shape.size = Vector3(0.04, 0.15, 0.04) if scored else Vector3(0.095, 0.08, 0.075)
	shape.material = _glow(FLASH if scored else Color("d7c7ac"))
	chips.mesh = shape
	chips.position = p
	chips.finished.connect(chips.queue_free)
	add_child(chips)
	chips.emitting = true
