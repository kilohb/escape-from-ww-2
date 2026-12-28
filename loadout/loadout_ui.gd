extends Control

const DB := preload("res://loadout/loadout_db.gd")
const HEIGHT := 628
const PAD := 14
const PAGE := 20
const DRAG_DISTANCE := 6.0
const PANEL := Color("101927ec")
const WHITE := Color("f5f5ef")
const MUTED := Color("abb7c2")
const GREY := Color("8a99a8")
const GREEN := Color("4ecb8d")
const BLUE := Color("4ca6ff")
const GOLD := Color("f2b84b")
const RARE := Color("de95ff")
const RED := Color("ff4d4f")
const TIERS := [GREY, GREEN, BLUE, GOLD]
const GUNS := ["gun_kar98k", "gun_g43", "gun_mp40", "gun_m1897", "gun_sniper", "gun_mg34", "gun_p08",
	"gun_lee", "gun_mosin", "gun_scout", "gun_sten", "gun_stg"]
const ICON := {
	"medkit": "item_medkit", "grenade": "item_frag", "flash": "item_flash", "smoke": "item_smoke",
	"molotov": "item_molotov", "faust": "item_faust", "at3_disp": "item_at3_disp",
	"armor_repair_kit": "item_repair", "deploy_pack": "ui_backpack",
	"vest_t3_heavy": "vest_t3", "rig_combat_t1": "rig_combat", "rig_looter_t1": "rig_looter",
	"officer_watch": "loot_watch", "secret_files": "loot_dossier", "codebook": "loot_cipher",
	"radio_parts": "loot_radio", "ruby_medal": "loot_medal"
}
const HOLES := [Vector2(.37, .43), Vector2(.62, .59), Vector2(.62, .35), Vector2(.35, .68)]
const HELMET_HOLES := [Vector2(.37, .33), Vector2(.65, .41)]

var game
var inv
var opened := false
var loot := {}
# Layout and hit testing share the same logical canvas at all window sizes.
var _side: int:
	get: return 86 if loot.is_empty() else 76
var _gap: int:
	get: return 10 if loot.is_empty() else 8
var _gutter: int:
	get: return 20 if loot.is_empty() else 14
var _gear_width: int:
	get: return 328 if loot.is_empty() else 308
var _bag_width: int:
	get: return 2*PAD + 4*_side + 3*_gap
var _right_width: int:
	get: return 2*PAD + 3*_side + 2*_gap
var _slide := 0.0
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
var _layout_pack := -1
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
	_slide = 24.0 if loot else 0.0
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
			var ok: bool = inv.select_slot(cell.slot)
			_result(ok, inv.message)
		elif left and cell.get("slot") == "vest" and cell.item:
			var ok: bool = inv.stow_item("vest", inv.pack, -1)
			_result(ok, inv.message)
		elif left and cell.item.get("id") == "armor_repair_kit" and cell.has("slot"):
			_repair(int(cell.slot.right(1)))
	elif cell.item or cell.get("slot", "") in ["vest", "helmet"]:
		_start = _mouse
		_held = cell

func _order(source: Array) -> Array:
	var key := "pack" if is_same(source, inv.pack) else ("safe" if is_same(source, inv.safe) else "augmented")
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
	return not Rect2(p - Vector2(0, 62), Vector2(size.x - 2*p.x + roundf(_slide), HEIGHT + 120)).has_point(_mouse)

func _drop(target: Dictionary) -> void:
	if not _held.item or _held.rect == target.get("rect"):
		return
	var worn := _held.has("slot")
	# Timed repairs can consume a quick item and pull a stack out of the pack mid-drag.
	if worn:
		if inv.worn_item(_held.slot) != _held.item:
			return
	elif _held.index >= _held.source.size() or not is_same(_held.source[_held.index], _held.item):
		return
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
			ok = inv.swap_slots(_held.slot, target.slot)
		else:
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
	var ok := true
	match kind:
		"rig": ok = inv.change_rig(choice)
		"vest": ok = inv.set_vest(choice)
		"helmet": inv.helmet = choice
		"primary", "secondary": ok = inv.trial_gun(kind, choice)
		_: ok = inv.trial_kit(int(kind.right(1)), choice)
	_result(ok, "已切換裝備" if ok else inv.message)

func _resupply() -> void:
	var id := DB.ammo_id(inv.weapon)
	var ok: bool = inv.take([DB.item(id, DB.ITEMS[id].stack)], 0)
	_result(ok, inv.message)

func _repair(index := -1) -> void:
	var ok: bool = inv.repair(index)
	_result(ok, "" if ok else inv.message)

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
	_box(r, Color("344252") if hover else Color("182333"), Color("63717c").lerp(ink, .55))
	var p := r.position + Vector2.ONE
	var end := r.end - Vector2.ONE
	var clear := Color(ink, 0)
	draw_polygon(PackedVector2Array([p, Vector2(end.x, p.y), end, Vector2(p.x, end.y)]),
		PackedColorArray([clear, clear, Color(ink, .055), Color(ink, .4)]))
	var corner := Vector2(p.x, end.y)
	var span := minf(38, r.size.y * .34)
	draw_colored_polygon(PackedVector2Array([corner, corner + Vector2.UP * span,
		corner + Vector2(span*.16, -span*.56), corner + Vector2(span*.35, -span*.34),
		corner + Vector2(span*.62, -span*.14), corner + Vector2.RIGHT * span]), ink)
	if hover:
		draw_rect(r.grow(1), WHITE, false, 2)

func _empty(r: Rect2, edge := GREY) -> void:
	_box(r, Color("080c113f"), Color(edge, .42))
	for axis in [Vector2.UP, Vector2.RIGHT]:
		draw_line(r.get_center() - axis * 6, r.get_center() + axis * 6, Color(edge, .45), 2)

func _layers(r: Rect2, maximum: int, left: int) -> void:
	var span := minf(26, (r.size.x + 3) / maximum)
	var start := r.get_center().x - (span * maximum - 3) / 2
	for i in maximum:
		var bar := Rect2(start + i * span, r.position.y, span - 3, r.size.y)
		draw_rect(bar.grow(1), Color("10141b"))
		draw_rect(bar, WHITE if i < left else Color("505862"))

