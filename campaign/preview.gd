extends Node3D

const DB := preload("res://campaign/map_db.gd")
const State := preload("res://campaign/facility_state.gd")
const Builder := preload("res://campaign/map_builder.gd")
const Terrain := preload("res://campaign/terrain.gd")
const MapTable := preload("res://campaign/map_table.gd")
const WINDOW_TITLE := "ESCAPE FROM WW2    /    ALPHA 03A-R    ·    CAMPAIGN"
const Scout := preload("res://campaign/scout.gd")
const HUD := preload("res://campaign/preview_hud.gd")
const PITCH := 49.0
const STREET_YAW := -0.38
const FOOT_WIDTH := 45.0
const REACH := 33.0

var data: Dictionary
var state: State
var world: Builder
var camera: Camera3D
var scout: Scout
var table: MapTable
var quay: Node3D
var overlay: HUD
var focus := Vector2.ZERO
var zoom := 146.0
var street_yaw := STREET_YAW
var contours := true
var _eye_y := 0.0
var _facades: Array[ShaderMaterial] = []
var walking := false
var yaw := -0.49
var tilt := 34.0
var load_ms: float
var build_ms: float
var _sessions := {}
var _fuel_cleared := {}
var _cursor := Vector2.ZERO
var _lead := Vector2.ZERO
var _refresh := 0.0
var _clock_visible := false
var _foreground_limit := -1


func _ready() -> void:
	if OS.has_feature("release_demo") or "--demo" in OS.get_cmdline_user_args() or "--demo" in OS.get_cmdline_args():
		get_tree().change_scene_to_file.call_deferred("res://range.tscn")
		return
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	DisplayServer.window_set_title(WINDOW_TITLE)
	camera = Camera3D.new()
	scout = Scout.new()
	table = MapTable.new()
	overlay = HUD.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.near = 0.5
	add_child(camera)
	var ink := MeshInstance3D.new()
	var screen := QuadMesh.new()
	screen.size = Vector2(2,2)
	ink.mesh = screen
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.extra_cull_margin = 2048
	var stroke := ShaderMaterial.new()
	stroke.shader = preload("res://campaign/battle_ink.gdshader")
	stroke.render_priority = -100
	ink.material_override = stroke
	camera.add_child(ink)
	add_child(scout)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(overlay)
	layer.add_child(table)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	table.map_requested.connect(_select_map)
	table.restart_requested.connect(_restart)
	table.inspect.connect(inspect)
	table.walk_requested.connect(land)
	table.close_requested.connect(toggle_table)
	table.changed.connect(_sync)
	overlay.map_requested.connect(toggle_table)
	overlay.mode_requested.connect(toggle_mode)
	switch_map(DB.IDS[0])


