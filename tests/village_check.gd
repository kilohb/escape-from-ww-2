extends "res://tests/range_check.gd"

const Battle := preload("res://ai/battle.gd")
const CONTACT_SEED := 1940
const PLAYER_STOCK := {"medkit": 3, "grenade": 2, "flash": 2, "smoke": 2}
const QUICK_STOCK := {"medkit": 2, "grenade": 2, "flash": 2, "smoke": 2, "molotov": 0,
	"faust": 0, "at3_disp": 0, "armor_repair_kit": 0}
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
	expect(not game.sounds.music_muted and game.sounds._track == game.sounds.menu
		and game.sounds.music_title() == "The Descent", "Spectator opens with the briefing score")
	tap(KEY_M)
	expect(game.field.strength == [formation.attack, formation.defend], "Configured attack and defence sizes")
	var brains: Array = game.field.brains
	expect(brains.size() == 2 and brains[0] != brains[1] and brains.all(func(b): return b.get_script() == preload("res://ai/brain.gd")), "Each team has its own instance of the unified AI")
	var commanders: Array = game.field.commanders
	expect(commanders[0].grenades == 2 and commanders[0].flashes == 1 and commanders[0].smokes == 1
		and commanders[1].grenades == 1 and commanders[1].flashes == 0 and commanders[1].smokes == 0, "AI keeps side-specific supplies")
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
	game.rng.seed = CONTACT_SEED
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
	# The spectator lane above always tests the west approach. Restore the
	# requested two-prong formation for both player-led trials.
	var approach := "split" if formation.approach == "split" else "west"
	game.formation.approach = approach
	# Replay the spectator opening. With the rescue seed, small path differences
	# can put the only long-range attacker under a lethal shot before he can reply.
	game.rng.seed = CONTACT_SEED
	tap(KEY_TAB)
	starts = spawn_positions()
	if approach == "split":
		expect(starts[0].x < -40 and starts[1].z < -40, "Player and buddy deploy from west and north")
	await frames(4)
	expect(not game.spectating and game.field.fighters.size() == total and game.field.units.size() == total - 1, "Tab replaces one attacker")
	expect(game.camera.size == 45, "Player view returns to 45 m")
	expect(game.field.me == game.field.commanders[0] and game.weapon == formation.attack_commander, "Tab takes command with the assigned weapon")
	expect(game.field.stock == QUICK_STOCK, "Attacking player has four double quick stacks")
	expect(game.sounds.music_muted and game.sounds._track == game.sounds.combat
		and game.sounds.music_title() == "Five Armies", "Joining switches group and keeps music muted")
	expect(game.veil.visible and game.marker.visible and game.player.visible, "Player sight and marker")
	var start: Vector3 = game.player.position
	await frames(90)
	await check_autonomy(starts)
	expect(game.player.position == start and game.field.me.position == start, "Idle player holds spawn")
	tap(KEY_E)
	expect(game.field.equipped and game.field.kit == "medkit", "E equips offhand")
	tap(KEY_E)
	expect(not game.field.equipped, "E stows offhand")
	tap(KEY_Q)
	expect(game.field.kit == "grenade", "Q selects frag first")
	tap(KEY_Q)
	expect(game.field.kit == "flash" and game.hud.ITEMS[game.field.kit] == "閃光彈", "Second Q selects flash with its HUD label")
	tap(KEY_Q)
	expect(game.field.kit == "smoke", "Third Q selects smoke")
	tap(KEY_Q)
	expect(game.field.kit == "medkit", "Fourth Q returns to aid")
	game.rng.seed = 1939
	tap(KEY_T)
	starts = spawn_positions()
	await frames(2)
	game.field.me.down(false)
	start = game.player.position
	key(KEY_D, true)
	await frames(6)
	expect(game.field.snapshot(0).squad[0].aid_pos == null and game.player.position.x > start.x, "Crawling player keeps control until stopped")
	expect(game.hud._wound_note(game.field).contains("爬去掩體"), "Crawling player sees cover instructions")
	key(KEY_D, false)
	await frames(45)
	expect(game.field.me.condition == "down" and game.field.remaining < Battle.LIMIT - 0.5, "Injury does not stop the clock")
	expect(game.field.medic_time > 0 and game.hud._wound_note(game.field).contains("保持原位"), "The player sees the medic's treatment progress")
	await picture("aid")
	await frames(105)
	expect(game.field.rescues > 0 and game.field.me.condition == "ready", "Autonomous ally revives player")
	await check_autonomy(starts)
	tap(KEY_T)
	await frames(2)
	# Fix the test loadout irrespective of the scenario commander option.
	game.field.me.inventory.trial_gun("primary", 1)
	game.apply_loadout()
	key(KEY_D, true)
	await frames(15)
	key(KEY_D, false)
	expect(game.player.position.x > start.x + 0.6, "Manual movement on village ground")
	expect(is_equal_approx(game.field._profile(game.field.me, false), 0.72), "A running player is a harder AI target")
	await frames(60)
	var guard: Battle.Fighter = game.field.commanders[1]
	await track(game.player.position + Vector3(5, 1, -4))
	guard.position = game.player.position + Vector3(5, 0, -4)
	guard.vest = 0
	# Isolate the wound roll from the number of other soldiers in the formation.
	guard.rng = RandomNumberGenerator.new()
	guard.rng.seed = 42
	guard.sync_pose()
	point(guard.avatar.body_center())
	await frames(2)
	game.rng.seed = 42
	shoot(true)
	shoot(false)
	await picture("fire")
	await frames(3)
	expect(game.shots == 1 and game.ammo[1] == 9, "Manual shooting spends one round from the equipped G43")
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
	await check_cover_feedback()
	tap(KEY_TAB)
	await frames(3)
	expect(game.spectating and game.field.remaining > Battle.LIMIT - 1, "Tab restarts in spectator mode")
	await check_defender()
	await switch_scene(KEY_F10)
	expect(game.mirrored and game.scenery.span == Vector2(64, 34) and game.scenery.covers.size() == 48, "F10 restores the original arena")
	expect(game.field.fighters.size() == total and game.scenery.spawn(1, 0).x == 28, "Original teams and eastern spawn")
	expect(game.hud.battle_buttons().all(func(b): return b[0] != game.hud.ROUTE), "Mirror hides approach control")
	await frames(130)
	expect(game.field.first_fire < 0, "Mirror still allows both sides to deploy")
	await picture("mirror")
	tap(KEY_TAB)
	await frames(3)
	expect(game.field.me == game.field.commanders[1] and game.player.position.x == 28, "Tab remembers defence on the mirror map")
	tap(KEY_TAB)
	await switch_scene(KEY_F10, true)
	expect(not game.mirrored and game.formation.approach == approach and game.scenery.span == Vector2(96, 94) and game.scenery.covers.size() > 14, "Map button restores village and approach")
	expect(game.field.fighters.any(func(u): return u.side == 1 and u.position.length() < game.scenery.RADIUS), "Garrison already holds the well")
	expect(game.field.fighters.any(func(u): return u.side == 1 and u.is_lookout and u.position.y >= 3.4), "Lookout starts on the tower")
	await check_controls()
	await switch_scene(KEY_F9, true)
	expect(not game.village and game.field.units.size() == 12, "Return button opens training")
	tap(KEY_F2)
	await frames(3)
	expect(not game.field and game.props.plates.size() == 5, "Range still playable")
	print("VILLAGE CHECK  %d/%d" % [count - problems.size(), count])
	await finish_checks()

