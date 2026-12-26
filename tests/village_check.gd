extends "res://tests/range_check.gd"

const Battle := preload("res://ai/battle.gd")
var formation := Battle.formation_options(OS.get_cmdline_user_args())

func switch_scene(keycode := KEY_F9, click := false) -> void:
	if click:
		click_button(keycode)
	else:
		tap(keycode)
	await scene_changed
	game = current_scene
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
	check_match("astra", "astra", [formation.attack, formation.defend])
	for unit in game.field.fighters:
		expect(unit.avatar._role == Battle.Guns.GUNS[unit.weapon].role, "Role icon matches the soldier's weapon")
	expect(not game.player.visible and not game.marker.visible and not game.veil.visible, "No phantom player in overview")
	expect(game.camera.size >= 96 and game.scenery.houses.size() == 7 and game.scenery.ruin_pos.y >= 1.5, "Seven farmhouses and ruined east wing")
	expect(game.formation.approach == formation.approach, "Configured approach")
	var route: int = Battle.APPROACHES.find(formation.approach)
	for step in range(1, Battle.APPROACHES.size() + 1):
		click_button(game.hud.ROUTE)
		var expected: String = Battle.APPROACHES[(route + step) % Battle.APPROACHES.size()]
		expect(game.formation.approach == expected and (expected == "random" or game.scenery.approach == expected), "Approach %s" % expected)
	# F9 creates the first battle before the controller can be seeded.
	game.formation.approach = "west"
	game.rng.seed = 1940
	tap(KEY_T)
	var starts := spawn_positions()
	aim_screen(root.get_visible_rect().size * Vector2(0.75, 0.5))
	await frames(130)
	expect(game.field.first_fire < 0, "Both sides deploy before contact")
	await frames(60)
	if formation.attack >= 5:
		var team: Array = game.field.fighters
		expect(team[1].position.z < -4 and team[2].position.z > 3, "Both wings split on the actual west approach")
	await picture("watch")
	await frames(220)
	await picture("contact")
	await check_autonomy(starts)
	tap(KEY_F1)
	var clock: float = game.field.remaining
	await frames(12)
	expect(game.paused and game.field.remaining == clock, "Pause freezes game and match clock")
	await picture("help")
	tap(KEY_F1)
	game.rng.seed = 1939
	tap(KEY_TAB)
	starts = spawn_positions()
	await frames(4)
	expect(not game.spectating and game.field.fighters.size() == total and game.field.units.size() == total - 1, "Tab replaces one attacker")
	expect(game.camera.size == 45, "Player view returns to 45 m")
	expect(game.field.me == game.field.commanders[0] and game.weapon == formation.attack_commander, "Tab takes command with the assigned weapon")
	expect(game.veil.visible and game.marker.visible and game.player.visible, "Player sight and marker")
	var start: Vector3 = game.player.position
	await frames(90)
	await picture("play")
	await check_autonomy(starts)
	expect(game.player.position == start and game.field.me.position == start, "Idle player holds spawn")
	tap(KEY_E)
	expect(game.field.equipped and game.field.kit == "medkit", "E equips offhand")
	tap(KEY_E)
	expect(not game.field.equipped, "E stows offhand")
	tap(KEY_Q)
	tap(KEY_Q)
	expect(game.field.kit == "smoke" and game.field.stock.smoke == 1, "Commander can select smoke")
	game.rng.seed = 1939
	tap(KEY_T)
	starts = spawn_positions()
	await frames(2)
	game.field.me.down(false)
	start = game.player.position
	key(KEY_D, true)
	await frames(6)
	expect(game.field.snapshot(0).squad[0].aid_pos == null and game.player.position.x > start.x, "Crawling player keeps control until stopped")
	key(KEY_D, false)
	await frames(45)
	expect(game.field.me.condition == "down" and game.field.remaining < Battle.LIMIT - 0.5, "Injury does not stop the clock")
	expect(game.field.medic_time > 0, "The player sees the medic's treatment progress")
	await picture("aid")
	await frames(105)
	expect(game.field.rescues > 0 and game.field.me.condition == "ready", "Autonomous ally revives player")
	await check_autonomy(starts)
	tap(KEY_T)
	await frames(2)
	tap(KEY_1)
	key(KEY_D, true)
	await frames(15)
	key(KEY_D, false)
	expect(game.player.position.x > start.x + 0.6, "Manual movement on village ground")
	expect(is_equal_approx(game.field._profile(game.field.me, false), 0.72), "A running player is a harder AI target")
	await frames(60)
	var guard: Battle.Fighter = game.field.commanders[1]
	guard.position = game.player.position + Vector3(5, 0, -4)
	guard.sync_pose()
	point(guard.avatar.body_center())
	await frames(2)
	game.rng.seed = 42
	shoot(true)
	shoot(false)
	await picture("fire")
	await frames(3)
	expect(game.shots == 1 and game.ammo[0] == 4, "Manual shooting uses training weapon")
	expect(guard.condition == "down" and guard.suppressed_from.distance_to(game.origin) < 0.1
		and guard.heard_from == guard.suppressed_from, "A player-wounded guard knows which side to crawl away from")
	tap(KEY_R)
	expect(game.reload_time > 0, "Manual reload")
	game.player.position = Vector3(-6.9, 0, 2.5)
	expect(game.field._find_vault(Vector3.RIGHT), "Vault the garden wall from the west")
	game.player.position = Vector3(-5.1, 0, 2.5)
	expect(game.field._find_vault(Vector3.LEFT), "Vault the garden wall from the east")
	game.player.position = Vector3(-6, 0, 0.2)
	expect(not game.field._find_vault(Vector3.BACK), "No lengthwise vault from the narrow end")
	game.player.position = Vector3(-32, 0, 12.1)
	expect(game.field._find_vault(Vector3.FORWARD) and Battle.Guns.braced(game.player), "Hay supports a vault and an LMG")
	game.player.position = game.scenery.TOWER * Vector3(1, 0, 1)
	await frames(2)
	expect(game.player.position.y == 0 and game.marker.position == game.player.position, "Walking beneath the stilts never lifts the player")
	tap(KEY_TAB)
	await frames(3)
	expect(game.spectating and game.field.remaining > Battle.LIMIT - 1, "Tab restarts in spectator mode")
	await switch_scene(KEY_F10)
	expect(game.mirrored and game.scenery.span == Vector2(64, 34) and game.scenery.covers.size() == 48, "F10 restores the original arena")
	expect(game.field.fighters.size() == total and game.scenery.spawn(1, 0).x == 28, "Original teams and eastern spawn")
	expect(game.hud.battle_buttons().all(func(b): return b[0] != game.hud.ROUTE), "Mirror hides approach control")
	await frames(130)
	expect(game.field.first_fire < 0, "Mirror still allows both sides to deploy")
	await picture("mirror")
	await switch_scene(KEY_F10, true)
	expect(not game.mirrored and game.formation.approach == "west" and game.scenery.span == Vector2(96, 94) and game.scenery.covers.size() > 14, "Map button restores village and approach")
	expect(game.field.fighters.any(func(u): return u.side == 1 and u.position.length() < game.scenery.RADIUS), "Garrison already holds the well")
	expect(game.field.fighters.any(func(u): return u.side == 1 and u.is_lookout and u.position.y >= 3.4), "Lookout starts on the tower")
	await check_selector()
	await switch_scene(KEY_F9, true)
	expect(not game.village and game.field.units.size() == 12, "Return button opens training")
	tap(KEY_F2)
	await frames(3)
	expect(not game.field and game.props.plates.size() == 5, "Range still playable")
	print("VILLAGE CHECK  %d/%d" % [count - problems.size(), count])
	await finish_checks()

