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

# A loud bass note can pass a peak check while the melody is inaudible on speakers.
func check_music(voice: AudioStreamPlayer) -> void:
	capture.clear_buffer()
	await frames(60)
	var samples := capture.get_buffer(capture.get_frames_available())
	var alpha := 1.0 - exp(-TAU * 400.0 / AudioServer.get_mix_rate())
	var bass := 0.0
	var energy := 0.0
	for sample in samples:
		bass += alpha * (sample.x - bass)
		energy += (sample.x - bass) ** 2
		loudest = maxf(loudest, absf(sample.x))
	var level := linear_to_db(sqrt(energy / maxi(1, samples.size())))
	print(voice.stream.resource_path, " above 400 Hz (high pass) ", level, " dBFS")
	expect(voice.playing and level > -18.0, "Music carries above the bass on the Master bus")

func check_audio() -> void:
	var s = game.sounds
	s._pitch.seed = 1941
	var clips := [s.step.stream, s.ring.stream, s.click.stream, s.alert.stream, s.menu.stream, s.combat.stream]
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
	for song: AudioStreamWAV in [s.menu.stream, s.combat.stream]:
		var pcm := song.data
		expect(song.get_length() >= 16 and song.get_length() <= 24 and song.loop_mode == AudioStreamWAV.LOOP_FORWARD
			and song.loop_begin == 0 and song.loop_end == pcm.size() / 2, "Full loop " + song.resource_path)
		var energy := 0.0
		for i in range(0, pcm.size(), 2):
			energy += (pcm.decode_s16(i) / 32768.0) ** 2
		var rms := linear_to_db(sqrt(2 * energy / pcm.size()))
		expect(absf(rms + 10.0) < 0.5, "Score RMS %.2f dBFS" % rms)
	if AudioServer.get_driver_name() == "Dummy":
		expect(s.music_muted and not s.menu.playing and not s.combat.playing, "Silent music on dummy audio")
	if s.music_muted:
		tap(KEY_M)
	await isolate()
	await frames(48)
	expect(s.menu.playing and is_zero_approx(s.menu.volume_db) and peaks().x > 0.3, "Audible opening score")
	await check_music(s.menu)
	s.menu.seek(s.menu.stream.get_length() - 0.1)
	await frames(20)
	expect(s.menu.playing and s.menu.get_playback_position() < 1, "Music wraps without a restart")
	s.music(true)
	await frames(20)
	expect(s.menu.playing and s.combat.playing and s.combat.volume_db < -3 and s.menu.volume_db < 0, "Smooth crossfade")
	await frames(30)
	expect(not s.menu.playing and is_equal_approx(s.combat.volume_db, -3), "Only combat score remains")
	await check_music(s.combat)
	s.fired("rifle", false)
	s.fired("sniper", false)
	s.explosion(game.listener.global_position, "grenade")
	s.explosion(game.listener.global_position, "grenade")
	await frames(18)
	var volley := peaks()
	expect(s.combat.playing and volley.x > 0.65 and volley.x < 1 and volley.y < 1,
		"Combat score with simultaneous rifle, sniper and two blasts stays below clipping")
	tap(KEY_F1)
	var at: float = s.combat.get_playback_position()
	await frames(12)
	expect(game.paused and s.combat.get_playback_position() > at and peaks().x > 0.06, "Music continues in pause menu")
	tap(KEY_M)
	await frames(55)
	await isolate()
	await frames(5)
	expect(s.music_muted and not s.combat.playing and peaks().is_zero_approx(), "M fades music to silence")
	tap(KEY_M)
	await frames(78)
	var restored := peaks()
	print("Paused music restored ", restored, " at ", s.combat.volume_db, " dB")
	expect(s.combat.playing and restored.x > 0.06, "M restores audible combat music while still paused")
	tap(KEY_M)
	tap(KEY_F1)
	await frames(50)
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
	expect(loudest < 1.0, "No clipped samples in this run")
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
