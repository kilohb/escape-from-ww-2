extends Node3D

const SPAWN := Vector3(0, 0, 3.65)
const PITCH := 52.0
const WeaponData := preload("res://weapon_data.gd")
const FLASH := Color("ffde82")
const MAX_RANGE := 85.0
const Soldier := preload("res://field_unit.gd")
const VERSION := "ALPHA 0.2"
const Battle := preload("res://ai/battle.gd")
const PRESETS := [5, 6, 8, 10]
const Props := preload("res://range_props.gd")
const LoadoutUI := preload("res://loadout/loadout_ui.gd")
const VIEW_WIDTH := 45.0
const LOOK_RADIUS := 33.0
const PAN_EDGE := 0.65
const SCOPE_SPEED := 22.0

var player := CharacterBody3D.new()
var marker := Node3D.new()
var avatar := preload("res://art_motion.gd").new()
@export var village := false
var demo_mode := WeaponData.DEMO
var guide := false
static var selected_gun := 0
static var mirrored := false
static var player_side := 0
static var formation := {}
var spectating := false
var scenery
var props: Props
var camera := Camera3D.new()
@onready var sounds := get_node("/root/WeaponAudio")
var listener := AudioListener3D.new()
var veil := MeshInstance3D.new()
var shade := ShaderMaterial.new()
var extended := false
var pan := Vector3.ZERO
var pause_on_focus_loss := true
var hud := preload("res://hud.gd").new()
var weapon := 0
var braced := false
var _auto_prone := 0.0 # Release grace. Zero leaves crawling under manual control.
var ammo: Array[int] = []
var reserve: Array[int] = []
var drill_supply: Soldier.Inventory
var crouching := false
var moving_targets := false
var motion_time := 0.0
var paused := false
var elapsed := 0.0
var shots := 0
var automatic_shots := 0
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
var switch_time := 0.0
var hit_time := 0.0
var flash_time := 0.0
var trigger := false
var tapped := false
var _hold_pan := false
var aim := Vector3.ZERO
var origin := Vector3.ZERO
var aim_dir := Vector3.FORWARD
var endpoint := Vector3.ZERO
var blocked := false
var on_target := false
var aim_distance := 0.0
var spread := 0.0
var mouse := Vector2.ZERO
var pointer_seen := false
var rng := RandomNumberGenerator.new()
var impacts: Array[MeshInstance3D] = []
var start_in_field := true
var field
var armor_level := 1
var difficulty := 1
var loadout_ui: LoadoutUI
var _weapon_revision := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Only interpolate the soldier. The camera follows its rendered position.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	DisplayServer.window_set_title("ESCAPE FROM WW2   /   " + VERSION)
	_lighting()
	village = village or demo_mode
	spectating = village
	if village:
		if formation.is_empty():
			guide = demo_mode
			formation = Battle.formation_options(OS.get_cmdline_user_args())
			if formation.is_empty():
				formation = Battle.FORMATION.duplicate()
		scenery = preload("res://ai/mirror_map.gd").new() if mirrored else preload("res://ai/village_map.gd").new()
	else:
		scenery = preload("res://scenery.gd").new()
	add_child(scenery)
	if not village:
		props = Props.new()
		add_child(props)
	add_child(player)
	avatar.footfall.connect(func(landing: bool):
		sounds.footstep(crouching or Input.is_key_pressed(KEY_SHIFT), landing))
	# Positional fire follows the soldier, independent of the camera pan.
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
	camera.far = 110 if village else 70
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = VIEW_WIDTH
	camera.rotation_degrees.x = -PITCH
	add_child(camera)
	_move_camera(1.0)
	var layer := CanvasLayer.new()
	add_child(layer)
	# Read scene depth before drawing the HUD so the mask follows roofs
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
	hud.game = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_update_cursor()
	rng.randomize()
	if village or start_in_field:
		switch_mode(true)
		if guide:
			_pause(true)
	else:
		restart(false)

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
	return 60.0 if extended else 120.0

func sight_range() -> float:
	var reach: float = WeaponData.GUNS[weapon].sight_range
	return reach if extended else minf(WeaponData.NORMAL_SIGHT, reach)

func _process(dt: float) -> void:
	if paused or spectating or (village and field.winner >= 0):
		return
	if not loadout_ui or not loadout_ui.opened:
		_move_camera(dt, player.get_global_transform_interpolated().origin)
	hud.queue_redraw()

