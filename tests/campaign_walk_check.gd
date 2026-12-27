extends "res://tests/range_check.gd"

const DB := preload("res://campaign/map_db.gd")
const Terrain := preload("res://campaign/terrain.gd")
const Map := preload("res://campaign/map_builder.gd")
const Scout := preload("res://campaign/scout.gd")
const DT := 1.0/60
var map: Map
var scout: Scout
var street_drops := 0
var terrace_drops := 0


func run() -> void:
	for id in DB.IDS:
		map = Map.new()
		root.add_child(map)
		var data := DB.load_map(id)
		map.build(data)
		scout = Scout.new()
		root.add_child(scout)
		await frames(3)
		var landmark := map.landmarks
		for trench in map.forts.trenches:
			var p: Vector2 = trench.pos
			var drop: float = trench.floor - map.ground.height_at(p)
			expect(drop >= 0.69 and drop <= 0.91,"%s excavation at %s %.2f" % [id,p,drop])
			expect(map.walkable(p),"%s trench centre blocked at %s" % [id,p])
			for side in [-1,1]:
				var ramp: Vector2 = p+trench.axis*(trench.length*side)
				expect(map.walkable(ramp),"%s no way out %s" % [id,ramp])
			if trench.site.begins_with("line_"):
				var clear := true
				for metre in range(-floori(trench.length*2),floori(trench.length*2)+1):
					clear = clear and map.walkable(p+trench.axis*metre*0.5)
				expect(clear,id+" blocked communication trench "+str(p))
		# Enter the cut from the ramp and check the moving scout's feet,
		# including the difference between the surveyed floor and the ditch.
		var dugout: Dictionary
		for trench in map.forts.trenches:
			if not trench.site.begins_with("line_"):
				dugout = trench
				break
		var ramp_start: Vector2 = dugout.pos - dugout.axis * 7.47
		scout.land(map,ramp_start)
		await travel(dugout.axis,83)
		expect(scout.feet().distance_to(dugout.pos) < 0.02,id+" ramp entry")
		expect(absf(scout.position.y-dugout.floor+dugout.depth) < 0.06,id+" trench footing")
		await travel(dugout.axis,83)
		expect(scout.feet().distance_to(dugout.pos+dugout.axis*7.47) < 0.02,id+" ramp exit")
		# A full-speed walk must stop inside the lip. Crouching hides
		# the muzzle, standing clears the parapet. Only Space changes side.
		scout.land(map,dugout.pos)
		await travel(dugout.front,21)
		var brace := scout.feet()
		var edge := scout.entrance(map)
		expect((brace-dugout.pos).dot(dugout.front) < 0.95,id+" walked through a trench wall")
		expect(edge.get("type") == "trench",id+" missing parapet grip at "+str(brace))
		if edge.get("type") == "trench":
			var lip: float = edge.base_y+edge.height
			for i in 24:
				scout.step(map,DT,Vector2.ZERO,dugout.front,true)
			expect(scout.avatar.is_crouched() and scout.position.y+scout.avatar.bore_height(true)<lip,
					id+" cover when crouched")
			await travel(Vector2.ZERO,24)
			expect(not scout.avatar.is_crouched() and scout.position.y+scout.avatar.bore_height(false)>lip,
					id+" firing step clears parapet")
			scout.climb(map)
			await travel(Vector2.ZERO,35)
			expect(scout.climbing.get("type")=="trench" and scout.climbing.outward and
				scout.position.y>=scout.climbing.base_y+scout.climbing.height-0.05,
				"%s mantle at %s expected %s" % [id,scout.position,scout.climbing])
			await travel(Vector2.ZERO,35)
			expect(not scout.climbing and scout.feet().distance_to(edge.top)<0.01,id+" crossed parapet")
			await travel(-dugout.front,10)
			scout.climb(map)
			await travel(Vector2.ZERO,48)
			expect(not scout.climbing and not scout.platform and scout.feet().distance_to(dugout.pos)<1.0,
					id+" drop back to trench bed")
		# Diagonal and straight shores must allow entry into the water
		# before the character meets the deep channel, on every theatre.
		var segment := map.ground.streams[{"autumn":6,"snow":1,"ash":0}[data.weather]]
		var mid: Vector2 = segment.a.lerp(segment.b,0.86 if data.weather=="ash" else 0.5)
		var across: Vector2 = segment.a.direction_to(segment.b).orthogonal()
		var bank: Vector2 = mid-across*segment.half
		scout.land(map,bank-across)
		await travel(across,66)
		var in_water := (scout.feet()-bank).dot(across)
		expect(scout.wet and in_water>1.4 and in_water<Terrain.WADE and scout.position.y<0.03,
				"%s enter shallow bank, stop before deep water at %s" % [id,scout.position])
		await travel(-across,60)
		expect(not scout.wet and (scout.feet()-bank).dot(across)<0,id+" exit shallows")
		for bridge in map.ground.decks:
			for side: float in [-1,1]:
				var end := bridge.get_center()+Vector2.RIGHT*side*bridge.size.x*0.5
				var rise := map.ground.height_at(end+Vector2.RIGHT*side*0.02)-map.ground.height_at(bridge.get_center())
				expect(absf(rise)<0.06,"%s bridge approach %s step %.2f" % [id,end,rise])
		if data.weather == "snow":
			var centre := map.ground.island.get_center()
			var bridge: Array = data.lakes[0].bridge
			var peak := -INF
			for x in range(bridge[0][0],bridge[1][0]+1):
				for z in [-1.96,0.0,1.96]:
					peak = maxf(peak,map.ground.grade_at(Vector2(x,centre.y+z)))
			expect(peak<Terrain.DECK_LEVEL+0.01,"Snow through lake deck %.3f m" % peak)
			for shore: Vector2 in [Vector2(0,68),Vector2(-91,0)]:
				scout.land(map,centre+shore)
				var direction := -shore.normalized()
				var palm_low := Vector2(INF, INF)
				var palm_high := Vector2(-INF, -INF)
				var strokes := 0
				var waded := false
				for step in 2100:
					scout.step(map,DT,direction,direction)
					if scout.swimming:
						strokes += 1
						if strokes > 60 and strokes < 240:
							for hand in 2:
								var height := scout.avatar.swim_hand(hand).y - Terrain.LAKE_LEVEL
								palm_low[hand] = minf(palm_low[hand], height)
								palm_high[hand] = maxf(palm_high[hand], height)
					elif scout.wet:
						waded = true
					if scout.feet().distance_to(centre) <= 12:
						break
				for hand in 2:
					expect(palm_low[hand] < -0.08 and palm_high[hand] > 0.08,
							"Swim hand %d should pull and recover across the surface: %.2f / %.2f m" % [hand,palm_low[hand],palm_high[hand]])
				expect(strokes>600 and waded and not scout.swimming and not scout.wet and scout.feet().distance_to(centre)<=12,
						"Swim to tower from %s, stopped at %s" % [shore,scout.feet()])
			scout.land(map,centre+Vector2(83,0))
			var dry := true
			for i in 810:
				scout.step(map,DT,Vector2.LEFT,Vector2.LEFT)
				dry = dry and not scout.swimming and not scout.wet
			expect(dry and scout.feet().distance_to(centre)<11,"Dry bridge to island "+str(scout.feet()))
		for crater in map.forts.craters:
			var depth: float = crater.floor-map.ground.height_at(crater.pos)
			expect(depth >= 0.69 and depth < 0.91,"%s crater at %s %.2f" % [id,crater.pos,depth])
		for target in data.facilities:
			var post: Dictionary = map.forts.posts.get(target.id,{})
			expect(post.has_all(["mg","mortar","trench","blockhouse","supply"]),id+" missing defenses "+target.id)
		expect(landmark.roofs.size() > 0 and landmark.platforms.size() > 0, id + " includes rooms and decks")
		expect(get_nodes_in_group("cutaway_roof").size() == landmark.roofs.size(), "One dedicated roof per room")
		for room in landmark.roofs:
			await room_check(room)
		expect(map.city.ruins.filter(func(r): return not r.deck.is_empty()).size() >= 2,id+" climbable broken floors")
		await fence_check(id)
		await corner_check(id)
		await breach_check(id)
		var tallest: Dictionary
		var sides := {}
		var towers := 0
		for deck in landmark.platforms:
			await deck_check(deck)
			if deck.has("upper"):
				terrace_check(deck)
				towers += 1
			if deck.type == "ladder":
				if not tallest or deck.height > tallest.height:
					tallest = deck
			elif not sides.get(deck.type,false):
				sides[deck.type] = await side_check(deck)
				if sides[deck.type]:
					await ledge_check(deck)
		expect(towers==preload("res://campaign/terraces.gd").SITES[data.weather].size(),id+" missing stepped rooftop")
		print(id," two-ladder buildings=",towers," cumulative drops to street=",street_drops," to roof=",terrace_drops)
		expect(street_drops>0 and terrace_drops>0,id+" both landing heights available")
		for kind in sides:
			expect(sides[kind],id+" can approach "+kind+" from alternate side")
		await jump_check(tallest)
		if data.weather == "snow":
			await coupling_check()
		if data.weather == "ash":
			expect(landmark.rail_decks.size()==2,"Both rail approaches")
			for span in landmark.rail_decks:
				var direction: Vector2 = Vector2.RIGHT*span.inward
				var toe: Vector2 = span.approach-direction
				scout.land(map,toe)
				var max_step := 0.0
				for frame in 510:
					var foot_y := scout.position.y
					scout.step(map,DT,direction,direction)
					max_step = maxf(max_step,absf(foot_y-scout.position.y))
				expect(scout.platform==span and span.rect.has_point(scout.feet()) and max_step<0.09,
					"Rail approach at %s, reached %s with %.2f m step" % [toe,scout.feet(),max_step])
				for frame in 510:
					scout.step(map,DT,-direction,-direction)
				expect(not scout.platform and scout.feet().distance_to(toe)<0.04,"Return down rail approach "+str(toe))
		for area in map.ground.fords + map.ground.decks:
			var wet: bool = area in map.ground.fords
			scout.land(map,area.get_center()-Vector2.RIGHT*2.7)
			var start := scout.feet()
			await travel(Vector2.RIGHT,60)
			var distance := start.distance_to(scout.feet())
			expect(scout.wet == wet, "Ford and bridge movement must differ")
			expect(absf(distance - (4.05 if wet else 5.4)) < 0.005, "Crossing %s, speed %.3f" % [area,distance])
		for pier in landmark.piers:
			var dir := Vector2.RIGHT if pier.size.x > pier.size.y else Vector2.DOWN
			var end: Vector2 = pier.get_center() + dir * (pier.size * 0.5).dot(dir)
			scout.land(map,end-dir*6)
			await travel(dir,95)
			# The end rail is 25 cm thick and its centre sits 12 cm inboard.
			expect(scout.feet().distance_to(end-dir*(Map.RADIUS+0.245)) < 0.04,"Pier end rail " + str(pier))
		print("%s doors=%d platforms=%d piers=%d" % [id,landmark.roofs.size(),landmark.platforms.size(),landmark.piers.size()])
		scout.queue_free()
		map.queue_free()
		await frames(2)
	print("CAMPAIGN WALK  %d/%d" % [count-problems.size(),count])
	quit(int(not problems.is_empty()))