func _select_map(id: String) -> void:
	if quay:
		return
	if id == MapTable.SKIRMISH and data.id == "poland_1939":
		quay = preload("res://campaign/skirmish/match.gd").new()
		quay.data = data
	elif id == MapTable.QUAY_ID:
		quay = preload("res://campaign/quay/tidegate.tscn").instantiate()
	else:
		switch_map(id)
		return
	# Keep the survey in memory, outside the active physics and lighting world.
	# Only the selected match processes input and time until the player returns.
	quay.return_requested.connect(_return_to_table, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	table.hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	remove_child(world)
	add_child(quay)
	quay.camera.make_current()


func _return_to_table() -> void:
	remove_child(quay)
	quay.queue_free()
	quay = null
	add_child(world)
	camera.make_current()
	process_mode = Node.PROCESS_MODE_INHERIT
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_title(WINDOW_TITLE)
	_show_table(true)


func _exit_tree() -> void:
	# Quitting directly from Tidegate must also release the detached terrain.
	if quay and is_instance_valid(world) and not world.get_parent():
		world.free()


# A second preview used to draw the whole map at full speed behind
# the active window. Do not change the host frame rate when embedded.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_inside_tree() and get_tree().current_scene == self and world and _foreground_limit < 0:
			_foreground_limit = Engine.max_fps
			Engine.max_fps = 15 if _foreground_limit == 0 else mini(15,_foreground_limit)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_EXIT_TREE:
		if _foreground_limit >= 0:
			Engine.max_fps = _foreground_limit
			_foreground_limit = -1


func _apply_contours() -> void:
	for node in world.ground.get_children():
		if node is MeshInstance3D and node.material_override is ShaderMaterial:
			var paint: ShaderMaterial = node.material_override
			if paint.shader == Terrain.Ground:
				paint.set_shader_parameter("contours",contours)
	overlay.contours = contours


func _restart() -> void:
	if state.winner:
		_sessions.erase(data.id)
		switch_map(data.id)


func switch_map(id: String) -> void:
	if data.get("id") == id and _sessions.has(id):
		return
	var started := Time.get_ticks_usec()
	var next := DB.load_map(id)
	load_ms = (Time.get_ticks_usec()-started) / 1000.0
	if next.is_empty():
		return
	if world:
		scout.leave_mount()
		remove_child(world)
		world.queue_free()
	data = next
	if not _sessions.has(id):
		_sessions[id] = State.new(data)
		_fuel_cleared[id] = []
	state = _sessions[id]
	started = Time.get_ticks_usec()
	world = Builder.new()
	add_child(world)
	world.build(data)
	_facades.clear()
	for group in world.find_children("*","MultiMeshInstance3D",true,false):
		var mat: Material = group.material_override
		if mat is ShaderMaterial and mat.shader == preload("res://campaign/building_weather.gdshader") and not mat in _facades:
			_facades.append(mat)
	_apply_contours()
	_sync()
	build_ms = (Time.get_ticks_usec()-started) / 1000.0
	table.chart.ground = world.ground
	table.chart.city = world.city
	table.chart.tram_stops = world.tramway.stops
	table.setup(data, state)
	inspect(Terrain.point(data.hq_bases[0].pos))
	toggle_table()


func _sync() -> void:
	_clock_visible = state.intel.status == "active"
	for id in state.facilities:
		var record: Dictionary = state.facilities[id]
		_clock_visible = _clock_visible or record.status == "destroyed"
		world.landmarks.set_facility(id,record.status,record.faction)
	for id in state.zones:
		world.landmarks.set_zone(id,state.zones[id])
	for id in _fuel_cleared[data.id]:
		world.landmarks.set_facility(id,"destroyed",data.factions.defend)
	if state.winner:
		_clock_visible = false


func toggle_table() -> void:
	_show_table(not table.visible)


func _show_table(open: bool) -> void:
	_cursor = Vector2.ZERO
	table.visible = open
	overlay.visible = not open
	world.visible = not open
	camera.visible = not open
	scout.visible = walking and not open
	if open:
		table.chart.focus_height = scout.position.y if walking else world.ground.height_at(focus)
		if world.ground.swim_depth(focus) > 0.0:
			table.chart.focus_height = Terrain.LAKE_LEVEL
		table.chart.focus = focus
		table.refresh()
		_refresh = 0.2


func inspect(p: Vector2) -> void:
	scout.leave_mount()
	var leaving_street := walking and not table.visible
	walking = false
	for mat in _facades:
		mat.set_shader_parameter("scout",Vector3.DOWN*500)
	focus = p.clamp(world.ground.bounds.position,world.ground.bounds.end)
	_show_table(false)
	_lead = Vector2.ZERO
	zoom = 96.0
	# Frame both ladders when the player picks a rooftop. Never turn the
	# camera during a climb or when switching back to flight on the street.
	for deck: Dictionary in world.city.terraces:
		if not leaving_street and deck.foot.is_equal_approx(p):
			var side: float = deck.face.x if deck.face.x else deck.upper.face.x
			yaw = 0.7 if side > 0 else -0.7
			street_yaw = yaw
			tilt = 41.0
			zoom = maxf(38.0,deck.rim.size.length()*2.45)
			break
	for zone in data.zones:
		if Terrain.point(zone.pos) == p:
			if zone.landmark == "crossroads_town":
				zoom = 146.0
			elif zone.tier == "large":
				zoom = 180.0
			elif zone.landmark == "lake_watch":
				zoom = 240.0
			elif zone.landmark == "grain_silo":
				zoom = 132.0
	camera.size = zoom
	world.update_roofs(focus,false,1)
	_view(0.0)


func land() -> void:
	if not walking:
		scout.land(world,focus)
		focus = scout.feet()
	walking = true
	_eye_y = scout.position.y
	_lead = Vector2.ZERO
	camera.size = FOOT_WIDTH
	_show_table(false)
	_view(0.0)


func toggle_mode() -> void:
	if walking:
		inspect(scout.feet())
	else:
		land()


func _input(event: InputEvent) -> void:
	if not world:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_TAB,KEY_ESCAPE]:
			toggle_table()
			get_viewport().set_input_as_handled()
			return
	if not table.visible and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		if walking:
			street_yaw -= event.relative.x * 0.006
			_cursor = Vector2.ZERO
			return
		yaw -= event.relative.x * 0.006
		tilt = clampf(tilt - event.relative.y * 0.24,20,68)
	if not table.visible and walking and event is InputEventMouseMotion:
		var size := get_viewport().get_visible_rect().size
		_cursor = (event.position - size * 0.5) * 2 / size


