extends CharacterBody3D

# Hit shapes follow the rendered pose. Shape index 0 is the head, 1 is the torso.
const NPC := 16
const PLAYER := 32
const PRONE := 64
const RUN_SPEED := 5.4
const CROUCH_SPEED := 2.3
const CRAWL_SPEED := 1.15
# Gameplay volumes are independent of cap brims, armour, packs and weapons.
const HEAD_RADIUS := 0.3036
const PRONE_HEAD_RADIUS := 0.22
const BODY_RADIUS := 0.3162
const Inventory := preload("res://loadout/inventory.gd")
signal died
signal threatened(origin: Vector3)
var avatar
var team: String
var condition := "ready"
var inventory: Inventory
var normal_run := false
var vest_hits_left := 0:
	get: return inventory.layers if inventory else vest_hits_left
	set(value):
		if inventory:
			inventory.layers = value
		else:
			vest_hits_left = value
var rng: RandomNumberGenerator
# Combat sees zero protection on a broken vest. The item keeps its original tier.
var vest := 0:
	get: return (inventory.vest if inventory.layers else 0) if inventory else vest
	set(value):
		if inventory:
			inventory.set_vest(value)
		else:
			vest = value
var helmet := 0:
	get: return inventory.helmet if inventory else helmet
	set(value):
		if inventory:
			inventory.helmet = value
		else:
			helmet = value
# The Alpha 0.2 demo has no inventory and still uses its remaining protection as the model tier.
var helmet_layers: int:
	get: return inventory.helmet_layers if inventory else helmet
	set(value):
		if inventory:
			inventory.helmet_layers = value
		else:
			helmet = value
var time_left := 0.0
var grace := 0.0
var alert := false
var fire_delay := 0.0
var muzzle_kick := 0.0
var suppression := 0.0
var suppressed_from := Vector3.ZERO
var suppressed_age := INF
var player_credit := false
var _head := CollisionShape3D.new()
var _body := CollisionShape3D.new()

func setup(side: String, tier: int, model = null, random := RandomNumberGenerator.new()) -> void:
	team = side
	helmet = mini(tier, 2)
	vest = tier
	rng = random
	vest_hits_left = 3 if tier == 2 else 0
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

func equip_inventory(tier: int) -> void:
	var gear := Inventory.new()
	gear.rig = "rig_combat_t3"
	gear.helmet = helmet
	gear.set_vest(tier)
	inventory = gear
	avatar.set_gear(team, helmet, vest)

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

func suppress(origin: Vector3, amount: float) -> void:
	suppressed_from = origin
	suppressed_age = 0.0
	suppression = minf(1.0, suppression + amount)
	threatened.emit(origin)

func tick(dt: float) -> void:
	if inventory:
		inventory.tick(dt)
	suppressed_age += dt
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
		avatar.stop_dive()
		avatar.treating = false
		velocity = Vector3.ZERO

func stun(duration: float) -> void:
	if condition in ["ready", "stun"]:
		_state("stun", maxf(duration, time_left))

func down(credit: bool) -> void:
	player_credit = credit
	grace = 0.50
	_state("down", 30.0)
	threatened.emit(position)

func _die(silent := false) -> void:
	if condition == "dead":
		return
	_state("dead")
	if not silent:
		threatened.emit(position)
	died.emit()

func revive() -> bool:
	if condition != "down":
		return false
	grace = 0
	player_credit = false
	alert = team == "enemy"
	fire_delay = 0
	_state("ready")
	return true

func cover_factor(cover: float, permit_mobility := true) -> float:
	var moving_fast := Vector2(velocity.x, velocity.z).length() > 3.5
	var mobility := 1.0
	if moving_fast and permit_mobility and normal_run and inventory and not avatar.low_profile() and avatar.dive_left <= 0:
		mobility = Inventory.DB.RIGS[inventory.rig].hit_mult
	return maxf(0.30, cover * (0.72 if moving_fast else 1.0) * mobility)

func recon_factor() -> float:
	if not inventory or inventory.recon_time > 0 or Vector2(velocity.x, velocity.z).length() > 3.5:
		return 1.0
	return Inventory.DB.RIGS[inventory.rig].detect_mult

func collect_pellet(volley: Dictionary, head: bool) -> void:
	var targets: Dictionary = volley.get_or_add("targets", {})
	var result: Dictionary = targets.get_or_add(self, {"head": false, "body": 0})
	if head:
		result.head = true
	else:
		result.body += 1

# Original demo only. One shell can finish a casualty it just downed.
func pellet_contact(struck: Array) -> void:
	if self in struck:
		grace = 0.0
	elif grace <= 0:
		struck.append(self)

# Damage belongs to a hit, kill credit belongs to the single transition to dead.
func hit(head: bool, credit: bool, silent_kill := false, armor_power := 1.0, heavy := false,
		ai_shot := false, origin: Vector3 = position) -> String:
	if condition == "dead" or grace > 0:
		return ""
	if inventory:
		inventory.on_hit()
	if not silent_kill:
		threatened.emit(origin)
	player_credit = credit
	if condition == "down" or silent_kill:
		_die(silent_kill)
		return "擊殺"
	if head and helmet_layers > 0:
		helmet_layers -= 1
		if not inventory:
			avatar.set_gear(team, helmet, vest)
		if helmet_layers > 0:
			stun(1.8 if inventory else 2.0)
			return "頭盔受損　暈眩"
		down(credit)
		return "爆頭　重傷"
	if not head and inventory and vest:
		inventory.absorb(ceili(armor_power))
		avatar.set_gear(team, helmet, vest)
		return "護甲抵擋"
	if head or vest == 0:
		var wound_chance := 0.50 if team == "player" else (0.55 if ai_shot else 0.30)
		if not head and not heavy and rng.randf() < wound_chance:
			down(credit)
			return "重傷"
		_die()
		return "爆頭擊殺" if head else "擊殺"
	# Original demo and fixed drill targets. The last layer trades a lethal hit for a down. Excess power penetrates.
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