func travel(dir: Vector2, steps: int) -> void:
	for i in steps:
		await physics_frame
		scout.step(map,DT,dir,dir)
		map.update_roofs(scout.feet(),true,DT)


func fence_check(id: String) -> void:
	for wall in map.city.vaults:
		var axis := Vector2.RIGHT if wall.size.x < wall.size.y else Vector2.DOWN
		var edge := wall.get_center()-axis*(wall.size.dot(axis)*0.5+Map.RADIUS+0.26)
		if not map.walkable(edge):
			continue
		scout.land(map,edge)
		var target := scout.entrance(map)
		if target.get("type") != "vault" or not wall.has_point(target.grip):
			continue
		for dir in [axis,-axis]:
			var from := scout.feet()
			var expected: Vector2 = target.top if dir == axis else edge
			await travel(dir,7)
			expect(from.distance_to(scout.feet()) < 0.30,id+" fence collision")
			scout.climb(map)
			await travel(Vector2.ZERO,20)
			expect(scout.position.y > map.ground.height_at(from)+0.89,id+" vault clears fence")
			# Moving the same pose and grip to sea level must not switch
			# from a side vault to a high mantle, or change the planted hand.
			var body := scout.avatar._body.transform
			var palm: Node3D = scout.avatar._vault_arms[0].get_child(2)
			var hand := palm.position
			var shift := Vector3.UP*((1.0 if scout.avatar.vault_grip.y > 1.4 else 18.0)-scout.avatar.vault_grip.y)
			scout.position += shift
			scout.avatar.vault_grip += shift
			scout.avatar.update_pose(0.0,Vector3.ZERO,false,false,0)
			expect(body.is_equal_approx(scout.avatar._body.transform) and palm.position.distance_to(hand)<0.001,
					id+" altitude-independent vault")
			scout.position -= shift
			scout.avatar.vault_grip -= shift
			await travel(Vector2.ZERO,28)
			expect(scout.climbing.is_empty() and scout.platform.is_empty() and
					scout.feet().distance_to(expected) < 0.01 and map.walkable(scout.feet()),id+" vault landing")
		return
	expect(false,id+" no two-way vault")


