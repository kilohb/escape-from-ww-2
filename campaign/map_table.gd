extends Control

signal map_requested(id: String)
signal inspect(pos: Vector2)
signal walk_requested
signal restart_requested
signal close_requested
signal changed

const DB = preload("res://campaign/map_db.gd")
const QUAY_ID := "tidegate"
const SKIRMISH := "poland_skirmish"
const Chart = preload("res://campaign/map_chart.gd")
const State = preload("res://campaign/facility_state.gd")
const DESIGN := Vector2(1440, 810) # project.godot uses canvas_items + expand
const DESK := Color("1b2825")
const PANEL := Color("263933")
const EDGE := Color("667363")
const PALE := Color("f5eed4")
const MUTED := Color("d0d8c6")
const GOLD := Color("f1cb7a")
const MINT := Color("a2dfc8")
const CORAL := Color("ffad8a")
const FACTIONS := {"axis": "軸心國", "allies": "盟軍", "comintern": "蘇軍"}
const WEATHER := {"autumn": "初秋晴朗", "snow": "大雪陰天", "ash": "焦土煙霾"}
const EFFECTS := {
	"jammer_tower": ["封鎖我方無線電", "解除干擾，敵軍指揮延遲", "干擾敵軍，擴大我方偵察"],
	"aa_battery": ["封鎖我方空襲與空降", "解除對空封鎖", "反制敵軍空襲與空降"],
	"artillery_site": ["敵軍可炮擊前線", "敵軍炮火中止", "我方可呼叫炮火支援"],
	"supply_factory": ["加速敵軍裝甲增援", "增援減緩，物資箱已領取", "加速我方裝甲增援與維修"],
}

var data: Dictionary
var state: State
var chart := Chart.new()
var font := SystemFont.new()
var heavy := SystemFont.new()
var briefing := true
var selected := ""
var buttons := {}
var _hover := ""
var _pointed := {}
var _tabs := {}
var _grain: Texture2D
var _offset: Vector2
var _body_size := 18
var _body_heights := PackedFloat32Array()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	font.font_names = ["Microsoft JhengHei", "PingFang TC", "Noto Sans TC", "Noto Sans CJK TC"]
	heavy.font_names = font.font_names
	heavy.font_weight = 700
	var noise := FastNoiseLite.new()
	noise.frequency = 0.028
	_grain = ImageTexture.create_from_image(noise.get_image(400, 300))
	add_child(chart)
	chart.size = Vector2(806, 664)
	chart.chosen.connect(_choose)
	chart.pointed.connect(_show_hint)
	mouse_exited.connect(_set_hover.bind(""))
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	_offset = ((size - DESIGN) * 0.5).round()
	var strip := 54 if data.get("id") == "poland_1939" else 0
	chart.position = _offset + Vector2(22,84+strip)
	chart.size = Vector2(806,664-strip)
	queue_redraw()

func _show_hint(item: Dictionary) -> void:
	_pointed = item
	queue_redraw()

func setup(map: Dictionary, simulation: State) -> void:
	data = map
	state = simulation
	_layout()
	if _tabs.is_empty():
		for id in DB.IDS:
			var entry := data if data.id == id else DB.load_map(id)
			if entry:
				_tabs[id] = "%s  %s    %d m" % [entry.date.left(4), entry.region_name, entry.size_m[0]]
		_tabs[QUAY_ID] = "潮門海關    5v5 實戰"
	briefing = true
	selected = data.facilities[0].id
	_pointed = {}
	chart.setup(data, state, heavy, _grain)
	_fit_briefing()
	refresh()

func refresh() -> void:
	chart.selected = "" if briefing else selected
	chart.queue_redraw()
	queue_redraw()

func _choose(item: Dictionary) -> void:
	if item.has("type"):
		selected = item.id
		briefing = false
		refresh()
	else:
		inspect.emit(Vector2(item.pos[0], item.pos[1]))

