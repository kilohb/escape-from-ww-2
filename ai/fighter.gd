extends "res://field_unit.gd"

const Guns := preload("res://weapon_data.gd")
const LOADOUT := [2, 3, 5, 4, 0, 2, 1, 3, 0, 5, 4]
enum Peek { COVER, RISE, FIRE, LOWER }

var id: int
var side: int
var slot: int
var is_lookout := false
var grenades: int
var live_grenades: Array[Vector3] = []
var flashes := 0
var flash_cd := 0.0
var grenade_cd := 0.0
var smokes := 0
var smoke_cd := 0.0
var toss_left := 0.0
var braced := false
var heard_from := Vector3.ZERO
var heard_age := INF
var casualty_age := INF
var aid_pos := Vector3.INF
var peek_in := 0.25
var peek_out := 0.22
var phase := Peek.COVER
var exposure := 1.0
var weapon: int
var ammo: int
var reserve: int:
	get: return inventory.reserve_count(weapon) if inventory else reserve
var nav := preload("res://ai/navigation.gd").new()
var intent := {}
var treatment := 0.0
var kits := 1
var heat := 0.0
var motion := 1.0
var reload_left := 0.0
var crouched := false
var shots := 0

static func lookout_slot(command_gun: int, size: int) -> int:
	if Guns.GUNS[command_gun].role != "sniper":
		for i in size - 1:
			if Guns.GUNS[LOADOUT[i % LOADOUT.size()]].role == "sniper":
				return i + 1
	return 0

func deploy(commander_gun: int, random: RandomNumberGenerator, model = null, friendly_side := 0) -> void:
	weapon = commander_gun if slot == 0 else LOADOUT[(slot - 1) % LOADOUT.size()]
	grenades = 2 if side == 0 else 1
	smokes = int(side == 0 and (slot < 3 or Guns.GUNS[weapon].role == "lmg"))
	flashes = int(side == 0 and slot < 3 and not model)
	peek_in = random.randf_range(0.23, 0.27)
	peek_out = random.randf_range(0.20, 0.24)
	ammo = Guns.GUNS[weapon].mag
	if Guns.DEMO:
		reserve = Guns.GUNS[weapon].reserve
	setup("player" if model else ("ally" if side == friendly_side else "enemy"), int(slot < 2), model, random)
	add_child(nav)
	avatar.rotation.y = -PI / 2 if side == 0 else PI / 2
	avatar.set_weapon(Guns.GUNS[weapon].role)
	_pose(0.2)

func _state(next: String, duration := 0.0) -> void:
	aid_pos = Vector3.INF
	if next == "ready":
		casualty_age = INF
	elif next in ["down", "dead"] and condition != "down":
		casualty_age = 0.0
	super._state(next, duration)

func _pose(dt: float) -> void:
	var amount := -1.0
	if phase == Peek.RISE or phase == Peek.LOWER:
		amount = 1.0 - smoothstep(0, 1, exposure)
	avatar.update_pose(dt, avatar.basis.inverse() * velocity, crouched,
		Guns.GUNS[weapon].automatic, muzzle_kick, reload_left > 0, amount)
	sync_pose()

func _peek(dt: float, request: bool, hide: bool) -> void:
	if condition != "ready" or not braced:
		phase = Peek.COVER
		exposure = 0.0 if avatar.is_crouched() else 1.0
	elif hide:
		exposure = move_toward(exposure, 0, dt / peek_out)
		phase = Peek.LOWER if exposure > 0 else Peek.COVER
	elif request or phase == Peek.LOWER or phase == Peek.RISE:
		exposure = move_toward(exposure, 1, dt / peek_in)
		phase = Peek.FIRE if exposure == 1 else Peek.RISE
	else:
		phase = Peek.COVER
		exposure = 1.0

func can_shoot() -> bool:
	if condition != "ready" or nav.climb or avatar.dive_left > 0 or avatar.treating or toss_left > 0 or reload_left > 0 or ammo <= 0 or fire_delay > 0:
		return false
	if phase in [Peek.RISE, Peek.LOWER] or (braced and crouched):
		return false
	braced = Guns.braced(self)
	return Guns.can_fire(weapon, avatar.low_profile(), braced)

func facing(point: Vector3) -> bool:
	point.y = position.y
	return -avatar.basis.z.dot(position.direction_to(point)) >= 0.98

func follow(dt: float, target: Vector3, firing: bool) -> void:
	var gun: Dictionary = Guns.GUNS[weapon]
	heat = move_toward(heat, 0, dt * Guns.COOLING)
	grenade_cd = maxf(0, grenade_cd - dt)
	flash_cd = maxf(0, flash_cd - dt)
	smoke_cd = maxf(0, smoke_cd - dt)
	toss_left = maxf(0, toss_left - dt)
	avatar.toss = toss_left / 0.32
	if avatar.dive_left > 0:
		nav.steer(position, 0.0)
	if avatar.move_dive(self, dt):
		phase = Peek.COVER
		crouched = false
		motion = 1.0
		_pose(dt)
		return
	var active: bool = condition == "ready" and not avatar.treating and toss_left <= 0
	var stance: String = intent.get("stance", "stand") if active else "stand"
	if avatar.treating:
		stance = "crouch"
	var request: bool = active and braced and intent.get("peek", false)
	var goal: Vector3 = intent.get("move_target", position)
	# Pack for 0.6 s, move low, then rise into the new firing position.
	if active and gun.role == "lmg" and position.y > 0 and goal.y == position.y and not intent.has("evacuate"):
		if braced and fire_delay <= peek_in and position.distance_to(goal) > nav.target_desired_distance:
			fire_delay = 2.9
		if fire_delay > 2.3:
			goal = position
		if fire_delay > peek_in:
			request = false
			stance = "crouch"
	var forced := braced and (suppression >= 0.65 or reload_left > 0 or (ammo == 0 and reserve > 0))
	_peek(dt, request, forced or (not request and stance == "crouch"))
	crouched = phase != Peek.FIRE and (forced or stance == "crouch" or request or phase != Peek.COVER)
	avatar.crawling = stance == "prone" and not crouched and phase == Peek.COVER
	var speed := CRAWL_SPEED if avatar.crawling else (CROUCH_SPEED if crouched else RUN_SPEED)
	if inventory:
		speed *= inventory.speed_mult()
	if condition == "down" and grace <= 0 and aid_pos.is_finite():
		var stalls := nav.stalls
		nav.steer(aid_pos, CRAWL_SPEED)
		if nav.stalls > stalls:
			aid_pos = position
	else:
		nav.steer(goal, speed * gun.get("speed", 1.0) if active else 0.0)
	if nav.climb:
		crouched = false
		motion = 1.0
		_pose(dt)
		return
	var toward: Vector3 = target - position if firing else intent.get("watch_target", position) - position
	if not firing and velocity.length_squared() > 0.01:
		toward = velocity
	toward.y = 0
	if toward.length_squared() > 0.01:
		avatar.rotation.y = rotate_toward(avatar.rotation.y, atan2(-toward.x, -toward.z), dt * 6.0)
	if active:
		if reload_left > 0:
			reload_left = maxf(0, reload_left - dt)
			if reload_left <= 0:
				if inventory:
					ammo = inventory.draw_ammo(weapon, gun.mag)
				else:
					ammo = mini(gun.mag, reserve)
					reserve -= ammo
		elif ammo == 0 and reserve > 0:
			reload_left = gun.reload
	_pose(dt)
	var settle := Guns.settle_time(weapon, avatar.low_profile(), braced)
	motion = 1.0 if velocity.length_squared() > 0.01 else maxf(0, motion - dt / settle)
