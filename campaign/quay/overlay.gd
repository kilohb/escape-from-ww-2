extends "res://hud.gd"

const Sites := preload("res://campaign/quay/sites.gd")

func hub_button() -> Rect2:
	if not game.return_requested.has_connections():
		return Rect2()
	if game.paused or game.spectating or game.field.winner >= 0:
		return Rect2(size.x-178,11,158,40)
	return Rect2(size.x-302,18,158,40)

func _draw() -> void:
	super._draw()
	if game and game.is_node_ready() and game.return_requested.has_connections():
		_button(KEY_F8,hub_button(),"F8   返回地圖桌",GOLD)

func battle_buttons() -> Array:
	if game.spectating or game.field.winner >= 0:
		var x := size.x/2 - 332
		var y := size.y-62
		return [
			[KEY_Z,Rect2(x,y,134,44),"Z   進攻 A",Sites.INK[0]],
			[KEY_C,Rect2(x+142,y,134,44),"C   進攻 B",Sites.INK[1]],
			[JOIN_DEFEND,Rect2(x+284,y,112,44),"加入守方",DANGER],
			[KEY_P,Rect2(x+404,y,138,44),"P   自由探圖",GOLD],
			[KEY_T,Rect2(x+550,y,114,44),"T   重開",LIGHT]]
	var buttons := [[KEY_TAB,Rect2(size.x-133,18,114,40),"Tab   觀戰",MINT]]
	if game.touring and game.plan_visible:
		for i in game.WALKS.size():
			buttons.append([game.VISIT+i,Rect2(31+i*72,251,68,34),game.WALKS[i][0],GOLD])
	return buttons

func _battle(f) -> void:
	if game.touring:
		_card(20,18,306,278 if game.plan_visible else 58)
		_label(33,42,"潮門海關   /   自由探圖",18,GOLD,heavy)
		_label(247,42,"G   收圖" if game.plan_visible else "G   展圖",15,MUTED)
		_label(33,65,"Space   翻越、上梯      W / S   升降",15,LIGHT)
		if game.plan_visible:
			_plan()
		_buttons()
		return
	if not game.spectating and f.winner < 0:
		super._battle(f)
		_capture(f,72)
		if Input.is_key_pressed(KEY_G):
			_card(20,58,306,198)
			_plan()
		else:
			_card(20,18,272,37)
			var tip := "Z   主攻 A     C   主攻 B" if game.player_side == 0 else "守住軍港同水閘"
			_label(34,42,tip+"       G   路線",16,LIGHT,heavy)
		return
	var mid := size.x*0.5
	_card(0,0,size.x,62)
	draw_rect(Rect2(20,14,4,34),GOLD)
	_label(36,40,"潮門海關",24,LIGHT,heavy)
	_label(148,38,"TIDEGATE   /   5v5",16,GOLD,narrow)
	_label(mid-189,39,"西岸進攻    %d" % f.strength[0],19,MINT,heavy)
	var t := ceili(f.remaining)
	_label(mid-60,42,"%02d:%02d" % [floori(t/60.0),t%60],29,LIGHT,narrow,120,HORIZONTAL_ALIGNMENT_CENTER)
	_label(mid+73,39,"%d    東岸守備" % f.strength[1],19,DANGER,heavy)
	_capture(f,62)
	if size.x > 1000:
		var right := hub_button().position.x-18 if game.return_requested.has_connections() else size.x-22
		_label(right-258,38,"G   查看路線       Esc   暫停",16,MUTED,heavy,258,HORIZONTAL_ALIGNMENT_RIGHT)
	if game.spectating and Input.is_key_pressed(KEY_G):
		_routes()
	var note := "攻方揀 A 或 B，圈內連續 15 秒人數佔優就贏"
	if f.winner >= 0:
		note = "攻方奪得 "+Sites.NAMES[f.captured] if f.winner == 0 else "守方保住兩個據點"
	_card(mid-208,size.y-107,416,36)
	_label(mid-208,size.y-83,note,17,GOLD if f.winner>=0 else LIGHT,heavy,416,HORIZONTAL_ALIGNMENT_CENTER)
	_buttons()

func _capture(f, y: float) -> void:
	for i in 2:
		var x := size.x/2-214+i*216
		var ink: Color = Sites.INK[i]
		var call: bool = (game.spectating or game.player_side == 0) and f.target_site == i
		_card(x,y,212,34)
		_label(x+10,y+22,Sites.NAMES[i],16,ink,heavy)
		if call:
			_label(x+86,y+22,"主攻",14,ink,heavy)
		var value := "%.1f / 15" % f.site_time[i]
		_label(x+128,y+22,value,16,LIGHT,narrow,73,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(x,y+30,212*minf(f.site_time[i]/f.HOLD,1),4),ink)

