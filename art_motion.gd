extends Node3D

# The Blender pivots keep both hands on the selected weapon. Feet follow
# travel direction independently so the upper body can stay aimed.
var _body: Node3D
var _head: Node3D
var _arms: Node3D
var _legs: Array[Node3D]
var _rifle: Node3D
var _smg: Node3D
var _rifle_tip: Node3D
var _smg_tip: Node3D
var _phase := 0.0
var _time := 0.0
var _yaw := 0.0
var _stance := 0.0
var _lower := 0.0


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
	_smg.hide()


func muzzle_position() -> Vector3:
	return _smg_tip.global_position if _smg.visible else _rifle_tip.global_position


func update_pose(delta: float, local_velocity: Vector3, crouched: bool,
		smg: bool, kick: float, reloading: bool = false) -> void:
	_rifle.visible = not smg
	_smg.visible = smg
	_time += delta
	_stance = move_toward(_stance, float(crouched), delta * 9.0)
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
	var hips := 0.745 + step_up - 0.512 * _stance
	_body.position = Vector3(0.0, hips + breath, 0.17 * _stance)
	_body.rotation.x = -0.44 * _stance + 0.09 * kick
	_body.rotation.y = 0.05 * stride * cos(_phase)
	_body.scale.y = 1.0 - 0.21 * _stance
	_head.position = Vector3(-0.045 * _stance, 1.38 - 0.8 * _stance + step_up + breath,
			0.047 * kick - 0.074 * _stance)
	_head.rotation.x = -0.07 * _stance + 0.08 * kick
	_head.rotation.y = 0.07 * stride * cos(_phase)
	_head.scale.y = 1.0 - 0.21 * _stance
	_arms.position = Vector3(0, 1.32 - 0.54 * _stance, 0.109 * kick)
	_arms.rotation.x = 0.087 * kick - 0.38 * _lower
	_arms.rotation.z = -0.44 * _lower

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
		var bend := acos(clampf(Vector2(step, reach).length() / 0.708, 0.0, 1.0))
		var pitch := atan2(step, reach) + bend
		thigh.position = Vector3(side * 0.151, hips, 0.18 * _stance).rotated(Vector3.UP, _yaw)
		thigh.rotation = Vector3(pitch, _yaw, 0.0)
		shin.rotation.x = -2.0 * bend
		boot.rotation.x = 2.0 * bend - pitch