func _armor(r: Rect2, item: Dictionary, bars: Rect2) -> void:
	var data: Dictionary = DB.ITEMS[item.id]
	_icon(_art(item), r)
	if not data.max_layers:
		return
	var helmet: bool = data.kind == "helmet"
	var left: int = item.helmet_layers if helmet else item.layers
	var holes := HELMET_HOLES if helmet else HOLES
	_layers(bars, data.max_layers, left)
	for i in data.max_layers - left:
		_icon("bullet_hole", _square(r.position + r.size * holes[i], r.size.x * (.28 if helmet else .23)))
	if left == 0:
		var side := roundf(r.size.x * .32)
		var badge := Rect2(r.end - Vector2.ONE * side, Vector2.ONE * side)
		_box(badge, Color("ea2534"), Color("ffada0"), 5)
		_text(badge, "!", Color.WHITE, int(side * .87), HORIZONTAL_ALIGNMENT_CENTER, true)

func _tactics(p: Vector2, side: int, gap: int) -> bool:
	var start := p.x
	for i in inv.quick.size():
		var item: Dictionary = inv.quick[i]
		var n: int = item.get("count", 0)
		if not opened and not n:
			continue
		if opened and i == 3:
			p = Vector2(start, p.y + side + gap)
		var selected: bool = i == game.field.quick_index
		var r := Rect2(p, Vector2.ONE * side)
		p.x += side + gap
		var hover := opened and r.has_point(_mouse)
		if opened:
			var slot := "quick%d" % i
			_gear_target(r, slot)
			if not n:
				_empty(r)
				_menu_button(Rect2(r.end.x-26, r.position.y+2, 24, 22), slot)
				continue
			_cell(r, _rarity(item), hover)
		else:
			_box(r, Color("131a2159"), Color("ffffff6b"))
		if selected:
			draw_rect(r.grow(-1), Color(GOLD, .16 if game.field.equipped else .07))
			draw_rect(r, GOLD, false, 2)
		var art := _square(r.get_center() + Vector2(-3, 2), side*.77) if opened else r.grow(-2)
		_icon(_art(item), art)
		if opened:
			_badge(Rect2(r.end - Vector2(28, 22), Vector2(26, 19)), "×%d" % n)
			_menu_button(Rect2(r.end.x-26, r.position.y+2, 24, 22), "quick%d" % i)
		else:
			_badge(Rect2(r.end - Vector2(19, 18), Vector2(17, 16)), str(n), WHITE, Color("10161bc9"), 14)
		if selected:
			var key := Vector2(22, 21) if opened else Vector2(15, 15)
			_badge(Rect2(r.position - Vector2.ONE, key), "E", Color("171a1e"), GOLD, 16 if opened else 13)
		if hover:
			_hover(r, item, "雙擊開始修補　受擊會中斷" if item.id == "armor_repair_kit" else "戰鬥時　Q 輪換　 E 拿出或收起")
	return p.x > start

func _weapon_card(r: Rect2, slot: String) -> void:
	_gear_target(r, slot)
	var gun: int = inv.get(slot)
	var active: bool = slot == inv.active_slot
	var hover := r.has_point(_mouse)
	var origin := r.position
	var width := r.size.x
	var index := "01" if slot == "primary" else "02"
	if gun < 0:
		_empty(r)
	else:
		var data: Dictionary = DB.Guns.GUNS[gun]
		var rounds: int = inv.magazine(slot)
		var reserve: int = inv.reserve_count(gun)
		_cell(r, TIERS[data.tier], hover)
		_text(Rect2(origin + Vector2(43, 3), Vector2(width-83, 32)), data.name, WHITE, 17, HORIZONTAL_ALIGNMENT_LEFT)
		var art_width := minf(width-24, 256)
		_icon(_gun_art(gun), Rect2(r.get_center() - Vector2(art_width/2, 49), Vector2(art_width, art_width*.375)))
		var strip := Rect2(origin.x+1, r.end.y-39, width-2, 38)
		var shade := Color("060c16ba")
		draw_polygon(PackedVector2Array([strip.position, strip.position+Vector2(42,0),
			Vector2(strip.end.x, strip.position.y), strip.end, Vector2(strip.position.x+42,strip.end.y),
			Vector2(strip.position.x,strip.end.y)]), PackedColorArray([Color.TRANSPARENT, shade, shade, shade, shade, Color.TRANSPARENT]))
		_text(Rect2(strip.position + Vector2(42,0), Vector2(120,38)), DB.ITEMS[DB.ammo_id(gun)].name, WHITE, 15, HORIZONTAL_ALIGNMENT_LEFT)
		_text(Rect2(strip.end - Vector2(122,38), Vector2(108,38)), "%d / %d" % [rounds, reserve], WHITE if rounds else GOLD, 25, HORIZONTAL_ALIGNMENT_RIGHT, true)
		if hover:
			_hover(r, DB.weapon(gun, rounds), "雙擊切換武器　拖入背囊收起" if game.village else "右側箭嘴試裝　雙擊切換　拖入背囊收起")
	_badge(Rect2(origin + Vector2(7, 7), Vector2(29, 24)), index, Color("101825") if active else WHITE, GOLD if active else Color("344456"), 17)
	_menu_button(Rect2(r.end.x-34, origin.y+6, 27, 25), slot)

func _hud_weapon(r: Rect2, slot: String) -> void:
	var gun: int = inv.get(slot)
	if gun < 0:
		return
	var data: Dictionary = DB.Guns.GUNS[gun]
	var rounds: int = inv.magazine(slot)
	var reserve: int = inv.reserve_count(gun)
	var grip := r.position.x
	var width := r.size.x - 84
	# Fit the taller pistol grip, magazine and bipod inside the gun card.
	if data.automatic or data.role == "pistol":
		var fitted := minf(width, (r.size.y - 6) * 256.0 / 96.0)
		grip += (width-fitted) * .5
		width = fitted
	var cover := Rect2(grip, r.get_center().y - width * .1875, width, width * .375)
	_icon(_gun_art(gun), cover, Color(Color.WHITE, .5 if game.field.equipped else 1))
	_hud_number(Rect2(r.end.x-82, r.position.y, 36, r.size.y), str(rounds), 27, WHITE if rounds else GOLD)
	_hud_number(Rect2(r.end.x-46, r.position.y+2, 46, r.size.y), "/ %d" % reserve, 17, Color("d9e2eb"))
	if game.reload_time > 0 or game.switch_time > 0:
		var wait: float = maxf(game.switch_time, game.reload_time / data.reload)
		draw_rect(Rect2(r.position.x, r.end.y-3, r.size.x * (1-wait), 3), GOLD)

