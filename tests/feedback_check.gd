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

func check_music() -> void:
	var s = game.sounds
	s.music(false)
	expect(s.music_muted and peaks().is_zero_approx(), "M silences the score across resets")
	tap(KEY_M)
	var first: AudioStreamPlayer = s._score
	s.reset()
	s.music(false)
	await frames(50)
	expect(first == s._score and first.playing and peaks().x > 0.01,
		"Resetting effects in the same group keeps the briefing score playing")
	for title in ["Aftermath", "Hero Down", "The Descent"]:
		expect(s.next_music(1) == title and s._score.stream is AudioStreamMP3 and s._score.stream.loop,
			"Briefing cycle loads looping MP3 " + title)
	expect(s.next_music(-1) == "Hero Down", "Previous wraps to the last briefing track")
	await frames(50)
	tap(KEY_F1)
	var outgoing: AudioStreamPlayer = s._score
	var level := outgoing.volume_linear
	s.music(true)
	await frames(18)
	expect(game.paused and outgoing.playing and outgoing.volume_linear > 0 and outgoing.volume_linear < level
		and s._score.playing and s._score.volume_linear > 0, "The two groups crossfade during pause")
	await frames(30)
	expect(not is_instance_valid(outgoing) and s.music_title() == "Five Armies", "Outgoing voice retires after 0.7 s")
	for title in ["Prelude and Action", "Volatile Reaction", "Strength of the Titans", "Five Armies"]:
		expect(s.next_music(1) == title and s._score.stream is AudioStreamMP3 and s._score.stream.loop,
			"Combat cycle loads looping MP3 " + title)
	s.music(false)
	expect(s.music_title() == "Hero Down", "Returning to briefing remembers its selection")
	s.music(true)
	s.next_music(1)
	await frames(50)
	var voices := 0
	for child in s.get_children():
		if child is AudioStreamPlayer and child.stream is AudioStreamMP3:
			voices += 1
	expect(voices == 1 and peaks().x > 0.01, "Rapid changes leave one audible track during pause")
	outgoing = s._score
	s._loop.start(0.01)
	await frames(8)
	expect(outgoing != s._score and outgoing.playing and s._score.playing and outgoing.stream == s._score.stream,
		"Loop blends a new pass of the chosen song before the silent tail")
	tap(KEY_M)
	await frames(10)
	capture.clear_buffer()
	await frames(10)
	expect(game.paused and s.music_muted and peaks().is_zero_approx(), "M mutes both overlapping voices during pause")
	s.click.play()
	await frames(8)
	expect(peaks().x > 0.01, "Pause menu clicks remain audible")
	tap(KEY_F1)
	tap(KEY_M)
	await frames(25)

func check_audio() -> void:
	var s = game.sounds
	s._pitch.seed = 1941
	var clips := [s.step.stream, s.ring.stream, s.click.stream, s.alert.stream]
	clips.append_array(s.BURSTS.values())
	for role in ["shotgun", "sniper", "lmg", "pistol"]:
		var voice: AudioStreamPlayer = s.guns[role]
		clips.append(voice.stream)
		s.fired(role, false)
		var pitch := voice.pitch_scale
		s.fired(role, false)
		expect(voice.playing and voice.stream.resource_path.ends_with(role + ".wav"), role + " has its own report")
		expect(absf(voice.pitch_scale - 1) <= 0.05 and pitch != voice.pitch_scale, role + " pitch varies per shot")
		s.reset()
	for clip: AudioStreamWAV in clips:
		expect(clip.mix_rate == 22050 and not clip.stereo and clip.format == AudioStreamWAV.FORMAT_16_BITS
			and clip.get_length() > 0, "Mono PCM16 " + clip.resource_path)
	await isolate()
	await check_music()
	capture.clear_buffer()
	s.fired("rifle", false)
	s.fired("sniper", false)
	s.explosion(game.listener.global_position, "grenade")
	s.explosion(game.listener.global_position, "grenade")
	await frames(18)
	var volley := peaks()
	expect(volley.x > 0.65 and volley.x < 0.98 and volley.y < 0.98,
		"Combat music, rifle, sniper and two blasts stay audible below 0.98")
	tap(KEY_M)
	await isolate()
	key(KEY_D, true)
	await game.avatar.footfall
	var gain: float = s.step.volume_db
	expect(s.step.playing, "Boot touches ground")
	for modifier in [KEY_SHIFT, KEY_CTRL]:
		key(modifier, true)
		await game.avatar.footfall
		expect(s.step.volume_db < gain, "Crouch and walk soften footsteps")
		key(modifier, false)
	await frames(2)
	tap(KEY_X)
	key(KEY_D, false)
	await frames(23)
	expect(s.step.playing and s.step.pitch_scale < 0.8 and s.step.volume_db > gain, "Dive lands with a low thud")
	tap(KEY_T)
	await isolate()

