extends RefCounted

## All positions are metres [x, z] relative to the centre. North is negative z.
const IDS := ["poland_1939", "norway_1940", "stalingrad_1942"]
const CAMPAIGNS := {
	IDS[0]: {"size_m": Vector2(650, 500), "river_m": Vector2(28, 36), "zones": 5, "facilities": 3, "pois": 3, "rail_fuel": true},
	IDS[1]: {"size_m": Vector2(960, 800), "river_m": Vector2(22, 28), "zones": 7, "facilities": 4, "pois": 4},
	IDS[2]: {"size_m": Vector2(1000, 800), "river_m": Vector2(55, 70), "zones": 9, "facilities": 5, "pois": 4, "tram": true},
}
const FACTIONS := ["axis", "allies", "comintern"]
const LANDMARKS := {
	"hq_bases": ["fob", "rail_hq", "landing_pier", "bunker_hq", "ferry_fob", "armor_hq"],
	"zones": ["windmill", "birch_outpost", "rail_yard", "stone_bridge", "crossroads_town",
			"fishing_village", "pine_checkpoint", "tunnel", "lake_watch", "sawmill", "port",
			"ferry", "workers", "hill", "grain_silo", "fountain", "tram_depot", "rail_station",
			"department_store", "tractor_factory"],
	"pois": ["scout_wreck", "manor", "ambush_trench", "shipwreck", "ski_lodge", "avalanche",
			"mine", "bomber_wreck", "sewer", "viaduct", "bell_tower"]
}
const FACILITIES := {
	"jammer_tower": ["mast", "radar", "truck"],
	"aa_battery": ["flak", "cliff", "rooftop"],
	"artillery_site": ["howitzer", "coastal", "rockets"],
	"supply_factory": ["fuel", "workshop"]
}


const FOOT_SPEED := preload("res://field_unit.gd").RUN_SPEED
const MIN_TRAVEL_S := 10.0
const POI_RADIUS := 16.0


static func approach_radius(entry: Dictionary) -> float:
	if entry.has("radius"):
		return entry.radius
	if entry.has("type"):
		return 22.0 # Outer works, well outside the 7 m demolition prompt.
	return 8.0 if entry.has("kind") else POI_RADIUS


# Capture compounds may have several flags but represent one engagement.
# Use the shortest perimeter gap, including each outlying flag's approach.
static func closest_approach(data: Dictionary) -> Dictionary:
	var sites := []
	var best := {"gap":INF}
	for entry in data.hq_bases + data.zones + data.facilities + data.pois + data.beaches:
		for pair in [entry.pos] + entry.get("sub_points",[]):
			var p := Vector2(pair[0],pair[1])
			var r := approach_radius(entry) if pair == entry.pos else POI_RADIUS
			for site in sites:
				if site.id == entry.id:
					continue
				var gap: float = p.distance_to(site.at)-r-site.r
				if gap < best.gap:
					best = {"gap":gap, "from":site.id, "to":entry.id}
			sites.append({"id":entry.id, "at":p, "r":r})
	return best


static func load_map(id: String) -> Dictionary:
	if id not in IDS:
		return {}
	var path := "res://maps/%s.json" % id
	var errors := PackedStringArray()
	var data := parse_map(FileAccess.get_file_as_string(path), errors)
	if errors.is_empty() and data.id != id:
		errors.append("Map id differs from filename")
	if not errors.is_empty():
		push_error("%s: %s" % [path, ", ".join(errors)])
		return {}
	return data


static func parse_map(source: String, errors: PackedStringArray) -> Dictionary:
	var json := JSON.new()
	if json.parse(source) != OK:
		errors.append("Line %d: %s" % [json.get_error_line(), json.get_error_message()])
	elif not json.data is Dictionary:
		errors.append("Expected a map object")
	else:
		# Godot tolerates trailing commas, raw line breaks in strings and non-JSON
		# number formats. Mask valid tokens before checking those extensions.
		var tokens := RegEx.create_from_string(r'"(?:[^"\\\x00-\x1f]|\\["\\/bfnrt]|\\u[\da-fA-F]{4})*"|-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?|true|false|null')
		var masked := tokens.sub(source, "@", true)
		if RegEx.create_from_string(r',\s*[\]}]|@@|[^ \t\r\n@:{}\[\],]').search(masked):
			errors.append("Invalid JSON token or trailing comma")
		# A duplicate key silently overwrites a previous value in JSON.parse.
		if masked.count(":") != _key_count(json.data):
			errors.append("Duplicate JSON key")
		errors.append_array(validate(json.data))
	return json.data if errors.is_empty() else {}


