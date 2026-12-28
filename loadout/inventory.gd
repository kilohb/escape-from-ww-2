extends RefCounted

const DB := preload("res://loadout/loadout_db.gd")
const Loot := preload("res://loadout/loot_table.gd")
const GUN_SLOTS := ["primary", "secondary"]
const REPAIR := "armor_repair_kit"
var rig := "rig_looter_t2"
var vest := 1
var layers := 1
var helmet_layers := 1
var helmet := 1:
	set(value):
		helmet = value
		helmet_layers = DB.HELMETS[value].max_layers
var pack := []
var safe := []
var augmented_slots := []
# field.gd still reads this name when collecting the contents of an enemy's pockets.
var ammo_slots: Array:
	get: return augmented_slots
var quick := [DB.item("medkit", 2), DB.item("grenade", 2)]
# Shared with the field controller. Only quick slots supply usable stock.
var stock := {}
var primary := 0
var secondary := 6
var weapon := 0
var active_slot := "primary"
var weapon_revision := 0
var ammo: Array[int] = []
var _duplicate_mag := 0
var repair_time := 0.0
var _repair_slot := -1
var hit_cooldown := 0.0
var recon_time := 0.0
var message := ""

func _init() -> void:
	ammo.resize(DB.Guns.GUNS.size())
	ammo.fill(0)
	ammo[primary] = DB.Guns.GUNS[primary].mag
	ammo[secondary] = DB.Guns.GUNS[secondary].mag
	_count_stock()

func setup(primary_gun := 0) -> void:
	_clear_gear()
	safe.clear()
	rig = "rig_tactical_t2"
	set_vest(1)
	helmet = 1
	for id in DB.KITS.slice(0, 4):
		quick.append(DB.item(id, 2))
	_count_stock()
	_mount(_loaded(primary_gun), _loaded(6), "primary")
	for gun in [primary, secondary]:
		if reserve_count(gun) == 0:
			var id := DB.ammo_id(gun)
			pack.append(DB.item(id, DB.ITEMS[id].stack))

func speed_mult(running := false) -> float:
	return DB.VESTS[vest].speed_mult * (DB.RIGS[rig].speed_mult if running else 1.0)

static func _loaded(gun: int) -> Dictionary:
	return DB.weapon(gun, DB.Guns.GUNS[gun].mag)

# Combat indexes its live clip by gun model. A matching second gun needs
# exactly one additional clip, never another reserve.
func _mount(first: Dictionary, second: Dictionary, active: String, replaced := true) -> void:
	primary = first.get("gun", -1)
	secondary = second.get("gun", -1)
	active_slot = active
	weapon = get(active)
	ammo.resize(DB.Guns.GUNS.size())
	ammo.fill(0)
	if first:
		ammo[primary] = first.ammo
	if second:
		ammo[secondary] = second.ammo
	if primary == secondary:
		ammo[weapon] = first.ammo if active == "primary" else second.ammo
		_duplicate_mag = second.ammo if active == "primary" else first.ammo
	if replaced:
		weapon_revision += 1

func magazine(slot: String) -> int:
	var gun: int = get(slot)
	if gun < 0:
		return 0
	return _duplicate_mag if slot != active_slot and gun == weapon else ammo[gun]

func select_slot(slot: String) -> bool:
	if slot not in GUN_SLOTS or get(slot) < 0:
		message = "武器槽為空"
		return false
	if slot != active_slot:
		if primary == secondary:
			var old := ammo[weapon]
			ammo[weapon] = _duplicate_mag
			_duplicate_mag = old
		active_slot = slot
		weapon = get(slot)
		weapon_revision += 1
	message = "已切換武器"
	return true

func trial_gun(slot: String, gun: int) -> bool:
	if slot not in GUN_SLOTS or gun < 0 or gun >= DB.Guns.PLAYABLE:
		message = "此武器尚未開放試裝"
		return false
	var id := DB.ammo_id(gun)
	if reserve_count(gun) == 0 and not take([DB.item(id, DB.ITEMS[id].stack)], 0):
		return false
	_replace_gun(slot, _loaded(gun))
	message = "已試裝　" + DB.Guns.GUNS[gun].name
	return true

