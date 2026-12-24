extends "res://tests/range_check.gd"

# Filter unrelated desktop motion inside this offscreen test window only.
class TestPointer extends Node:
	func _input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.device != TEST_MOUSE:
			get_viewport().set_input_as_handled()

# Use actual screen input. Aiming at a world position changes the camera too,
# so track the visible target with small corrections the way a player does.
func aim_screen(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.device = TEST_MOUSE
	motion.position = root.get_final_transform() * pos
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func observe(held: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = root.get_final_transform() * game.mouse
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func track(pos: Vector3) -> void:
	for step in 70:
		var target: Vector2 = game.camera.unproject_position(pos)
		aim_screen(game.mouse + (target - game.reticle()) * 0.12)
		await physics_frame
	expect(game.reticle().distance_to(game.camera.unproject_position(pos)) < 2.0, "Can settle reticle on %s" % pos)
	expect(root.get_visible_rect().has_point(game.mouse), "Target reachable inside viewport")

func picture(file: String) -> void:
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/" + file + ".png")

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	# Offscreen GPU runs must not pause when another desktop window gains focus.
	game.pause_on_focus_loss = false
	root.add_child(game)
	root.add_child(TestPointer.new())
	await frames(6)
	game._pause(false)
	game.rng.seed = 127
	var screen := root.get_visible_rect().size
	var home: Vector3 = game.camera.position
	var middle = game.field.units[7]
	var distant = game.field.units[8]
	aim_screen(screen * Vector2(0.5,0.16))
	await frames(3)
	expect(middle.visible and not distant.visible, "Ordinary view sees open ground, with a sentry hidden in grass")
	tap(KEY_F6)
	await frames(2)
	expect(game.field.show_hitboxes and not distant.visible, "Debug outlines only on visible subjects")
	await picture("hitboxes")
	tap(KEY_F6)
	aim_screen(screen * Vector2(0.5,0.16))
	observe(true)
	await frames(47)
	expect(game.observing and middle.visible and not distant.visible, "Only mid-range sentry visible to basic rifle")
	expect(home.z - game.camera.position.z > 9, "Rifle looks ahead")
	var focus: Vector3 = game.camera.position
	await frames(30)
	expect(focus.distance_to(game.camera.position) < 0.003, "Fixed mouse has no camera drift")
	await track(middle.avatar.head_center())
	expect(game.shot_trace(0).collider == middle, "Rifle sight can reach 18 m")
	await picture("rifle_ads")
	tap(KEY_2)
	await frames(38)
	expect(not game.observing and home.distance_to(game.camera.position) < 0.02, "Switching weapon returns home")
	aim_screen(screen*Vector2(0.5,0.16))
	observe(true)
	await frames(44)
	expect(game.camera.position.distance_to(focus) < 0.02 and middle.visible, "SMG uses the same lookout as the rifle")
	await track(game.field.units[11].avatar.body_center())
	expect(game.field.units[11].visible and game.shot_trace(0).collider == game.field.units[11], "SMG reaches exposed 30 m sentry")
	await picture("smg_ads")
	aim_screen(screen * Vector2(0.5,0.16))
	await frames(23)
	tap(KEY_F5)
	await frames(2)
	expect(game.weapon == 0 and game.scoped and not game.observing, "Scope goes in slot one")
	# Check the actual camera displacement, not just an animation variable.
	var raise_start: Vector3 = game.camera.position
	expect(not game.lens.visible, "Attaching a scope mid-return does not raise it")
	observe(true)
	await frames(1)
	var first := raise_start.distance_to(game.camera.position)
	expect(first > 0 and first < 0.2, "Gentle first scope step (was over 5 m)")
	await frames(15)
	var midway := home.distance_to(game.camera.position)
	print("Scope raise from ",home.distance_to(raise_start)," m, first step ", first, " m, midway ", midway, " m")
	expect(midway > home.distance_to(raise_start) and midway < 33.5 and game.lens.visible, "Halfway through the raise")
	var glass_uv: Variant = game.glass.get_shader_parameter("aim_uv")
	expect(glass_uv is Vector2 and game.camera.unproject_position(game.aim).distance_to(glass_uv * screen) < 0.1, "Shot and optic coincide while raising")
	observe(false)
	await frames(2)
	expect(home.distance_to(game.camera.position) < midway, "Early release reverses immediately")
	await frames(15)
	expect(home.distance_to(game.camera.position) < 0.02 and not game.lens.visible, "Early release resets the lens")
	observe(true)
	await frames(32)
	var last := game.camera.position as Vector3
	await frames(3)
	expect(last.distance_to(game.camera.position) < 0.7, "Ease into the final position")
	expect(game.lens.visible and game.reticle().distance_to(screen * 0.5) < 0.01, "Glass and aiming ray centred")
	focus = game.camera.position
	await frames(24)
	expect(game.camera.position.distance_to(focus) < 0.01, "Scoped view stable with held mouse")
	expect(home.z - game.camera.position.z > 28 and distant.visible, "35m sentry becomes visible")
	await track(distant.avatar.head_center())
	expect(game.shot_trace(0).collider == distant, "Scoped head visible and reachable from spawn")
	await picture("scope_ads")
	observe(false)
	await frames(17)
	expect(not game.lens.visible and game.reticle() == game.mouse, "Unscoped aim returns to cursor")
	expect(not distant.visible and home.distance_to(game.camera.position) < 0.01, "Release recentres")
	for sign_x in [-1,1]:
		aim_screen(screen * Vector2(0.5 + sign_x * 0.34,0.5))
		observe(true)
		var before: Vector3 = game.camera.position
		await frames(2)
		expect(before.distance_to(game.camera.position) < 4, "Bound abrupt reversal speed")
		await frames(46)
		expect((game.camera.position.x - home.x) * sign_x > 26, "Sideways pan towards mouse")
	observe(false)
	observe(true)
	tap(KEY_ESCAPE)
	tap(KEY_C)
	await frames(2)
	expect(game.paused and game.hud.credits, "Credits accessible while paused")
	await picture("credits")
	tap(KEY_C)
	expect(game.paused and not game.hud.credits, "Credits return to control guide")
	tap(KEY_ESCAPE)
	expect(not game.observing, "Pause clears scope")
	observe(true)
	tap(KEY_3)
	expect(not game.observing and game.field.equipped, "Kit clears scope")
	tap(KEY_1)
	observe(true)
	game.field.me.down(false)
	await frames(2)
	expect(not game.observing, "Downed cannot scope")
	tap(KEY_T)
	await frames(4)
	tap(KEY_F5)
	# A hidden enemy must not shorten the grey preview or snap its height.
	# It's still possible to hit a target with unaimed fire.
	var guard = game.field.units[7]
	guard.position = game.field.BRUSH + Vector3(-0.95,0,0)
	await frames(3)
	point(guard.avatar.head_center())
	await frames(3)
	expect(not guard.visible and not game.on_target, "Hidden guard has no aiming hint")
	expect(game.aim.distance_to(guard.avatar.head_center()) > 0.15, "No hidden depth assist")
	guard.position = game.SPAWN + Vector3(0,0,-14)
	var front = game.field.units[2]
	front.position = game.SPAWN + Vector3(0,0,-6)
	await frames(3)
	point(guard.avatar.body_center())
	await frames(3)
	expect(game.shot_trace(0).collider == front, "Closer soldier blocks a shot towards another one")
	# Solid barn between the eye and a sentry.
	game.player.position = Vector3(17.6,0,0)
	guard.position = Vector3(17.6,0,-12)
	await frames(38)
	aim_screen(screen * Vector2(0.5,0.1))
	observe(true)
	await frames(35)
	expect(not guard.visible and game.blocked and not game.on_target, "Barn blocks sight and barrel")
	observe(false)
	tap(KEY_F4)
	await frames(5)
	expect(game.long_range and not game.field and not game.veil.visible, "F4 loads long range")
	tap(KEY_F5)
	aim_screen(screen*Vector2(0.5,0.3))
	observe(true)
	for i in 5:
		var plate: Vector3 = game.props.plates[i].global_position
		var d := Vector2(plate.x,plate.z-game.SPAWN.z).length()
		expect(absf(d - game.props.LONG_DISTANCES[i]) < 0.01, "Lane length %d" % i)
		await track(plate)
		expect(game.shot_trace(0).collider == game.props.plates[i], "Long range target %d reachable" % i)
	await picture("plate35")
	expect(game.lens.visible and not game.veil.visible, "Steel lane also has optics without field fog")
	shoot(true)
	await frames(76)
	shoot(false)
	expect(game.shots == 1 and game.ammo[0] == 4, "Held rifle trigger only fires once")
	expect(game.hits == 1, "Actual scoped bullet reaches 35m target")
	observe(false)
	tap(KEY_T)
	await frames(4)
	expect(game.long_range and game.hits == 0, "T preserves lane")
	expect(not game.lens.visible and game.look_phase == 0, "Restart clears the optical transition")
	tap(KEY_SPACE)
	await frames(4)
	expect(game.long_range and game.moving_targets, "Long moving targets")
	var target = game.props.plates[0]
	var start: Vector3 = target.global_position
	key(KEY_D,true)
	for tick in 21:
		point(target.global_position)
		await physics_frame
	expect(target.global_position.distance_to(start) > 0.2 and game.player.position.x > 1.0, "Shooter and target both moving")
	expect(game.shot_trace(0).collider == target, "Zero-spread preview follows a moving plate")
	key(KEY_D,false)
	tap(KEY_SPACE)
	tap(KEY_F4)
	tap(KEY_F5)
	await frames(3)
	expect(not game.long_range and not game.scoped and not game.props.signs[0].visible, "Return to original range")
	for gun in 2:
		tap(KEY_2 if gun else KEY_1)
		await frames(20)
		var base: float = game.spread
		key(KEY_D,true)
		await frames(12)
		var full_speed: float = game.player.velocity.length()
		expect(game.spread > base and full_speed > 4.5, "Walk and aim penalty")
		shoot(true)
		await frames(5)
		shoot(false)
		expect(game.player.velocity.length() < full_speed, "Movement slows while firing")
		key(KEY_D,false)
		await frames(3)
		expect(game.player.velocity.is_zero_approx() and game.stance_motion > 0, "No skating during recovery")
		await frames(11)
		expect((game.stance_motion <= 0) == (gun == 1), "SMG steadies sooner")
		await frames(19)
		expect(game.stance_motion == 0, "Stationary aim recovers")
	tap(KEY_F2)
	for level in 3:
		game.difficulty = level
		tap(KEY_T)
		await frames(4)
		var sentry = game.field.units[3]
		game.field.started = true
		game.field._alert(sentry)
		var ticks := 0
		while sentry.muzzle_kick == 0 and ticks < 120:
			await physics_frame
			ticks += 1
		print("Guard first shot, difficulty ",level," at ",ticks, " frames")
		expect(absi(ticks - [108,78,54][level]) <= 2, "First shot delay for level %d" % level)
	game.difficulty = 1
	tap(KEY_T)
	await frames(4)
	var alert = game.field.units[3]
	point(alert.avatar.body_center())
	await frames(3)
	game.field.started = true
	game.field._alert(alert)
	await frames(27)
	key(KEY_CTRL,true)
	await frames(64)
	expect(alert.fire_delay == 0 and alert.visible and game.field.me.vest == 1, "Crouch behind sandbags, spot the guard and stay protected")
	key(KEY_CTRL,false)
	print("OBSERVATION CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
