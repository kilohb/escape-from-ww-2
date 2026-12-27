extends "res://tests/range_check.gd"

const Inventory := preload("res://loadout/inventory.gd")
const DB := preload("res://loadout/loadout_db.gd")
var intact_fabric: Color

func check_slots() -> void:
	var limits := {
		"rig_recruit": [6, 0, 0], "rig_combat_t1": [6, 0, 1], "rig_combat_t2": [7, 0, 2],
		"rig_combat_t3": [8, 1, 3], "rig_looter_t1": [10, 1, 0], "rig_looter_t2": [14, 2, 0],
		"rig_looter_t3": [18, 3, 0],
	}
	for id in limits:
		var inv := Inventory.new()
		var slots: Array = limits[id]
		expect(inv.change_rig(id), "Equip " + id)
		for i in slots[0]:
			inv.take([DB.item("officer_watch")], 0)
		var extra := [DB.item("secret_files")]
		expect(inv.pack.size() == slots[0] and not inv.take(extra, 0) and extra.size() == 1, "Pack limit " + id)
		for i in slots[2]:
			inv.take([DB.item("rifle_ammo", 30)], 0)
		expect(inv.ammo_slots.size() == slots[2] and not inv.take([DB.item("rifle_ammo")], 0), "Ammo limit " + id)
		for i in slots[1]:
			inv.take([DB.item("codebook")], 0, true)
		expect(inv.safe.size() == slots[1] and not inv.take(extra, 0, true), "Safe limit " + id)
	var bag := Inventory.new()
	for item in [DB.weapon(0, 5, 30), DB.weapon(6, 8, 24), DB.item("vest_t2"), DB.item("helmet_t1"),
			DB.item("rig_combat_t3"), DB.item("deploy_pack")]:
		var source := [item]
		expect(not bag.take(source, 0, true) and source == [item] and bag.safe.is_empty(), "Reject " + item.id)
	expect(bag.take([DB.item("armor_repair_kit")], 0, true), "Repair kit allowed in safe")
	expect(not bag.change_rig("rig_combat_t1") and bag.safe.size() == 1, "Cannot downsize below insured slots")
	bag.take([DB.item("grenade")], 0)
	bag.take([DB.item("grenade")], 0)
	expect(bag.pack.size() == 1 and bag.pack[0].count == 2, "Grenades stack in one slot")
	expect(bag.take(bag.safe, 0) and bag.safe.is_empty() and bag.pack[1].id == "armor_repair_kit", "Withdraw kit")
	bag.reserve[0] = 10
	bag.take([DB.item("rifle_ammo", 30)], 0)
	expect(bag.use(bag.pack, 2) and bag.reserve[0] == 30 and bag.pack[2].count == 10, "Transfer only missing rounds")
	bag.take([DB.item("vest_t3")], 0)
	expect(bag.use(bag.pack, 3) and bag.layers == 5 and bag.pack[3].id == "vest_t1", "Swap armour")
	var corpse := bag.death_bag()
	var recruit := Inventory.new()
	recruit.take(corpse, 1)
	expect(not recruit.recover(corpse) and recruit.pack.size() == 1, "Partial bag cannot duplicate the recovered gun")
	var weapon := DB.weapon(2, 11, 22)
	bag.take([weapon], 0)
	expect(bag.use(bag.pack, bag.pack.size() - 1) and bag.select_gun(1) and weapon in bag.pack and bag.ammo[2] == 0,
		"Switching to a test gun stows the looted one, including its rounds")
	var guarded := Inventory.new()
	guarded.pack.append(weapon)
	guarded.safe.append(DB.item("medkit", 2))
	expect(not guarded.move_item(guarded.safe, 0, guarded.pack, 0) and guarded.pack[0] == weapon,
		"Swapping in reverse cannot bypass safe restrictions")
	var partial := Inventory.new().death_bag()
	var meds := partial.find(DB.item("medkit", 3))
	expect(guarded.move_item(partial, meds, guarded.safe, 0) and partial[meds].count == 2
		and not guarded.recover(partial), "A partial stack transfer breaks the recovery seal")
	guarded.safe.clear()
	guarded.change_rig("rig_combat_t1")
	expect(not guarded.move_item(guarded.pack, 0, guarded.ammo_slots, -1) and guarded.ammo_slots.is_empty(),
		"Dedicated ammunition cells reject weapons")

