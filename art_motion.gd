extends Node3D

const Gear := preload("res://field_gear.gd")
# B proportions redistribute the helmet's lost height to the articulated legs.
const HEAD_SCALE := 0.88
const WIDTH := 0.93
const RISE := (1.0 - HEAD_SCALE) * 0.615
const STANDING_BORE := 1.32 + RISE
const LEG_LENGTH := 0.708 + RISE

var condition := "ready"
var item := ""
var treating := false
var swing := 0.0
var toss := 0.0

# The Blender pivots keep both hands on the selected weapon. Feet follow
# travel direction independently so the upper body can stay aimed.
var _body: Node3D
var _head: Node3D
var _arms: Node3D
var _legs: Array[Node3D]
var _rifle: Node3D
var _scope: Node3D
var _smg: Node3D
var _rifle_tip: Node3D
var _smg_tip: Node3D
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
	_rifle_tip = _rifle.get_node("RifleMuzzle")
	_smg_tip = _smg.get_node("SmgMuzzle")
	_head.scale = Vector3.ONE * HEAD_SCALE
	_body.scale.x = WIDTH
	_arms.scale.x = WIDTH
	# Preserve the two weapons' dimensions and original 13 cm shoulder offset.
	for gun in [_rifle, _smg]:
		gun.scale.x /= WIDTH
		gun.position.x /= WIDTH
	var length_ratio := LEG_LENGTH / 0.708
	for thigh in _legs:
		# Equal scale in the knee's bending plane keeps both links the same length.
		thigh.scale = Vector3(WIDTH, length_ratio, length_ratio)
		var boot := thigh.get_child(0).get_child(0) as Node3D
		boot.scale = Vector3(1, 1.0 / length_ratio, 1.0 / length_ratio)
	update_pose(0.0, Vector3.ZERO, false, false, 0.0)


func set_scope(enabled: bool) -> void:
	if enabled and not _scope:
		_scope = Gear.scope(_rifle)
	if _scope:
		_scope.visible = enabled


func set_gear(team: String, helmet: int, vest: int) -> void:
	if not _body:
		ready.connect(set_gear.bind(team, helmet, vest), CONNECT_ONE_SHOT)
		return
	var key := team + str(helmet) + str(vest)
	if _gear == key:
		return
	_gear = key
	Gear.paint(_body.get_parent(), team, helmet)
	Gear.armor(_body, _head, team, helmet, vest)


func head_center() -> Vector3:
	return _head.to_global(Vector3(-0.035, 0.285, -0.065))


func body_center() -> Vector3:
	return _body.to_global(Vector3(0, 0.32, 0))


func lower_body_end() -> Vector3:
	# Stable between the ankles, independent of alternating foot lifts.
	return to_global(Vector3(0, 0.05, 0).lerp(Vector3(0, 0.30, 0.90), _fallen))


func muzzle_position() -> Vector3:
	return _smg_tip.global_position if _smg.visible else _rifle_tip.global_position


func update_pose(delta: float, local_velocity: Vector3, crouched: bool,
		smg: bool, kick: float, reloading: bool = false) -> void:
	var prone := condition in ["down", "dead", "stun"]
	var held_item := "medkit" if treating else item
	if held_item != _equipped:
		if _held:
			_held.queue_free()
		_equipped = held_item
		_held = Gear.hand_item(_arms, held_item) if held_item != "" else null
	if _held:
		_held.visible = not prone and toss <= 0.0
	_rifle.visible = not prone and held_item.is_empty() and not smg
	_smg.visible = not prone and held_item.is_empty() and smg
	_time += delta
	_fallen = move_toward(_fallen, float(prone), delta * 6.5)
	_aid = move_toward(_aid, float(treating), delta * 6.0)
	_stance = move_toward(_stance, float(crouched or treating), delta * 9.0)
	_lower = move_toward(_lower, float(reloading), delta * 6.0)
	var speed := Vector2(local_velocity.x, local_velocity.z).length()
	var stride := minf(speed / 3.0, 1.0)
	var backwards := local_velocity.z > 0.0
	_phase += delta * minf(speed * 3.8, 17.0) * (-1.0 if backwards else 1.0)
	var facing := -local_velocity if backwards else local_velocity
	var target_yaw := atan2(-facing.x, -facing.z) if speed > 0.1 else 0.0
	_yaw = rotate_toward(_yaw, target_yaw, delta * 13.0)

	var step_up := -0.063 * stride * absf(sin(_phase)) * (1.0 - 0.65 * _stance)
	var breath := 0.009 * sin(2.9 * _time)
	var hips := lerpf(0.745 + RISE, 0.26, _stance) + step_up
	_body.position = Vector3(0.0, hips + breath, 0.17 * _stance)
	_body.rotation = Vector3(-0.44 * _stance + 0.09 * kick, 0.05 * stride * cos(_phase), 0)
	_body.scale.y = 1.0 - 0.21 * _stance
	_head.position = Vector3(-0.045 * _stance, lerpf(1.38 + RISE, 0.61, _stance) + step_up + breath,
			0.047 * kick - 0.045 * _stance)
	_head.rotation = Vector3(-0.07 * _stance + 0.08 * kick, 0.07 * stride * cos(_phase), 0)
	_head.scale.y = HEAD_SCALE * (1.0 - 0.21 * _stance)
	var recoil := kick * kick * (0.68 if smg else 1.0)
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

	# Two equal links per leg. Lift the foot during recovery, and keep
	# the toe level when it plants, including during the crouch blend.
	for j in 2:
		var side := 2.0 * j - 1.0
		var thigh := _legs[j]
		var shin := thigh.get_child(0) as Node3D
		var boot := shin.get_child(0) as Node3D
		var step := side * (0.046 + 0.257 * stride * sin(_phase))
		var lift := maxf(side * cos(_phase), 0.0) * stride * (0.161 - 0.08 * _stance)
		var reach := hips - 0.0525 - lift
		var bend := acos(clampf(Vector2(step, reach).length() / LEG_LENGTH, 0.0, 1.0))
		var pitch := atan2(step, reach) + bend
		thigh.position = Vector3(side * 0.151 * WIDTH, hips, 0.18 * _stance).rotated(Vector3.UP, _yaw)
		thigh.rotation = Vector3(pitch, _yaw, 0.0)
		shin.rotation = Vector3(-2.0 * bend, 0, 0)
		boot.rotation.x = 2.0 * bend - pitch
	if _fallen > 0.0:
		_prone_pose(speed)


func _prone_pose(speed: float) -> void:
	var crawling := minf(speed, 1.0) if condition == "down" else 0.0
	var draw_knee := crawling * sin(_phase * 1.6)
	var lift := absf(draw_knee) * 0.05
	var bob := sin(4.0 * _time) * 0.016 if condition != "dead" else -0.06
	var tilt := -0.17 if condition == "dead" else 0.0
	_body.position = _body.position.lerp(Vector3(0, 0.3 + lift, 0.24), _fallen)
	_body.rotation = _body.rotation.lerp(Vector3(-1.55, 0.11 * draw_knee, tilt), _fallen)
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
