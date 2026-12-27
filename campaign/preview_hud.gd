extends Control

signal mode_requested
signal map_requested

const DB := preload("res://campaign/map_db.gd")
const Terrain := preload("res://campaign/terrain.gd")
const Chart := preload("res://campaign/map_chart.gd")
const PANEL := Color("162321ed")
const PARCHMENT := Color("f4e9c7")
const BRASS := Color("dab66d")
const MINT := Color("80f7d0")
var contours := true
var _level := ""
var _landing := Vector2.INF
var _font: Font
var _title := ""
var _detail := ""
var _walking := false
var _command := ""
var _timer := ""
var _player := Vector2.ZERO
var _afloat := false
var _sight := Vector2.ZERO
var _arc := PackedVector2Array()
var _pivot := Vector2.ZERO
var _full_circle := false
var _clear := true
var _marks: Array[Vector2] = []
var _next_ladder := Vector2.INF
var _descending := false
var _map := Rect2()
var _mode := Rect2()
var _scale := 1.0
var _meters := 0
var _north := Vector2.UP


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _has_point(p: Vector2) -> bool:
	return _map.has_point(p) or _mode.has_point(p)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _map.has_point(event.position):
			map_requested.emit()
		elif _mode.has_point(event.position):
			mode_requested.emit()
		accept_event()


func _district(data: Dictionary,ground: Terrain,p: Vector2) -> String:
	if ground.lake_bounds.has_area() and ground.lake_bounds.grow(11).has_point(p):
		if p.x > ground.island.end.x-7 and absf(p.y-ground.island.get_center().y) < 11:
			return "湖心島東橋" if p.x < ground.lake_bounds.end.x-3 else "東橋守備壕"
		if ground._shore(p,ground.lake_bounds)>0:
			return "納爾維克湖南岸" if p.y>0 else "納爾維克湖北岸"
		if ground.swim_depth(p)>0.0:
			return "納爾維克湖　西灣" if p.x < -55 else ("納爾維克湖　南汊" if p.y>0 else "納爾維克湖　北汊")
		return "湖心島石灘"
	if data.weather == "ash":
		var delta := p-Vector2(4,-284)
		if (delta/Vector2(129,104)).length()<1.0:
			if absf(delta.x)>absf(delta.y):
				return "馬馬耶夫高地　東坡" if delta.x>0 else "馬馬耶夫高地　西坡"
			return "馬馬耶夫高地　南坡" if delta.y>0 else "馬馬耶夫高地　北坡"
	elif data.weather == "snow" and p.y < -120:
		if p.x > 260:
			return "北嶺隘口"
		if p.x < -165:
			return "西峰林線"
		return "北谷冰川河" if absf(p.x-12)<38 else ("鐵礦谷" if p.x>0 else "林場雪坡")
	elif data.weather == "autumn":
		if absf(p.x-15)<42:
			return "北段河谷" if p.y<0 else "下游河谷"
		if p.x < -100:
			return "白樺山脊" if p.y < -62 else ("磨坊南坡" if p.y > 105 else "西境田埂")
		if p.x > 184:
			return "東嶺林地" if p.y < -84 else "東門郊野"
	return data.title


