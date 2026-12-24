extends SceneTree

# Proposed ADS visibility only. The world, camera and four contacts are identical.
const NAMES := ["衝鋒槍", "步槍", "狙擊槍"]
const REACH := [6.0, 10.0, 15.0]
const WIDTH := [130.0, 76.0, 26.0]
const CONTACTS := [Vector3(-3.45,0,2.0), Vector3(2.75,0,-1.2), Vector3(-0.45,0,-3.4), Vector3(1.0,0,-8.6)]
const HERE := Vector3(0,0,5.0)
const PANEL := Vector2i(476, 628)
const SIZE := Vector2i(1440, 728)
const SPAN := 12.0
const PITCH := 52.0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = SIZE
	var back := ColorRect.new()
	back.color = Color("142a27")
	back.size = SIZE
	root.add_child(back)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft JhengHei","Noto Sans TC","Noto Sans CJK TC"])
	font.font_weight = 700
	for i in 3:
		var title := Label.new()
		title.text = NAMES[i]
		title.add_theme_font_override("font", font)
		title.add_theme_font_size_override("font_size", 33)
		title.add_theme_color_override("font_color", Color("fff5dc"))
		title.size = Vector2(480, 45)
		title.position = Vector2(i * 480, 5)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(title)
		var caption := title.duplicate() as Label
		caption.add_theme_font_size_override("font_size", 22)
		caption.add_theme_color_override("font_color", Color("aed9c0"))
		caption.position.y = 54
		caption.text = "右鍵觀察    %d°   /   %d 米" % [WIDTH[i],REACH[i]]
		root.add_child(caption)
		_lane(i)
	for n in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	if result.get_size() != SIZE or result.save_png("res://art/SightStudy.png") != OK:
		quit(1)
		return
	print("SIGHT STUDY  ", result.get_size())
	quit()

func _lane(index: int) -> void:
	var container := SubViewportContainer.new()
	container.position = Vector2(index * 480 + 2, 100)
	root.add_child(container)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = PANEL
	view.msaa_3d = Viewport.MSAA_4X
	container.add_child(view)
	var scene := preload("res://range.gd").new()
	scene.start_in_field = false
	view.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process_input(false)
	scene.props.enable_targets(false)
	scene.hud.hide()
	scene.player.position = HERE
	scene.avatar.set_gear("player", 1, 1)
	scene.avatar.update_pose(0, Vector3.ZERO, false, index == 0, 0)
	scene.camera.size = SPAN
	scene.camera.position = Vector3(0, 0, -1.2) + scene.camera.basis.z * 32
	var count := 0
	for pos in CONTACTS:
		var offset: Vector3 = pos - HERE
		if offset.length() > REACH[index] or rad_to_deg(offset.angle_to(Vector3.FORWARD)) > WIDTH[index] / 2.0:
			continue
		var unit := preload("res://art_motion.gd").new()
		scene.add_child(unit)
		unit.set_gear("enemy", 1, 1)
		unit.position = pos
		unit.rotation.y = atan2(offset.x, offset.z)
		unit.update_pose(0, Vector3.ZERO, false, false, 0)
		count += 1
	print("Visible contacts: ", NAMES[index], " ", count)
	var veil := ColorRect.new()
	veil.size = PANEL
	view.add_child(veil)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec2 base;
uniform vec2 metres;
uniform float reach;
uniform float half_angle;
void fragment() {
	vec2 p = (UV - base) * metres;
	float d = length(p);
	float side = abs(atan(p.x, -p.y));
	float forward = (1.0 - smoothstep(half_angle-0.04, half_angle+0.05, side))
		* (1.0 - smoothstep(reach-0.15, reach+0.65, d));
	float vicinity = 1.0 - smoothstep(1.25, 2.1, d);
	float mask = 1.0 - max(forward, vicinity);
	COLOR = vec4(0.035, 0.085, 0.105, mask * 0.67);
}"""
	var shade := ShaderMaterial.new()
	shade.shader = shader
	shade.set_shader_parameter("base",scene.camera.unproject_position(HERE)/Vector2(PANEL))
	shade.set_shader_parameter("metres",Vector2(SPAN, SPAN * PANEL.y / float(PANEL.x) / sin(deg_to_rad(PITCH))))
	shade.set_shader_parameter("reach",REACH[index])
	shade.set_shader_parameter("half_angle",deg_to_rad(WIDTH[index] / 2.0))
	veil.material = shade
