extends "res://tests/range_check.gd"

const Inventory := preload("res://loadout/inventory.gd")
const DB := preload("res://loadout/loadout_db.gd")
var intact_fabric: Color

func check_slots() -> void:
	for id in DB.RIGS:
		var inv := Inventory.new()
		var rig: Dictionary = DB.RIGS[id]
		inv.trial_kit(1, "")
		inv.change_rig(id)
		for i in rig.slots:
			inv.take([DB.item("helmet_t1")], 0)
		var extra := [DB.item("helmet_t1")]
		expect(inv.pack.size() == rig.slots and not inv.take(extra, 0) and extra.size() == 1, "Pack limit " + id)
		var sample: String = {"loot": "officer_watch", "kit": "armor_repair_kit"}.get(rig.special, "ammo_medium")
		var stack := DB.item(sample, DB.ITEMS[sample].get("stack", 1))
		for i in rig.augmented:
			inv.take([stack], 0)
		expect(inv.augmented_slots.size() == rig.augmented and not inv.take([stack], 0), "Augmented limit " + id)
		extra = [DB.item("secret_files")]
		for i in rig.safe:
			inv.take([DB.item("codebook")], 0, true)
		expect(inv.safe.size() == rig.safe and not inv.take(extra, 0, true), "Safe limit " + id)
	var bag := Inventory.new()
	var weapon := DB.weapon(0, 5)
	for item in [weapon, DB.item("vest_t2"), DB.item("helmet_t1"), DB.item("rig_combat_t3"), DB.item("deploy_pack")]:
		var source := [item]
		expect(not bag.take(source, 0, true) and source == [item] and bag.safe.is_empty(), "Reject " + item.id)
	bag.pack.append(weapon)
	bag.safe.append(DB.item("medkit"))
	expect(not bag.change_rig("rig_combat_t1") and bag.safe.size() == 1, "Cannot downsize below insured slots")
	expect(not bag.move_item(bag.safe, 0, bag.pack, 0) and bag.pack[0] == weapon, "Reverse swap cannot bypass insurance")
	var partial := Inventory.new().death_bag()
	var meds := partial.find_custom(func(item): return item.id == "medkit")
	expect(bag.move_item(partial, meds, bag.safe, 0) and partial[meds].count == 1
		and not bag.recover(partial), "A partial stack transfer breaks the recovery seal")
	bag.safe.clear()
	bag.change_rig("rig_combat_t1")
	expect(not bag.move_item(bag.pack, 0, bag.augmented_slots, -1), "Dedicated ammunition cells reject weapons")

func check_vests() -> void:
	var inv := Inventory.new()
	inv.change_rig("rig_combat_t3")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1939
	for i in DB.VESTS.size():
		var layers: int = [0, 1, 3, 4, 4][i]
		var id: String = DB.VESTS[i].id
		expect(inv.set_vest(i) and inv.layers == layers and not inv.broken(), "Fresh " + id)
		expect(is_equal_approx(inv.speed_mult(), [1.0, 0.96, 0.90, 0.86, 0.90][i]), "Speed " + id)
		var drops := inv.enemy_loot(rng).filter(func(item): return item.id.begins_with("vest_"))
		expect(drops.is_empty() if i == 0 else drops.size() == 1 and drops[0].id == id and drops[0].layers == layers - 1, "AI drop " + id)
		inv.absorb(4)
		expect(not inv.absorb(1) and inv.broken() == (i != 0), "Only worn, spent vests show !")
	var spent := inv.enemy_loot(rng).filter(func(item): return item.id == "vest_t3_modern")
	expect(spent.size() == 1 and spent[0].layers == 0, "AI drops never restore armour")

func check_gear_art(ui) -> void:
	var sprites := {}
	for id in DB.RIGS.keys() + ["vest_t1", "vest_t2", "vest_t3_heavy", "vest_t3_modern"]:
		var texture: Texture2D = ui._textures.get(ui._art(DB.item(id)))
		expect(texture != null and texture.get_size() == Vector2(128, 128), "128×128 gear artwork " + id)
		if texture:
			sprites[texture] = id
	expect(sprites.size() == 20, "Four vests and sixteen augments each have their own sprite")
	var heavy := DB.item("vest_t3_heavy")
	var modern := DB.item("vest_t3_modern")
	expect(DB.ITEMS[modern.id].tier == 3 and DB.ITEMS[heavy.id].tier == 3
		and ui._rarity(modern) != ui._rarity(heavy), "X and H use distinct colours within T3")
	for route in ["combat", "looter", "tactical", "recon", "mobility"]:
		var colours := {}
		for tier in [1, 2, 3]:
			var item := DB.item("rig_%s_t%d" % [route, tier])
			colours[ui._rarity(item)] = tier
		expect(colours.size() == 3, "Three distinct tier colours for " + route)

