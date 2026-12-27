extends RefCounted

const DB := preload("res://loadout/loadout_db.gd")
const Loot := preload("res://loadout/loot_table.gd")
var rig := "rig_looter_t2"
var vest := 1
var layers := 1
var helmet := 1
var pack := []
var safe := []
var ammo_slots := []
var stock := {"medkit": 3, "grenade": 2, "flash": 2, "smoke": 2}
var primary := 0
var secondary := 6
var weapon := 0
var looted_primary := false
var ammo: Array[int] = []
var reserve: Array[int] = []
var message := ""

func _init() -> void:
	for gun in DB.Guns.GUNS:
		ammo.append(gun.mag)
		reserve.append(gun.reserve)

func speed_mult() -> float:
	return DB.VESTS[vest].speed_mult * DB.RIGS[rig].speed_mult

# The seven development hotkeys are a test rack. Only carried weapons go into a bag.
func select_gun(slot: int) -> bool:
	if slot not in [primary, secondary]:
		if rig == "rig_recruit" or (ammo[slot] == 0 and reserve[slot] == 0):
			message = "未攜帶這把武器"
			return false
		if looted_primary:
			if not take([DB.weapon(primary, ammo[primary], reserve[primary])], 0):
				return false
			ammo[primary] = 0
			reserve[primary] = 0
			looted_primary = false
		primary = slot
	weapon = slot
	return true

func set_vest(tier: int, left := -1) -> void:
	vest = tier
	var capacity: int = DB.VESTS[vest].max_layers
	layers = capacity if left < 0 else mini(left, capacity)

func broken() -> bool:
	return vest > 0 and layers == 0

func absorb(power: int) -> bool:
	if layers <= 0 or power <= 0:
		return false
	layers = maxi(0, layers - power)
	return true

func repair() -> bool:
	for i in pack.size():
		if pack[i].id == "armor_repair_kit":
			return use(pack, i)
	message = "背囊內沒有防彈修補包"
	return false

# Fill stacks in a provisional copy. Commit only when the entire transfer fits.
static func _fill(slots: Array, capacity: int, entry: Dictionary) -> void:
	var limit: int = DB.ITEMS[entry.id].get("stack", 1)
	if limit > 1:
		for other in slots:
			if other.id == entry.id:
				var added := mini(limit - other.count, entry.count)
				other.count += added
				entry.count -= added
	while entry.count > 0 and slots.size() < capacity:
		var part := entry.duplicate()
		part.count = mini(limit, entry.count)
		slots.append(part)
		entry.count -= part.count

static func _store(entry: Dictionary, layout: Dictionary, bag: Array, pockets: Array) -> bool:
	if DB.ITEMS[entry.id].kind == "ammo":
		_fill(pockets, layout.ammo, entry)
	_fill(bag, layout.slots, entry)
	return entry.count == 0

func change_rig(id: String) -> bool:
	if id not in DB.RIGS:
		return false
	if safe.size() > DB.RIGS[id].safe:
		message = "新模板保險格不足，請先取回物品"
		return false
	var bag := []
	var pockets := []
	for entry in ammo_slots + pack:
		if not _store(entry.duplicate(), DB.RIGS[id], bag, pockets):
			message = "背囊空位不足，無法換模板"
			return false
	rig = id
	pack.assign(bag)
	ammo_slots.assign(pockets)
	message = "已換上 " + DB.RIGS[id].name
	return true

func take(source: Array, index: int, to_safe := false) -> bool:
	if index < 0 or index >= source.size():
		return false
	var entry: Dictionary = source[index].duplicate()
	if entry.id not in DB.ITEMS or entry.count <= 0:
		return false
	entry.erase("slot")
	entry.erase("size_before")
	entry.erase("active")
	if to_safe:
		if not DB.allowed(entry):
			message = "武器與護甲不可放入保險箱"
			return false
		# A free respawn keeps previous insurance as withdrawal-only.
		var capacity: int = DB.RIGS[rig].safe
		var insured := safe.duplicate(true)
		if not is_same(source, safe) and insured.size() <= capacity:
			_fill(insured, capacity, entry)
		if entry.count:
			message = "保險箱已滿"
			return false
		safe.assign(insured)
	else:
		var bag := pack.duplicate(true)
		var pockets := ammo_slots.duplicate(true)
		if is_same(source, pack) or is_same(source, ammo_slots) or not _store(entry, DB.RIGS[rig], bag, pockets):
			message = "背囊已滿"
			return false
		pack.assign(bag)
		ammo_slots.assign(pockets)
	message = ("已存入保險箱　" if to_safe else "已收取　") + DB.label(source.pop_at(index))
	return true

