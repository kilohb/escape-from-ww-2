extends Control

const DB := preload("res://loadout/loadout_db.gd")
const WIDTH := 404
const STEP := WIDTH + 18
const HEIGHT := 628
const CELL := 82
const GAP := 12
const PAGE := 20
const DRAG_DISTANCE := 6.0
const PANEL := Color("14191eed")
const WHITE := Color("f5f5ef")
const MUTED := Color("abb7c2")
const GREY := Color("8a99a8")
const GREEN := Color("4ecb8d")
const BLUE := Color("4ca6ff")
const GOLD := Color("f2b84b")
const RED := Color("ff4d4f")
const TIERS := [GREY, GREEN, BLUE, GOLD]
const GUNS := ["gun_kar98k", "gun_g43", "gun_mp40", "gun_m1897", "gun_sniper", "gun_mg34", "gun_p08"]
const ICON := {
	"medkit": "item_medkit", "grenade": "item_frag", "flash": "item_flash", "smoke": "item_smoke",
	"armor_repair_kit": "item_repair", "rifle_ammo": "item_ammo", "deploy_pack": "ui_backpack",
	"officer_watch": "loot_watch", "secret_files": "loot_dossier", "codebook": "loot_cipher",
	"radio_parts": "loot_radio", "ruby_medal": "loot_medal"
}
const HOLES := [Vector2(.37, .43), Vector2(.62, .59), Vector2(.62, .35), Vector2(.35, .68), Vector2(.52, .79)]

var game
var inv
var opened := false
var loot := {}
var _page := 0
var _menu := ""
var _notice := ""
var _error := false
var _buttons := {}
var _targets := {}
var _selected := Rect2()
var _safe_rect := Rect2()
var _held := {}
var _start := Vector2.ZERO
var _dragging := false
# Dense storage and screen order are independent. Empty cells can stay between items.
var _positions := {}
var _layout_rig := ""
var _frame := StyleBoxFlat.new()
var _textures := {}
var _tip := {}
var _mouse := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_frame.set_border_width_all(1)
	const ROOT := "res://assets/ui/icons/"
	for file in ResourceLoader.list_directory(ROOT):
		if file.ends_with(".png"):
			_textures[file.get_basename()] = load(ROOT + file)

func open(target: Dictionary = {}) -> void:
	_reset_input()
	opened = true
	_mouse = get_local_mouse_position()
	loot = target
	_page = 0
	_notice = ""
	_menu = ""
	queue_redraw()

func close() -> void:
	opened = false
	loot = {}
	_reset_input()
	queue_redraw()

func _reset_input() -> void:
	_held = {}
	_dragging = false
	_selected = Rect2()
	_buttons.clear()
	_targets.clear()

func _target_at_mouse() -> Dictionary:
	for rect: Rect2 in _targets:
		if rect.has_point(_mouse):
			return _targets[rect]
	if _dragging and _safe_rect.has_point(_mouse):
		return {"rect": _safe_rect, "source": inv.safe}
	return {}

func handle_input(event: InputEvent) -> void:
	if not opened or not event is InputEventMouse:
		return
	_mouse = event.position
	if not _held.is_empty() and _held.item and _mouse.distance_to(_start) >= DRAG_DISTANCE:
		_dragging = true
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	queue_redraw()
	var left: bool = event.button_index == MOUSE_BUTTON_LEFT
	if not event.pressed:
		if left and not _held.is_empty():
			if _dragging:
				_drop(_target_at_mouse())
			elif _held.get("slot", "") in ["rig", "helmet", "vest"] and not game.village:
				_menu = _held.slot
				_reset_input()
			_held = {}
			_dragging = false
		return
	if not _held.is_empty():
		return
	_notice = ""
	_selected = Rect2()
	if left:
		for rect: Rect2 in _buttons:
			if rect.has_point(_mouse):
				var action: Callable = _buttons[rect]
				_reset_input()
				action.call()
				game.sounds.click.play()
				return
	if _menu:
		_menu = ""
		_reset_input()
		return
	var cell := _target_at_mouse()
	if cell.is_empty():
		return
	_selected = cell.rect
	game.sounds.click.play()
	if not left or event.double_click or event.ctrl_pressed:
		if cell.has("source") and cell.index >= 0:
			_held = cell
			_click_item(cell.source, cell.index, event)
		elif left and cell.get("slot", "") in ["primary", "secondary"] and cell.item:
			_select("weapon", cell.item.gun)
	elif cell.item or cell.get("slot", "") in ["vest", "helmet"]:
		_start = _mouse
		_held = cell

func _order(source: Array) -> Array:
	var key := "pack" if is_same(source, inv.pack) else ("safe" if is_same(source, inv.safe) else "ammo")
	# A recruit only sees as many slots as there are items left to withdraw.
	if key == "safe" and source.size() > DB.RIGS[inv.rig].safe:
		return range(source.size())
	var cells: Array = _positions.get_or_add(key, [])
	if cells.size() > source.size():
		cells.resize(source.size())
	var free := 0
	while cells.size() < source.size():
		while free in cells:
			free += 1
		cells.append(free)
	return cells