func _routes() -> void:
	draw_rect(Rect2(0,100,size.x,size.y-208),Color("141e20aa"))
	for link in game.scenery.links:
		for k in range(1,link.size()):
			var a: Vector2 = game.camera.unproject_position(link[k-1])
			var b: Vector2 = game.camera.unproject_position(link[k])
			if a.distance_to(b)>1:
				draw_dashed_line(a,b,LIGHT,2.5,7)
	for i in 2:
		if game.scenery.lines[i].size() < 2:
			continue
		for lane in 2:
			var line := PackedVector2Array()
			for point in game.scenery.lines[i][lane]:
				line.append(game.camera.unproject_position(point))
			if line.size() < 2:
				continue
			draw_polyline(line,SHADOW,8,true)
			draw_polyline(line,Sites.INK[i],4.0 if lane == 0 else 2.3,true)
			var tag: Vector2 = game.camera.unproject_position(Sites.ROUTES[i][lane][1])
			if lane == 1:
				tag.x -= 64
			_card(tag.x-41,tag.y-16,82,32)
			_label(tag.x-41,tag.y+6,["A","B"][i]+(" 長路" if lane==0 else " 短路"),16,Sites.INK[i],heavy,82,HORIZONTAL_ALIGNMENT_CENTER)
		var site: Vector2 = game.camera.unproject_position(Sites.CENTRES[i])
		draw_circle(site,26,PANEL)
		_label(site.x-25,site.y+9,["A","B"][i],26,Sites.INK[i],narrow,50,HORIZONTAL_ALIGNMENT_CENTER)
	for mark in [["中街",Vector3.ZERO],["守方轉點",Vector3(30.7,0,0)]]:
		var tag: Vector2 = game.camera.unproject_position(mark[1])
		_card(tag.x-46,tag.y-16,92,32)
		_label(tag.x-46,tag.y+6,mark[0],16,LIGHT,heavy,92,HORIZONTAL_ALIGNMENT_CENTER)

func _plan() -> void:
	var mid := Vector2(173,159)
	var scale_m := 2.68
	var map = game.scenery
	var extent: Vector2 = map.span * scale_m
	draw_rect(Rect2(mid-extent/2,extent),Color("344942"))
	draw_rect(Rect2(mid-extent/2,Vector2(extent.x,5)),Color("61a9ad"))
	for lot in map.LOTS:
		var r: Rect2 = lot[0]
		draw_rect(Rect2(mid+r.position*scale_m,r.size*scale_m),Color("998c70"))
	for r: Rect2 in game.Encounter.FLOORS:
		draw_rect(Rect2(mid+r.position*scale_m,r.size*scale_m),Color("bc764c"))
		draw_rect(Rect2(mid+r.position*scale_m,r.size*scale_m),GOLD,false,1.2)
	for wall: Rect2 in map.Sluice.WALLS:
		draw_rect(Rect2(mid+wall.position*scale_m,wall.size*scale_m),Color("84c9c4"))
	for link in map.links:
		var connector := PackedVector2Array()
		for q in link:
			connector.append(mid+Vector2(q.x,q.z)*scale_m)
		if connector.size()>1:
			draw_polyline(connector,Color(LIGHT,0.5),1,true)
	for i in 2:
		var centre: Vector3 = Sites.CENTRES[i]
		var site := mid+Vector2(centre.x,centre.z)*scale_m
		for lane in map.lines[i].size():
			var path := PackedVector2Array()
			for q in map.lines[i][lane]:
				path.append(mid+Vector2(q.x,q.z)*scale_m)
			if path.size() > 1:
				draw_polyline(path,Color(Sites.INK[i],0.67),1.36,true)
		draw_circle(site,map.RADIUS*scale_m,Sites.INK[i],true,-1,true)
		draw_string(narrow,site+Vector2(-10,6),["A","B"][i],HORIZONTAL_ALIGNMENT_CENTER,20,17,PANEL)
	var p: Vector3 = game.player.position
	var spot := mid+Vector2(p.x,p.z)*scale_m
	var fwd: Vector3 = -game.avatar.basis.z
	draw_line(spot,spot+Vector2(fwd.x,fwd.z)*10,MINT,2.4,true)
	draw_circle(spot,5.5,PANEL,true,-1,true)
	draw_circle(spot,3.9,MINT,true,-1,true)

func _reticle() -> void:
	if not game.over_plan():
		super._reticle()

func _overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a1415aa"))
	var p := size*0.5-Vector2(271,179)
	_card(p.x,p.y,542,358)
	_label(p.x+30,p.y+50,"潮門海關   /   5v5",27,GOLD,heavy)
	var lines := [
		"攻方須在兩分鐘內於 A 或 B 連續佔優十五秒。",
		"Z 主攻 A　C 主攻 B　按住 G 查看長短路",
		"WASD   移動      Ctrl   蹲低      滑鼠左鍵   射擊",
		"Space   翻越或上梯      W / S   爬梯或退回",
		"Tab   切換觀戰並重開      P   自由探圖      T   重開",
		"1 – 7   武器      R   裝填      M   配樂"]
	for i in lines.size():
		_label(p.x+30,p.y+92+33*i,lines[i],18,LIGHT)
	_label(p.x+30,p.y+320,"Esc   繼續",20,MINT,heavy)
