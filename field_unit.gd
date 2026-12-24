extends CharacterBody3D

# Hit shapes follow the rendered pose. Shape index 0 is the head, 1 is the torso.
const NPC := 16
const PLAYER := 32
const PRONE := 64
signal died
var avatar
var team: String
var condition := "ready"
var hp := 100.0
var vest := 0
var helmet := 0
var time_left := 0.0
var grace := 0.0
var alert := false
var fire_delay := 0.0
var muzzle_kick := 0.0
var player_credit := false
var protection := 0.0
var can_down := false
var _head := CollisionShape3D.new()
var _body := CollisionShape3D.new()

func setup(side: String, tier: int, model = null) -> void:
	team = side
	helmet = tier
	vest = tier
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
	skull.radius = 0.345
	_head.shape = skull
	add_child(_head)
	var torso := CapsuleShape3D.new()
	torso.radius = 0.34
	torso.height = 1.30
	_body.shape = torso
	add_child(_body)

func sync_pose() -> void:
	var prone := condition != "ready"
	_head.position = to_local(avatar.head_center())
	_body.position = to_local(avatar.body_center())
	_body.rotation = Vector3(PI * 0.5, avatar.rotation.y, 0) if prone else Vector3.ZERO
	var capsule := _body.shape as CapsuleShape3D
	var height := 1.30 if prone else clampf(_head.position.y - 0.32, 0.7, 1.32)
	if not is_equal_approx(height, capsule.height):
		capsule.height = height
	if not prone:
		_body.position.y = height * 0.5 + 0.05

func tick(dt: float) -> void:
	grace = maxf(0, grace - dt)
	fire_delay = maxf(0, fire_delay - dt)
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
	hp = 60
	grace = 0
	player_credit = false
	alert = team == "enemy"
	fire_delay = 0
	_state("ready")
	return true

# Damage belongs to a hit, kill credit belongs to the single transition to dead.
func hit(amount: float, head: bool, credit: bool, silent_kill := false) -> String:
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