static func _key_count(value: Variant) -> int:
	var count := 0
	if value is Dictionary:
		count = value.size()
		value = value.values()
	if value is Array:
		for child in value:
			count += _key_count(child)
	return count


static func _text(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


static func _integer(n: Variant, low := 1, high := 2147483647) -> bool:
	return _number(n) and n >= low and n <= high and floorf(n) == n


static func _pair(p: Variant) -> bool:
	return p is Array and p.size() == 2 and _number(p[0]) and _number(p[1])


static func _positive_pair(p: Variant) -> bool:
	return _pair(p) and p[0] > 0 and p[1] > 0


static func _in_bounds(p: Variant, limit: Vector2) -> bool:
	return _pair(p) and absf(p[0]) <= limit.x and absf(p[1]) <= limit.y


static func _points(path: Variant, limit: Vector2, minimum: int, unique := true) -> bool:
	if not path is Array or path.size() < minimum:
		return false
	var seen := PackedVector2Array()
	for p in path:
		if not _in_bounds(p, limit):
			return false
		var point := Vector2(p[0], p[1])
		if not seen.is_empty() and (point == seen[-1] or (unique and point in seen)):
			return false
		seen.append(point)
	return true


static func _objects(items: Variant) -> bool:
	return items is Array and items.all(func(item): return item is Dictionary)


static func validate(data: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if data.get("id") not in IDS:
		errors.append("Unknown map id")
	for key in ["region_name", "title", "operation", "date"]:
		if not _text(data.get(key)):
			errors.append(key)
	if data.get("weather") not in ["autumn", "snow", "ash"] or not _integer(data.get("sight_m")):
		errors.append("weather / sight_m")
	var factions: Variant = data.get("factions")
	if not factions is Dictionary or factions.size() != 2 or factions.get("attack") not in FACTIONS \
			or factions.get("defend") not in FACTIONS or factions.attack == factions.defend:
		errors.append("factions")
	var briefing: Variant = data.get("briefing")
	if not briefing is Dictionary or not _text(briefing.get("officer")) \
			or not briefing.get("paragraphs") is Array or briefing.paragraphs.size() != 3 \
			or not briefing.paragraphs.all(_text):
		errors.append("briefing")
	if not _positive_pair(data.get("size_m")):
		errors.append("size_m")
	for group in ["hq_bases", "highways", "dirt_roads", "rivers", "lakes", "terrain",
			"zones", "pois", "facilities", "side_quests", "beaches", "naval_spawns", "defense_lines"]:
		if not _objects(data.get(group)) or (group not in ["lakes", "beaches", "naval_spawns"] and data[group].is_empty()):
			errors.append("Invalid collection: " + group)
	if not errors.is_empty():
		return errors

	var profile: Dictionary = CAMPAIGNS[data.id]
	var limit: Vector2 = profile.size_m * 0.5
	if data.size_m[0] != profile.size_m.x or data.size_m[1] != profile.size_m.y:
		errors.append("size_m differs from campaign scale")
	for group in ["zones", "facilities", "pois"]:
		if data[group].size() != profile[group]:
			errors.append("Wrong count: " + group)
	_validate_geometry(data, limit, errors)
	for line in data.defense_lines:
		if not _points(line.get("points"),limit,2) or not _number(line.get("side")) or absf(line.side) != 1:
			errors.append("Invalid trench line")
	var tram_lines := 0
	for route in data.dirt_roads:
		if route.get("tram",false) is bool and route.get("tram",false):
			tram_lines += 1
	if tram_lines != int(profile.get("tram",false)):
		errors.append("Invalid number of tram routes")
	# Record the collection as well as the id, so a quest cannot target a zone.
	var ids := {data.id: "map"}
	var zones := {}
	for group in ["hq_bases", "zones", "pois", "facilities", "side_quests", "beaches", "naval_spawns"]:
		for item in data[group]:
			var id: Variant = item.get("id")
			if not _text(id) or not id.is_valid_ascii_identifier() or ids.has(id):
				errors.append("%s: invalid or duplicate id %s" % [group, id])
				continue
			ids[id] = group
			# These fields drive both model dispatch and capture/extraction rules.
			if (item.has("side") and group != "hq_bases") or (item.has("type") and group != "facilities") \
					or (group != "zones" and (item.has("tier") or item.has("sub_points") or item.has("destructible"))) \
					or ((item.has("vehicle_spawns") or item.has("radius")) and group not in ["zones", "hq_bases"]) \
					or (item.has("kind") and group not in ["beaches", "naval_spawns"]):
				errors.append(id + ": field belongs to another record type")
			if group == "side_quests":
				continue
			if not _in_bounds(item.get("pos"), limit) or not _text(item.get("name")) or not _text(item.get("short_name")):
				errors.append(id + ": position / name")
			if group in LANDMARKS and item.get("landmark") not in LANDMARKS[group]:
				errors.append(id + ": landmark")
			if group in ["zones", "pois"] and not _integer(item.get("loot_tier"), 1, 4):
				errors.append(id + ": loot_tier")
			if group == "zones":
				if item.get("tier") not in ["small", "medium", "large"]:
					errors.append(id + ": tier")
					continue
				zones[id] = item
			if group in ["zones", "hq_bases"]:
				var minimum := 0 if group == "zones" and item.tier == "small" else 1
				if not _points(item.get("vehicle_spawns"), limit, minimum) \
						or not _integer(item.get("garrison")) or not _number(item.get("radius")) or item.radius <= 0:
					errors.append(id + ": vehicle_spawns / garrison / radius")
	if not errors.is_empty():
		return errors

	_validate_landings(data, errors)
	var sides := {}
	for hq in data.hq_bases:
		if hq.get("side") not in ["attack", "defend"] or not hq.get("capturable") is bool or not hq.capturable:
			errors.append(hq.id + ": HQ side / capturable")
		else:
			sides[hq.side] = true
	if data.hq_bases.size() != 2 or sides.size() != 2:
		errors.append("One HQ per side required")
	for zone in data.zones:
		if zone.landmark in ["crossroads_town", "port", "department_store", "tractor_factory"] and zone.tier != "large":
			errors.append(zone.id + ": landmark requires multiple sub_points")
		var required := 2 if zone.tier == "large" else 0
		if zone.landmark == "tractor_factory":
			required = 3
		if not zone.get("extraction") is bool \
				or zone.extraction != (zone.tier != "small") or not _points(zone.get("sub_points"), limit, required) \
				or zone.sub_points.size() != required:
			errors.append(zone.id + ": extraction / sub_points")
		var tanks: bool = zone.landmark == "rail_yard" and profile.get("rail_fuel",false)
		if zone.has("destructible") != tanks or (tanks and zone.get("destructible") not in ["fuel_tanks"]):
			errors.append(zone.id + ": only the designated fuel tanks can explode")
	var required_sites := ["jammer_tower", "aa_battery", "artillery_site"]
	for site in data.facilities:
		if site.get("type") not in FACILITIES or site.get("variant") not in FACILITIES[site.type] \
				or not zones.has(site.get("linked_zone")) or site.get("placement") not in ["inside_zone", "outside_zone"] \
				or not site.get("capturable") is bool or not site.capturable or not _integer(site.get("first_clear_rp")):
			errors.append(site.id + ": invalid facility or linked_zone")
			continue
		if site.type != "supply_factory":
			if site.type not in required_sites:
				errors.append(site.id + ": duplicate facility type")
			required_sites.erase(site.type)
		var zone: Dictionary = zones[site.linked_zone]
		var offset := Vector2(site.pos[0] - zone.pos[0], site.pos[1] - zone.pos[1])
		if (site.placement == "inside_zone") != (offset.length() <= zone.radius):
			errors.append(site.id + ": placement inconsistent with linked zone")
		if site.type in ["aa_battery","artillery_site"] and not _integer(site.get("arc_deg"),1,180):
			errors.append(site.id + ": arc_deg")
		var minimum := 900 if site.type == "supply_factory" else 600
		if not _integer(site.get("repair_time_s"), minimum, 900):
			errors.append(site.id + ": repair_time_s")
	if not required_sites.is_empty():
		errors.append("Missing facilities: " + ", ".join(required_sites))
	var objectives := {}
	for quest in data.side_quests:
		if quest.get("trigger") not in ["intel_drop"] or ids.get(quest.get("target_poi")) != "pois" \
				or not _text(quest.get("title")) or not _text(quest.get("hunt_reward")) \
				or not (quest.hunt_reward.ends_with("_crate_t3") or quest.hunt_reward.ends_with("_crate_t4")) \
				or not _integer(quest.get("time_limit_s"), 180, 300) or not _integer(quest.get("sell_rp")) \
				or not _integer(quest.get("sell_xp")) or not _integer(quest.get("hunt_rp")):
			errors.append(quest.id + ": invalid intel quest or target_poi")
		else:
			objectives[quest.target_poi] = true
	for poi in data.pois:
		if not objectives.has(poi.id):
			errors.append(poi.id + ": no intel objective")
	if errors.is_empty():
		var pair := closest_approach(data)
		if pair.gap < FOOT_SPEED*MIN_TRAVEL_S:
			errors.append("%s / %s: %.2f s between approach boundaries, need %.0f s" %
					[pair.from,pair.to,pair.gap/FOOT_SPEED,MIN_TRAVEL_S])
	return errors


static func _on_line(pos: Array, points: Array, margin := 0.0) -> bool:
	var p := Vector2(pos[0], pos[1])
	var a := Vector2(points[0][0], points[0][1])
	for i in range(1, points.size()):
		var b := Vector2(points[i][0], points[i][1])
		var nearest := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.is_equal_approx(nearest) or p.distance_to(nearest) <= margin:
			return true
		a = b
	return false


static func _validate_landings(data: Dictionary, errors: PackedStringArray) -> void:
	var fjord: bool = data.id == "norway_1940"
	var kinds := ["main", "village", "harbor"] if fjord else []
	var fleet := {"pt": 1, "destroyer": 1, "lcvp": 3} if fjord else {}
	if data.id == "stalingrad_1942":
		fleet = {"pt": 1, "barge": 1}
	var seas: Array = data.lakes.filter(func(lake): return lake.kind == "sea")
	if fjord and (seas.size() != 1 or seas[0].radii[1] < 130 or seas[0].radii[1] > 160):
		errors.append("Missing deep fjord")
		return
	for beach in data.beaches:
		if beach.get("kind") not in kinds:
			errors.append(beach.id + ": invalid or duplicate beach")
			continue
		kinds.erase(beach.kind)
		var inland: float = shore_z(seas[0], beach.pos[0]) - beach.pos[1]
		if inland < 0 or inland > 8:
			errors.append(beach.id + ": expected dry beach near shore")
	if not kinds.is_empty():
		errors.append("Missing beaches")
	for ship in data.naval_spawns:
		if not fleet.has(ship.get("kind")) or not _number(ship.get("heading_deg")) \
				or ship.heading_deg < 0 or ship.heading_deg >= 360:
			errors.append(ship.id + ": invalid vessel or heading")
			continue
		fleet[ship.kind] -= 1
		var river: Dictionary = data.rivers[0]
		if fjord:
			var depth: float = ship.pos[1] - shore_z(seas[0], ship.pos[0])
			if depth < (25.0 if ship.kind == "destroyer" else 2.0):
				errors.append(ship.id + ": too close to shore")
		elif not _on_line(ship.pos, river.points, river.width_m * 0.5):
			errors.append(ship.id + ": outside river")
	for kind in fleet:
		if fleet[kind] > 0:
			errors.append("Missing vessel: " + kind)


static func shore_z(sea: Dictionary, x: float) -> float:
	var u: float = (x - sea.pos[0]) / sea.radii[0]
	return sea.pos[1] - sea.radii[1] * sqrt(maxf(0, 1 - u * u))


static func _validate_geometry(data: Dictionary, limit: Vector2, errors: PackedStringArray) -> void:
	var main_width := 12.0 if limit.x >= 500 else 10.5
	for group in ["highways", "dirt_roads", "rivers"]:
		for path in data[group]:
			if not _text(path.get("name")) or not _points(path.get("points"), limit, 2, false) \
					or not _number(path.get("width_m")) or path.width_m <= 0 \
					or (group == "highways" and path.width_m < main_width) \
					or (path.has("tram") and (group != "dirt_roads" or not path.tram is bool)) \
					or (path.has("rail") and (group != "dirt_roads" or not path.rail is bool or path.has("tram"))):
				errors.append("%s: invalid path or width_m (%s)" % [group, path.get("name")])
	if not errors.is_empty():
		return
	var widths: Vector2 = CAMPAIGNS[data.id].river_m
	for river in data.rivers:
		if river.width_m < widths.x or river.width_m > widths.y:
			errors.append("River width outside campaign limits")
		if not _objects(river.get("crossings")):
			errors.append("Invalid crossings")
			continue
		var required := [] if data.id == "stalingrad_1942" else ["bridge", "ford", "footbridge"]
		if data.id == "norway_1940":
			required.append("bridge")
		for crossing in river.crossings:
			required.erase(crossing.get("type"))
			if crossing.get("type") not in ["bridge", "footbridge", "ford"] \
					or not _in_bounds(crossing.get("pos"), limit) or not _number(crossing.get("width_m")) \
					or crossing.width_m <= 0 or not _on_line(crossing.pos, river.points):
				errors.append("Invalid crossing")
			elif crossing.type == "bridge" and not data.highways.any(func(road):
					return road.width_m <= crossing.width_m and _on_line(crossing.pos, road.points)):
				errors.append("Bridge must span the full highway at a road crossing")
		if not required.is_empty():
			errors.append("Missing river crossings")
	for patch in data.lakes + data.terrain:
		if not _in_bounds(patch.get("pos"), limit) or not _positive_pair(patch.get("radii")):
			errors.append("Invalid ellipse")
	for patch in data.terrain:
		if patch.get("kind") not in ["forest", "ridge", "field", "urban"]:
			errors.append("Unknown terrain kind")
	var inland: Array = data.lakes.filter(func(area): return area.get("kind") in ["lake"])
	var towers: Array = data.zones.filter(func(zone): return zone.get("landmark") in ["lake_watch"])
	if inland.size() != int(data.id == "norway_1940") or towers.size() != inland.size():
		errors.append("Expected one Norwegian lake and island outpost")
	for lake in data.lakes:
		if lake.get("kind") not in ["lake", "sea"] or not _text(lake.get("name")):
			errors.append("Invalid lake")
		elif lake.kind == "sea":
			if lake.has("bridge") or lake.has("island_radii"):
				errors.append("Unexpected sea crossing")
		elif not _positive_pair(lake.get("island_radii")) or not _positive_pair(lake.get("radii")) \
				or not _in_bounds(lake.get("pos"),limit) or not _points(lake.get("bridge"),limit,2) or lake.bridge.size() != 2:
			errors.append("Invalid island or footbridge")
		elif towers.size() == 1:
			var tower: Dictionary = towers[0]
			var a: Array = lake.bridge[0]
			var b: Array = lake.bridge[1]
			if not _in_bounds(tower.get("pos"),limit) or tower.pos != lake.pos or not _number(tower.get("radius")) \
					or minf(lake.island_radii[0],lake.island_radii[1]) < tower.radius \
					or lake.radii[0] < lake.island_radii[0]+20 or lake.radii[1] < lake.island_radii[1]+20 \
					or a[1] != lake.pos[1] or b[1] != a[1] or a[0] < lake.pos[0]+tower.radius \
					or a[0] > lake.pos[0]+lake.island_radii[0] or b[0] < lake.pos[0]+lake.radii[0]+3:
				errors.append("Footbridge must join the island perimeter to the east shore")
