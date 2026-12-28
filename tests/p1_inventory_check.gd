extends SceneTree

const Inventory := preload("res://loadout/inventory.gd")
const DB := preload("res://loadout/loadout_db.gd")
var count := 0
var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	count += 1
	if not ok:
		failures.append(what)
		push_error(what)

func _initialize() -> void:
	check_guns()
	check_rigs()
	check_augmented()
	check_modern_vest()
	check_helmets()
	check_quick()
	check_launcher()
	print("P1 INVENTORY CHECK  ", count - failures.size(), "/", count, " failures ", failures)
	quit(int(not failures.is_empty()))

func check_guns() -> void:
	var inv := Inventory.new()
	inv.setup()
	check(inv.quick.size() == 4 and inv.stock.medkit == 2 and inv.stock.smoke == 2, "Legal starting tactical kit")
	for id in ["light", "medium", "heavy", "shotgun", "launcher"]:
		check(DB.ITEMS["ammo_" + id].stack == {"light":64,"medium":30,"heavy":25,"shotgun":10,"launcher":1}[id], id + " stack")
	check(inv.reserve_count(0) == 30 and inv.reserve_count(1) == 30 and inv.reserve_count(3) == 0, "Reserves pooled by calibre")
	inv.ammo[0] = 1
	check(inv.equip_item([DB.weapon(0, 3)], 0, "secondary") and inv.magazine("primary") == 1 and inv.ammo[0] == 3, "Same gun type, two independent clips")
	check(inv.reload_weapon() == 2 and inv.reserve_count(1) == 28, "Reload spends only missing rounds")
	check(inv.select_slot("primary") and inv.ammo[0] == 1 and inv.magazine("secondary") == 5, "Switch restores the original clip")
	inv.swap_slots("primary", "secondary")
	var body := inv.death_bag()
	inv.recruit(RandomNumberGenerator.new())
	check(inv.quick.size() == 1 and inv.quick[0].id in ["grenade", "molotov", "flash", "smoke"] and inv.reserve_count(0) == 10, "Recruit receives real reserves and a throwable")
	check(inv.recover(body) and inv.active_slot == "secondary" and inv.magazine("primary") == 5 and inv.ammo[0] == 1 and inv.reserve_count(0) == 28, "Recover both magazines, ammo and active slot once")
	check(inv.trial_gun("secondary", 10) and inv.trial_gun("primary", 11) and not inv.trial_gun("primary", 12), "P1 selection excludes rare P3 gun")
	inv.pack.clear()
	inv.ammo[11] = 0
	inv.change_rig("rig_combat_t3")
	inv.take([DB.item("ammo_medium", 8)], 0)
	inv.take([DB.item("ammo_medium", 2)], 0, true)
	check(inv.reload_weapon() == 8 and inv.reserve_count(11) == 0 and inv.safe[0].count == 2, "Reload spends real pocket ammo, never insured rounds")
	inv.setup(6)
	inv.ammo[6] = 3
	check(inv.select_slot("secondary") and inv.ammo[6] == 8 and inv.magazine("primary") == 3, "P08 can occupy either slot independently")
	var revision := inv.weapon_revision
	check(inv.stow_item("primary", inv.pack, -1) and inv.weapon_revision == revision and inv.ammo[6] == 8, "Stowing inactive weapon preserves current handling")
	check(inv.use(inv.pack, inv.pack.size()-1) and inv.primary == 6 and inv.ammo[6] == 3 and inv.magazine("secondary") == 8, "Quick equip into empty primary")

func check_rigs() -> void:
	for id in DB.RIGS:
		var inv := Inventory.new()
		var layout: Dictionary = DB.RIGS[id]
		check(inv.change_rig(id) and inv.quick.size() == layout.quick_slots, "Quick capacity " + id)
		check(inv.set_vest(3) == (id in ["rig_combat_t2", "rig_combat_t3"]) and inv.set_vest(4) == (id == "rig_combat_t3"), "Heavy and modern restrictions " + id)
	var bag := Inventory.new()
	bag.change_rig("rig_mobility_t3")
	check(is_equal_approx(bag.speed_mult(), .96) and is_equal_approx(bag.speed_mult(true), .96 * 1.16), "Mobility only buffs running")