func use(source: Array, index: int) -> bool:
	if not (is_same(source, pack) or is_same(source, ammo_slots)) or index < 0 or index >= source.size():
		return false
	var entry: Dictionary = source[index]
	var data: Dictionary = DB.ITEMS[entry.id]
	var old := {}
	message = "已裝備　" + data.name
	match data.kind:
		"repair":
			var added := mini(2, DB.VESTS[vest].max_layers - layers)
			if added <= 0:
				message = "防彈衣無需修補" if vest else "未穿防彈衣"
				return false
			layers += added
			message = "已修補防彈衣 +%d" % added
		"vest":
			if vest:
				old = _worn_vest()
			set_vest(data.tier, entry.layers)
		"helmet":
			if helmet:
				old = DB.item(DB.HELMETS[helmet].id)
			helmet = data.tier
		"rig":
			source[index] = DB.item(rig)
			if change_rig(entry.id):
				return true
			source[index] = entry
			return false
		"weapon":
			var pistol: bool = DB.Guns.GUNS[entry.gun].role == "pistol"
			var previous := secondary if pistol else primary
			if previous >= 0:
				old = DB.weapon(previous, ammo[previous], reserve[previous])
				ammo[previous] = 0
				reserve[previous] = 0
			if pistol:
				secondary = entry.gun
			else:
				primary = entry.gun
				looted_primary = true
			weapon = entry.gun
			ammo[weapon] = entry.ammo
			reserve[weapon] = entry.reserve
		"kit", "ammo":
			var rounds: bool = data.kind == "ammo"
			var room: int = DB.Guns.GUNS[weapon].reserve - reserve[weapon] if rounds else data.stack - stock[entry.id]
			var added := mini(room, entry.count)
			if added <= 0:
				message = "備彈已滿" if rounds else "快捷格已滿"
				return false
			if rounds:
				reserve[weapon] += added
			else:
				stock[entry.id] += added
			entry.count -= added
			message = "%s +%d" % [data.name, added]
			if entry.count > 0:
				return true
		_:
			message = DB.label(entry)
			return false
	if old.is_empty():
		source.remove_at(index)
	else:
		source[index] = old
	return true

func _worn_vest() -> Dictionary:
	var entry := DB.item(DB.VESTS[vest].id)
	entry.layers = layers
	return entry

func enemy_loot(rng: RandomNumberGenerator) -> Array:
	var items := [Loot.draw(Loot.ENEMY, rng)]
	if vest:
		var armor := _worn_vest()
		armor.layers = mini(layers, DB.VESTS[vest].max_layers - 1)
		items.append(armor)
	if helmet:
		items.append(DB.item(DB.HELMETS[helmet].id))
	return items

func death_bag() -> Array:
	var items := [DB.item(rig)]
	items[0].active = weapon
	for gun in [primary, secondary]:
		if gun >= 0:
			var entry := DB.weapon(gun, ammo[gun], reserve[gun])
			entry.slot = "primary" if gun == primary else "secondary"
			items.append(entry)
	if vest:
		items.append(_worn_vest())
	if helmet:
		items.append(DB.item(DB.HELMETS[helmet].id))
	for id in stock:
		if stock[id]:
			items.append(DB.item(id, stock[id]))
	for entry in ammo_slots:
		items.append(entry.merged({"slot": "ammo_slots"}))
	for entry in pack:
		items.append(entry.merged({"slot": "pack"}))
	items[0].size_before = items.size()
	return items

# Preserve the arrays and dictionary shared with the combat controller.
func _clear_gear() -> void:
	pack.clear()
	ammo_slots.clear()
	ammo.fill(0)
	reserve.fill(0)
	for id in stock:
		stock[id] = 0
	secondary = -1
	looted_primary = false
	set_vest(0)
	helmet = 0

func recruit(rng: RandomNumberGenerator) -> void:
	_clear_gear()
	rig = "rig_recruit"
	primary = 0
	weapon = primary
	ammo[weapon] = DB.Guns.GUNS[weapon].mag
	reserve[weapon] = ammo[weapon] * 2
	stock[Loot.draw(Loot.RECRUIT, rng).id] = 1

func recover(items: Array) -> bool:
	if items.is_empty() or items[0].get("size_before", 0) != items.size():
		message = "裝備袋已拆開，請逐件拾取"
		return false
	var previous := death_bag()
	_clear_gear()
	rig = items[0].id
	weapon = items[0].active
	for entry in items.slice(1):
		match entry.get("slot", ""):
			"primary", "secondary":
				set(entry.slot, entry.gun)
				ammo[entry.gun] = entry.ammo
				reserve[entry.gun] = entry.reserve
			"pack", "ammo_slots":
				get(entry.slot).append(entry)
				entry.erase("slot")
			_:
				var data: Dictionary = DB.ITEMS[entry.id]
				match data.kind:
					"vest": set_vest(data.tier, entry.layers)
					"helmet": helmet = data.tier
					"kit": stock[entry.id] = entry.count
	items.assign(previous)
	message = "已換回全套裝備，原有裝備留在地上"
	return true