func _set_hover(key: String) -> void:
	if _hover != key:
		_hover = key
		mouse_default_cursor_shape = CURSOR_ARROW if key.is_empty() else CURSOR_POINTING_HAND
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	var key := ""
	for action in buttons:
		if buttons[action].has_point(event.position):
			key = action
			break
	_set_hover(key)
	if key and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		# Some actions replace themselves under the pointer (intel → raid, capture → retake).
		if event.double_click and key != "fast":
			return
		_action(key)

func _action(key: String) -> void:
	if key in _tabs or key == SKIRMISH:
		if key != data.id:
			map_requested.emit(key)
		return
	if key.begins_with("row:"):
		_choose(state.facilities[key.trim_prefix("row:")].site)
		return
	match key:
		"restart":
			restart_requested.emit()
			return
		"walk": walk_requested.emit()
		"close": close_requested.emit()
		"briefing": briefing = not briefing
		"facilities": briefing = false
		"inspect", "deploy":
			var pos: Array = state.facilities[selected].site.pos
			inspect.emit(Vector2(pos[0], pos[1]))
			if key == "deploy":
				walk_requested.emit()
		"demolish": state.demolish(selected)
		"capture": state.capture(selected)
		"retake": state.capture(selected, "defend")
		"fast": state.tick(60)
		"intel":
			state.pick_intel()
			briefing = false
		"raid": state.raid(state.intel.quest.target_poi)
		"sell":
			for base in data.hq_bases:
				if base.side == "attack":
					state.sell_intel(base.id)
	if key in ["demolish", "capture", "retake", "fast", "intel", "sell", "raid"]:
		changed.emit()
	refresh()

