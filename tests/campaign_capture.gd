extends SceneTree

## Key views of live maps at 1366 × 768 with --fixed-fps 60.
const Preview := preload("res://campaign/preview.gd")
const DB := preload("res://campaign/map_db.gd")
const Terrain := preload("res://campaign/terrain.gd")

var game: Preview
var failed := false


func _initialize() -> void:
	run.call_deferred()


func capture(label: String, frames := 8) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "res://.godot/campaign-r-" + label + ".png"
	if image.is_empty() or image.save_png(path) != OK:
		push_error("Could not save " + path)
		failed = true
	print(label, " ",image.get_size())


func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a rendered viewport to capture the campaign.")
		quit(1)
		return
	root.set_disable_input(true)
	game = preload("res://campaign_preview.tscn").instantiate()
	root.add_child(game)
	for id in DB.IDS:
		var options := OS.get_cmdline_user_args()
		if "--detail" in options:
			game.switch_map("stalingrad_1942")
			await tram_detail()
			break
		if "--one" in options and id not in options:
			continue
		game.switch_map(id)
		if "--routes" in options:
			await approaches(id)
			continue
		if "--walk" in options:
			await patrol(id)
			continue
		var country: String = id.get_slice("_",0)
		await capture("table-" + country)
		if id == "stalingrad_1942":
			var target: Dictionary = game.data.zones[4]
			var chart := game.table.chart
			chart._hover(target,chart.project(target.pos))
			await capture("plan")
			chart._hover({})
		await view("camp-"+country,Terrain.point(game.data.hq_bases[0].pos),80,-0.54)
		await view("hq-"+country,Terrain.point(game.data.hq_bases[1].pos),80,0.39)
		match id:
			"poland_1939":
				await view("eastgate",Vector2(103,9),175,-0.45)
				await view("mill",Vector2(-135,105),154,0.2)
				await view("goods",Vector2(-135,-88),137,-0.4)
				await view("bridge",Vector2(18,24),112,-0.57)
				await view("valley",Vector2(37,22),351,-0.28)
				await view("ford",Vector2(18,123),104,-0.4)
				await view("artillery",Vector2(114,121),92,0.28)
				await view("mg",game.world.forts.posts.fac_artillery.mg,35,-1.12)
				for trench in game.world.forts.trenches:
					if trench.site == "poi_ambush":
						game.inspect(trench.pos)
						game.land()
						await capture("trench",18)
						break
			"norway_1940":
				await view("lake",Vector2(-20,0),224,-0.38)
				await view("westbay",Vector2(-112,10),68,-0.38)
				await view("inlet",Vector2(-26,50),92,-0.18)
				await view("island",Vector2(-26,0),66,-0.42)
				await view("bridgeguard",Vector2(63,-1),70,0.55)
				await view("landing",Vector2(-35,223),180,-0.22)
				await view("fish",Vector2(-188,211),145,-0.3)
				await view("port",Vector2(212,180),208,-0.4)
				await view("ore",Vector2(189,79),354,0.3)
				await view("lcvp",Vector2(-39,246),48,0.52)
				await view("fjord",Vector2(103,82),517,-0.44)
				await view("mine",Vector2(221,-133),176,-0.75)
				await view("ridge",Vector2(28,-154),307,-0.68)
			"stalingrad_1942":
				await view("city",Vector2(6,-49),510,-0.18)
				await view("tram",Vector2(92,-75),256,0.34)
				await view("square",Vector2(14,-35),90,-0.28)
				await view("works",Vector2(-210,-161),242,0.18)
				await view("yard",Vector2(321,-121),147,-0.38)
				await view("market",Vector2(77,-40),69,-0.41)
				await view("depot",Vector2(151,-110),113,-0.3)
				await view("volga",Vector2(431,35),104,0.15)
				await view("kurgan",Vector2(4,-271),142,-0.39)
				await view("viaduct",Vector2(260,-287),155,-0.46)
				await view("silo",Vector2(133,125),116,-0.44)
				await view("rooftop",Vector2(-94,-42),94,0.5)
				game.inspect(Vector2(108,-103))
				game.land()
				await capture("street",16)
				await enter("z_factory","cutaway")
	game.queue_free()
	await process_frame
	await process_frame
	quit(int(failed))