func check_augmented() -> void:
	for i in 3:
		var bag := Inventory.new()
		bag.change_rig("rig_looter_t%d" % (i+1))
		check(bag.pack_capacity() == [8,11,14][i] and bag.augmented_capacity() == i+2 and bag.ammo_capacity() == 0,
			"Looter capacity T%d" % (i+1))
		check(bag.take([DB.item("officer_watch", i+3)], 0) and bag.augmented_slots.size() == i+2
			and bag.pack == [DB.item("officer_watch")], "Looter fills special slots first, overflow goes to pack")
		check(bag.take([DB.item("armor_repair_kit")], 0) and bag.pack.back().id == "armor_repair_kit"
			and not bag.move_item(bag.augmented_slots, 0, bag.pack, 1), "Reverse swap cannot put a valuable repair kit in loot storage")
		check(bag.take(bag.augmented_slots, 0, true) and bag.take(bag.safe, 0) and bag.augmented_slots.size() == i+2,
			"Withdrawing insured loot fills an available special slot")
		var body := bag.death_bag()
		bag.recruit(RandomNumberGenerator.new())
		check(bag.augmented_slots.is_empty() and bag.recover(body) and bag.augmented_slots.size() == i+2
			and bag.pack.size() == 2, "Loot pockets survive death and recovery")
		bag.change_rig("rig_tactical_t%d" % (i+1))
		var slots: int = [1,2,4][i]
		check(bag.pack_capacity() == i+6 and bag.augmented_capacity() == slots and bag.augmented_slots == [DB.item("armor_repair_kit")]
			and bag.pack.size() == i+3, "Changing rig repacks only compatible items")
		bag.augmented_slots.clear()
		bag.pack.clear()
		bag.trial_kit(0, "molotov")
		bag.take([DB.item("molotov", slots*2+1)], 0)
		bag.consume_kit("molotov")
		check(bag.stock.molotov == 1 and bag.augmented_slots.size() == slots, "Refill waits for empty quick slot")
		for j in slots:
			bag.consume_kit("molotov")
			check(bag.stock.molotov == 2 and bag.augmented_slots.size() == slots-j-1 and bag.pack == [DB.item("molotov")],
				"Tactical T%d uses a real special stack before ordinary stock" % (i+1))
			bag.consume_kit("molotov")
		bag.consume_kit("molotov")
		check(bag.stock.molotov == 1 and bag.pack.is_empty(), "Ordinary stock supplies the next refill")
		bag.consume_kit("molotov")
		check(bag.stock.molotov == 0 and not bag.consume_kit("molotov"), "No free throw after exhausting both stores")
	var inv := Inventory.new()
	inv.change_rig("rig_tactical_t1")
	inv.take([DB.item("officer_watch", 6)], 0)
	inv.take([DB.item("flash", 2)], 0)
	var full := inv.death_bag()
	check(not inv.change_rig("rig_recon_t1") and inv.death_bag() == full, "Failed repack leaves all pockets intact")
	check(not inv.move_item(inv.pack, 0, inv.augmented_slots, 0) and inv.death_bag() == full,
		"Tactical storage rejects valuables even on a direct swap")
	var invalid := full.duplicate(true)
	invalid[0].id = "rig_looter_t1"
	check(not inv.recover(invalid) and inv.death_bag() == full, "An incompatible pocket cannot corrupt recovery")
	check(inv.equip_item(inv.augmented_slots, 0, "quick0") and inv.augmented_slots == [DB.item("medkit", 2)]
		and inv.stock.flash == 2 and inv.stock.medkit == 0, "Swap directly into a tactical pocket with a full pack")
	check(inv.stow_item("quick0", inv.augmented_slots, 0) and inv.stock.medkit == 2, "Reverse quick swap returns to the same pocket")
	check(inv.change_rig("rig_recon_t2") and inv.augmented_slots.is_empty() and inv.pack.size() == 7,
		"Passive rig moves reserved stock into the pack")
	check(inv.recover(full) and inv.augmented_slots == [DB.item("flash", 2)], "Tactical corpse preserves special stacks")

