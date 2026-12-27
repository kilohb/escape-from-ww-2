extends RefCounted

const Guns := preload("res://weapon_data.gd")
static var RIGS := {
	"rig_recruit": {"name": "T0 免費新兵", "slots": 6, "safe": 0, "ammo": 0},
	"rig_combat_t1": {"name": "Combat 戰鬥 T1", "slots": 6, "safe": 0, "ammo": 1},
	"rig_combat_t2": {"name": "Combat 戰鬥 T2", "slots": 7, "safe": 0, "ammo": 2},
	"rig_combat_t3": {"name": "Combat 戰鬥 T3", "slots": 8, "safe": 1, "ammo": 3},
	"rig_looter_t1": {"name": "Looter 搜刮 T1", "slots": 10, "safe": 1, "ammo": 0},
	"rig_looter_t2": {"name": "Looter 搜刮 T2", "slots": 14, "safe": 2, "ammo": 0},
	"rig_looter_t3": {"name": "Looter 搜刮 T3", "slots": 18, "safe": 3, "ammo": 0},
}
static var VESTS := [
	{"id": "vest_none", "name": "無甲", "max_layers": 0, "speed_mult": 1.00},
	{"id": "vest_t1", "name": "一級輕甲", "max_layers": 1, "speed_mult": 0.96},
	{"id": "vest_t2", "name": "二級標準甲", "max_layers": 3, "speed_mult": 0.90},
	{"id": "vest_t3", "name": "三級重甲", "max_layers": 5, "speed_mult": 0.82},
]
static var HELMETS := [
	{"id": "helmet_none", "name": "無盔"},
	{"id": "helmet_t1", "name": "一級盔"},
	{"id": "helmet_t2", "name": "二級盔"},
]
static var ITEMS := {
	"weapon": {"name": "槍械", "kind": "weapon", "safe_pocket_allowed": false},
	"deploy_pack": {"name": "部署包", "kind": "deploy", "safe_pocket_allowed": false},
	"rifle_ammo": {"name": "彈藥", "kind": "ammo", "stack": 30, "safe_pocket_allowed": true},
	"medkit": {"name": "急救包", "kind": "kit", "stack": 3, "safe_pocket_allowed": true},
	"grenade": {"name": "破片彈", "kind": "kit", "stack": 2, "safe_pocket_allowed": true},
	"flash": {"name": "閃光彈", "kind": "kit", "stack": 2, "safe_pocket_allowed": true},
	"smoke": {"name": "煙霧彈", "kind": "kit", "stack": 2, "safe_pocket_allowed": true},
	"armor_repair_kit": {"name": "防彈修補包", "kind": "repair", "valuable": true, "safe_pocket_allowed": true},
	"officer_watch": {"name": "軍官懷錶", "kind": "loot", "rp": 180, "valuable": true, "safe_pocket_allowed": true},
	"secret_files": {"name": "機密檔案", "kind": "loot", "rp": 250, "valuable": true, "safe_pocket_allowed": true},
	"codebook": {"name": "密碼本", "kind": "loot", "rp": 320, "valuable": true, "safe_pocket_allowed": true},
	"ruby_medal": {"name": "紅寶石勳章", "kind": "loot", "rp": 500, "valuable": true, "safe_pocket_allowed": true},
	"radio_parts": {"name": "電台零件", "kind": "loot", "rp": 140, "valuable": true, "safe_pocket_allowed": true},
}

static func _static_init() -> void:
	for id in RIGS:
		# Tactical, Recon and Mobility share these defaults until their rigs unlock.
		RIGS[id].merge({"id": id, "kind": "rig", "safe_pocket_allowed": false,
			"quick_slots": 2, "stack_mult": 1.0, "detect_mult": 1.0, "silent": false,
			"speed_mult": 1.0, "max_vest_tier": 3, "min_hit_mult": 0.30})
		ITEMS[id] = RIGS[id]
	for kind in ["vest", "helmet"]:
		var gear := VESTS if kind == "vest" else HELMETS
		for tier in gear.size():
			gear[tier].merge({"tier": tier, "kind": kind, "safe_pocket_allowed": false})
			ITEMS[gear[tier].id] = gear[tier]

static func item(id: String, count := 1) -> Dictionary:
	var result := {"id": id, "count": count}
	if id in ITEMS and ITEMS[id].kind == "vest":
		result.layers = ITEMS[id].max_layers
	return result

static func weapon(index: int, ammo: int, reserve: int) -> Dictionary:
	return {"id": "weapon", "count": 1, "gun": index, "ammo": ammo, "reserve": reserve}

static func allowed(entry: Dictionary) -> bool:
	return ITEMS.get(entry.get("id"), {}).get("safe_pocket_allowed", false)

static func label(entry: Dictionary) -> String:
	var data: Dictionary = ITEMS[entry.id]
	match data.kind:
		"weapon":
			var title: String = Guns.GUNS[entry.gun].name.replace("Kar 98k 狙擊版", "Kar 狙擊版")
			return "%s %d+%d" % [title, entry.ammo, entry.reserve]
		"vest":
			return "%s %d/%d" % [data.name, entry.layers, data.max_layers]
		"loot":
			return "%s %d RP" % [data.name, data.rp]
	return "%s ×%d" % [data.name, entry.count] if entry.count > 1 else data.name