func _move_camera(dt: float, feet := player.position) -> void:
	var size := get_viewport().get_visible_rect().size
	# Measure from the fixed screen centre, so a stationary cursor cannot drift.
	var offset := mouse - size * 0.5
	var edge := (offset * 2.0 / size).abs()
	var extent := maxf(edge.x, edge.y)
	var armed: bool = avatar.dive_left <= 0 and (not field or (field.me.condition == "ready" and not field.equipped and not field.vaulting))
	var optics: bool = WeaponData.GUNS[weapon].sight_range > WeaponData.NORMAL_SIGHT
	var settled: bool = armed and stance_motion <= 0 and optics
	# The middle of the screen holds aim. The outer band steers in either direction.
	var glide := settled and pointer_seen and extent > PAN_EDGE and not is_equal_approx(extent, PAN_EDGE)
	extended = settled and (glide or extended)
	# Use raw mouse displacement, never reticle recoil or the moving player pixel.
	observing = pointer_seen and armed and (extent > 0.50 or extended)
	var ground := Vector3(offset.x, 0, offset.y / sin(deg_to_rad(PITCH))) * camera.size / size.x
	if field and field.equipped and field.kit in field.ROCKETS and pointer_seen:
		# Leave the centre steady. Pushing to any edge reaches the rated range.
		var reach: float = field.DB.ITEMS[field.kit].max_range + 0.5
		var lead := maxf(0, reach - ground.length() / maxf(0.00001, extent))
		var ground_bias := Vector3.FORWARD * avatar.STANDING_BORE / tan(deg_to_rad(PITCH))
		if not tapped and not _hold_pan:
			pan = pan.lerp((ground.normalized() * lead - ground_bias) * smoothstep(0.55, 1.0, extent), 1.0 - exp(-11.0 * dt))
	elif glide and not tapped and not _hold_pan:
		# Translate the current view, so small corrections never pull it across the map.
		var speed := SCOPE_SPEED * smoothstep(PAN_EDGE, 1.0, extent)
		var half_depth := camera.size * 0.5 * minf(1.0, size.y / size.x / sin(deg_to_rad(PITCH)))
		pan = (pan + ground.normalized() * speed * dt).limit_length(sight_range() - 0.5 * half_depth)
	elif not extended and armed and pointer_seen and (not optics or stance_motion < 1.0):
		# The corners already show more ground. Add only the missing distance.
		var edge_dist := ground.length() / maxf(extent, 0.00001)
		var direction := ground.normalized()
		# The gap between item and armour readouts leaves extra room straight ahead.
		var margin := 64.0 + 40.0 * smoothstep(0, 0.12, absf(direction.x))
		var depth := (size.y * 0.5 - margin) * camera.size / size.x / sin(deg_to_rad(PITCH))
		var reach := minf(maxf(0, LOOK_RADIUS - edge_dist), depth / maxf(absf(direction.z), 0.001))
		if not tapped and not _hold_pan:
			var lead := direction * (reach * minf(extent, 1.0))
			pan = pan.lerp(lead, 1.0 - exp(-11.0 * dt))
	elif not extended:
		pan = pan.lerp(Vector3.ZERO, 1.0 - exp(-16.0 * dt))
	marker.position = feet
	marker.scale = Vector3.ONE * maxf(1.0, 20.0 * camera.size / size.x)
	camera.position = feet + Vector3.UP * avatar.STANDING_BORE + camera.basis.z * 32.0 + pan

func reticle() -> Vector2:
	var point := mouse
	# Kick after the shot. The crosshair and the next aim ray recover together.
	point.y = maxf(0, point.y - kick * kick * WeaponData.GUNS[weapon].rise)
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
	shade.set_shader_parameter("sight_range", sight_range())
	shade.set_shader_parameter("facing", Vector2(direction.x, direction.z))
	shade.set_shader_parameter("edge", cos(deg_to_rad(sight_angle() * 0.5)))
	field.thrower.upload_smokes(shade, player.position)

