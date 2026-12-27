extends "res://range.gd"

signal return_requested

const Encounter := preload("res://campaign/quay/encounter.gd")
const VISIT := -100
const Sites := Encounter.Sites
var plan_site := 0
const WALKS := [
	["A 軍港", Vector3(11,0,-21.5)],["B 水閘", Vector3(16.7,0,16.8)],
	["雙梯台", Vector3(-19,0,-4)],["渠口", Vector3(-17,0,16.8)]]
var touring := false
var plan_visible := true

# Direct scene launches in the demo must not create any developer map.
func _ready() -> void:
	if demo_mode:
		process_mode = Node.PROCESS_MODE_DISABLED
		pause_on_focus_loss = false
		for unused in [player,marker,avatar,camera,listener,veil,hud]:
			unused.free()
		get_tree().change_scene_to_file.call_deferred("res://village.tscn")
		return
	village = true
	spectating = true
	formation = Battle.FORMATION.duplicate()
	formation.approach = "west"
	hud.free()
	hud = preload("res://campaign/quay/overlay.gd").new()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Only interpolate the soldier. The camera follows its rendered position.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	DisplayServer.window_set_title("ESCAPE FROM WW2    /    潮門海關     5 v 5")
	_lighting()
	for node in get_children():
		if node is DirectionalLight3D:
			node.directional_shadow_max_distance = 135
			node.position = Vector3(-12, 18, 7)
			node.look_at(Vector3.ZERO)
	scenery = preload("res://campaign/quay/map.gd").new()
	add_child(scenery)
	_equip_player()
	_view_setup()
	get_viewport().size_changed.connect(_frame_harbour)
	switch_mode(true)

func _equip_player() -> void:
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

func _view_setup() -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.5
	camera.far = 175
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
	_smoke_mask.resize(8)
	shade.set_shader_parameter("houses", scenery.houses)
	shade.set_shader_parameter("half_size", Vector2.ONE)
	veil.material_override = shade
	camera.add_child(veil)
	veil.hide()
	hud.game = self
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_update_cursor()

func switch_mode(_active: bool) -> void:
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
	select_weapon(0)
	restart(false)
	player.visible = not spectating
	player.collision_layer = 0 if spectating else 8
	player.collision_mask = 0 if spectating else 1 | 4 | Soldier.NPC
	marker.visible = not spectating
	veil.visible = not spectating
	field = Encounter.new()
	add_child(field)
	var teams := formation.duplicate()
	if touring:
		teams.attack = 1
		teams.defend = 0
	var match_seed := rng.randi()
	field.target_site = (match_seed & 1) if spectating or player_side == 1 else plan_site
	field.start(scenery, match_seed, self, teams)
	_update_cursor()
	camera.size = VIEW_WIDTH
	player.reset_physics_interpolation()
	scenery.observe(player, camera, field, spectating, 1.0)
	if spectating:
		_frame_harbour()
	else:
		_move_camera(1.0)
		veil.visible = not touring
	hud.queue_redraw()

func _frame_harbour() -> void:
	if spectating:
		var view := get_viewport().get_visible_rect().size
		camera.size = maxf(94, 76.0 * sin(deg_to_rad(PITCH)) * view.x / maxf(1, view.y - 116))
		camera.position = camera.basis.z * 86.0 + Vector3.FORWARD * 4.55

func over_plan() -> bool:
	return hud.hub_button().has_point(mouse) or (touring and plan_visible and Rect2(20,18,306,278).has_point(mouse))

func _update_cursor() -> void:
	if over_plan():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		super._update_cursor()

func _input(event: InputEvent) -> void:
	var back_key: bool = event is InputEventKey and event.keycode == KEY_F8 and event.pressed and not event.echo
	var back_click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed and hud.hub_button().has_point(event.position)
	if (back_key or back_click) and return_requested.has_connections():
		get_viewport().set_input_as_handled()
		_pause(false)
		process_mode = Node.PROCESS_MODE_DISABLED
		sounds.reset()
		sounds.music(false)
		return_requested.emit()
		return
	if event is InputEventKey and event.keycode == KEY_G:
		hud.queue_redraw()
	if event is InputEventKey and event.keycode == KEY_X and (player.position.y > 0 or field.vaulting):
		return
	super._input(event)
	if event is InputEventMouseMotion and (touring or return_requested.has_connections()):
		_update_cursor()
		if over_plan():
			pointer_seen = false

func _battle_action(key: int) -> bool:
	if not touring and key in [KEY_Z, KEY_C]:
		if spectating or field.winner >= 0 or player_side == 0:
			plan_site = int(key == KEY_C)
			if spectating or field.winner >= 0:
				return super._battle_action(hud.JOIN_ATTACK)
			field.target_site = plan_site
		return true
	if touring and key == KEY_G:
		plan_visible = not plan_visible
		_update_cursor()
		return true
	if touring and key >= VISIT and key < VISIT + WALKS.size():
		switch_mode(true)
		player.position = WALKS[key - VISIT][1]
		player.reset_physics_interpolation()
		pointer_seen = false
		_update_cursor()
		_move_camera(1.0)
		scenery.observe(player, camera, field, false, 1.0)
		return true
	match key:
		KEY_P:
			touring = true
			plan_visible = true
			player_side = 0
			spectating = false
			switch_mode(true)
			return true
		KEY_F9, KEY_F10, KEY_EQUAL, hud.ROUTE:
			return true
		KEY_TAB, hud.JOIN_ATTACK, hud.JOIN_DEFEND:
			touring = false
	return super._battle_action(key)

func roof_speed() -> float:
	var speed := 3.1 if Input.is_key_pressed(KEY_SHIFT) else Soldier.RUN_SPEED
	if crouching:
		speed = Soldier.CROUCH_SPEED
	elif avatar.crawling and _auto_prone == 0:
		speed = Soldier.CRAWL_SPEED
	var gun: Dictionary = WeaponData.GUNS[weapon]
	if not field or not field.equipped:
		speed *= gun.get("speed", 1.0)
	if kick > 0:
		speed *= 0.91 if gun.automatic else 0.64
	if field and field.me.condition != "ready":
		speed = Soldier.CRAWL_SPEED if field.me.condition == "down" else 0.0
	return speed

# Cursor rays come from overhead. Ground-level players must be able to
# select soldiers beneath the arch. Flight, fire and sight use solid geometry.
func _aim_at_cursor(dt: float) -> void:
	if player.position.y == 0.0 and scenery.fade > 0:
		field.unseen.append(scenery.ceiling.get_rid())
		super._aim_at_cursor(dt)
		field.unseen.pop_back()
	else:
		super._aim_at_cursor(dt)

func _process(dt: float) -> void:
	super._process(dt)
	if not paused:
		scenery.observe(player, camera, field, spectating, dt)
