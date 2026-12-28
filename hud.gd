extends Control

const PANEL := Color("14241ff4")
const STRIP := Color("10171e9e")
const LIGHT := Color("fff9e9")
const MUTED := Color("cad3c8")
const GOLD := Color("ffd17d")
const MINT := Color("9beab6")
const DANGER := Color("ff976d")
const PAUSE_HEIGHT := 620
const SHADOW := Color("101912d4")
const ITEMS := {"medkit": "急救包", "grenade": "手榴彈", "flash": "閃光彈", "smoke": "煙霧彈"}
const ROUTE := -1
const JOIN_ATTACK := -2
const JOIN_DEFEND := -3
const HELP := -4
const RESUME := -5
const SETUP := -6
const GUN := -16 # GUN + slot
const ROUTES := {"random": "隨機", "west": "西路", "north": "北路", "south": "南路", "split": "雙路夾擊"}
const LEVELS := ["簡單", "普通", "困難"]
const RIFLE := [
	Vector2(2,21),Vector2(31,18),Vector2(38,14),Vector2(47,14),Vector2(47,11),
	Vector2(52,11),Vector2(52,14),Vector2(86,14),Vector2(86,17),Vector2(103,17),
	Vector2(103,13),Vector2(106,13),Vector2(106,17),Vector2(114,17),Vector2(114,21),
	Vector2(87,21),Vector2(87,23),Vector2(58,23),Vector2(58,26),Vector2(47,26),
	Vector2(47,23),Vector2(36,23),Vector2(4,33),Vector2(2,21)]
const SMG := [
	Vector2(2,12),Vector2(7,12),Vector2(7,14),Vector2(35,11),Vector2(35,9),
	Vector2(40,9),Vector2(40,6),Vector2(44,6),Vector2(44,9),Vector2(79,9),
	Vector2(79,12),Vector2(102,12),Vector2(102,8),Vector2(106,8),Vector2(106,12),
	Vector2(113,12),Vector2(113,17),Vector2(79,17),Vector2(79,21),Vector2(73,21),
	Vector2(75,39),Vector2(67,39),Vector2(65,21),Vector2(49,21),Vector2(44,34),
	Vector2(33,34),Vector2(38,20),Vector2(34,20),Vector2(34,16),Vector2(7,18),
	Vector2(7,23),Vector2(2,23),Vector2(2,12)]
const SHOTGUN := [
	Vector2(2,20),Vector2(30,18),Vector2(37,13),Vector2(56,13),Vector2(56,15),
	Vector2(110,15),Vector2(110,20),Vector2(102,20),Vector2(102,24),Vector2(90,24),
	Vector2(90,28),Vector2(62,28),Vector2(62,24),Vector2(37,24),Vector2(5,34),Vector2(2,20)]
const PISTOL := [
	Vector2(24,8),Vector2(30,8),Vector2(32,5),Vector2(39,5),Vector2(42,9),
	Vector2(66,9),Vector2(66,12),Vector2(88,12),Vector2(88,9),Vector2(92,9),
	Vector2(92,17),Vector2(66,17),Vector2(66,20),Vector2(57,20),Vector2(54,26),
	Vector2(43,26),Vector2(36,39),Vector2(19,39),Vector2(30,17),Vector2(24,16),Vector2(24,8)]

var game
var credits := false
var music_until := 0
var face := SystemFont.new()
var heavy := SystemFont.new()
var narrow := SystemFont.new()
var button_frame := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.font_names = PackedStringArray(["Microsoft JhengHei", "PingFang TC", "Segoe UI Symbol", "Noto Sans TC", "Noto Sans CJK TC"])
	heavy.font_names = face.font_names
	heavy.font_weight = 700
	narrow.font_names = PackedStringArray(["Bahnschrift", "Arial"])
	narrow.font_weight = 700
	button_frame.set_border_width_all(1)