func _replace_gun(slot: String, entry: Dictionary) -> void:
	var active := slot if entry else ("secondary" if slot == "primary" else "primary")
	_mount(entry if slot == "primary" else worn_item("primary"),
		entry if slot == "secondary" else worn_item("secondary"), active, not entry.is_empty() or active != active_slot)

func reserve_count(gun: int) -> int:
	if gun < 0:
		return 0
	var id := DB.ammo_id(gun)
	var rounds := 0
	for entry in augmented_slots + pack:
		if entry.id == id:
			rounds += entry.count
	return rounds

func reload_weapon() -> int:
	var loaded := draw_ammo(weapon, DB.Guns.GUNS[weapon].mag - ammo[weapon])
	ammo[weapon] += loaded
	return loaded

func draw_ammo(gun: int, room: int) -> int:
	var id := DB.ammo_id(gun)
	var loaded := 0
	for source: Array in [augmented_slots, pack]:
		for i in range(source.size() - 1, -1, -1):
			if source[i].id == id and loaded < room:
				var rounds := mini(room - loaded, source[i].count)
				_spend(source, i, rounds)
				loaded += rounds
	return loaded

static func _launcher_rounds(item: Dictionary) -> int:
	if item.get("id") in ["ammo_launcher", "faust", "at3_disp"]:
		return item.count
	if item.get("id") == "weapon" and DB.ammo_id(item.gun) == "ammo_launcher":
		return item.ammo
	return 0

func launcher_total() -> int:
	var total := _launcher_rounds(worn_item("primary")) + _launcher_rounds(worn_item("secondary"))
	for item in pack + augmented_slots + quick:
		total += _launcher_rounds(item)
	return total

func _within_limit(source: Array, item: Dictionary, onto: Dictionary = {}) -> bool:
	var rounds := _launcher_rounds(item)
	# A targeted merge leaves the excess in the source. Whole-stack pickup
	# and loaded launchers count every round.
	if rounds and item.id != "weapon" and onto.get("id") == item.id:
		rounds = mini(rounds, DB.ITEMS[item.id].stack - onto.count)
	if rounds and not is_same(source, pack) and not is_same(source, augmented_slots) and launcher_total() + rounds > DB.LAUNCHER_LIMIT:
		message = "發射器彈藥連上膛最多 4 發"
		return false
	return true

func _count_stock() -> void:
	for id in DB.KITS:
		stock[id] = 0
	for entry in quick:
		if entry:
			stock[entry.id] += entry.count

func trial_kit(index: int, id: String) -> bool:
	if index < 0 or index >= quick.size() or (id != "" and id not in DB.KITS):
		return false
	var item := DB.item(id, DB.ITEMS[id].stack) if id else {}
	if launcher_total() - _launcher_rounds(quick[index]) + _launcher_rounds(item) > DB.LAUNCHER_LIMIT:
		message = "發射器彈藥連上膛最多 4 發"
		return false
	quick[index] = item
	_count_stock()
	repair_time = 0
	message = "已更換快捷道具"
	return true

func _kit_slot(id: String, preferred: int) -> int:
	if preferred >= 0:
		return preferred if preferred < quick.size() and quick[preferred].get("id") == id else -1
	for i in quick.size():
		if quick[i].get("id") == id:
			return i
	return -1

func consume_kit(id: String, preferred := -1) -> bool:
	if id == REPAIR:
		return repair(preferred)
	var index := _kit_slot(id, preferred)
	if index < 0:
		message = "快捷格沒有此道具"
		return false
	_consume(index)
	return true

func _consume(index: int) -> void:
	var id: String = quick[index].id
	quick[index].count -= 1
	if quick[index].count == 0:
		quick[index] = {}
		if DB.RIGS[rig].auto_refill:
			for source: Array in [augmented_slots, pack]:
				var i := source.find_custom(func(entry): return entry.id == id)
				if i >= 0:
					quick[index] = source.pop_at(i)
					break
	_count_stock()

