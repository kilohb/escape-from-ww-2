extends "res://tests/range_check.gd"

# Run at real-time speed with --headless --max-fps 120, not --fixed-fps.
# Only the game's own Master bus is sampled, with no microphone or desktop audio.
var capture := AudioEffectCapture.new()
var loudest := 0.0
const Effect := preload("res://range.gd").ShotEffect
var rounds := 0
var warm := []
var latest: Effect

func streak_added(node: Node) -> void:
	if node is Effect:
		rounds += 1
		latest = node
		if node.warm:
			warm.append(rounds)

func peaks() -> Vector2:
	var level := Vector2.ZERO
	for sample in capture.get_buffer(capture.get_frames_available()):
		level = level.max(sample.abs())
	loudest = maxf(loudest, maxf(level.x, level.y))
	return level

func isolate() -> void:
	game.sounds.reset()
	await frames(8)
	capture.clear_buffer()

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.start_in_field = false
	root.add_child(game)
	game.rng.seed = 1309
	game.child_entered_tree.connect(streak_added)
	capture.buffer_length = 3.0
	AudioServer.add_bus_effect(0, capture)
	# Initial loading can batch several physics ticks before the first rendered frame.
	await process_frame
	await process_frame
	await frames(6)
	var s = game.sounds
	var pos: Vector3 = game.listener.global_position
	expect(game.listener.is_current(), "Listener is attached to soldier")
	for voice in [s.rifle, s.smg, s.bolt, s.dry, s.rifle_reload, s.mag_reload, s.steel]:
		expect(voice.stream.get_length() > 0.1 and not voice.playing, "Loaded and quiet on spawn")
	await track(game.props.plates[2].global_position)
	shoot(true)
	shoot(false)
	await frames(3)
	expect(s.rifle.playing and game.hits == 1 and rounds == 1, "One live rifle report and short streak")
	expect(is_instance_valid(latest) and latest.show_muzzle and latest.ends.size() == 1 and not latest.warm,
		"One pale streak with a muzzle flash")
	await frames(3)
	expect(not is_instance_valid(latest), "Flash and streak clear within a few frames")
	await frames(11)
	expect(s.steel.playing and s.bolt.playing, "Delayed steel strike and bolt")
	expect(peaks().x > 0.05, "Rifle mixed into game output")
	tap(KEY_R)
	await frames(3)
	expect(s.rifle_reload.playing and not s.bolt.playing, "Rifle loading replaces bolt")
	tap(KEY_3)
	expect(not s.rifle_reload.playing, "Weapon change stops loading")
	await isolate()
	await frames(6)
	point(Vector3(10,1,5))
	rounds = 0
	game.ammo[2] = 9
	shoot(true)
	await frames(58)
	expect(game.ammo[2] == 0 and s.smg.playing, "Automatic fire uses SMG clip")
	expect(rounds == 9 and warm == [4, 8], "Every fourth automatic shot is warmer")
	expect(not s.dry.playing and game.reload_time == 0, "No auto-click or reload on last shot")
	expect(peaks().x > 0.04, "SMG mixed into game output")
	shoot(false)
	await isolate()
	shoot(true)
	await frames(5)
	expect(s.dry.playing, "Dry click on fresh press")
	await frames(24)
	expect(not s.dry.playing and game.ammo[2] == 0, "Held dry trigger does not loop")
	expect(peaks().x > 0.03, "Dry click audible")
	shoot(false)
	tap(KEY_R)
	await frames(4)
	expect(s.mag_reload.playing, "SMG magazine audio")
	tap(KEY_ESCAPE)
	await frames(4)
	expect(s.mag_reload.stream_paused, "Pause freezes audio")
	tap(KEY_ESCAPE)
	tap(KEY_T)
	await frames(4)
	expect(not s.mag_reload.playing, "Reset cancels magazine audio")
	await isolate()
	s.enemy_fire(pos + Vector3.LEFT * 6)
	await frames(22)
	var left := peaks()
	expect(left.x > left.y * 1.2 and left.x > 0.02, "Left enemy pans left")
	tap(KEY_F5)
	aim_screen(root.get_visible_rect().size * Vector2(0.5, 0.01))
	await frames(340)
	expect(game.extended and game.pan.length() > 50 and game.listener.global_position.is_equal_approx(pos), "Looking 80 m ahead never moves listener")
	await isolate()
	s.enemy_fire(pos + Vector3.RIGHT * 6)
	await frames(22)
	var right := peaks()
	expect(right.y > right.x * 1.2 and right.y > 0.02, "Right enemy pans right even at full extension")
	expect(absf(left.x - right.y) < 0.05, "Panning camera preserves volume at equal distances")
	await isolate()
	s.enemy_fire(pos + Vector3.RIGHT * 12)
	await frames(22)
	var far := peaks()
	expect(far.y > 0.005 and far.y < right.y * 0.8, "Distant enemy is quieter")
	await frames(87)
	expect(s.find_children("*", "AudioStreamPlayer3D", false, false).is_empty(), "Enemy voices cleaned up")
	await isolate()
	game.switch_mode(true)
	game.field.thrower.launch(pos, game.player.position + Vector3.RIGHT * 3, "flash")
	await game.field.thrower.landed
	await frames(12)
	var ping := peaks()
	expect(ping.y > 0.01 and ping.y > ping.x, "Landing ping audible to the right before the flash")
	expect(loudest < 1.0, "No clipped samples in this run")
	var previous := rounds
	game._tracer(pos + Vector3.RIGHT * 12.0, PackedVector3Array([pos]), false, false)
	expect(rounds == previous + 1 and not latest.show_muzzle, "Hidden guard has no visible muzzle")
	await frames(14)
	expect(not is_instance_valid(latest), "Incoming streak removed")
	print("Master peaks ", loudest, " 6 m L/R ", left, " / ", right, " 12 m ", far)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	print("FEEDBACK CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