func _battle_action(key: int) -> bool:
	if key == KEY_F9:
		mirrored = false
		get_tree().change_scene_to_file("res://range.tscn" if village else "res://village.tscn")
		return true
	if not village:
		return false
	if key == KEY_F10:
		mirrored = not mirrored
		get_tree().reload_current_scene()
		return true
	if key == hud.JOIN_ATTACK or key == hud.JOIN_DEFEND:
		player_side = int(key == hud.JOIN_DEFEND)
		spectating = false
	elif key == KEY_TAB:
		spectating = not spectating
	elif key == KEY_T:
		pass
	elif not spectating:
		return false
	elif key >= hud.GUN and key < hud.GUN + WeaponData.GUNS.size():
		selected_gun = key - hud.GUN
		hud.queue_redraw()
		return true
	elif key == hud.ROUTE:
		var next := (Battle.APPROACHES.find(formation.approach) + 1) % Battle.APPROACHES.size()
		formation.approach = Battle.APPROACHES[next]
	elif key == KEY_EQUAL:
		var index := PRESETS.find(formation.attack) if formation.defend == 5 else -1
		formation.attack = PRESETS[(index + 1) % PRESETS.size()]
		formation.defend = 5
	else:
		return false
	switch_mode(true)
	return true

func _button_pressed(key: int) -> void:
	if key == hud.HELP:
		guide = true
		_pause(true)
	elif key == hud.RESUME:
		_pause(false)
	elif key in [KEY_M, KEY_BRACKETLEFT, KEY_BRACKETRIGHT]:
		_music_key(key)
	elif key == KEY_Q:
		get_tree().quit()
	else:
		if paused:
			_pause(false)
		if key == hud.SETUP:
			spectating = true
			key = KEY_T
		_battle_action(key)
	sounds.click.play()

func _music_key(key: int) -> void:
	if key == KEY_M:
		sounds.toggle_music()
	else:
		sounds.next_music(1 if key == KEY_BRACKETRIGHT else -1)
	if not paused and not demo_mode:
		hud.music_until = Time.get_ticks_msec() + 1800
	hud.queue_redraw()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_M or (not demo_mode and e.keycode in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT]):
			_music_key(e.keycode)
			return
	if loadout_ui and not paused and (not village or field.winner < 0) and _loadout_input(e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion:
		mouse = e.position
		pointer_seen = true
		if paused or (village and field.winner >= 0):
			hud.queue_redraw()
	if e is InputEventKey and e.pressed and not e.echo:
		if demo_mode:
			if e.keycode == KEY_F1 or (guide and e.keycode in [KEY_SPACE, KEY_ESCAPE]):
				_button_pressed(hud.RESUME if guide else hud.HELP)
				return
			if (KEY_F2 <= e.keycode and e.keycode <= KEY_F10) or (KEY_1 <= e.keycode and e.keycode <= KEY_7):
				return
		if e.keycode == KEY_ESCAPE or e.keycode == KEY_F1:
			_pause(not paused)
			return
		if e.keycode == KEY_F11:
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			return
		if paused:
			if not demo_mode and e.keycode == KEY_C:
				hud.credits = not hud.credits
				hud.queue_redraw()
			return
		if _battle_action(e.keycode):
			return
		if village:
			if spectating or field.winner >= 0 or e.keycode in [KEY_F2, KEY_F3, KEY_F4, KEY_B]:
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
				if avatar.dive_left > 0:
					return
				if field:
					field.key_pressed(KEY_SPACE)
				else:
					restart(not moving_targets)
				return
		if avatar.dive_left > 0 or (field and (field.me.condition != "ready" or field.vaulting)):
			return
		match e.keycode:
			KEY_X:
				var slow := Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_SHIFT)
				if not slow and player.velocity.length() > 3.0 and avatar.can_dive(player):
					avatar.dive(player.velocity)
					tapped = false
					trigger = false
					if field:
						field.cancel_treatment()
						field.vault_pending = false
						field.melee_pending = false
					return
				avatar.crawling = _auto_prone > 0 or not avatar.crawling
				_auto_prone = 0
			KEY_CTRL:
				avatar.crawling = false
				_auto_prone = 0
			KEY_1, KEY_2:
				if loadout_ui:
					var inv: Soldier.Inventory = field.me.inventory
					if inv.select_slot("primary" if e.keycode == KEY_1 else "secondary"):
						apply_loadout()
					else:
						field.say(inv.message)
				else:
					select_weapon(e.keycode - KEY_1)
			KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_F5:
				var gun_index: int = 4 if e.keycode == KEY_F5 else e.keycode - KEY_1
				if not field:
					select_weapon(gun_index)
				elif not village and field.me.inventory.rig != "rig_recruit":
					if field.me.inventory.trial_gun("primary", gun_index):
						apply_loadout()
					else:
						field.say(field.me.inventory.message)
			KEY_R:
				if not field or not field.equipped:
					reload()
			_:
				if field:
					field.key_pressed(e.keycode)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and (paused or village):
			for button in hud.battle_buttons():
				if button[1].has_point(e.position):
					_button_pressed(button[0])
					return
		if paused or spectating or (village and field.winner >= 0):
			return
		pointer_seen = true
		mouse = e.position
		if avatar.dive_left > 0 or (field and field.vaulting):
			return
		trigger = e.pressed
		if trigger:
			tapped = true