func update_view(font: Font, data: Dictionary, camera: Camera3D, scout, world, focus: Vector2,
		walking: bool, state, target_id: String, field_prompt: String) -> void:
	_font = font
	_walking = walking
	_north = Vector2.UP.rotated(camera.rotation.y)
	_north.y *= -sin(camera.rotation.x)
	_north = _north.normalized()
	_title = data.title
	var nearest := INF
	for entry in data.zones + data.pois + data.hq_bases + data.facilities + data.beaches + data.naval_spawns:
		var d := focus.distance_to(Terrain.point(entry.pos))
		var reach := DB.approach_radius(entry) if walking else maxf(28.0, entry.get("radius",0)+5)
		if camera.size < 270 and d < nearest and d <= reach:
			_title = entry.name
			nearest = d
	if camera.size < 165 and (nearest == INF or (not walking and nearest > 25)):
		if nearest == INF:
			_title = _district(data,world.ground,focus)
		var road: Dictionary = world.ground.street_at(focus,minf(13,nearest-21))
		if road:
			_title = road.name
	_scale = size.x / camera.size
	_meters = 5 if camera.size < 70 else (10 if camera.size < 180 else (25 if camera.size < 460 else 100))
	_map = Rect2(size.x-172,18,152,40)
	_mode = Rect2(_map.position.x-158,18,146,40)
	var elevation: float = scout.position.y if walking else world.ground.height_at(focus)
	if world.ground.swim_depth(focus) > 0.0:
		elevation = Terrain.LAKE_LEVEL
	_detail = "%s   /   %+.0f, %+.0f　海拔 %.1f m" % [data.date,focus.x,focus.y,elevation]
	_level = ""
	_landing = Vector2.INF
	var mouse := get_local_mouse_position()
	var aiming := Rect2(Vector2.ZERO,size).has_point(mouse) and not _has_point(mouse)
	var sample_at := Vector2.INF
	var sample_label := "游標地面"
	if aiming:
		var ray := camera.project_ray_normal(mouse)
		var origin := camera.project_ray_origin(mouse)
		var hit := origin
		var height := elevation
		for i in 8:
			hit = origin + ray*((height-origin.y)/ray.y)
			var sample := Vector2(hit.x,hit.z)
			var y: float = world.ground.height_at(sample) + world.ground.swim_depth(sample)
			if absf(y-height)<0.015:
				break
			height = y
		sample_at = Vector2(hit.x,hit.z)
	elif walking:
		var back: Vector3 = scout.avatar.basis.z
		sample_at = focus-Vector2(back.x,back.z)*10.0
		sample_label = "前方 10 m"
	if world.ground.bounds.has_point(sample_at):
		var height: float = world.ground.height_at(sample_at)
		var difference := height-elevation
		var relative := "同高" if absf(difference)<0.1 else ("高" if difference>0 else "低")+" %.1f m"%absf(difference)
		var depth: float = world.ground.swim_depth(sample_at)
		_level = ("游標水深" if aiming else "前方水深")+"　%.1f m" % depth if depth > 0.0 else "%s　%s" % [sample_label,relative]
	_command = field_prompt
	_timer = ""
	if state.winner:
		_timer = "本役已結束    /    Tab 重開本役"
	elif state.intel.status == "active":
		_timer = "%s   %s    /    Tab 選擇行動" % [state.intel.quest.title,Chart.clock(state.intel.remaining)]
	_arc.clear()
	_marks.clear()
	_next_ladder = Vector2.INF
	if not walking:
		_sight = camera.unproject_position(Terrain.world(focus,world.ground.height_at(focus)))
		_clear = world.walkable(focus)
	if walking:
		_afloat = scout.swimming
		var feet: Vector3 = scout.get_global_transform_interpolated().origin
		if _afloat or (scout.wet and world.ground.swim_depth(focus) > 0.0):
			feet.y = Terrain.LAKE_LEVEL
		_player = camera.unproject_position(feet)
		_descending = not scout.platform.is_empty()
		var target: Dictionary = scout.entrance(world)
		var second: bool = scout.platform.has("upper") and target == scout.platform.upper
		for deck in world.landmarks.platforms:
			if deck.type != "ladder" or deck == target or deck == target.get("deck",{}) or scout.climbing or (_descending and scout.platform != deck):
				continue
			if focus.distance_to(deck.foot) < 24:
				var marker := Terrain.world(deck.top,deck.base_y+deck.height) if _descending else Terrain.world(deck.foot,world.ground.height_at(deck.foot))
				_marks.append(camera.unproject_position(marker))
		if not scout.climbing and not second:
			if scout.platform.has("upper"):
				var upper: Dictionary = scout.platform.upper
				_next_ladder = camera.unproject_position(Terrain.world(upper.foot,upper.base_y))
				_marks.append(_next_ladder)
			elif scout.lower and not target:
				var high: Dictionary = scout.platform
				_marks.append(camera.unproject_position(Terrain.world(high.top,high.base_y+high.height)))
		if scout.swimming:
			_command = "泅渡中　WASD 游水　靠岸自動上水"
		elif scout.recovery > 0.0:
			_command = "高處落地　倒地恢復 %.1f 秒" % scout.recovery
		elif scout.climbing:
			match scout.climbing.type:
				"ladder": _command = "W 上爬　S 落梯　放手停留　%.1f / %.1f m" % [maxf(0,scout.position.y-scout.climbing.base_y),scout.climbing.height]
				"transfer": _command = "跨越車廂"
				"vault": _command = "翻越中"
				"drop": _command = "沿車身落地" if scout.avatar.action == "dismount" else "跳落中"
				"trench": _command = "翻過壕沿"
				_: _command = "攀爬中    %.1f / %.1f m" % [scout.position.y-scout.climbing.base_y,scout.climbing.height]
		elif target:
			var kind: String = target.type
			var goal: Vector2 = target.foot if _descending and not second else target.top
			var floor_y: float = scout.platform.base_y if scout.lower and not target.get("street",false) else world.ground.height_at(goal)
			var h: float = floor_y if _descending or kind in ["vault","trench"] else target.base_y+target.height
			var dismount: bool = scout.platform.get("type") in ["tram","wagon"]
			if kind == "drop" and not dismount and elevation-h > 2.5:
				_landing = camera.unproject_position(Terrain.world(goal,h+0.08))
			var action := "扶梯　S 落梯" if _descending else "扶梯　W 上爬"
			if second:
				action = "扶第二把梯　W 上天台"
			elif scout.lower:
				action = "扶梯　S 落返下層平台"
			match kind:
				"drop": action = "攀住邊沿落車　或直接行落去" if dismount else "跳落 %.1f m" % (elevation-h) + ("　落地會倒地" if elevation-h>2.5 else "")
				"trench": action = "攀出戰壕" if target.outward else "躍入戰壕"
				"ruin": action = "攀上殘樓"
				"tram": action = "攀上電車頂"
				"wagon": action = "攀上車廂頂"
				"cargo": action = "攀上貨堆"
				"vault": action = "翻越掩體"
			_command = "Space   " + action
		elif scout.wet:
			_command = "涉水中　移速 −25%" + ("　再行入深水會自動泅渡" if world.ground.swim_depth(focus)>0 else "")
		elif world.ground.lake_bounds.grow(10).has_point(focus) and world.ground.lake_bounds.has_area() \
				and absf(world.ground._shore(focus,world.ground.lake_bounds))<10 and not world.ground.decks.any(func(deck): return deck.has_point(focus)):
			_command = "可由湖岸下水　進入深水自動泅渡"
		elif scout.platform.get("type") in ["tram","wagon","ruin","cargo"]:
			_command = "無欄邊沿可直接行落去"
		elif scout.platform.get("overhead",false):
			_command = "鐵路斷橋　沿軌道上落"
		elif scout.platform.has("upper"):
			_command = "下層平台　沿外牆搵第二把梯"
		elif scout.platform:
			_command = "高台   %.1f m    ·    移至邊沿跳落" % [scout.platform.height]
		if field_prompt.contains("失守") and target and not target_id:
			_command += "　／　"+field_prompt
		if (target_id or field_prompt.begins_with("R   接管")) and not scout.climbing and scout.recovery <= 0:
			var access := field_prompt if field_prompt.begins_with("R   接管") else ""
			if target_id:
				access = "E   爆破　" + (access if access else "燃料油罐")
			_command = access + ("　"+_command if target else "")
		var gun: Dictionary = scout.mounted if scout.mounted else scout.nearby_mount(world)
		if gun:
			var label := "重機槍" if gun.kind == "mg_nest" else "迫擊炮"
			_command = "E   操作" + label
			if scout.mounted:
				_command = "%s　射界 ±%d°　／　僅供試瞄" % [label,gun.arc_deg]
				_marks.clear()
				_project_arc(camera,gun)
	queue_redraw()