func _text(x: float, y: float, text: String, px: int, color: Color, bold := false,
		w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(heavy if bold else font, Vector2(x,y), text, align, w, px, color)

func _button(key: String, rect: Rect2, title: String, color := PANEL, enabled := true) -> void:
	var ink := DESK if color == GOLD or color == PALE else PALE
	if enabled:
		buttons[key] = Rect2(rect.position + _offset, rect.size)
	else:
		color = DESK
		ink = Color("9ca89a")
	draw_rect(rect, color.lightened(0.16) if enabled and key == _hover else color)
	draw_rect(rect, GOLD if enabled and key == _hover else EDGE, false, 1)
	_text(rect.position.x, rect.get_center().y + 6, title, 17, ink, true, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	buttons.clear()
	draw_rect(Rect2(Vector2.ZERO, size), DESK)
	if data.is_empty():
		return
	draw_texture_rect(_grain, Rect2(Vector2.ZERO, size), false, Color(0.3,0.3,0.2,0.12))
	draw_set_transform(_offset)
	draw_rect(Rect2(27, 89, 806, 664), Color("0f1717"))
	_header()
	if data.id == "poland_1939":
		_button(SKIRMISH,Rect2(22,84,806,46),"啟動兩據點實戰（石橋 ⇄ 十字古鎮 · 10v10）",GOLD)
	_button("briefing", Rect2(848,84,283,46), "軍官作戰簡報", PALE if briefing else PANEL)
	var cy := 103 if briefing else 111
	draw_polyline([Vector2(1081,214-cy),Vector2(1089,cy),Vector2(1097,214-cy)], DESK if briefing else PALE, 2.2, true)
	_button("facilities", Rect2(1133,84,283,46), "戰略設施    %02d" % data.facilities.size(), PANEL if briefing else PALE)
	if briefing:
		_briefing()
	else:
		_facilities()
	_intel()
	_footer()

func _header() -> void:
	var c := Vector2(49, 37)
	draw_circle(c, 20, GOLD, false, 1.5, true)
	for i in 4:
		var v := Vector2.from_angle(i * PI / 2)
		var tip := c + v * (28 if i == 3 else 22)
		draw_colored_polygon([c, c+v.orthogonal()*6, tip], GOLD)
		draw_colored_polygon([c, c-v.orthogonal()*6, tip], Color("987d52"))
	_text(86, 46, "戰役地圖桌", 26, PALE, true)
	var x := 252
	for id in _tabs:
		var w := 230 if id == "stalingrad_1942" else 184
		var tint := Color("455143") if id == QUAY_ID else PANEL
		_button(id, Rect2(x,14,w,45), _tabs[id], PALE if id == data.id else tint)
		if id == data.id:
			draw_rect(Rect2(x,56,w,4), GOLD)
		x += w + 8
	_button("close", Rect2(1072,14,168,45), "Tab   關閉地圖")
	_button("walk", Rect2(1250,14,166,45), "落腳實走" if briefing else "原地實走", GOLD)
	draw_line(Vector2(22,71),Vector2(1416,71),EDGE)

func _fit_briefing() -> void:
	for px in range(20, 13, -1):
		_body_size = px
		_body_heights.clear()
		var total := 0.0
		for paragraph in data.briefing.paragraphs:
			var h := font.get_multiline_string_size(paragraph, HORIZONTAL_ALIGNMENT_LEFT, 475, px).y
			total += h
			_body_heights.append(h)
		if total <= 320:
			break

func _briefing() -> void:
	var sheet := Rect2(848,130,568,516)
	draw_rect(sheet, PALE)
	draw_texture_rect(_grain, sheet, false, Color(0.6,0.5,0.32,0.1))
	_text(875,176,"作戰代號",17,Chart.RED,true)
	_text(965,178,data.operation,32,Chart.INK,true)
	draw_set_transform(_offset + Vector2(1282,150), -0.065)
	draw_rect(Rect2(0,0,103,38),Chart.RED,false,2.5,true)
	draw_rect(Rect2(4,4,95,30),Chart.RED,false,1,true)
	_text(0,26,"機　密",21,Chart.RED,true,103,HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(_offset)
	_text(875,208,"%s　 /　 %s　 /　 視距 %d m" % [data.title, WEATHER[data.weather], data.sight_m],17,Chart.INK,true)
	draw_line(Vector2(875,221), Vector2(1389,221), Color("857558"), 1.5)
	var y := 235.0
	for i in data.briefing.paragraphs.size():
		var baseline := y + font.get_ascent(_body_size)
		_text(875,baseline,"%02d" % (i+1),15,Chart.RED,true)
		draw_multiline_string(font,Vector2(911,baseline),data.briefing.paragraphs[i],HORIZONTAL_ALIGNMENT_LEFT,475,_body_size,-1,Chart.INK)
		y += _body_heights[i] + 10
	draw_line(Vector2(875,583), Vector2(1389,583), Color("857558"))
	_text(875,607,"進攻　" + FACTIONS[data.factions.attack],17,Chart.BLUE,true)
	_text(1060,607,"防守　" + FACTIONS[data.factions.defend],17,Chart.RED,true)
	_text(875,633,"簽發　" + data.briefing.officer,17,Chart.INK,true)
	_text(1230,633,data.date.replace("-", " . "),16,Chart.INK,true,159,HORIZONTAL_ALIGNMENT_RIGHT)

func _facilities() -> void:
	draw_rect(Rect2(848,130,568,516),PANEL)
	_text(866,164,data.title,21,PALE,true)
	_text(1114,163,"%s進攻　/　%s防守" % [FACTIONS[data.factions.attack], FACTIONS[data.factions.defend]],16,MUTED,false,282,HORIZONTAL_ALIGNMENT_RIGHT)
	var row_height: float = 202.0 / data.facilities.size()
	for i in data.facilities.size():
		var site: Dictionary = data.facilities[i]
		var f: Dictionary = state.facilities[site.id]
		var rect := Rect2(862,179 + i * row_height,540,row_height-3)
		var key: String = "row:" + site.id
		buttons[key] = Rect2(rect.position + _offset, rect.size)
		draw_rect(rect,Color("526456") if _hover == key or selected == site.id else DESK)
		if selected == site.id:
			draw_rect(Rect2(rect.position,Vector2(4,rect.size.y)),GOLD)
		var y := rect.get_center().y + 6
		_text(878,y,"%02d" % (i+1),15,GOLD,true)
		_text(914,y,site.name,17,PALE,true)
		for zone in data.zones:
			if zone.id == site.linked_zone:
				_text(1080,y,zone.short_name+(" 外圍" if site.placement == "outside_zone" else ""),15,MUTED)
		var status_color := MINT if f.status == "captured" else GOLD if f.status == "destroyed" else CORAL
		_text(1246,y,Chart.status(f),16,status_color,true,139,HORIZONTAL_ALIGNMENT_RIGHT)
	var active: Dictionary = state.facilities[selected]
	var phase := ["active","destroyed","captured"].find(active.status)
	_text(866,407,EFFECTS[active.site.type][phase],17,PALE,true)
	_text(1142,407,"首獎已領" if active.paid else "首次清除  +%d RP" % active.site.first_clear_rp,16,GOLD,false,255,HORIZONTAL_ALIGNMENT_RIGHT)
	if state.winner:
		_text(866,449,"本役已結束，設施狀態及倒數已凍結。",17,GOLD,true)
	elif active.status == "captured":
		_button("retake",Rect2(862,421,273,43),"模擬敵軍奪回",Color("853f31"))
	else:
		_button("demolish",Rect2(862,421,133,43),"模擬爆破",Color("853f31"),phase == 0)
		_button("capture",Rect2(1002,421,133,43),"模擬佔領",Color("315e57"),active.site.capturable)
	if not state.winner:
		_button("fast",Rect2(1142,421,98,43),"+60s")
	_button("inspect",Rect2(1247,421,74,43),"飛覽",GOLD)
	_button("deploy",Rect2(1328,421,74,43),"落腳",GOLD)
	draw_line(Vector2(866,480),Vector2(1397,480),EDGE)
	var columns := ["無線電","空襲","空降","火炮","裝甲增援"]
	_text(866,511,"支援",16,GOLD,true)
	for i in columns.size():
		_text(938+i*92,511,columns[i],16,MUTED,false,92,HORIZONTAL_ALIGNMENT_CENTER)
	for side in ["attack","defend"]:
		var s := state.support(side)
		var y := 548 if side == "attack" else 584
		_text(866,y,"我方" if side == "attack" else "敵方",17,PALE,true)
		var values := [s.radio,s.airstrike,s.airdrop,s.artillery]
		for i in values.size():
			var title := "可用" if values[i] else "無炮陣" if i == 3 else "封鎖"
			_text(938+i*92,y,title,16,MINT if values[i] else CORAL,true,92,HORIZONTAL_ALIGNMENT_CENTER)
		_text(1306,y,"%d%%" % roundi(s.armor_rate * 100),17,PALE,true,92,HORIZONTAL_ALIGNMENT_CENTER)
	if not state.winner:
		_text(866,625,"佔領會一併接管所屬據點。快進同時推動情報及修復倒數。",16,MUTED)

func _intel() -> void:
	draw_rect(Rect2(848,658,568,90),PANEL)
	var task := state.intel
	if state.winner:
		var victory: bool = state.winner == data.factions.attack
		_text(868,690,"勝利　敵軍總部已被攻陷" if victory else "戰敗　我方前線基地失守",19,MINT if victory else CORAL,true)
		_text(868,725,"%d RP    /    %d XP    /    軍箱 %d" % [state.rp,state.xp,state.crates.size()],18,PALE,true)
		_button("restart",Rect2(1198,680,200,46),"重開本役",GOLD)
	elif task.status == "active":
		var q: Dictionary = task.quest
		var target: Dictionary = data.pois.filter(func(p): return p.id == q.target_poi)[0]
		_text(862,686,"機密情報　%s　%s" % [chart.reference(target.pos),q.title],17,GOLD,true)
		_text(1300,686,Chart.clock(task.remaining),20,GOLD,true,100,HORIZONTAL_ALIGNMENT_RIGHT)
		_button("sell",Rect2(862,697,265,41),"回 FOB 出售  %d RP + %d XP" % [q.sell_rp,q.sell_xp])
		_button("raid",Rect2(1136,697,266,41),"突襲　%s 箱 +%d RP" % [q.hunt_reward.right(2).to_upper(), q.hunt_rp],GOLD)
	else:
		var title: String = {"idle":"本役戰果","sold":"情報已售出","raided":"突襲成功","expired":"情報已過期"}[task.status]
		_text(868,690,title,16,MUTED,true)
		_text(868,725,"%d RP    /    %d XP    /    軍箱 %d" % [state.rp,state.xp,state.crates.size()],18,PALE,true)
		_button("intel",Rect2(1198,680,200,46),"模擬拾取情報",GOLD)

func _footer() -> void:
	var length := chart.pixels_per_m * 100
	draw_rect(Rect2(24,775,length,8),PALE)
	for i in [0,2]:
		draw_rect(Rect2(25+length*i/4,776,length/4,6),DESK)
	_text(34+length,785,"100 m",15,MUTED)
	draw_circle(Vector2(242,780),9,CORAL,false,2.5,true)
	_text(257,786,"據點",16,PALE)
	draw_rect(Rect2(311,771,18,18),Chart.RED)
	draw_rect(Rect2(311,771,18,18),PALE,false,1)
	_text(337,786,"設施",16,PALE)
	draw_colored_polygon([Vector2(399,769),Vector2(410,780),Vector2(399,791),Vector2(388,780)],Chart.GOLD)
	_text(416,786,"野外目標",16,PALE)
	draw_line(Vector2(502,780),Vector2(528,780),PALE,8)
	draw_line(Vector2(502,780),Vector2(528,780),Chart.RED,2)
	_text(535,786,"公路",16,PALE)
	draw_dashed_line(Vector2(586,780),Vector2(615,780),PALE,2,5)
	_text(622,786,"土路",16,PALE)
	draw_line(Vector2(686,770),Vector2(686,790),MINT,3)
	draw_line(Vector2(676,780),Vector2(696,780),MINT,3)
	_text(703,786,"目前位置",16,PALE)
	var hint := "等高距 %d m　／　粗線每 10 m　／　移至圖上比較高差" % chart.interval
	if chart.elevation:
		hint = "等高距 %d m　／　粗線每 10 m　／　%s" % [chart.interval, chart.elevation]
	if _pointed:
		hint = chart.reference(_pointed.pos) + "　" + _pointed.name
		if _pointed.has("type"):
			hint += "　開啟設施控制"
		elif _pointed.has("street"):
			hint += "　點選路段飛覽"
		elif _pointed.id == "lake_swim":
			hint += "　點選飛覽，按 F 落腳後向北游至瞭望塔"
		elif _pointed.has("crossing"):
			hint += "　涉水減速 25%　點選飛覽" if _pointed.id == "ford" else "　點選飛覽"
		elif _pointed.has("garrison"):
			hint += "　守軍 %d 人" % _pointed.garrison
			if _pointed.get("extraction",false):
				hint += "　可撤離" if state.extraction_open(_pointed.id) else "　佔領後可撤離"
			else:
				hint += "　點選飛覽"
		elif _pointed.has("loot_tier"):
			hint += "　T%d 軍箱　點選飛覽" % _pointed.loot_tier
		else:
			hint += "　點選飛覽"
	if chart.measure:
		if not _pointed:
			hint = "等高距 %d m　／　粗線每 10 m" % chart.interval
		_text(848,773,hint,15,GOLD,false,568,HORIZONTAL_ALIGNMENT_CENTER)
		_text(848,796,chart.elevation+"　／　"+chart.measure,16,PALE,false,568,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(848,786,hint,16,MUTED,false,568,HORIZONTAL_ALIGNMENT_CENTER)