func _notification(what: int) -> void:
	if not pause_on_focus_loss:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and DisplayServer.get_name() != "headless":
		_pause(true)
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		trigger = false
		tapped = false
		pointer_seen = false
		observing = false

func _update_cursor() -> void:
	var pointer: bool = paused or spectating or (village and field and field.winner >= 0) or (loadout_ui and loadout_ui.opened)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pointer else Input.MOUSE_MODE_HIDDEN

func _pause(value: bool) -> void:
	paused = value
	if loadout_ui:
		loadout_ui.close()
		loadout_ui.visible = not paused and field.me.condition != "dead" and (not village or field.winner < 0)
	if not paused:
		guide = false
	hud.credits = false
	observing = false
	if field:
		field.cancel_treatment()
		field.melee_pending = false
		field.vault_pending = false
	trigger = false
	tapped = false
	_update_cursor()
	get_tree().paused = paused
	hud.queue_redraw()

func select_weapon(slot: int) -> void:
	var replaced := false
	if loadout_ui:
		var inv: Soldier.Inventory = field.me.inventory
		if slot != inv.weapon:
			if village or not inv.trial_gun("primary", slot):
				return
		replaced = _weapon_revision != inv.weapon_revision
		_weapon_revision = inv.weapon_revision
		if village:
			field.me.weapon = slot
	if field and field.equipped:
		field.equip(false)
		cooldown = maxf(cooldown, 0.18)
	if slot == weapon and not replaced:
		return
	observing = false
	tapped = false
	trigger = false
	weapon = slot
	automatic_shots = 0
	scoped = WeaponData.GUNS[slot].get("scope", false)
	avatar.set_weapon(WeaponData.GUNS[slot].role)
	stance_motion = 1.0
	extended = false
	sounds.cancel_handling()
	reload_time = 0
	switch_time = 1.0 if loadout_ui else 0.0
	heat = 0
	kick = 0
	cooldown = maxf(cooldown, 0.18)

func spare_rounds() -> int:
	if demo_mode:
		return reserve[weapon]
	return field.me.inventory.reserve_count(weapon) if loadout_ui else drill_supply.reserve_count(weapon)

func reload() -> void:
	var gun: Dictionary = WeaponData.GUNS[weapon]
	if switch_time <= 0 and reload_time <= 0 and ammo[weapon] < gun.mag and spare_rounds() > 0:
		reload_time = gun.reload
		sounds.load_rounds(gun.role)

func switch_mode(active: bool) -> void:
	if loadout_ui:
		loadout_ui.queue_free()
		loadout_ui = null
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
	avatar.climbing = false
	avatar.crawling = false
	avatar.set_gear("player", 1, 0)
	if village:
		select_weapon(0)
		restart(false)
		player.visible = not spectating
		player.collision_layer = 0 if spectating else 8
		player.collision_mask = 0 if spectating else 1 | 4 | Soldier.NPC
		marker.visible = not spectating
		veil.visible = not spectating
		field = Battle.new()
		add_child(field)
		field.start(scenery, rng.randi(), self, formation)
		_update_cursor()
		camera.size = VIEW_WIDTH
		if spectating:
			var screen := get_viewport().get_visible_rect().size
			# Keep both village approaches clear of the scoreboard and weapon bar.
			var bottom := 128.0 if demo_mode else 48.0
			var height := screen.y if mirrored else screen.y - 96.0 - bottom
			camera.size = maxf(scenery.span.x + 2, (scenery.span.y + 2) * sin(deg_to_rad(PITCH)) * screen.x / height)
			player.position = Vector3.ZERO
			camera.position = scenery.midpoint + camera.basis.z * 48.0
			if not mirrored:
				camera.position += camera.basis.y * ((96.0 - bottom) * 0.5 * camera.size / screen.x)
		else:
			if not demo_mode:
				_start_loadout()
			player.reset_physics_interpolation()
			_move_camera(1.0)
		return
	props.set_long_range(long_range)
	restart(moving_targets)
	props.enable_targets(not active)
	player.collision_mask = 1 | 4
	if active:
		player.collision_mask |= 16
		field = preload("res://field.gd").new()
		add_child(field)
		field.setup(self, armor_level, difficulty)
		_start_loadout()
		_move_camera(1.0)

