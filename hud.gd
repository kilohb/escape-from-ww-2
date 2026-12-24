extends Control

const PANEL := Color("122320ee")
const LIGHT := Color("fff8e1")
const MUTED := Color("bacebf")
const GOLD := Color("ffd071")
const MINT := Color("8ae8cb")
const DANGER := Color("ff8657")
const SHADOW := Color("141f1ec4")
var game
var face := SystemFont.new()
var heavy := SystemFont.new()
var narrow := SystemFont.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.font_names = PackedStringArray(["Microsoft JhengHei", "Noto Sans TC", "Noto Sans CJK TC"])
	heavy.font_names = face.font_names
	heavy.font_weight = 700
	narrow.font_names = PackedStringArray(["Bahnschrift", "Arial"])
	narrow.font_weight = 700

func _label(x: float, y: float, title: String, pixels: int, color := LIGHT, font: Font = null, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(face if not font else font, Vector2(x, y), title, align, w, pixels, color)

func _card(x: float, y: float, w: float, h: float, tone := PANEL) -> void:
	draw_rect(Rect2(x + 2, y + 4, w, h), Color(0,0,0,0.14))
	draw_rect(Rect2(x, y, w, h), tone)

func _draw() -> void:
	if not game or not game.is_node_ready():
		return
	var w := size.x
	var h := size.y
	var done: bool = game.hits == game.props.plates.size()
	if not done and not game.paused:
		_reticle()
	_card(26, 24, 264, 83)
	draw_rect(Rect2(26, 24, 5, 83), GOLD)
	_label(48, 50, "ESCAPE FROM WW2    /    A.01", 16, GOLD, narrow)
	_label(46, 86, "波蘭    /    野外靶場", 26, LIGHT, heavy)
	var x := w - 302
	_card(x, 24, 276, 83)
	_label(x+18, 52, "移動靶" if game.moving_targets else "固定靶", 20, LIGHT, heavy)
	_label(x+113, 52, "%d / 5" % game.hits, 22, GOLD, narrow)
	_label(x+175, 52, "%05.1f" % game.elapsed + " s", 20, LIGHT, narrow, 84, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 5:
		draw_rect(Rect2(x + 18 + i * 49, 72, 44, 12), MINT if i < game.hits else Color("435550"))
	# Equipment and stance. The magazine indicators double as a reload bar.
	var y := h - 124
	_card(26, y, 324, 98)
	var mode := game.weapon as int
	var rounds := game.ammo[mode] as int
	var full := game.MAG[mode] as int
	_label(44, y + 32, "MP 40" if mode else "KAR 98K", 25, LIGHT, narrow)
	_label(165, y + 31, "衝鋒槍" if mode else "步槍", 17, MUTED)
	draw_rect(Rect2(261,y+11,71,28), GOLD if game.crouching else Color("30473d"))
	_label(261, y + 31, "蹲低" if game.crouching else "站立", 16, PANEL if game.crouching else LIGHT, heavy, 71, HORIZONTAL_ALIGNMENT_CENTER)
	_label(43, y + 80, "%02d" % rounds, 40, GOLD if rounds <= 2 else LIGHT, narrow)
	if game.reload_time > 0:
		_label(106, y + 65, "裝填中", 16, GOLD, heavy)
		draw_rect(Rect2(106, y+74, 225, 5), Color("52605a"))
		draw_rect(Rect2(106, y+74, 225 * (1 - game.reload_time / game.RELOAD[mode]), 5), GOLD)
	else:
		var step := 225.0 / full
		for i in full:
			draw_rect(Rect2(106 + i * step, y + 58, step - 2.5, 16), GOLD if i < rounds else Color("465652"))
	_card(w - 443, h - 104, 417, 78)
	_label(w-424, h-74, "WASD  移動       左鍵  射擊       Ctrl  蹲低", 18, LIGHT, heavy)
	_label(w-424, h-45, "1 / 2  換槍       R  裝填       空白鍵  換靶       F1  說明", 16, MUTED)
	if game.shots == 0 and not game.paused:
		_center_note("擊倒 5 個鋼靶    ·    第一槍開始計時", h - 67, GOLD)
	elif game.blocked and not done and not game.paused:
		_center_note("射線受阻", h - 67, DANGER)
	if done or game.paused:
		_overlay(done)

func _center_note(s: String, y: float, ink: Color) -> void:
	var span := heavy.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 36
	_card((size.x - span)/2, y - 27, span, 42)
	_label(0, y + 1, s, 18, ink, heavy, size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _reticle() -> void:
	var cam: Camera3D = game.camera
	var mouse: Vector2 = game.mouse
	var from := cam.unproject_position(game.avatar.muzzle_position())
	var tip := cam.unproject_position(game.endpoint)
	var near := cam.unproject_position(game.origin)
	var color := DANGER if game.blocked else (MINT if game.on_target else LIGHT)
	var impact := tip if game.blocked or game.on_target else mouse
	if from.distance_to(near) < impact.distance_to(near) and game.reload_time <= 0:
		draw_line(from, impact, Color(0.04,0.12,0.1,0.43), 3, true)
		draw_line(from, impact, Color(color,0.9), 1.5, true)
		if game.flash_time > 0:
			draw_circle(from, 10.0, Color(1,0.72,0.29,0.7))
			draw_circle(from, 6.0, LIGHT)
	if game.on_target or game.blocked:
		draw_circle(impact, 6.4, SHADOW)
		draw_circle(impact, 4.7, color)
	var extent := clampf(mouse.distance_to(near) * tan(game.spread), 6.0, 75.0)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var a: Vector2 = mouse + dir * extent
		var b: Vector2 = a + dir * 10
		draw_line(a,b,SHADOW,4,true)
		draw_line(a,b,LIGHT,2,true)
		if game.hit_time > 0:
			var hit_dir: Vector2 = dir.rotated(PI / 4)
			draw_line(mouse + hit_dir*10, mouse + hit_dir*20, GOLD, 4, true)
	draw_circle(mouse, 1.9, LIGHT)

func _overlay(done: bool) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025,0.06,0.055,0.48))
	var center := size / 2
	var height := 276 if done and not game.paused else 340
	var x := center.x - 260
	var y := center.y - height / 2.0
	_card(x, y, 520, height, Color("132721fc"))
	draw_rect(Rect2(x,y,520,5), GOLD)
	_label(x+32, y+43, "ESCAPE FROM WW2     /     ALPHA 01", 17, GOLD, narrow)
	if game.paused:
		_label(x+31,y+93,"訓練暫停",35,LIGHT,heavy)
		var lines := ["WASD  移動       Ctrl  蹲低       滾輪  縮放", "左鍵  射擊       1 / 2  換槍       R  裝填", "T  重試       空白鍵  切換固定靶／移動靶", "橙點表示槍線受阻。連射時準星會擴散。"]
		for i in lines.size():
			_label(x+32,y+135+i*36,lines[i],19, LIGHT if i < 3 else MUTED)
		_label(x+32,y+303,"Esc  繼續       F11  全螢幕       Alt + F4  離開",18,GOLD,heavy)
	else:
		_label(x+31,y+93,"五靶全中",35,LIGHT,heavy)
		_label(x+32,y+138,"用時 %.2f 秒    ·    %d 發    ·    命中率 %d%%" % [game.elapsed,game.shots,roundi(500.0 / game.shots)],21,MINT,heavy)
		_label(x+32,y+177,"今次最佳時間   %.2f 秒" % game.best[int(game.moving_targets)],18,MUTED)
		_label(x+32,y+239,"T  再試一次          空白鍵  " + ("轉固定靶" if game.moving_targets else "挑戰移動靶"),20,GOLD,heavy)