func _outside() -> bool:
	var p := origin()
	return not Rect2(p - Vector2(0, 62), Vector2(size.x - 2*p.x, HEIGHT + 120)).has_point(_mouse)

func _drop(target: Dictionary) -> void:
	if not _held.item or _held.rect == target.get("rect"):
		return
	var worn := _held.has("slot")
	var ok := false
	if target.is_empty():
		if not _outside() or not Rect2(Vector2.ZERO, size).has_point(_mouse):
			return
		var ground := []
		if worn:
			if not inv.stow_item(_held.slot, ground, -1, true):
				_result(false, inv.message)
				return
		else:
			ground.append(_held.source.pop_at(_held.index))
		game.field.drop_item(ground[0])
		_result(true, "已丟下　" + DB.label(ground[0]))
		return
	if target.has("slot"):
		if worn:
			_result(false, "裝備位置不符")
			return
		ok = inv.equip_item(_held.source, _held.index, target.slot)
	elif target.rect == _safe_rect:
		# The lock and gold border accept a deposit without specifying a cell.
		if worn:
			ok = inv.stow_item(_held.slot, inv.safe, -1)
		elif is_same(_held.source, inv.safe):
			return
		else:
			ok = inv.take(_held.source, _held.index, true)
	elif target.external:
		_result(false, "請拖到背囊或裝備欄")
		return
	else:
		if worn:
			ok = inv.stow_item(_held.slot, target.source, target.index)
		else:
			ok = inv.move_item(_held.source, _held.index, target.source, target.index)
		if ok and target.index == -1:
			var cells := _order(target.source)
			var same := not worn and is_same(_held.source, target.source)
			cells[_held.index if same else cells.size()-1] = target.cell
	_result(ok, inv.message)

func _result(ok: bool, message: String) -> void:
	_notice = message
	_error = not ok
	if ok:
		if _held.has("source") and not _held.external and _held.source.size() < _held.count:
			_held.order.remove_at(_held.index)
		game.apply_loadout()
	_reset_input()

func _click_item(source: Array, index: int, event: InputEventMouseButton) -> void:
	if index >= source.size():
		return
	var external := not loot.is_empty() and is_same(source, loot.items)
	var right := event.button_index == MOUSE_BUTTON_RIGHT
	if right and event.shift_pressed and not external:
		var item: Dictionary = source.pop_at(index)
		game.field.drop_item(item)
		_result(true, "已丟下　" + DB.label(item))
		return
	var safe := is_same(source, inv.safe)
	var ok: bool
	var insure: bool = right or (not external and DB.ITEMS[source[index].id].kind == "loot")
	if external or safe or insure:
		ok = inv.take(source, index, insure and not safe)
	else:
		ok = inv.use(source, index)
	_result(ok, inv.message)

func _collect(valuable_only := false) -> void:
	var taken := 0
	var found := false
	for i in range(loot.items.size() - 1, -1, -1):
		if valuable_only and not DB.ITEMS[loot.items[i].id].get("valuable", false):
			continue
		found = true
		if inv.take(loot.items, i):
			taken += 1
		elif valuable_only:
			break
	var status := "背囊已滿" if found else "沒有值錢貨"
	_result(taken > 0, "拾取 %d 組，餘下 %d 組" % [taken, loot.items.size()] if taken else status)

func _recover() -> void:
	var ok: bool = inv.recover(loot.items)
	if ok:
		loot.corpse = false
		loot.title = "換下裝備"
		_positions.clear()
	_result(ok, inv.message)

func _select(kind: String, choice) -> void:
	_menu = ""
	match kind:
		"rig":
			var ok: bool = inv.change_rig(choice)
			_result(ok, inv.message)
			return
		"vest": inv.set_vest(choice)
		"helmet": inv.helmet = choice
		"weapon": inv.weapon = choice
	_result(true, "已切換裝備")

func _repair() -> void:
	var index: int = inv.pack.find_custom(func(item): return item.id == "armor_repair_kit")
	var ok: bool = inv.repair()
	if ok:
		_positions.pack.remove_at(index)
	_result(ok, inv.message)

func _trial(fatal: bool) -> void:
	close()
	game._update_cursor()
	if fatal:
		game.field.me._die()
	else:
		game.field.me.hit(false, false)

func _box(rect: Rect2, bg: Color, edge: Color, radius := 3) -> void:
	_frame.bg_color = bg
	_frame.border_color = edge
	_frame.set_corner_radius_all(radius)
	draw_style_box(_frame, rect)

func _text(r: Rect2, title: String, ink := WHITE, px := 16, align := HORIZONTAL_ALIGNMENT_CENTER, latin := false) -> void:
	var font: Font = game.hud.narrow if latin else game.hud.heavy
	var pos := Vector2(r.position.x, r.get_center().y + px * 0.35).round()
	draw_string(font, pos, title, align, r.size.x, px, ink)

func _icon(id: String, rect: Rect2, modulate_color := Color.WHITE) -> void:
	draw_texture_rect(_textures[id], rect, false, modulate_color)

