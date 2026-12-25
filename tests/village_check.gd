extends "res://tests/range_check.gd"

const Battle := preload("res://ai/battle.gd")
var formation := Battle.formation_options(OS.get_cmdline_user_args())

func switch_scene(keycode := KEY_F9) -> void:
	tap(keycode)
	await scene_changed
	game = current_scene
	game.rng.seed = 1939
	game.pause_on_focus_loss = false
	game._pause(false)
	await frames(3)

func picture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/village-%s-%d.png" % [label, root.size.x])

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	current_scene = game
	await frames(4)
	await switch_scene()
	var total: int = formation.attack + formation.defend
	expect(game.village and game.spectating and game.field.units.size() == total, "F9 opens spectator match")
	expect(game.field.strength == [formation.attack, formation.defend], "Configured attack and defence sizes")
	expect(not game.player.visible and not game.marker.visible and not game.veil.visible, "No phantom player in overview")
	expect(game.camera.size >= 64 and game.scenery.houses.size() == 8, "Village framing and farmhouse shadows")
	# F9 creates the first battle before switch_scene can seed the controller.
	tap(KEY_T)
	await frames(130)
	expect(game.field.first_fire < 0, "Both sides deploy before contact")
	await frames(550)
	await picture("watch")
	check_autonomy()
	tap(KEY_F1)
	var clock: float = game.field.remaining
	await frames(12)
	expect(game.paused and game.field.remaining == clock, "Pause freezes game and match clock")
	tap(KEY_F1)
	tap(KEY_TAB)
	await frames(4)
	expect(not game.spectating and game.field.fighters.size() == total and game.field.units.size() == total - 1, "Tab replaces one attacker")
	expect(game.camera.size == 45, "Player view returns to 45 m")
	expect(game.field.me == game.field.commanders[0] and game.weapon == formation.attack_commander, "Tab takes command with the assigned weapon")
	expect(game.veil.visible and game.marker.visible and game.player.visible, "Player sight and marker")
	var start: Vector3 = game.player.position
	await frames(680)
	expect(game.player.position == start and game.field.me.position == start, "Idle player holds spawn")
	check_autonomy()
	await picture("play")
	tap(KEY_T)
	await frames(2)
	game.field.me.down(false)
	await frames(45)
	expect(game.field.me.condition == "down" and game.field.remaining < 89.5, "Injury does not stop the clock")
	await frames(105)
	expect(game.field.rescues > 0 and game.field.me.condition == "ready", "Autonomous ally revives player")
	await frames(830)
	check_autonomy()
	tap(KEY_T)
	await frames(2)
	tap(KEY_1)
	key(KEY_D, true)
	await frames(15)
	key(KEY_D, false)
	expect(game.player.position.x > start.x + 0.6, "Manual movement on village ground")
	aim_screen(root.get_visible_rect().size * Vector2(0.8, 0.5))
	await frames(2)
	shoot(true)
	shoot(false)
	await frames(3)
	expect(game.shots == 1 and game.ammo[0] == 4, "Manual shooting uses training weapon")
	tap(KEY_R)
	expect(game.reload_time > 0, "Manual reload")
	game.player.position = Vector3(-6.9, 0, 2.5)
	expect(game.field._find_vault(Vector3.RIGHT), "Vault the garden wall from the west")
	game.player.position = Vector3(-5.1, 0, 2.5)
	expect(game.field._find_vault(Vector3.LEFT), "Vault the garden wall from the east")
	game.player.position = Vector3(-6, 0, 0.2)
	expect(not game.field._find_vault(Vector3.BACK), "No lengthwise vault from the narrow end")
	tap(KEY_TAB)
	await frames(3)
	expect(game.spectating and game.field.remaining > 89, "Tab restarts in spectator mode")
	await switch_scene(KEY_F10)
	expect(game.mirrored and game.scenery.span == Vector2(64, 34) and game.scenery.covers.size() == 48, "F10 restores the original arena")
	expect(game.field.fighters.size() == total and game.scenery.spawn(1, 0).x == 28, "Original teams and eastern spawn")
	await picture("mirror")
	await switch_scene(KEY_F10)
	expect(not game.mirrored and game.scenery.span == Vector2(72, 40) and game.scenery.covers.size() == 14, "F10 returns to the open village")
	expect(game.field.commanders[1].position.length() < game.scenery.RADIUS, "Garrison already holds the well")
	await switch_scene()
	expect(not game.village and game.field.units.size() == 12, "F9 returns to training")
	tap(KEY_F2)
	await frames(3)
	expect(not game.field and game.props.plates.size() == 5, "Range still playable")
	print("VILLAGE CHECK  %d/%d" % [count - problems.size(), count])
	await finish_checks()

func check_autonomy() -> void:
	expect(game.field.fighters.all(func(u): return is_zero_approx(u.position.y)), "No one climbs onto a teammate")
	expect(game.field.first_fire > 3.0, "First fire after three seconds")
	for side in 2:
		var far := 0.0
		var shots := 0
		for u in game.field.fighters:
			if u.side != side or u == game.field.me:
				continue
			var spawn: Vector3 = game.scenery.spawn(side, u.slot, formation.attack if side == 0 else formation.defend)
			far = maxf(far, u.position.distance_to(spawn))
			shots += u.shots
		expect(far > 1.0, "Side %d advanced without player" % side)
		expect(shots > 0, "Side %d fired without player" % side)