func _unhandled_input(event: InputEvent) -> void:
	if not world or table.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if scout.mounted and event.keycode in [KEY_R,KEY_T,KEY_SPACE]:
			return
		match event.keycode:
			KEY_C:
				contours = not contours
				_apply_contours()
			KEY_F:
				toggle_mode()
			KEY_HOME:
				if walking:
					street_yaw = STREET_YAW
				else:
					focus = Vector2.ZERO
					yaw = 0.0
					tilt = 34.0
					zoom = _overview_width()
			KEY_SPACE:
				if walking:
					scout.climb(world)
			KEY_R:
				var site := _claim_target()
				if site and state.capture(site):
					_sync()
					_show_table(true)
					return
				var sector := _sector()
				if sector.is_empty():
					return
				var side := "defend" if sector.get("side") == "attack" else "attack"
				if state.capture_zone(sector.id,side):
					_sync()
					_show_table(true)
			KEY_T:
				var location := _intel_location(_sector())
				if location and (state.sell_intel(location) or state.raid(location)):
					_sync()
					_show_table(true)
			KEY_E:
				if walking and scout.use_mount(world):
					focus = scout.feet()
					_lead = Vector2.ZERO
					_view(0.0)
					return
				var id := _target()
				if id.is_empty():
					return
				if world.landmarks.fuel.has(id):
					_fuel_cleared[data.id].append(id)
				elif not state.demolish(id):
					return
				_sync()
				world.landmarks.blast(id)
	elif event is InputEventMouseButton and event.pressed and not walking:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(35,zoom / 1.19)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(_overview_width(),zoom * 1.19)


# At full zoom leave both map edges clear of the title and control bar.
func _overview_width() -> float:
	var screen := get_viewport().get_visible_rect().size
	# At Home the view faces north. Project the relief too, especially the
	# Norwegian ridge, and leave a separate inset for each HUD strip.
	var box := world.ground.land_mesh.get_aabb()
	var centre := world.ground.height_at(Vector2.ZERO) + 9.0
	var pitch := deg_to_rad(62.0)
	var depth := world.ground.bounds.size.y * 0.5 * sin(pitch)
	var north := depth + maxf(0,box.end.y-centre)*cos(pitch)
	var south := depth + maxf(0,centre-box.position.y)*cos(pitch)
	var scale := maxf(north/(screen.y*0.5-96),south/(screen.y*0.5-68))
	return maxf(data.size_m[0] * 1.08,scale * screen.x)


func _target() -> String:
	if not walking or state.winner or scout.swimming or not scout.climbing.is_empty() or scout.recovery > 0.0:
		return ""
	var id := world.landmarks.nearby_target(scout.position)
	if state.facilities.has(id) and state.facilities[id].status != "active":
		return ""
	return id


func _claim_target() -> String:
	if not walking or state.winner or scout.swimming or scout.climbing or scout.recovery > 0.0:
		return ""
	var id := world.landmarks.nearby_target(scout.position,true)
	if not state.facilities.has(id):
		return ""
	var f: Dictionary = state.facilities[id]
	return id if f.status != "captured" and f.site.capturable else ""


func _sector() -> Dictionary:
	if walking and not state.winner and not scout.swimming and scout.climbing.is_empty() and scout.recovery <= 0.0:
		for zone in data.hq_bases + data.zones:
			if focus.distance_to(Terrain.point(zone.pos)) <= zone.radius:
				return zone
	return {}


func _intel_location(sector: Dictionary) -> String:
	if not walking or state.winner or scout.swimming or state.intel.status != "active" or not scout.climbing.is_empty() or scout.recovery > 0.0:
		return ""
	if sector and state.extraction_open(sector.id):
		return sector.id
	for poi in data.pois:
		if poi.id == state.intel.quest.target_poi and focus.distance_to(Terrain.point(poi.pos)) < DB.POI_RADIUS:
			return poi.id
	return ""


func _field_prompt() -> String:
	var site := _claim_target()
	if site:
		return "R   接管" + state.facilities[site].site.short_name
	var sector := _sector()
	var location := _intel_location(sector)
	if location:
		if sector.get("side") == "attack":
			return "T   出售情報　／　R   模擬失守"
		return "T   出售情報" if state.zones.has(location) else "T   模擬突襲目標"
	if sector.is_empty():
		return ""
	if sector.get("side") == "attack":
		return "R   模擬我方 FOB 失守"
	if state.zones[sector.id] == data.factions.attack:
		return "已佔領　補給及撤離點開放" if sector.extraction else "據點已佔領"
	return "R   模擬攻陷敵軍 HQ" if sector.has("side") else "R   模擬佔領" + sector.short_name


