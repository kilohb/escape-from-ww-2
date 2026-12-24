extends SceneTree

# Render-only proportion comparison. No game scenes, hitboxes or source meshes are edited.
const HEAD := [1.0, 0.88, 0.78]
const WIDTH := [1.0, 0.93, 0.87]
const TITLES := ["A   原有比例", "B   現有比例", "C   明顯修長"]
const SIZE := Vector2i(1440, 900)
var face := SystemFont.new()

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = SIZE
	face.font_names = PackedStringArray(["Microsoft JhengHei", "Noto Sans TC", "Noto Sans CJK TC"])
	face.font_weight = 700
	var panel := ColorRect.new()
	panel.size = SIZE
	panel.color = Color("152c29")
	root.add_child(panel)
	for i in 3:
		_caption(TITLES[i], i * 480, 9, 480, 34, Color("f9f4de"))
		_caption("頭部 %d%%    /    身闊 %d%%" % [roundi(100 * HEAD[i]), roundi(100 * WIDTH[i])],
			i * 480, 56, 480, 22, Color("aad5bc"))
	_stage(98, 480, 7.3, 13.0)
	_caption("遊戲視角    /    52° 斜俯視", 0, 580, 1440, 24, Color("f9f4de"))
	_stage(622, 278, 14.0, 52.0)
	for frame in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if picture.get_size() != SIZE or picture.save_png("res://art/FigureStudy.png") != OK:
		push_error("Could not render the character study at the intended resolution")
		quit(1)
		return
	print("FIGURE STUDY  ", picture.get_size(), "  3 variants / 2 views")
	quit()

func _caption(text: String, x: int, y: int, w: int, points: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x, y)
	label.size = Vector2(w, points + 12)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", face)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	root.add_child(label)

func _stage(y: int, h: int, span: float, pitch: float) -> void:
	var container := SubViewportContainer.new()
	container.position.y = y
	root.add_child(container)
	var view := SubViewport.new()
	view.size = Vector2i(SIZE.x, h)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	container.add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = span
	cam.rotation_degrees.x = -pitch
	cam.position = Vector3.UP * 0.98 + cam.basis.z * 15
	view.add_child(cam)
	var field := pitch > 40
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ebf1ff")
	env.ambient_light_energy = 0.46 if field else 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	env.ssao_enabled = true
	env.ssao_radius = 0.48
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53, -35, 0)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_normal_bias = 0.4
	sun.directional_shadow_max_distance = 28.0
	sun.light_color = Color("ffebc9")
	sun.light_energy = 1.1
	view.add_child(sun)
	if field:
		view.add_child(preload("res://scenery.gd").new())
	else:
		var floor_mesh := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(24, 30)
		var finish := StandardMaterial3D.new()
		finish.albedo_color = Color("a7b3aa")
		plane.material = finish
		floor_mesh.mesh = plane
		view.add_child(floor_mesh)
	for i in 3:
		var actor := preload("res://art_motion.gd").new()
		view.add_child(actor)
		actor.set_gear("player", 1, 1)
		actor.position.x = (i - 1) * span / 3.0 - (0.21 if field else 0.29)
		actor.rotation_degrees.y = -48 if field else -135
		actor.update_pose(0.0, Vector3.ZERO, false, false, 0)
		_shape(actor, HEAD[i], WIDTH[i])

static func _shape(actor, head: float, width: float) -> void:
	# From the frozen standing B pose, only change what differs in A and C.
	var rise: float = (actor.HEAD_SCALE - head) * 0.615
	actor._head.scale = Vector3.ONE * head
	actor._head.position.y += rise
	for part in [actor._body, actor._arms]:
		part.scale.x = width
		part.position.y += rise
	for gun in [actor._rifle, actor._smg]:
		gun.scale.x = 1.0 / width
		gun.position.x = 0.13 / width
	for thigh in actor._legs:
		thigh.position.x *= width / actor.WIDTH
		thigh.position.y += rise
		thigh.scale.x = width
		thigh.scale.y *= 1.0 + rise / actor.LEG_LENGTH
