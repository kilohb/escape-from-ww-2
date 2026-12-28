extends "res://campaign/skirmish/combat.gd"

signal return_requested

const Overlay := preload("res://campaign/skirmish/overlay.gd")
# Bridge deck, west wreck, east bunker and MG. The mortar and river trenches
# support the crossing from outside it. Town follows the four perimeter roads.
const SITES := {
	"z_bridge": Rect2(-13,4,65,42),
	"z_town": Rect2(112,-66,94,116),
}
const OVERVIEW := 290.0
const LIMIT := 600.0
const HOLD := 90.0
const REPLACE := 10.0
const STREET := 45.0
var data: Dictionary
var sites: Array[Dictionary] = []
var remaining := LIMIT
var winner := -1
var strength := [10,10]
var reserves := [30,30]
var ai_usec := 0
var decision_usec := 0
var action_usec := 0
var tick_usec := 0
var camera: Camera3D
var listener: AudioListener3D
var hud: Overlay
var focus := Vector3.ZERO
var width := 92.0
var cursor := Vector2.ZERO
var _look := Vector2.ZERO
var _view_seat := ""
var _gun_cursor := Vector2.INF
var _replace := {}
var _wounded: Array[Fighter] = []
var _single := false
var _crawl := false
var _keys := {}
var _started := false
var _step := 0


func _ready() -> void:
	if OS.has_feature("release_demo") or "--demo" in OS.get_cmdline_user_args() or "--demo" in OS.get_cmdline_args() or data.get("id")!="poland_1939":
		process_mode = PROCESS_MODE_DISABLED
		return
	process_mode = PROCESS_MODE_ALWAYS
	rng.seed = 1939
	level = Builder.new()
	add_child(level)
	level.build(data,true)
	setup_combat()
	for id in SITES:
		var pole: Node3D = level.landmarks.flagpoles[id]
		# Bolt the bridge mast to the north parapet, clear of the traffic lane.
		pole.global_position = Vector3(18,level.ground.DECK_LEVEL+0.87,18.43) if id=="z_bridge" else terrain.floor_at(Vector3(152,0,-16))
		pole.scale = Vector3.ONE*1.6
		var border := preload("res://campaign/skirmish/perimeter.gd").new()
		border.build(level.ground,SITES[id])
		add_child(border)
		sites.append({"id":id,"owner":1,"score":0.0,"inside":[0,0],"bounds":SITES[id],
				"pole":pole,"border":border,"points":level.zone_combat_data[id].capture_points})
	for i in 20:
		var u := Fighter.new()
		u.id = i
		u.side = int(i>=10)
		u.slot = i%10
		add_child(u)
		var model := preload("res://campaign/scout_motion.gd").new()
		u.add_child(model)
		u.deploy(1,rng,model)
		u.nav.avoidance_enabled = false
		fighters.append(u)
		_deploy(u,true)
	orders.setup(self)
	guns.setup(self)
	camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.rotation_degrees.x = -53
	camera.far = 360
	camera.make_current()
	listener = AudioListener3D.new()
	add_child(listener)
	listener.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Overlay.new()
	hud.game = self
	layer.add_child(hud)
	cursor = get_viewport().get_visible_rect().size*0.5
	_overlook(sites[0].bounds)
	_view(0)
	_started = true