func _start_loadout() -> void:
	field.start_loadout()
	ammo = field.me.inventory.ammo
	drill_supply = null
	switch_time = 0
	_weapon_revision = field.me.inventory.weapon_revision
	loadout_ui = LoadoutUI.new()
	loadout_ui.game = self
	loadout_ui.inv = field.me.inventory
	hud.get_parent().add_child(loadout_ui)
	loadout_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _loadout_input(event: InputEvent) -> bool:
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
	if loadout_ui.opened:
		if key in [KEY_ESCAPE, KEY_I, KEY_F]:
			loadout_ui.close()
			_update_cursor()
		else:
			loadout_ui.handle_input(event)
		return true
	if key == KEY_SPACE and field.me.condition == "dead":
		_respawn()
		return true
	if key not in [KEY_I, KEY_F] or field.me.condition != "ready" or field.vaulting or avatar.dive_left > 0:
		return false
	var target: Dictionary = field.nearby_loot() if key == KEY_F else {}
	if key == KEY_F and target.is_empty() and not field.at_rack():
		field.say("行近軍箱或裝備袋再按 F")
		return true
	field.equip(false)
	field.melee_pending = false
	field.vault_pending = false
	loadout_ui.open(target)
	_update_cursor()
	return true

func _update_loadout() -> void:
	var ended: bool = village and field.winner >= 0
	if loadout_ui.opened and (field.me.condition != "ready" or ended):
		loadout_ui.close()
		_update_cursor()
	loadout_ui.visible = field.me.condition != "dead" and not ended

func apply_loadout() -> void:
	select_weapon(field.me.inventory.weapon)
	field.sync_quick()
	avatar.set_gear("player", field.me.helmet, field.me.vest)
	for target in field.loot.duplicate():
		if target.items.is_empty():
			field.loot.erase(target)
			target.node.queue_free()
	_update_loadout()

func _respawn() -> void:
	field.respawn()
	avatar.vault_phase = 0
	avatar.climbing = false
	avatar.crawling = false
	pan = Vector3.ZERO
	cooldown = 0
	kick = 0
	heat = 0
	apply_loadout()
	switch_time = 0
	field.me.sync_pose()
	_move_camera(0)
	field.say("T0 免費新兵　·　行近陣亡裝備袋按 F")

func restart(moving: bool) -> void:
	sounds.reset()
	sounds.music(village and not spectating)
	avatar.stop_dive()
	avatar.dive_cd = 0
	moving_targets = moving
	observing = false
	pan = Vector3.ZERO
	if _auto_prone > 0:
		avatar.crawling = false
		_auto_prone = 0
	stance_motion = float(WeaponData.GUNS[weapon].sight_range > WeaponData.NORMAL_SIGHT)
	motion_time = 0
	if props:
		props.reset(moving)
		props.set_swing(0, moving)
	for mark in impacts:
		mark.queue_free()
	impacts.clear()
	player.position = SPAWN
	player.reset_physics_interpolation()
	player.velocity = Vector3.ZERO
	ammo = []
	reserve.clear()
	if not demo_mode:
		drill_supply = Soldier.Inventory.new()
	for i in WeaponData.GUNS.size():
		ammo.append(WeaponData.GUNS[i].mag)
		if demo_mode:
			reserve.append(WeaponData.GUNS[i].reserve)
		elif drill_supply.reserve_count(i) == 0:
			var id := Soldier.Inventory.DB.ammo_id(i)
			drill_supply.pack.append(Soldier.Inventory.DB.item(id, Soldier.Inventory.DB.ITEMS[id].stack))
	elapsed = 0
	shots = 0
	automatic_shots = 0
	hits = 0
	cooldown = 0
	reload_time = 0
	switch_time = 0
	kick = 0
	heat = 0
	hit_time = 0
	flash_time = 0
	trigger = false
	tapped = false
	_hold_pan = false
	_move_camera(1.0)

