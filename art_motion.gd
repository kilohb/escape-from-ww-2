extends Node3D

signal footfall(landing: bool)

const Gear := preload("res://field_gear.gd")
# B proportions redistribute the helmet's lost height to the articulated legs.
const HEAD_SCALE := 0.88
const WIDTH := 0.93
const RISE := (1.0 - HEAD_SCALE) * 0.615
const STANDING_BORE := 1.32 + RISE
const PRONE_BORE := 0.41
const LEG_LENGTH := 0.708 + RISE
const DIVE_TIME := 0.35
const RECOVERY := 0.25

var condition := "ready"
var item := ""
var treating := false
var crawling := false
var dive_left := 0.0
var dive_cd := 0.0
var _dive_dir := Vector3.ZERO
var swing := 0.0
var toss := 0.0
var vault_phase := 0.0
var vault_grip := Vector3.ZERO
var climbing := false
var _vault_arms: Array[Node3D]

# The Blender pivots keep both hands on the selected weapon. Feet follow
# travel direction independently so the upper body can stay aimed.
var _body: Node3D
var _head: Node3D
var _arms: Node3D
var _legs: Array[Node3D]
var _rifle: Node3D
var _smg: Node3D
var _gun: Node3D
var _tip: Node3D
var _detail: Node3D
var _role := ""
var _phase := 0.0
var _time := 0.0
var _yaw := 0.0
var _stance := 0.0
var _lower := 0.0
var _held: Node3D
var _equipped := ""
var _fallen := 0.0
var _aid := 0.0
var _gear := ""
var _uniform: Array = Gear.UNIFORMS.player