# Enter scout mode through the preview, then use the same physics and
# camera path as WASD. Keep the reticle centred for repeatable street shots.
func approaches(id: String) -> void:
	match id:
		"poland_1939":
			await walk("pl-croft",Vector2(-164,34),Vector2.DOWN)
			await walk("pl-return",Vector2(-187,166),Vector2.UP)
			await walk("pl-lane",Vector2(130,154),Vector2.LEFT)
		"norway_1940":
			await walk("no-log-cut",Vector2(-125,-129),Vector2(1,0.15))
			await walk("no-quay",Vector2(256,142),Vector2.LEFT)
			await walk("no-narrows",Vector2(67,26),Vector2.UP)
		"stalingrad_1942":
			await view("roof-store",Vector2(-213,145),59,-0.08)
			await view("roof-sidelight",Vector2(-213,151),47,0.48)
			await view("shopfront",Vector2(-207,123),62,-0.1)
			await view("tenements",Vector2(328,-146),72,-0.38)
			await enter("z_factory","gate-inside")
			await walk("st-courtyard",Vector2(-35,-57),Vector2.LEFT)
			await walk("st-northworks",Vector2(-76,-131),Vector2.RIGHT)
			await walk("st-southworks",Vector2(30,189),Vector2.LEFT)


func patrol(id: String) -> void:
	await approaches(id)
	match id:
		"poland_1939":
			await walk("pl-far-bank",Vector2(45,24),Vector2.RIGHT)
			await walk("pl-ford-east",Vector2(31,127),Vector2(1,0.34))
			await walk("pl-aid",Vector2(-112,-55),Vector2.RIGHT)
			await walk("pl-cut",Vector2(-24,79),Vector2.ZERO)
			await walk("pl-ford",Vector2(-19,123),Vector2.RIGHT)
			await walk("pl-road",Vector2(76,16),Vector2(1,-1))
			await walk("pl-hedge",Vector2(-190,70),Vector2.RIGHT)
			await walk("pl-post",Vector2(-195,-96),Vector2.UP)
			await walk("pl-town",Vector2(132,-8),Vector2.RIGHT)
			await walk("pl-pass",Vector2(-27,24),Vector2.RIGHT)
			await walk("pl-orchard",Vector2(-158,-165),Vector2.LEFT)
		"norway_1940":
			await walk("no-landing",Vector2(-28,68),Vector2.UP)
			await walk("no-swim",Vector2(-28,28),Vector2.UP)
			await walk("no-beachhead",Vector2(-28,20),Vector2.UP)
			await walk("no-watch",Vector2(-28,14),Vector2.UP)
			await walk("no-bridge",Vector2(43,0),Vector2.RIGHT)
			for tower in game.world.landmarks.platforms:
				if tower.type == "ladder" and tower.foot.distance_to(Vector2(-28,0))<8:
					game.inspect(tower.foot)
					game.land()
					game.set_physics_process(false)
					game.scout.climb(game.world)
					for i in 142:
						await physics_frame
						game.scout.step(game.world,1.0/60,Vector2.ZERO,Vector2.UP,false,1.0 if i < 128 else 0.0)
						game.focus = game.scout.feet()
					await capture("no-ladder",5)
					game.set_physics_process(true)
					break
			await walk("no-cut",Vector2(-66,206),Vector2.ZERO)
			await walk("no-sled",Vector2(-117,142),Vector2.UP)
			await walk("no-timber",Vector2(-193,231),Vector2.RIGHT)
			await walk("no-beach",Vector2(-35,231),Vector2.UP)
			await walk("no-fish",Vector2(-190,232),Vector2.RIGHT)
			await walk("no-port",Vector2(218,170),Vector2.RIGHT)
			await walk("no-front",Vector2(-73,210),Vector2.LEFT)
			await walk("no-pass",Vector2(-32,158),Vector2.RIGHT)
			await walk("no-cliff",Vector2(366,146),Vector2.UP)
		"stalingrad_1942":
			await walk("st-cut",Vector2(0,-211),Vector2.ZERO)
			await walk("st-hill",Vector2(36,-313),Vector2.RIGHT)
			await walk("st-evac",Vector2(87,-2),Vector2.UP)
			await walk("st-viaduct",Vector2(260,-278),Vector2.UP)
			await walk("st-shop",Vector2(57,-38),Vector2.RIGHT)
			await walk("st-factory",Vector2(-205,-153),Vector2.RIGHT)
			await walk("st-yard",Vector2(296,-79),Vector2.RIGHT)
			await walk("st-tram",Vector2(123,-103),Vector2.LEFT)
			await walk("st-pass",Vector2(-4,37),Vector2.RIGHT)
			await walk("st-west",Vector2(-94,-20),Vector2.UP)
	for deck in game.world.landmarks.platforms:
		if id == "poland_1939" and deck.foot.x > 0:
			continue
		if deck.type != ("tram" if id == "stalingrad_1942" else "wagon"):
			continue
		game.inspect(deck.foot)
		game.land()
		game.scout.climb(game.world)
		var name := id.get_slice("_",0)
		await capture("grip-"+name,55)
		await capture("pull-"+name,28)
		await capture("car-"+name,49)
		if game.scout.platform != deck:
			push_error("Failed railcar ascent "+id)
			failed = true
		break
	for ruin in game.world.city.ruins:
		if not ruin.deck:
			continue
		game.inspect(ruin.deck.foot)
		game.land()
		game.scout.climb(game.world)
		await capture("ruin-"+id.get_slice("_",0),68)
		if game.scout.platform != ruin.deck:
			push_error("Failed to mantle "+id)
			failed = true
		break