func _physics_process(dt: float) -> void:
	if paused:
		return
	if village and field.winner >= 0:
		return
	if spectating:
		field.advance(dt, false)
		field.act(dt)
		hud.queue_redraw()
		return
	var finished: bool = not field and hits == props.plates.size()
	var direction := Vector3(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), 0,
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))).normalized()
	if loadout_ui and loadout_ui.opened:
		direction = Vector3.ZERO
	if field:
		field.advance(dt, direction != Vector3.ZERO)
	if field and field.me.condition != "ready":
		avatar.crawling = false
	crouching = Input.is_key_pressed(KEY_CTRL) and not avatar.crawling and (not field or field.me.condition == "ready")
	var speed := 3.1 if Input.is_key_pressed(KEY_SHIFT) else Soldier.RUN_SPEED
	if crouching:
		speed = Soldier.CROUCH_SPEED
	elif avatar.crawling and _auto_prone == 0:
		speed = Soldier.CRAWL_SPEED
	var gun: Dictionary = WeaponData.GUNS[weapon]
	var running := speed == Soldier.RUN_SPEED and direction != Vector3.ZERO and not avatar.crawling and avatar.dive_left <= 0
	if not field or not field.equipped or loadout_ui:
		speed *= gun.get("speed", 1.0)
	if loadout_ui:
		running = running and not WeaponData.braced(player)
		speed *= field.me.inventory.speed_mult(running)
	if kick > 0:
		speed *= 0.91 if gun.automatic else 0.64
	if field and field.me.condition != "ready":
		speed = Soldier.CRAWL_SPEED if field.me.condition == "down" else 0.0
	var diving := avatar.move_dive(player, dt)
	if not diving and (not field or not field.move_vault(dt, direction)):
		player.velocity = direction * speed
		if village:
			field.Climb.walk(player)
		else:
			player.move_and_slide()
			player.position.y = 0
	var armed: bool = not diving and (not field or (field.me.condition == "ready" and not field.equipped and not field.vaulting))
	braced = armed and WeaponData.braced(player)
	if loadout_ui:
		field.me.normal_run = running and not braced and not field.vaulting and not diving and not field.me.avatar.low_profile()
		if Vector2(player.velocity.x, player.velocity.z).length() > 3.5 or diving or extended:
			field.me.inventory.recon_time = 6.0
	if not avatar.crawling or _auto_prone > 0:
		if not armed or braced or direction != Vector3.ZERO or not gun.get("needs_support", false):
			_auto_prone = 0
		elif trigger and (ammo[weapon] > 0 or _auto_prone > 0) and not finished:
			if _auto_prone == 0:
				stance_motion = 1.0
			_auto_prone = 0.35
		else:
			_auto_prone = maxf(0, WeaponData.cooldown_step(_auto_prone, dt))
		avatar.crawling = _auto_prone > 0
		crouching = crouching and not avatar.crawling
	var settle := WeaponData.settle_time(weapon, avatar.low_profile() or _auto_prone > 0, braced)
	# Taking a step spoils a steady shot immediately. Only accuracy eases back.
	stance_motion = 1.0 if direction != Vector3.ZERO or not armed else maxf(0, stance_motion - dt / settle)
	if stance_motion < 0.00001:
		stance_motion = 0.0
	kick = move_toward(kick, 0, dt * 6.3)
	if stance_motion > 0:
		extended = false
	if not finished and not field:
		if shots > 0:
			elapsed += dt
		if moving_targets:
			motion_time += dt
			props.set_swing(motion_time, true)
	heat = move_toward(heat, 0, dt * WeaponData.COOLING)
	cooldown = WeaponData.cooldown_step(cooldown, dt)
	switch_time = maxf(0, WeaponData.cooldown_step(switch_time, dt))
	hit_time = maxf(0, hit_time - dt)
	flash_time = maxf(0, flash_time - dt)
	if reload_time > 0:
		reload_time = maxf(0, reload_time - dt)
		if reload_time < 0.00001:
			reload_time = 0
			if loadout_ui:
				field.me.inventory.reload_weapon()
			elif drill_supply:
				ammo[weapon] += drill_supply.draw_ammo(weapon, gun.mag - ammo[weapon])
			else:
				var added := mini(gun.mag - ammo[weapon], reserve[weapon])
				ammo[weapon] += added
				reserve[weapon] -= added
	if not pointer_seen:
		mouse = camera.unproject_position(Vector3(0, 1.29, -3.6))
	if field:
		_shade_terrain()
		field.update_sight()
	_aim_at_cursor(dt)
	if field:
		field.interact(dt)
	if armed and not finished and reload_time <= 0 and switch_time <= 0 and (not loadout_ui or not loadout_ui.opened):
		if tapped and ammo[weapon] == 0:
			sounds.dry.play()
		elif (tapped or (trigger and gun.automatic)) and ammo[weapon] > 0 and cooldown <= 0:
			fire()
	if field:
		field.act(dt)
		if loadout_ui:
			_update_loadout()
		if village and field.winner >= 0:
			_update_cursor()
	_hold_pan = tapped
	tapped = false