func repair(index := -1) -> bool:
	if hit_cooldown > 0 or repair_time > 0:
		message = "受擊後 5 秒內無法修補" if hit_cooldown > 0 else "修補中"
		return false
	if layers >= DB.VESTS[vest].max_layers:
		message = "防彈衣無需修補" if vest else "未穿防彈衣"
		return false
	_repair_slot = _kit_slot(REPAIR, index)
	if _repair_slot < 0:
		message = "請先把防彈修補包放入快捷格"
		return false
	repair_time = 2.0
	message = "正在修補防彈衣"
	return true

func on_hit() -> void:
	hit_cooldown = 5.0
	if repair_time > 0:
		message = "受擊中斷修補"
		repair_time = 0.0

func tick(dt: float) -> void:
	recon_time = maxf(0, recon_time - dt)
	hit_cooldown = maxf(0, hit_cooldown - dt)
	if repair_time <= 0:
		return
	repair_time = maxf(0, repair_time - dt)
	if repair_time <= 0 and _kit_slot(REPAIR, _repair_slot) >= 0:
		var added := mini(DB.VESTS[vest].repair, DB.VESTS[vest].max_layers - layers)
		if added > 0:
			layers += added
			_consume(_repair_slot)
			message = "已修補防彈衣 +%d" % added

func _can_wear(id: String, index: int) -> bool:
	var armor: Dictionary = DB.VESTS[index]
	if armor.id == "vest_t3_modern" and id != "rig_combat_t3":
		message = "現代甲 X 限 Combat T3 穿戴"
		return false
	if armor.tier > DB.RIGS[id].max_vest_tier:
		message = "護甲超出模板上限"
		return false
	return true

static func _pack_limit(id: String, armor: int) -> int:
	return DB.RIGS[id].slots - (2 if DB.VESTS[armor].id == "vest_t3_modern" else 0)

func pack_capacity() -> int:
	return _pack_limit(rig, vest)

func augmented_capacity() -> int:
	return DB.RIGS[rig].augmented

func ammo_capacity() -> int:
	return augmented_capacity() if DB.RIGS[rig].special == "ammo" else 0

func set_vest(index: int, left := -1) -> bool:
	if index < 0 or index >= DB.VESTS.size() or not _can_wear(rig, index):
		return false
	var old := vest
	vest = index
	if pack.size() > pack_capacity() and not _repack():
		vest = old
		return false
	var capacity: int = DB.VESTS[vest].max_layers
	layers = capacity if left < 0 else mini(left, capacity)
	repair_time = 0
	message = "已換上 " + DB.VESTS[vest].name
	return true

func broken() -> bool:
	return vest > 0 and layers == 0

func absorb(power: int) -> bool:
	if power <= 0:
		return false
	on_hit()
	if layers <= 0:
		return false
	layers = maxi(0, layers - power)
	return true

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

func _store(entry: Dictionary, bag: Array, pockets: Array) -> bool:
	if DB.fits_augmented(rig, entry):
		_fill(pockets, augmented_capacity(), entry)
	_fill(bag, pack_capacity(), entry)
	return entry.count == 0

func change_rig(id: String) -> bool:
	if id not in DB.RIGS or not _can_wear(id, vest):
		return false
	if safe.size() > DB.RIGS[id].safe:
		message = "新模板保險格不足，請先取回物品"
		return false
	var old := rig
	rig = id
	if not _repack():
		rig = old
		return false
	repair_time = 0
	message = "已換上 " + DB.RIGS[id].name
	return true

func _repack() -> bool:
	var bag := []
	var pockets := []
	var slots: int = DB.RIGS[rig].quick_slots
	for entry in augmented_slots + pack + quick.slice(slots):
		if entry and not _store(entry.duplicate(), bag, pockets):
			message = "背囊空位不足，無法更換裝備"
			return false
	pack.assign(bag)
	augmented_slots.assign(pockets)
	while quick.size() < slots:
		quick.append({})
	quick.resize(slots)
	_count_stock()
	return true

static func _unpack(item: Dictionary) -> Dictionary:
	var entry := item.duplicate()
	entry.erase("slot")
	entry.erase("size_before")
	entry.erase("active")
	return entry