func _ready() -> void:
	var soldier := preload("res://assets/soldier.glb").instantiate()
	add_child(soldier)
	_body = soldier.get_node("Blouse")
	# Every mesh shares this painted material with linear vertex colours.
	var paint := (_body as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = false
	_head = soldier.get_node("Helmet")
	_arms = soldier.get_node("Arms")
	_legs = [soldier.get_node("ThighL"), soldier.get_node("ThighR")]
	_rifle = _arms.get_node("Rifle")
	_smg = _arms.get_node("Smg")
	_head.scale = Vector3.ONE * HEAD_SCALE
	_body.scale.x = WIDTH
	_arms.scale.x = WIDTH
	# Preserve the two weapons' dimensions and original 13 cm shoulder offset.
	for gun in [_rifle, _smg]:
		gun.scale.x /= WIDTH
		gun.position.x /= WIDTH
		gun.visible = false
	set_weapon("rifle")
	var length_ratio := LEG_LENGTH / 0.708
	for thigh in _legs:
		# Equal scale in the knee's bending plane keeps both links the same length.
		thigh.scale = Vector3(WIDTH, length_ratio, length_ratio)
		var boot := thigh.get_child(0).get_child(0) as Node3D
		boot.scale = Vector3(1, 1.0 / length_ratio, 1.0 / length_ratio)
	update_pose(0.0, Vector3.ZERO, false, false, 0.0)


func set_weapon(role: String) -> void:
	if _role == role:
		return
	_role = role
	if _gun:
		_gun.visible = false
	if _detail:
		_detail.free()
	# The muzzle node scales with the barrel, leaving the body hitbox alone.
	_smg.scale.z = 1.55 if role == "lmg" else 1.0
	_smg.scale.y = 1.24 if role == "lmg" else 1.0
	_rifle.scale.z = 0.88 if role == "semi" else 1.0
	_gun = _smg if role in ["smg", "lmg"] else _rifle
	_detail = Gear.weapon_detail(_gun, role)
	if role == "pistol":
		_gun = _detail
	_tip = _gun.get_node(String(_gun.name) + "Muzzle")
	_gun.visible = item.is_empty() and condition == "ready" and not treating


func set_gear(team: String, helmet: int, vest: int) -> void:
	if not _body:
		ready.connect(set_gear.bind(team, helmet, vest), CONNECT_ONE_SHOT)
		return
	var key := team + str(helmet) + str(vest)
	if _gear == key:
		return
	_gear = key
	_uniform = Gear.UNIFORMS[team]
	Gear.paint(_body.get_parent(), team, helmet)
	Gear.armor(_body, _head, team, helmet, vest)


func head_center() -> Vector3:
	return _head.to_global(Vector3(-0.035, 0.285, -0.065))


func body_center() -> Vector3:
	return _body.to_global(Vector3(0, 0.32, 0))


func lower_body_end() -> Vector3:
	if vault_phase > 0.0:
		return (_legs[0].get_child(0).get_child(0).global_position + _legs[1].get_child(0).get_child(0).global_position) * 0.5
	# Stable between the ankles, independent of alternating foot lifts.
	return to_global(Vector3(0, 0.05, 0).lerp(Vector3(0, 0.30, 0.90), _fallen))


func muzzle_position() -> Vector3:
	return _tip.global_position


func bore_height(crouched: bool) -> float:
	return lerpf(0.78 if crouched else STANDING_BORE, PRONE_BORE, _fallen)


func is_crouched() -> bool:
	return _stance >= 0.99

func low_profile() -> bool:
	return crawling and condition == "ready" and (_fallen >= 0.95 or dive_left > 0)

func can_dive(body: CharacterBody3D) -> bool:
	return condition == "ready" and not crawling and not climbing and vault_phase <= 0 and body.position.y <= 0.25 and dive_cd <= 0.00001

func dive(direction: Vector3) -> void:
	direction.y = 0
	_dive_dir = direction.normalized() if not direction.is_zero_approx() else -basis.z
	rotation.y = atan2(-_dive_dir.x, -_dive_dir.z)
	crawling = true
	dive_left = DIVE_TIME + RECOVERY
	dive_cd = 1.8

func move_dive(body: CharacterBody3D, dt: float) -> bool:
	dive_cd = maxf(0, dive_cd - dt)
	if dive_left <= 0:
		return false
	var step := clampf(dive_left - RECOVERY, 0, dt)
	dive_left = maxf(0, dive_left - dt)
	if step > 0 and dive_left <= RECOVERY:
		footfall.emit(true)
	if dive_left < 0.00001:
		dive_left = 0
	# Only the model arcs. Keep the sliding body on the ground against low walls.
	body.velocity = _dive_dir * (2.2 / DIVE_TIME * step / dt)
	var floor_y := body.position.y
	body.move_and_slide()
	body.position.y = floor_y
	var arc := sin(PI * maxf(0, dive_left - RECOVERY) / DIVE_TIME)
	position.y = 0.22 * arc
	rotation.x = -0.18 * arc
	return true

func stop_dive() -> void:
	dive_left = 0
	position.y = 0
	rotation.x = 0


func update_pose(delta: float, local_velocity: Vector3, crouched: bool,
		automatic: bool, kick: float, reloading: bool = false, crouch_amount := -1.0) -> void:
	var prone := condition in ["down", "dead", "stun"]
	var held_item := "medkit" if treating else item
	if held_item != _equipped:
		if _held:
			_held.queue_free()
		_equipped = held_item
		_held = Gear.hand_item(_arms, held_item) if held_item != "" else null
	var vaulting := vault_phase > 0.0 and not prone
	_arms.visible = not vaulting
	for arm in _vault_arms:
		arm.visible = vaulting
	if _held:
		_held.visible = not prone and not vaulting and toss <= 0.0
	_gun.visible = not prone and not vaulting and held_item.is_empty()
	_time += delta
	_fallen = move_toward(_fallen, float(prone or crawling), delta * (6.5 if prone or vaulting or dive_left > 0 else 4.0))
	_aid = move_toward(_aid, float(treating), delta * 6.0)
	_stance = crouch_amount if crouch_amount >= 0.0 else move_toward(_stance, float(crouched or treating), delta * 9.0)
	_lower = move_toward(_lower, float(reloading), delta * 6.0)
	var speed := 0.0 if vaulting or dive_left > 0 else Vector2(local_velocity.x, local_velocity.z).length()
	var run := smoothstep(3.0, 4.5, speed)
	var stride := minf(speed / 3.6, 1.0)
	var backwards := local_velocity.z > 0.0
	var last_phase := _phase
	_phase += delta * speed * 3.8 * (-1.0 if backwards else 1.0)
	if not crawling and not prone and cos(last_phase) * cos(_phase) < 0:
		footfall.emit(false)
	var facing := -local_velocity if backwards else local_velocity
	var target_yaw := atan2(-facing.x, -facing.z) if speed > 0.1 else 0.0
	_yaw = rotate_toward(_yaw, target_yaw, delta * 13.0)

	var step_up := -0.063 * stride * absf(sin(_phase)) * (1.0 - 0.65 * _stance)
	var breath := 0.009 * sin(2.9 * _time)
	var hips := lerpf(0.745 + RISE, 0.26, _stance) + step_up
	_body.position = Vector3(0.0, hips + breath, 0.17 * _stance)
	_body.rotation = Vector3(-0.44 * _stance - 0.14 * run + 0.09 * kick, 0.05 * stride * cos(_phase), 0)
	_body.scale.y = 1.0 - 0.21 * _stance
	_head.position = Vector3(-0.045 * _stance, lerpf(1.38 + RISE, 0.61, _stance) + step_up + breath,
			0.047 * kick - 0.045 * _stance - 0.08 * run)
	_head.rotation = Vector3(-0.07 * _stance + 0.08 * kick, 0.07 * stride * cos(_phase), 0)
	_head.scale.y = HEAD_SCALE * (1.0 - 0.21 * _stance)
	var recoil := kick * kick * (0.68 if automatic else 1.0)
	_arms.position = Vector3(0, lerpf(STANDING_BORE, 0.78, _stance), 0.24 * recoil - 0.085 * _stance)
	_arms.rotation = Vector3(0.27 * recoil - 0.38 * _lower, 0, -0.44 * _lower)

	# Wind up, then sweep the stock quickly through the front of the pose.
	if swing > 0.0:
		var lunge := sin(PI * swing)
		var sweep := sin(TAU * swing)
		_body.rotation.y += 0.43 * sweep
		_body.rotation.x -= 0.23 * lunge
		_head.position.z -= 0.135 * lunge
		_arms.rotation.y += 1.1 * sweep
		_arms.rotation.z += 0.38 * lunge
		_arms.position.z -= 0.28 * lunge
	elif toss > 0.0:
		var arc := sin(PI * toss)
		_body.rotation.y -= 0.34 * sin(TAU * toss)
		_arms.rotation.x += arc * (2.8 * toss - 0.57)
		_arms.rotation.y -= 0.86 * arc
		_arms.position.y += 0.18 * arc
	elif _aid > 0.0:
		var press := _aid * (0.5 + 0.5 * sin(_time * 12.0))
		_body.rotation.x -= 0.22 * _aid
		_head.rotation.x -= 0.32 * _aid
		_head.position.z -= 0.085 * _aid
		_arms.rotation.x -= 0.54 * _aid + 0.22 * press
		_arms.position.y -= 0.05 * press

	if vaulting:
		if _vault_arms.is_empty():
			_vault_arms = [Gear.vault_arm(self, -1, _uniform), Gear.vault_arm(self, 1, _uniform)]
		if climbing:
			_ladder_pose()
			return

	# Two equal links per leg. Lift the foot during recovery, and keep
	# the toe level when it plants, including during the crouch blend.
	for j in 2:
		var side := 2.0 * j - 1.0
		var step := side * (0.046 + 0.257 * stride * sin(_phase))
		var lift := maxf(side * cos(_phase), 0.0) * stride * (0.161 - 0.08 * _stance)
		var hip := Vector3(side * 0.151 * WIDTH, hips, 0.18 * _stance).rotated(Vector3.UP, _yaw)
		_plant_leg(_legs[j], hip, _yaw, step, hips - 0.0525 - lift)
	if _fallen > 0.0:
		_prone_pose(speed)
	if vaulting:
		_vault_pose()


func _plant_leg(thigh: Node3D, hip: Vector3, yaw: float, step: float, reach: float) -> void:
	var shin := thigh.get_child(0) as Node3D
	var boot := shin.get_child(0) as Node3D
	var bend := acos(clampf(Vector2(step, reach).length() / LEG_LENGTH, 0.0, 1.0))
	var pitch := atan2(step, reach) + bend
	thigh.position = hip
	thigh.rotation = Vector3(pitch, yaw, 0.0)
	shin.rotation = Vector3(-2.0 * bend, 0, 0)
	boot.rotation.x = 2.0 * bend - pitch


func _ladder_pose() -> void:
	var rail := to_local(vault_grip)
	var rungs := -rail.y / 0.30
	var sway := sin(PI * rungs)
	var weight := smoothstep(0, 0.08, vault_phase) * (1.0 - smoothstep(0.86, 1.0, vault_phase))
	_body.position = _body.position.lerp(Vector3(0.04 * sway, 0.64, 0.065), weight)
	_body.rotation = _body.rotation.lerp(Vector3(-0.15, 0.14 * sway, 0.06 * sway), weight)
	_head.position = _head.position.lerp(_body.transform * Vector3(0, 0.625, 0.06), weight)
	_head.rotation.x = 0.19 * weight
	# Opposite hand and boot stay on their rungs while the other pair advances.
	# Use height so reversing direction also reverses the grip sequence.
	for j in 2:
		var side := float(2 * j - 1)
		var phase := fposmod(rungs + 0.55 + j, 2.0)
		var rung := (0.55 - phase + 2.0 * smoothstep(1, 2, phase)) * 0.30
		var lift := sin(PI * maxf(0, phase - 1))
		var hip := _body.transform * Vector3(0.15 * side, 0, 0)
		var heel := lerpf(0.0525, rung + 0.085, weight)
		var step := lerpf(0.046 * side, hip.z - minf(rail.z, -0.4) - 0.19 - 0.16 * lift, weight)
		_plant_leg(_legs[j], hip, 0, step, hip.y - heel)
		var shoulder := _body.transform * Vector3(-0.30 * side, 0.51, 0)
		var pole := smoothstep(3.90, 4.20, rung + 1.5 - rail.y)
		var grip := Vector3(-side * lerpf(0.28, 0.47, pole), minf(rung + 1.5, rail.y + 4.65), rail.z + 0.12 * lift)
		var hand := shoulder + Vector3(0, -0.24, -0.41)
		_place_arm(_vault_arms[1 - j], -side, shoulder, hand.lerp(grip, weight))


func _vault_pose() -> void:
	var t := vault_phase
	var brace := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.71, 1.0, t))
	var tuck := smoothstep(0.20, 0.49, t) * (1.0 - smoothstep(0.66, 0.89, t))
	var land := smoothstep(0.75, 0.88, t) * (1.0 - smoothstep(0.88, 1.0, t))
	# Keep knees within the narrow gap when mantling the high ledge.
	var turn := 0.0 if vault_grip.y > 1.4 else tuck
	# Shoulder leads, hips swing right over the hands, knees absorb the landing.
	_body.position = _body.position.lerp(Vector3(0.50 * turn, 0.73 - 0.37 * tuck, 0), brace)
	_body.position.y -= 0.14 * land
	_body.rotation = _body.rotation.lerp(Vector3(-0.46 - 0.77 * tuck, 0.28 * turn, 0.84 * turn), brace)
	_body.scale.y = lerpf(_body.scale.y, 1.0, brace)
	_head.position = _head.position.lerp(_body.transform * Vector3(0, 0.625, 0), brace)
	_head.rotation = _head.rotation.lerp(Vector3(-0.29, 0.0, 0.72 * turn), brace)
	_head.scale.y = lerpf(_head.scale.y, HEAD_SCALE, brace)
	for j in 2:
		var side := float(2 * j - 1)
		var thigh := _legs[j]
		var shin := thigh.get_child(0) as Node3D
		var boot := shin.get_child(0) as Node3D
		var fold := smoothstep(0.18 + 0.055 * side, 0.48, t) * (1.0 - smoothstep(0.62, 0.88 + 0.035 * side, t))
		var bend := 0.40 + 0.69 * fold + 0.33 * land
		var pitch := bend + fold * (0.20 - 0.44 * side) - smoothstep(0.1, 0.31, t) * (1.0 - smoothstep(0.40, 0.56, t)) * 0.67
		var hip := _body.transform * Vector3(0.15 * side, 0, 0)
		var swing_out := Basis(Vector3.BACK, 1.22 * turn)
		thigh.position = thigh.position.lerp(hip, brace)
		thigh.quaternion = thigh.quaternion.slerp((swing_out * Basis(Vector3.RIGHT, pitch)).get_rotation_quaternion(), brace)
		shin.rotation.x = lerpf(shin.rotation.x, -2.0 * bend, brace)
		boot.rotation.x = lerpf(boot.rotation.x, 2.0 * bend - pitch - 0.42 * tuck, brace)
		# The gloves stop moving in world space during the supporting phase.
		var shoulder := _body.transform * Vector3(0.30 * side, 0.51, 0)
		var grip := to_local(vault_grip) + Vector3(0.37 * side, 0.055, 0)
		var reach := smoothstep(0.0, 0.20, t) * (1.0 - smoothstep(0.57 - 0.09 * j, 0.76, t))
		var hand := shoulder + Vector3(0.06 * side, -0.24, -0.41)
		_place_arm(_vault_arms[j], side, shoulder, hand.lerp(grip, reach))