func _hud_number(r: Rect2, title: String, px: int, ink := WHITE) -> void:
	_text(Rect2(r.position + Vector2(0, 2), r.size), title, Color("0a1016e8"), px, HORIZONTAL_ALIGNMENT_CENTER, true)
	_text(r, title, ink, px, HORIZONTAL_ALIGNMENT_CENTER, true)

func hud_vest_rect() -> Rect2:
	return Rect2(size - Vector2(94, 106), Vector2(70, 70))

func hud_helmet_rect() -> Rect2:
	return Rect2(size - Vector2(191, 106), Vector2(54, 54))

func _hud() -> void:
	# Feather just the two corners, leaving the ground clear between them.
	for side in [-1, 1]:
		var edge := Vector2(size.x if side == -1 else 0, size.y)
		draw_polygon(PackedVector2Array([edge, edge + Vector2(side * 408, 0), edge - Vector2(0, 218)]),
			PackedColorArray([Color("0a111ac4"), Color.TRANSPARENT, Color.TRANSPARENT]))
	var bottom := size.y - 18
	var has_kits := _tactics(Vector2(22, bottom-44), 44, 6)
	_hud_weapon(Rect2(22, bottom-(88 if has_kits else 39), 194, 39), inv.active_slot)
	var armor := hud_vest_rect()
	_armor(armor, inv._worn_vest(), Rect2(armor.position.x, bottom-11, 43, 5))
	if inv.vest:
		_hud_number(Rect2(armor.end.x-26, bottom-18, 30, 18), "%d/%d" % [inv.layers, DB.VESTS[inv.vest].max_layers], 15)
	if inv.repair_time > 0:
		var bar := Rect2(armor.position - Vector2(0, 10), Vector2(armor.size.x, 5))
		draw_rect(bar.grow(1), Color("10141b"))
		bar.size.x *= 1 - inv.repair_time / 2.0
		draw_rect(bar, BLUE)
	var helmet := hud_helmet_rect()
	var x := helmet.position.x
	_armor(helmet, inv._worn_helmet(), Rect2(helmet.end.x, bottom-55, 31, 5))
	if inv.helmet:
		_hud_number(Rect2(helmet.end.x, bottom-76, 31, 18), "%d/%d" % [inv.helmet_layers, DB.HELMETS[inv.helmet].max_layers], 15)
	_icon("ui_backpack", Rect2(x, bottom-27, 27, 27))
	_hud_number(Rect2(x+26, bottom-27, 43, 27), "%d/%d" % [inv.pack.size(), inv.pack_capacity()], 16)
	_badge(Rect2(x+70, bottom-23, 16, 18), "I", WHITE, Color("50637399"), 14)

func _gun_art(gun: int) -> String:
	return GUNS[gun] if gun < GUNS.size() else "gun_g43"

func _art(item: Dictionary) -> String:
	if item.id == "weapon":
		return _gun_art(item.gun)
	if item.id.begins_with("ammo_"):
		return "item_" + item.id
	return ICON.get(item.id, item.id)

func _rarity(item: Dictionary) -> Color:
	if item.id == "vest_t3_modern":
		return RARE
	var data: Dictionary = DB.ITEMS[item.id]
	match data.kind:
		"weapon": return TIERS[DB.Guns.GUNS[item.gun].tier]
		"kit": return TIERS[data.get("tier", 1)]
		"repair": return BLUE
		"loot": return GOLD
	return TIERS[data.get("tier", 0)]

func _rig_detail(data: Dictionary) -> String:
	var limit: String = "H / X" if data.id == "rig_combat_t3" else ("H" if data.max_vest_tier == 3 else "T%d" % data.max_vest_tier)
	return "背囊 %d　保險 %d　快捷 %d　甲 %s" % [data.slots, data.safe, data.quick_slots, limit]

func _rig_trait(data: Dictionary) -> String:
	match data.special:
		"ammo": return "彈藥專格 ×%d" % data.augmented
		"loot": return "戰利品專格 ×%d" % data.augmented
		"kit": return "戰術專格 ×%d" % data.augmented
	if data.detect_mult < 1:
		return "初見距離 −%d%%" % roundi(100 * (1-data.detect_mult))
	if data.speed_mult > 1:
		return "跑速 +%d%%" % roundi(100 * (data.speed_mult-1))
	return "隨機投擲物 ×1"

func _perk_detail(data: Dictionary) -> String:
	if data.detect_mult < 1:
		return "跑步、開鏡、開火或投擲後暫停 6 秒"
	if data.hit_mult < 1:
		return "跑動受擊 ×%.2f" % data.hit_mult
	return "破片彈、閃光彈、煙霧彈或燃燒瓶"

func _hover(r: Rect2, item: Dictionary, hint: String) -> void:
	_tip = {"item": item, "hint": hint, "rect": r}

