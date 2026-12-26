extends Node3D

# Independent voices let a previous shot decay under the next shot or the bolt.
const ENEMY := preload("res://assets/sfx/enemy.wav")
@onready var rifle := _voice(preload("res://assets/sfx/rifle.wav"), -5, 3)
@onready var smg := _voice(preload("res://assets/sfx/smg.wav"), -10, 5)
@onready var dry := _voice(preload("res://assets/sfx/empty.wav"), -9)
@onready var bolt := _voice(preload("res://assets/sfx/bolt.wav"), -6)
@onready var steel := _voice(preload("res://assets/sfx/metal.wav"), -8, 3)
@onready var rifle_reload := _voice(preload("res://assets/sfx/rifle_reload.wav"), -6)
@onready var mag_reload := _voice(preload("res://assets/sfx/reload.wav"), -8)
@onready var cycle := _delay(0.21, bolt)
@onready var ping := _delay(0.075, steel)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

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

func fired(role: String, hit_steel: bool) -> void:
	if not can_process():
		return
	if role in ["smg", "lmg", "pistol"]:
		smg.play()
	else:
		rifle.play()
		if role in ["rifle", "sniper", "shotgun"]:
			cycle.start()
	if hit_steel:
		ping.start()

func enemy_fire(at: Vector3) -> void:
	_spatial(at, ENEMY)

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
		if child is AudioStreamPlayer:
			child.stop()
		elif child is AudioStreamPlayer3D:
			child.stop()
			child.queue_free()