func _place_arm(arm: Node3D, side: float, shoulder: Vector3, hand: Vector3) -> void:
	var axis := shoulder.direction_to(hand)
	var bend := Vector3(side, -0.35, 0.8).slide(axis).normalized()
	var elbow := shoulder.lerp(hand, 0.5) + bend * sqrt(maxf(0.0, 0.39 * 0.39 - 0.25 * shoulder.distance_squared_to(hand)))
	for i in 2:
		var a := shoulder if i == 0 else elbow
		var b := elbow if i == 0 else hand
		var link := arm.get_child(i) as Node3D
		link.position = a.lerp(b, 0.5)
		link.basis = Basis(Quaternion(Vector3.UP, b.direction_to(a))).scaled_local(Vector3(1, a.distance_to(b) + 0.09, 1))
	arm.get_child(2).position = hand


func _prone_pose(speed: float) -> void:
	var combat := condition == "ready"
	var draw_knee := minf(speed, 1.0) * sin(_phase * 1.6) if combat or condition == "down" else 0.0
	var lift := absf(draw_knee) * 0.05
	var bob := sin(4.0 * _time) * 0.016 if condition != "dead" else -0.06
	var tilt := -0.17 if condition == "dead" else 0.0
	_body.position = _body.position.lerp(Vector3(0, 0.3 + lift, 0.24), _fallen)
	_body.rotation = _body.rotation.lerp(Vector3(-1.55, 0.11 * draw_knee, tilt), _fallen)
	if combat:
		# Chin up and stock in the shoulder. Keep the armed crawl distinct from injury.
		_head.position = _head.position.lerp(Vector3(-0.06, 0.365 + bob + lift, -0.32), _fallen)
		_head.rotation = _head.rotation.lerp(Vector3(-0.59 - bob, 0.05 * draw_knee, -0.13), _fallen)
		_arms.position += Vector3(0, PRONE_BORE - lerpf(STANDING_BORE, 0.78, _stance) + 0.5 * lift, -0.33 - 0.06 * draw_knee) * _fallen
		_arms.rotation.z += 0.08 * draw_knee * _fallen
	else:
		_head.position = _head.position.lerp(Vector3(0, 0.33 + bob + lift, -0.46), _fallen)
		_head.rotation = _head.rotation.lerp(Vector3(-1.18 - bob, 0.14, 0.42 + tilt), _fallen)
		_arms.position = _arms.position.lerp(Vector3(0, 0.329 + lift, -0.21 - 0.08 * draw_knee), _fallen)
		_arms.rotation = _arms.rotation.lerp(Vector3(-0.19, -0.52 + 0.32 * draw_knee, -0.05), _fallen)
	for j in 2:
		var side := 2.0 * j - 1.0
		var thigh := _legs[j]
		var shin := thigh.get_child(0) as Node3D
		var boot := shin.get_child(0) as Node3D
		var knee := maxf(draw_knee * side, 0.0)
		var splay := side * (0.27 + 0.75 * knee)
		thigh.position = thigh.position.lerp(Vector3(side * 0.151 * WIDTH, 0.28, 0.22), _fallen)
		thigh.rotation = thigh.rotation.lerp(Vector3(-1.27, splay, 0), _fallen)
		shin.rotation.x = lerpf(shin.rotation.x, -0.49 - 0.54 * knee, _fallen)
		shin.rotation.y = -_fallen * splay
		boot.rotation.x = lerpf(boot.rotation.x, 0.87, _fallen)
