extends RefCounted

const Guns := preload("res://weapon_data.gd")
const KITS := ["medkit", "grenade", "flash", "smoke", "molotov", "faust", "at3_disp", "armor_repair_kit"]
const LAUNCHER_LIMIT := 4
static var RIGS := {
	"rig_recruit": {"name": "T0 免費新兵", "slots": 6, "quick_slots": 1},
	"rig_combat_t1": {"name": "Combat 戰鬥 T1", "slots": 6, "special": "ammo", "augmented": 1, "max_vest_tier": 2},
	"rig_combat_t2": {"name": "Combat 戰鬥 T2", "slots": 7, "special": "ammo", "augmented": 2, "max_vest_tier": 3},
	"rig_combat_t3": {"name": "Combat 戰鬥 T3", "slots": 8, "special": "ammo", "augmented": 3, "safe": 1, "max_vest_tier": 3},
	"rig_looter_t1": {"name": "Looter 搜刮 T1", "slots": 8, "special": "loot", "augmented": 2, "safe": 1},
	"rig_looter_t2": {"name": "Looter 搜刮 T2", "slots": 11, "special": "loot", "augmented": 3, "safe": 2},
	"rig_looter_t3": {"name": "Looter 搜刮 T3", "slots": 14, "special": "loot", "augmented": 4, "safe": 3},
	"rig_tactical_t1": {"name": "Tactical 戰術 T1", "slots": 6, "special": "kit", "augmented": 1, "quick_slots": 3},
	"rig_tactical_t2": {"name": "Tactical 戰術 T2", "slots": 7, "special": "kit", "augmented": 2, "quick_slots": 4, "max_vest_tier": 2},
	"rig_tactical_t3": {"name": "Tactical 戰術 T3", "slots": 8, "special": "kit", "augmented": 4, "quick_slots": 4, "max_vest_tier": 2},
	"rig_recon_t1": {"name": "Recon 偵察 T1", "slots": 6, "detect_mult": 0.96},
	"rig_recon_t2": {"name": "Recon 偵察 T2", "slots": 7, "detect_mult": 0.93},
	"rig_recon_t3": {"name": "Recon 偵察 T3", "slots": 8, "detect_mult": 0.90},
	"rig_mobility_t1": {"name": "Mobility 機動 T1", "slots": 5, "speed_mult": 1.08, "hit_mult": 0.98},
	"rig_mobility_t2": {"name": "Mobility 機動 T2", "slots": 6, "speed_mult": 1.12, "hit_mult": 0.96},
	"rig_mobility_t3": {"name": "Mobility 機動 T3", "slots": 6, "speed_mult": 1.16, "hit_mult": 0.94},
}
static var VESTS := [
	{"id": "vest_none", "tier": 0, "name": "無甲", "max_layers": 0, "speed_mult": 1.00, "repair": 0, "rp": 0},
	{"id": "vest_t1", "tier": 1, "name": "一級輕甲", "max_layers": 1, "speed_mult": 0.96, "repair": 1, "rp": 30},
	{"id": "vest_t2", "tier": 2, "name": "二級標準甲", "max_layers": 3, "speed_mult": 0.90, "repair": 2, "rp": 120},
	{"id": "vest_t3_heavy", "tier": 3, "name": "三級重甲 H", "max_layers": 4, "speed_mult": 0.86, "repair": 2, "rp": 180},
	{"id": "vest_t3_modern", "tier": 3, "name": "三級現代甲 X", "max_layers": 4, "speed_mult": 0.90, "repair": 1, "rp": -1},
]
static var HELMETS := [
	{"id": "helmet_none", "name": "無盔"},
	{"id": "helmet_t1", "name": "一級盔"},
	{"id": "helmet_t2", "name": "二級盔"},
]
static var ITEMS := {
	"weapon": {"name": "槍械", "kind": "weapon", "safe_pocket_allowed": false},
	"deploy_pack": {"name": "部署包", "kind": "deploy", "safe_pocket_allowed": false},
	"ammo_light": {"name": "輕型彈藥", "kind": "ammo", "stack": 64, "safe_pocket_allowed": true},
	"ammo_medium": {"name": "中型彈藥", "kind": "ammo", "stack": 30, "safe_pocket_allowed": true},
	"ammo_heavy": {"name": "重型彈藥", "kind": "ammo", "stack": 25, "safe_pocket_allowed": true},
	"ammo_shotgun": {"name": "霰彈", "kind": "ammo", "stack": 10, "safe_pocket_allowed": true},
	"ammo_launcher": {"name": "發射器彈藥", "kind": "ammo", "stack": 1, "safe_pocket_allowed": false},
	"medkit": {"name": "急救包", "kind": "kit", "stack": 2, "safe_pocket_allowed": true},
	"grenade": {"name": "破片彈", "kind": "kit", "stack": 2, "safe_pocket_allowed": true},
	"flash": {"name": "閃光彈", "kind": "kit", "stack": 2, "safe_pocket_allowed": true},
	"smoke": {"name": "煙霧彈", "kind": "kit", "stack": 2, "safe_pocket_allowed": true},
	"molotov": {"name": "燃燒瓶", "kind": "kit", "stack": 2, "safe_pocket_allowed": true},
	"faust": {"name": "Panzerfaust 60", "kind": "kit", "tier": 1, "rp": 36, "stack": 2, "safe_pocket_allowed": false,
		"min_range": 8.0, "max_range": 25.0, "vehicle_hp": 10, "salvo": 1},
	"at3_disp": {"name": "三聯分裂火箭", "kind": "kit", "tier": 2, "rp": 95, "stack": 1, "safe_pocket_allowed": false,
		"min_range": 12.0, "max_range": 38.0, "vehicle_hp": 5, "salvo": 3},
	"armor_repair_kit": {"name": "防彈修補包", "kind": "repair", "stack": 1, "rp": 60, "valuable": true, "safe_pocket_allowed": true},
	"officer_watch": {"name": "軍官懷錶", "kind": "loot", "rp": 180, "valuable": true, "safe_pocket_allowed": true},
	"secret_files": {"name": "機密檔案", "kind": "loot", "rp": 250, "valuable": true, "safe_pocket_allowed": true},
	"codebook": {"name": "密碼本", "kind": "loot", "rp": 320, "valuable": true, "safe_pocket_allowed": true},
	"ruby_medal": {"name": "紅寶石勳章", "kind": "loot", "rp": 500, "valuable": true, "safe_pocket_allowed": true},
	"radio_parts": {"name": "電台零件", "kind": "loot", "rp": 140, "valuable": true, "safe_pocket_allowed": true},
}

