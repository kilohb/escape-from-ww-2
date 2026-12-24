extends "res://tests/range_check.gd"

func capture(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://" + path + ".png")

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	root.add_child(game)
	await frames(8)
	game._pause(false)
	game.rng.seed = 1
	point(game.field.units[3].avatar.head_center())
	await frames(4)
	await capture("art/Field")
	point(game.field.units[0].avatar.body_center())
	tap(KEY_3)
	shoot(true)
	await frames(50)
	await capture("art/Rescue")
	shoot(false)
	game._pause(true)
	await capture(".godot/field_pause")
	game._pause(false)
	tap(KEY_T)
	game.field.me.down(false)
	await frames(27)
	await capture(".godot/down")
	tap(KEY_T)
	game.zoom = 13
	await frames(40)
	point(game.field.units[2].avatar.head_center())
	await frames(5)
	await capture(".godot/field_zoom")
	quit()