func check_modern_vest() -> void:
	var bag := Inventory.new()
	bag.change_rig("rig_combat_t3")
	bag.take([DB.item("officer_watch", 6)], 0)
	check(bag.set_vest(4) and bag.pack_capacity() == 6 and bag.ammo_capacity() == 3, "X takes two ordinary slots only")
	check(bag.take([DB.item("ammo_medium", 90)], 0) and bag.ammo_slots.size() == 3, "Full backpack still accepts three ammo stacks")
	check(not bag.change_rig("rig_combat_t2") and bag.layers == 4 and is_equal_approx(bag.speed_mult(), 0.90), "Modern vest keeps its own ID and compatibility")
	bag.absorb(4)
	var body := bag.death_bag()
	var extra := [DB.item("medkit")]
	check(not bag.take(extra, 0) and not bag.move_item(extra, 0, bag.pack, -1) and not bag.equip_item(extra, 0, "quick1")
		and extra == [DB.item("medkit")] and bag.death_bag() == body, "Broken X still reserves space on pickup, drag and direct swap")
	bag.recruit(RandomNumberGenerator.new())
	var recruit := bag.death_bag()
	var oversized := body.duplicate(true)
	oversized.append(DB.item("officer_watch").merged({"slot": "pack"}))
	oversized[0].size_before = oversized.size()
	check(not bag.recover(oversized) and bag.death_bag() == recruit and oversized.size() == body.size()+1, "Reject oversized recovery before replacing either kit")
	check(bag.recover(body) and body == recruit and bag.broken() and bag.pack_capacity() == 6 and bag.pack.size() == 6
		and bag.ammo_slots.size() == 3 and bag.reserve_count(0) == 90, "Corpse restores exact X layout, damage and ammunition")
	check(bag.stow_item("vest", bag.pack, -1) and bag.pack_capacity() == 8 and bag.pack.size() == 7 and bag.pack[6].layers == 0, "Removing X frees space for the vest itself")
	check(bag.use(bag.pack, 6) and bag.broken() and bag.pack.size() == 6, "Equipping X from the seventh slot frees that slot first")
	var heavy := [DB.item("vest_t3_heavy")]
	check(bag.equip_item(heavy, 0, "vest") and heavy.is_empty() and bag.pack.size() == 7 and bag.layers == 4
		and is_equal_approx(bag.speed_mult(), 0.86), "External heavy vest makes room for the worn X")
	var before := bag.death_bag()
	check(not bag.set_vest(4) and not bag.stow_item("vest", bag.pack, 6) and bag.death_bag() == before, "Over-capacity trial and reverse drag preserve the old equipment")
	bag.take([DB.item("officer_watch")], 0)
	before = bag.death_bag()
	check(not bag.stow_item("vest", bag.pack, -1) and bag.death_bag() == before, "A full eight-slot bag cannot swallow the worn heavy vest")

func check_helmets() -> void:
	var rng := RandomNumberGenerator.new()
	for tier in [0, 1, 2]:
		var inv := Inventory.new()
		inv.helmet = tier
		var id: String = DB.HELMETS[tier].id
		check(inv.helmet_layers == tier and DB.item(id).helmet_layers == tier, "Fresh " + id)
		if not tier:
			check(inv.worn_item("helmet").is_empty() and not inv.enemy_loot(rng).has(DB.item(id)), "No empty helmet drop")
			continue
		for left in tier:
			inv.helmet_layers = left
			var loot := inv.enemy_loot(rng)
			var helmet := inv.worn_item("helmet")
			var player := Inventory.new()
			check(helmet.id == id and helmet.helmet_layers == left and loot.has(helmet), "AI drops the worn shell " + id)
			check(player.take(loot, loot.find(helmet)) and player.use(player.pack, 0) and player.worn_item("helmet") == helmet,
				"Pickup and quick equip keep damage")
			check(player.stow_item("helmet", player.pack, -1) and player.helmet_layers == 0
				and player.use(player.pack, 1) and player.worn_item("helmet") == helmet, "Stowing cannot restore durability")
			var bag := player.death_bag()
			player.recruit(rng)
			check(player.helmet_layers == 0 and player.recover(bag) and player.worn_item("helmet") == helmet,
				"Personal bag distinguishes the equipped helmet from the spare")