func _put_away(entry: Dictionary) -> bool:
	var bag := pack.duplicate(true)
	var pockets := augmented_slots.duplicate(true)
	if not _store(entry, bag, pockets):
		message = "背囊已滿"
		return false
	pack.assign(bag)
	augmented_slots.assign(pockets)
	return true

func take(source: Array, index: int, to_safe := false) -> bool:
	if index < 0 or index >= source.size():
		return false
	var entry := _unpack(source[index])
	if entry.id not in DB.ITEMS or entry.count <= 0 or not _within_limit(source, entry):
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
	elif is_same(source, pack) or is_same(source, augmented_slots) or not _put_away(entry):
		return false
	message = ("已存入保險箱　" if to_safe else "已收取　") + DB.label(source.pop_at(index))
	return true

func _capacity(target: Array) -> int:
	var layout: Dictionary = DB.RIGS[rig]
	if is_same(target, pack):
		return pack_capacity()
	if is_same(target, safe):
		return layout.safe
	if is_same(target, augmented_slots):
		return augmented_capacity()
	return -1

func _accepts(target: Array, item: Dictionary) -> bool:
	if item.id in ["faust", "at3_disp"] and is_same(target, safe):
		message = "反坦道具不可放入保險箱"
		return false
	if item.id == "ammo_launcher" and not is_same(target, pack):
		message = "發射器彈藥僅可放入背囊"
		return false
	if is_same(target, safe):
		if not DB.allowed(item):
			message = "武器與護甲不可放入保險箱"
			return false
		# A free respawn keeps previous insurance as withdrawal-only.
		if target.size() > _capacity(safe):
			message = "現有保險格只可取出"
			return false
	if is_same(target, augmented_slots) and not DB.fits_augmented(rig, item):
		match DB.RIGS[rig].special:
			"ammo": message = "彈藥專格只可放入彈藥"
			"loot": message = "搜刮專格只可放入戰利品"
			"kit": message = "戰術專格只可放入戰術道具或修補包"
			_: message = "此模板沒有專屬格"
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
	if not _within_limit(source, source[index], target[dest] if dest >= 0 else {}):
		return false
	return _move(source, index, target, dest)

func _move(source: Array, index: int, target: Array, dest: int) -> bool:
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
			if get(slot) >= 0:
				return DB.weapon(get(slot), magazine(slot))
		"vest":
			if vest:
				return _worn_vest()
		"helmet":
			if helmet:
				return _worn_helmet()
		"rig":
			return DB.item(rig)
		_:
			var index := _quick_index(slot)
			if index >= 0:
				return quick[index].duplicate()
	return {}

func _quick_index(slot: String) -> int:
	if slot.begins_with("quick") and slot.substr(5).is_valid_int():
		var index := slot.substr(5).to_int()
		if index >= 0 and index < quick.size():
			return index
	return -1

func swap_slots(a: String, b: String) -> bool:
	message = "裝備位置不符"
	if a == b:
		return false
	if a in GUN_SLOTS and b in GUN_SLOTS:
		_mount(worn_item("secondary"), worn_item("primary"), b if active_slot == a else a, false)
	else:
		var first := _quick_index(a)
		var second := _quick_index(b)
		if first < 0 or second < 0:
			return false
		var old: Dictionary = quick[first]
		quick[first] = quick[second]
		quick[second] = old
		repair_time = 0
	message = "已交換位置"
	return true

func stow_item(slot: String, target: Array, dest: int, discard := false) -> bool:
	message = "無法收起裝備"
	var item := worn_item(slot)
	if item.is_empty() or (discard and (_capacity(target) >= 0 or not target.is_empty())):
		return false
	var index := _quick_index(slot)
	if not discard:
		if _capacity(target) < 0 or dest < -1 or dest >= target.size() or not _accepts(target, item):
			return false
		if dest >= 0 and dest < target.size():
			var other: Dictionary = target[dest]
			if index >= 0 and item.id != other.id and other.id in DB.KITS:
				if is_same(target, safe):
					target[dest] = item
					quick[index] = other
					_count_stock()
					repair_time = 0
					message = "已交換位置"
					return true
				return equip_item(target, dest, slot)
			if index < 0:
				if DB.ITEMS[other.id].kind == DB.ITEMS[item.id].kind:
					return equip_item(target, dest, slot)
				message = "請選擇空格或同類裝備"
				return false
	if slot == "rig" or (item.id == "weapon" and (primary < 0 or secondary < 0)):
		message = "須保留模板及至少一把武器"
		return false
	var pending := [item]
	if discard:
		target.append(item)
	elif slot == "vest" and is_same(target, pack):
		# Removing X frees its two cells in this same transaction.
		if pack.size() >= _pack_limit(rig, 0):
			message = "背囊已滿"
			return false
		pack.append(item)
	elif not _move(pending, 0, target, dest):
		return false
	match slot:
		"primary", "secondary": _replace_gun(slot, {})
		"vest": set_vest(0)
		"helmet": helmet = 0
		_:
			quick[index] = {} if discard or pending.is_empty() else item
			_count_stock()
			repair_time = 0
	message = "已丟下裝備" if discard else "已收起裝備"
	return true