func check_match(left: String, right: String, sizes: Array) -> void:
	var scripts: Array = game.field.brains.map(func(b): return b.get_script().resource_path)
	expect(scripts == ["res://ai/brain_%s.gd" % left, "res://ai/brain_%s.gd" % right]
		and game.field.strength == sizes, "Active match %s vs %s %s" % [left, right, sizes])

func click_button(code: int, bottom := false) -> void:
	var buttons: Array = game.hud.battle_buttons().filter(func(b): return b[0] == code)
	expect(buttons.size() == (2 if bottom else 1), "Clickable action %d" % code)
	if buttons.is_empty():
		return
	aim_screen(buttons[-1 if bottom else 0][1].get_center())
	shoot(true)
	shoot(false)

func check_selector() -> void:
	var ids: Array = game.brain_names
	expect(ids.front() == "astra" and "neon" in ids and "base" not in ids, "Astra first, discover inherited brains and exclude base")
	if ids.size() < 2:
		return
	var next := [ids[1], ids[2 % ids.size()], ids[3 % ids.size()]]
	var sizes := [formation.attack, formation.defend]
	for step in range(1, ids.size() + 1):
		tap(KEY_BRACKETRIGHT)
		check_match("astra", ids[step % ids.size()], sizes)
	var previous = game.field
	tap(KEY_BRACKETLEFT)
	expect(game.field != previous and game.field.remaining == Battle.LIMIT, "Selection restarts immediately")
	check_match(next[0], "astra", sizes)
	tap(KEY_BACKSLASH)
	check_match("astra", next[0], sizes)
	tap(KEY_BRACKETRIGHT)
	check_match("astra", next[1], sizes)
	var presets := [[5, 5], [6, 5], [8, 5], [10, 5]]
	for i in presets.size():
		tap(KEY_EQUAL)
		sizes = presets[(presets.find(sizes) + 1) % presets.size()]
		check_match("astra", next[1], sizes)
	click_button(KEY_BRACKETLEFT)
	check_match(next[0], next[1], sizes)
	click_button(KEY_BACKSLASH)
	check_match(next[1], next[0], sizes)
	click_button(KEY_BRACKETRIGHT)
	check_match(next[1], next[1], sizes)
	click_button(KEY_BRACKETLEFT)
	check_match(next[2], next[1], sizes)
	click_button(KEY_EQUAL)
	sizes = presets[(presets.find(sizes) + 1) % presets.size()]
	check_match(next[2], next[1], sizes)
	previous = game.field
	click_button(KEY_T)
	expect(game.field != previous, "Top restart button creates a fresh match")
	check_match(next[2], next[1], sizes)
	if DisplayServer.get_name() != "headless":
		expect(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Spectator cursor visible")
	var attack: Vector2 = game.hud.battle_buttons()[1][1].get_center()
	for toggle in [KEY_F1, KEY_TAB]:
		tap(toggle)
		if toggle == KEY_TAB and DisplayServer.get_name() != "headless":
			expect(Input.mouse_mode == Input.MOUSE_MODE_HIDDEN, "Player cursor hidden")
		previous = game.field
		tap(KEY_BRACKETRIGHT)
		aim_screen(attack)
		shoot(true)
		shoot(false)
		expect(game.field == previous, "Selector disabled while paused or playing")
		check_match(next[2], next[1], sizes)
		tap(toggle)
		check_match(next[2], next[1], sizes)
	click_button(KEY_TAB)
	expect(not game.spectating and game.hud.battle_buttons().size() == 1 and not game.tapped, "Join hides setup without firing")
	click_button(KEY_TAB)
	expect(game.spectating, "Observe button restores spectator controls")
	game.field.remaining = 0.01
	await frames(3)
	expect(game.field.winner == 1, "Time limit shows rematch controls")
	await picture("result")
	click_button(KEY_T, true)
	expect(game.field.winner < 0, "Bottom rematch starts a new battle")
	await switch_scene(KEY_F10)
	check_match(next[2], next[1], sizes)

func spawn_positions() -> Array:
	return game.field.fighters.map(func(u): return u.position)

func check_autonomy(starts: Array) -> void:
	# Smoke can delay one side's reply by eleven seconds.
	var fired := [false, false]
	var advanced := [false, false]
	for second in 25:
		await frames(60)
		for u in game.field.fighters:
			if u == game.field.me:
				continue
			var spawn: Vector3 = starts[u.id]
			spawn.y = u.position.y
			if u.position.distance_to(spawn) > 1.0:
				advanced[u.side] = true
			if u.shots > 0:
				fired[u.side] = true
		if game.field.winner >= 0 or (false not in fired and false not in advanced):
			break
	expect(game.field.fighters.all(func(u): return u.nav.climb != null or u.position.y in [0.0, game.scenery.lookout_pos.y, game.scenery.ruin_pos.y]), "Height changes only while climbing")
	expect(game.field.first_fire > 3.0, "First fire after three seconds")
	for side in 2:
		expect(advanced[side], "Side %d advanced without player" % side)
		expect(fired[side], "Side %d fired without player (spectating %s, rescues %d)" % [side, game.spectating, game.field.rescues])