func _helmet_detail(item: Dictionary) -> String:
	var maximum: int = DB.ITEMS[item.id].max_layers
	if not maximum:
		return "沒有頭部防護，爆頭即死"
	var effect: String = ["即死", "重傷", "暈眩 1.8 秒"][item.helmet_layers]
	return "耐久 %d / %d　下次爆頭%s" % [item.helmet_layers, maximum, effect]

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
			category = "T%d " % gun.tier + ("手槍" if gun.role == "pistol" else "主武器")
			detail = "%s　%d / %d 發　移速 ×%.2f" % [DB.ITEMS[DB.ammo_id(item.gun)].name, item.ammo, gun.mag, gun.speed]
		"vest":
			category = "防彈衣"
			detail = "防護 %d / %d　移速 ×%.2f　修補 +%d" % [item.layers, data.max_layers, data.speed_mult, data.repair]
		"helmet":
			category = "頭盔"
			detail = _helmet_detail(item)
		"rig":
			category = "功能模板"
			detail = _rig_detail(data)
		"loot":
			category = "戰利品"
			detail = "價值　%d RP" % data.rp
		"repair":
			category = "消耗品"
			detail = "受擊後等 5 秒　修補需 2 秒　回 1–2 格"
		"ammo":
			category = "補給"
			detail = "每格 %d / %d 發　" % [item.count, data.stack]
			detail += "全身最多 4 發" if item.id == "ammo_launcher" else "按 R 自動取用"
		_:
			category = "戰術物資"
			detail = "數量 %d　每格上限 %d" % [item.count, data.get("stack", 1)]
	var bonus := ""
	if item.id == "vest_t3_modern" or item.id == "rig_combat_t3":
		bonus = "現代甲 X 佔背囊 2 格，保留 3 格彈藥專格"
	elif data.kind == "rig":
		bonus = _rig_trait(data)
		if data.auto_refill:
			bonus += "　自動補格優先取用專格"
		elif data.hit_mult < 1:
			bonus += "　" + _perk_detail(data)
	var height := 200 if bonus else 176
	var pos := _mouse.round() + Vector2(20, 18)
	var target: Rect2 = _tip.rect
	if loot and target.position.x >= _loot_x():
		pos.x = _loot_x() + (_bag_width - 322)*.5
	elif pos.x + 334 > size.x:
		pos.x -= 362
	pos.y = maxf(target.end.y + 10, pos.y)
	if pos.y + height + 10 > size.y:
		pos.y = target.position.y - height - 10
	var r := Rect2(pos, Vector2(322, height))
	draw_rect(Rect2(pos + Vector2(4, 7), r.size), Color("00000065"))
	_box(r, Color("10151afb"), Color("81909c"), 5)
	draw_rect(Rect2(pos, Vector2(322, 4)), ink)
	_text(Rect2(pos + Vector2(17, 10), Vector2(197, 39)), title, WHITE, 21, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Rect2(pos + Vector2(214, 10), Vector2(90, 39)), category, ink, 15, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Rect2(pos + Vector2(17, 50), Vector2(290, 30)), detail, WHITE, 15, HORIZONTAL_ALIGNMENT_LEFT)
	if bonus:
		_text(Rect2(pos + Vector2(17, 79), Vector2(290, 24)), bonus, RARE if item.id in ["vest_t3_modern", "rig_combat_t3"] else ink, 14, HORIZONTAL_ALIGNMENT_LEFT)
		pos.y += 24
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
		if safe:
			draw_rect(r, Color(GOLD, .8), false, 1)
		return
	var item: Dictionary = source[i]
	var data: Dictionary = DB.ITEMS[item.id]
	var hover := r.has_point(_mouse)
	_cell(r, _rarity(item), hover)
	if safe:
		draw_rect(r, GOLD, false, 1.5)
	var number := ""
	if data.kind in ["vest", "helmet"]:
		_armor(_square(r.get_center(), r.size.x * .76), item, Rect2(r.position + Vector2(6, 6), Vector2(r.size.x-12, 4)))
	elif data.kind == "weapon":
		var span := Vector2(1, .375) * (r.size.x-6)
		_icon(_art(item), Rect2(r.get_center() - span/2, span))
		number = "%d/%d" % [item.ammo, DB.Guns.GUNS[item.gun].mag]
	else:
		_icon(_art(item), _square(r.get_center() - Vector2(0, 3), r.size.x * .78))
		if data.kind == "rig":
			_badge(Rect2(r.position + Vector2(3, 3), Vector2(24, 18)), "T%d" % data.tier, _rarity(item), Color("10161beb"), 14)
		elif data.kind == "loot":
			number = "%d RP" % data.rp
		else:
			number = "×%d" % item.count
	if number:
		var w := 55 if number.length() > 3 else 34
		_badge(Rect2(r.end - Vector2(w+2, 23), Vector2(w, 19)), number, GOLD if data.kind == "loot" else WHITE)
	if hover:
		var hint := "拖曳或雙擊裝備"
		if safe:
			hint = "拖曳、雙擊或右鍵取回"
		elif external:
			hint = "雙擊優先收入專格" if DB.fits_augmented(inv.rig, item) else "拖曳或雙擊拾取"
		elif data.kind == "loot":
			hint = "雙擊或右鍵存入保險箱　拖出丟棄"
		elif data.kind in ["repair", "kit"]:
			hint = "拖曳或雙擊放入快捷格"
		elif data.kind == "ammo":
			hint = "只可放入背囊" if item.id == "ammo_launcher" else "從背囊或彈藥專格供彈"
		if not safe and data.safe_pocket_allowed and (external or data.kind != "loot"):
			hint += "　右鍵保險箱"
		_hover(r, item, hint)

func _panel(r: Rect2, title: String, count := "", glyph := "", ink := WHITE) -> void:
	var safe := ink == GOLD
	_box(r, Color("211f1bea") if safe else PANEL, Color(GOLD, .72) if safe else Color("677f9e73"), 6)
	var x := r.position.x + PAD
	var y := r.position.y
	if glyph:
		_icon(glyph, Rect2(x-2, y+10, 32, 32))
		x += 38
	_text(Rect2(x, y, r.end.x-x-PAD, 52), title, ink, 21 if loot else 22, HORIZONTAL_ALIGNMENT_LEFT, true)
	if count:
		_text(Rect2(r.end.x-94, y, 80, 52), count, ink, 19, HORIZONTAL_ALIGNMENT_RIGHT, true)
	draw_line(Vector2(r.position.x+PAD, y+50), Vector2(r.end.x-PAD, y+50), Color(ink, .18))

func _gear_target(r: Rect2, slot: String) -> void:
	_targets[r] = {"rect": r, "slot": slot, "item": inv.worn_item(slot)}