func check_vests() -> void:
	var inv := Inventory.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1939
	for tier in 4:
		var layers: int = [0, 1, 3, 5][tier]
		inv.set_vest(tier)
		expect(inv.layers == layers and not inv.broken(), "Fresh vest tier %d" % tier)
		expect(is_equal_approx(inv.speed_mult(), [1.0, 0.96, 0.90, 0.82][tier]), "Speed tier %d" % tier)
		var drops := inv.enemy_loot(rng).filter(func(item): return item.id.begins_with("vest_"))
		expect(drops.is_empty() if tier == 0 else drops.size() == 1 and drops[0].layers == layers - 1, "AI drop tier %d" % tier)
		for i in layers:
			expect(inv.absorb(1) and inv.layers == layers - i - 1, "Spend layer %d/%d" % [i + 1, layers])
		expect(not inv.absorb(1) and inv.broken() == (tier != 0), "Only worn, spent vests show !")
		if tier:
			inv.take([DB.item("armor_repair_kit")], 0)
			expect(inv.repair() and inv.layers == mini(2, layers) and inv.pack.is_empty(), "Consume one kit, cap at max")
	var worn := inv.enemy_loot(rng).filter(func(item): return item.id == "vest_t3")
	expect(worn.size() == 1 and worn[0].layers == 2, "AI drop never restores spent layers")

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
				var holes := 5 if label == "hud-broken" else 2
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
	expect(inv.helmet == 1 and inv.pack[3].id == "helmet_t2", "Release on helmet slot swaps headgear")
	await click_panel(spare, MOUSE_BUTTON_LEFT, false, true)
	expect(inv.helmet == 2 and inv.pack == before, "Ctrl-click equips immediately")
	await drag(spare, safe)
	expect(ui._error and inv.pack == before and inv.safe.size() == 1, "Safe rejects a dragged helmet")
	await drag(rifle, safe)
	expect(ui._error and inv.primary == 0 and inv.safe.size() == 1, "Safe rejects the equipped weapon")
	await drag(p + Vector2(120, 320), p + Vector2(50, 545))
	expect(ui._error and inv.vest == 3 and inv.layers == 2, "Safe lock rejects the equipped vest")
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
	ui.loot.items.assign([DB.weapon(0, 1, 8)] + plain)
	inv.ammo[0] = 2
	game.reload()
	await click_panel(crate)
	expect(game.reload_time > 0 and ui.loot.items.size() == 4, "Single click does not take loot or cancel reload")
	await drag(crate, rifle)
	expect(game.reload_time == 0 and game.ammo[0] == 1 and game.reserve[0] == 8 and inv.pack.back().ammo == 2,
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
	var stock: Dictionary = f.stock.duplicate()
	f.stock.assign({"medkit": 0, "grenade": 1, "flash": 0, "smoke": 1})
	await capture("kits-pair")
	tap(KEY_E)
	expect(f.equipped and f.kit == "grenade", "E skips an empty medkit")
	tap(KEY_Q)
	expect(f.kit == "smoke", "Q skips empty flashbangs")
	tap(KEY_E)
	f.stock.grenade = 0
	f.stock.smoke = 0
	tap(KEY_E)
	tap(KEY_Q)
	expect(not f.equipped and f.ready_kit() == "", "No empty offhand can be equipped")
	await capture("kits-empty")
	f.stock.assign(stock)
	f.kit = "medkit"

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
	for icon in ["item_molotov", "bullet_hole", "ui_lock", "ui_crate", "ui_backpack", "ui_corpse", "ui_loot_bag"]:
		expect(ui._textures.has(icon), "Accessory artwork " + icon)
	for box in ["item_ammo", "item_ammo_light", "item_ammo_medium", "item_ammo_heavy", "item_ammo_shotgun", "item_ammo_launcher"]:
		expect(ui._textures.has(box) and ui._textures[box].get_size() == Vector2(128, 128), "Ammo artwork " + box)
	expect(ui._art(DB.item("rifle_ammo")) == "item_ammo", "The shared stack has one consistent supply box")
	for id in DB.ITEMS:
		var sample := DB.weapon(0, 5, 30) if id == "weapon" else DB.item(id)
		expect(ui._textures.has(ui._art(sample)), "Item artwork " + id)
	for gun in ui.GUNS:
		expect(ui._textures[gun].get_size() == Vector2(256, 96), "Weapon art " + gun)
	expect(game.field.loot.size() == 2 and inv.layers == 1, "Training starts with two crates and a light vest")
	me.hit(false, false)
	expect(inv.broken() and me.condition == "ready", "Light vest absorbs a normal round")
	game.player.position = game.field.RACK
	tap(KEY_F)
	expect(ui.opened and ui.loot.is_empty(), "Rack opens the two-column equipment view")
	var panel: Vector2 = ui.origin()
	await click_panel(panel + Vector2(342, 86))
	await click_panel(panel + Vector2(180, 319))
	expect(inv.rig == "rig_combat_t3", "Switch to combat rig with three ammo slots")
	await click_panel(panel + Vector2(342, 86))
	await click_panel(panel + Vector2(180, 435))
	expect(inv.rig == "rig_looter_t2", "Switch back to fourteen backpack slots")
	await click_panel(panel + Vector2(110, 320))
	await click_panel(panel + Vector2(180, 455))
	await click_panel(panel + Vector2(320, 320))
	await click_panel(panel + Vector2(180, 400))
	expect(inv.vest == 3 and inv.layers == 5 and inv.helmet == 2 and game.shots == 0, "Independent gear selectors, no shot through UI")
	expect(game.field.notice.is_empty(), "No lingering warning when changing armour")
	tap(KEY_I)
	game.player.position = game.SPAWN
	game.player.reset_physics_interpolation()
	inv.take([DB.item("officer_watch")], 0, true)
	for i in 2:
		inv.take([DB.item("armor_repair_kit")], 0)
	inv.take([DB.item("rifle_ammo", 30)], 0)
	inv.take([DB.item("secret_files")], 0)
	game.apply_loadout()
	await capture("hud-full")
	await check_kit_hud()
	me.hit(false, false)
	me.hit(false, false)
	expect(inv.layers == 3, "Two body hits leave three layers")
	await capture("hud-damaged")
	me.hit(false, false, false, 2.0, true)
	expect(inv.layers == 1, "Sniper costs two layers")
	me.hit(false, false)
	expect(me.condition == "ready" and inv.broken(), "Last layer breaks before next hit")
	await capture("hud-broken")
	expect(game.field.notice.is_empty(), "The badge is the only broken vest warning")
	me.down(false)
	expect(me.revive() and inv.broken(), "Revival cannot repair gear")
	tap(KEY_I)
	await click_panel(panel + Vector2(210, 357))
	expect(inv.layers == 2 and not inv.broken() and inv.pack.size() == 3, "Repair button consumes kit and clears broken badge")
	tap(KEY_I)
	game.field.units[10].hit(false, true, true)
	expect(game.field.notice.contains("+100 EXP") and game.field.exp == 100, "Kill reward still appears as a temporary notification")
	for id in ["helmet_t1", "radio_parts", "ruby_medal", "smoke"]:
		inv.take([DB.item(id)], 0)
	game.apply_loadout()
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
	expect(inv.safe.size() == 2 and inv.safe[1].id == "rifle_ammo", "Right click sends ammunition directly to safe")
	await click_panel(ui.origin() + Vector2(250, 564))
	expect(inv.safe.size() == 2 and inv.pack.size() == 7, "Single click only selects insured ammunition")
	await click_panel(ui.origin() + Vector2(250, 564), MOUSE_BUTTON_LEFT, true)
	expect(inv.safe.size() == 1 and inv.pack.size() == 8, "Double click withdraws into bag")
	await check_controls(ui, inv)
	tap(KEY_F)
	expect(not ui.opened, "F closes loot")
	tap(KEY_2)
	game.ammo[1] = 4
	game.reserve[1] = 17
	game.field.stock.flash = 1
	var stock: Dictionary = game.field.stock.duplicate()
	var pack := inv.pack.duplicate(true)
	inv.take([DB.item("codebook")], 0, true)
	inv.safe.reverse()
	me._die()
	tap(KEY_SPACE)
	await frames(3)
	expect(me.condition == "ready" and inv.rig == "rig_recruit" and inv.pack.is_empty() and inv.vest == 0
		and inv.helmet == 0 and game.weapon == 0 and inv.secondary == -1, "Respawn as T0 with rifle only")
	expect(inv.stock.medkit == 0 and inv.stock.grenade + inv.stock.flash + inv.stock.smoke == 1, "One free throwable")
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
	expect(inv.pack == [DB.item("codebook")] and ui._target_at_mouse().item.id == "officer_watch", "T0 can see the remaining insured item after the first withdrawal")
	aim_screen(ui.restore_rect().get_center())
	await capture("ui-corpse")
	if ui.loot.get("corpse", false):
		await click_panel(ui.restore_rect().get_center())
	await frames(2)
	expect(inv.rig == "rig_looter_t2" and inv.vest == 3 and inv.layers == 2 and inv.helmet == 2, "Recover worn gear")
	expect(game.weapon == 1 and game.ammo[1] == 4 and game.reserve[1] == 17 and inv.secondary == 6, "Recover both guns and live rounds")
	expect(inv.pack == pack and game.field.stock == stock and inv.safe == [DB.item("officer_watch")], "Recover pack and supplies exactly once")
	expect(ui._loot_icon() == "ui_corpse", "Swapped gear remains in the personal bag")
	if ui.opened:
		tap(KEY_I)
	game.player.position = Vector3(-5, 0, -38)
	key(KEY_D, true)
	await frames(3)
	key(KEY_D, false)
	expect(is_equal_approx(game.player.velocity.length(), 5.4 * game.WeaponData.GUNS[1].speed * 0.82), "Gun and vest speed multiply")
	game.field._burst(me.position + Vector3.UP, "grenade", false)
	expect(me.condition == "ready" and inv.broken(), "Inner frag removes two layers")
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
	await frames(15) # Let the respawn weapon switch finish before throwing.
	expect(game.field.equipped and not game.field.throw_blocked, "The recruit can use its only throwable")
	shoot(true)
	shoot(false)
	await frames(3)
	expect(not game.field.equipped and game.field.ready_kit() == "", "Spending the last throwable returns to the gun")
	print("LOADOUT CHECK  ", count - problems.size(), "/", count, "  failures ", problems)
	await finish_checks()
