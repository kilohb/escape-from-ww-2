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
var weapon_revision := 0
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

static func _unpack(item: Dictionary) -> Dictionary:
	var entry := item.duplicate()
	entry.erase("slot")
	entry.erase("size_before")
	entry.erase("active")
	return entry

func take(source: Array, index: int, to_safe := false) -> bool:
	if index < 0 or index >= source.size():
		return false
	var entry := _unpack(source[index])
	if entry.id not in DB.ITEMS or entry.count <= 0:
		return false
	if to_safe:
		if not _accepts(safe, entry):
			return false
		var insured := safe.duplicate(true)
		if not is_same(source, safe):
			_fill(insured, _capacity(safe), entry)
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

func _capacity(target: Array) -> int:
	var layout: Dictionary = DB.RIGS[rig]
	if is_same(target, pack):
		return layout.slots
	if is_same(target, safe):
		return layout.safe
	if is_same(target, ammo_slots):
		return layout.ammo
	return -1

func _accepts(target: Array, item: Dictionary) -> bool:
	if is_same(target, safe):
		if not DB.allowed(item):
			message = "武器與護甲不可放入保險箱"
			return false
		# A free respawn keeps previous insurance as withdrawal-only.
		if target.size() > _capacity(safe):
			message = "現有保險格只可取出"
			return false
	if is_same(target, ammo_slots) and DB.ITEMS[item.id].kind != "ammo":
		message = "彈藥專格只可放入彈藥"
		return false
	return true

# A partial stack can leave the original number of entries in a personal bag.
# Break its recovery seal even in that case.
static func _spend(source: Array, index: int, amount: int) -> void:
	if source[index].count == amount:
		source.remove_at(index)
	else:
		source[index].count -= amount
		source[0].erase("size_before")

# Indices are dense. -1 means an empty visual cell, positioned by the UI.
func move_item(source: Array, index: int, target: Array, dest: int) -> bool:
	message = "無法放到這一格"
	if index < 0 or index >= source.size() or dest < -1 or dest >= target.size() or _capacity(target) < 0:
		return false
	var entry: Dictionary = source[index]
	if not _accepts(target, entry):
		return false
	var same := is_same(source, target)
	if same and (dest == index or dest == -1):
		message = "已移動物品"
		return true
	var limit: int = DB.ITEMS[entry.id].get("stack", 1)
	if dest == -1:
		if target.size() >= _capacity(target):
			message = "保險箱已滿" if is_same(target, safe) else "沒有空格"
			return false
		var part := _unpack(entry)
		part.count = mini(limit, entry.count)
		target.append(part)
		_spend(source, index, part.count)
	else:
		var other: Dictionary = target[dest]
		var room: int = limit - other.count
		if entry.id == other.id and room > 0:
			var amount := mini(room, entry.count)
			other.count += amount
			_spend(source, index, amount)
		else:
			# Only personal storage can receive the item displaced by a swap.
			if _capacity(source) < 0 or not _accepts(source, other):
				return false
			source[index] = other
			target[dest] = entry
	message = "已存入保險箱" if is_same(target, safe) else "已移動物品"
	return true

func worn_item(slot: String) -> Dictionary:
	match slot:
		"primary", "secondary":
			var gun: int = get(slot)
			if gun >= 0:
				return DB.weapon(gun, ammo[gun], reserve[gun])
		"vest":
			if vest:
				return _worn_vest()
		"helmet":
			if helmet:
				return DB.item(DB.HELMETS[helmet].id)
		"rig":
			return DB.item(rig)
		_:
			if stock.get(slot, 0) > 0:
				return DB.item(slot, stock[slot])
	return {}

func stow_item(slot: String, target: Array, dest: int, discard := false) -> bool:
	message = "無法收起裝備"
	var item := worn_item(slot)
	if item.is_empty() or (discard and (_capacity(target) >= 0 or not target.is_empty())):
		return false
	if not discard:
		if _capacity(target) < 0 or not _accepts(target, item):
			return false
		if dest >= 0 and dest < target.size() and slot not in stock:
			if DB.ITEMS[target[dest].id].kind == DB.ITEMS[item.id].kind:
				return equip_item(target, dest, slot)
			message = "請選擇空格或同類裝備"
			return false
	if slot == "rig" or (item.id == "weapon" and (primary < 0 or secondary < 0)):
		message = "須保留模板及至少一把武器"
		return false
	var pending := [item]
	if discard:
		target.append(item)
	elif not move_item(pending, 0, target, dest):
		return false
	match slot:
		"primary", "secondary":
			set(slot, -1)
			if slot == "primary":
				looted_primary = false
			ammo[item.gun] = 0
			reserve[item.gun] = 0
			if weapon == item.gun:
				weapon = maxi(primary, secondary)
				weapon_revision += 1
		"vest": set_vest(0)
		"helmet": helmet = 0
		_: stock[slot] = 0 if discard or pending.is_empty() else item.count
	message = "已丟下裝備" if discard else "已收起裝備"
	return true

func use(source: Array, index: int) -> bool:
	if not (is_same(source, pack) or is_same(source, ammo_slots)) or index < 0 or index >= source.size():
		return false
	return equip_item(source, index, _slot_for(source[index]))

func _slot_for(item: Dictionary) -> String:
	var kind: String = DB.ITEMS[item.id].kind
	match kind:
		"weapon": return "secondary" if DB.Guns.GUNS[item.gun].role == "pistol" else "primary"
		"ammo": return "primary" if weapon == primary else "secondary"
		"repair": return "vest"
		"kit": return item.id
	return kind

func equip_item(source: Array, index: int, slot: String) -> bool:
	message = "裝備位置不符"
	if index < 0 or index >= source.size() or slot != _slot_for(source[index]):
		return false
	var entry: Dictionary = source[index]
	var data: Dictionary = DB.ITEMS[entry.id]
	match data.kind:
		"repair":
			var added := mini(2, DB.VESTS[vest].max_layers - layers)
			if added <= 0:
				message = "防彈衣無需修補" if vest else "未穿防彈衣"
				return false
			layers += added
			source.remove_at(index)
			message = "已修補防彈衣 +%d" % added
			return true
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
			_spend(source, index, added)
			message = "%s +%d" % [data.name, added]
			return true
		"loot", "deploy":
			message = DB.label(entry)
			return false

	# Keep replaced equipment in the player's pack, never in a loot container.
	# A new rig may itself provide the extra space for the old one.
	var old := worn_item(slot)
	var from_pack := is_same(source, pack)
	if not old.is_empty():
		if from_pack:
			pack[index] = old
		elif slot == "rig" or pack.size() < DB.RIGS[rig].slots:
			pack.append(old)
		else:
			message = "背囊已滿，無法收起原有裝備"
			return false
	match slot:
		"vest": set_vest(data.tier, entry.layers)
		"helmet": helmet = data.tier
		"rig":
			if not change_rig(entry.id):
				if from_pack:
					pack[index] = entry
				else:
					pack.pop_back()
				return false
		"primary", "secondary":
			if not old.is_empty():
				ammo[old.gun] = 0
				reserve[old.gun] = 0
			set(slot, entry.gun)
			if slot == "primary":
				looted_primary = true
			weapon = entry.gun
			weapon_revision += 1
			ammo[weapon] = entry.ammo
			reserve[weapon] = entry.reserve
	if not from_pack or old.is_empty():
		source.remove_at(index)
	message = "已裝備　" + data.name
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
	primary = -1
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
	weapon_revision += 1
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