func _aim_at_cursor(dt: float) -> void:
	var pixel := reticle()
	var ray := camera.project_ray_normal(pixel)
	var start := camera.project_ray_origin(pixel)
	var y := avatar.bore_height(crouching)
	var plane := 0.0 if player.position.y > 0.5 else player.position.y + y
	aim = start + ray * ((plane - start.y) / ray.y)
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
	if avatar.dive_left > 0 or (field and (field.vaulting or field.me.condition != "ready")):
		if player.velocity.length_squared() > 0.01:
			avatar.rotation.y = atan2(-player.velocity.x, -player.velocity.z)
	elif flat.length() > 0.2:
		avatar.rotation.y = atan2(-flat.x, -flat.z) + asin(0.13 / flat.length())
	var gun: Dictionary = WeaponData.GUNS[weapon]
	avatar.update_pose(dt, avatar.basis.inverse() * player.velocity, crouching,
		gun.automatic, kick, reload_time > 0)
	# Gameplay ray stays stable while the visible gun kicks. Include the section
	# from the shoulder to the muzzle, so a barrel can't shoot through cover.
	origin = player.position + avatar.basis.x * 0.13 + Vector3.UP * y
	aim_dir = origin.direction_to(aim) if flat.length() > 0.2 else -avatar.basis.z
	var trace := shot_trace(0, 0, true)
	endpoint = trace.position
	blocked = trace.collider != null and trace.collider.collision_layer == 1
	on_target = trace.collider != null and not blocked
	# The preview trace excludes concealed soldiers. Never leak their range.
	var offset: Vector3 = (trace.collider.position if trace.collider is Soldier else aim) - player.position
	aim_distance = Vector2(offset.x, offset.z).length()
	if field:
		return
	spread = (gun.aimed if observing else gun.spread) + stance_motion * gun.moving + heat * gun.hot
	if gun.has("far_spread"):
		spread += gun.far_spread * smoothstep(20.0, 30.0, aim_distance)
	if avatar.low_profile() or braced:
		spread *= gun.get("prone_spread", 1.0)
	if crouching:
		spread *= 0.76

func _supported() -> bool:
	return avatar.dive_left <= 0 and (_auto_prone == 0 or stance_motion == 0) and WeaponData.can_fire(weapon, avatar.low_profile(), braced)

func aim_chance() -> float:
	if not _supported():
		return 0.0
	if blocked and origin.distance_squared_to(endpoint) < origin.distance_squared_to(aim):
		return 0.0
	return field.trial_chance(aim_distance, true, field.thrower.obscured(origin, endpoint if on_target else aim))

func shot_trace(angle: float, elevation := 0.0, preview := false) -> Dictionary:
	var dir := aim_dir.rotated(Vector3.UP, angle)
	if elevation != 0:
		dir = dir.rotated(avatar.basis.x, elevation)
	var end := origin + dir * MAX_RANGE
	if end.y < 0:
		end = origin - dir * (origin.y / dir.y)
	var query := PhysicsRayQueryParameters3D.create(origin, end, (1 | field.HIT_MASK) if field else 3)
	if preview and field:
		query.exclude = field.unseen
	query.hit_from_inside = true
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return {"position": end, "collider": null} if result.is_empty() else result