func _picker(r: Rect2, item: Dictionary) -> void:
	var data: Dictionary = DB.ITEMS[item.id]
	var kind: String = data.kind
	_gear_target(r, kind)
	var hover := r.has_point(_mouse) and _menu == ""
	var ink := _rarity(item)
	_cell(r, ink, hover)
	var center := r.get_center()
	var label: String = data.name
	if kind in ["vest", "helmet"]:
		_armor(_square(center - Vector2(0, 2), r.size.x*.78), item, Rect2(r.position.x+12, r.end.y-10, r.size.x-24, 5))
		label = label.trim_prefix("三級")
	else:
		_icon(_art(item), _square(center, r.size.x*.82))
		if kind == "rig" and data.tier:
			label = data.name.get_slice(" ", 0) + " T%d" % data.tier
	if not game.village:
		var p := Vector2(r.end.x-13, r.position.y+13)
		draw_polyline(PackedVector2Array([p-Vector2(5, 2), p+Vector2(0, 3), p+Vector2(5, -2)]), WHITE, 2, true)
	var w := r.size.x - (24 if kind == "vest" else 0)
	_text(Rect2(r.position.x, r.end.y+4, w, 28), label, ink if data.tier else MUTED, 14)
	if hover:
		var hint := "拖入同類裝備替換" if game.village else "點擊展開試裝選單"
		if kind == "vest" and inv.vest:
			hint += "　雙擊收起" if game.village else "　Ctrl + 左鍵收起"
		_hover(r, item, hint)

func _open_picker(slot: String) -> void:
	_menu = slot

func _menu_button(r: Rect2, slot: String) -> void:
	if game.village:
		return
	_buttons[r] = _open_picker.bind(slot)
	var hover := r.has_point(_mouse)
	_box(r, Color("556370") if hover else Color("26323dd9"), GOLD if hover else GREY)
	var p := r.get_center()
	draw_polyline(PackedVector2Array([p-Vector2(5, 2), p+Vector2(0, 3), p+Vector2(5, -2)]), WHITE, 2, true)

# These two pickers compare the same attribute along each axis.
const ROUTES: Array[String] = ["combat", "looter", "tactical", "recon", "mobility"]
const CARD_W := 156
const PITCH := 166

func _choice_card(r: Rect2, item: Dictionary, key, active: bool) -> void:
	_buttons[r] = _select.bind(_menu, key)
	var ink := _rarity(item)
	_cell(r, ink, r.has_point(_mouse))
	if active:
		draw_rect(r.grow(1), ink, false, 2)
		var pos := r.position + Vector2(r.size.x-16, 16)
		draw_circle(pos, 10, ink, true, -1, true)
		draw_polyline(PackedVector2Array([pos + Vector2(-5, 0), pos + Vector2(-1, 4), pos + Vector2(5, -4)]),
			Color("101925"), 2.5, true)

func _gear_options() -> void:
	var rigs := _menu == "rig"
	var panel := Rect2(Vector2.ZERO, Vector2(860, 558 if rigs else 388))
	panel.position = ((size-panel.size)/2).floor()
	_box(panel, Color("101720"), Color("728191"), 8)
	var p := panel.position + Vector2(20, 0)
	_text(Rect2(p, Vector2(410, 68)), "試裝　/　功能模板" if rigs else "試裝　/　防彈衣",
		GOLD, 21, HORIZONTAL_ALIGNMENT_LEFT)
	_button(Rect2(p+Vector2(750,18), Vector2(70,32)), "取消", func(): _menu = "", MUTED, true)
	if rigs:
		_rig_options(p)
	else:
		_vest_options(p)

func _rig_options(p: Vector2) -> void:
	var focus: String = inv.rig
	var starter := Rect2(p+Vector2(566,11), Vector2(168,46))
	_choice_card(starter, DB.item("rig_recruit"), "rig_recruit", inv.rig == "rig_recruit")
	_icon("rig_recruit", _square(starter.position + Vector2(27,22), 42))
	_text(Rect2(starter.position + Vector2(50,0), Vector2(92,46)), DB.RIGS.rig_recruit.name, WHITE, 15)
	if starter.has_point(_mouse):
		focus = "rig_recruit"
	for col in ROUTES.size():
		var x := p.x+col*PITCH
		var base := "rig_" + ROUTES[col] + "_t"
		var title: String = DB.RIGS[base+"1"].name.trim_suffix(" T1")
		_text(Rect2(x,p.y+62,CARD_W,35), title, WHITE, 17)
		for tier in range(1,4):
			var id := base + str(tier)
			var r := Rect2(x, p.y+103+(tier-1)*130, CARD_W, 121)
			var item := DB.item(id)
			_choice_card(r, item, id, id == inv.rig)
			_badge(Rect2(r.position+Vector2(7,7), Vector2(27,20)), "T%d" % tier, TIERS[tier])
			_icon(_art(item), _square(r.position+Vector2(78,46), 85))
			_text(Rect2(x+6,r.position.y+88,CARD_W-6,24), _rig_trait(DB.RIGS[id]), WHITE, 14)
			if r.has_point(_mouse):
				focus = id
	var data: Dictionary = DB.RIGS[focus]
	var detail := _rig_detail(data)
	if data.auto_refill:
		detail += "　自動補格　專格優先"
	elif not data.augmented:
		detail += "　" + _perk_detail(data)
	_box(Rect2(p+Vector2(0,498),Vector2(820,44)), Color("202c37"), Color("394450"))
	_text(Rect2(p+Vector2(16,498),Vector2(220,44)), data.name, TIERS[data.tier], 16, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Rect2(p+Vector2(230,498),Vector2(572,44)), detail, WHITE, 15, HORIZONTAL_ALIGNMENT_RIGHT)

func _vest_options(p: Vector2) -> void:
	for data: Dictionary in DB.VESTS:
		var item := DB.item(data.id)
		var ink := _rarity(item)
		var r := Rect2(p + Vector2(PITCH*data.index, 68), Vector2(CARD_W, 250))
		_choice_card(r, item, data.index, inv.vest == data.index)
		var label := "稀有" if data.id == "vest_t3_modern" else "T%d" % data.tier
		if data.tier > 0:
			_badge(Rect2(r.position+Vector2(8,7), Vector2(40,21)), label, ink)
		_armor(_square(r.position+Vector2(78,88), 116), item, Rect2(r.position+Vector2(26,151), Vector2(104,6)))
		var x := r.position.x
		var y := r.position.y
		_text(Rect2(x,y+164,CARD_W,26), data.name, ink, 17)
		_text(Rect2(x,y+191,CARD_W,22), "%d 格　移速 ×%.2f" % [data.max_layers, data.speed_mult], WHITE, 14)
		if data.tier > 0:
			_text(Rect2(x,y+215,CARD_W,21), "每包修補 +%d" % data.repair, MUTED, 14)
	_text(Rect2(p+Vector2(0,329),Vector2(820,40)), "現代甲 X 限 Combat T3 穿戴，佔用 2 格普通背囊，保留 3 格彈藥專格。", RARE, 16)

