extends Control

const INK := Color("12211ef4")
const DARK := Color("0d1917db")
const PALE := Color("f4ebcf")
const GOLD := Color("f3ce83")
const TEAMS := [Color("83ebca"),Color("ff9979")]
const LABELS := ["石橋","十字古鎮"]
const ORDERS := {"ATTACK":"進攻","DEFEND":"守備","FLANK":"側擊","RETREAT":"撤整"}
var game
var font := SystemFont.new()
var buttons := {}
var zoom := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	font.font_names = ["Microsoft JhengHei","PingFang TC","Noto Sans TC","Noto Sans CJK TC"]
	font.font_weight = 600


func click(p: Vector2) -> bool:
	for key in buttons:
		if buttons[key].has_point(p):
			if key==8: game._return()
			else: game.join(key)
			return true
	return false


func _text(p: Vector2, label: String, color := PALE, px := 16, width := -1.0) -> void:
	draw_string(font,p,label,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,px,color)


func _button(key: int,r: Rect2,title: String,tint: Color) -> void:
	buttons[key] = r
	var over := r.has_point(get_local_mouse_position())
	draw_rect(r,tint if over else DARK)
	draw_rect(r,tint,false,1.2)
	_text(r.position+Vector2(0,r.size.y*0.5+6),title,INK if over else tint,16,r.size.x)


func _project(p: Vector3) -> Vector2:
	return game.camera.unproject_position(p)


func _ring(p: Vector3,r: float,color: Color,thick := 2.0) -> void:
	var c := _project(p)
	var radius := zoom*r
	if not Rect2(Vector2.ZERO,size).grow(radius).has_point(c): return
	draw_set_transform(c,0,Vector2(1,0.799))
	draw_arc(Vector2.ZERO,radius,0,TAU,72,DARK,thick+1.8,true)
	draw_arc(Vector2.ZERO,radius,0,TAU,72,color,thick,true)
	draw_set_transform(Vector2.ZERO)


func _tags() -> void:
	for site in game.sites:
		var tip := _project(site.pole.global_position+Vector3.UP*12.3)+Vector2(-36,-26)
		draw_rect(Rect2(tip,Vector2(72,23)),DARK)
		_text(tip+Vector2(0,17),LABELS[int(site.id=="z_town")],TEAMS[site.owner],14,72)
	for item in game.guns.items:
		var base := _project(item.seat_pos)
		if not Rect2(Vector2.ZERO,size).has_point(base): continue
		var mark := "MG" if item.kind=="mg_nest" else "迫"
		if game.player and game.player.position.distance_to(item.seat_pos)>18: continue
		if item.gunner: continue
		var box := Rect2(base+Vector2(-15,-31),Vector2(30,19))
		draw_rect(box,DARK)
		_text(box.position+Vector2(0,15),mark,GOLD,13,30)
	for u in game.fighters:
		if u.condition=="dead" or not u.visible: continue
		var c: Color = TEAMS[u.side]
		if u==game.player:
			_ring(u.position,0.77,PALE)
		var cap := _project(u.avatar.head_center())-Vector2(0,10)
		if u.condition=="down":
			draw_circle(cap,8,INK)
			draw_line(cap-Vector2(4,0),cap+Vector2(4,0),c,2)
			draw_line(cap-Vector2(0,4),cap+Vector2(0,4),c,2)
		else:
			var points := PackedVector2Array([cap+Vector2(-6,-2),cap+Vector2(0,2),cap+Vector2(6,-2)])
			draw_polyline(points,INK,5,true)
			draw_polyline(points,PALE if u==game.player else c,2.6,true)
			if u.slot%5==0:
				draw_line(cap+Vector2(-5,-6),cap+Vector2(5,-6),c,2)
	for trace in game.tracers:
		if game.player and trace.side!=game.player.side and game.guns.mounted(game.player):
			if trace.a.distance_to(game.player.position)>game.sight_range(game.player): continue
		var a := _project(trace.a)
		var b := _project(trace.b)
		var phase: float = clampf((trace.end_time-game.elapsed)/0.085,0,1)
		draw_line(b.lerp(a,phase),b.lerp(a,maxf(0,phase-0.38)),Color(GOLD,phase),2,true)
		draw_circle(a,3.5*phase,Color("ffecaf"))
	for shell in game.guns.shells:
		if shell.left>game.guns.WARNING: continue
		_ring(shell.point,3.5,Color("ff6745"),3)
		_ring(shell.point,2.0,GOLD,1)
		var p := _project(shell.point)
		if not Rect2(Vector2.ZERO,size).grow(zoom*3.5).has_point(p): continue
		p.y += zoom*2.8+22
		p = p.clamp(Vector2(43,97),size-Vector2(43,86))
		draw_rect(Rect2(p-Vector2(42,12),Vector2(84,24)),INK)
		_text(p+Vector2(-42,5),"落彈 %.1f"%shell.left,TEAMS[1],14,84)
	for p in game.thrower.live_grenades:
		_ring(p,3.5,TEAMS[1],1.4)
	for dir in game.guns.bearings(game.player):
		# An octant on the edge, never a world-space targeting point.
		var tip: Vector2 = size*0.5+_edge(Vector2(dir.x,dir.y*0.799))
		var side: Vector2 = dir.orthogonal()*6
		draw_rect(Rect2(tip-Vector2(25,12),Vector2(50,24)),INK)
		_text(tip+Vector2(-25,5),"敵炮",TEAMS[1],14,50)
		var arrow: Vector2 = tip+dir*30
		draw_colored_polygon([arrow+dir*10,arrow+side,arrow-side],TEAMS[1])