# Optional side camera for checking hands and boots at game speed.
# Keep normal player-scale screenshots separate from these close-ups.
func tram_detail() -> void:
	var deck: Dictionary = game.world.landmarks.platforms.filter(func(d): return d.type == "tram").back()
	game.inspect(deck.foot)
	game.land()
	game.set_process(false)
	game.overlay.visible = false
	game.camera.rotation_degrees = Vector3(-14,64,0)
	game.camera.size = 10.8
	var edge := Terrain.world(deck.foot+Vector2.UP*1.12,deck.base_y+2.45)
	game.camera.position = edge+game.camera.basis.z*8
	game.world.track_weather(edge,10.8)
	var path := "res://.godot/campaign-motion/"
	DirAccess.make_dir_recursive_absolute(path)
	for i in 300:
		if i in [20,176]:
			game.scout.climb(game.world)
		await process_frame
		if i%2:
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			if frame.save_jpg(path+"%03d.jpg"%(i/2),0.94)!=OK:
				failed = true
		if (i==162 and game.scout.platform!=deck) or (i==290 and (game.scout.platform or game.scout.climbing)):
			push_error("Tram movement incomplete")
			failed = true
	print("Tram ascent and descent 5 s at 30 fps")


func walk(label: String, origin: Vector2, dir: Vector2) -> void:
	game.inspect(origin)
	game.land()
	game.set_physics_process(false)
	var start := game.scout.feet()
	for frame in 106:
		await physics_frame
		game.scout.step(game.world,1.0/60,dir.normalized(),dir.normalized())
		game.focus = game.scout.feet()
	print(label," 45m ",start," to ",game.focus)
	await capture(label,3)
	game.set_physics_process(true)


func view(label: String, p: Vector2, width: float, heading: float) -> void:
	game.inspect(p)
	game.yaw = heading
	game.tilt = 27.0 if label in ["ridge","kurgan","valley","mg"] else 40.0
	if label in ["tram","city","ore"]:
		game.tilt = 55.0
	game.zoom = width
	game.camera.size = width
	await capture(label)


func enter(zone: String, label: String) -> void:
	var best := INF
	var target: Dictionary
	for entry in game.data.zones:
		if entry.id != zone:
			continue
		for roof in game.world.landmarks.roofs:
			var distance := Terrain.point(entry.pos).distance_to(roof.rect.get_center())
			if distance < best:
				target = roof
				best = distance
	var approach := 5.6 if label=="gate-inside" else 1.0
	game.inspect(target.door + Vector2.DOWN*approach)
	game.land()
	game.set_physics_process(false)
	if label=="gate-inside":
		await capture("gate-outside")
	var run_m: float = target.rect.size.y*0.46+approach+1.0
	for frame in roundi(run_m / 5.4 * 60):
		await physics_frame
		game.scout.step(game.world,1.0/60,Vector2.UP,Vector2.UP)
		game.focus = game.scout.feet()
	game.set_physics_process(true)
	await capture(label,25)
	if target.node.visible or not target.rect.has_point(game.focus):
		push_error("Failed to walk through door at " + str(target.door))
		failed = true
