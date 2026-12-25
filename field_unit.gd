extends CharacterBody3D

# Hit shapes follow the rendered pose. Shape index 0 is the head, 1 is the torso.
const NPC := 16
const PLAYER := 32
const PRONE := 64
# Gameplay volumes are independent of cap brims, armour, packs and weapons.
const HEAD_RADIUS := 0.3036
const PRONE_HEAD_RADIUS := 0.22
const BODY_RADIUS := 0.3162
signal died
var avatar
var team: String
var condition := "ready"
var no_hp := false
var vest_hits_left := 0
var rng: RandomNumberGenerator
var hp := 100.0
var vest := 0
var helmet := 0
var time_left := 0.0
var grace := 0.0
var alert := false
var fire_delay := 0.0
var muzzle_kick := 0.0
var suppression := 0.0
var player_credit := false
var protection := 0.0
var can_down := false
var _head := CollisionShape3D.new()
var _body := CollisionShape3D.new()

func setup(side: String, tier: int, model = null, trial := false, random := RandomNumberGenerator.new()) -> void:
	team = side
	helmet = tier
	vest = tier
	no_hp = trial
	rng = random
	if no_hp:
		hp = 0
		vest_hits_left = 3 if tier == 2 else 0
	else:
		protection = tier * 100.0
		can_down = tier > 0
	avatar = model
	if not avatar:
		avatar = preload("res://art_motion.gd").new()
		add_child(avatar)
	avatar.set_gear(team, helmet, vest)
	collision_layer = PLAYER if team == "player" else NPC
	collision_mask = 1 | 4
	motion_mode = MOTION_MODE_FLOATING
	var skull := SphereShape3D.new()
	skull.radius = HEAD_RADIUS
	_head.shape = skull
	add_child(_head)
	var torso := CapsuleShape3D.new()
	torso.radius = BODY_RADIUS
	torso.height = 1.30
	_body.shape = torso
	add_child(_body)

func sync_pose() -> void:
	_head.position = to_local(avatar.head_center())
	# Only the fully lowered combat pose tucks the chin behind the stock.
	var radius := PRONE_HEAD_RADIUS if avatar.low_profile() else HEAD_RADIUS
	if not is_equal_approx(_head.shape.radius, radius):
		_head.shape.radius = radius
	# Follow the rendered fall / recovery instead of snapping horizontal on hit.
	var heel := to_local(avatar.lower_body_end())
	var axis := _head.position - heel
	var capsule := _body.shape as CapsuleShape3D
	var height := maxf(axis.length() - _head.shape.radius + 0.05, 2.0 * capsule.radius)
	if not is_equal_approx(height, capsule.height):
		capsule.height = height
	var up := axis.normalized()
	_body.position = heel + up * (height * 0.5)
	_body.quaternion = Quaternion(Vector3.UP, up)

func torso_aim_from(start: Vector3) -> Vector3:
	if not avatar.low_profile():
		return avatar.body_center()
	# In a head-on crawl the helmet can cover the whole chest centre.
	# Pick the exposed side of the capsule. The actual ray still decides.
	var aim := _body.global_position - Vector3.UP * 0.18
	var side := Vector3.UP.cross(global_position - start).normalized()
	var offset := (aim - _head.global_position).dot(side)
	return aim + side * (1.0 if offset >= 0.0 else -1.0) * clampf(0.35 - absf(offset), 0.0, 0.24)

func aim_depth(contact: Dictionary, ray: Vector3) -> Vector3:
	# Project onto the local sphere inside the actual hit volume. This also
	# works for the rounded end of a capsule when a soldier is lying down.
	var radius: float = _head.shape.radius if contact.shape == 0 else _body.shape.radius
	return contact.position - ray * contact.normal.dot(ray) * radius

func tick(dt: float) -> void:
	suppression = maxf(0, suppression - dt * 0.24)
	grace = maxf(0, grace - dt)
	fire_delay = preload("res://weapon_data.gd").cooldown_step(fire_delay, dt)
	muzzle_kick = maxf(0, muzzle_kick - dt * 6)
	if condition == "down" or condition == "stun":
		time_left = maxf(0, time_left - dt)
		if time_left == 0:
			if condition == "down":
				_die()
			else:
				_state("ready")

func _state(next: String, duration := 0.0) -> void:
	condition = next
	avatar.condition = next
	time_left = duration
	if next == "dead":
		collision_layer = 0
	elif team != "player":
		collision_layer = NPC if next == "ready" else PRONE
	if next != "ready":
		avatar.treating = false
		velocity = Vector3.ZERO

func stun(duration: float) -> void:
	if condition in ["ready", "stun"]:
		_state("stun", maxf(duration, time_left))

func down(credit: bool) -> void:
	player_credit = credit
	can_down = false
	hp = 0
	grace = 0.50
	_state("down", 30.0)

func _die() -> void:
	if condition == "dead":
		return
	hp = 0
	_state("dead")
	died.emit()

func revive() -> bool:
	if condition != "down":
		return false
	if not no_hp:
		hp = 60
	grace = 0
	player_credit = false
	alert = team == "enemy"
	fire_delay = 0
	_state("ready")
	return true

# Damage belongs to a hit, kill credit belongs to the single transition to dead.
func hit(amount: float, head: bool, credit: bool, silent_kill := false, armor_power := 1.0, heavy := false) -> String:
	if condition == "dead" or grace > 0:
		return ""
	player_credit = credit
	if condition == "down" or silent_kill:
		_die()
		return "擊殺"
	if head and helmet > 0:
		helmet -= 1
		avatar.set_gear(team, helmet, vest)
		if helmet == 1:
			stun(2.0)
			return "頭盔受損　暈眩"
		down(credit)
		return "爆頭　重傷"
	if no_hp:
		if head or vest == 0:
			if not head and not heavy and rng.randf() < 0.30:
				down(credit)
				return "重傷"
			_die()
			return "爆頭擊殺" if head else "擊殺"
		if armor_power < 1.0 and rng.randf() >= armor_power:
			return "護甲抵擋"
		# The last layer trades a lethal hit for a down. Excess power penetrates.
		var layers := ceili(armor_power)
		if layers <= vest_hits_left:
			vest_hits_left -= layers
			if vest_hits_left == 0:
				vest = 1
				avatar.set_gear(team, helmet, vest)
			return "護甲抵擋"
		var pierced := layers > vest_hits_left + 1
		vest_hits_left = 0
		vest = 0
		avatar.set_gear(team, helmet, vest)
		if pierced:
			_die()
			return "擊殺"
		down(credit)
		return "重傷"
	if not head and protection > 0:
		var stopped := minf(protection, amount)
		protection -= stopped
		amount -= stopped
		vest = ceili(protection / 100.0)
		avatar.set_gear(team, helmet, vest)
		if amount <= 0:
			return "護甲抵擋" if vest else "護甲破裂"
	hp -= amount
	if hp > 0:
		return "命中"
	if not head and can_down:
		down(credit)
		return "重傷"
	_die()
	return "爆頭擊殺" if head else "擊殺"