func _deploy(u: Fighter, initial: bool) -> bool:
	if initial:
		var start := [Vector3(-19,0,24),Vector3(-24,0,31),Vector3(41,0,24),Vector3(151,0,-12)]
		u.position = terrain.nearest(start[u.id/5]+Vector3((u.id%2)*1.35,0,(u.slot%5-2)*1.8))
	else:
		var rear := orders.rear_spawn(u)
		if not rear.is_finite(): return false
		u.position = rear
	new_life(u)
	u.team = "ally" if u.side==0 else "enemy"
	u._state("ready")
	u.helmet = int(u.slot<2)
	u.equip_inventory(2 if u.slot==5 else (3 if u.slot==8 else int(u.slot<2)))
	u.avatar.set_gear(u.team,u.helmet,u.vest)
	u.avatar.rotation.y = -PI*0.5 if u.side==0 else PI*0.5
	u.avatar.crawling = false
	u.avatar.treating = false
	u.velocity = Vector3.ZERO
	u.intent.clear()
	u.suppression = 0
	u.suppressed_age = INF
	u.heard_age = INF
	u.heard_from = Vector3.ZERO
	u.grenade_cd = 0
	u.flash_cd = 0
	u.smoke_cd = 0
	u.phase = Fighter.Peek.COVER
	u.exposure = 1
	u.grace = 0
	u.reload_left = 0
	u.toss_left = 0
	u.treatment = 0
	u.fire_delay = 0
	u.braced = false
	u.crouched = false
	u.heat = 0
	u.motion = 1
	u.kits = 1
	u.grenades = 2 if u.side==0 else 1
	u.smokes = int(u.slot%5<3)
	u.flashes = int(u.slot%5==1)
	_bottles[u.id] = true
	var gun: Dictionary = Data.GUNS[u.weapon]
	u.ammo = gun.mag
	var id := Kit.ammo_id(u.weapon)
	var stack: int = Kit.ITEMS[id].stack
	var rounds: int = gun.mag*4
	for i in ceili(float(rounds)/stack):
		u.inventory.pack.append(Kit.item(id,mini(stack,rounds-i*stack)))
	u._pose(0.3)
	u.reset_physics_interpolation()
	return true


func join(side: int) -> void:
	if winner>=0: return
	_view_seat = ""
	_look = Vector2.ZERO
	if player:
		guns.leave(player)
		player.intent = {}
		player = null
	_keys.clear()
	_crawl = false
	trigger = false
	_single = false
	player_move = Vector2.ZERO
	if side>=0:
		for u in fighters:
			if u.side==side and u.condition=="ready" and not guns.mounted(u):
				player = u
				break
		if not player:
			for u in fighters:
				if u.side==side and u.condition=="ready":
					player = u
					break
	if player:
		player.intent = {}
		player.avatar.treating = false
		focus = player.position
	width = STREET if player else 86.0
	_view(0)


func in_zone(site: Dictionary, p: Vector3) -> bool:
	# The walk grid already excludes deep river water, including under the deck.
	return site.bounds.has_point(Vector2(p.x,p.z)) and terrain.valid(p) \
			and absf(p.y-terrain.floor_at(p).y)<=0.42


func _score(dt: float) -> void:
	strength = [0,0]
	var alive := [0,0]
	for site in sites:
		site.inside = [0,0]
		site.moving = false
	for u in fighters:
		if u.condition!="dead":
			alive[u.side] += 1
		if u.condition!="ready": continue
		strength[u.side] += 1
		for site in sites:
			if in_zone(site,u.position):
				site.inside[u.side] += 1
				break
	var step := minf(dt,remaining)
	for site in sites:
		if site.owner==0: continue
		var lead: int = site.inside[0]-site.inside[1]
		var rate := 1.0 if lead>0 else (-0.25 if lead<0 else 0.0)
		var before: float = site.score
		site.score = clampf(site.score+step*rate,0,HOLD)
		var neutral := HOLD*0.5
		if absf(site.score-neutral)<0.00001: site.score = neutral
		if site.score>=HOLD-0.00001:
			site.score = HOLD
			site.owner = 0
			sounds.alert.play()
		site.moving = site.score!=before
		site.border.refresh(site.owner,site.inside)
		var faction: String = data.factions.defend if site.score<neutral else data.factions.attack
		level.landmarks.set_zone(site.id,faction,absf(site.score-neutral)/neutral)
	remaining = maxf(0,remaining-step)
	if (sites[0].owner==0 and sites[1].owner==0) or alive[1]+reserves[1]==0:
		winner = 0
	elif remaining<=0.00001 or alive[0]+reserves[0]==0:
		winner = 1
	if winner>=0:
		trigger = false
		thrower.process_mode = PROCESS_MODE_DISABLED
		sounds.alert.play()


