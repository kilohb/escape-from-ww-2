extends "res://field_unit.gd"

const Guns := preload("res://weapon_data.gd")
const LOADOUT := [0, 1, 0, 3, 2]

var id: int
var side: int
var weapon: int
var ammo: int
var reserve: int
var nav := preload("res://ai/navigation.gd").new()
var intent := {}
var suppression := 0.0
var treatment := 0.0
var kits := 1
var heat := 0.0
var motion := 1.0
var reload_left := 0.0
var expose := 0.0
var crouched := false
var shots := 0

func deploy(index: int, random: RandomNumberGenerator, model = null) -> void:
	id = index
	side = int(id >= 5)
	weapon = LOADOUT[id % 5]
	ammo = Guns.GUNS[weapon].mag
	reserve = Guns.GUNS[weapon].reserve
	setup("player" if model else ("ally" if side == 0 else "enemy"), int(id % 5 < 2), model, true, random)
	add_child(nav)
	avatar.rotation.y = -PI / 2 if side == 0 else PI / 2
	avatar.set_scope(weapon == 2)
	avatar.set_lmg(weapon == 3)
	_pose(0.2)

func _pose(dt: float) -> void:
	avatar.update_pose(dt, avatar.basis.inverse() * velocity, crouched,
		Guns.GUNS[weapon].automatic, muzzle_kick, reload_left > 0)
	sync_pose()

func follow(dt: float, target: Vector3, firing: bool) -> void:
	var gun: Dictionary = Guns.GUNS[weapon]
	heat = move_toward(heat, 0, dt * Guns.COOLING)
	expose = maxf(0, expose - dt)
	var active: bool = condition == "ready" and not avatar.treating
	var stance: String = intent.get("stance", "stand") if active and expose <= 0 else "stand"
	crouched = stance == "crouch"
	avatar.crawling = stance == "prone"
	var speed := 1.05 if avatar.crawling else (2.1 if crouched else 4.55)
	nav.steer(intent.get("move_target", position), speed * gun.get("speed", 1.0) if active else 0.0)
	var toward := target - position if firing else velocity
	if toward.length_squared() > 0.01:
		avatar.rotation.y = atan2(-toward.x, -toward.z)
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