func use(source: Array, index: int) -> bool:
	if not (is_same(source, pack) or is_same(source, augmented_slots)) or index < 0 or index >= source.size():
		return false
	var item: Dictionary = source[index]
	var kind: String = DB.ITEMS[item.id].kind
	match kind:
		"weapon":
			var slot := active_slot
			for candidate in GUN_SLOTS:
				if get(candidate) < 0:
					slot = candidate
			return equip_item(source, index, slot)
		"kit", "repair":
			var space := -1
			for i in quick.size():
				if quick[i].is_empty() and space < 0:
					space = i
				if quick[i].get("id") == item.id and quick[i].count < DB.ITEMS[item.id].stack:
					space = i
					break
			if space < 0:
				message = "快捷格已滿，請拖放替換"
				return false
			return equip_item(source, index, "quick%d" % space)
		"ammo":
			message = "按 R 換彈，自動取用同類彈藥"
			return false
	return equip_item(source, index, kind)

func equip_item(source: Array, index: int, slot: String) -> bool:
	message = "裝備位置不符"
	if index < 0 or index >= source.size():
		return false
	var entry: Dictionary = source[index]
	var data: Dictionary = DB.ITEMS[entry.id]
	var old := worn_item(slot)
	var q := _quick_index(slot)
	match data.kind:
		"kit", "repair":
			if q < 0 or not _within_limit(source, entry, old):
				return false
			if old and old.id == entry.id:
				var count := mini(data.stack - old.count, entry.count)
				if count <= 0:
					message = "快捷格已滿"
					return false
				quick[q].count += count
				_spend(source, index, count)
				_count_stock()
				message = "已補充　" + data.name
				return true
			if entry.count > data.stack:
				return false
			# A swap with a tactical pocket uses that same cell, even if the pack is full.
			if old and (is_same(source, augmented_slots) or is_same(source, pack)):
				source[index] = old
			else:
				if old and not _put_away(old):
					return false
				source.remove_at(index)
			quick[q] = _unpack(entry)
			_count_stock()
			repair_time = 0
			message = "已裝備　" + data.name
			return true
		"weapon":
			if slot not in GUN_SLOTS or entry.gun < 0 or entry.gun >= DB.Guns.PLAYABLE or not _within_limit(source, entry):
				return false
		"vest", "rig", "helmet":
			if slot != data.kind:
				return false
		_:
			message = DB.label(entry)
			return false

	# Stage the old item before checking a new vest/rig's storage limits.
	var from_pack := is_same(source, pack)
	if from_pack:
		pack.remove_at(index)
	if old:
		pack.insert(index if from_pack else pack.size(), old)
	var ok: bool = slot in ["rig", "vest"] or pack.size() <= pack_capacity()
	if ok:
		match slot:
			"vest": ok = set_vest(data.index, entry.layers)
			"helmet": _equip_helmet(entry)
			"rig": ok = change_rig(entry.id)
			"primary", "secondary": _replace_gun(slot, entry)
	else:
		message = "背囊已滿，無法收起原有裝備"
	if not ok:
		if old:
			pack.remove_at(index if from_pack else pack.size() - 1)
		if from_pack:
			pack.insert(index, entry)
		return false
	if not from_pack:
		source.remove_at(index)
	message = "已裝備　" + data.name
	return true