func _physics_process(dt: float) -> void:
	if not _started or winner>=0: return
	var begin := Time.get_ticks_usec()
	# Stagger work relative to this round. Frames spent at the table or
	# capturing a screenshot must not decide which team acts first.
	_step += 1
	elapsed += dt
	guns._flights(dt)
	hazards(dt)
	var hazard_usec := Time.get_ticks_usec()-begin
	_wounded.clear()
	for u in fighters:
		u.tick(dt)
		if u.condition=="dead":
			if not _replace.has(u.id):
				_replace[u.id] = elapsed+REPLACE
			elif reserves[u.side]>0 and elapsed>=_replace[u.id]:
				if _deploy(u,false):
					reserves[u.side] -= 1
					_replace.erase(u.id)
				else:
					_replace[u.id] = elapsed+0.5
			continue
		if u.condition=="down":
			_wounded.append(u)
		u.casualty_age += dt
		if (_step+u.id)%6==0:
			u.braced = terrain.braced(u)
		_service(u,dt)
	var thinking := Time.get_ticks_usec()
	orders.tick(dt)
	decision_usec = Time.get_ticks_usec()-thinking
	player_move = Vector2(int(_keys.has(KEY_D))-int(_keys.has(KEY_A)),int(_keys.has(KEY_S))-int(_keys.has(KEY_W))).normalized()
	aim = _cursor_point()
	var acting := Time.get_ticks_usec()
	var seated := player!=null and not guns.mounted(player).is_empty()
	guns.tick(dt,_single)
	if seated and not guns.mounted(player):
		trigger = false
		_single = false
	action_usec = Time.get_ticks_usec()-acting+hazard_usec
	for n in fighters.size():
		var u := fighters[(n+10*(_step%2))%20]
		if u.condition=="dead": continue
		var action_start := Time.get_ticks_usec()
		if u.condition=="ready":
			if guns.mounted(u):
				u.velocity = Vector3.ZERO
				u.avatar.crawling = false
				u.crouched = guns.mounted(u).kind=="mortar_pit"
			elif u==player:
				_manual(u,dt)
			else:
				_infantry(u,dt)
		action_usec += Time.get_ticks_usec()-action_start
		u._pose(dt)
		var mounted := guns.mounted(u)
		if mounted and u.condition=="ready":
			u.avatar.operate(mounted)
			u.sync_pose()
	guns.release_casualties()
	_single = false
	_score(dt)
	ai_usec = decision_usec+action_usec
	tick_usec = Time.get_ticks_usec()-begin
	_view(dt)


func _service(u: Fighter,dt: float) -> void:
	u.grenade_cd = maxf(0,u.grenade_cd-dt)
	u.smoke_cd = maxf(0,u.smoke_cd-dt)
	u.flash_cd = maxf(0,u.flash_cd-dt)
	u.toss_left = maxf(0,u.toss_left-dt)
	u.avatar.toss = u.toss_left/0.32
	u.heat = maxf(0,u.heat-dt*Data.COOLING)
	if u.condition!="ready" or guns.mounted(u): return
	var gun: Dictionary = Data.GUNS[u.weapon]
	var settle := Data.settle_time(u.weapon,u.avatar.low_profile(),u.braced)
	u.motion = 1.0 if u.velocity.length_squared()>0.01 else maxf(0,u.motion-dt/settle)
	if u.reload_left>0:
		u.reload_left = maxf(0,u.reload_left-dt)
		if u.reload_left<=0:
			u.ammo += u.inventory.draw_ammo(u.weapon,gun.mag-u.ammo)
	elif u.ammo==0 and u.reserve>0 and u!=player:
		u.reload_left = gun.reload


func _aid(u: Fighter,dt: float,free: bool) -> bool:
	var nearby: Array[Fighter] = []
	if _wounded and free and u.kits>0 and not danger(u) and u.reload_left<=0:
		for v in _wounded:
			if v.condition=="down" and u.position.distance_squared_to(v.position)<2.5*2.5 and not danger(v) and terrain.clear(u.position+Vector3.UP*0.55,v.position+Vector3.UP*0.55):
				nearby.append(v)
	u.avatar.treating = nearby.any(func(v): return v.side==u.side)
	u.treatment = u.treatment+dt if u.avatar.treating else 0.0
	if u.treatment>=1.5:
		for v in nearby: v.revive()
		u.kits -= 1
		u.treatment = 0
	return u.avatar.treating


