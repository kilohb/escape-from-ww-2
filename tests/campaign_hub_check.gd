extends "res://tests/campaign_preview_check.gd"

# Exercise the same map tabs, viewport input and pause handling as a player.
func run() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		await super.run()
		return
	root.size = Vector2i(1366,768)
	game = Scene.instantiate()
	root.add_child(game)
	current_scene = game
	await frames(4)
	var table = game.table
	var hub: String = table.QUAY_ID
	var tabs: Array = table._tabs.keys()
	expect(tabs == [DB.IDS[0],DB.IDS[1],DB.IDS[2],hub],"Three campaign tabs and one 5v5 entry")
	var right := 0.0
	for id in tabs + ["close","walk"]:
		var rect: Rect2 = table.buttons[id]
		expect(rect.position.x >= right and rect.end.x <= table.size.x,"Clear tab "+id)
		if id in tabs:
			var width: float = table.heavy.get_string_size(table._tabs[id],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
			expect(width <= rect.size.x-6,"Full tab caption "+id)
		right = rect.end.x
	await _capture_hub("hub")
	for id in DB.IDS:
		if id != game.data.id:
			await button(id)
		expect(game.data.id == id and table.visible,"Select "+id)
	await button("facilities")
	await button("demolish")
	var saved = game.state
	var record: Dictionary = saved.facilities[table.selected]
	var terrain = game.world
	var focus: Vector2 = game.focus
	expect(record.status == "destroyed" and saved.rp>0,"Simulation before entering Tidegate")
	for mode in ["spectate","fight","paused"]:
		await button(hub)
		var battle = game.quay
		if not is_instance_valid(battle):
			expect(false,"Missing Tidegate scene")
			break
		battle.pause_on_focus_loss = false
		expect(battle.spectating and battle.field.strength == [5,5],"Fresh 5v5 spectator")
		expect(not game.can_process() and not table.visible and not terrain.is_inside_tree(),"Suspend campaign world")
		expect(battle.can_process() and root.get_camera_3d() == battle.camera,"Only harbour camera active")
		var remaining: float = record.remaining
		var clock: float = battle.field.remaining
		await frames(5)
		expect(record.remaining == remaining and battle.field.remaining < clock,"Only 5v5 clock advances")
		if mode=="spectate":
			await _capture_hub("quay")
			await tap(KEY_F8)
		elif mode=="fight":
			await tap(KEY_Z)
			expect(not battle.spectating and not table.visible,"Join team without opening campaign")
			var point: Vector2 = battle.hud.hub_button().get_center()
			var event := InputEventMouseButton.new()
			event.position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			root.push_input(event,true)
			expect(not battle.trigger and not battle.tapped,"Return click does not fire")
			event.pressed = false
			root.push_input(event,true)
			await frames(3)
		else:
			await tap(KEY_P)
			await tap(KEY_ESCAPE)
			expect(battle.touring and battle.paused and paused,"Pause the tour without toggling the desk")
			await press(battle.hud.hub_button().get_center())
		expect(not paused and not is_instance_valid(battle) and not game.quay,"Release match on "+mode)
		expect(root.get_camera_3d()==game.camera and game.can_process() and terrain.is_inside_tree(),"Restore preview")
		expect(table.visible and not table.briefing and game.state==saved and game.focus==focus,"Return to previous map and selection")
		expect(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and record.remaining<remaining,"Restore cursor and clock")
	await button(DB.IDS[0])
	expect(game.data.id==DB.IDS[0] and game._sessions.size()==3,"Tidegate does not create a fourth campaign simulation")
	print("CAMPAIGN HUB  %d/%d" % [count-problems.size(),count])
	game.queue_free()
	await process_frame
	quit(int(not problems.is_empty()))


func _capture_hub(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	expect(frame.get_size() == Vector2i(1366,768),"1366x768 "+label)
	expect(frame.save_png("res://.godot/trackb-"+label+".png")==OK,"Save "+label)
