extends RefCounted

## Offline paths are x,z in metres. Capture 0 is the common endpoint of all
## inter-zone routes. Each entry names its own flag, including interior ones.
## Rebuild after editing geometry with tests/campaign_zone_check.gd -- --bake.
const FILE := "res://maps/routes/%s.json"


static func build(level, data: Dictionary) -> Dictionary:
	var path := FILE % data.id
	if not FileAccess.file_exists(path):
		return {}
	var source = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not source is Dictionary or source.size()!=data.zones.size():
		push_error("Invalid campaign routes: "+path)
		return {}
	return decode(level,data,source)


static func decode(level, data: Dictionary, source: Dictionary) -> Dictionary:
	var zones := {}
	for zone in data.zones:
		if not source.has(zone.id):
			push_error("Missing routes for "+zone.id)
			return {}
		var record: Dictionary = source[zone.id]
		var points: Array[Vector3] = []
		var transfers: Array[PackedVector3Array] = []
		for leg in record.captures:
			var route := _path(level,leg)
			points.append(route[-1])
			transfers.append(route)
		var entries: Array[Dictionary] = []
		for entry in record.entries:
			var route := _path(level,entry.path)
			var inward := Vector2(zone.pos[0]-route[0].x,zone.pos[1]-route[0].z)
			entries.append({"pos":route[0],"direction":inward.normalized(),
					"capture_index":int(entry.to),"path":route})
		zones[zone.id] = {"capture_points":points,"capture_paths":transfers,
				"entries":entries,"neighbors":{},"routes":{}}
	# Store each link once. Movement speed is measured in the horizontal
	# plane, so length follows the walked polyline rather than the terrain Y.
	for a in zones:
		for b in source[a].links:
			if not zones.has(b) or a==b or zones[a].neighbors.has(b):
				push_error("Invalid campaign link %s to %s" % [a,b])
				return {}
			var route := _path(level,source[a].links[b])
			var length := 0.0
			for i in range(1,route.size()):
				var step := route[i]-route[i-1]
				length += Vector2(step.x,step.z).length()
			zones[a].neighbors[b] = length
			zones[b].neighbors[a] = length
			zones[a].routes[b] = route.duplicate()
			route.reverse()
			zones[b].routes[a] = route
	return zones


static func _path(level, pairs: Array) -> PackedVector3Array:
	var route := PackedVector3Array()
	for pair in pairs:
		var p := Vector2(pair[0],pair[1])
		route.append(Vector3(p.x,level.ground.height_at(p),p.y))
	return route