func _infantry(u: Fighter, dt: float) -> void:
	if evade(u,dt): return
	var intent := u.intent
	var target := intent.get("fire_target") as Fighter
	var goal: Vector3 = intent.get("move_target",u.position)
	var watch: Vector3 = intent.get("watch_target",goal)
	var stance: String = intent.get("stance","stand")
	var blind: Vector3 = intent.get("suppress_point",Vector3.INF)
	if target and target.condition!="ready":
		target = null
	if (_wounded or u.avatar.treating) and _aid(u,dt,not target and u.toss_left<=0):
		goal = u.position
		stance = "crouch"
	else:
		for key in THROW_KEYS:
			if intent.get(key) is Vector3:
				toss(u,intent[key],THROW_KEYS[key])
				intent.erase(key)
				break
	var hide := u.braced and (u.suppression>=0.65 or u.reload_left>0)
	var peek: bool = u.braced and intent.get("peek",false)
	u._peek(dt,peek,hide or (stance=="crouch" and not peek))
	u.crouched = u.phase!=Fighter.Peek.FIRE and (hide or stance=="crouch" or peek)
	u.avatar.crawling = stance=="prone" and not u.crouched
	var speed := Fighter.CRAWL_SPEED if u.avatar.crawling else (Fighter.CROUCH_SPEED if u.crouched else Fighter.RUN_SPEED)
	terrain.move(u,goal,speed*Data.GUNS[u.weapon].get("speed",1.0),dt)
	if target:
		watch = target.position
	elif u.velocity.length_squared()>0.01:
		watch = u.position+u.velocity
	var d := watch-u.position
	if d.length_squared()>0.01:
		u.avatar.rotation.y = rotate_toward(u.avatar.rotation.y,atan2(-d.x,-d.z),dt*6)
	if target:
		_fire(u,target,target.position)
	elif blind.is_finite() and u.facing(blind) and thrower.obscured(u.position+Vector3.UP,blind+Vector3.UP):
		_fire(u,null,blind+Vector3.UP)


func _manual(u: Fighter,dt: float) -> void:
	if u.avatar.dive_left>0 and evade(u,dt): return
	var gun: Dictionary = Data.GUNS[u.weapon]
	var treating := _aid(u,dt,_keys.has(KEY_H) and player_move.is_zero_approx())
	u.crouched = treating or _keys.has(KEY_CTRL)
	u.avatar.crawling = not u.crouched and (_crawl or (gun.get("needs_support",false) and trigger and not u.braced))
	u.phase = Fighter.Peek.COVER
	var speed := Fighter.CRAWL_SPEED if u.avatar.crawling else (Fighter.CROUCH_SPEED if u.crouched else Fighter.RUN_SPEED)
	terrain.steer(u,Vector3(player_move.x,0,player_move.y),speed*gun.get("speed",1.0),dt)
	var d := aim-u.position
	if d.length_squared()>0.01:
		u.avatar.rotation.y = atan2(-d.x,-d.z)
	if _single or (gun.automatic and trigger):
		_fire(u,null,aim+Vector3.UP*1.04)


func _cursor_point() -> Vector3:
	var seat := guns.mounted(player)
	if seat.get("kind")=="mg_nest":
		# Holding the pointer still must not turn the traverse into a feedback
		# loop as the camera catches up with the barrel.
		if _view_seat!=seat.id:
			_gun_cursor = cursor
			return terrain.floor_at(seat.pos+Vector3(seat.heading.x,0,seat.heading.y)*30.0)
		if cursor==_gun_cursor: return aim
		_gun_cursor = cursor
	var ray := camera.project_ray_normal(cursor)
	var from := camera.project_ray_origin(cursor)
	var y := focus.y
	var hit := from
	for i in 5:
		hit = terrain.floor_at(from+ray*((y-from.y)/ray.y))
		if absf(hit.y-y)<0.02: break
		y = hit.y
	if player and seat.get("kind")!="mortar_pit":
		for u in fighters:
			if u.side==player.side or u.condition!="ready": continue
			if camera.unproject_position(u.avatar.body_center()).distance_to(cursor)<12 and visible_enemy(player,u,true):
				return u.position
	return hit


