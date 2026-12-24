extends SceneTree

# Capture the playable view from Godot itself for visual regression checks.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game := preload("res://range.tscn").instantiate()
	game.start_in_field = false
	root.add_child(game)
	for i in 12:
		await process_frame
	game._pause(false)
	game.pointer_seen = false
	for i in 4:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://art/Range.png")
	var key := InputEventKey.new()
	key.keycode = KEY_CTRL
	key.pressed = true
	Input.parse_input_event(key)
	for i in 12:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/crouch.png")
	var up := InputEventKey.new()
	up.keycode = KEY_CTRL
	up.pressed = false
	Input.parse_input_event(up)
	game.zoom = 12
	game.select_weapon(1)
	game.mouse = game.camera.unproject_position(Vector3(-7,1.3,5.5))
	game.pointer_seen = true
	for i in 45:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/details.png")
	game._pause(true)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/pause.png")
	quit()
