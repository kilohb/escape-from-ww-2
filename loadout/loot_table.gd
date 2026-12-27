extends RefCounted

const DB := preload("res://loadout/loadout_db.gd")
const RECRUIT := {"grenade": 4, "flash": 3, "smoke": 3, "molotov": 3}
const ENEMY := {"ammo_heavy": 3, "ammo_light": 2, "medkit": 3, "grenade": 2, "smoke": 2, "flash": 2, "radio_parts": 1, "armor_repair_kit": 1}
const CRATES := [
	{"medkit": 5, "grenade": 4, "smoke": 3, "molotov": 2, "radio_parts": 3, "officer_watch": 2, "armor_repair_kit": 2, "vest_t1": 1},
	{"grenade": 4, "flash": 3, "officer_watch": 4, "secret_files": 3, "armor_repair_kit": 3, "vest_t2": 1, "helmet_t1": 1, "faust": 1, "ammo_shotgun": 2},
	{"medkit": 3, "secret_files": 4, "codebook": 3, "ruby_medal": 2, "armor_repair_kit": 4, "vest_t3_heavy": 1, "helmet_t2": 1, "at3_disp": 1},
]

static func draw(pool: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var id: String = pool.keys()[rng.rand_weighted(PackedFloat32Array(pool.values()))]
	return DB.item(id, DB.ITEMS[id].stack if DB.ITEMS[id].kind == "ammo" else 1)

static func crate(tier: int, rng: RandomNumberGenerator) -> Array:
	var ammo_id: String = ["ammo_light", "ammo_medium", "ammo_heavy"][tier - 1]
	var items := [DB.item(ammo_id, DB.ITEMS[ammo_id].stack)]
	for i in 2 + tier:
		items.append(draw(CRATES[tier - 1], rng))
	return items