func _square(center: Vector2, span: float) -> Rect2:
	return Rect2((center - Vector2.ONE * span / 2).round(), Vector2.ONE * span)

func _badge(rect: Rect2, title: String, ink := WHITE, bg := Color("0d1219e8"), px := 15) -> void:
	_box(rect, bg, Color(bg, 0.6), 3)
	_text(rect, title, ink, px, HORIZONTAL_ALIGNMENT_CENTER, true)

func _button(r: Rect2, title: String, action, ink := MUTED, pill := false) -> void:
	var hover := action != null and r.has_point(_mouse)
	if action != null:
		_buttons[r] = action
	var accent := ink == GOLD
	var bg := ink if accent else Color("252d35")
	_box(r, bg.lightened(.15) if hover else bg, ink if hover or accent else Color(ink, .38), 14 if pill else 4)
	_text(r, title, Color("19180f") if accent else ink, 14 if pill else 17)

func _cell(r: Rect2, ink: Color, hover := false) -> void:
	_box(r, Color("38444f") if hover else Color("242c34"), Color("63717c"))
	var p := r.position + Vector2.ONE
	var end := r.end - Vector2.ONE
	var clear := Color(ink, 0)
	draw_polygon(PackedVector2Array([p, Vector2(end.x, p.y), end, Vector2(p.x, end.y)]),
		PackedColorArray([clear, clear, Color(ink, .055), Color(ink, .4)]))
	draw_rect(Rect2(r.position.x + 1, r.end.y - 3, r.size.x - 2, 3), ink)
	if hover:
		draw_rect(r.grow(1), WHITE, false, 2)

func _empty(r: Rect2, edge := GREY) -> void:
	_box(r, Color("080c113f"), Color(edge, .42))
	for axis in [Vector2.UP, Vector2.RIGHT]:
		draw_line(r.get_center() - axis * 6, r.get_center() + axis * 6, Color(edge, .45), 2)

func _layers(r: Rect2, tier: int, left: int) -> void:
	var maximum: int = DB.VESTS[tier].max_layers
	var span := minf(26, (r.size.x + 3) / maximum)
	var start := r.get_center().x - (span * maximum - 3) / 2
	for i in maximum:
		var bar := Rect2(start + i * span, r.position.y, span - 3, r.size.y)
		draw_rect(bar.grow(1), Color("10141b"))
		draw_rect(bar, WHITE if i < left else Color("505862"))

func _vest(r: Rect2, tier: int, left: int) -> void:
	var data: Dictionary = DB.VESTS[tier]
	_icon(data.id, r)
	for i in data.max_layers - left:
		_icon("bullet_hole", _square(r.position + r.size * HOLES[i], r.size.x * .23))
	if tier > 0 and left == 0:
		var side := roundf(r.size.x * .32)
		var badge := Rect2(r.end - Vector2.ONE * side, Vector2.ONE * side)
		_box(badge, Color("ea2534"), Color("ffada0"), 5)
		_text(badge, "!", Color.WHITE, int(side * .87), HORIZONTAL_ALIGNMENT_CENTER, true)

func _tactics(p: Vector2, side: int, gap: int) -> bool:
	var current: String = game.field.kit if opened or game.field.equipped else game.field.ready_kit()
	var start := p.x
	for id in game.field.KITS:
		var n: int = inv.stock[id]
		if not opened and n == 0:
			continue
		var selected: bool = id == current
		var r := Rect2(p, Vector2.ONE * side)
		p.x += side + gap
		var hover := opened and r.has_point(_mouse)
		if opened:
			_gear_target(r, id)
			_cell(r, GREEN, hover)
		else:
			_box(r, Color("131a2159"), Color("ffffff6b"))
		if selected:
			draw_rect(r.grow(-1), Color(GOLD, .16 if game.field.equipped else .07))
			draw_rect(r, GOLD, false, 2)
		_icon(ICON[id], r.grow(-6 if opened else -2), Color(Color.WHITE, 1.0 if n else .28))
		if opened:
			_badge(Rect2(r.end - Vector2(28, 22), Vector2(26, 19)), "×%d" % n, WHITE if n else GREY)
		else:
			_badge(Rect2(r.end - Vector2(19, 18), Vector2(17, 16)), str(n), WHITE if n else GREY, Color("10161bc9"), 14)
		if selected:
			var key := Vector2(22, 21) if opened else Vector2(15, 15)
			_badge(Rect2(r.position - Vector2.ONE, key), "E", Color("171a1e"), GOLD, 16 if opened else 13)
		if hover:
			_hover(r, DB.item(id, n), "戰鬥時　Q 輪換　 E 拿出或收起")
	return p.x > start

