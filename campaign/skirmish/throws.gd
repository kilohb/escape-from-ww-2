extends "res://field_throw.gd"

# The campaign's collision layer 1 covers the whole column, including air.
# Follow the same ground and physical cover as the bullet trace instead.
var terrain


func _path(origin: Vector3, desired: Vector3, kind: String) -> PackedVector3Array:
	var d := desired-origin
	d.y = 0
	var end: Vector3 = terrain.floor_at(origin+d.limit_length(REACH[kind]))+Vector3.UP*0.11
	var arc := PackedVector3Array([origin])
	var lift := 0.68 + 0.11*origin.distance_to(end)
	for i in range(1,STEPS+1):
		var t := float(i)/STEPS
		var p := origin.lerp(end,t)+Vector3.UP*4*lift*t*(1-t)
		var hit: Vector3 = terrain.clip(arc[-1],p)
		if not hit.is_equal_approx(p):
			hit += hit.direction_to(arc[-1])*0.12
			arc.append(hit)
			var below: Vector3 = terrain.floor_at(hit)+Vector3.UP*0.11
			end = terrain.clip(hit,below)
			arc.append(end)
			break
		arc.append(p)
	if kind=="grenade":
		arc.append(end)
	return arc


func _fire_reaches(from: Vector3, point: Vector3, radius: float) -> bool:
	var floor_point: Vector3 = terrain.floor_at(point)
	return from.distance_to(floor_point)<=radius and terrain.clear(from+Vector3.UP*0.27,floor_point+Vector3.UP*0.27)