func _worn_vest() -> Dictionary:
	var entry := DB.item(DB.VESTS[vest].id)
	entry.layers = layers
	return entry

func _worn_helmet() -> Dictionary:
	var entry := DB.item(DB.HELMETS[helmet].id)
	entry.helmet_layers = helmet_layers
	return entry

func _equip_helmet(entry: Dictionary) -> void:
	helmet = DB.ITEMS[entry.id].index
	helmet_layers = clampi(entry.helmet_layers, 0, DB.HELMETS[helmet].max_layers)

func enemy_loot(rng: RandomNumberGenerator) -> Array:
	var items := [Loot.draw(Loot.ENEMY, rng)]
	if vest:
		var armor := _worn_vest()
		armor.layers = mini(layers, DB.VESTS[vest].max_layers - 1)
		items.append(armor)
	if helmet:
		items.append(_worn_helmet())
	return items

func death_bag() -> Array:
	var items := [DB.item(rig)]
	items[0].active = active_slot
	for slot in GUN_SLOTS:
		var entry := worn_item(slot)
		if entry:
			entry.slot = slot
			items.append(entry)
	if vest:
		items.append(_worn_vest())
	if helmet:
		items.append(_worn_helmet())
	for i in quick.size():
		if quick[i]:
			items.append(quick[i].merged({"slot": "quick%d" % i}))
	for entry in augmented_slots:
		items.append(entry.merged({"slot": "augmented_slots"}))
	for entry in pack:
		items.append(entry.merged({"slot": "pack"}))
	items[0].size_before = items.size()
	return items

# Preserve the arrays and dictionary shared with the combat controller.
func _clear_gear(fresh := true) -> void:
	pack.clear()
	augmented_slots.clear()
	quick.clear()
	ammo.fill(0)
	repair_time = 0
	if fresh:
		hit_cooldown = 0
		recon_time = 0
	set_vest(0)
	helmet = 0

func recruit(rng: RandomNumberGenerator) -> void:
	_clear_gear()
	rig = "rig_recruit"
	_mount(_loaded(0), {}, "primary")
	pack.append(DB.item(DB.ammo_id(weapon), ammo[weapon] * 2))
	quick.append(Loot.draw(Loot.RECRUIT, rng))
	_count_stock()

func recover(items: Array) -> bool:
	if items.is_empty() or items[0].get("size_before", 0) != items.size():
		message = "裝備袋已拆開，請逐件拾取"
		return false
	# Check the incoming layout before touching the current kit or the bag.
	var incoming: String = items[0].id
	var armor := 0
	var carried := 0
	var reserved := 0
	for entry in items:
		if entry.get("slot") == "pack":
			carried += 1
		elif entry.get("slot") == "augmented_slots":
			reserved += 1
			if reserved > DB.RIGS[incoming].augmented or not DB.fits_augmented(incoming, entry):
				message = "裝備袋物品不符合專屬格限制"
				return false
		elif not entry.has("slot") and DB.ITEMS[entry.id].kind == "vest":
			armor = DB.ITEMS[entry.id].index
	if not _can_wear(incoming, armor):
		return false
	if carried > _pack_limit(incoming, armor):
		message = "裝備袋超出背囊容量，請逐件拾取"
		return false
	var previous := death_bag()
	_clear_gear(false)
	rig = items[0].id
	for i in DB.RIGS[rig].quick_slots:
		quick.append({})
	var guns := {"primary": {}, "secondary": {}}
	for entry in items.slice(1):
		var slot: String = entry.get("slot", "")
		match slot:
			"primary", "secondary":
				guns[slot] = entry
			"pack", "augmented_slots":
				get(slot).append(_unpack(entry))
			_:
				var data: Dictionary = DB.ITEMS[entry.id]
				match data.kind:
					"vest": set_vest(data.index, entry.layers)
					"helmet": _equip_helmet(entry)
					"kit", "repair": quick[_quick_index(slot)] = _unpack(entry)
	_count_stock()
	_mount(guns.primary, guns.secondary, items[0].active)
	items.assign(previous)
	message = "已換回全套裝備，原有裝備留在地上"
	return true