func _weapon_card(r: Rect2, gun: int, battle: bool) -> void:
	if gun < 0:
		_empty(r)
		return
	var active: bool = gun == inv.weapon
	var hover := not battle and r.has_point(_mouse)
	var rounds: int = inv.ammo[gun]
	var reserve: int = inv.reserve[gun]
	if not battle:
		_cell(r, GOLD if active else GREY, hover)
		_text(Rect2(r.position, Vector2(38, r.size.y)), "01" if gun == inv.primary else "02", GOLD if active else GREY, 16, HORIZONTAL_ALIGNMENT_CENTER, true)
	var grip := r.position.x + (0 if battle else 45)
	var width := r.size.x - (84 if battle else 164)
	# Fit the taller pistol grip, magazine and bipod inside the gun card.
	if DB.Guns.GUNS[gun].role in ["pistol", "smg", "lmg"]:
		var fitted := minf(width, (r.size.y - 6) * 256.0 / 96.0)
		grip += (width-fitted) * .5
		width = fitted
	var cover := Rect2(grip, r.get_center().y - width * .1875, width, width * .375)
	_icon(GUNS[gun], cover, Color(Color.WHITE, .5 if battle and game.field.equipped else 1))
	if battle:
		_hud_number(Rect2(r.end.x-82, r.position.y, 36, r.size.y), str(rounds), 27, WHITE if rounds else GOLD)
		_hud_number(Rect2(r.end.x-46, r.position.y+2, 46, r.size.y), "/ %d" % reserve, 17, Color("d9e2eb"))
		if game.reload_time > 0:
			draw_rect(Rect2(r.position.x, r.end.y-3, r.size.x * (1-game.reload_time/DB.Guns.GUNS[gun].reload), 3), GOLD)
	else:
		_text(Rect2(r.end.x-115, r.position.y, 49, r.size.y), str(rounds), WHITE if rounds else GOLD, 30, HORIZONTAL_ALIGNMENT_RIGHT, true)
		_text(Rect2(r.end.x-60, r.position.y+2, 58, r.size.y), "/ %d" % reserve, MUTED, 20, HORIZONTAL_ALIGNMENT_LEFT, true)
	if hover:
		_hover(r, DB.weapon(gun, rounds, reserve), "雙擊切換武器　拖入背囊收起")

func _hud_number(r: Rect2, title: String, px: int, ink := WHITE) -> void:
	_text(Rect2(r.position + Vector2(0, 2), r.size), title, Color("0a1016e8"), px, HORIZONTAL_ALIGNMENT_CENTER, true)
	_text(r, title, ink, px, HORIZONTAL_ALIGNMENT_CENTER, true)

func hud_vest_rect() -> Rect2:
	return Rect2(size - Vector2(94, 106), Vector2(70, 70))

func _hud() -> void:
	# Feather just the two corners, leaving the ground clear between them.
	for side in [-1, 1]:
		var edge := Vector2(size.x if side == -1 else 0, size.y)
		draw_polygon(PackedVector2Array([edge, edge + Vector2(side * 408, 0), edge - Vector2(0, 218)]),
			PackedColorArray([Color("0a111ac4"), Color.TRANSPARENT, Color.TRANSPARENT]))
	var bottom := size.y - 18
	var has_kits := _tactics(Vector2(22, bottom-44), 44, 6)
	_weapon_card(Rect2(22, bottom-(88 if has_kits else 39), 194, 39), inv.weapon, true)
	var armor := hud_vest_rect()
	_vest(armor, inv.vest, inv.layers)
	if inv.vest:
		_layers(Rect2(armor.position.x, bottom-11, 43, 5), inv.vest, inv.layers)
		_hud_number(Rect2(armor.end.x-26, bottom-18, 30, 18), "%d/%d" % [inv.layers, DB.VESTS[inv.vest].max_layers], 15)
	var x := size.x - 191
	_icon(DB.HELMETS[inv.helmet].id, Rect2(x, bottom-88, 54, 54))
	if inv.helmet:
		_hud_number(Rect2(x+54, bottom-73, 31, 24), "Lv%d" % inv.helmet, 15)
	_icon("ui_backpack", Rect2(x, bottom-27, 27, 27))
	_hud_number(Rect2(x+26, bottom-27, 43, 27), "%d/%d" % [inv.pack.size(), DB.RIGS[inv.rig].slots], 16)
	_badge(Rect2(x+70, bottom-23, 16, 18), "I", WHITE, Color("50637399"), 14)

func _tier(id: String) -> int:
	return int(id.right(1)) if id.right(1).is_valid_int() else 0

func _art(item: Dictionary) -> String:
	if item.id == "weapon":
		return GUNS[item.gun]
	return ICON.get(item.id, item.id.get_slice("_t", 0) if item.id.begins_with("rig_") else item.id)

func _rarity(item: Dictionary) -> Color:
	match DB.ITEMS[item.id].kind:
		"kit": return GREEN
		"repair": return BLUE
		"loot": return GOLD
	return TIERS[_tier(item.id)]

func _hover(r: Rect2, item: Dictionary, hint: String) -> void:
	_tip = {"item": item, "hint": hint, "rect": r}