func _edge(d: Vector2) -> Vector2:
	var extent := d.abs()/(size*0.5-Vector2(58,128))
	return d/maxf(0.001,maxf(extent.x,extent.y))


func _spot(mark: Dictionary) -> void:
	var p := _project(mark.pos)
	var color := Color(GOLD,1.0-smoothstep(2.0,5.0,mark.age))
	var offscreen := not Rect2(16,98,size.x-32,size.y-182).has_point(p)
	if offscreen: p = size*0.5+_edge(p-size*0.5)
	var diamond := PackedVector2Array([p+Vector2.UP*10,p+Vector2.RIGHT*10,p+Vector2.DOWN*10,p+Vector2.LEFT*10,p+Vector2.UP*10])
	draw_polyline(diamond,Color(INK,color.a),5,true)
	draw_polyline(diamond,color,2.5,true)
	if offscreen:
		var dir := (p-size*0.5).normalized()
		draw_line(p+dir*13,p+dir*24,color,3,true)


func _mortar(g: Dictionary,u) -> Color:
	var fix: Dictionary = game.guns.solution(g,u,game.aim)
	var valid: bool = fix.distance>=game.guns.NEAR and fix.distance<=game.guns.FAR
	var color: Color = TEAMS[0] if fix.calibrated else (Color.WHITE if fix.blind else GOLD)
	var label := "已校射" if fix.calibrated else ("盲射 ×2" if fix.blind else "目視範圍")
	for mark in game.orders.sightings(u): _spot(mark)
	for r in [game.guns.NEAR,game.guns.FAR]: _ring(g.pos,r,Color(GOLD,0.65),1.5)
	var p := _project(game.aim)
	if not valid:
		color = TEAMS[1]
		label = "太近" if fix.distance<game.guns.NEAR else "超出射程"
	elif fix.blind:
		draw_set_transform(p,0,Vector2(1,0.799))
		var radius: float = zoom*fix.scatter
		var n := maxi(16,roundi(radius*TAU/21))
		for i in n:
			draw_arc(Vector2.ZERO,radius,i*TAU/n,(i+0.58)*TAU/n,5,DARK,4,true)
			draw_arc(Vector2.ZERO,radius,i*TAU/n,(i+0.58)*TAU/n,5,color,2,true)
		draw_set_transform(Vector2.ZERO)
	else:
		_ring(game.aim,fix.scatter,color,2.4)
	var text := "%s   %.1f m"%[label,fix.distance]
	if valid: text += "   ±%.1f m"%fix.scatter
	var h: float = zoom*fix.scatter*0.799+22 if valid else 38
	var above := p.y-h>103
	var tag := (p+Vector2(0,-h if above else h)).clamp(Vector2(108,103),size-Vector2(108,95))
	draw_rect(Rect2(tag-Vector2(102,16),Vector2(204,32)),INK)
	draw_rect(Rect2(tag-Vector2(102,16),Vector2(4,32)),color)
	_text(tag+Vector2(-102,5),text,color,15,204)
	return color


func _aim(u) -> void:
	var g: Dictionary = game.guns.mounted(u)
	var point: Vector2 = game.cursor
	var color := PALE
	if g and g.kind=="mortar_pit":
		color = _mortar(g,u)
		point = _project(game.aim)
	elif g:
		var arc := PackedVector2Array()
		for n in 41:
			var d: Vector2 = g.facing.rotated(deg_to_rad(g.arc_deg)*(n/20.0-1))
			arc.append(_project(g.pos+Vector3(d.x,0,d.y)*10))
		var pivot := _project(g.pos)
		for end in [arc[0],arc[-1]]:
			draw_dashed_line(pivot.lerp(end,0.24),end,GOLD,1.6,6)
		draw_polyline(arc,DARK,4,true)
		draw_polyline(arc,GOLD,2,true)
		var distance := Vector2(game.aim.x-g.pos.x,game.aim.z-g.pos.z).length()
		point = _project(g.pos+Vector3(g.heading.x,0,g.heading.y)*distance)
		draw_line(_project(g.muzzle_pos),point,Color(TEAMS[0],0.48),1.3,true)
	for d in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		draw_line(point+d*5,point+d*13,INK,4,true)
		draw_line(point+d*5,point+d*13,color,2,true)