func _options() -> void:
	_buttons.clear()
	_targets.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color("04070bc0"))
	if _menu in ["rig", "vest"]:
		_gear_options()
		return
	var choices: Array
	var title: String
	match _menu:
		"helmet":
			choices = DB.HELMETS
			title = "頭盔"
		"primary", "secondary":
			choices = range(DB.Guns.PLAYABLE)
			title = "主武器 01" if _menu == "primary" else "主武器 02"
		_:
			choices = DB.KITS
			title = "快捷格 %02d" % (int(_menu.right(1))+1)
	var wide := choices.size() > 5
	var rows := ceili(choices.size() * .5) if wide else choices.size()
	var top := floorf((size.y-rows*57)/2) + 24
	var width := 826 if wide else 404
	var x := floorf((size.x-width)/2)
	_box(Rect2(x+8, top-56, width-16, rows*57+64), Color("12171d"), GOLD, 6)
	_text(Rect2(x+24, top-54, 238, 50), "試裝　/　" + title, GOLD, 18, HORIZONTAL_ALIGNMENT_LEFT)
	if _menu.begins_with("quick"):
		_button(Rect2(x+width-180, top-43, 84, 28), "清空此格", _select.bind(_menu, ""), MUTED, true)
	_button(Rect2(x+width-85, top-43, 64, 28), "取消", func(): _menu = "", MUTED, true)
	for i in choices.size():
		var key = choices[i]
		var r := Rect2(x+20+(400 if i >= rows else 0), top+(i%rows)*57, 386 if wide else 364, 53)
		var entry: Dictionary
		var label: String
		var detail: String
		var extra := ""
		var image := _square(r.position + Vector2(28, 25), 46)
		match _menu:
			"primary", "secondary":
				var gun: Dictionary = DB.Guns.GUNS[key]
				entry = DB.weapon(key, gun.mag)
				image = Rect2(r.position + Vector2(8, 3), Vector2(120, 45))
				label = gun.name
				detail = "T%d　%s　%d 發" % [gun.tier, DB.ITEMS[DB.ammo_id(key)].name, gun.mag]
				if gun.role == "sniper":
					extra = "視距 %d m" % gun.sight_range
				elif gun.get("suppressed", false):
					extra = "消音"
			"helmet":
				var gear: Dictionary = choices[i]
				entry = DB.item(gear.id)
				key = gear.index
				label = gear.name
				detail = _helmet_detail(entry)
			_:
				var kit: Dictionary = DB.ITEMS[key]
				entry = DB.item(key)
				label = kit.name
				detail = "每格 %d 件" % kit.stack
				match key:
					"faust": extra = "單發　8–25 m"
					"at3_disp": extra = "三聯　12–38 m"
					"molotov": extra = "火區 5 秒　13 m"
					"armor_repair_kit": extra = "修補 2 秒"
		_buttons[r] = _select.bind(_menu, key)
		_cell(r, _rarity(entry), r.has_point(_mouse))
		_icon(_art(entry), image)
		var tx := image.end.x + 9
		_text(Rect2(tx, r.position.y, r.end.x-tx-8, 51 if not detail else 27), label, WHITE, 16, HORIZONTAL_ALIGNMENT_LEFT)
		if detail:
			_text(Rect2(tx, r.position.y+24, r.end.x-tx-8, 24), detail, MUTED, 14, HORIZONTAL_ALIGNMENT_LEFT)
		if extra:
			_text(Rect2(tx, r.position.y, r.end.x-tx-12, 27), extra, GOLD, 13, HORIZONTAL_ALIGNMENT_RIGHT)

func _equipment(x: float, y: float) -> void:
	_panel(Rect2(x, y, _gear_width, HEIGHT), "EQUIPMENT")
	x += PAD
	var width := _gear_width - 2*PAD
	var side := floorf((width-2*_gap)/3.0)
	var augment := Rect2(x, y+64, side, side)
	var plate := Rect2(x+(width-side)/2, y+64, side, side)
	var helmet := Rect2(x+width-side, y+64, side, side)
	_picker(augment, DB.item(inv.rig))
	_picker(plate, inv._worn_vest())
	_picker(helmet, inv._worn_helmet())
	var repair := Rect2(plate.end - Vector2(26, -5), Vector2(26, 26))
	_buttons[repair] = _repair
	var hover := repair.has_point(_mouse)
	_box(repair, Color("364f66") if hover else Color("151c24"), BLUE)
	_icon("item_repair", repair.grow(-1))
	if inv.repair_time > 0 or inv.hit_cooldown > 0:
		var busy: bool = inv.repair_time > 0
		var delay: float = inv.repair_time if busy else inv.hit_cooldown
		_badge(repair, "%.1f" % delay, BLUE if busy else GOLD, Color("0d1219e8"), 13)
	if hover:
		_hover(repair, DB.item("armor_repair_kit"), "左鍵使用快捷格修補包　受擊會中斷")
	_weapon_card(Rect2(x, y+206, width, 164), "primary")
	_weapon_card(Rect2(x, y+385, width, 164), "secondary")
	var speed: float = inv.speed_mult(true) * DB.Guns.GUNS[inv.weapon].speed
	draw_line(Vector2(x, y+566), Vector2(x+width, y+566), Color(WHITE, .18))
	_text(Rect2(x, y+566, width, 57), "跑速 ×%.2f" % speed, WHITE, 17, HORIZONTAL_ALIGNMENT_RIGHT)

func _grid(x: float, y: float, source: Array, slots: int, start := 0, locked := 0) -> void:
	var step := _side + _gap
	for i in slots + locked:
		var r := Rect2(x+PAD+(i%4)*step, y+64+floori(i/4.0)*step, _side, _side)
		if i < slots:
			_slot(r, source, start+i)
		else:
			_box(r, Color("39254a"), Color(RARE, .8))
			_icon("ui_lock", _square(r.get_center() - Vector2(0, 10), 33), RARE)
			_text(Rect2(r.position.x, r.end.y-29, _side, 22), "現代甲佔用", RARE, 13)