func _label(x: float, y: float, title: String, pixels: int, color := LIGHT, font: Font = null, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var chosen := font if font else face
	draw_string(chosen, Vector2(x, y+2), title, align, w, pixels, SHADOW)
	draw_string(chosen, Vector2(x, y), title, align, w, pixels, color)

func _card(x: float, y: float, w: float, h: float) -> void:
	draw_rect(Rect2(x+2, y+4, w, h), Color(0,0,0,0.14))
	draw_rect(Rect2(x, y, w, h), PANEL)

func _draw() -> void:
	if not game or not game.is_node_ready():
		return
	var f = game.field
	var done: bool = not f and game.hits == game.props.plates.size()
	if game.paused or done:
		_overlay()
		return
	if game.loadout_ui and game.loadout_ui.opened:
		return
	if f:
		_identifiers(f)
	var song := music_notice()
	if song:
		var width := heavy.get_string_size(song, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28
		var left := (size.x-width)/2
		draw_rect(Rect2(left, 92, width, 32), STRIP)
		_label(left+14, 114, song, 16, LIGHT, heavy)
	var y := size.y
	if game.demo_mode or not f:
		var points := PackedVector2Array([Vector2(0,y-110), Vector2(size.x,y-110), Vector2(size.x,y), Vector2(0,y)])
		var clear := Color(SHADOW, 0)
		draw_polygon(points, PackedColorArray([clear, clear, Color("09140efc"), Color("09140efc")]))
	if game.village:
		_battle(f)
		if game.spectating or f.winner >= 0:
			return
	else:
		_training(f)
	if not game.loadout_ui:
		_ammo(y-39, f and f.equipped)
	if f:
		_field_status(f)
	else:
		_label(size.x-332, y-32, "%d / 5" % game.hits, 30, MINT, narrow)
		_label(size.x-230, y-32, "%05.1f s" % game.elapsed, 28, LIGHT, narrow, 190, HORIZONTAL_ALIGNMENT_RIGHT)
		var msg := "擊倒 5 個鋼靶    ·    第一槍開始計時" if not game.shots else "空白鍵  換靶     T  重試"
		if game.long_range and not game.shots:
			msg = "10 – 35 m    ·    按 5 停穩再貼邊"
		if game.camera.unproject_position(game.marker.position).y < y - 80:
			_label(0, y-33, msg, 21, LIGHT, heavy, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if game.avatar.dive_left > 0 or (f and (f.me.condition != "ready" or f.vaulting)):
		return
	if f and f.equipped:
		_item_cursor(f)
	else:
		_reticle()
	if f and f.vault_hint != "":
		var feet: Vector2 = game.camera.unproject_position(game.player.position)
		if Rect2(Vector2.ZERO, size).has_point(feet):
			_key_hint(feet, f.vault_hint, true)
	if (not f or not f.equipped) and game.ammo[game.weapon] == 0 and game.reload_time <= 0:
		_key_hint(game.reticle(), "R" if game.spare_rounds() else "無彈")

# Key, hit rectangle, label and accent. Drawing and input share the same layout.
func battle_buttons() -> Array:
	if game.paused and not game.demo_mode:
		if credits:
			return []
		var row := (size.y-PAUSE_HEIGHT)/2 + 505
		return [
			[KEY_BRACKETLEFT, Rect2(size.x/2-290, row, 112, 42), "<  上一首", GOLD],
			[KEY_BRACKETRIGHT, Rect2(size.x/2+178, row, 112, 42), "下一首  >", GOLD]]
	if game.demo_mode and game.paused:
		var centre := size / 2
		if game.guide:
			var resume := "進入戰場設定" if game.spectating else "繼續戰鬥"
			return [[RESUME, Rect2(centre + Vector2(-122, 122), Vector2(244, 48)), resume, MINT]]
		var x := centre.x - 130
		var y := centre.y - 96
		return [
			[RESUME, Rect2(x, y, 260, 44), "繼續", MINT],
			[KEY_T, Rect2(x, y+52, 260, 44), "重開", GOLD],
			[SETUP, Rect2(x, y+104, 260, 44), "返回觀戰設定", LIGHT],
			[KEY_M, Rect2(x, y+156, 260, 44), "M   開啟配樂" if game.sounds.music_muted else "M   關閉配樂", LIGHT],
			[KEY_Q, Rect2(x, y+208, 260, 44), "離開遊戲", DANGER]]
	var right := size.x - 26
	var buttons := []
	if game.demo_mode:
		buttons.append([HELP, Rect2(right-46, 20, 46, 46), "?", GOLD])
		right -= 54
	if game.spectating:
		buttons.append_array([
			[KEY_F10, Rect2(26, 20, 149, 46), ("對稱擂台" if game.mirrored else "波蘭大村") + "   ▾", GOLD],
			[KEY_EQUAL, Rect2(183, 20, 101, 46), "%dv%d  ▾" % [game.formation.attack, game.formation.defend], LIGHT]])
		if game.demo_mode:
			var bar := _gun_bar()
			for i in game.WeaponData.GUNS.size():
				var gun: Dictionary = game.WeaponData.GUNS[i]
				var title := "狙擊" if gun.role == "sniper" else str(gun.name)
				var rect := Rect2(bar.position.x+8+i*96, bar.position.y+7, 92, 40)
				buttons.append([GUN+i, rect, title, GOLD if game.selected_gun == i else LIGHT])
		else:
			buttons.append([KEY_F9, Rect2(right-100, 20, 100, 46), "←  返回", LIGHT])
			right -= 108
		buttons.append_array([
			[JOIN_ATTACK, Rect2(right-340, 20, 112, 46), "▶ 攻方落場", MINT],
			[JOIN_DEFEND, Rect2(right-220, 20, 112, 46), "▶ 守方落場", DANGER],
			[KEY_T, Rect2(right-100, 20, 100, 46), "↻  重開", GOLD]])
		if not game.mirrored:
			var route: String = ROUTES[game.formation.approach]
			buttons.append([ROUTE, Rect2(292, 20, 182, 46), "進攻: %s   ▾" % route, LIGHT])
	else:
		buttons.append([KEY_TAB, Rect2(right-88, 20, 88, 46 if game.demo_mode else 38), "觀戰", MINT])
	if game.field.winner >= 0:
		buttons.append([KEY_T, Rect2(size.x/2-94, size.y-68, 188, 46), "↻  再戰一場", GOLD])
	return buttons

func _gun_bar() -> Rect2:
	var width: float = game.WeaponData.GUNS.size() * 96 + 12
	return Rect2((size.x-width)/2, size.y - (178 if game.field.winner >= 0 else 122), width, 54)

func _buttons() -> void:
	for button in battle_buttons():
		_button(button[0], button[1], button[2], button[3])

func _button(key: int, rect: Rect2, title: String, accent: Color) -> void:
	var hover := rect.has_point(game.mouse)
	var gun := key >= GUN and key < SETUP
	var primary: bool = key in [JOIN_ATTACK, JOIN_DEFEND, RESUME] or (gun and key == GUN + game.selected_gun)
	var bg := accent if primary else PANEL.lerp(accent, 0.08)
	button_frame.set_corner_radius_all(20 if gun else 4)
	button_frame.bg_color = bg.lightened(0.21) if hover else bg
	button_frame.border_color = accent if hover else Color(accent, 0.48)
	draw_style_box(button_frame, rect)
	if not gun:
		draw_line(rect.position + Vector2(4,2), Vector2(rect.end.x - 4, rect.position.y + 2), Color(LIGHT, 0.2))
	var pixels := 18 if rect.size.y > 40 else 16
	var pos := Vector2(rect.position.x, rect.get_center().y + pixels * 0.36)
	if primary:
		draw_string(heavy, pos, title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, pixels, PANEL)
	else:
		_label(pos.x, pos.y, title, pixels, accent, heavy, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func objective_status() -> Dictionary:
	if not game.village or game.demo_mode or game.field.winner >= 0:
		return {}
	var f = game.field
	var side: int = 0 if game.spectating else game.player_side
	return {"name": "中央路口" if game.mirrored else "井邊路口",
		"allies": f.inside[side], "enemies": f.inside[1-side],
		"progress": clampf(f.held / f.HOLD, 0, 1)}

func _objective(f, x: float) -> void:
	var point := objective_status()
	var defending: bool = not game.spectating and game.player_side == 1
	var side := int(defending)
	var ours := "攻方" if game.spectating else ("我守" if defending else "我攻")
	var theirs := "守方" if game.spectating else ("敵攻" if defending else "敵守")
	var attack_color := DANGER if defending else MINT
	draw_rect(Rect2(x-174,14,348,68), STRIP)
	_label(x-160,35,"%s  %d" % [ours, f.strength[side]],16,MINT,heavy)
	_label(x-96,35,"%s   ·   %d s" % [point.name, ceili(f.remaining)],18,LIGHT,heavy,192,HORIZONTAL_ALIGNMENT_CENTER)
	_label(x+96,35,"%d  %s" % [f.strength[1-side], theirs],16,DANGER,heavy,64,HORIZONTAL_ALIGNMENT_RIGHT)
	# The split reflects headcount. Only an attacking majority advances the timer.
	_label(x-160,55,"圈內  %d" % point.allies,14,MINT,heavy)
	_label(x+96,55,"%d  圈內" % point.enemies,14,DANGER,heavy,64,HORIZONTAL_ALIGNMENT_RIGHT)
	var total: int = point.allies + point.enemies
	draw_rect(Rect2(x-94,46,188,5), DANGER if total else Color(MUTED, 0.32))
	if point.allies:
		draw_rect(Rect2(x-94,46,188.0 * point.allies / total,5), MINT)
	draw_rect(Rect2(x-1,44,2,9), LIGHT)
	_label(x-160,75,"奪點  %.1f / %d s" % [f.held, f.HOLD],14,attack_color,heavy)
	draw_rect(Rect2(x-46,67,206,4), Color(MUTED, 0.32))
	if point.progress > 0:
		draw_rect(Rect2(x-46,67,206 * point.progress,4), attack_color)

func _battle(f) -> void:
	var x := size.x / 2
	var defending: bool = not game.spectating and game.player_side == 1
	# A downward look can put the soldier under the scorecard.
	var score := (Rect2(x-215, 20, 430, 46) if game.demo_mode else Rect2(x-174, 14, 348, 68)).grow(20)
	var clear := not score.has_point(game.mouse) and not score.grow(28).has_point(game.camera.unproject_position(game.marker.position))
	if not game.demo_mode and f.winner < 0:
		if game.spectating or not game.observing or clear:
			_objective(f, x)
	elif game.spectating or f.winner >= 0 or not game.observing or clear:
		_card(x-215, 20, 430, 46)
		var attack := "突破" if game.spectating or defending else "你攻"
		_label(x-194,50,"%s    %d" % [attack, f.strength[0]],22,DANGER if defending else MINT,heavy)
		_label(x-50,53,"%02d" % ceili(f.remaining),31,LIGHT,narrow,100,HORIZONTAL_ALIGNMENT_CENTER)
		_label(x+84,50,"%d    %s" % [f.strength[1], "你守" if defending else "防守"],22,MINT if defending else DANGER,heavy,110,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(x-215,62,430 * minf(1,f.held / f.HOLD),4),GOLD)
	if game.demo_mode and game.spectating:
		button_frame.set_corner_radius_all(27)
		button_frame.bg_color = Color(PANEL, 0.87)
		button_frame.border_color = Color(GOLD, 0.4)
		draw_style_box(button_frame, _gun_bar())
	_buttons()
	if f.winner >= 0:
		_label(0,size.y-83,"攻方突破" if f.winner == 0 else "守方守住據點",24,LIGHT,heavy,size.x,HORIZONTAL_ALIGNMENT_CENTER)
	elif game.demo_mode and game.spectating:
		_label(0,size.y-32,"攻方喺據點圈內人數連續佔優 %d 秒即突破" % f.HOLD,22,LIGHT,heavy,size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _training(f) -> void:
	var title: String = "實戰訓練    ·    "+LEVELS[f.difficulty] if f else ("移動靶" if game.moving_targets else "固定靶")
	if game.long_range:
		title = "長距離    ·    " + title
	var top := title+"     /     F1  操作     F2  "+("靶場" if f else "實戰訓練")+"     F9  波蘭大村"
	var span := heavy.get_string_size(top, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	# Leave a clear shot when the mouse reaches either top corner.
	var cursor: Vector2 = game.reticle()
	if not game.observing or cursor.y > 105 or cursor.x > span + 115:
		draw_rect(Rect2(22,16,span+26,32), STRIP)
		draw_rect(Rect2(22,16,3,32), GOLD)
		_label(36,38,top,16,LIGHT,heavy)
	var tips := "狙擊槍貼邊望遠     F4  %s" % ("短靶" if game.long_range else "長靶")
	if game.observing:
		tips = _gun_name() + "    ·    視野 %d m" % game.sight_range()
	elif f and f.show_hitboxes:
		tips = "F6  命中範圍     金色  頭     青色  身"
	var width := heavy.get_string_size(tips, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24
	if not game.observing or cursor.y > 105 or cursor.x < size.x-width-175:
		draw_rect(Rect2(size.x-width-22,16,width,32), STRIP)
		_label(size.x-width-10,38,tips,16,GOLD if game.observing else LIGHT,heavy)

func _key_hint(anchor: Vector2, text: String, at_feet := false) -> void:
	var font := narrow if text in ["R", "Space"] else heavy
	var pixels := 19 if text == "R" else 16
	var width := ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x) + 14.0
	var offset := Vector2(-width * 0.5, maxf(16, size.x * 0.54 / game.camera.size + 4)) if at_feet else Vector2(22, 21)
	var pos := anchor + offset
	if pos.x + width + 5 > size.x:
		pos.x = anchor.x - offset.x - width
	if pos.y > size.y - 108:
		pos.y = anchor.y - (120 if at_feet else 50)
	pos = pos.clamp(Vector2(4, 68), size - Vector2(width + 4, 108)).round()
	draw_rect(Rect2(pos, Vector2(width, 26)), Color(0, 0, 0, 0.92))
	draw_string(font, pos + Vector2(0, 19), text, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, Color.WHITE)

func _gun_name() -> String:
	return game.WeaponData.GUNS[game.weapon].name

func _ammo(y: float, stowed: bool) -> void:
	var slot: int = game.weapon
	var rounds: int = game.ammo[slot]
	var spare: int = game.spare_rounds()
	var tint := MUTED if stowed else LIGHT
	draw_set_transform(Vector2(38,y-21))
	var gun: Dictionary = game.WeaponData.GUNS[slot]
	var shape := RIFLE
	match gun.role:
		"smg", "lmg": shape = SMG
		"shotgun": shape = SHOTGUN
		"pistol": shape = PISTOL
	var outline := PackedVector2Array(shape)
	draw_polyline(outline, SHADOW, 5, true)
	draw_polyline(outline, tint, 2.5, true)
	if gun.role in ["smg", "lmg"]:
		draw_polyline(PackedVector2Array([Vector2(47,27),Vector2(56,27),Vector2(59,21)]), tint, 2, true)
	elif gun.role != "pistol":
		draw_polyline(PackedVector2Array([Vector2(37,23),Vector2(41,29),Vector2(47,26)]), tint, 2, true)
	match gun.role:
		"semi":
			draw_rect(Rect2(49,24,14,11),tint,false,2.5)
		"shotgun":
			for x in range(66,90,5):
				draw_line(Vector2(x,21),Vector2(x,27),tint,1.5)
		"sniper":
			draw_line(Vector2(33,5),Vector2(74,5),tint,5,true)
			draw_line(Vector2(74,1),Vector2(74,9),tint,5,true)
			draw_line(Vector2(40,6),Vector2(40,14),tint,3,true)
			draw_line(Vector2(61,6),Vector2(61,14),tint,3,true)
		"lmg":
			draw_rect(Rect2(57,19,24,19),tint)
			draw_line(Vector2(101,15),Vector2(124,15),tint,4,true)
			draw_polyline(PackedVector2Array([Vector2(87,36),Vector2(96,17),Vector2(108,36)]),tint,2.5,true)
		"pistol":
			draw_line(Vector2(32,23),Vector2(26,35),tint,3,true)
			draw_line(Vector2(44,20),Vector2(57,20),tint,2,true)
	draw_set_transform(Vector2.ZERO)
	_label(161, y+13, str(rounds), 40, GOLD if rounds == 0 else tint, narrow, 52, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(221, y+12, "/  %d" % spare, 26, tint, narrow)
	if game.reload_time > 0:
		draw_rect(Rect2(38,y+25,250,4),Color("606e68"))
		draw_rect(Rect2(38,y+25,250*(1-game.reload_time/gun.reload),4),GOLD)

func _demo_gear(f, y: float) -> void:
	var x := size.x*0.273
	var ink := GOLD if f.equipped else LIGHT
	draw_rect(Rect2(x,y-22,29,27),ink,false,1.5)
	_label(x,y-1,"E",20,ink,narrow,29,HORIZONTAL_ALIGNMENT_CENTER)
	if f.kit == "smoke":
		draw_rect(Rect2(x+41, y-17, 13, 20), ink, false, 2)
		draw_rect(Rect2(x+44, y-21, 7, 4), ink)
		draw_rect(Rect2(x+41, y-10, 13, 6), ink)
		x += 22
	_label(x+41,y, "%s  × %d" % [ITEMS[f.kit],f.stock[f.kit]],22,ink,heavy)
	_label(x+190,y-1,"Q  切換",17,MUTED,heavy)
	var me = f.me
	x = size.x*0.54
	_label(x,y,"盔  %d     甲  %d" % [me.helmet,me.vest],21,LIGHT,heavy)
	var status := "餘 %d 層" % (me.vest_hits_left + 1) if me.vest else "無甲"
	_label(x+155,y,status,18,MINT if me.vest == 2 else GOLD,heavy)
	_label(size.x-349,y,"EXP  %d      RP  %d" % [f.exp,f.rp],25,GOLD,narrow,309,HORIZONTAL_ALIGNMENT_RIGHT)

func _loot_hint() -> String:
	var nearest: Dictionary = game.field.nearby_loot()
	for target in game.field.loot:
		if not target.corpse or is_same(nearest, target):
			continue
		var point: Vector3 = target.node.global_position
		var p: Vector2 = game.camera.unproject_position(point)
		var delta: Vector3 = point - game.player.position
		var compass := ["東", "東南", "南", "西南", "西", "西北", "北", "東北"]
		var title := "%s  %s  %.0f m" % [target.title, compass[roundi(atan2(delta.z, delta.x) * 4 / PI)], delta.length()]
		var w := ceilf(heavy.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 24
		var pos := (p + Vector2(-w/2, -63)).clamp(Vector2(8, 92), size - Vector2(w + 8, 166)).round()
		draw_rect(Rect2(pos, Vector2(w, 30)), STRIP)
		_label(pos.x, pos.y+21, title, 16, GOLD, heavy, w, HORIZONTAL_ALIGNMENT_CENTER)
	if nearest:
		return "F   搜刮  " + nearest.title
	return "F   裝備架" if game.field.at_rack() else ""

func _field_status(f) -> void:
	var y := size.y-32
	var progress_y := size.y - (84 if game.demo_mode else 23)
	var me = f.me
	var nearby := ""
	if game.demo_mode:
		_demo_gear(f, y)
	elif me.condition == "ready":
		nearby = _loot_hint()
	if me.condition == "ready" and (me.braced if game.village else game.braced):
		var p := Vector2(size.x*0.54 + 230, y - 10) if game.demo_mode else Vector2(33, size.y - 128)
		draw_polyline(PackedVector2Array([p+Vector2(-7,-7),p+Vector2(7,-7),p+Vector2(7,3),
			p+Vector2(0,9),p+Vector2(-7,3),p+Vector2(-7,-7)]),MINT,2,true)
		_label(p.x+15,p.y+10,"掩體",18,MINT,heavy)
	match me.condition:
		"dead":
			_center_note("陣亡    ·    按 T 重試" if game.demo_mode else "陣亡    ·    Space  免費新兵重生     T  重開", DANGER)
		"down":
			_center_note(_wound_note(f), MINT if f.medic_time > 0 else DANGER)
			if f.medic_time > 0:
				draw_rect(Rect2(size.x/2-100,progress_y,200*f.medic_time/(1.5 if game.village else 2.0),4),MINT)
		"stun":
			_center_note("暈眩    %.1f s" % me.time_left, GOLD)
		_:
			if f.equipped and f.kit == "medkit" and not f.patients.is_empty() and f.stock.medkit > 0:
				var hostile: bool = f.patients.any(func(unit): return unit.team == "enemy")
				var hint := "救援中" if f.progress > 0 else "按住左鍵"
				hint += "    ·    1 包救 %d 人" % f.patients.size()
				if hostile:
					hint += "    ·    包括敵兵，會反擊"
				_center_note(hint, DANGER if hostile else MINT)
				if f.progress > 0:
					draw_rect(Rect2(size.x/2-100,progress_y,200*f.progress,4),MINT)
			elif f.notice != "":
				_center_note(f.notice, LIGHT)
			elif nearby != "":
				_center_note(nearby, GOLD)
			elif not game.observing:
				_nearby_hint(f)

func _wound_note(f) -> String:
	if f.medic_time > 0:
		return "救護兵急救中    ·    保持原位"
	var timer := "重傷    %d s    ·    " % ceili(f.me.time_left)
	if not game.village:
		if f.medic.condition in ["down", "dead"]:
			return timer + "救護兵無法施救    ·    T 重試"
		return timer + "WASD 爬向救護兵    ·    T 重試"
	var sheltered: bool = f.aid_sheltered
	if not sheltered and f.me.suppressed_age <= f.THREAT_WINDOW:
		return timer + "火線暴露，繼續爬入掩體"
	if f.me.velocity.is_zero_approx() and f.units.any(func(u):
			return u.team == "ally" and u.condition == "ready" and u.kits and u.intent.get("move_target") == f.me.position):
		return timer + ("已入掩體，" if sheltered else "") + "隊友過緊嚟"
	return timer + ("已入掩體，等待救援" if sheltered else "已呼救    ·    WASD 爬去掩體")

func _nearby_hint(f) -> void:
	for unit in f.units:
		var dist: float = game.player.position.distance_to(unit.position)
		if unit.visible and unit.team == "enemy" and unit.condition == "ready" and dist <= 1.95 and not f.equipped:
			_center_note("瞄準近身敵兵    ·    V  近戰", GOLD)
			return
	if f.patients.is_empty() or f.stock.medkit <= 0:
		return
	var hint := "E  急救包" if f.kit == "medkit" else "Q  轉到急救包"
	if f.patients.any(func(unit): return unit.team == "enemy"):
		_center_note(hint+"    ·    敵兵獲救後會反擊", DANGER)
	else:
		_center_note(hint+"    ·    救援友軍 × %d" % f.patients.size(), MINT)

func _center_note(s: String, ink: Color) -> void:
	if not game.demo_mode:
		var w := ceilf(heavy.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 26
		draw_rect(Rect2((size.x-w)/2, size.y-53, w, 30), STRIP)
		_label(0,size.y-32,s,16,ink,heavy,size.x,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var span := heavy.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 40
	_card((size.x-span)/2, size.y-125, span, 43)
	_label(0,size.y-96,s,19,ink,heavy,size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _cross(at: Vector2, tint: Color, length: float) -> void:
	for axis in [Vector2.RIGHT,Vector2.UP]:
		draw_line(at-axis*length,at+axis*length,tint,4,true)

func _identifiers(f) -> void:
	var cam: Camera3D = game.camera
	var radius := clampf(size.x / cam.size * 0.52, 8, 13)
	var markers: Array[Vector2] = []
	if f.show_hitboxes and f.me.condition != "dead":
		_hitboxes(f.me,cam)
	for unit in f.units:
		if unit.condition == "dead" or not unit.visible:
			continue
		if f.show_hitboxes:
			_hitboxes(unit,cam)
		var prone: bool = unit.condition != "ready"
		var p := cam.unproject_position(unit.position+Vector3.UP*(0.8 if prone else 2.05)) - Vector2(0,radius + 5)
		var enemy: bool = unit.team == "enemy"
		var ink := DANGER if enemy else MINT
		if f.me and f.me.condition == "down" and unit == f.medic and not prone:
			p = p.clamp(Vector2(55,100), size-Vector2(55,160))
			_card(p.x-46,p.y-17,92,34)
			_label(p.x-46,p.y+6,"救護兵",18,MINT,heavy,92,HORIZONTAL_ALIGNMENT_CENTER)
			continue
		if prone or unit.team == "medic" or (not game.village and enemy and unit.alert):
			draw_circle(p,radius,SHADOW,true,-1,true)
			if unit.condition == "stun":
				_label(p.x-14,p.y+5,"···",18,GOLD,narrow,28,HORIZONTAL_ALIGNMENT_CENTER)
			elif unit.condition == "down":
				_cross(p,ink,radius*0.46)
				draw_arc(p,radius,-PI/2,-PI/2+TAU*clampf(unit.time_left/30.0,0,1),36,ink,2,true)
			elif enemy:
				_label(p.x-14,p.y+7,"!",19,DANGER,narrow,28,HORIZONTAL_ALIGNMENT_CENTER)
			else:
				draw_circle(p,radius-1,MINT,true,-1,true)
				_cross(p,PANEL,radius*0.55)
		else:
			if game.village:
				p.y += 5
				# Spread nearby badges while keeping the chevron over its soldier.
				var badge := p.round() - Vector2(0,13)
				for other in markers:
					if absf(badge.y-other.y) < 17 and absf(badge.x-other.x) < 18:
						badge.x = other.x + (-18 if badge.x < other.x else 18)
				markers.append(badge)
				_role_icon(badge, game.WeaponData.GUNS[unit.weapon].role, ink, unit.slot == 0)
			var sign_y := 1.0 if enemy else -1.0
			var chevron := PackedVector2Array([p+Vector2(-8,-3*sign_y),p+Vector2(0,3*sign_y),p+Vector2(8,-3*sign_y)])
			draw_polyline(chevron,SHADOW,7,true)
			draw_polyline(chevron,ink,3.5,true)

func _role_icon(p: Vector2, role: String, ink: Color, commander: bool) -> void:
	draw_circle(p,8.5,PANEL,true,-1,true)
	match role:
		"rifle", "semi":
			for x in ([-2.5,2.5] if role == "semi" else [0]):
				draw_line(p+Vector2(x-3,4.5),p+Vector2(x+3,-4.5),ink,2.1,true)
		"smg":
			for x in [-4.5,0,4.5]:
				draw_circle(p+Vector2(x,0),1.7,ink,true,-1,true)
		"shotgun":
			for x in [-5,0,5]:
				draw_line(p+Vector2(0,5),p+Vector2(x,-4),ink,1.8,true)
		"sniper":
			draw_circle(p,4.2,ink,false,1.5,true)
			for axis in [Vector2.RIGHT,Vector2.UP]:
				draw_line(p-axis*6,p+axis*6,ink,1.5,true)
		"lmg":
			draw_polyline(PackedVector2Array([p+Vector2(-4,0),p+Vector2(0,-5),p+Vector2(4,0)]),ink,2,true)
			draw_line(p+Vector2(0,-5),p+Vector2(0,6),ink,2,true)
			draw_line(p+Vector2(-5,2),p+Vector2(5,2),ink,2,true)
		"pistol":
			draw_line(p+Vector2(-4,-2),p+Vector2(5,-2),ink,2.5,true)
			draw_circle(p+Vector2(-3,2),1.8,ink,true,-1,true)
	if commander:
		draw_circle(p+Vector2(7,-6),4,SHADOW,true,-1,true)
		draw_circle(p+Vector2(7,-6),2.8,GOLD,true,-1,true)

func _hitboxes(unit, cam: Camera3D) -> void:
	# Orthographic projection of the two collision shapes (not the render mesh).
	var scale_px := size.x / cam.size
	var body: CollisionShape3D = unit._body
	var radius: float = body.shape.radius
	var half_axis: Vector3 = body.global_basis.y * (body.shape.height * 0.5 - radius)
	var a := cam.unproject_position(body.global_position + half_axis)
	var b := cam.unproject_position(body.global_position - half_axis)
	var r := scale_px * radius
	var angle := (a-b).angle() - PI * 0.5
	var side := Vector2.from_angle(angle) * r
	var cyan := Color("75f7ec")
	draw_arc(a,r,angle,angle+PI,24,cyan,2,true)
	draw_arc(b,r,angle+PI,angle+TAU,24,cyan,2,true)
	draw_line(a+side,b+side,cyan,2,true)
	draw_line(a-side,b-side,cyan,2,true)
	var head := cam.unproject_position(unit._head.global_position)
	draw_circle(head,unit._head.shape.radius * scale_px, GOLD, false, 2.2, true)

func _item_cursor(f) -> void:
	var pos: Vector2 = game.mouse
	if f.kit == "armor_repair_kit":
		_cross(pos, MINT, 9)
		return
	if f.kit == "medkit":
		var cam: Camera3D = game.camera
		var edge := PackedVector2Array()
		for i in 65:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 64.0)
			edge.append(cam.unproject_position(game.player.position + offset * f.AID_RADIUS))
		draw_polyline(edge, SHADOW, 3.5, true)
		draw_polyline(edge, MINT, 1.8, true)
		for unit in f.patients:
			var at := cam.unproject_position(unit.position + Vector3.UP * 0.8) - Vector2(0,18)
			draw_arc(at,18,0,TAU,36,DANGER if unit.team == "enemy" else MINT,2,true)
		draw_circle(pos,14,SHADOW,true,-1,true)
		_cross(pos, MINT, 8)
	else:
		var landing: Vector2 = game.camera.unproject_position(f.target_point)
		var hand: Vector2 = game.camera.unproject_position(game.origin)
		var blocked: bool = f.throw_blocked
		var ink := Color("ff5148") if blocked else (LIGHT if f.kit == "smoke" else GOLD)
		draw_line(hand.move_toward(landing, 20), landing, Color(ink, 0.88 if blocked else 0.5), 1.6, true)
		draw_circle(landing,5,SHADOW)
		draw_circle(landing,3,ink)
		draw_circle(pos,4,SHADOW)
		draw_circle(pos,2.5,ink if blocked else LIGHT)

func _reticle() -> void:
	var cam: Camera3D = game.camera
	var mouse: Vector2 = game.reticle()
	var from := cam.unproject_position(game.avatar.muzzle_position())
	var near := cam.unproject_position(game.origin)
	var impact := cam.unproject_position(game.endpoint) if game.blocked or game.on_target else mouse
	if from.distance_to(near) < impact.distance_to(near) and game.reload_time <= 0 and game.flash_time <= 0:
		draw_line(from, impact, Color(0.13,0.14,0.13,0.12 if game.trigger else 0.27), 1.2, true)
	if game.blocked or game.on_target:
		draw_circle(impact,5.4,SHADOW)
		draw_circle(impact,3.5,Color("d9d9d2"))
	var extent: float
	if game.field:
		var chance: float = game.WeaponData.volley_chance(game.aim_chance(), game.WeaponData.GUNS[game.weapon])
		extent = lerpf(29.0, 5.0, chance)
		draw_arc(mouse, extent, 0, TAU, 48, SHADOW, 2.5, true)
		draw_arc(mouse, extent, 0, TAU, 48, LIGHT, 1.0, true)
	else:
		extent = clampf(mouse.distance_to(near)*tan(game.spread),6.0,75.0)
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var a: Vector2 = mouse+dir*extent
		var b: Vector2 = a+dir*10
		draw_line(a,b,SHADOW,4,true)
		draw_line(a,b,LIGHT,2,true)
		if game.hit_time > 0:
			var hit_dir: Vector2 = dir.rotated(PI/4)
			draw_line(mouse+hit_dir*10,mouse+hit_dir*20,GOLD,4,true)
	draw_circle(mouse,1.9,LIGHT)
	if game.observing:
		var dist: float = game.aim_distance
		var side := 1.0 if mouse.x < size.x-155 else -1.0
		var label := mouse + Vector2(side * maxf(87,extent+57), 6)
		var beyond: bool = game.field != null and dist > game.WeaponData.GUNS[game.weapon].max_range
		var text := "%.1f m" % dist + ("   0%" if beyond else "")
		_label(label.x-48,clampf(label.y, 20, size.y-78),text,17,LIGHT,narrow,96,HORIZONTAL_ALIGNMENT_CENTER)
		_player_arrow(near)

func _player_arrow(near: Vector2) -> void:
	if not Rect2(Vector2.ZERO,size).has_point(near):
		var edge := near.clamp(Vector2(36,92),size-Vector2(36,148))
		var axis := edge.direction_to(near)
		draw_circle(edge,13,SHADOW,true,-1,true)
		draw_colored_polygon(PackedVector2Array([edge + axis*9,edge - axis*5 + axis.orthogonal()*6,
			edge - axis*5 - axis.orthogonal()*6]),MINT)

func _music_group() -> String:
	var group := "戰鬥" if game.sounds._track == game.sounds.combat else "選單／簡報"
	return group + ("   ·   靜音" if game.sounds.music_muted else "")

func music_notice() -> String:
	if Time.get_ticks_msec() >= music_until:
		return ""
	return _music_group() + "    /    " + game.sounds.music_title()

func _overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.025,0.06,0.055,0.48))
	if game.demo_mode:
		_demo_overlay()
		return
	var height := PAUSE_HEIGHT if game.paused else 272
	var x := size.x/2-322
	var y := (size.y-height)/2
	_card(x,y,644,height)
	draw_rect(Rect2(x,y,644,5),GOLD)
	_label(x+32,y+43,"ESCAPE FROM WW2     /     " + game.VERSION,17,GOLD,narrow)
	if game.paused:
		if credits:
			_credits(x, y)
			return
		_label(x+31,y+92,"村莊爭奪暫停" if game.village else "訓練暫停",35,LIGHT,heavy)
		var lines := [
			["WASD  Shift  Ctrl  X","跑步、靜步、蹲低、切換趴姿／跑動飛撲"],
			["1–7     F5 狙擊","Kar  G43  MP40  M1897  狙擊  MG34  P08"],
			["左鍵    R","射擊、手動換彈。MG 34 按住自動趴射"],
			["狙擊鏡","外圈推鏡，中央停鏡，向反方向拉可退鏡"],
			["T    F2    F4","重試、切換實戰同靶場、長短靶場切換"]]
		if game.field:
			lines[1] = ["1    2    I", "換主槍需 1 秒，按 I 管理裝備同快捷格"]
			lines.append_array([
				["V    Space","近戰、靠近低欄或沙包翻越"],
				["E    Q","收放道具、輪換有存貨嘅快捷格"],
				["左鍵","按住急救，點一下投擲、修甲或發射火箭"],
				["B    F3","更換護甲、切換難度，兩者均會重開訓練"],
				["F6","顯示命中範圍"]])
		else:
			lines.append(["空白鍵","切換固定靶與移動靶"])
		if game.village:
			lines[4] = ["Tab   T   F10   F9","落場／觀戰（重開）、重試、換圖、返回訓練"]
			lines[5] = ["V    Space","近戰、翻欄或爬上廢墟，按住爬梯"]
			lines[8] = ["進攻","據點圈內連續 %d 秒有更多可戰鬥士兵" % game.field.HOLD]
			lines[9] = ["防守","阻止攻方突破 %d 秒，或令攻方失去戰力" % game.field.LIMIT]
			lines.insert(5, ["觀戰頂部按鈕", "揀地圖、人數、進攻路線，攻方或守方落場"])
		for i in lines.size():
			_label(x+33,y+130+i*32,lines[i][0],19,GOLD,heavy)
			_label(x+226,y+130+i*32,lines[i][1],19,LIGHT,face)
		var hint := "I  背囊　 F  搜軍箱或屍體　 陣亡後按 Space 免費重生" if game.field else "蹲低可躲喺沙包後面。灰點代表子彈最先碰到嘅位置。"
		_label(x+32,y+487,hint,18,MUTED)
		_buttons()
		_label(x+150,y+519,_music_group(),15,MINT,heavy,344,HORIZONTAL_ALIGNMENT_CENTER)
		_label(x+150,y+544,game.sounds.music_title(),20,LIGHT,heavy,344,HORIZONTAL_ALIGNMENT_CENTER)
		var music := "開配樂" if game.sounds.music_muted else "關配樂"
		_label(x+32,y+589,"Esc  繼續     C  鳴謝     M  %s     F11  全螢幕     Alt + F4  離開" % music,18,GOLD,heavy)
	else:
		_label(x+31,y+93,"五靶全中",35,LIGHT,heavy)
		_label(x+32,y+138,"用時 %.2f 秒    ·    %d 發    ·    命中率 %d%%" % [game.elapsed,game.shots,roundi(500.0/game.shots)],21,MINT,heavy)
		_label(x+32,y+177,"今次最佳時間   %.2f 秒" % game.best[game.score_index()],18,MUTED)
		_label(x+32,y+239,"T  再試一次          空白鍵  "+("轉固定靶" if game.moving_targets else "挑戰移動靶"),20,GOLD,heavy)

func _demo_overlay() -> void:
	var width := 752 if game.guide else 320
	var x := (size.x-width)/2
	var y := size.y/2-195
	_card(x,y,width,390)
	draw_rect(Rect2(x,y,width,4),GOLD)
	if game.guide:
		_label(x+28,y+48,"Escape from WW2 · Alpha 0.2 試玩指南",26,LIGHT,heavy)
		var rows := [
			["開局","揀地圖、人數（建議 6v5／8v5）同路線。下方揀槍，再揀攻／守落場，主槍鎖定。"],
			["移動","WASD 走位 · Shift 靜步 · Ctrl 蹲 · X 趴低，跑緊撳 X 飛撲 · Space 翻欄／爬梯"],
			["戰鬥","左鍵開火 · R 換彈 · V 近戰 · E 副手 · Q 切換急救／破片／閃光／煙霧"],
			["視野與音效","滑鼠前瞻。狙擊企定後推向畫面邊緣望遠 80 米，移動即回正。M 開關配樂"],
			["勝負","%d 秒內攻方連續佔優 %d 秒奪點。守方撐住或全殲。重傷 WASD 爬入掩體待救" % [game.field.LIMIT, game.field.HOLD]]]
		for i in rows.size():
			var top := y+68+i*46
			draw_rect(Rect2(x+28,top,width-56,1),Color(MUTED,0.16))
			_label(x+28,top+30,rows[i][0],17,GOLD,heavy)
			var pixels := 16 if face.get_string_size(rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= width-152 else 15
			_label(x+124,top+30,rows[i][1],pixels,LIGHT)
	else:
		_label(x,y+61,"遊戲暫停",26,LIGHT,heavy,width,HORIZONTAL_ALIGNMENT_CENTER)
	_buttons()

func _credits(x: float, y: float) -> void:
	_label(x+31,y+92,"鳴謝",35,LIGHT,heavy)
	_label(x+32,y+133,"Freesound    /    CC0 1.0",20,MINT,heavy)
	var people := [
		["步槍", "Cloud-10"], ["衝鋒槍", "morganpurkis"],
		["敵軍槍聲", "cognito perceptu"], ["空匣", "serøutōnin--deprivəd"],
		["步槍裝填", "Metrolynn"], ["衝鋒槍換匣", "qubodup"],
		["拉栓", "Danwardvs"], ["鋼靶", "loganzsound"]]
	for i in people.size():
		var col := x+32+(i%2)*290
		var row := y+170+floori(i/2.0)*31
		_label(col,row,people[i][0],17,GOLD,heavy)
		_label(col+101,row,people[i][1],17,LIGHT,face)
	_label(x+32,y+314,"配樂    /    Kevin MacLeod    ·    incompetech.com",20,MINT,heavy)
	_label(x+32,y+345,"The Descent    ·    Aftermath    ·    Hero Down",17,LIGHT)
	_label(x+32,y+372,"Five Armies  ·  Prelude and Action  ·  Volatile Reaction",17,LIGHT)
	_label(x+32,y+399,"Strength of the Titans",17,LIGHT)
	_label(x+32,y+434,"CC BY 4.0    /    https://creativecommons.org/licenses/by/4.0/",17,GOLD)
	_label(x+32,y+462,"遊戲內調整音量、循環播放同交叉淡入淡出。",16,MUTED)
	_label(x+32,y+508,"設計參考    /    The FOG    ·    Zakharii Furmanets",19,MINT,heavy)
	_label(x+32,y+539,"參考戰利品掉落表，現版未使用該作程式或素材。",18,LIGHT)
	_label(x+32,y+589,"C  返回操作說明       Esc  繼續",18,GOLD,heavy)