func corner_check(id: String) -> void:
	# Locate a real L-shaped ruin, then push diagonally against both legs
	# and try each way out. The second wall must not cancel the first grip.
	for shell in map.city.ruins:
		var sw := Vector2(shell.rect.position.x,shell.rect.end.y)
		var start := sw+Vector2(1.32,-1.32)
		if not map.walkable(start) or not map.walkable(sw+Vector2(-0.6,-0.8)) or not map.walkable(sw+Vector2(0.8,0.6)):
			continue
		var near := 0
		for wall: Rect2 in shell.walls:
			if map.city.vaults.has(wall) and (wall.has_point(sw+Vector2(0.8,-0.2)) or wall.has_point(sw+Vector2(0.2,-0.8))):
				near += 1
		if near != 2:
			continue
		for dir: Vector2 in [Vector2.LEFT,Vector2.DOWN]:
			scout.land(map,start)
			await travel(Vector2(-1,1).normalized(),12)
			var corner := scout.feet()
			expect(corner.distance_to(sw+Vector2(0.8,-0.8))<0.07,id+" inside L at "+str(sw))
			await travel(dir,1)
			scout.climb(map)
			expect(scout.climbing.get("type")=="vault",id+" grip at "+str(corner))
			await travel(Vector2.ZERO,45)
			expect((scout.feet()-corner).dot(dir)>1.2 and map.walkable(scout.feet()),id+" clear L "+str(dir))
		return
	expect(false,id+" no L-shaped cover")