func _pack(x: float, y: float) -> void:
	var slots: int = inv.pack_capacity()
	_panel(Rect2(x, y, _bag_width, HEIGHT), "BACKPACK", "%d / %d" % [inv.pack.size(), slots], "ui_backpack")
	_grid(x, y, inv.pack, slots, 0, DB.RIGS[inv.rig].slots - slots)
	if not game.village:
		var ammo: Dictionary = DB.ITEMS[DB.ammo_id(inv.weapon)]
		var end := x+_bag_width-PAD
		draw_line(Vector2(x+PAD, y+566), Vector2(end, y+566), Color(WHITE, .18))
		_button(Rect2(end-292, y+580, 124, 29), "%s +%d" % [ammo.name, ammo.stack], _resupply, BLUE, true)
		_button(Rect2(end-158, y+580, 74, 29), "試中彈", _trial.bind(false), MUTED, true)
		_button(Rect2(end-74, y+580, 74, 29), "試陣亡", _trial.bind(true), MUTED, true)

func _passive(r: Rect2, rig: Dictionary) -> void:
	var ink: Color = TIERS[rig.tier] if rig.tier else MUTED
	_panel(r, "PASSIVE PERK")
	_badge(Rect2(r.end.x-56, r.position.y+12, 42, 26), "T%d" % rig.tier, ink, Color(ink, .14))
	var p := r.position + Vector2(PAD, 63)
	var w := r.size.x - 2*PAD
	var band := Rect2(p, Vector2(w, 94))
	_box(band, Color(ink, .08), Color(ink, .30), 5)
	_icon(_art(rig), _square(p + Vector2(46, 47), 74))
	_text(Rect2(p+Vector2(90, 15), Vector2(w-92, 27)), rig.name, MUTED, 15, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Rect2(p+Vector2(90, 41), Vector2(w-92, 38)), _rig_trait(rig), ink, 19, HORIZONTAL_ALIGNMENT_LEFT)
	var condition := "每次以新兵身分出戰獲發一件"
	if rig.detect_mult < 1:
		condition = "未警戒巡兵　慢走、蹲下或靜止時生效"
	elif rig.speed_mult > 1:
		condition = "奔跑時提升移速與閃避"
	_text(Rect2(p+Vector2(0, 105), Vector2(w, 30)), condition, WHITE, 14)
	_text(Rect2(p+Vector2(0, 136), Vector2(w, 30)), _perk_detail(rig), MUTED, 14)