func _project_arc(camera: Camera3D, gun: Dictionary) -> void:
	var span := deg_to_rad(gun.arc_deg)
	_full_circle = gun.arc_deg >= 180
	_pivot = camera.unproject_position(gun.pos)
	_sight = camera.unproject_position(gun.pos + Terrain.world(gun.heading * 8.0))
	for i in 65:
		var dir: Vector2 = gun.facing.rotated(lerpf(-span,span,i/64.0))
		_arc.append(camera.unproject_position(gun.pos + Terrain.world(dir * 8.0)))


func _draw_arc() -> void:
	draw_polyline(_arc,PANEL,4,true)
	draw_polyline(_arc,BRASS,1.8,true)
	if not _full_circle:
		for end in [_arc[0],_arc[-1]]:
			draw_dashed_line(_pivot.lerp(end,0.26),end,BRASS,1.6,6)
	draw_line(_pivot.lerp(_sight,0.34),_sight,PANEL,4,true)
	draw_line(_pivot.lerp(_sight,0.34),_sight,MINT,1.6,true)
	draw_arc(_sight,8,0,TAU,24,PANEL,4,true)
	draw_arc(_sight,8,0,TAU,24,MINT,2,true)
	for dir in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		draw_line(_sight+dir*5,_sight+dir*14,PANEL,4,true)
		draw_line(_sight+dir*5,_sight+dir*14,MINT,2,true)


func _text(p: Vector2, label: String, height: int, color: Color, width := -1.0) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(_font,p,label,align,width,height,color)


func _button(r: Rect2, key: String, label: String) -> void:
	var hot := r.has_point(get_local_mouse_position())
	draw_rect(r, BRASS if hot else PANEL)
	draw_rect(r.grow(-3), Color("827756"), false)
	_text(r.position + Vector2(13,26), key, 15, PANEL if hot else BRASS)
	_text(r.position + Vector2(52,27), label, 17, PANEL if hot else PARCHMENT)