func _view(dt: float) -> void:
	var size := get_viewport().get_visible_rect().size
	if player:
		var seat := guns.mounted(player)
		if _view_seat!=seat.get("id",""):
			_view_seat = seat.get("id","")
			_look = Vector2.ZERO
		width = STREET
		var offset := cursor-size*0.5
		var ground := Vector2(offset.x,offset.y/sin(-camera.rotation.x))/size.x
		var origin: Vector3 = seat.get("pos",player.position)
		if seat.get("kind")=="mortar_pit":
			# Same glide as the rifle scope. Inside the central 65% the view
			# stays put, so a small adjustment never drags the target away.
			var edge := (offset*2.0/size).abs()
			var speed := 22.0*smoothstep(0.65,1.0,maxf(edge.x,edge.y))
			_look = (_look+ground.normalized()*speed*dt).limit_length(guns.FAR)
			focus = terrain.floor_at(origin+Vector3(_look.x,0,_look.y))
		else:
			var look := ground*19.0
			if seat:
				var dir: Vector2 = seat.heading
				var screen := Vector2(dir.x,dir.y*sin(-camera.rotation.x)*size.aspect()).abs()
				look = dir*(sight_range(player)-STREET*0.35/maxf(screen.x,screen.y))
			_look = _look.lerp(look,1.0-exp(-11*dt))
			focus = origin+Vector3(_look.x,0.9,_look.y)
	else:
		focus = terrain.floor_at(focus+Vector3(player_move.x,0,player_move.y)*dt*width*0.62)
		focus.x = clampf(focus.x,-50,217)
		focus.z = clampf(focus.z,-75,130)
	# Panning changes the view, never the observer's eyes or weapon range.
	for u in fighters:
		u.visible = not player or u.side==player.side or visible_enemy(player,u,true)
	camera.size = width
	camera.position = focus+camera.basis.z*165
	listener.position = player.position if player else focus
	level.track_weather(focus,width)
	level.update_roofs(Vector2(focus.x,focus.z),true,dt)
	hud.queue_redraw()


func _overlook(bounds: Rect2) -> void:
	var center := bounds.get_center()
	focus = Vector3(center.x,0,center.y-bounds.size.y*0.023)
	# Leave room above and below for the score panel and control strip.
	width = maxf(bounds.size.x*1.42,bounds.size.y*1.15*get_viewport().get_visible_rect().size.aspect())


func _input(event: InputEvent) -> void:
	if not _started: return
	if event is InputEventKey:
		var key: Key = event.keycode if event.keycode else event.physical_keycode
		if not event.pressed:
			_keys.erase(key)
			return
		if event.echo: return
		_keys[key] = true
		match key:
			KEY_F8: _return()
			KEY_TAB: join(-1)
			KEY_Z: join(0)
			KEY_C: join(1)
			KEY_1,KEY_2:
				if not player: _overlook(sites[int(key==KEY_2)].bounds)
			KEY_E:
				if player and player.condition=="ready":
					guns.use(player)
					trigger = false
					_single = false
			KEY_X: _crawl = not _crawl
			KEY_R:
				if player:
					if guns.mounted(player):
						guns.reload_box(player)
					elif player.ammo<Data.GUNS[player.weapon].mag and player.reserve>0 and player.reload_left<=0:
						player.reload_left = Data.GUNS[player.weapon].reload
			KEY_G,KEY_Q,KEY_V:
				if player:
					toss(player,aim,{KEY_G:"grenade",KEY_Q:"smoke",KEY_V:"molotov"}[key])
	elif event is InputEventMouseMotion:
		cursor = event.position
	elif event is InputEventMouseButton:
		cursor = event.position
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and hud.click(cursor):
				get_viewport().set_input_as_handled()
				return
			trigger = event.pressed
			_single = _single or trigger
		elif not player and event.pressed:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: width = maxf(38,width/1.18)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: width = minf(maxf(OVERVIEW,width),width*1.18)


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_keys.clear()
		trigger = false
		_single = false


func _return() -> void:
	process_mode = PROCESS_MODE_DISABLED
	sounds.reset()
	return_requested.emit()