func _header() -> void:
	draw_rect(Rect2(0,0,size.x,82),INK)
	var mid := size.x/2
	var t := ceili(game.remaining)
	_text(Vector2(mid-55,36),"%02d:%02d"%[t/60,t%60],PALE,24,110)
	var location := "觀戰"
	if game.player:
		location = "戰區外"
		for i in 2:
			if game.in_zone(game.sites[i],game.player.position):
				location = LABELS[i]+"區內"
				break
	_text(Vector2(mid-55,65),location,GOLD,14,110)
	for i in 2:
		var x := mid-300 if i==0 else mid+60
		var site: Dictionary = game.sites[i]
		var c: Color = TEAMS[site.owner]
		_text(Vector2(x,26),LABELS[i],c,19)
		_text(Vector2(x+84,25),"中立 45",GOLD,13,70)
		_text(Vector2(x+158,26),"%.1f / 90"%(floorf(site.score*10.0)*0.1),PALE,16,80)
		draw_rect(Rect2(x,37,238,8),Color("75473c"))
		draw_rect(Rect2(x,37,238*site.score/game.HOLD,8),TEAMS[0])
		draw_rect(Rect2(x+118,32,2,18),GOLD)
		var lead: int = site.inside[0]-site.inside[1]
		var note := "持平"
		if site.owner==0: note = "攻方控制"
		elif lead>0: note = "推進 +1"
		elif lead<0: note = "回防 −0.25" if site.score>0 else "守方控制"
		_text(Vector2(x,68),"區內 %d 對 %d     %s"%[site.inside[0],site.inside[1],note],GOLD,14)
		x = 20 if i==0 else size.x-365
		_text(Vector2(x,30),"%s　現役 %d　預備 %d"%["攻方" if i==0 else "守方",game.strength[i],game.reserves[i]],TEAMS[i],17)
		for slot in 2:
			var q: Dictionary = game.orders.squads[i*2+slot]
			_text(Vector2(x+slot*154,60),"%d 班  %s · %s"%[slot+1,ORDERS[q.order],LABELS[q.site]],PALE,14)
	_button(8,Rect2(size.x-151,7,137,33),"F8  返回地圖桌",GOLD)


func _draw() -> void:
	if not game or not game._started: return
	buttons.clear()
	zoom = size.x/game.camera.size
	_tags()
	if game.winner<0 and game.player and game.player.condition=="ready":
		_aim(game.player)
	var mid := size.x*0.5
	var y := size.y-59
	draw_rect(Rect2(0,y-10,size.x,69),INK)
	if game.winner>=0:
		draw_rect(Rect2(mid-230,size.y/2-55,460,110),INK)
		_text(Vector2(mid-230,size.y/2),["攻方佔領戰區","守方守住戰區"][game.winner],TEAMS[game.winner],26,460)
		_text(Vector2(mid-230,size.y/2+33),"F8   返回地圖桌",GOLD,17,460)
	elif not game.player:
		_text(Vector2(22,y+32),"觀戰　WASD 移動　滾輪 縮放　1 石橋全景　2 古鎮全景",PALE,16)
		_button(0,Rect2(mid-146,y+1,140,46),"Z   加入攻方",TEAMS[0])
		_button(1,Rect2(mid+6,y+1,140,46),"C   加入守方",TEAMS[1])
		_text(Vector2(size.x-328,y+31),"波蘭 1939　／　兩據點實戰　10v10",GOLD,16)
	else:
		var u = game.player
		var message: String = game.guns.status(u)
		if u.condition!="ready":
			message = {"down":"重傷　等待救援","dead":"陣亡　等待增援","stun":"暈眩"}[u.condition]
		if not message:
			var gun: Dictionary = game.Data.GUNS[u.weapon]
			message = "%s　%d / %d　%s"%[gun.name,u.ammo,u.reserve,"換彈 %.1f"%u.reload_left if u.reload_left>0 else "R 換彈"]
		var help := "WASD 移動　Ctrl 蹲　X 趴　H 救援　G 手雷　Q 煙霧　V 火瓶"
		var seat: Dictionary = game.guns.mounted(u)
		if seat:
			help = "滑鼠瞄準　按住左鍵連射　移動離座" if seat.kind=="mg_nest" else "貼邊推鏡　金菱形為友軍報點　白虛線為盲射　紅圈為落彈預警"
		elif u.condition=="dead" and game.reserves[u.side]==0:
			message = "陣亡　預備兵力已耗盡"
			help = "Tab  返回觀戰或接替同隊現役士兵"
		_text(Vector2(22,y+31),message,GOLD,17)
		_text(Vector2(mid-270,y+31),help,PALE,15,540)
		_button(-1,Rect2(size.x-165,y+1,145,45),"Tab  返回觀戰",PALE)
	_header()