func breach_check(id: String) -> void:
	for shell in map.city.ruins:
		for wall: Rect2 in shell.walls:
			if wall.size.x < 2.8 or wall.size.y > 0.55 or map.city.vaults.has(wall):
				continue
			var from := wall.get_center()+Vector2.UP*1.1
			if not map.walkable(from,0.3):
				continue
			scout.land(map,from)
			await travel(Vector2.DOWN,18)
			scout.climb(map)
			await travel(Vector2.ZERO,48)
			expect(not scout.climbing and scout.feet().y < wall.position.y-Map.RADIUS+0.02,
					id+" tall wall cannot be vaulted at "+str(from))
			return
	expect(false,id+" no standing wall")


func room_check(room: Dictionary) -> void:
	var roof: Node3D = room.node
	var label := "room %s " % room.door
	expect(roof.is_in_group("cutaway_roof") and roof.visible and roof.get_child_count()>0, label + "separate roof")
	for deck in map.landmarks.platforms:
		expect(not deck.rect.intersects(room.rect),label + "no platform above")
	scout.land(map,room.door)
	expect(scout.feet().is_equal_approx(room.door),label + "outside")
	await travel(Vector2.UP,17)
	var piece := roof.get_child(0) as GeometryInstance3D
	expect(piece.transparency > 0 and piece.transparency < 1 and roof.visible,label + "smooth transition")
	await travel(Vector2.UP,19)
	expect(room.rect.has_point(scout.feet()) and not roof.visible and piece.transparency == 1.0,label + "open")
	map.track_weather(scout.position,45)
	expect(map.indoors and (not map.weather or not map.weather.visible),label + "sheltered")
	for other in map.landmarks.roofs:
		if other != room:
			expect(other.node.visible,label + "only the occupied room")
	await travel(Vector2.DOWN,48)
	expect(roof.visible and piece.transparency == 0 and not room.rect.has_point(scout.feet()),label + "restored")
	map.track_weather(scout.position,45)
	expect(not map.indoors and (not map.weather or map.weather.visible),label + "outdoors")
	var center: Vector2 = room.rect.get_center()
	expect(room.door.y>room.rect.end.y and is_equal_approx(room.door.x,center.x),label+"visible front door")
	if room.has("wing"):
		var wing: Rect2 = room.wing
		var side := signf(wing.get_center().x - center.x)
		var crossing := center.lerp(wing.get_center(), 0.35).y
		var metres: float = room.rect.size.x * 0.5 + wing.size.x * 0.37
		scout.land(map, room.door)
		await travel(Vector2.UP, roundi((room.door.y - crossing) / (5.4 * DT)))
		await travel(Vector2.RIGHT * side, roundi(metres / (5.4 * DT)))
		expect(wing.has_point(scout.feet()) and map.indoors and not roof.visible, label + "side bay reachable")
		var outer_wall := wing.get_center() + Vector2.RIGHT * side * (wing.size.x * 0.5 - 0.19)
		expect(not map.walkable(outer_wall), label + "wing exterior closed")
		await travel(Vector2.LEFT * side, roundi(metres / (5.4 * DT)))
		await travel(Vector2.DOWN, roundi((room.door.y + 1.2 - crossing) / (5.4 * DT)))
		expect(scout.feet().y > room.door.y and roof.visible, label + "wing to front exit")
		# The empty corner inside the bounding box must remain outdoors.
		var near_end: float = room.rect.end.y if wing.get_center().y < center.y else room.rect.position.y
		map.update_roofs(Vector2(wing.get_center().x, near_end), true, 1.0)
		expect(not map.indoors and roof.visible, label + "open court not indoors")
	for offset: float in [-0.18,0,0.18]:
		var rear := Vector2(center.x+offset*room.rect.size.x,room.rect.position.y)
		expect(not map.walkable(rear+Vector2.DOWN*0.2),label+"closed rear wall")
		scout.land(map,rear+Vector2.UP)
		await travel(Vector2.DOWN,22)
		expect(not room.rect.has_point(scout.feet()) and roof.visible,label+"no rear entry")


