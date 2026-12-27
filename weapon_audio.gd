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
@onready var menu := _voice(preload("res://assets/music/menu_bgm.wav"), -80)
@onready var combat := _voice(preload("res://assets/music/combat_bgm.wav"), -80)
var music_muted := AudioServer.get_driver_name() == "Dummy"
var _track: AudioStreamPlayer
var _fade: Tween
var _pitch := RandomNumberGenerator.new()

func _ready() -> void:
	# Limit peaks only when several reports and the score overlap.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	process_mode = Node.PROCESS_MODE_PAUSABLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# The pause screen can still preview and mute music. Weapon sounds stay paused.
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	combat.process_mode = Node.PROCESS_MODE_ALWAYS
	click.process_mode = Node.PROCESS_MODE_ALWAYS

# The two loops and button clicks survive F9/F10 scene changes.
func music(in_battle: bool) -> void:
	var next := combat if in_battle else menu
	if next != _track:
		_track = next
		_crossfade()

func toggle_music() -> void:
	music_muted = not music_muted
	_crossfade()

func _crossfade() -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for voice in [menu, combat]:
		var active: bool = voice == _track and not music_muted
		if active and not voice.playing:
			voice.play()
		var gain := 0.0 if voice == menu else -3.0
		_fade.tween_property(voice, "volume_linear", db_to_linear(gain) if active else 0.0, 0.7)
		if not active:
			_fade.tween_callback(voice.stop).set_delay(0.7)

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
		if child is AudioStreamPlayer and child not in [menu, combat, click]:
			child.stop()
		elif child is AudioStreamPlayer3D:
			child.stop()
			child.queue_free()
