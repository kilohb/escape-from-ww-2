extends Node3D

## A traverse pivot, in the local frame of its owning static site. The record
## exposes map coordinates even when the scene has not entered the tree yet.
var record: Dictionary
var _tip: Vector3


static func create(parent: Node3D, list: Array[Dictionary], kind: String, site: String,
		pos: Vector3, facing: Vector2, arc: float, seat: Vector3, muzzle: Vector3,
		origin := Vector3.ZERO) -> Node3D:
	var gun := new()
	var key := "%s_%s" % [site,kind]
	var index := 1
	for item in list:
		if item.site_id == site and item.kind == kind:
			index += 1
	gun.name = "%s_%d" % [key,index]
	gun.position = pos
	gun._tip = muzzle-pos
	gun.record = {"id":String(gun.name),"site_id":site,"kind":kind,"pos":origin+pos,
			"facing":facing.normalized(),"arc_deg":arc,"seat_pos":origin+seat,
			"muzzle_pos":origin+muzzle,"turret":gun,"heading":facing.normalized()}
	gun.set_notify_local_transform(true)
	parent.add_child(gun)
	list.append(gun.record)
	return gun


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and record:
		record.muzzle_pos = record.pos+basis*_tip
		record.heading = record.facing.rotated(-rotation.y)


func aim(direction: Vector2) -> void:
	if direction.is_zero_approx():
		return
	var limit := deg_to_rad(record.arc_deg)
	rotation.y = -clampf(record.facing.angle_to(direction),-limit,limit)
