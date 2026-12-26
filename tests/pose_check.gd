extends SceneTree

# Check both the animated mesh pivots and what a horizontal round actually hits.
var unit := preload("res://field_unit.gd").new()
var errors: Array[String] = []
var count := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		errors.append(label)


func hit_shape(at: Vector3) -> int:
	var side := Vector3.RIGHT * 1.5
	var query := PhysicsRayQueryParameters3D.create(at - side, at + side, unit.NPC | unit.PRONE)
	return unit.get_world_3d().direct_space_state.intersect_ray(query).get("shape", -1)


func run() -> void:
	root.add_child(unit)
	unit.setup("enemy", 2)
	var actor := unit.avatar as Node3D
	for gear in [2, 0, 1]:
		actor.set_gear("enemy", gear, gear)
		for crouch in [false, true]:
			for gun in preload("res://weapon_data.gd").GUNS:
				actor.set_weapon(gun.role)
				actor.update_pose(0.3, Vector3.ZERO, crouch, gun.automatic, 0.0)
				unit.sync_pose()
				await physics_frame
				var muzzle: Vector3 = actor.to_local(actor.muzzle_position())
				check(is_equal_approx(muzzle.x, 0.13), "gun offset")
				check(is_equal_approx(muzzle.y, 0.78 if crouch else 1.3938), "gun height")
				check(actor._gun.is_visible_in_tree() and actor._tip.get_parent() == actor._gun, "active muzzle follows " + gun.role)
				check(actor._rifle.has_node("Scope") == (gun.role == "sniper"), "scope follows sniper only")
				check(is_equal_approx(actor._head.scale.x, 0.88), "B head")
				check(is_equal_approx(actor._body.scale.x, 0.93), "B body")
				check(is_equal_approx(unit._head.shape.radius, 0.3036), "head radius")
				check(hit_shape(actor.head_center()) == 0, "head contact")
				check(hit_shape(actor.head_center() + Vector3.UP * 0.30) == 0, "just inside head")
				check(hit_shape(actor.head_center() + Vector3.UP * 0.31) == -1, "just beyond head")
				check(hit_shape(actor.muzzle_position()) == -1, "gun is not a hitbox")
				check(hit_shape(unit._body.global_position) == 1, "body contact")
				if crouch:
					check(hit_shape(Vector3(0, 1.13, actor.head_center().z)) == -1, "low cover")
				for thigh in actor._legs:
					var boot := thigh.get_child(0).get_child(0) as Node3D
					check(absf(boot.global_position.y - 0.0525) < 0.001, "planted foot")
		actor.set_weapon("rifle")
		check(actor._rifle.visible and not actor._smg.visible and actor._detail == null, "unscoped")
	for condition in ["ready", "stun", "ready", "down", "ready"]:
		unit._state(condition)
		for frame in 12:
			actor.update_pose(1.0 / 60.0, Vector3.ZERO, false, false, 0.0)
			unit.sync_pose()
			await physics_frame
			check(hit_shape(actor.head_center()) == 0, "head during " + condition)
			check(hit_shape(unit._body.global_position) == 1, "torso during " + condition)
		check(actor._rifle.visible == (condition == "ready"), "fallen rifle")
	print("POSE CHECK  ", count - errors.size(), "/", count, "  failures ", errors)
	quit(int(not errors.is_empty()))