func click_button(code: int, bottom := false) -> void:
	var buttons: Array = game.hud.battle_buttons().filter(func(b): return b[0] == code)
	expect(buttons.size() == (2 if bottom else 1), "Clickable action %d" % code)
	if buttons.is_empty():
		return
	aim_screen(buttons[-1 if bottom else 0][1].get_center())
	shoot(true)
	shoot(false)

func check_controls() -> void:
	var buttons: Array = game.hud.battle_buttons()
	expect(buttons.size() == 7 and buttons.all(func(b): return b[1].position.y == 20), "Map, route, size, both join actions, restart and return fit in one row")
	var sizes := [formation.attack, formation.defend]
	var presets := [[5, 5], [6, 5], [8, 5], [10, 5]]
	for i in presets.size():
		tap(KEY_EQUAL)
		sizes = presets[(presets.find(sizes) + 1) % presets.size()]
		expect(game.field.strength == sizes, "Keyboard cycles squad sizes")
	var previous = game.field
	click_button(KEY_EQUAL)
	var selector: Vector2 = game.mouse
	sizes = presets[(presets.find(sizes) + 1) % presets.size()]
	expect(game.field != previous and game.field.strength == sizes and game.field.remaining == Battle.LIMIT, "Click starts a fresh match with the next preset")
	previous = game.field
	click_button(KEY_T)
	expect(game.sounds.click.playing, "Click survives restart")
	expect(game.field != previous, "Top restart button creates a fresh match")
	game.field._raise_alarm(Vector3.LEFT * 8)
	expect(game.sounds.alert.playing, "First garrison alarm plays a cue")
	expect(game.field.strength == sizes, "Restart keeps squad size")
	if DisplayServer.get_name() != "headless":
		expect(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Spectator cursor visible")
	for toggle in [KEY_F1, KEY_TAB]:
		tap(toggle)
		if toggle == KEY_TAB and DisplayServer.get_name() != "headless":
			expect(Input.mouse_mode == Input.MOUSE_MODE_HIDDEN, "Player cursor hidden")
		previous = game.field
		tap(KEY_EQUAL)
		aim_screen(selector)
		shoot(true)
		shoot(false)
		expect(game.field == previous and game.field.strength == sizes, "Selector disabled while paused or playing")
		tap(toggle)
		expect(game.field.strength == sizes, "Pause and Tab keep squad size")
	click_button(game.hud.JOIN_ATTACK)
	expect(game.field.me == game.field.commanders[0] and game.hud.battle_buttons().size() == 1 and not game.tapped, "Switch back to attack without firing")
	click_button(KEY_TAB)
	expect(game.spectating, "Observe button restores spectator controls")
	game.field.remaining = 0.01
	await frames(3)
	expect(game.field.winner == 1, "Time limit shows rematch controls")
	expect(game.sounds.alert.playing and game.sounds.music_muted and game.sounds._track == game.sounds.menu,
		"Result cue plays with the briefing score still muted")
	await picture("result")
	click_button(KEY_T, true)
	expect(game.field.winner < 0, "Bottom rematch starts a new battle")
	await switch_scene(KEY_F10)
	expect(game.field.strength == sizes, "Map change keeps squad size")

func check_defender() -> void:
	click_button(game.hud.JOIN_DEFEND)
	var f: Battle = game.field
	await frames(3)
	expect(f.me == f.commanders[1] and f.me.team == "player" and not game.shots, "Join as defending commander without firing")
	expect(f.snapshot(1).squad[0].manual and not f.snapshot(0).squad[0].manual, "Only the defender hands off AI control")
	expect(f.units.all(func(u): return u.team == ("ally" if u.side == 1 else "enemy")), "Defenders are friendly in player view")
	expect(f.stock == QUICK_STOCK and game.weapon == formation.defend_commander, "Defending player has four double quick stacks")
	expect(game.player.position == f.me.position and (game.weapon != 4 or f.me.position == f.map.lookout_pos), "Commander body matches the actual post")
	aim_screen(root.get_visible_rect().size * Vector2(0.21, 0.41))
	await frames(50)
	await picture("defend")
	tap(KEY_T)
	f = game.field
	expect(f.me == f.commanders[1] and game.shots == 0, "Restart keeps the chosen side")
	# Isolate a clear lane to verify visibility, friendly safety, damage and XP.
	var enemy: Battle.Fighter = f.commanders[0]
	var ally: Battle.Fighter = f.fighters[formation.attack + 1]
	game.player.position = Vector3(0, 0, 30)
	# Move the view off the tower too, before checking this lane on the first tick.
	game.player.reset_physics_interpolation()
	game._move_camera(0.0)
	enemy.position = Vector3(-7, 0, 30)
	ally.position = Vector3(2, 0, 30)
	aim_screen(root.get_visible_rect().size * Vector2(0.18, 0.5))
	await frames(1)
	expect(enemy.visible and ally.visible, "Defender sees attacker and teammate")
	expect(not f.safe_throw(f.me.position, ally) and f.safe_throw(enemy.position, ally), "Defending AI protects its player commander")
	enemy.vest = 0
	f.me.inventory.trial_gun("primary", 0)
	game.apply_loadout()
	f.gunshot({"collider": enemy, "shape": 1, "position": enemy.avatar.body_center()})
	expect(enemy.condition == "dead" and enemy.suppression > 0 and ally.suppression == 0 and f.exp == 100, "Defensive fire suppresses attackers and scores correctly")
	f.me.down(false)
	await frames(145)
	expect(f.me.condition == "ready" and f.rescues > 0, "Defender can be rescued by the garrison")
	tap(KEY_Q)
	point(ally.position)
	await frames(1)
	expect(f.target_point.distance_to(ally.position) < 3.5 and not f.throw_blocked, "Player can aim a frag at a teammate")
	shoot(true)
	shoot(false)
	await frames(1)
	expect(f.stock.grenade == 1 and f.toss_left > 0, "Defending player throws despite friendly proximity")
	click_button(KEY_TAB)
	expect(game.spectating and game.field.commanders[0].team == "ally", "Spectator colours return to attack and defence")

func check_cover_feedback() -> void:
	aim_screen(root.get_visible_rect().size * Vector2(0.83, 0.44))
	tap(KEY_T)
	var f: Battle = game.field
	game.player.position = Vector3(-6.9, 0, 2.5)
	await frames(4)
	expect(game.pan.x > 6 and game.pan.length() <= 11, "Commander looks ahead across the square")
	expect(f.me.braced and is_equal_approx(f._profile(f.me, false), 0.45), "Cover badge matches the protected player profile")
	await picture("play")
	f.me.down(false)
	f.me.suppress(Vector3(-8.5, 1.35, 2.5), 0.5)
	expect(game.hud._wound_note(f).contains("火線暴露"), "No false shelter between a hit and the next squad decision")
	f._decide(0)
	expect(game.hud._wound_note(f).contains("火線暴露"), "Fire from the open flank overrides nearby cover")
	f.fighters[1].position = Vector3(-8, 0, 5)
	f.me.suppress(Vector3(0, 1.35, 2.5), 0.5)
	f._decide(0)
	expect(game.hud._wound_note(f).contains("等待救援"), "No false promise while a nearby ally is pinned")
	f.me.casualty_age = 3.1
	f._decide(0)
	expect(game.hud._wound_note(f).contains("已入掩體，隊友過緊嚟"), "Covered patient sees a dispatched medic")
	f.me.position = Vector3(-17, 0, 0)
	f.me.suppress(Vector3(-7, 1.35, 0), 0.5)
	f.me.suppressed_age = 3.1
	f._decide(0)
	expect(not f.me.braced and game.hud._wound_note(f).contains("已入掩體"), "A farmhouse stays solid after the three-second threat window")
	f.me.position = Vector3(-8, 0, 0)
	f._decide(0)
	expect(not game.hud._wound_note(f).contains("已入掩體"), "Crawling back into the open clears the shelter message")

func spawn_positions() -> Array:
	return game.field.fighters.map(func(u): return u.position)

func check_autonomy(starts: Array) -> void:
	# Two staggered smoke screens can delay a reply until 27 s.
	var fired := [false, false]
	var advanced := [false, false]
	for second in 30:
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