func _draw() -> void:
	if not _font:
		return
	var bar := Rect2(18,18,maxf(309,_font.get_string_size(_title,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x + 85),68)
	draw_rect(bar,PANEL)
	draw_rect(Rect2(18,18,4,68),BRASS)
	_text(Vector2(36,46),_title,21,PARCHMENT)
	_text(Vector2(36,72),_detail,15,BRASS)
	_button(_map,"Tab","地圖桌")
	_button(_mode,"F","高空飛覽" if _walking else "落腳實走")
	if _timer:
		var timer_w := _font.get_string_size(_timer,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x + 32
		draw_rect(Rect2(size.x-timer_w-20,69,timer_w,34),PANEL)
		_text(Vector2(size.x-20-timer_w,93),_timer,17,BRASS,timer_w)
	if _walking:
		if not _arc.is_empty():
			_draw_arc()
		if _landing.is_finite():
			draw_arc(_landing,9,0,TAU,20,PANEL,4,true)
			draw_arc(_landing,9,0,TAU,20,BRASS,2,true)
			draw_circle(_landing,2,BRASS)
		for point in _marks:
			draw_circle(point,13,PANEL)
			var sign_y := -1 if _descending and point!=_next_ladder else 1
			for i in 2:
				var tip := point + Vector2(0, sign_y * (i * 6 - 6))
				draw_polyline(PackedVector2Array([tip+Vector2(-5,sign_y*4),tip,tip+Vector2(5,sign_y*4)]),BRASS,2,true)
		if not _afloat:
			var rim := Vector2(1,sin(deg_to_rad(49.0)))
			draw_set_transform(_player,0,rim)
			draw_arc(Vector2.ZERO,0.64*_scale,0,TAU,36,PANEL,4,true)
			draw_arc(Vector2.ZERO,0.64*_scale,0,TAU,36,MINT,2,true)
			draw_set_transform(Vector2.ZERO)
		if _command:
			var y := 20.0 if _player.y > size.y - 160 else size.y - 110
			var width := maxf(314,_font.get_string_size(_command,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+30)
			draw_rect(Rect2((size.x-width)/2,y,width,40),PANEL)
			_text(Vector2((size.x-width)/2,y+26),_command,17,BRASS,width)
	var center := Vector2(49,126)
	draw_circle(center,28,PANEL)
	draw_arc(center,25,0,TAU,48,BRASS,1,true)
	var cross := _north.orthogonal() * 6
	draw_colored_polygon(PackedVector2Array([center+_north*13,center+cross,center-cross]),BRASS)
	draw_colored_polygon(PackedVector2Array([center-_north*16,center+cross,center-cross]),PARCHMENT)
	_text(center+_north*19+Vector2(-5,4),"N",11,PARCHMENT)
	if not _walking:
		for dir in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			draw_line(_sight + dir*6, _sight + dir*14,PANEL,4,true)
			draw_line(_sight + dir*6, _sight + dir*14,PARCHMENT if _clear else BRASS,2,true)
		if not _clear:
			draw_rect(Rect2(size.x/2-106,size.y-54,212,36),PANEL)
			_text(Vector2(size.x/2-106,size.y-30),"落腳時移至附近空地",16,BRASS,212)
	var base := Vector2(20,size.y - 18)
	var length := _meters * _scale
	draw_rect(Rect2(base-Vector2(0,36),Vector2(length+94,36)),PANEL)
	var a := base + Vector2(14,-14)
	var b := a + Vector2.RIGHT*length
	draw_polyline(PackedVector2Array([a+Vector2.UP*7,a,b,b+Vector2.UP*7]),PARCHMENT,2,true)
	_text(b+Vector2(12,2),"%d m" % _meters,15,PARCHMENT)
	var legend := _level + ("　" if _level else "") + ("C  等高距 2 m" if contours else "C  顯示等高線")
	var band := _font.get_string_size(legend,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x + 29
	draw_rect(Rect2(base-Vector2(0,74),Vector2(band,34)),Color(PANEL,0.76))
	_text(base+Vector2(13,-51),legend,15,PARCHMENT)
	var help := "WASD 移動　Ctrl 蹲低　右拖 轉視角　Space 翻越／攀爬" if _walking else "WASD　Shift 加速　右拖 轉視角　滾輪 縮放　Home 全圖"
	if not _arc.is_empty():
		help = "滑鼠 轉向　右拖 轉視角　E 或移動 離座"
	elif _walking and _afloat:
		help = "放開方向鍵　浮水休息　　右拖　轉視角"
	var w := _font.get_string_size(help,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+36
	draw_rect(Rect2(size.x-w-20,size.y-54,w,36),PANEL)
	_text(Vector2(size.x-w-20,size.y-30),help,16,PARCHMENT,w)
