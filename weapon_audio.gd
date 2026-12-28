extends Node3D

# Independent voices let a previous shot decay under the next shot or the bolt.
const ENEMY := preload("res://assets/sfx/enemy.wav")
const BURSTS := {
	"grenade": preload("res://assets/sfx/frag_boom.wav"),
	"smoke": preload("res://assets/sfx/smoke_hiss.wav"),
	"flash": preload("res://assets/sfx/flash_bang.wav"),
}
@onready var guns := {
	"rifle": _voice(preload("res://assets/sfx/rifle.wav"), -5, 3),
	"smg": _voice(preload("res://assets/sfx/smg.wav"), -10, 5),
	"shotgun": _voice(preload("res://assets/sfx/shotgun.wav"), -5, 2),
	"sniper": _voice(preload("res://assets/sfx/sniper.wav"), -5, 2),
	"lmg": _voice(preload("res://assets/sfx/lmg.wav"), -9, 6),
	"pistol": _voice(preload("res://assets/sfx/pistol.wav"), -7, 3),
}
@onready var ring := _voice(preload("res://assets/sfx/flash_ring.wav"), -5)
@onready var step := _voice(preload("res://assets/sfx/footstep.wav"), -13, 2)
@onready var click := _voice(preload("res://assets/sfx/ui_click.wav"), -11)
@onready var alert := _voice(preload("res://assets/sfx/ui_alert.wav"), -12)
@onready var dry := _voice(preload("res://assets/sfx/empty.wav"), -9)
@onready var bolt := _voice(preload("res://assets/sfx/bolt.wav"), -6)
@onready var steel := _voice(preload("res://assets/sfx/metal.wav"), -8, 3)
@onready var rifle_reload := _voice(preload("res://assets/sfx/rifle_reload.wav"), -6)
@onready var mag_reload := _voice(preload("res://assets/sfx/reload.wav"), -8)
@onready var cycle := _delay(0.21, bolt)
@onready var ping := _delay(0.075, steel)
const menu := &"menu"
const combat := &"combat"
const CROSSFADE := 0.7
# Match average levels by RMS. Blend into the next pass before
# the quiet tails (up to 17 seconds on Aftermath), keeping the MP3s intact.
const PLAYLIST := {
	menu: [
		{"title": "The Descent", "gain": -5, "start": 0.35, "out": 184.0},
		{"title": "Aftermath", "gain": 9, "start": 0.55, "out": 175.0},
		{"title": "Hero Down", "gain": -4, "start": 1.0, "out": 203.4},
	],
	combat: [
		{"title": "Five Armies", "gain": -10, "start": 0.0, "out": 149.8},
		{"title": "Prelude and Action", "gain": -9, "start": 0.0, "out": 96.0},
		{"title": "Volatile Reaction", "gain": -14, "start": 0.0, "out": 161.1},
		{"title": "Strength of the Titans", "gain": -11, "start": 0.25, "out": 55.6},
	],
}
var music_muted := false
var _track := menu
var _selected := {menu: 0, combat: 0}
var _score: AudioStreamPlayer
var _fade: Tween
var _loop := Timer.new()
var _pitch := RandomNumberGenerator.new()

func _ready() -> void:
	# Limit peaks when gunfire and explosions overlap.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	process_mode = Node.PROCESS_MODE_PAUSABLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Keep UI clicks and the score alive while paused.
	click.process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, &"Music")
	_loop.process_mode = Node.PROCESS_MODE_ALWAYS
	_loop.one_shot = true
	_loop.timeout.connect(_play_music)
	add_child(_loop)

func _exit_tree() -> void:
	if _score:
		for child in get_children():
			if child is AudioStreamPlayer and child.bus == &"Music":
				child.stop()
		# Let the real-time mixer release active MP3s, including outgoing fades.
		OS.delay_msec(85)

func music(in_battle: bool) -> void:
	var group := combat if in_battle else menu
	if _track != group or not _score:
		_track = group
		_play_music()

