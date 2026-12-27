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
			inv.take([DB.item("officer_watch")], 0)
		var extra := [DB.item("secret_files")]
		expect(inv.pack.size() == rig.slots and not inv.take(extra, 0) and extra.size() == 1, "Pack limit " + id)
		for i in rig.ammo:
			inv.take([DB.item("ammo_medium", 30)], 0)
		expect(inv.ammo_slots.size() == rig.ammo and not inv.take([DB.item("ammo_medium")], 0), "Ammo limit " + id)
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
	expect(not bag.move_item(bag.pack, 0, bag.ammo_slots, -1), "Dedicated ammunition cells reject weapons")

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

func click_panel(pos: Vector2, button := MOUSE_BUTTON_LEFT, twice := false, ctrl := false) -> void:
	await frames(3)
	mouse_button(pos, true, button, twice, ctrl)
	mouse_button(pos, false, button)

func drag(from: Vector2, to: Vector2) -> void:
	await frames(3)
	mouse_button(from, true)
	aim_screen(to)
	await frames(2)
	mouse_button(to, false)

func check_controls(ui, inv: Inventory) -> void:
	var p: Vector2 = ui.origin()
	var spare := p + Vector2(ui.STEP + 61, 115)
	var crate := spare + Vector2(ui.STEP, 0)
	var safe := p + Vector2(250, 564)
	var helmet := p + Vector2(310, 320)
	var first := spare + Vector2(94, 0)
	var far := spare + Vector2(94, 282)
	var rifle := p + Vector2(144, 166)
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
	expect(inv.helmet == 1 and inv.pack[0].id == "helmet_t2", "Release on helmet slot swaps headgear")
	await click_panel(spare, MOUSE_BUTTON_LEFT, false, true)
	expect(inv.helmet == 2 and inv.pack == before, "Ctrl-click equips immediately")
	await drag(spare, safe)
	expect(ui._error and inv.pack == before and inv.safe.size() == 1, "Safe rejects a dragged helmet")
	await drag(rifle, safe)
	expect(ui._error and inv.primary == 0 and inv.safe.size() == 1, "Safe rejects the equipped weapon")
	await drag(p + Vector2(120, 320), p + Vector2(50, 545))
	expect(ui._error and inv.vest == 1 and inv.layers == 1, "Safe lock rejects the equipped vest")
	var quick := p + Vector2(61, 459)
	await drag(first, quick)
	expect(inv.stock.armor_repair_kit == 1 and inv.pack.size() == 7, "Drag a kit onto an empty quick slot")
	await drag(quick, first)
	expect(inv.stock.armor_repair_kit == 0 and inv.pack.size() == 8, "Returning a kit to the pack clears usable stock")
	await drag(first, safe)
	expect(inv.safe.size() == 2 and inv.safe[1].id == "armor_repair_kit", "Drag repair kit into insurance")
	await drag(safe, far)
	await frames(2)
	expect(inv.safe.size() == 1 and ui._target_at_mouse().item.id == "armor_repair_kit", "Drop in a specific distant cell")
	await drag(far, spare)
	await frames(2)
	expect(ui._target_at_mouse().item.id == "armor_repair_kit", "Occupied pack cells swap")
	await drag(far, first)
	await frames(2)
	expect(ui._target_at_mouse().item.id == "helmet_t1", "Move to an empty cell in the same pack")
	await drag(first, Vector2(10, 340))
	expect(inv.pack.size() == 7 and game.field.nearby_loot().items.has(DB.item("helmet_t1")), "Release outside drops to ground")
	var plain := [DB.item("grenade"), DB.item("vest_t1"), DB.item("helmet_t1")]
	plain[1].layers = 0
	ui.loot.items.assign([DB.weapon(0, 1)] + plain)
	inv.ammo[0] = 2
	game.reload()
	await click_panel(crate)
	expect(game.reload_time > 0 and ui.loot.items.size() == 4, "Single click does not take loot or cancel reload")
	await drag(crate, rifle)
	expect(game.reload_time == 0 and game.ammo[0] == 1 and game.spare_rounds() == 60 and inv.pack.back().ammo == 2,
		"Replacing a gun with the same model cancels its pending reload")
	var high := ["officer_watch", "secret_files", "codebook", "radio_parts", "ruby_medal", "armor_repair_kit"]
	for id in high:
		ui.loot.items.append(DB.item(id))
	var valuables := p + Vector2(2*ui.STEP+95, 589)
	await click_panel(valuables)
	expect(inv.pack.size() == 14 and ui.loot.items == plain, "Valuables takes exactly six tagged items, leaving ordinary gear and broken armour")
	ui.loot.items.append(DB.item("officer_watch"))
	await click_panel(valuables)
	expect(ui._error and inv.pack.size() == 14 and ui.loot.items.size() == 4, "Valuable collection stops at capacity")
	await drag(spare, Vector2(10, 340))
	expect(not ui._error and inv.pack.size() == 13 and game.shots == 0, "No firing through drag or quick transfer")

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

