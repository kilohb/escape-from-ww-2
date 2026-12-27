extends RefCounted

# One instance per campaign. Immutable map records stay separate from ownership,
# rewards and clocks, so rebuilding scenery never restarts a repair or pays RP.
const FACTORY_BONUS := 0.25 # Provisional additive rate until vehicle balance trials.

var facilities := {}
var zones := {}
var winner := ""
var intel := {"status": "idle", "remaining": 0.0, "quest": {}}
var rp := 0
var xp := 0
var crates: Array[String] = []
var _map: Dictionary
var _next_quest := 0

func _init(data: Dictionary) -> void:
	_map = data
	for base in data.hq_bases:
		zones[base.id] = data.factions[base.side]
	for zone in data.zones:
		zones[zone.id] = data.factions.defend
	for site in data.facilities:
		facilities[site.id] = {
			"site": site, "status": "active", "faction": data.factions.defend,
			"remaining": 0.0, "paid": false, "looted": false,
		}

func _reward(f: Dictionary) -> void:
	if not f.paid:
		f.paid = true
		rp += int(f.site.first_clear_rp)

func demolish(id: String) -> bool:
	if winner != "" or not facilities.has(id) or facilities[id].status != "active":
		return false
	var f: Dictionary = facilities[id]
	f.status = "destroyed"
	f.remaining = float(f.site.repair_time_s)
	# First demolition can still drop its cache after a non-destructive capture.
	if f.site.type == "supply_factory" and not f.looted:
		f.looted = true
		crates.append("supply_crate_t3")
	_reward(f)
	return true

# Outlying batteries are separate battles. Only equipment physically
# inside a perimeter changes hands automatically with its flag.
func capture(id: String, side := "attack") -> bool:
	if winner != "" or not _map.factions.has(side) or not facilities.has(id):
		return false
	var f: Dictionary = facilities[id]
	if not f.site.capturable or f.faction == _map.factions[side]:
		return false
	if f.site.placement == "inside_zone":
		return capture_zone(f.site.linked_zone, side)
	_transfer(f,side)
	return true


func _transfer(f: Dictionary, side: String) -> void:
	f.remaining = 0.0
	f.faction = _map.factions[side]
	f.status = "captured" if side == "attack" else "active"
	if side == "attack":
		_reward(f)


func capture_zone(id: String, side := "attack") -> bool:
	if not zones.has(id) or not _map.factions.has(side):
		return false
	var faction: String = _map.factions[side]
	if zones[id] == faction or winner != "":
		return false
	zones[id] = faction
	for base in _map.hq_bases:
		if base.id == id:
			winner = faction
	for f in facilities.values():
		if f.site.linked_zone == id and f.site.capturable and f.site.placement == "inside_zone":
			_transfer(f,side)
	return true

static func _countdown(seconds: float, delta: float) -> float:
	# A fractional frame step can otherwise leave a phantom 00:01 at expiry.
	return 0.0 if seconds - delta < 0.000001 else seconds - delta

# Returns true only when the 3D facility models need updating.
func tick(delta: float) -> bool:
	if winner != "" or not is_finite(delta) or delta <= 0.0:
		return false
	var repaired := false
	for id in facilities:
		var f: Dictionary = facilities[id]
		if f.status != "destroyed":
			continue
		f.remaining = _countdown(f.remaining, delta)
		if f.remaining == 0.0:
			f.status = "active"
			repaired = true
	if intel.status == "active":
		intel.remaining = _countdown(intel.remaining, delta)
		if intel.remaining == 0.0:
			intel.status = "expired"
	return repaired

func support(side := "attack") -> Dictionary:
	if not _map.factions.has(side):
		return {}
	var out := {
		"radio": true, "airstrike": true, "airdrop": true, "artillery": false,
		"command_delayed": false, "scouting": false, "supply": false,
		"armor_rate": 1.0, "repair_rate": 1.0,
	}
	for f in facilities.values():
		var own: bool = f.faction == _map.factions[side]
		if f.status == "destroyed":
			if own and f.site.type == "jammer_tower":
				out.command_delayed = true
			continue
		match f.site.type:
			"jammer_tower":
				if not own:
					out.radio = false
				elif f.status == "captured":
					out.scouting = true
			"aa_battery":
				if not own:
					out.airstrike = false
					out.airdrop = false
			"artillery_site":
				if own:
					out.artillery = true
			"supply_factory":
				if own:
					out.supply = true
					out.armor_rate += FACTORY_BONUS
					out.repair_rate += FACTORY_BONUS
	return out

func pick_intel(quest_id := "") -> bool:
	if winner != "" or intel.status == "active" or _map.side_quests.is_empty():
		return false
	if quest_id.is_empty():
		quest_id = _map.side_quests[_next_quest].id
	for i in _map.side_quests.size():
		var quest: Dictionary = _map.side_quests[i]
		if quest.id != quest_id:
			continue
		intel = {"status": "active", "remaining": float(quest.time_limit_s), "quest": quest}
		_next_quest = (i + 1) % _map.side_quests.size()
		return true
	return false

func extraction_open(id: String) -> bool:
	if zones.get(id) != _map.factions.attack:
		return false
	for place in _map.hq_bases + _map.zones:
		if place.id == id:
			return place.get("side") == "attack" or place.get("extraction", false)
	return false

func sell_intel(location_id: String) -> bool:
	if winner != "" or intel.status != "active" or not extraction_open(location_id):
		return false
	intel.status = "sold"
	intel.remaining = 0.0
	rp += int(intel.quest.sell_rp)
	xp += int(intel.quest.sell_xp)
	return true

func raid(poi_id: String) -> bool:
	if winner != "" or intel.status != "active" or intel.quest.target_poi != poi_id:
		return false
	intel.status = "raided"
	intel.remaining = 0.0
	rp += int(intel.quest.hunt_rp)
	crates.append(intel.quest.hunt_reward)
	return true