func deck_check(deck: Dictionary) -> void:
	var label := "%s at %s " % [deck.type,deck.foot]
	expect(deck.height > 0 and deck.rect.has_point(deck.top),label + "single level")
	scout.land(map,deck.foot)
	expect(scout.feet().is_equal_approx(deck.foot),label + "clear approach")
	var face: Vector2 = deck.get("face",Vector2.DOWN)
	await travel(-face,13)
	expect(is_equal_approx(scout.position.y,map.ground.height_at(scout.feet())) and not deck.rect.has_point(scout.feet()),label + "no walking through front")
	for up in [true,false]:
		scout.climb(map)
		expect(scout.climbing.get("deck",scout.climbing) == deck,label + "entry")
		var railcar: bool = deck.type in ["tram","wagon"]
		var halfway := false
		var stable := true
		var contact_frames := 0
		var support := [0,0]
		var supported := true
		var used_rungs := false
		for i in 1200:
			if scout.climbing.is_empty():
				break
			scout.step(map,DT,Vector2.RIGHT,Vector2.RIGHT,false,1.0 if up else -1.0)
			used_rungs = used_rungs or scout.avatar.climbing
			halfway = halfway or (scout.position.y > deck.base_y+0.1 and scout.position.y < deck.base_y+deck.height - 0.1)
			var bracing: bool = not scout.avatar.climbing and scout.avatar.vault_phase > 0
			for arm in scout.avatar._vault_arms:
				# Each sleeve spans 39 cm plus 9 cm of overlap at the joints.
				for link in 2:
					stable = stable and is_equal_approx(arm.get_child(link).basis.y.length(),0.48)
				var hand: Vector3 = arm.get_child(2).global_position
				bracing = bracing and absf(hand.y-(deck.base_y+deck.height)) < 0.1 and absf(hand.z-(deck.foot.y-1.12)) < 0.1
			var on_roof := false
			for j in 2:
				var thigh: Node3D = scout.avatar._legs[j]
				var ankle: Node3D = thigh.get_child(0).get_child(0)
				stable = stable and ankle.global_position.distance_to(thigh.global_position) < scout.avatar.LEG_LENGTH+0.01
				if railcar and up:
					var target := Vector3(deck.foot.x,deck.base_y+0.705+0.51*j,deck.foot.y-0.91-0.10*j)
					support[j] += int(ankle.global_position.distance_to(target)<0.20)
					on_roof = on_roof or (absf(ankle.global_position.y-deck.base_y-deck.height-0.055)<0.03 and
							ankle.global_position.z < deck.foot.y-1.12)
			if railcar and up and scout.avatar.vault_phase >= 0.74:
				supported = supported and on_roof
			contact_frames += int(bracing)
		expect(stable,label+" fixed-length arms and legs")
		if railcar:
			expect(is_equal_approx(deck.height,3.2 if deck.type == "tram" else 3.4),label+" full roof height")
			expect(contact_frames >= (35 if up else 15) and not used_rungs,label+" sustained roof grip %d" % contact_frames)
			if up:
				expect(support[0]>=6 and support[1]>=5,label+" board then strip "+str(support))
				expect(supported,label+" weight on at least one planted boot after pull")
			else:
				expect(scout.recovery==0 and scout.avatar.condition=="ready",label+" feet-first descent")
		elif up and deck.type != "ladder":
			expect(contact_frames >= 3 and not used_rungs,label+" two hands on lip, no ladder")
		expect(halfway and scout.climbing.is_empty(),label + "physical ascent or descent")
		expect(is_equal_approx(scout.position.y,deck.base_y+deck.height if up else map.ground.height_at(deck.foot)),label + "height")
		if up:
			if deck.has("plinth"):
				await apron_check(deck)
			for i in (16 if deck.type == "ladder" else 5):
				scout.step(map,DT,face,face)
			expect(deck.rect.has_point(scout.feet()),label + "standing area")
			expect(scout.platform == deck,label + "keeps original platform")
	expect(scout.feet().distance_to(deck.foot) < 0.01,label + "return to approach")


