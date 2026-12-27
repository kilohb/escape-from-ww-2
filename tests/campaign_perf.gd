extends SceneTree

## Run after campaign_nav_check.gd. No fixed timestep: elapsed monotonic time
## includes UI, presentation, physics and rendering. No readbacks while sampling.
const Preview := preload("res://campaign/preview.gd")
const DB := preload("res://campaign/map_db.gd")
const Terrain := preload("res://campaign/terrain.gd")
const OUT := "res://.godot/campaign-perf.txt"
const NAV := "res://.godot/campaign-nav.txt"
const SAMPLE_MS := 4000
const POINTS := ["z_bridge","z_port","z_factory"]

var report: FileAccess
var game: Preview
var failed := false


func _initialize() -> void:
	run.call_deferred()


func log_line(s: String) -> void:
	report.store_line(s)
	report.flush()
	print(s)


func run() -> void:
	if DisplayServer.get_name() == "headless" or "--fixed-fps" in OS.get_cmdline_args():
		push_error("Use real-time windowed D3D12, --disable-vsync, --audio-driver Dummy.")
		quit(1)
		return
	root.set_disable_input(true)
	report = FileAccess.open(OUT,FileAccess.WRITE)
	if not report:
		quit(1)
		return
	var gpu := RenderingServer.get_rendering_device()
	await RenderingServer.frame_post_draw
	var rendered_size := root.get_texture().get_image().get_size()
	log_line("%s | Godot %s | %s %s | %s | %s | vsync=%s" % [
			Time.get_datetime_string_from_system(),Engine.get_version_info().string,
			RenderingServer.get_current_rendering_driver_name(),gpu.get_device_name(),
			OS.get_processor_name(),rendered_size,DisplayServer.window_get_vsync_mode()])
	log_line("DB = file + strict validation. Build = creation, scene attachment, geometry, physics, state. Excludes first render.")
	log_line("First frame = scene entry (Poland) or switch through first table frame_post_draw. No engine launch time.")
	log_line("Nodes/instances = generated world incl inactive variants. Draws = frame median/peak incl UI and shadows.")
	log_line("Aerial = rotating at 85%% map width. Ground = 45m scout by named objective. Each %.1fs after warm-up." % (SAMPLE_MS/1000.0))
	for i in DB.IDS.size():
		await process_frame
		var start := Time.get_ticks_usec()
		if i == 0:
			game = preload("res://campaign_preview.tscn").instantiate()
			root.add_child(game)
		else:
			game.switch_map(DB.IDS[i])
		await RenderingServer.frame_post_draw
		var first_frame := (Time.get_ticks_usec()-start) / 1000.0
		if game.data.id != DB.IDS[i] or not game.table.visible:
			push_error("Wrong scene after map switch")
			quit(1)
			return
		var world := game.world
		var total := 0
		var batches := world.find_children("*","MultiMeshInstance3D",true,false)
		for node in batches:
			total += node.multimesh.instance_count
		log_line("%s %dx%d db_ms=%.2f build_ms=%.2f first_frame_ms=%.2f nodes=%d batches=%d instances=%d solids=%d" % [
				game.data.id,game.data.size_m[0],game.data.size_m[1],game.load_ms,game.build_ms,first_frame,
				world.find_children("*","",true,false).size()+1,batches.size(),total,world.blockers.size()])
		game.inspect(Vector2.ZERO)
		game.zoom = game.data.size_m[0]*0.85
		game.camera.size = game.zoom
		game.yaw = -0.49
		await sample("aerial",true)
		for zone in game.data.zones:
			if zone.id == POINTS[i]:
				var at := Terrain.point(zone.pos)
				game.inspect(at)
				game.land()
				await sample(zone.id,false)
		if world.ground.lake_surface:
			# Same snow, camera and swimmer for both passes. Only input changes.
			game.set_physics_process(false)
			game.yaw = 0.0
			game._cursor = Vector2.ZERO
			var center := world.ground.lake_bounds.get_center()
			for move: bool in [false, true]:
				var point := center + Vector2(0, 46 if move else 38)
				game.inspect(point)
				game.land()
				var stroke := _stroke.bind(Vector2.UP if move else Vector2.ZERO)
				physics_frame.connect(stroke)
				await sample("swimming" if move else "afloat", false)
				physics_frame.disconnect(stroke)
				var metres := point.distance_to(game.scout.feet())
				log_line("  lake %s -> %s (%.2f m including warm-up)" % [point, game.scout.feet(), metres])
				if (move and metres < 9.5) or (not move and metres > 0.1):
					push_error("Unexpected swimming distance")
					failed = true
			game.set_physics_process(true)
	game.queue_free()
	await process_frame
	await process_frame
	if FileAccess.file_exists(NAV):
		log_line("\n"+FileAccess.get_file_as_string(NAV))
	else:
		push_error("Run campaign_nav_check.gd to include navigation results.")
		failed = true
	report.close()
	quit(int(failed))


func _stroke(direction: Vector2) -> void:
	game.scout.step(game.world, 1.0 / Engine.physics_ticks_per_second, direction, Vector2.UP)
	game.focus = game.scout.feet()
	if not game.scout.swimming:
		failed = true


func sample(label: String, orbit: bool) -> void:
	var warmup := Time.get_ticks_msec()
	while Time.get_ticks_msec() - warmup < 1000:
		await process_frame
	var last := Time.get_ticks_usec()
	var start := last
	var periods := PackedFloat32Array()
	var draws := PackedInt32Array()
	while last-start < SAMPLE_MS * 1000:
		await process_frame
		var now := Time.get_ticks_usec()
		periods.append(float(now-last) / 1000)
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		if orbit:
			game.yaw += 0.00000023 * (now-last)
		last = now
	periods.sort()
	draws.sort()
	var n := draws.size()
	var median := draws[floori(n * 0.5)]
	log_line("  %s frames=%d fps=%.2f median_ms=%.2f p95_ms=%.2f p99_ms=%.2f worst_ms=%.2f draws=%d/%d VRAM_MiB=%.1f" % [
			label,n,n * 1000000.0 / (last-start),periods[floori(n*0.5)],periods[floori(n*0.95)],
			periods[floori(n*0.99)],periods[-1],median,draws[-1],
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0])
	if median < 1 or n < 2:
		push_error("No rendered samples")
		failed = true