func _tooltip() -> void:
	var item: Dictionary = _tip.item
	var data: Dictionary = DB.ITEMS[item.id]
	var ink := _rarity(item)
	var title: String = data.name
	var category: String
	var detail: String
	match data.kind:
		"weapon":
			var gun: Dictionary = DB.Guns.GUNS[item.gun]
			title = gun.name
			category = "手槍" if gun.role == "pistol" else "主武器"
			detail = "彈匣 %d　備彈 %d　移速 ×%.2f" % [item.ammo, item.reserve, gun.speed]
		"vest":
			category = "防彈衣"
			detail = "防護 %d / %d 格　移速 ×%.2f" % [item.layers, data.max_layers, data.speed_mult]
		"helmet":
			category = "頭盔"
			detail = ["沒有頭部防護", "首次爆頭轉為重傷", "首次爆頭暈眩，降至一級盔"][data.tier]
		"rig":
			category = "功能模板"
			detail = "背囊 %d 格　保險 %d 格　彈藥專格 %d" % [data.slots, data.safe, data.ammo]
		"loot":
			category = "戰利品"
			detail = "價值　%d RP" % data.rp
		"repair":
			category = "消耗品"
			detail = "修復 2 格防彈衣，最多回復至滿甲"
		"ammo":
			title = "通用彈藥"
			category = "補給"
			detail = "所有槍械共用　每格 %d / %d 發" % [item.count, data.stack]
		_:
			category = "戰術物資"
			detail = "數量 %d　每格上限 %d" % [item.count, data.get("stack", 1)]
	var pos := _mouse.round() + Vector2(20, 18)
	if pos.x + 334 > size.x:
		pos.x -= 362
	var target: Rect2 = _tip.rect
	pos.y = maxf(target.end.y + 10, pos.y)
	if pos.y + 186 > size.y:
		pos.y = target.position.y - 186
	var r := Rect2(pos, Vector2(322, 176))
	draw_rect(Rect2(pos + Vector2(4, 7), r.size), Color("00000065"))
	_box(r, Color("10151afb"), Color("81909c"), 5)
	draw_rect(Rect2(pos, Vector2(322, 4)), ink)
	_text(Rect2(pos + Vector2(17, 10), Vector2(197, 39)), title, WHITE, 21, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Rect2(pos + Vector2(214, 10), Vector2(90, 39)), category, ink, 15, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Rect2(pos + Vector2(17, 50), Vector2(290, 30)), detail, WHITE, 16, HORIZONTAL_ALIGNMENT_LEFT)
	_icon("ui_lock", _square(pos + Vector2(27, 102), 21))
	_text(Rect2(pos + Vector2(46, 85), Vector2(260, 32)), "可存入保險箱" if data.safe_pocket_allowed else "不可存入保險箱",
		GREEN if data.safe_pocket_allowed else RED, 15, HORIZONTAL_ALIGNMENT_LEFT)
	draw_line(pos + Vector2(16, 126), pos + Vector2(306, 126), Color("46505a"))
	_text(Rect2(pos + Vector2(17, 130), Vector2(290, 40)), _tip.hint, MUTED, 15, HORIZONTAL_ALIGNMENT_LEFT)

func _slot(r: Rect2, source: Array, cell: int) -> void:
	var safe := is_same(source, inv.safe)
	var external := not loot.is_empty() and is_same(source, loot.items)
	var order := [] if external else _order(source)
	var i := cell if external else order.find(cell)
	if i >= source.size():
		i = -1
	_targets[r] = {"rect": r, "source": source, "index": i, "cell": cell, "order": order,
		"external": external, "count": source.size(), "item": source[i] if i >= 0 else {}}
	if i < 0:
		_empty(r, GOLD if safe else GREY)
		return
	var item: Dictionary = source[i]
	var data: Dictionary = DB.ITEMS[item.id]
	var tier := _tier(item.id)
	var hover := r.has_point(_mouse)
	_cell(r, _rarity(item), hover)
	var number := ""
	if data.kind == "vest":
		_vest(_square(r.get_center(), r.size.x * .76), tier, item.layers)
		if tier:
			_layers(Rect2(r.position + Vector2(6, 6), Vector2(r.size.x-12, 4)), tier, item.layers)
	elif data.kind == "weapon":
		_icon(_art(item), Rect2(r.get_center() - Vector2(39, 15), Vector2(78, 30)))
		number = "%d/%d" % [item.ammo, item.reserve]
	else:
		_icon(_art(item), _square(r.get_center() - Vector2(0, 3), r.size.x * .78))
		if data.kind in ["rig", "helmet"]:
			_badge(Rect2(r.position + Vector2(3, 3), Vector2(24, 18)), "T%d" % tier, WHITE, Color("10161beb"), 14)
		elif data.kind == "loot":
			number = "%d RP" % data.rp
		else:
			number = "×%d" % item.count
	if number:
		var w := 55 if number.length() > 3 else 34
		_badge(Rect2(r.end - Vector2(w+2, 23), Vector2(w, 19)), number, GOLD if data.kind == "loot" else WHITE)
	if hover:
		var hint := "拖曳或雙擊裝備　右鍵存入保險箱"
		if safe:
			hint = "拖曳、雙擊或右鍵取回"
		elif external:
			hint = "拖曳或雙擊拾取　右鍵存入保險箱"
		elif data.kind == "loot":
			hint = "雙擊或右鍵存入保險箱　拖出丟棄"
		elif data.kind in ["repair", "ammo", "kit"]:
			hint = "拖曳或雙擊使用　右鍵存入保險箱"
		_hover(r, item, hint)