func _right(x: float, y: float) -> void:
	var rig: Dictionary = DB.RIGS[inv.rig]
	var slots: int = inv.augmented_capacity()
	# Only Tactical T3 needs two rows in both sections.
	var quick_wrap: bool = inv.quick.size() > 3
	var tight := quick_wrap and slots > 3
	var side := 72 if tight else _side
	var gap := 8 if tight else _gap
	var step := side + gap
	var left := x + (_right_width - 3*side - 2*gap)*.5
	var quick_height := 220 if tight else (248 if quick_wrap else 186)
	var used := 0
	for item: Dictionary in inv.quick:
		if item:
			used += 1
	_panel(Rect2(x, y, _right_width, quick_height), "QUICK USE", "%d / %d" % [used, inv.quick.size()])
	_tactics(Vector2(left, y+58), side, gap)
	if quick_wrap:
		var hint := Rect2(left+step, y+58+step, 2*side+gap, side)
		_text(Rect2(hint.position, Vector2(hint.size.x, side*.5)), "Q / E", MUTED, 16, HORIZONTAL_ALIGNMENT_CENTER, true)
		_text(Rect2(hint.position+Vector2(0,side*.5), Vector2(hint.size.x, side*.5)), "Tactical T%d 自動補格" % rig.tier, GREEN, 14)
	else:
		var hint := Rect2(left, y+149, _right_width-2*PAD, 26)
		_text(hint, "Q / E", MUTED, 16, HORIZONTAL_ALIGNMENT_LEFT, true)
		if rig.auto_refill:
			_text(hint, "Tactical T%d 自動補格" % rig.tier, GREEN, 14, HORIZONTAL_ALIGNMENT_RIGHT)
	var middle := Rect2(x, y+quick_height+12, _right_width, 441-quick_height)
	if slots:
		_panel(middle, "AUGMENTED SLOTS", "%d / %d" % [inv.augmented_slots.size(), slots])
		var top := middle.position.y + 58
		for i in slots:
			var cell := Rect2(left+(i%3)*step, top+floori(i/3.0)*step, side, side)
			_slot(cell, inv.augmented_slots, i)
		var note := Rect2(left, top+side, _right_width-2*PAD, middle.end.y-top-side)
		if slots > 3:
			note = Rect2(left+step, top+step, 2*side+gap, side)
		var detail: String = {"ammo": "換彈優先取用，發射器彈藥除外", "loot": "拾取時優先存放", "kit": "道具及修補包"}[rig.special]
		var line := Rect2(note.get_center() - Vector2(note.size.x*.5, 24), Vector2(note.size.x, 24))
		_text(line, _rig_trait(rig), TIERS[rig.tier], 15)
		line.position.y += 24
		_text(line, detail, MUTED, 14)
	else:
		_passive(middle, rig)
	var count: int = inv.safe.size()
	var capacity: int = rig.safe
	_safe_rect = Rect2(x, y+465, _right_width, HEIGHT-465)
	var total := "%d / %d" % [count, capacity] if capacity and count <= capacity else ""
	_panel(_safe_rect, "SAFE POCKET", total, "ui_lock", GOLD)
	if count > capacity:
		_text(Rect2(x+_right_width-PAD-60, y+465, 60, 52), "只可取回", GOLD, 14, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in maxi(count, capacity):
		_slot(Rect2(x+PAD+i*(_side+_gap), y+527, _side, _side), inv.safe, i)
	if not capacity and not count:
		_text(Rect2(x, y+515, _right_width, 110), "此模板沒有保險格", MUTED, 15)

func _loot_x() -> float:
	return size.x - origin().x - _bag_width + roundf(_slide)

func restore_rect() -> Rect2:
	return Rect2(_loot_x()+PAD, origin().y+568, _bag_width-2*PAD, 43)

func _loot_icon() -> String:
	if loot.crate:
		return "ui_crate"
	return "ui_corpse" if loot.personal else "ui_loot_bag"

func _target(x: float, y: float) -> void:
	var count: int = loot.items.size()
	var corpse: bool = loot.get("corpse", false)
	var intact: bool = corpse and count > 0 and loot.items[0].get("size_before", 0) == count
	_panel(Rect2(x, y, _bag_width, HEIGHT), "LOOT", "", _loot_icon())
	_text(Rect2(x+114, y, _bag_width-246, 52), loot.title, MUTED, 16, HORIZONTAL_ALIGNMENT_LEFT)
	var pages := maxi(ceili(count / float(PAGE)), 1)
	_page = mini(_page, pages-1)
	var end := x+_bag_width-PAD
	if pages > 1:
		_button(Rect2(end-112, y+10, 31, 30), "<", func(): _page = posmod(_page-1, pages))
		_text(Rect2(end-81, y, 50, 52), "%d/%d" % [_page+1, pages])
		_button(Rect2(end-31, y+10, 31, 30), ">", func(): _page = posmod(_page+1, pages))
	else:
		_text(Rect2(end-88, y, 88, 52), "%d 組" % count, MUTED, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	var rows := ceili((count - _page*PAGE) / 4.0)
	_grid(x, y, loot.items, clampi(rows*4, 8, PAGE), _page*PAGE)
	var half := (_bag_width-2*PAD-10)*.5
	var top := y + (516 if intact else 568)
	if corpse:
		var hint := "逐件拾取後，無法一鍵換回全裝" if intact else "裝備袋已拆開，請逐件拾取"
		_text(Rect2(x+PAD, top-38, _bag_width-2*PAD, 32), hint, GOLD, 15)
	_button(Rect2(x+PAD, top, half, 43), "只拾值錢貨",
		_collect.bind(true) if count else null, WHITE if count else GREY)
	_button(Rect2(end-half, top, half, 43), "全部拾取" if count else "已搜清",
		_collect if count else null, WHITE if intact else (GOLD if count else GREY))
	if intact:
		_button(restore_rect(), "一鍵換回全裝", _recover, GOLD)

func origin() -> Vector2:
	var width := _gear_width + _bag_width + _right_width + 2*_gutter
	if loot:
		width += _bag_width + _gutter
	return ((size - Vector2(width, HEIGHT)) / 2).floor()

func _bar(x: float, y: float, width: float) -> void:
	_box(Rect2(x, y-62, width, 50), PANEL, Color("71808d99"), 5)
	for i in 3:
		var p := Vector2(x+20+i*10, y-24)
		draw_line(p, p+Vector2(10, -26), GOLD, 6, true)
	_text(Rect2(x+71, y-62, 180, 50), "裝備與搜刮" if loot else "裝備管理", WHITE, 22, HORIZONTAL_ALIGNMENT_LEFT)
	draw_circle(Vector2(x+236, y-37), 4, GREEN)
	var title: String = game.hud.music_notice()
	if title.is_empty():
		title = "村莊爭奪" if game.village else "實戰訓練"
	_text(Rect2(x+249, y-62, width-570, 50), title, MUTED, 16, HORIZONTAL_ALIGNMENT_LEFT)
	for i in 2:
		var left := x+width-305+i*150
		var ink := GOLD if i else WHITE
		draw_line(Vector2(left, y-50), Vector2(left, y-24), Color("ffffff33"))
		_text(Rect2(left+21, y-62, 44, 50), "RP" if i else "EXP", ink, 16, HORIZONTAL_ALIGNMENT_LEFT, true)
		_text(Rect2(left+63, y-62, 78, 50), str(game.field.rp if i else game.field.exp), ink, 24, HORIZONTAL_ALIGNMENT_LEFT, true)
	_box(Rect2(x, y+HEIGHT+12, width, 46), PANEL, Color("71808d99"), 5)
	var tip := "拖曳移動　拖出丟棄　雙擊 / Ctrl + 左鍵快轉或使用　右鍵保險箱"
	if _dragging:
		tip = "鬆手丟棄" if _outside() else "拖到背囊、專屬格、保險箱或裝備格　放回原位取消"
	elif _notice:
		tip = _notice
	elif inv.repair_time > 0:
		tip = "正在修補防彈衣　%.1f 秒" % inv.repair_time
	_text(Rect2(x+20, y+HEIGHT+12, width-223, 46), tip, RED if _notice and _error else WHITE, 16, HORIZONTAL_ALIGNMENT_LEFT)
	_text(Rect2(x+width-186, y+HEIGHT+12, 166, 46), "I  /  F  /  Esc　關閉", MUTED, 16, HORIZONTAL_ALIGNMENT_RIGHT)

func _process(dt: float) -> void:
	if _slide > 0 and _held.is_empty():
		var old_x := _loot_x()
		_slide = move_toward(_slide, 0.0, dt*210.0)
		if _selected.position.x >= old_x:
			_selected.position.x += _loot_x() - old_x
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
	if _layout_rig != inv.rig or _layout_pack != inv.pack_capacity():
		_layout_rig = inv.rig
		_layout_pack = inv.pack_capacity()
		_positions.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color("050b16ca"))
	var p := origin()
	_bar(p.x, p.y, size.x - 2*p.x)
	_equipment(p.x, p.y)
	var bag_x := p.x + _gear_width + _gutter
	_pack(bag_x, p.y)
	_right(bag_x + _bag_width + _gutter, p.y)
	if loot:
		_target(_loot_x(), p.y)
	if _menu != "":
		_options()
		return
	if _selected.has_area():
		draw_rect(_selected.grow(2), GOLD, false, 2)
	if _dragging and _held.item:
		var target := _target_at_mouse()
		if target:
			var blocked: bool = target.get("external", false) or (is_same(target.get("source"), inv.safe) and not DB.allowed(_held.item))
			if is_same(target.get("source"), inv.augmented_slots):
				blocked = not DB.fits_augmented(inv.rig, _held.item)
			draw_rect(target.rect, RED if blocked else GOLD, false, 3)
		var span := Vector2(128, 48) if _held.item.id == "weapon" else Vector2(68, 68)
		var ghost := Rect2(_mouse - span / 2, span)
		_icon(_art(_held.item), Rect2(ghost.position + Vector2(3, 5), span), Color("00000077"))
		_icon(_art(_held.item), ghost, Color("ffffffc7"))
	elif not _tip.is_empty():
		_tooltip()
