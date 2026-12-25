extends "res://field_unit.gd"

const Guns := preload("res://weapon_data.gd")
const LOADOUT := [1, 0, 3, 2, 0, 1]
enum Peek { COVER, RISE, FIRE, LOWER }

var id: int
var side: int
var slot: int
var grenades: int
var grenade_cd := 0.0
var toss_left := 0.0
var braced := false
var suppressed_from := Vector3.ZERO
var suppressed_age := INF
var peek_in := 0.33
var peek_out := 0.27
var phase := Peek.COVER
var peek_time := 0.0
var peek_shots := 0
var weapon: int
var ammo: int
var reserve: int
var nav := preload("res://ai/navigation.gd").new()
var intent := {}
var treatment := 0.0
var kits := 1
var heat := 0.0
var motion := 1.0
var reload_left := 0.0
var crouched := false
var shots := 0

func deploy(commander_gun: int, random: RandomNumberGenerator, model = null) -> void:
	weapon = commander_gun if slot == 0 else LOADOUT[(slot - 1) % LOADOUT.size()]
	grenades = 2 if side == 0 else 1
	peek_in = random.randf_range(0.28, 0.38)
	peek_out = random.randf_range(0.22, 0.32)
	ammo = Guns.GUNS[weapon].mag
	reserve = Guns.GUNS[weapon].reserve
	setup("player" if model else ("ally" if side == 0 else "enemy"), int(slot < 2), model, true, random)
	add_child(nav)
	avatar.rotation.y = -PI / 2 if side == 0 else PI / 2
	avatar.set_scope(weapon == 2)
	avatar.set_lmg(weapon == 3)
	_pose(0.2)

func _pose(dt: float) -> void:
	var amount := -1.0
	if phase == Peek.RISE:
		amount = 1.0 - smoothstep(0.0, peek_in, peek_time)
	elif phase == Peek.LOWER:
		amount = smoothstep(0.0, peek_out, peek_time)
	avatar.update_pose(dt, avatar.basis.inverse() * velocity, crouched,
		Guns.GUNS[weapon].automatic, muzzle_kick, reload_left > 0, amount)
	sync_pose()

func _peek(dt: float, request: bool) -> void:
	peek_time += dt
	if condition != "ready" or (not request and intent.get("stance") == "stand"):
		phase = Peek.COVER
		peek_shots = 0
		peek_time = 0
	elif phase == Peek.COVER:
		if request and peek_time >= 0 and avatar.is_crouched():
			phase = Peek.RISE
			peek_time = 0
	elif phase == Peek.RISE and peek_time >= peek_in:
		phase = Peek.FIRE
		peek_time = 0
	elif phase == Peek.FIRE and (peek_time >= 0.38 or peek_shots >= (3 if Guns.GUNS[weapon].automatic else 1)):
		phase = Peek.LOWER
		peek_time = 0
	elif phase == Peek.LOWER and peek_time >= peek_out:
		phase = Peek.COVER
		peek_shots = 0
		peek_time = -0.45

func can_shoot() -> bool:
	if condition != "ready" or avatar.treating or toss_left > 0 or reload_left > 0 or ammo <= 0 or fire_delay > 0:
		return false
	if phase != Peek.FIRE and (phase != Peek.COVER or (braced and intent.get("peek", false))):
		return false
	braced = Guns.braced(self)
	return Guns.can_fire(weapon, avatar.low_profile(), braced)

func facing(point: Vector3) -> bool:
	return -avatar.basis.z.dot(position.direction_to(point)) >= 0.98

func follow(dt: float, target: Vector3, firing: bool) -> void:
	var gun: Dictionary = Guns.GUNS[weapon]
	heat = move_toward(heat, 0, dt * Guns.COOLING)
	grenade_cd = maxf(0, grenade_cd - dt)
	toss_left = maxf(0, toss_left - dt)
	avatar.toss = toss_left / 0.32
	var active: bool = condition == "ready" and not avatar.treating and toss_left <= 0
	var stance: String = intent.get("stance", "stand") if active else "stand"
	var request: bool = active and braced and intent.get("peek", false)
	_peek(dt, request and reload_left <= 0 and ammo > 0)
	crouched = phase != Peek.FIRE and (stance == "crouch" or request or phase != Peek.COVER)
	avatar.crawling = stance == "prone" and not crouched and phase == Peek.COVER
	var speed := 1.05 if avatar.crawling else (2.1 if crouched else 4.55)
	nav.steer(intent.get("move_target", position), speed * gun.get("speed", 1.0) if active else 0.0)
	var toward := target - position if firing else velocity
	if toward.length_squared() > 0.01:
		avatar.rotation.y = rotate_toward(avatar.rotation.y, atan2(-toward.x, -toward.z), dt * 6.0)
	if active:
		if reload_left > 0:
			reload_left = maxf(0, reload_left - dt)
			if reload_left <= 0:
				ammo = mini(gun.mag, reserve)
				reserve -= ammo
		elif ammo == 0 and reserve > 0:
			reload_left = gun.reload
	_pose(dt)
	var settle := Guns.settle_time(weapon, avatar.low_profile())
	motion = 1.0 if velocity.length_squared() > 0.01 else maxf(0, motion - dt / settle)