func _panel(x: float, y: float, title: String, subtitle: String, glyph := "") -> void:
	var panel := Rect2(x, y, WIDTH, HEIGHT)
	draw_rect(Rect2(panel.position + Vector2(2, 6), panel.size), Color("00000048"))
	_box(panel, PANEL, Color("77858f99"), 6)
	for d in range(8, WIDTH + HEIGHT, 8):
		var start := Vector2(x + maxi(0, d-HEIGHT), y + mini(HEIGHT, d))
		var end := Vector2(x + mini(WIDTH, d), y + maxi(0, d-WIDTH))
		draw_line(start, end, Color("e8f1ff07"))
	draw_rect(Rect2(x+1, y+1, WIDTH-2, 52), Color("3039436e"))
	draw_line(Vector2(x+1, y+53), Vector2(x+WIDTH-1, y+53), Color("667480aa"))
	var tx := x + 20
	if glyph:
		_icon(glyph, Rect2(tx-3, y+8, 38, 38))
		tx += 46
	var w: float = game.hud.narrow.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	_text(Rect2(tx, y+1, w+3, 52), title, WHITE, 25, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(Rect2(tx+w+12, y+2, 160, 52), subtitle, MUTED, 17, HORIZONTAL_ALIGNMENT_LEFT)

func _gear_target(r: Rect2, slot: String) -> void:
	_targets[r] = {"rect": r, "slot": slot, "item": inv.worn_item(slot)}

func _picker(r: Rect2, item: Dictionary) -> void:
	var kind: String = DB.ITEMS[item.id].kind
	_gear_target(r, kind)
	var hover := r.has_point(_mouse) and _menu == ""
	_cell(r, _rarity(item), hover)
	if not game.village:
		if kind == "rig":
			_badge(Rect2(r.end.x-63, r.position.y+10, 52, 24), "切換", WHITE, Color("485562"), 14)
		else:
			var p := Vector2(r.end.x-17, r.position.y+16)
			draw_polyline(PackedVector2Array([p-Vector2(5, 2), p+Vector2(0, 3), p+Vector2(5, -2)]), MUTED, 2, true)
	if hover:
		_hover(r, item, "拖入同類裝備替換" if game.village else "點擊展開試裝選單　拖入裝備替換")

func _options(x: float, y: float) -> void:
	_buttons.clear()
	_targets.clear()
	var choices: Array = DB.RIGS.values() if _menu == "rig" else (DB.VESTS if _menu == "vest" else DB.HELMETS)
	var top := y + (114 if _menu == "rig" else 251)
	draw_rect(Rect2(Vector2.ZERO, size), Color("04070b66"))
	_box(Rect2(x+12, top, WIDTH-24, choices.size()*57+16), Color("12171d"), GOLD)
	for i in choices.size():
		var data: Dictionary = choices[i]
		var entry := DB.item(data.id)
		var key = data.id if _menu == "rig" else i
		var r := Rect2(x+20, top+8+i*57, WIDTH-40, 53)
		var title: String = data.name
		if _menu == "rig":
			title += "　背囊 %d　保險 %d　彈藥 %d" % [data.slots, data.safe, data.ammo]
		elif _menu == "vest":
			title += "　%d 格　移速 ×%.2f" % [data.max_layers, data.speed_mult]
		_buttons[r] = _select.bind(_menu, key)
		_cell(r, _rarity(entry), r.has_point(_mouse))
		_icon(_art(entry), _square(r.position + Vector2(26, 25), 46))
		_text(Rect2(r.position + Vector2(58, 0), Vector2(300, 50)), title, WHITE, 15, HORIZONTAL_ALIGNMENT_LEFT)

func _equipment(x: float, y: float) -> void:
	var rig: Dictionary = DB.RIGS[inv.rig]
	var combat: bool = rig.ammo > 0
	_panel(x, y, "LOADOUT", "角色配裝")
	var speed: float = inv.speed_mult() * DB.Guns.GUNS[inv.weapon].speed
	_text(Rect2(x+256, y, 128, 54), "移速 ×%.2f" % speed, MUTED, 15, HORIZONTAL_ALIGNMENT_RIGHT)
	x += 20
	var augment := Rect2(x, y+65, 364, 53 if combat else 66)
	var item := DB.item(inv.rig)
	_picker(augment, item)
	_icon(_art(item), _square(augment.get_center() - Vector2(141, 1), augment.size.y - 3))
	_text(Rect2(x+87, y+69, 158, 19), "AUGMENT", _rarity(item), 13, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(Rect2(x+87, y+87, 205, 26), rig.name, WHITE, 18, HORIZONTAL_ALIGNMENT_LEFT)
	for i in 2:
		var r := Rect2(x, y + (125+i*62 if combat else 140+i*70), 364, 55 if combat else 61)
		_gear_target(r, "primary" if i == 0 else "secondary")
		_weapon_card(r, inv.primary if i == 0 else inv.secondary, false)
	var plate := Rect2(x, y + (249 if combat else 280), 218, 88 if combat else 106)
	var helmet := Rect2(plate.position + Vector2(228, 0), Vector2(136, plate.size.y))
	var repair := Rect2(plate.end - Vector2(44, 47), Vector2(36, 36))
	_buttons[repair] = _repair
	_picker(plate, inv._worn_vest())
	_vest(_square(plate.get_center() - Vector2(13, 5), plate.size.y - 14), inv.vest, inv.layers)
	if inv.vest:
		_badge(Rect2(plate.position + Vector2(7, 8), Vector2(38, 20)), "Lv%d" % inv.vest)
		_layers(Rect2(plate.end.x-170, plate.end.y-12, 96, 5), inv.vest, inv.layers)
	var hover := repair.has_point(_mouse)
	_box(repair, Color("364f66") if hover else Color("151c24"), BLUE)
	_icon("item_repair", repair.grow(-3))
	if hover:
		_hover(repair, DB.item("armor_repair_kit"), "左鍵　使用背囊內的修補包")
	_picker(helmet, DB.item(DB.HELMETS[inv.helmet].id))
	_icon(DB.HELMETS[inv.helmet].id, _square(helmet.get_center() + Vector2(4, 2), helmet.size.y - 16))
	if inv.helmet:
		_badge(Rect2(helmet.position + Vector2(7, 8), Vector2(38, 20)), "Lv%d" % inv.helmet)
	if combat:
		_text(Rect2(x, y+345, 104, 70), "彈藥專格", MUTED, 15, HORIZONTAL_ALIGNMENT_LEFT)
		for i in rig.ammo:
			_slot(Rect2(x+118+i*88, y+345, 70, 70), inv.ammo_slots, i)
	else:
		_text(Rect2(x, y+387, 150, 29), "戰術快捷", MUTED, 15, HORIZONTAL_ALIGNMENT_LEFT)
		_text(Rect2(x+180, y+387, 184, 29), "Q  輪換　 E  收放", MUTED, 14, HORIZONTAL_ALIGNMENT_RIGHT)
	_tactics(Vector2(x, y + (424 if combat else 418)), CELL, GAP)
	var count: int = inv.safe.size()
	var capacity: int = rig.safe
	_safe_rect = Rect2(x, y+514, 364, 100)
	_box(_safe_rect, Color("282720"), GOLD, 4)
	_icon("ui_lock", Rect2(x+13, y+530, 27, 27))
	_text(Rect2(x+44, y+529, 61, 30), "保險箱", GOLD, 16, HORIZONTAL_ALIGNMENT_LEFT)
	var status := "只可取回" if count > capacity else ("%d / %d" % [count, capacity] if capacity else "未開放")
	_text(Rect2(x+9, y+563, 90, 28), status, GOLD, 16)
	for i in maxi(count, capacity):
		_slot(Rect2(x+106+i*84, y+525, 78, 78), inv.safe, i)
	if maxi(count, capacity) == 0:
		_text(Rect2(x+128, y+514, 210, 100), "此模板沒有保險格", MUTED, 15)

func _grid(x: float, y: float, source: Array, slots: int, start := 0) -> void:
	for i in slots:
		var r := Rect2(x+20+(i%4)*(CELL+GAP), y+74+floori(i/4.0)*(CELL+GAP), CELL, CELL)
		_slot(r, source, start+i)

func _pack(x: float, y: float) -> void:
	var slots: int = DB.RIGS[inv.rig].slots
	_panel(x, y, "BACKPACK", "背囊", "ui_backpack")
	_text(Rect2(x+265, y, 119, 54), "%d / %d" % [inv.pack.size(), slots], WHITE, 21, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_grid(x, y, inv.pack, slots)
	draw_line(Vector2(x+20, y+558), Vector2(x+384, y+558), Color("ffffff31"))
	_text(Rect2(x+20, y+566, 195, 46), "空位　%d 格" % (slots-inv.pack.size()), MUTED, 16, HORIZONTAL_ALIGNMENT_LEFT)
	if not game.village:
		_button(Rect2(x+230, y+576, 72, 27), "試中彈", _trial.bind(false), MUTED, true)
		_button(Rect2(x+312, y+576, 72, 27), "試陣亡", _trial.bind(true), MUTED, true)

func restore_rect() -> Rect2:
	return Rect2(origin() + Vector2(2*STEP+251, 568), Vector2(133, 43))

func _loot_icon() -> String:
	if loot.crate:
		return "ui_crate"
	return "ui_corpse" if loot.personal else "ui_loot_bag"

func _target(x: float, y: float) -> void:
	var count: int = loot.items.size()
	var corpse: bool = loot.get("corpse", false)
	var intact: bool = corpse and count > 0 and loot.items[0].get("size_before", 0) == count
	_panel(x, y, "LOOT", loot.title, _loot_icon())
	var pages := maxi(ceili(count / float(PAGE)), 1)
	_page = mini(_page, pages-1)
	if pages > 1:
		_button(Rect2(x+265, y+10, 34, 32), "<", func(): _page = posmod(_page-1, pages))
		_text(Rect2(x+300, y, 50, 54), "%d/%d" % [_page+1, pages])
		_button(Rect2(x+351, y+10, 34, 32), ">", func(): _page = posmod(_page+1, pages))
	else:
		_text(Rect2(x+275, y, 109, 54), "%d 組" % count, MUTED, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	var rows := ceili((count - _page*PAGE) / 4.0)
	_grid(x, y, loot.items, clampi(rows*4, 8, PAGE), _page*PAGE)
	if corpse and pages == 1:
		var hint := "逐件拾取後，無法一鍵換回全裝" if intact else "裝備袋已拆開，請逐件拾取"
		_text(Rect2(x+20, y+534, 364, 30), hint, GOLD, 15)
	_button(Rect2(x+20, y+568, 117 if intact else 176, 43), "只拾值錢貨",
		_collect.bind(true) if count else null, WHITE if count else GREY)
	_button(Rect2(x+(145 if intact else 208), y+568, 98 if intact else 176, 43), "全部拾取" if count else "已搜清",
		_collect if count else null, WHITE if intact else (GOLD if count else GREY))
	if intact:
		_button(restore_rect(), "一鍵換回全裝", _recover, GOLD)

func origin() -> Vector2:
	var width := WIDTH + STEP * (1 if loot.is_empty() else 2)
	return ((size - Vector2(width, HEIGHT)) / 2).floor()

func _bar(x: float, y: float, width: float) -> void:
	_box(Rect2(x, y-62, width, 50), PANEL, Color("71808d99"), 5)
	for i in 3:
		var p := Vector2(x+20+i*10, y-24)
		draw_line(p, p+Vector2(10, -26), GOLD, 6, true)
	_text(Rect2(x+71, y-62, 180, 50), "裝備與搜刮" if loot else "裝備管理", WHITE, 22, HORIZONTAL_ALIGNMENT_LEFT)
	draw_circle(Vector2(x+236, y-37), 4, GREEN)
	_text(Rect2(x+249, y-62, 185, 50), "村莊爭奪" if game.village else "實戰訓練", MUTED, 16, HORIZONTAL_ALIGNMENT_LEFT)
	for i in 2:
		var left := x+width-305+i*150
		var ink := GOLD if i else WHITE
		draw_line(Vector2(left, y-50), Vector2(left, y-24), Color("ffffff33"))
		_text(Rect2(left+21, y-62, 44, 50), "RP" if i else "EXP", ink, 16, HORIZONTAL_ALIGNMENT_LEFT, true)
		_text(Rect2(left+63, y-62, 78, 50), str(game.field.rp if i else game.field.exp), ink, 24, HORIZONTAL_ALIGNMENT_LEFT, true)
	_box(Rect2(x, y+HEIGHT+12, width, 46), PANEL, Color("71808d99"), 5)
	var tip := "拖曳移動　拖出丟棄　雙擊 / Ctrl + 左鍵快轉或使用　右鍵保險箱"
	if _dragging:
		tip = "鬆手丟棄" if _outside() else "拖到背囊、保險箱或裝備格　放回原位取消"
	elif _notice:
		tip = _notice
	_text(Rect2(x+20, y+HEIGHT+12, width-223, 46), tip, RED if _notice and _error else WHITE, 16, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Rect2(x+width-186, y+HEIGHT+12, 166, 46), "I  /  F  /  Esc　關閉", MUTED, 16, HORIZONTAL_ALIGNMENT_RIGHT)

func _process(_dt: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if not inv or not game.field or game.paused:
		return
	if not opened:
		_hud()
		return
	_buttons.clear()
	_targets.clear()
	_tip.clear()
	if _layout_rig != inv.rig:
		_layout_rig = inv.rig
		_positions.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color("050b14a3"))
	var p := origin()
	_bar(p.x, p.y, size.x - 2*p.x)
	_equipment(p.x, p.y)
	_pack(p.x+STEP, p.y)
	if not loot.is_empty():
		_target(p.x+STEP*2, p.y)
	if _menu != "":
		_options(p.x, p.y)
		return
	if _selected.has_area():
		draw_rect(_selected.grow(2), GOLD, false, 2)
	if _dragging and _held.item:
		var target := _target_at_mouse()
		if target:
			var blocked: bool = target.get("external", false) or (is_same(target.get("source"), inv.safe) and not DB.allowed(_held.item))
			draw_rect(target.rect, RED if blocked else GOLD, false, 3)
		var span := Vector2(128, 48) if _held.item.id == "weapon" else Vector2(68, 68)
		var ghost := Rect2(_mouse - span / 2, span)
		_icon(_art(_held.item), Rect2(ghost.position + Vector2(3, 5), span), Color("00000077"))
		_icon(_art(_held.item), ghost, Color("ffffffc7"))
	elif not _tip.is_empty():
		_tooltip()