func run() -> void:
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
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
	expect(not s.music_muted and s._score.playing, "Music starts enabled")
	tap(KEY_M) # Isolate the effects for the stereo and distance checks.
	var pos: Vector3 = game.listener.global_position
	expect(game.listener.is_current(), "Listener is attached to soldier")
	for voice in [s.guns.rifle, s.guns.smg, s.bolt, s.dry, s.rifle_reload, s.mag_reload, s.steel]:
		expect(voice.stream.get_length() > 0.1 and not voice.playing, "Loaded and quiet on spawn")
	await track(game.props.plates[2].global_position)
	shoot(true)
	shoot(false)
	await frames(3)
	expect(s.guns.rifle.playing and game.hits == 1 and rounds == 1, "One live rifle report and short streak")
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
	expect(game.ammo[2] == 0 and s.guns.smg.playing, "Automatic fire uses SMG clip")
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
	# Compare the same pitch on all three rays so only distance and panning vary.
	s._pitch.seed = 1940
	s.enemy_fire(pos + Vector3.LEFT * 6)
	await frames(22)
	var left := peaks()
	expect(left.x > left.y * 1.2 and left.x > 0.02, "Left enemy pans left")
	tap(KEY_F5)
	aim_screen(root.get_visible_rect().size * Vector2(0.5, 0.01))
	await frames(340)
	expect(game.extended and game.sight_range() == 60 and game.pan.length() > 45 and game.listener.global_position.is_equal_approx(pos), "Looking 60 m ahead never moves listener")
	await isolate()
	s._pitch.seed = 1940
	s.enemy_fire(pos + Vector3.RIGHT * 6)
	await frames(22)
	var right := peaks()
	expect(right.y > right.x * 1.2 and right.y > 0.02, "Right enemy pans right even at full extension")
	expect(absf(left.x - right.y) < 0.05, "Panning camera preserves volume at equal distances")
	await isolate()
	s._pitch.seed = 1940
	s.enemy_fire(pos + Vector3.RIGHT * 12)
	await frames(22)
	var far := peaks()
	expect(far.y > 0.005 and far.y < right.y * 0.8, "Distant enemy is quieter")
	await frames(87)
	expect(s.find_children("*", "AudioStreamPlayer3D", false, false).is_empty(), "Enemy voices cleaned up")
	await isolate()
	await check_audio()
	game.switch_mode(true)
	game.field.thrower.launch(pos, game.player.position + Vector3.RIGHT * 3, "flash")
	await game.field.thrower.landed
	await frames(12)
	var ping := peaks()
	expect(ping.y > 0.01 and ping.y > ping.x, "Landing ping audible to the right before the flash")
	expect(loudest < 0.98, "Master peaks below 0.98")
	var previous := rounds
	game._tracer(pos + Vector3.RIGHT * 12.0, PackedVector3Array([pos]), false, false)
	expect(rounds == previous + 1 and not latest.show_muzzle, "Hidden guard has no visible muzzle")
	await frames(14)
	expect(not is_instance_valid(latest), "Incoming streak removed")
	await game.field.thrower.burst
	expect(s.ring.playing and game.field.me.condition == "stun", "Flash rings only on player stun")
	expect(s.get_child(-1).stream == s.BURSTS.flash, "Flash bang at impact")
	expect(s.ring.get_playback_position() < 0.15 and is_equal_approx(s.ring.stream.get_length(), 1.5), "Full stun rings for 1.5 seconds")
	game.field.me.tick(1.5)
	tap(KEY_X)
	await frames(18)
	game.field._burst(game.player.position + Vector3.RIGHT * 3, "flash")
	await frames(5)
	expect(s.ring.get_playback_position() > 0.7, "A prone outer hit plays the last 0.75 seconds")
	s.reset()
	game.field._burst(pos + Vector3.RIGHT * 6, "flash")
	expect(not s.ring.playing, "Distant flash has no ringing")
	game.field._burst(pos + Vector3.RIGHT * 5, "grenade")
	expect(s.get_child(-1).stream == s.BURSTS.grenade, "Frag sound at explosion")
	game.field.thrower._smoke(pos)
	expect(s.get_child(-1).stream == s.BURSTS.smoke, "Hiss at smoke bloom")
	print("Master peaks ", loudest, " 6 m L/R ", left, " / ", right, " 12 m ", far)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	print("FEEDBACK CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