func capture(label: String) -> void:
	await frames(3)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var path := "res://.godot/loadout-%s.png" % label
		var image := root.get_texture().get_image()
		expect(image.save_png(path) == OK, "Save " + path)
		if label.begins_with("helmet-"):
			var helmet: Rect2 = game.loadout_ui.hud_helmet_rect()
			var screen := root.get_final_transform()
			var ink := image.get_pixelv(Vector2i(screen * (helmet.end - Vector2(13, 11))))
			expect((ink.r > .70 and ink.g < .35) == (label == "helmet-broken"), "Only broken helmets show ! " + label)
			if label != "helmet-none":
				var left: int = game.field.me.helmet_layers
				for i in 2:
					var bar := screen * (helmet.end + Vector2(7+17*i, -19))
					expect((image.get_pixelv(Vector2i(bar)).v > .7) == (i < left), "Helmet segment %d " % i + label)
				for i in 2-left:
					var hole: Vector2 = screen * (helmet.position + helmet.size * game.loadout_ui.HELMET_HOLES[i])
					expect(image.get_pixelv(Vector2i(hole)).v < .15, "Helmet impact %d " % i + label)
		if label.begins_with("ui-") or label == "trial-vest":
			path = "res://.godot/loadout-%s-%d.png" % [label, image.get_width()]
			expect(image.save_png(path) == OK, "Save " + path)
		if label.begins_with("hud-"):
			var vest: Rect2 = game.loadout_ui.hud_vest_rect()
			var badge := root.get_final_transform() * (vest.end - Vector2(17, 16))
			var ink := image.get_pixelv(Vector2i(badge))
			expect((ink.r > 0.70 and ink.g < 0.35) == (label == "hud-broken"), "Red badge " + label)
			var cloth := image.get_pixelv(Vector2i(root.get_final_transform() * (vest.position + Vector2(30, 14))))
			if label == "hud-full":
				intact_fabric = cloth
			else:
				expect(cloth == intact_fabric, "Impacts leave fabric colour unchanged")
				var holes := 4 if label == "hud-broken" else 2
				for i in holes:
					var hole: Vector2 = root.get_final_transform() * (vest.position + game.loadout_ui.HOLES[i] * vest.size)
					expect(image.get_pixelv(Vector2i(hole)).v < .15, "Visible impact %d on %s" % [i+1, label])