func check_quick() -> void:
	var inv := Inventory.new()
	inv.setup()
	inv.take([DB.item("molotov", 2)], 0)
	check(not inv.consume_kit("molotov") and inv.stock.molotov == 0, "Reserved kit cannot fire until placed in quick use")
	inv.trial_kit(2, "")
	check(inv.use(inv.augmented_slots, 0) and inv.stock.molotov == 2 and inv.augmented_slots.is_empty(), "Use a pocket kit in an empty quick slot")
	inv.trial_kit(2, "armor_repair_kit")
	inv.set_vest(1, 0)
	inv.take([DB.item("armor_repair_kit")], 0)
	inv.repair()
	inv.tick(2)
	check(inv.layers == 1 and inv.stock.armor_repair_kit == 1 and inv.augmented_slots.is_empty(), "Repair also refills from tactical pockets")
	inv.change_rig("rig_combat_t3")
	inv.trial_kit(0, "armor_repair_kit")
	for tier in [1, 2, 3, 4]:
		inv.set_vest(tier, 0)
		inv.trial_kit(0, "armor_repair_kit")
		inv.on_hit()
		inv.tick(4.99)
		check(not inv.repair(), "Damage cooldown")
		inv.tick(0.02)
		check(inv.repair(), "Start repair")
		inv.tick(1.99)
		inv.on_hit()
		check(inv.layers == 0 and inv.stock.armor_repair_kit == 1 and inv.repair_time == 0, "Hit interrupts without consuming the kit")
		inv.tick(5)
		inv.repair()
		inv.tick(2)
		check(inv.layers == (1 if tier in [1,4] else 2) and inv.stock.armor_repair_kit == 0, "Timed repair value for " + DB.VESTS[tier].id)

func check_launcher() -> void:
	var inv := Inventory.new()
	inv.change_rig("rig_tactical_t2")
	inv.take([DB.item("faust", 4)], 0)
	check(inv.augmented_slots.size() == 2 and inv.launcher_total() == 4 and not inv.take([DB.item("at3_disp")], 0),
		"Tactical reserves count towards the four-round limit")
	check(inv.equip_item(inv.augmented_slots, 0, "quick0") and inv.move_item(inv.augmented_slots, 1, inv.pack, -1)
		and inv.launcher_total() == 4, "Moving held rockets between pockets never counts them twice")
	inv = Inventory.new()
	inv.change_rig("rig_combat_t3")
	for id in ["ammo_launcher", "faust", "at3_disp"]:
		check(not inv.take([DB.item(id)], 0, true) and not inv.move_item([DB.item(id)], 0, inv.ammo_slots, -1), "No safe or pocket " + id)
	inv.trial_kit(1, "faust")
	inv.take([DB.item("at3_disp")], 0)
	inv.take([DB.item("ammo_launcher")], 0)
	check(inv.launcher_total() == 4 and not inv.take([DB.item("ammo_launcher")], 0) and not inv.trial_kit(0, "at3_disp"), "Combined sealed volley cap including quick slots")
	check(inv.stow_item("quick1", inv.pack, -1) and inv.launcher_total() == 4 and inv.ammo_slots.is_empty(), "Internal move at cap never double-counts ammunition")
	check(not inv.equip_item([DB.item("faust")], 0, "quick1") and inv.launcher_total() == 4, "Direct loot-to-quick equip cannot bypass cap")
	inv.equip_item(inv.pack, inv.pack.size()-1, "quick1")
	inv.consume_kit("faust")
	var pair := [DB.item("faust", 2)]
	check(not inv.take(pair, 0) and pair[0].count == 2, "Full-stack pickup still requires two free rounds")
	check(inv.equip_item(pair, 0, "quick1") and inv.stock.faust == 2 and pair[0].count == 1 and inv.launcher_total() == 4, "Quick merge counts only the incoming round")
	inv.consume_kit("faust")
	inv.stow_item("quick1", inv.pack, -1)
	pair = [DB.item("faust", 2)]
	check(inv.move_item(pair, 0, inv.pack, inv.pack.size()-1) and inv.pack.back().count == 2 and pair[0].count == 1 and inv.launcher_total() == 4, "Pack merge counts only the incoming round")