func fire() -> void:
	if not _supported() or switch_time > 0:
		return
	if loadout_ui:
		field.me.inventory.recon_time = 6.0
	ammo[weapon] -= 1
	shots += 1
	var gun: Dictionary = WeaponData.GUNS[weapon]
	cooldown = gun.rate + (minf(cooldown, 0.0) if gun.automatic and trigger else 0.0)
	var ends := PackedVector3Array()
	var struck = [] if demo_mode and gun.has("pellets") else null
	var volley := {}
	var steel := false
	var scatter := Vector2.ZERO if field else Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
	for i in gun.get("pellets", 1):
		var offset := scatter
		if gun.has("pellets"):
			offset += WeaponData.pellet_offset(gun, rng)
		var actual := shot_trace(offset.x, offset.y)
		if field:
			actual = field.trial_shot(actual, origin, true)
		ends.append(actual.position)
		var layer: int = actual.collider.collision_layer if actual.collider else 0
		if layer == 1:
			_sparks(actual.position, false)
			_impact(actual.position)
		elif layer == 2:
			_sparks(actual.position, true)
			props.knock(actual.collider)
			steel = true
			hit_time = 0.21
			hits += 1
		if field:
			if struck != null and actual.collider is Soldier:
				actual.collider.pellet_contact(struck)
			if not demo_mode and gun.has("pellets"):
				actual.volley = volley
			field.gunshot(actual)
	if field and not demo_mode and gun.has("pellets"):
		field.resolve_volley(volley, gun, true, origin)
	kick = 1
	flash_time = 0.045
	heat = minf(1.0, heat + gun.heat)
	sounds.fired(gun.role, steel, gun.get("suppressed", false))
	if gun.automatic:
		automatic_shots += 1
	_tracer(avatar.muzzle_position(), ends, gun.automatic and automatic_shots % 4 == 0)
	if steel and hits == props.plates.size():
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

# One short-lived drawing per trigger pull. Project the actual hit paths each
# frame so the streak stays a pixel wide in both the overview and player view.
class ShotEffect extends Node2D:
	var camera: Camera3D
	var start: Vector3
	var ends: PackedVector3Array
	var warm: bool
	var show_muzzle: bool
	var age := 0.0
	var first_frame := true

	func _process(dt: float) -> void:
		if first_frame:
			first_frame = false
			return
		age += dt
		if age >= 0.05:
			queue_free()
		else:
			queue_redraw()

	func _draw() -> void:
		var p := camera.unproject_position(start)
		var tint := Color("ffd486", 0.65) if warm else Color("fff2cc", 0.33 if ends.size() == 1 else 0.19)
		tint.a *= 1.0 - age / 0.05
		for end in ends:
			# Unseen guards only expose the last two metres of incoming fire.
			var tip := camera.unproject_position(end)
			var tail := p if show_muzzle else camera.unproject_position(end.move_toward(start, 2.0))
			draw_line(tail, tip, tint, 1.35 if warm else 1.1, true)
		if not show_muzzle or age >= 0.045:
			return
		var dir := p.direction_to(camera.unproject_position(ends[0]))
		var power := 1.4 if ends.size() > 1 else 1.0
		var size := power * (1.0 - age / 0.045)
		draw_set_transform(p, dir.angle(), Vector2.ONE * size)
		draw_colored_polygon(PackedVector2Array([Vector2(-2,0), Vector2(2,-2), Vector2(4,-6),
			Vector2(5,-2), Vector2(16,0), Vector2(5,2), Vector2(3,6), Vector2(2,2)]), Color("ffb638"))
		draw_colored_polygon(PackedVector2Array([Vector2(-1,0), Vector2(3,-2), Vector2(11,0), Vector2(3,2)]), Color("fffde5"))
		draw_set_transform(p, dir.angle())
		for i in 4:
			var spark := Vector2.RIGHT.rotated([-0.74, -0.24, 0.31, 0.65][i])
			var d := power * (5.0 + age * (330 + i * 70))
			draw_line(spark * d, spark * (d + size * 4), Color("ffeaa3"), 1.25, true)

func _tracer(start: Vector3, ends: PackedVector3Array, warm := false, show_muzzle := true) -> void:
	var fx := ShotEffect.new()
	fx.camera = camera
	fx.start = start
	fx.ends = ends
	fx.warm = warm
	fx.show_muzzle = show_muzzle
	add_child(fx)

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