func apron_check(deck: Dictionary) -> void:
	var gun: Rect2 = deck.plinth
	await travel(Vector2.UP,50)
	expect(scout.feet().y >= gun.end.y + Map.RADIUS,"AA mount blocks direct passage")
	await travel(Vector2.RIGHT,64)
	await travel(Vector2.UP,90)
	expect(scout.feet().x > gun.end.x and scout.feet().y < gun.position.y,"Pass right of AA mount")
	await travel(Vector2.LEFT,128)
	expect(scout.feet().x < gun.position.x and scout.feet().y < gun.position.y,"Walk behind AA mount")
	await travel(Vector2.DOWN,126)
	await travel(Vector2.RIGHT,64)
	expect(scout.platform == deck and scout.feet().distance_to(deck.top)<0.3,"Circle AA mount to reach ladder")


func side_check(deck: Dictionary) -> bool:
	var rim: Rect2 = deck.get("rim",deck.rect.grow(0.29))
	for dir: Vector2 in [Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
		if deck.type in ["tram","wagon"] and dir != Vector2.UP:
			continue
		var edge := rim.get_center()+dir*rim.size*0.5
		var start := edge+dir*1.12
		if not map.walkable(start,0.04) or not map.clear_span(start,edge,rim):
			continue
		scout.land(map,start)
		await travel(-dir,10)
		scout.climb(map)
		for i in 300:
			if not scout.climbing:
				break
			scout.step(map,DT,Vector2.ZERO,Vector2.ZERO)
		if scout.platform != deck:
			continue
		await travel(dir,5)
		scout.climb(map)
		expect(scout.climbing.get("type") == "drop","Drop back over side at %s" % edge)
		for i in 120:
			if not scout.climbing:
				break
			scout.step(map,DT,Vector2.ZERO,Vector2.ZERO)
		return not scout.platform and scout.feet().distance_to(start) < 0.02
	return false


func coupling_check() -> void:
	var wagons := map.landmarks.platforms.filter(func(d):return d.type=="wagon")
	for a in wagons:
		for b in wagons:
			var gap: float = b.rim.position.x-a.rim.end.x
			if gap < 0 or gap > 1.25 or absf(a.foot.y-b.foot.y)>0.05:
				continue
			scout.land(map,a.foot)
			scout.climb(map)
			for i in 135:
				scout.step(map,DT,Vector2.ZERO,Vector2.ZERO)
			await travel(Vector2.RIGHT,81)
			expect(scout.climbing.get("type")=="transfer" and scout.position.y>a.height+a.base_y+0.1,
					"Step over coupling at "+str(a.foot))
			await travel(Vector2.RIGHT,24)
			expect(scout.platform==b and map.deck_clear(b,scout.feet()),"Second wagon reached")
			await travel(Vector2.LEFT,58)
			expect(scout.platform==a and not scout.climbing,"Return over coupling")
			return
	expect(false,"No adjacent wagons in Narvik")


func ledge_check(deck: Dictionary) -> void:
	scout.land(map,deck.foot)
	scout.climb(map)
	for i in 150:
		if not scout.climbing:
			break
		scout.step(map,DT,Vector2.ZERO,Vector2.ZERO)
	var forward := Vector2(0.19,1.0).normalized()
	var lip: float = deck.foot.y-1.12
	await travel(forward,16)
	expect(scout.falling and absf(scout.feet().y-lip) < 0.54,
			"Walk off the open edge of "+deck.type+" at "+str(scout.position))
	var start := scout.position
	await travel(Vector2.ZERO,10)
	expect(scout.position.y < start.y and scout.feet().y > lip,"Fall carries forward")
	await travel(Vector2.ZERO,60)
	expect(not scout.falling and not scout.platform and not scout.climbing and
			map.walkable(scout.feet()) and scout.recovery == 0,"Clear unguarded landing "+str(deck.foot))


# Walk the actual lower floor in both directions. No teleport to the
# second ladder: a bad landing, roof plinth or sandbag must fail the test.
func _cross_roof(goal: Vector2) -> void:
	for i in 320:
		if scout.feet().distance_to(goal)<0.075:
			return
		var dir := scout.feet().direction_to(goal)
		scout.step(map,DT,dir,dir)
	expect(false,"Roof aisle blocked at %s before %s" % [scout.feet(),goal])


func _ride(direction: float) -> void:
	for frame in 360:
		if not scout.climbing:
			return
		scout.step(map,DT,Vector2.ZERO,Vector2.ZERO,false,direction)
	expect(false,"Ladder did not finish at "+str(scout.position))


func _reach_cover(deck: Dictionary, label: String) -> void:
	var wall: Rect2 = deck.cover[0]
	_cross_roof(wall.get_center()-deck.outward*0.66)
	expect(scout.platform==deck,label+"stand at main parapet")
	_cross_roof(deck.top)


func terrace_check(lower: Dictionary) -> void:
	var upper: Dictionary = lower.upper
	var label := "Two ladders at %s " % lower.foot
	expect(lower.outward != upper.outward,label+"distinct guarded flanks")
	expect(not lower.wing.has_area() or not lower.wing.grow(Map.LANDING_MARGIN).has_point(lower.foot),label+"annex clear")
	expect(lower.rim.encloses(upper.rim) and not upper.has("upper"),label+"setback")
	expect(upper not in map.landmarks.platforms and not map.walkable(upper.foot),label+"no ground shortcut")
	expect(map.deck_clear(lower,upper.foot) and not map.deck_clear(lower,upper.top),label+"solid top storey")
	for deck: Dictionary in [lower,upper]:
		expect(deck.face.dot(deck.foot-deck.grip)>1.1 and deck.face.dot(deck.grip-deck.top)>1.1,label+"ladder spans wall")
		expect(map.deck_clear(deck,deck.top) and not deck.cover.is_empty(),label+"clear landing and cover")
		for wall: Rect2 in deck.cover:
			expect(not map.deck_clear(deck,wall.get_center()),label+"solid breastwork")
		# Sample the near side of the actual firing position. A crouched
		# muzzle stays behind it. Standing can clear it at a 20 m ground target.
		var breastwork: Rect2 = deck.cover[0]
		var at: Vector2 = breastwork.get_center()-deck.outward*0.66
		var bore: float = scout.avatar.bore_height(false)
		var point: Vector2 = at+deck.outward*20.0
		var fall: float = deck.base_y+deck.height-map.ground.height_at(point)
		var ray := bore-fall*(0.66+0.27)/20
		expect(map.deck_clear(deck,at),label+"space behind parapet")
		expect(scout.avatar.bore_height(true)<deck.cover_height and ray>deck.cover_height,label+"standing clearance")
	scout.land(map,lower.foot)
	scout.climb(map)
	_ride(1)
	_reach_cover(lower,label)
	_cross_roof(upper.foot)
	expect(scout.entrance(map)==upper,label+"upper ladder offered")
	scout.climb(map)
	for i in 70:
		scout.step(map,DT,Vector2.ZERO,Vector2.ZERO,false,1.0)
	var halfway := scout.position
	for i in 10:
		scout.step(map,DT,Vector2.ZERO,Vector2.ZERO)
	expect(scout.position==halfway and halfway.y>upper.base_y+0.3,label+"hold second ladder")
	_ride(-1)
	expect(scout.platform==lower and scout.feet().distance_to(upper.foot)<0.08,label+"reverse onto landing")
	scout.climb(map)
	_ride(1)
	expect(scout.platform==upper and is_equal_approx(scout.position.y,upper.base_y+upper.height),label+"second roof")
	# Walk out along each flank from the top rung and test unobstructed drops.
	# Restore this exact state for the ladder descent and the opposite flank.
	_reach_cover(upper,label)
	var start := scout.position
	for dir: Vector2 in [upper.face.orthogonal(),-upper.face.orthogonal(),-upper.face]:
		for frame in 90:
			scout.step(map,DT,dir,dir)
		var choice := scout.entrance(map)
		if choice.get("type")=="drop":
			expect(not upper.has("no_drop") or not upper.no_drop.has_point(choice.grip),label+"clear jump edge")
			scout.climb(map)
			_ride(0.0)
			if choice.street:
				street_drops+=1
				expect(not scout.platform and map.walkable(scout.feet()) and scout.recovery>0,label+"lands in street")
			else:
				terrace_drops+=1
				expect(scout.platform==lower and map.deck_clear(lower,scout.feet())
						and is_equal_approx(scout.position.y,upper.base_y),label+"lands on first roof")
		scout.position = start
		scout.platform = upper
		scout.lower = lower
		scout.recovery = 0
		scout.avatar.condition = "ready"
	scout.climb(map)
	_ride(-1)
	expect(scout.platform==lower and scout.feet().is_equal_approx(upper.foot) and scout.recovery==0,label+"return to terrace")
	_cross_roof(lower.top)
	scout.climb(map)
	_ride(-1)
	expect(not scout.platform and scout.feet().is_equal_approx(lower.foot) and scout.recovery==0,label+"return to street")


func jump_check(deck: Dictionary) -> void:
	scout.land(map,deck.foot)
	scout.climb(map)
	await travel(Vector2.ZERO,34)
	var latch := scout.position
	await travel(Vector2.RIGHT,18)
	expect(scout.position == latch and scout.avatar.climbing,"Latch without forced ascent")
	for i in 54:
		scout.step(map,DT,Vector2.ZERO,Vector2.ZERO,false,1.0)
	var above := scout.position
	var hand: Vector3 = scout.avatar._vault_arms[0].get_child(2).global_position
	await travel(Vector2.ZERO,12)
	expect(scout.position == above and above.y > latch.y + 1.6 and
			scout.avatar._vault_arms[0].get_child(2).global_position.is_equal_approx(hand),"Release W holds rung")
	for i in 20:
		scout.step(map,DT,Vector2.ZERO,Vector2.ZERO,false,-1.0)
	expect(scout.position.y < above.y-0.6 and scout.position.y > latch.y,"S reverses a partial ascent")
	for i in 1200:
		if not scout.climbing:
			break
		scout.step(map,DT,Vector2.ZERO,Vector2.ZERO,false,1.0)
	expect(scout.platform == deck,"Resume to the top")
	# Leave the ladder behind and jump over the forward parapet.
	await travel(Vector2.RIGHT,20)
	await travel(Vector2.DOWN,12)
	var drop := scout.entrance(map)
	expect(drop.get("type") == "drop","Ladder roof allows jump from parapet at %s" % deck.foot)
	if not drop:
		return
	scout.climb(map)
	for i in 240:
		if not scout.climbing:
			break
		scout.step(map,DT,Vector2.ZERO,Vector2.ZERO)
	var landing := scout.feet()
	expect(not scout.platform and scout.recovery > 1 and scout.recovery <= 3.5 and map.walkable(landing),"Safe high fall")
	await travel(Vector2.DOWN,30)
	expect(scout.feet() == landing and scout.avatar.condition == "stun" and not scout.entrance(map),"Prone recovery")
	await travel(Vector2.ZERO,200)
	expect(scout.recovery == 0 and scout.avatar.condition == "ready","Recover after fall")
