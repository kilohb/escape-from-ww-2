extends "res://tests/village_check.gd"

# Run the real entry scene with --script res://tests/demo_check.gd -- --demo.
func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	current_scene = game
	await frames(4)
	expect(game.demo_mode and game.village and game.spectating and not game.mirrored, "Demo opens on the Polish village")
	if not problems.is_empty():
		quit(1)
		return
	var hud = game.hud
	var guns: Array = game.WeaponData.GUNS
	expect(guns.size() == 7 and guns == game.WeaponData.DEMO_GUNS and guns[4].sight_range == 80 and guns[4].reserve == 20, "Demo retains seven original weapons and 80 m scope")
	expect(game.guide and game.paused and game.field.remaining == Battle.LIMIT, "First launch freezes the battle behind the guide")
	await picture("help")
	click_button(hud.RESUME)
	expect(not game.guide and not game.paused and game.sounds.click.playing, "Guide button enters setup")
	expect(game.selected_gun == 0 and hud.battle_buttons().all(func(b): return b[0] != KEY_F9), "Default Kar 98k and no training exit")
	tap(KEY_F10)
	await frames(4)
	expect(current_scene == game and not game.mirrored, "F10 cannot change the demo map")
	var south: Vector2 = game.camera.unproject_position(Vector3(0, 0, 46))
	expect(south.y < hud._gun_bar().position.y, "Southern spawn stays above the gun selector")
	await picture("setup")
	click_button(hud.HELP)
	expect(game.guide and game.paused, "Question mark reopens guide")
	tap(KEY_SPACE)
	expect(not game.paused and not game.guide, "Space closes guide")
	tap(KEY_F1)
	expect(game.guide and game.paused, "F1 reopens guide")
	tap(KEY_ESCAPE)
	expect(not game.paused and not game.guide, "Escape closes guide without opening pause menu")

	var match_start = game.field
	for i in 7:
		click_button(hud.GUN + i)
		expect(game.selected_gun == i and game.field == match_start and game.sounds.click.playing, "Pick gun %d without restarting" % i)
	click_button(hud.JOIN_ATTACK)
	check_loadout(0, 6)
	var attack: Battle = game.field
	for code in [KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F8, KEY_F9, KEY_F10, KEY_B]:
		tap(code)
		expect(current_scene == game and game.field == attack and game.weapon == 6 and not attack.show_hitboxes and not game.mirrored, "Development key %d disabled" % code)
	click_button(KEY_TAB)
	expect(game.spectating, "Return to setup to change guns")
	click_button(hud.GUN + 4)
	click_button(hud.JOIN_DEFEND)
	check_loadout(1, 4)
	tap(KEY_F1)
	tap(KEY_SPACE)
	expect(not game.paused and not game.field.vault_pending and game.shots == 0, "Guide consumes Space in battle")
	tap(KEY_ESCAPE)
	expect(game.paused and not game.guide and hud.battle_buttons().size() == 5, "Escape opens five pause actions")
	await picture("pause")
	var muted: bool = game.sounds.music_muted
	click_button(KEY_M)
	expect(game.paused and game.sounds.music_muted != muted, "Music toggles without leaving pause")
	tap(KEY_M)
	await frames(45) # Let the 0.7 s fade stop the audio stream before leaving the scene.
	var previous = game.field
	click_button(KEY_T)
	expect(not game.paused and game.field != previous and game.field.me.side == 1 and game.weapon == 4, "Restart retains side and gun")
	tap(KEY_ESCAPE)
	click_button(hud.SETUP)
	expect(game.spectating and not game.paused, "Pause menu returns to setup")
	click_button(KEY_F10)
	await frames(5)
	game = current_scene
	expect(game.mirrored and game.spectating and not game.guide and game.selected_gun == 4, "Map button keeps the selection without reopening guide")
	game.field.winner = 1
	click_button(game.hud.GUN + 2)
	click_button(game.hud.JOIN_ATTACK)
	expect(game.field.winner == -1 and game.weapon == 2 and game.field.me.weapon == 2, "Next round can start with a different gun")
	print("DEMO CHECK  %d/%d" % [count - problems.size(), count])
	await finish_checks()

func check_loadout(side: int, gun: int) -> void:
	var f: Battle = game.field
	expect(not game.spectating and f.me == f.commanders[side] and game.weapon == gun and f.me.weapon == gun, "Chosen gun equipped by commander %d" % side)
	expect(not game.tapped and f.stock == PLAYER_STOCK, "Joining preserves ammunition and supplies")
	for code in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7]:
		tap(code)
		expect(game.weapon == gun and f.me.weapon == gun, "Gun locked against key %d" % code)
	tap(KEY_E)
	for kit in ["medkit", "grenade", "flash", "smoke"]:
		expect(f.equipped and f.kit == kit, "Offhand %s" % kit)
		tap(KEY_Q)
	tap(KEY_E)
	expect(not f.equipped and game.weapon == gun, "Stow returns to selected weapon")

func picture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var path := "res://.godot/demo-%s-%d.png" % [label, root.size.x]
		expect(root.get_texture().get_image().save_png(path) == OK, "Save " + path)