func music_title() -> String:
	return PLAYLIST[_track][_selected[_track]].title

func next_music(step: int) -> String:
	_selected[_track] = posmod(_selected[_track] + step, PLAYLIST[_track].size())
	_play_music()
	return music_title()

func _play_music() -> void:
	var song: Dictionary = PLAYLIST[_track][_selected[_track]]
	var stream: AudioStreamMP3 = load("res://assets/music/%s.mp3" % song.title.to_lower().replace(" ", "_"))
	stream.loop = true
	if _score:
		_fade.kill()
		var release := _score.create_tween()
		release.tween_property(_score, "volume_linear", 0.0, CROSSFADE)
		release.tween_callback(_score.queue_free)
	_score = _voice(stream, -80)
	_score.process_mode = Node.PROCESS_MODE_ALWAYS
	_score.bus = &"Music"
	_score.play(song.start)
	_fade = _score.create_tween()
	_fade.tween_property(_score, "volume_linear", db_to_linear(song.gain), CROSSFADE)
	_loop.start(song.out - song.start)

func toggle_music() -> void:
	music_muted = not music_muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), music_muted)

func _voice(clip: AudioStream, gain: float, voices := 1) -> AudioStreamPlayer:
	var channel := AudioStreamPlayer.new()
	channel.stream = clip
	channel.volume_db = gain
	channel.max_polyphony = voices
	add_child(channel)
	return channel

func _delay(seconds: float, voice: AudioStreamPlayer) -> Timer:
	var timer := Timer.new()
	timer.wait_time = seconds
	timer.one_shot = true
	timer.timeout.connect(voice.play)
	add_child(timer)
	return timer

func fired(role: String, hit_steel: bool, suppressed := false) -> void:
	if not can_process():
		return
	var report: AudioStreamPlayer = guns.get(role, guns.rifle)
	if not report.has_meta("level"):
		report.set_meta("level", report.volume_db)
	report.volume_db = report.get_meta("level") - (14.0 if suppressed else 0.0)
	report.pitch_scale = _pitch.randf_range(0.95, 1.05)
	report.play()
	if role in ["rifle", "sniper", "shotgun"]:
		cycle.start()
	if hit_steel:
		ping.start()

func enemy_fire(at: Vector3, role := "rifle") -> void:
	var clip: AudioStream = ENEMY if role in ["rifle", "semi"] else guns[role].stream
	_spatial(at, clip, _pitch.randf_range(0.95, 1.05))

func footstep(quiet: bool, landing := false) -> void:
	step.pitch_scale = 0.65 if landing else _pitch.randf_range(0.95, 1.05)
	step.volume_db = -8 if landing else (-19 if quiet else -13)
	step.play()

func explosion(at: Vector3, kind: String) -> void:
	_spatial(at, BURSTS[kind])

func grenade_landed(at: Vector3) -> void:
	_spatial(at, steel.stream, 1.6)

func _spatial(at: Vector3, clip: AudioStream, pitch := 1.0) -> void:
	if not can_process():
		return
	var shot := AudioStreamPlayer3D.new()
	shot.stream = clip
	shot.pitch_scale = pitch
	shot.volume_db = -6.0
	shot.unit_size = 5.0
	shot.max_db = -6.0
	shot.finished.connect(shot.queue_free)
	add_child(shot)
	shot.global_position = at
	shot.play()

func load_rounds(role: String) -> void:
	cancel_handling()
	if role in ["rifle", "sniper", "shotgun"]:
		rifle_reload.play()
	else:
		mag_reload.play()

func cancel_handling() -> void:
	cycle.stop()
	bolt.stop()
	rifle_reload.stop()
	mag_reload.stop()

func reset() -> void:
	cancel_handling()
	ping.stop()
	for child in get_children():
		if child is AudioStreamPlayer and child.process_mode != Node.PROCESS_MODE_ALWAYS:
			child.stop()
		elif child is AudioStreamPlayer3D:
			child.stop()
			child.queue_free()
