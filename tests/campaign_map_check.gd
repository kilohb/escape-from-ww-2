extends SceneTree

const DB := preload("res://campaign/map_db.gd")
const MAPS := {
	# metres, weather, sight, attack, defend, zones, facilities, POIs
	"poland_1939": [[650.0, 500.0], "autumn", 38, "axis", "allies", 5, 3, 3],
	"norway_1940": [[960.0, 800.0], "snow", 34, "allies", "axis", 7, 4, 4],
	"stalingrad_1942": [[1000.0, 800.0], "ash", 38, "comintern", "axis", 9, 5, 4]
}
var checks := 0
var failures := 0


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	expect(DB.IDS == MAPS.keys(), "Map index and switcher order")
	expect(DB.load_map("../project").is_empty(), "Unknown map id")
	for id in DB.IDS:
		var data := DB.load_map(id)
		expect(not data.is_empty(), id + ": JSON load")
		if data.is_empty():
			continue
		var meta := MAPS[id] as Array
		expect(data.size_m == meta[0] and data.weather == meta[1] and data.sight_m == meta[2], id + ": terrain")
		expect(data.factions.attack == meta[3] and data.factions.defend == meta[4], id + ": factions")
		expect(data.zones.size() == meta[5] and data.facilities.size() == meta[6] and data.pois.size() == meta[7], id + ": counts")
		expect(data.briefing.paragraphs.all(func(p): return p.length() >= 35), id + ": officer briefing")
		for site in data.facilities:
			expect(site.capturable, id + ": " + site.id + " must transfer with its zone")
		for poi in data.pois:
			expect(data.side_quests.any(func(q): return q.target_poi == poi.id), id + ": missing intel for " + poi.id)
		var leg := DB.closest_approach(data)
		print("%s  %s – %s  %.2f m / %.2f s" % [id,leg.from,leg.to,leg.gap,leg.gap/DB.FOOT_SPEED])
		expect(leg.gap/DB.FOOT_SPEED >= 10.0,id+" independent objectives <10s apart")
		check_invalid_edits(data)
		check_required_fields(data)
	var source := FileAccess.get_file_as_string("res://maps/poland_1939.json")
	for corrupted in ["", "[]", "{", source.trim_suffix("\n").trim_suffix("}") + ",}",
			source.replace('"id": "poland_1939"', '"id": "shadow", "id": "poland_1939"'),
			source.replace("10.5", "010.5"), source.replace("莫德林邊境公路", "莫德林\n公路")]:
		var errors := PackedStringArray()
		expect(DB.parse_map(corrupted, errors).is_empty() and not errors.is_empty(), "Malformed JSON must fail")
	print("campaign_map_check: %d/%d" % [checks - failures, checks])
	quit(1 if failures else 0)