func _physics_process(dt: float) -> void:
	if not world or table.visible:
		return
	var move := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	var vertical := -move.y
	move = move.normalized()
	if walking:
		scout.step(world,dt,move.rotated(-street_yaw),_mouse_ground().rotated(-street_yaw),Input.is_physical_key_pressed(KEY_CTRL),vertical)
		focus = scout.feet()
	else:
		var speed := clampf(camera.size * 0.58, 24, 205)
		yaw += (float(Input.is_physical_key_pressed(KEY_Q))-float(Input.is_physical_key_pressed(KEY_E))) * dt * 1.38
		focus += move.rotated(-yaw) * dt * speed * (3.2 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		focus = focus.clamp(world.ground.bounds.position,world.ground.bounds.end)


func _process(dt: float) -> void:
	if not world:
		return
	var timed_intel: bool = state.intel.status == "active"
	if state.tick(dt) or (timed_intel and state.intel.status == "expired"):
		_sync()
		table.refresh()
	if table.visible:
		_refresh -= dt
		if _clock_visible and _refresh <= 0:
			_refresh = 0.2
			table.refresh()
		return
	world.update_roofs(focus,walking and scout.platform.is_empty() and scout.climbing.is_empty(),dt)
	_view(dt)


func _mouse_ground() -> Vector2:
	var size := get_viewport().get_visible_rect().size
	return _cursor * Vector2(1,size.y / size.x / sin(deg_to_rad(PITCH))) * FOOT_WIDTH * 0.5


# Follow Alpha 02's fixed screen origin and circular reach. Reserve vertical
# space for the compass and prompt so the scout stays on screen at both poles.
func _look() -> Vector2:
	var extent := _cursor.abs().max_axis_index()
	var fraction := absf(_cursor[extent])
	if fraction <= 0.001:
		return Vector2.ZERO
	var edge := _mouse_ground() / fraction
	var size := get_viewport().get_visible_rect().size
	var direction := edge.normalized()
	var depth := (size.y * 0.5 - 64) * FOOT_WIDTH / size.x / sin(deg_to_rad(PITCH))
	var distance := minf(maxf(0,REACH-edge.length()), depth / maxf(0.001,absf(direction.y)))
	return direction * distance * minf(1,fraction)


func _view(dt: float) -> void:
	var target := Terrain.world(focus)
	if world.ground.lake_surface:
		world.ground.lake_surface.follow(scout, walking, dt)
	if walking:
		if not scout.mounted:
			_lead = _lead.lerp(_look(),1.0-exp(-11.0*dt))
		var feet := scout.get_global_transform_interpolated().origin
		for mat in _facades:
			mat.set_shader_parameter("scout",feet+Vector3.UP*0.93)
			mat.set_shader_parameter("eye_frame",Basis(Vector3.UP,street_yaw)*Basis(Vector3.RIGHT,-deg_to_rad(PITCH)))
		# Absorb little steps at kerbs and trench mouths without damping XZ aim.
		_eye_y = lerpf(_eye_y,feet.y,1.0-exp(-14.0*dt)) if dt > 0.0 else feet.y
		# In the orthographic walk camera the cursor offset is relative to screen centre.
		# Lock that origin to the traverse axis, including after rotating the view.
		if scout.mounted:
			target = scout.mounted.pos
		else:
			target = feet + Terrain.world(_lead.rotated(-street_yaw),scout.avatar.STANDING_BORE+_eye_y-feet.y)
	else:
		camera.size = lerpf(camera.size,zoom,1.0-exp(-10.0*dt))
		target.y = world.ground.height_at(focus) + minf(camera.size * 0.068,9.0)
	camera.rotation_degrees.x = -PITCH if walking else -lerpf(tilt,62,smoothstep(390,1050,camera.size))
	camera.rotation.y = street_yaw if walking else yaw
	var distance := maxf(68,camera.size * 1.03)
	if not walking:
		distance = maxf(distance,(camera.size * 0.39 + 32) / -sin(camera.rotation.x))
	camera.position = target + camera.basis.z * distance
	# Preserve ground at the top edge of taller displays when on the silo.
	camera.far = 216.0 if walking else distance * 2.0 + 104.0
	world.track_weather(target,camera.size)
	overlay.update_view(table.font,data,camera,scout,world,focus,walking,state,_target(),_field_prompt())