func choose(selector: Vector2, index: int, total: int, shot := "") -> void:
	var ui = game.loadout_ui
	var p: Vector2 = ui.origin()
	await click_panel(p + selector)
	if shot:
		await capture("trial-" + shot)
	else:
		await frames(2)
	var cards: Array[Rect2] = []
	for rect: Rect2 in ui._buttons:
		var args: Array = ui._buttons[rect].get_bound_arguments()
		if args.size() == 2 and args[0] == ui._menu and not (args[1] is String and args[1].is_empty()):
			cards.append(rect)
	expect(cards.size() == total and ui._menu != "", "Visible choices %d at %s" % [total, selector])
	if cards.size() != total:
		return
	if ui._menu == "rig":
		expect(cards[1].position.x == cards[3].position.x and cards[1].position.y == cards[13].position.y,
			"Augment columns compare routes, rows compare tiers")
	if ui._menu == "vest":
		expect(cards[4].position.x > cards[3].position.x and cards[4].position.y == cards[0].position.y,
			"Armour silhouettes compare left to right")
	await click_panel(cards[index].get_center())

func check_rack(ui, inv: Inventory) -> void:
	var p: Vector2 = ui.origin()
	await choose(Vector2(366, 170), 11, 12, "guns")
	await choose(Vector2(366, 240), 10, 12)
	expect(inv.primary == 11 and inv.secondary == 10 and game.weapon == 10, "StG and Sten fit distinct main slots")
	await click_panel(p + Vector2(ui.STEP+162, 590))
	expect(game.spare_rounds() == 128 and inv.reserve_count(11) == 30, "Resupply only the active calibre")
	await drag(p+Vector2(160, 170), p+Vector2(160, 240))
	expect(inv.primary == 10 and inv.secondary == 11 and inv.active_slot == "primary", "Drag swaps guns, preserving selection")
	await click_panel(p + Vector2(159, 240), MOUSE_BUTTON_LEFT, true)
	expect(inv.active_slot == "secondary" and game.switch_time > 0, "Double-click draws the other weapon")
	await choose(Vector2(90,430), 5, 8, "quick")
	await choose(Vector2(184,430), 6, 8)
	expect(inv.stock.faust == 2 and inv.stock.at3_disp == 1 and game.weapon == 11, "Disposable rockets use quick slots")
	await drag(p+Vector2(60,460), p+Vector2(154,460))
	expect(inv.quick[0].id == "at3_disp" and inv.quick[1].id == "faust", "Drag swaps quick slots")
	await choose(Vector2(110, 320), 4, 5, "vest")
	expect(ui._error and inv.vest == 1, "Tactical cannot wear modern armour")
	await choose(Vector2(342, 86), 3, 16, "rigs")
	expect(inv.rig == "rig_combat_t3" and inv.ammo_capacity() == 3 and inv.quick.size() == 2, "Combat T3 slots")
	await choose(Vector2(110, 285), 4, 5)
	expect(inv.vest == 4 and inv.ammo_capacity() == 1 and inv.ammo_slots.size() == 1, "Modern vest consumes two ammo slots")
	aim_screen(Vector2(10, 10))
	await capture("ui-modern")
	tap(KEY_I)
	aim_screen(root.get_visible_rect().get_center() + Vector2(0, -130))
	expect(not ui.opened and DB.VESTS[inv.vest].id == "vest_t3_modern", "X remains equipped on the combat HUD")
	await capture("modern-equipped")
	tap(KEY_I)
	await choose(Vector2(110, 285), 3, 5)
	await choose(Vector2(320, 285), 2, 3)
	await choose(Vector2(90, 436), 7, 8)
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
	me.hit(false, false)
	expect(inv.broken() and me.condition == "ready", "Light vest absorbs a normal round")
	game.player.position = game.field.RACK
	tap(KEY_F)
	expect(ui.opened and ui.loot.is_empty(), "Rack opens the two-column equipment view")
	var panel: Vector2 = ui.origin()
	await check_rack(ui, inv)
	game.player.position = game.SPAWN
	game.player.reset_physics_interpolation()
	await capture("hud-full")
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
	await click_panel(panel + Vector2(210, 308))
	expect(ui._error and inv.repair_time == 0, "Hit cooldown prevents premature repair")
	await frames(300)
	await click_panel(panel + Vector2(210, 308))
	expect(inv.repair_time > 0 and inv.broken(), "Repair takes time")
	tap(KEY_I)
	await frames(55)
	await capture("repair-progress")
	await frames(66)
	expect(inv.layers == 2 and not inv.broken() and inv.stock.armor_repair_kit == 0, "Timed heavy repair consumes a quick kit")
	game.field.units[10].hit(false, true, true)
	expect(game.field.notice.contains("+100 EXP") and game.field.exp == 100, "Kill reward still appears as a temporary notification")
	tap(KEY_I)
	await choose(Vector2(110, 285), 1, 5)
	await choose(Vector2(342, 86), 5, 16)
	expect(inv.rig == "rig_looter_t2" and inv.layers == 1, "Switch to Looter after fitting light armour")
	tap(KEY_I)
	# Known seven-cell fixture for drag/drop, capacity, physical rounds and recovery.
	inv.trial_gun("secondary", 10)
	inv.trial_gun("primary", 0)
	inv.pack.assign([DB.item("helmet_t1"), DB.item("armor_repair_kit"), DB.item("ammo_medium", 30),
		DB.item("ammo_light", 17), DB.item("radio_parts"), DB.item("ruby_medal"), DB.item("smoke")])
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
	var grid: Vector2 = ui.origin() + Vector2(ui.STEP*2+61, 115)
	aim_screen(grid + Vector2(68, 104))
	await capture("ui-crate")
	expect(ui._tip.get("item", {}).get("id") == "armor_repair_kit", "Hover shows actual crate item")
	await click_panel(ui.origin() + Vector2(ui.STEP+61, 115), MOUSE_BUTTON_RIGHT)
	expect(ui._error and ui._notice == "武器與護甲不可放入保險箱" and inv.safe.size() == 1, "Reject helmet from pack with red feedback")
	await click_panel(grid, MOUSE_BUTTON_RIGHT)
	expect(inv.safe.size() == 2 and inv.safe[1].id == "ammo_medium", "Right click sends ammunition directly to safe")
	await click_panel(ui.origin() + Vector2(250, 564))
	expect(inv.safe.size() == 2 and inv.pack.size() == 7, "Single click only selects insured ammunition")
	await click_panel(ui.origin() + Vector2(250, 564), MOUSE_BUTTON_LEFT, true)
	expect(inv.safe.size() == 1 and inv.pack.size() == 8, "Double click withdraws into bag")
	await check_controls(ui, inv)
	tap(KEY_F)
	expect(not ui.opened, "F closes loot")
	tap(KEY_2)
	game.ammo[10] = 4
	var quick := inv.quick.duplicate(true)
	var pack := inv.pack.duplicate(true)
	inv.take([DB.item("codebook")], 0, true)
	inv.safe.reverse()
	me._die()
	tap(KEY_SPACE)
	await frames(3)
	expect(me.condition == "ready" and inv.rig == "rig_recruit" and inv.pack == [DB.item("ammo_medium", 10)] and inv.vest == 0
		and inv.helmet == 0 and game.weapon == 0 and inv.secondary == -1, "Respawn as T0 with rifle and two reloads")
	expect(inv.quick.size() == 1 and inv.quick[0].id in ["grenade", "flash", "smoke", "molotov"] and inv.quick[0].count == 1, "One free throwable")
	expect(inv.safe == [DB.item("codebook"), DB.item("officer_watch")] and not inv.take([DB.item("codebook")], 0, true), "T0 keeps safe contents but cannot deposit")
	game.field.drop_item(DB.item("radio_parts"))
	tap(KEY_F)
	var watches := pack.filter(func(i): return i.id == "officer_watch").size()
	expect(ui.opened and ui.loot.get("corpse", false) and ui.loot.items.filter(func(i): return i.id == "officer_watch").size() == watches, "Personal bag excludes insured watch")
	expect(ui._loot_icon() == "ui_corpse", "Personal gear uses the gold strap bag")
	var insured: Vector2 = ui.origin() + Vector2(163, 566)
	await click_panel(insured, MOUSE_BUTTON_LEFT, true)
	aim_screen(insured)
	await frames(2)
	expect(inv.pack.back() == DB.item("codebook") and ui._target_at_mouse().item.id == "officer_watch", "T0 can see the remaining insured item after the first withdrawal")
	aim_screen(ui.restore_rect().get_center())
	await capture("ui-corpse")
	if ui.loot.get("corpse", false):
		await click_panel(ui.restore_rect().get_center())
	await frames(2)
	expect(inv.rig == "rig_looter_t2" and inv.vest == 1 and inv.layers == 1 and inv.helmet == 2, "Recover worn gear")
	expect(game.weapon == 10 and game.ammo[10] == 4 and game.spare_rounds() == 17 and inv.magazine("primary") == 1, "Recover both guns and live rounds")
	expect(inv.pack == pack and inv.quick == quick and inv.safe == [DB.item("officer_watch")], "Recover pack and supplies exactly once")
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
	await check_objective()
	var enemy = game.field.commanders[1]
	enemy.position = game.player.position + Vector3.RIGHT
	enemy.hit(false, true, true)
	tap(KEY_F)
	ui = game.loadout_ui
	expect(ui.opened and ui.loot.items.any(func(i): return i.id == "vest_t1" and i.layers == 0), "Village silent kill drops damaged vest")
	expect(ui._loot_icon() == "ui_loot_bag", "Enemy gear uses the grey strap bag")
	aim_screen(Vector2(12, 12))
	await capture("ui-enemy")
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