func check_invalid_edits(data: Dictionary) -> void:
	# Mutate a valid record so an unrelated schema error cannot mask a false pass.
	invalid(data, data.facilities[1], "arc_deg", 0)
	invalid(data, data.facilities[2], "arc_deg", 181)
	invalid(data, data.pois[0], "pos", data.facilities[0].pos)
	invalid(data, data.pois, 0, data.pois[0].merged({"kind":"main"}))
	invalid(data, data.facilities, 0, data.facilities[0].merged({"radius":0}))
	var edge_zone: Dictionary = data.zones[0]
	var from := Vector2(edge_zone.pos[0],edge_zone.pos[1])
	var near: Vector2 = from+from.direction_to(Vector2.ZERO)*(edge_zone.radius+16.0+53.9)
	invalid(data, data.pois[0], "pos", [near.x,near.y])
	invalid(data, data.zones[0], "radius", 2000)
	invalid(data, data.hq_bases[0], "pos", data.zones[0].pos)
	var compound: Dictionary = data.zones.back()
	var flags: Array = compound.sub_points.duplicate()
	flags[0] = data.pois[0].pos
	invalid(data, compound, "sub_points", flags)
	invalid(data, data, "size_m", [-1, 1])
	invalid(data, data, "size_m", [data.size_m[0] + 1, data.size_m[1]])
	invalid(data, data, "zones", ["bad"])
	invalid(data, data.defense_lines[0], "points", [[0,0],[0,1000]])
	invalid(data, data.defense_lines[0], "side", 0)
	invalid(data, data, "zones", data.zones.slice(1))
	invalid(data, data, "hq_bases", data.hq_bases.slice(1))
	invalid(data, data, "pois", data.pois.slice(1))
	invalid(data, data, "facilities", [])
	invalid(data, data, "facilities", data.facilities.slice(1))
	var fuel := {"type": "supply_factory", "variant": "fuel", "repair_time_s": 900}
	invalid(data, data.facilities, 0, data.facilities[0].merged(fuel, true))
	invalid(data, data, "side_quests", [])
	invalid(data, data, "side_quests", data.side_quests.slice(1))
	invalid(data, data.factions, "attack", data.factions.defend)
	invalid(data, data, "factions", data.factions.merged({"bogus": "comintern"}))
	invalid(data, data.briefing, "paragraphs", ["段一", "段二"])
	invalid(data, data.hq_bases[0], "capturable", false)
	invalid(data, data.hq_bases[1], "capturable", "true")
	invalid(data, data.hq_bases[1], "side", data.hq_bases[0].side)
	invalid(data, data.hq_bases[0], "vehicle_spawns", [])
	invalid(data, data.highways.back(), "width_m", 11.99 if data.id == "stalingrad_1942" else 10.49)
	invalid(data, data.highways[0], "points", [[0, 0], [0, 0]])
	invalid(data, data.dirt_roads[0], "points", [[0, 0], [0, 9999]])
	invalid(data, data.terrain[0], "pos", [NAN, 0])
	invalid(data, data.terrain[0], "radii", [1, 0])
	invalid(data, data.zones.back(), "vehicle_spawns", [[0, -9999]])
	invalid(data, data.zones.back(), "sub_points", [])
	invalid(data, data.zones.back().sub_points, 0, [9999, 0])
	invalid(data, data.zones[0], "landmark", "unknown_mesh")
	invalid(data, data.zones[0], "landmark", "crossroads_town")
	invalid(data, data.zones, 0, data.zones[0].merged({"side": "attack"}))
	invalid(data, data.pois, 0, data.pois[0].merged({"vehicle_spawns": [[9999, 9999]]}))
	invalid(data, data.pois, 0, data.pois[0].merged({"tier": "small"}))
	invalid(data, data.pois, 0, data.pois[0].merged({"type": "jammer_tower"}))
	invalid(data, data.pois[0], "pos", [0, data.size_m[1] * 0.5 + 0.01])
	invalid(data, data.pois[0], "id", data.zones[0].id)
	invalid(data, data.facilities[0], "linked_zone", data.pois[0].id)
	invalid(data, data.facilities[0], "type", "house")
	invalid(data, data.facilities[0], "placement", "inside_zone")
	invalid(data, data.facilities[0], "capturable", false)
	invalid(data, data.facilities[0], "pos", [INF, 0])
	invalid(data, data.facilities[0], "repair_time_s", "600")
	invalid(data, data.facilities[0], "repair_time_s", 599)
	invalid(data, data.facilities[0], "repair_time_s", 901)
	invalid(data, data.facilities[0], "first_clear_rp", -1)
	invalid(data, data.side_quests[0], "target_poi", data.zones[0].id)
	invalid(data, data.side_quests[0], "target_poi", data.side_quests[1].target_poi)
	invalid(data, data.side_quests[0], "time_limit_s", 179)
	invalid(data, data.side_quests[0], "time_limit_s", 301)
	invalid(data, data.side_quests[0], "hunt_reward", " ")
	invalid(data, data.side_quests[0], "hunt_reward", "officer_crate_t1")
	invalid(data, data.rivers[0], "width_m", 14)
	if not data.naval_spawns.is_empty():
		invalid(data, data, "naval_spawns", [])
		invalid(data, data.naval_spawns[0], "pos", [-200, 0])
		invalid(data, data.naval_spawns[0], "id", data.zones[0].id)
		invalid(data, data.naval_spawns[0], "heading_deg", 360)
	if data.id == "poland_1939":
		var station: Dictionary = data.zones[2].duplicate()
		station.erase("destructible")
		invalid(data, data.zones, 2, station)
		invalid(data, data.zones[2], "destructible", "whole_station")
		invalid(data, data.rivers[0], "points", [[0, 0], [0, -251]])
		invalid(data, data.rivers[0].crossings[0], "pos", [326, 0])
		invalid(data, data.rivers[0].crossings[0], "pos", [190, 24])
		invalid(data, data.rivers[0].crossings[0], "pos", [18, 40])
		invalid(data, data.rivers[0].crossings[0], "width_m", 10)
	if data.id == "norway_1940":
		invalid(data, data.lakes[0], "pos", [481, 0])
		invalid(data, data.lakes[0], "bridge", [[-481, 0], [1, 0]])
		invalid(data, data.lakes[0], "bridge", [[-11,0],[32,0]])
		invalid(data, data.lakes[0], "island_radii", [23,6])
		invalid(data, data.lakes[0], "kind", "ice")
		invalid(data, data.lakes[1], "radii", [720, 96])
		invalid(data, data.rivers[0], "crossings", [])
		invalid(data, data.beaches[0], "pos", [0, 350])
		invalid(data, data.beaches[0], "kind", data.beaches[1].kind)
		invalid(data, data.naval_spawns.back(), "pos", data.naval_spawns[0].pos)
		invalid(data, data.facilities.back(), "repair_time_s", 899)
	if data.id == "stalingrad_1942":
		var halls: Array = data.zones.back().sub_points
		invalid(data, halls, 2, halls[0])
		invalid(data, data, "size_m", [999, 800])
	expect(DB.validate(data).is_empty(), data.id + ": valid after restoring all edits")


func invalid(data: Dictionary, record: Variant, key: Variant, value: Variant) -> void:
	var original: Variant = record[key]
	record[key] = value
	expect(not DB.validate(data).is_empty(), "%s: accepted %s=%s" % [data.id, key, value])
	record[key] = original


func check_required_fields(data: Dictionary) -> void:
	# Exercise every required field in a sample of each record type. In
	# particular, compare only checked strings, never arbitrary JSON Variants.
	var rows := [data, data.factions, data.briefing]
	for group in ["hq_bases", "highways", "dirt_roads", "rivers", "lakes", "terrain",
			"zones", "pois", "facilities", "side_quests", "beaches", "naval_spawns", "defense_lines"]:
		if not data[group].is_empty():
			rows.append(data[group][0])
	var accepted := PackedStringArray()
	for row in rows:
		for key in row.keys():
			var original: Variant = row[key]
			row.erase(key)
			if DB.validate(data).is_empty():
				accepted.append("missing " + key)
			for value in [null, {}, [], false, 33.3]:
				if typeof(value) == typeof(original):
					continue
				row[key] = value
				if DB.validate(data).is_empty():
					accepted.append("%s=%s" % [key, value])
			row[key] = original
	expect(accepted.is_empty(), "%s: accepted invalid fields %s" % [data.id, accepted])