static func _static_init() -> void:
	for id: String in RIGS:
		RIGS[id].merge({"id": id, "kind": "rig", "tier": id.right(1).to_int(), "safe_pocket_allowed": false,
			"quick_slots": 2, "special": "", "augmented": 0, "safe": 0, "max_vest_tier": 1,
			"detect_mult": 1.0, "speed_mult": 1.0, "hit_mult": 1.0})
		RIGS[id].auto_refill = RIGS[id].special == "kit"
		ITEMS[id] = RIGS[id]
	for kind in ["vest", "helmet"]:
		var gear := VESTS if kind == "vest" else HELMETS
		for index in gear.size():
			gear[index].merge({"index": index, "kind": kind, "safe_pocket_allowed": false})
			if kind == "helmet":
				gear[index].tier = index
				gear[index].max_layers = index
			ITEMS[gear[index].id] = gear[index]

static func item(id: String, count := 1) -> Dictionary:
	var result := {"id": id, "count": count}
	if id in ITEMS and ITEMS[id].kind == "vest":
		result.layers = ITEMS[id].max_layers
	elif id in ITEMS and ITEMS[id].kind == "helmet":
		result.helmet_layers = ITEMS[id].max_layers
	return result

static func weapon(index: int, ammo: int) -> Dictionary:
	return {"id": "weapon", "count": 1, "gun": index, "ammo": ammo}

static func ammo_id(gun: int) -> String:
	return "ammo_" + Guns.GUNS[gun].ammo_type

static func allowed(entry: Dictionary) -> bool:
	return ITEMS.get(entry.get("id"), {}).get("safe_pocket_allowed", false)

static func fits_augmented(rig: String, entry: Dictionary) -> bool:
	var special: String = RIGS[rig].special
	var kind: String = ITEMS[entry.id].kind
	return entry.id != "ammo_launcher" and (kind == special or (kind == "repair" and special == "kit"))

static func label(entry: Dictionary) -> String:
	var data: Dictionary = ITEMS[entry.id]
	match data.kind:
		"weapon":
			return "%s　%d 發" % [Guns.GUNS[entry.gun].name, entry.ammo]
		"vest":
			return "%s %d/%d" % [data.name, entry.layers, data.max_layers]
		"helmet":
			return "%s %d/%d" % [data.name, entry.helmet_layers, data.max_layers] if data.max_layers else data.name
		"loot":
			return "%s %d RP" % [data.name, data.rp]
	return "%s ×%d" % [data.name, entry.count] if entry.count > 1 else data.name
