extends "res://tests/range_check.gd"

const Battle := preload("res://ai/battle.gd")
const Idle := preload("res://ai/brain_base.gd")
var terrain: Battle.Village
var battle: Battle

func run() -> void:
	game = preload("res://village.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	terrain = game.scenery
	game.formation.approach = "west"
	game.rng.seed = 1939
	tap(KEY_T)
	game.field.brains[0] = Idle.new()
	await frames(420)
	await panorama()
	game.formation.attack_commander = 0
	tap(KEY_TAB)
	battle = game.field
	battle.brains = [Idle.new(), Idle.new()]
	var inv := battle.me.inventory
	tap(KEY_6)
	expect(game.weapon == 0 and inv.secondary == 6, "Village keys cannot conjure a machine gun")
	var issue := [inv.DB.weapon(5, Battle.Guns.GUNS[5].mag)]
	expect(inv.equip_item(issue, 0, "secondary") and issue.is_empty() and inv.select_slot("primary"),
		"Equip a loaded MG34 alongside the issued Kar 98k")
	game.apply_loadout()
	for u in battle.units:
		u.position = Vector3(-30, 0, 18 + u.id)
		u.sync_pose()
	var enemy := battle.commanders[1]
	game.player.position = terrain.ladder
	await frames(4)
	expect(battle.vault_hint == "按住 Space 爬梯", "Ladder prompt at feet")
	tap(KEY_SPACE)
	await frames(6)
	expect(not battle.vaulting and game.player.position.y == 0, "A tap is not a ladder hold")
	var away := enemy.position
	var exit: Vector3 = battle.Climb.entrance(terrain, terrain.TOWER.y, true)
	terrain._solid(exit + Vector3.UP * 0.65, Vector3.ONE)
	await frames(3)
	key(KEY_SPACE, true)
	await frames(10)
	key(KEY_SPACE, false)
	expect(not battle.vaulting and game.player.position.y == 0, "Static crate blocks ladder exit")
	terrain.cover.get_child(-1).queue_free()
	enemy.position = exit
	await frames(3)
	key(KEY_SPACE, true)
	await frames(43)
	expect(battle.vaulting and game.avatar.climbing and not game.avatar._gun.visible, "Climb unarmed even with a soldier at the exit")
	enemy.position = away
	tap(KEY_X)
	expect(game.avatar.dive_left == 0 and not game.avatar.crawling, "Cannot dive during a climb")
	expect(game.player.position.y > 0.7 and game.player.position.y < 1.2, "Rung speed near 1.8 m/s")
	expect(battle.me._head.global_position.y > 2.0 and battle.me.collision_layer == battle.me.PLAYER, "Hit volume follows the climber")
	shoot(true)
	shoot(false)
	key(KEY_SPACE, false)
	await frames(27)
	expect(game.shots == 0 and not battle.vaulting and game.player.position.y == 0, "Early release returns to ground without firing")
	key(KEY_SPACE, true)
	await frames(100)
	expect(battle.vaulting and game.player.position.y > terrain.TOWER.y * 0.5, "Injury test starts above halfway")
	battle.me.down(false)
	await frames(3)
	key(KEY_SPACE, false)
	expect(not battle.vaulting and game.player.position.y == 0 and not game.avatar.climbing, "Injury releases the ladder")
	battle.me.revive()
	enemy.position = exit
	enemy.down(false)
	await frames(24)
	key(KEY_SPACE, true)
	await frames(172)
	key(KEY_SPACE, false)
	expect(game.player.position.y >= 3.4 and game.player.position == game.marker.position and not battle.vaulting, "Step onto tower past casualty")
	enemy.position = away
	enemy.revive()
	expect(not game.avatar.can_dive(game.player), "Tower does not permit a dive")
	expect(battle.vault_hint == "按住 Space 爬落", "Descend prompt")
	var top: Vector3 = game.player.position
	key(KEY_S, true)
	await frames(11)
	key(KEY_S, false)
	expect(game.player.position.z <= terrain.TOWER.z + 1.2, "No walking into empty air")
	game.player.position = top
	key(KEY_SPACE, true)
	await frames(170)
	key(KEY_SPACE, false)
	expect(game.player.position.y == 0 and not battle.vaulting and not game.avatar.climbing, "Descend to road")
	game.player.position = terrain.ledge
	await frames(4)
	expect(battle.vault_hint == "Space 爬上" and not game.braced, "Ground cannot brace against balcony")
	tap(KEY_SPACE)
	await frames(30)
	expect(battle.vaulting and not game.avatar.climbing and not game.avatar._gun.visible and game.player.position.y > 0.7, "Mantle clears ledge")
	await frames(35)
	expect(game.player.position.y >= 1.5 and battle.vault_hint == "Space 跳落", "Reach first floor")
	var upper: Vector3 = game.player.position
	game.player.position = terrain.ruin_pos
	await frames(3)
	tap(KEY_SPACE)
	await frames(5)
	expect(game.braced and not battle.vaulting and game.player.position.y == terrain.RUIN.y, "Parapet can brace but is not a ground vault")
	game.player.position = upper
	await frames(2)
	tap(KEY_SPACE)
	await frames(65)
	expect(not battle.vaulting and game.player.position.y == 0, "Drop to ground")
	for post in [terrain.lookout_pos, terrain.ruin_pos]:
		await crossfire(post, enemy)
	print("VERTICALITY CHECK  %d/%d" % [count - problems.size(), count])
	await finish_checks()

func crossfire(post: Vector3, enemy: Battle.Fighter) -> void:
	var road := Vector3(post.x - 10, 0, post.z)
	for upstairs in [true, false]:
		game.player.position = post if upstairs else road
		enemy.position = road if upstairs else post
		enemy._state("ready")
		enemy.grace = 0
		enemy.helmet = 0
		enemy.vest = 0
		enemy.avatar.rotation.y = -PI / 2 if upstairs else PI / 2
		enemy.sync_pose()
		var shots: int = game.shots
		tap(KEY_2 if upstairs else KEY_1)
		expect(game.weapon == (5 if upstairs else 0) and game.switch_time == 1.0 and not battle.equipped,
			"Weapon slots draw the MG above or the rifle below and stow any grenade")
		await frames(58)
		shoot(true)
		shoot(false)
		await frames(1)
		expect(game.shots == shots and game.switch_time > 0, "Shot blocked through draw frame 59")
		await frames(1)
		expect(game.switch_time == 0, "Weapon is ready after one second")
		if upstairs:
			var lead := road + Vector3.BACK * 1.2
			await track(lead)
			expect(game.aim.distance_to(lead) < 0.05 and game.endpoint.distance_to(lead) < 0.05, "Off-target shot reaches the road from %s" % post)
		await track(enemy.avatar.body_center() if upstairs else enemy.avatar.head_center())
		await frames(55)
		expect(enemy.visible and battle._sees(enemy, battle.me), "Two-way visibility at %s" % post)
		expect(game.braced if upstairs else Battle.Guns.braced(enemy), "Upper rail supports the gun")
		var contact: Dictionary = game.shot_trace(0)
		expect(contact.collider == enemy and (upstairs or contact.shape == 0), "Clear bore from %s to %s, hit %s" % [game.player.position, enemy.position, contact.position])
		# Force a successful accuracy roll, not the outcome of the physical ray.
		var dice := RandomNumberGenerator.new()
		dice.seed = 1939
		while dice.randf() >= 0.05:
			dice.seed += 1
		game.rng.seed = dice.seed
		shoot(true)
		shoot(false)
		await frames(3)
		expect(game.shots == shots + 1 and enemy.condition != "ready", "Live fire reaches %s" % enemy.position)
	await frames(40)
	tap(KEY_Q if battle.kit == "medkit" else KEY_E)
	# Let the camera recentre before measuring a stationary throw to the millimetre.
	await frames(30)
	await track(post)
	var preview := battle.target_point
	expect(preview.distance_to(post + Vector3.UP * 0.11) < 0.05, "Deck throw at %s previewed at %s" % [post, preview])
	shoot(true)
	shoot(false)
	await frames(90)
	var landed := battle.thrower.live_grenades
	expect(landed.size() == 1 and landed[0].distance_to(preview) < 0.001,
		"Elevated throw matches preview %s within a millimetre, landed %s" % [preview, landed])

func panorama() -> void:
	if DisplayServer.get_name() == "headless":
		return
	game.set_physics_process(false)
	game.set_process(false)
	game.hud.hide()
	var centre := Vector3(4.8, 1.2, -6.0)
	var original: Transform3D = game.camera.transform
	game.camera.size = 29
	game.camera.position = centre + Vector3(-16, 21, 33)
	game.camera.look_at(centre)
	await frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/verticality.png")
	game.camera.transform = original
	game.hud.show()
	game.set_process(true)
	game.set_physics_process(true)