func mouse_button(pos: Vector2, held: bool, button := MOUSE_BUTTON_LEFT, twice := false, ctrl := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_final_transform() * pos
	event.button_index = button
	event.pressed = held
	event.double_click = twice and held
	event.ctrl_pressed = ctrl
	Input.parse_input_event(event)
	Input.flush_buffered_events()

# Read the hit regions produced by the last redraw. Each action clears them,
# so wait for the next draw before the caller looks up another target.
func target(source, cell := -1) -> Vector2:
	var ui = game.loadout_ui
	for rect: Rect2 in ui._targets:
		var data: Dictionary = ui._targets[rect]
		if source is String:
			if data.get("slot", "") == source:
				return rect.get_center()
		elif is_same(data.get("source"), source) and data.cell == cell:
			return rect.get_center()
	expect(false, "Missing slot %s / cell %d" % [source, cell])
	return Vector2.ZERO

func button_rect(method: StringName, args: Array = []) -> Rect2:
	var ui = game.loadout_ui
	for rect: Rect2 in ui._buttons:
		var action: Callable = ui._buttons[rect]
		if action.get_method() == method and action.get_bound_arguments() == args:
			return rect
	expect(false, "Missing button %s %s" % [method, args])
	return Rect2()

func check_layout(ui, inv: Inventory) -> void:
	var screen := Rect2(Vector2.ZERO, ui.size)
	var seen := []
	var cells := 0
	var visible_items := 0
	var augmented := 0
	for rect: Rect2 in ui._targets:
		var data: Dictionary = ui._targets[rect]
		if is_same(data.get("source"), inv.pack):
			cells += 1
			if data.index >= 0:
				visible_items += 1
		elif is_same(data.get("source"), inv.augmented_slots):
			augmented += 1
			expect(rect.end.y < ui._safe_rect.position.y, "Augmented cell stays above insurance")
		for other: Rect2 in seen:
			if other.intersects(rect):
				expect(false, "Overlapping slots %s and %s" % [rect, other])
		seen.append(rect)
	expect(cells == inv.pack_capacity() and augmented == inv.augmented_capacity(), "Only usable pack and augmented cells accept drops")
	expect(visible_items == inv.pack.size(), "All packed items remain reachable after layout changes")
	seen.append_array(ui._buttons.keys())
	expect(seen.all(func(r): return screen.encloses(r)), "All slots and buttons fit the viewport")
	var rig := target("rig")
	var vest := target("vest")
	var helmet := target("helmet")
	var first := target(inv.pack, 0)
	var last := target(inv.pack, 3)
	var quick := target("quick0")
	expect(rig.x < vest.x and vest.x < helmet.x and rig.y == vest.y and vest.y == helmet.y
		and vest.y < target("primary").y and target("primary").y < target("secondary").y, "Three gear cards above stacked guns")
	expect(helmet.x < first.x and first.y == last.y and first.x == target(inv.pack, 4).x and first.y < target(inv.pack, 4).y
		and last.x < quick.x and last.x < ui._safe_rect.position.x and quick.y < ui._safe_rect.position.y,
		"Four-wide backpack between equipment and quick / augmented / safe")
	if inv.quick.size() == 4:
		expect(quick.y == target("quick1").y and quick.y == target("quick2").y and quick.y < target("quick3").y
			and quick.x == target("quick3").x, "Fourth tactical slot wraps below the first")
	if augmented >= 3:
		var left := target(inv.augmented_slots, 0)
		var middle := target(inv.augmented_slots, 1)
		var right := target(inv.augmented_slots, 2)
		expect(last.x < left.x and left.x < middle.x and middle.x < right.x and left.y == middle.y and middle.y == right.y
			and quick.y < middle.y and middle.y < ui._safe_rect.position.y, "Augmented row sits between quick use and insurance")
		if augmented == 4:
			var fourth := target(inv.augmented_slots, 3)
			expect(fourth.x == left.x and fourth.y > left.y, "Fourth augmented cell wraps below the first")
	elif DB.RIGS[inv.rig].special == "":
		expect(augmented == 0 and inv.augmented_slots.is_empty(), "Passive card has no storage or drop targets")
	if ui.loot:
		expect(ui._safe_rect.end.x < target(ui.loot.items, 0).x, "Loot occupies a separate fourth column")
		expect(button_rect("_collect", [true]).end.x <= button_rect("_collect").position.x, "Loot actions sit side by side")

func click_panel(pos: Vector2, button := MOUSE_BUTTON_LEFT, twice := false, ctrl := false) -> void:
	mouse_button(pos, true, button, twice, ctrl)
	mouse_button(pos, false, button)
	await frames(3)

func drag(from: Vector2, to: Vector2) -> void:
	mouse_button(from, true)
	aim_screen(to)
	await frames(2)
	mouse_button(to, false)
	await frames(3)

func check_controls(ui, inv: Inventory) -> void:
	await frames(2)
	var spare := target(inv.pack, 0)
	var safe := target(inv.safe, 1)
	var helmet := target("helmet")
	var first := target(inv.pack, 1)
	var far := target(inv.pack, inv.pack_capacity()-1)
	var rifle := target("primary")
	var outside := Vector2(ui.origin().x * .5, spare.y)
	var before := inv.pack.duplicate(true)
	await click_panel(spare)
	expect(ui._selected.has_point(spare) and inv.helmet == 2 and inv.pack == before, "Click selects without equipping")
	mouse_button(spare, true)
	aim_screen(spare + Vector2(4, 0))
	expect(not ui._dragging, "Small hand motion is a click")
	aim_screen(helmet)
	await frames(2)
	expect(ui._dragging and inv.helmet == 2 and inv.pack == before, "Dragging stays provisional until release")
	await capture("ui-drag")
	mouse_button(helmet, false)
	await frames(2)
	expect(inv.helmet == 1 and inv.helmet_layers == 1 and inv.pack[0].id == "helmet_t2"
		and inv.pack[0].helmet_layers == 0, "Release on helmet slot stores the broken helmet")
	await click_panel(spare, MOUSE_BUTTON_LEFT, false, true)
	expect(inv.helmet == 2 and inv.helmet_layers == 0 and inv.pack == before, "Ctrl-click preserves broken helmet")
	await drag(spare, safe)
	expect(ui._error and inv.pack == before and inv.safe.size() == 1, "Safe rejects a dragged helmet")
	await drag(rifle, safe)
	expect(ui._error and inv.primary == 0 and inv.safe.size() == 1, "Safe rejects the equipped weapon")
	await drag(target("vest"), ui._safe_rect.position + Vector2(24, 23))
	expect(ui._error and inv.vest == 1 and inv.layers == 1, "Safe lock rejects the equipped vest")
	var quick := target("quick0")
	await drag(first, quick)
	expect(inv.stock.armor_repair_kit == 1 and inv.pack.size() == 7, "Drag a kit onto an empty quick slot")
	await drag(quick, first)
	expect(inv.stock.armor_repair_kit == 0 and inv.pack.size() == 8, "Returning a kit to the pack clears usable stock")
	await drag(first, safe)
	expect(inv.safe.size() == 2 and inv.safe[1].id == "armor_repair_kit", "Drag repair kit into insurance")
	await drag(safe, far)
	expect(inv.safe.size() == 1 and ui._target_at_mouse().item.id == "armor_repair_kit", "Drop in a specific distant cell")
	await drag(far, spare)
	expect(ui._target_at_mouse().item.id == "armor_repair_kit", "Occupied pack cells swap")
	await drag(far, first)
	expect(ui._target_at_mouse().item.id == "helmet_t1", "Move to an empty cell in the same pack")
	await drag(first, outside)
	expect(inv.pack.size() == 7 and game.field.nearby_loot().items.has(DB.item("helmet_t1")), "Release outside drops to ground")
	var plain := [DB.item("grenade"), DB.item("vest_t1"), DB.item("helmet_t1")]
	plain[1].layers = 0
	ui.loot.items.assign([DB.weapon(0, 1)] + plain)
	inv.ammo[0] = 2
	game.reload()
	await frames(3)
	var crate := target(ui.loot.items, 0)
	await click_panel(crate)
	expect(game.reload_time > 0 and ui.loot.items.size() == 4, "Single click does not take loot or cancel reload")
	await drag(crate, rifle)
	expect(game.reload_time == 0 and game.ammo[0] == 1 and game.spare_rounds() == 60 and inv.pack.back().ammo == 2,
		"Replacing a gun with the same model cancels its pending reload")
	var high := ["officer_watch", "secret_files", "codebook", "radio_parts", "ruby_medal", "armor_repair_kit"]
	for id in high:
		ui.loot.items.append(DB.item(id))
	await frames(2)
	var valuables := button_rect("_collect", [true]).get_center()
	await click_panel(valuables)
	expect(inv.pack.size() == 11 and inv.augmented_slots.size() == 3 and ui.loot.items == plain
		and inv.augmented_slots.all(func(item): return DB.ITEMS[item.id].kind == "loot")
		and inv.pack.back().id in high, "Valuables fills loot cells and takes exactly six tagged items, leaving ordinary gear and broken armour")
	ui.loot.items.append(DB.item("officer_watch"))
	await frames(2)
	await click_panel(button_rect("_collect", [true]).get_center())
	expect(ui._error and inv.pack.size() == 11 and ui.loot.items.size() == 4, "Valuable collection stops at capacity")
	await drag(target(inv.augmented_slots, 2), safe)
	ui.loot.items.append(DB.item("armor_repair_kit"))
	await frames(2)
	await click_panel(button_rect("_collect", [true]).get_center())
	expect(inv.pack.size() == 11 and inv.safe.size() == 2 and inv.augmented_slots.has(DB.item("officer_watch"))
		and ui.loot.items == plain + [DB.item("armor_repair_kit")], "A full pack cannot prevent loot-only pickup into a free dedicated cell")
	await drag(spare, outside)
	expect(not ui._error and inv.pack.size() == 10 and game.shots == 0, "No firing through drag or quick transfer")
	await choose("rig", "rig_looter_t3", 16)
	expect(inv.augmented_slots.size() == 4 and inv.pack_capacity() == 14, "Looter T3 moves carried loot to the fourth slot")
	check_layout(ui, inv)
	aim_screen(Vector2(10, 10))
	await capture("ui-looter")
	var fourth := target(inv.augmented_slots, 3)
	var tail := target(inv.pack, 13)
	await drag(fourth, tail)
	expect(inv.augmented_slots.size() == 3 and DB.ITEMS[ui._target_at_mouse().item.id].kind == "loot",
		"Drag from the fourth augmented cell to the last pack cell")
	await drag(target(inv.pack, 0), fourth)
	expect(ui._error and inv.augmented_slots.size() == 3, "Loot cell rejects ammunition")
	await drag(tail, fourth)
	expect(inv.augmented_slots.size() == 4 and not ui._error, "Drag loot back to the fourth exclusive cell")

func check_kit_hud() -> void:
	var f = game.field
	var inv: Inventory = f.me.inventory
	inv.trial_kit(0, "")
	inv.trial_kit(2, "")
	f.sync_quick()
	await capture("kits-pair")
	tap(KEY_E)
	expect(f.equipped and f.kit == "grenade", "E skips an empty medkit")
	tap(KEY_Q)
	expect(f.kit == "smoke", "Q skips empty flashbangs")
	tap(KEY_E)
	inv.trial_kit(1, "")
	inv.trial_kit(3, "")
	f.sync_quick()
	tap(KEY_E)
	tap(KEY_Q)
	expect(not f.equipped and f.ready_kit() == "", "No empty offhand can be equipped")
	await capture("kits-empty")
	for i in 4:
		inv.trial_kit(i, DB.KITS[i])
	f.sync_quick()

func choose(slot: String, choice, total: int, shot := "") -> void:
	var ui = game.loadout_ui
	await frames(2)
	if slot in ["rig", "vest", "helmet"]:
		await click_panel(target(slot))
	else:
		await click_panel(button_rect("_open_picker", [slot]).get_center())
	if shot:
		await capture("trial-" + shot)
	var cards := {}
	for rect: Rect2 in ui._buttons:
		var action: Callable = ui._buttons[rect]
		if action.get_method() != &"_select":
			continue
		var args := action.get_bound_arguments()
		if args.size() == 2 and args[0] == slot and not (args[1] is String and args[1].is_empty()):
			cards[args[1]] = rect
	expect(cards.size() == total and ui._menu == slot and cards.has(choice), "Visible choices %d at %s" % [total, slot])
	if cards.size() != total or not cards.has(choice):
		return
	if slot == "rig":
		expect(cards.rig_combat_t1.position.x == cards.rig_combat_t3.position.x
			and cards.rig_combat_t1.position.y == cards.rig_mobility_t1.position.y,
			"Augment columns compare routes, rows compare tiers")
	if slot == "vest":
		expect(cards[4].position.x > cards[3].position.x and cards[4].position.y == cards[0].position.y,
			"Armour silhouettes compare left to right")
	await click_panel(cards[choice].get_center())

func check_routes(ui, inv: Inventory) -> void:
	for i in 3:
		var recon: Dictionary = DB.RIGS["rig_recon_t%d" % (i+1)]
		var mobility: Dictionary = DB.RIGS["rig_mobility_t%d" % (i+1)]
		expect(ui._rig_trait(recon).contains(["−4%", "−7%", "−10%"][i]), "Recon bonus T%d" % (i+1))
		expect(ui._rig_trait(mobility).contains(["+8%", "+12%", "+16%"][i])
			and ui._perk_detail(mobility).contains(["0.98", "0.96", "0.94"][i]), "Mobility bonuses T%d" % (i+1))
	for route in ["recon", "mobility"]:
		var id := "rig_%s_t3" % route
		await choose("rig", id, 16)
		var data: Dictionary = DB.RIGS[id]
		expect(inv.rig == id and inv.augmented_capacity() == 0, "No dedicated slots on " + route)
		if route == "recon":
			expect(ui._perk_detail(data).contains("6 秒"), "Recon card shows exposure duration")
		check_layout(ui, inv)
		aim_screen(Vector2(10, 10))
		await capture("ui-" + route)
	await choose("rig", "rig_tactical_t3", 16)
	expect(ui.opened and ui.loot.is_empty() and inv.rig == "rig_tactical_t3" and inv.quick.size() == 4, "I opens tactical equipment")
	# The two displaced quick stacks follow the route change into Tactical storage.
	await drag(target(inv.augmented_slots, 0), target("quick2"))
	await drag(target(inv.augmented_slots, 1), target("quick3"))
	expect(inv.stock.flash == 2 and inv.stock.smoke == 2 and inv.augmented_slots.is_empty(), "Return displaced stacks to quick use")
	for id in DB.KITS.slice(0, 4):
		inv.take([DB.item(id, 2)], 0)
	await frames(2)
	var fourth := target(inv.augmented_slots, 3)
	await drag(fourth, target(inv.pack, 7))
	expect(inv.augmented_slots.size() == 3 and inv.stock.smoke == 2, "Moving a reserve stack leaves active stock unchanged")
	await drag(target(inv.pack, 7), fourth)
	expect(inv.augmented_slots.size() == 4 and ui._target_at_mouse().item.id == "smoke", "Tactical fourth slot accepts the reserve")
	check_layout(ui, inv)
	aim_screen(Vector2(10, 10))
	await capture("ui-tactical")
	tap(KEY_I)
	tap(KEY_F)
	await frames(8)
	check_layout(ui, inv)
	expect(ui.opened and not ui.loot.is_empty(), "Four quick and four reserve cells fit beside a crate")
	await capture("ui-tactical-crate")
	tap(KEY_F)
	tap(KEY_I)
	for i in 4:
		var id: String = inv.quick[i].id
		inv.consume_kit(id, i)
		inv.consume_kit(id, i)
		expect(inv.stock[id] == 2, "Auto-refill restores a real stack of " + id)
	expect(inv.augmented_slots.is_empty() and inv.pack.size() == 2, "Refill spends all four reserves without duplicating them")

func check_rack(ui, inv: Inventory) -> void:
	await choose("primary", 11, 12, "guns")
	await choose("secondary", 10, 12)
	expect(inv.primary == 11 and inv.secondary == 10 and game.weapon == 10, "StG and Sten fit distinct main slots")
	await click_panel(button_rect("_resupply").get_center())
	expect(game.spare_rounds() == 128 and inv.reserve_count(11) == 30, "Resupply only the active calibre")
	await drag(target("primary"), target("secondary"))
	expect(inv.primary == 10 and inv.secondary == 11 and inv.active_slot == "primary", "Drag swaps guns, preserving selection")
	await click_panel(target("secondary"), MOUSE_BUTTON_LEFT, true)
	expect(inv.active_slot == "secondary" and game.switch_time > 0, "Double-click draws the other weapon")
	await choose("quick0", "faust", 8, "quick")
	await choose("quick1", "at3_disp", 8)
	expect(inv.stock.faust == 2 and inv.stock.at3_disp == 1 and game.weapon == 11, "Disposable rockets use quick slots")
	await drag(target("quick0"), target("quick1"))
	expect(inv.quick[0].id == "at3_disp" and inv.quick[1].id == "faust", "Drag swaps quick slots")
	await choose("vest", 4, 5, "vest")
	expect(ui._error and inv.vest == 1, "Tactical cannot wear modern armour")
	await choose("rig", "rig_combat_t3", 16, "rigs")
	expect(inv.rig == "rig_combat_t3" and inv.ammo_capacity() == 3 and inv.quick.size() == 2, "Combat T3 slots")
	# Leave an item in the last cell. Equipping X must relocate it before locking that cell.
	await drag(target(inv.pack, 1), target(inv.pack, 7))
	expect(ui._target_at_mouse().get("index") == 1, "Use the eighth cell before fitting X")
	await choose("vest", 4, 5)
	expect(inv.vest == 4 and inv.pack_capacity() == 6 and inv.ammo_capacity() == 3 and inv.augmented_slots.size() == 3,
		"Modern vest reserves two ordinary pack cells and preserves three loaded ammo cells")
	check_layout(ui, inv)
	aim_screen(Vector2(10, 10))
	await capture("ui-modern")
	await drag(target(inv.augmented_slots, 2), target(inv.pack, 5))
	expect(inv.augmented_slots.size() == 2 and ui._target_at_mouse().item.id == "ammo_light", "Drag ammunition across columns")
	await drag(target(inv.pack, 5), target(inv.augmented_slots, 2))
	expect(inv.augmented_slots.size() == 3 and ui._target_at_mouse().item.id == "ammo_light", "Third ammo slot remains usable with X")
	var occupied := target(inv.pack, 0)
	var contents := inv.pack.duplicate(true)
	var pitch := target(inv.pack, 5) - target(inv.pack, 4)
	for i in [6, 7]:
		var locked: Vector2 = target(inv.pack, 5) + pitch * (i - 5)
		await drag(occupied, locked)
		expect(ui._target_at_mouse().is_empty() and inv.pack == contents
			and ui._targets.values().any(func(t): return is_same(t.get("source"), inv.pack) and t.cell == 0 and t.index == 0),
			"Purple locked cell %d cannot receive or discard a dragged item" % i)
	await click_panel(target("vest"), MOUSE_BUTTON_LEFT, false, true)
	expect(inv.vest == 0 and inv.pack_capacity() == 8 and inv.pack.back().id == "vest_t3_modern", "Ctrl-click stows X and unlocks both cells")
	await drag(target(inv.pack, contents.size()), target("vest"))
	expect(inv.vest == 4 and inv.pack == contents and inv.pack_capacity() == 6, "Dragged X returns to its slot without item loss")
	tap(KEY_I)
	aim_screen(root.get_visible_rect().get_center() + Vector2(0, -130))
	expect(not ui.opened and DB.VESTS[inv.vest].id == "vest_t3_modern", "X remains equipped on the combat HUD")
	await capture("modern-equipped")
	tap(KEY_I)
	await choose("vest", 3, 5)
	expect(inv.pack_capacity() == 8 and target(inv.pack, 7).x > target(inv.pack, 6).x, "Removing X restores both pack targets")
	await choose("helmet", 2, 3)
	await choose("quick0", "armor_repair_kit", 8)
	expect(inv.layers == 4 and inv.vest == 3 and inv.helmet == 2 and game.shots == 0, "Heavy and helmet fit independently")
	tap(KEY_I)
	tap(KEY_1)
	shoot(true)
	await frames(10)
	shoot(false)
	expect(game.weapon == 10 and game.shots == 0 and game.switch_time > 0, "1 s weapon draw blocks fire")
	await frames(53)
	expect(game.switch_time == 0, "Draw lock expires")
	game.ammo[10] -= 3
	tap(KEY_R)
	await frames(124)
	expect(game.ammo[10] == 32 and game.spare_rounds() == 125 and inv.reserve_count(11) == 30, "R draws three light rounds and leaves medium untouched")

func check_music_controls() -> void:
	var sounds = game.sounds
	var first: String = sounds.music_title()
	tap(KEY_BRACKETLEFT)
	var last: String = sounds.music_title()
	expect(last != first and not game.paused, "Previous song wraps during play")
	tap(KEY_F1)
	var buttons: Array = game.hud.battle_buttons()
	expect(game.paused and buttons.size() == 2, "Pause shows both audition buttons")
	await capture("music-pause")
	await click_panel(buttons[1][1].get_center())
	expect(game.paused and sounds.music_title() == first, "Next song wraps without leaving pause")
	await click_panel(buttons[0][1].get_center())
	expect(game.paused and sounds.music_title() == last, "Previous song works with mouse")
	tap(KEY_BRACKETRIGHT)
	expect(sounds.music_title() == first and game.shots == 0, "Audition shortcuts never fire a weapon")
	tap(KEY_C)
	expect(game.hud.credits and game.hud.battle_buttons().is_empty(), "Credits hide song buttons and hit areas")
	await capture("music-credits")
	tap(KEY_ESCAPE)
	tap(KEY_I)
	tap(KEY_M)
	tap(KEY_BRACKETLEFT)
	expect(game.loadout_ui.opened and sounds.music_muted and game.hud.music_notice().contains(last),
		"The backpack keeps global music controls and shows the new selection")
	tap(KEY_BRACKETRIGHT)
	tap(KEY_M)
	tap(KEY_I)

func check_objective() -> void:
	var battle = game.field
	var ally = battle.fighters[1]
	var enemy = battle.commanders[1]
	var spawn: Vector3 = game.player.position
	for unit in battle.fighters:
		if unit.position.length() < 5:
			unit.position = unit.position.normalized() * 6 if not unit.position.is_zero_approx() else Vector3(6, 0, 0)
	# Sample the actual scoring rule at half time with a 2:1 majority.
	game.player.position = Vector3(-2, 0, 1)
	game.player.reset_physics_interpolation()
	battle.me.position = game.player.position
	ally.position = Vector3(-1, 0, -2.5)
	enemy.position = Vector3(2.5, 0, -1)
	battle._score(7.5)
	var point: Dictionary = game.hud.objective_status()
	expect(point.name != "" and point.allies == 2 and point.enemies == 1 and is_equal_approx(point.progress, 0.5),
		"Village shows the point name, inside counts and 7.5 of 15 seconds")
	aim_screen(root.get_visible_rect().get_center() + Vector2(180, -110))
	game._move_camera(0)
	await capture("village-hud")
	ally.position = Vector3(-10, 0, -3)
	battle._score(0)
	point = game.hud.objective_status()
	expect(point.allies == 1 and point.enemies == 1 and point.progress == 0, "Ties reset the capture HUD immediately")
	game.player.position = spawn
	battle.me.position = spawn
	game.player.reset_physics_interpolation()

func run() -> void:
	check_slots()
	check_vests()
	game = preload("res://range.tscn").instantiate()
	game.pause_on_focus_loss = false
	root.add_child(game)
	current_scene = game
	await frames(5)
	var me = game.field.me
	var inv: Inventory = me.inventory
	var ui = game.loadout_ui
	expect(game.hud.objective_status().is_empty(), "Training has no capture HUD")
	await check_music_controls()
	check_gear_art(ui)
	for icon in ["item_molotov", "bullet_hole", "ui_lock", "ui_crate", "ui_backpack", "ui_corpse", "ui_loot_bag"]:
		expect(ui._textures.has(icon), "Accessory artwork " + icon)
	for id in DB.ITEMS:
		var sample := DB.weapon(0, 5) if id == "weapon" else DB.item(id)
		expect(ui._textures.has(ui._art(sample)), "Item artwork " + id)
		if id.begins_with("ammo_"):
			expect(ui._art(sample) == "item_" + id and ui._textures[ui._art(sample)].get_size() == Vector2(128, 128), "Typed ammo art " + id)
	for gun in ui.GUNS:
		expect(ui._textures.has(gun) and ui._textures[gun].get_size() == Vector2(256, 96), "Weapon art " + gun)
	await check_kit_hud()
	expect(game.field.loot.size() == 2 and inv.layers == 1, "Training starts with two crates and a light vest")
	tap(KEY_I)
	await check_routes(ui, inv)
	tap(KEY_I)
	me.hit(false, false)
	expect(inv.broken() and me.condition == "ready", "Light vest absorbs a normal round")
	game.player.position = game.field.RACK
	tap(KEY_F)
	expect(ui.opened and ui.loot.is_empty(), "Rack opens the three-column equipment view")
	await check_rack(ui, inv)
	game.player.position = game.SPAWN
	game.player.reset_physics_interpolation()
	await capture("hud-full")
	me.hit(true, false)
	expect(me.condition == "stun" and inv.helmet == 2 and inv.helmet_layers == 1, "First headshot damages helmet II")
	await capture("helmet-damaged")
	me.tick(1.81)
	tap(KEY_I)
	await frames(3)
	aim_screen(target("helmet"))
	await capture("ui-helmet-damaged")
	expect(ui._tip.item.helmet_layers == 1, "Hover shows the current helmet instead of a fresh one")
	tap(KEY_I)
	me.hit(true, false)
	expect(me.condition == "down" and inv.helmet == 2 and inv.helmet_layers == 0, "Second headshot breaks helmet II")
	await capture("helmet-broken")
	expect(me.revive() and inv.layers == 4 and inv.helmet_layers == 0, "Revival preserves vest and broken helmet")
	tap(KEY_I)
	await capture("ui-helmet-broken")
	tap(KEY_I)
	me.hit(false, false)
	me.hit(false, false)
	expect(inv.layers == 2, "Two body hits leave two layers")
	await capture("hud-damaged")
	me.hit(false, false, false, 2.0, true)
	expect(me.condition == "ready" and inv.broken(), "Sniper consumes both remaining layers")
	await capture("hud-broken")
	expect(game.field.notice.is_empty(), "The badge is the only broken vest warning")
	me.down(false)
	expect(me.revive() and inv.broken(), "Revival cannot repair gear")
	tap(KEY_I)
	await frames(3)
	await click_panel(button_rect("_repair").get_center())
	expect(ui._error and inv.repair_time == 0, "Hit cooldown prevents premature repair")
	await frames(300)
	await click_panel(button_rect("_repair").get_center())
	expect(inv.repair_time > 0 and inv.broken(), "Repair takes time")
	tap(KEY_I)
	await frames(55)
	await capture("repair-progress")
	await frames(66)
	expect(inv.layers == 2 and not inv.broken() and inv.stock.armor_repair_kit == 0, "Timed heavy repair consumes a quick kit")
	game.field.units[10].hit(false, true, true)
	expect(game.field.notice.contains("+100 EXP") and game.field.exp == 100, "Kill reward still appears as a temporary notification")
	tap(KEY_I)
	await choose("vest", 1, 5)
	await choose("rig", "rig_looter_t2", 16)
	expect(inv.rig == "rig_looter_t2" and inv.layers == 1, "Switch to Looter after fitting light armour")
	tap(KEY_I)
	# Known seven-cell fixture for drag/drop, capacity, physical rounds and recovery.
	inv.trial_gun("secondary", 10)
	inv.trial_gun("primary", 0)
	inv.pack.assign([DB.item("helmet_t1"), DB.item("armor_repair_kit"), DB.item("ammo_medium", 30),
		DB.item("ammo_light", 17), DB.item("molotov"), DB.item("flash"), DB.item("smoke")])
	inv.take([DB.item("officer_watch")], 0, true)
	game.apply_loadout()
	await frames(62)
	tap(KEY_I)
	expect(ui.opened and ui.loot.is_empty() and not paused, "I opens pack and combat continues")
	tap(KEY_ESCAPE)
	expect(not ui.opened and not paused, "Escape closes pack only")
	tap(KEY_F)
	expect(ui.opened and not ui.loot.is_empty() and not ui.loot.corpse, "F opens crate")
	expect(ui._loot_icon() == "ui_crate", "Supply crates keep the wooden crate icon")
	await frames(3)
	check_layout(ui, inv)
	aim_screen(target(ui.loot.items, ui.loot.items.size() - 1))
	await capture("ui-crate")
	expect(ui._tip.get("item", {}).get("id") == "armor_repair_kit", "Hover shows actual crate item")
	await choose("rig", "rig_looter_t3", 16)
	check_layout(ui, inv)
	await drag(target(inv.pack, 0), target(inv.pack, 13))
	expect(ui._target_at_mouse().item.id == "helmet_t1", "Last item in a four-row backpack stays reachable while looting")
	await drag(target(inv.pack, 13), target(inv.pack, 0))
	await choose("rig", "rig_looter_t2", 16)
	var grid := target(ui.loot.items, 0)
	await click_panel(target(inv.pack, 0), MOUSE_BUTTON_RIGHT)
	expect(ui._error and ui._notice == "武器與護甲不可放入保險箱" and inv.safe.size() == 1, "Reject helmet from pack with red feedback")
	await click_panel(grid, MOUSE_BUTTON_RIGHT)
	expect(inv.safe.size() == 2 and inv.safe[1].id == "ammo_medium", "Right click sends ammunition directly to safe")
	await click_panel(target(inv.safe, 1))
	expect(inv.safe.size() == 2 and inv.pack.size() == 7, "Single click only selects insured ammunition")
	await click_panel(target(inv.safe, 1), MOUSE_BUTTON_LEFT, true)
	expect(inv.safe.size() == 1 and inv.pack.size() == 8, "Double click withdraws into bag")
	await check_controls(ui, inv)
	tap(KEY_F)
	expect(not ui.opened, "F closes loot")
	tap(KEY_2)
	game.ammo[10] = 4
	var quick := inv.quick.duplicate(true)
	var pack := inv.pack.duplicate(true)
	var augmented := inv.augmented_slots.duplicate(true)
	inv.take([DB.item("secret_files")], 0, true)
	inv.safe.reverse()
	me._die()
	tap(KEY_SPACE)
	await frames(3)
	expect(me.condition == "ready" and inv.rig == "rig_recruit" and inv.pack == [DB.item("ammo_medium", 10)] and inv.vest == 0
		and inv.helmet == 0 and game.weapon == 0 and inv.secondary == -1, "Respawn as T0 with rifle and two reloads")
	await capture("helmet-none")
	expect(inv.quick.size() == 1 and inv.quick[0].id in ["grenade", "flash", "smoke", "molotov"] and inv.quick[0].count == 1, "One free throwable")
	expect(inv.safe == [DB.item("secret_files"), DB.item("codebook"), DB.item("officer_watch")] and not inv.take([DB.item("codebook")], 0, true),
		"T0 keeps all three insured items but cannot deposit")
	game.field.drop_item(DB.item("radio_parts"))
	tap(KEY_F)
	var watches := (pack + augmented).filter(func(i): return i.id == "officer_watch").size()
	expect(ui.opened and ui.loot.get("corpse", false) and ui.loot.items.filter(func(i): return i.id == "officer_watch").size() == watches, "Personal bag excludes insured watch")
	expect(ui._loot_icon() == "ui_corpse", "Personal gear uses the gold strap bag")
	await frames(3)
	check_layout(ui, inv)
	aim_screen(Vector2(10, 10))
	await capture("ui-recruit")
	var sealed: Array = ui.loot.items.duplicate(true)
	await drag(target(ui.loot.items, 0), target(ui.loot.items, 1))
	expect(ui._error and ui.loot.items == sealed, "Dragging within the corpse cannot split the recovery bundle")
	var insured := target(inv.safe, 0)
	await click_panel(insured, MOUSE_BUTTON_LEFT, true)
	expect(inv.pack.back() == DB.item("secret_files") and inv.safe.size() == 2, "T0 can withdraw the first of three insured items")
	await click_panel(insured, MOUSE_BUTTON_LEFT, true)
	aim_screen(target(inv.safe, 0))
	await frames(2)
	expect(inv.pack.back() == DB.item("codebook") and ui._target_at_mouse().item.id == "officer_watch", "T0 can see the remaining insured item after two withdrawals")
	var restore := button_rect("_recover")
	expect(restore == ui.restore_rect(), "The recovery action matches the visible button")
	aim_screen(restore.get_center())
	await capture("ui-corpse")
	if ui.loot.get("corpse", false):
		await click_panel(restore.get_center())
	await frames(2)
	expect(inv.rig == "rig_looter_t3" and inv.vest == 1 and inv.layers == 1 and inv.helmet == 2
		and inv.helmet_layers == 0, "Recover worn gear including a broken helmet")
	expect(game.weapon == 10 and game.ammo[10] == 4 and game.spare_rounds() == 17 and inv.magazine("primary") == 1, "Recover both guns and live rounds")
	expect(inv.pack == pack and inv.augmented_slots == augmented and inv.quick == quick and inv.safe == [DB.item("officer_watch")],
		"Recover pack, dedicated loot and supplies exactly once")
	expect(ui._loot_icon() == "ui_corpse", "Swapped gear remains in the personal bag")
	if ui.opened:
		tap(KEY_I)
	game.player.position = Vector3(-5, 0, -38)
	key(KEY_D, true)
	await frames(3)
	key(KEY_D, false)
	expect(is_equal_approx(game.player.velocity.length(), 5.4 * game.WeaponData.GUNS[10].speed * 0.96), "Gun and vest speed multiply")
	game.field._burst(me.position + Vector3.UP, "grenade", false)
	expect(me.condition == "ready" and inv.broken(), "Inner frag breaks the worn light armour")
	me._die()
	tap(KEY_SPACE)
	me._die()
	expect(game.field.loot.filter(func(item): return item.personal).size() == 1, "Keep one personal corpse")
	tap(KEY_F9)
	await scene_changed
	game = current_scene
	game.pause_on_focus_loss = false
	game._pause(false)
	tap(KEY_TAB)
	await frames(3)
	tap(KEY_ESCAPE)
	tap(KEY_BRACKETLEFT)
	expect(game.paused and game.sounds.music_title() == "Strength of the Titans", "Battle pause cycles within combat songs")
	await capture("music-combat")
	tap(KEY_ESCAPE)
	await check_objective()
	var enemy = game.field.commanders[1]
	enemy.position = game.player.position + Vector3.RIGHT
	enemy.helmet = 2
	enemy.hit(true, true)
	enemy.hit(false, true, true)
	tap(KEY_F)
	ui = game.loadout_ui
	expect(ui.opened and ui.loot.items.any(func(i): return i.id == "vest_t1" and i.layers == 0), "Village silent kill drops damaged vest")
	expect(ui.loot.items.any(func(i): return i.id == "helmet_t2" and i.helmet_layers == 1), "Village loot keeps headshot damage")
	expect(ui._loot_icon() == "ui_loot_bag", "Enemy gear uses the grey strap bag")
	aim_screen(Vector2(12, 12))
	await capture("ui-enemy")
	check_layout(ui, ui.inv)
	var remaining: float = game.field.remaining
	await frames(3)
	expect(game.field.remaining < remaining, "Village clock runs during search")
	tap(KEY_F)
	game.field.me._die()
	tap(KEY_SPACE)
	tap(KEY_F)
	expect(ui.opened and ui.loot.get("corpse", false) and ui.inv.rig == "rig_recruit", "Village T0 can reach own equipment")
	tap(KEY_F)
	tap(KEY_E)
	await frames(15)
	expect(game.field.equipped and not game.field.throw_blocked, "The recruit can use its only throwable")
	shoot(true)
	shoot(false)
	await frames(3)
	expect(not game.field.equipped and game.field.ready_kit() == "", "Spending the last throwable returns to the gun")
	print("LOADOUT CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
