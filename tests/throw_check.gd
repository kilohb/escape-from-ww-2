extends "res://tests/range_check.gd"

const Field := preload("res://field.gd")
const Soldier := preload("res://field_unit.gd")
var events := []

func soldier(x: float, z: float, tier := 0, side := "enemy") -> Soldier:
	var unit := Soldier.new()
	game.add_child(unit)
	unit.position = Vector3(x, 0, z)
	unit.setup(side, tier)
	unit.equip_inventory(tier)
	unit.sync_pose()
	unit.died.connect(game._on_death.bind(unit))
	if side == "player":
		game.me = unit
	else:
		game.units.append(unit)
	return unit

func run() -> void:
	game = Field.new()
	root.add_child(game)
	var arm = game.thrower
	game.add_child(arm)
	var warnings := []
	arm.landed.connect(func(p, _shell): warnings.append(p if p in arm.live_grenades else Vector3.INF))
	arm.burst.connect(game._burst)
	arm.burst.connect(func(p, kind, credit): events.append([p, kind, credit]))
	var effects := []
	arm.child_entered_tree.connect(func(node):
		if node is CPUParticles3D:
			effects.append(node.position))
	await frames(2)
	var origin := Vector3(-8, 1.4, 0)
	var far := Vector3(12, 0, 0)
	var rest: Vector3 = arm.landing(origin, far)
	expect(is_equal_approx(rest.x, 8.0), "Grenade stops at 16 m including skips")
	arm.launch(origin, far, "grenade", false)
	var shell = arm.get_child(0)
	expect(shell is MeshInstance3D and arm.find_children("*", "CanvasItem", true, false).is_empty(), "World-space shell, no warning overlay")
	var landed := -1
	var rises := 0
	var up := false
	var y := 0.0
	for t in 170:
		await physics_frame
		if events:
			expect(landed > 0 and absi(t - landed - 72) <= 1, "Fuse lasts 1.2 s after contact")
			break
		if arm.live_grenades.is_empty():
			continue
		if landed == -1:
			landed = t
			y = shell.position.y
			expect(arm.live_grenades == [rest], "Contact registers the predicted blast point")
			expect(warnings == [rest] and shell.get_child(0).scale.x > 1, "Frag metal cap glints at touchdown")
			paused = true
			await frames(80)
			expect(events.is_empty() and shell.position.y == y, "Paused fuse and bounce")
			paused = false
		var rising: bool = shell.position.y > y + 0.0001
		rises += int(rising and not up)
		up = rising
		y = shell.position.y
	expect(rises == 2, "Two diminishing skips")
	expect(events == [[rest, "grenade", false]] and arm.live_grenades.is_empty(), "Detonate once at preview, preserve AI credit")
	expect(effects == [rest, rest, rest], "Sparks, debris and dust emit from the blast point")
	var flash: Vector3 = arm.landing(origin, far, "flash")
	expect(is_equal_approx(flash.x - origin.x, 13.5), "Flash stops at 13.5 m")
	arm.launch(origin, far, "flash")
	landed = -1
	for t in 100:
		await physics_frame
		if events.size() > 1:
			expect(landed > 0 and absi(t - landed - 30) <= 1, "Flash fuse lasts 0.5 s after contact")
			break
		if landed == -1 and flash in arm.live_grenades:
			landed = t
			expect(warnings == [rest, flash] and arm.get_child(-1).get_child(0).scale.x > 1, "Flash gives the same visible warning")
	expect(events.size() == 2 and events[1] == [flash, "flash", true] and arm.live_grenades.is_empty(), "Flash detonates once and clears its warning")
	var smoke: Vector3 = arm.landing(origin, far, "smoke")
	expect(is_equal_approx(smoke.x, 10.0), "Smoke reaches 18 m")
	arm.launch(origin, far, "smoke", false)
	var cloud: Node3D
	var touch := -1
	for t in 150:
		await physics_frame
		if not cloud and arm.get_child_count() and arm.get_child(-1).get_class() == "Node3D":
			cloud = arm.get_child(-1)
			touch = t
		if not arm.smokes.is_empty():
			expect(touch > 0 and absi(t - touch - 60) <= 1, "Smoke activates one second after landing")
			break
	expect(cloud and cloud.get_child_count() == 6 and cloud.scale.x >= 0.99, "Six low-poly puffs expand on bloom")
	expect(events.size() == 2 and warnings == [rest, flash] and arm.live_grenades.is_empty(), "One warning per grenade, none for smoke")
	expect(arm.smokes.size() == 1 and arm.smokes[0].position == smoke and arm.smokes[0].radius == 4.5, "Active smoke matches preview")
	expect(arm.obscured(origin, far) and arm.obscured(smoke, origin), "Crossing or starting inside smoke blocks sight")
	expect(not arm.obscured(origin, Vector3.ZERO) and not arm.obscured(origin + Vector3.UP * 5, far + Vector3.UP * 5), "Smoke beyond a target or below a ray is clear")
	paused = true
	await frames(30)
	expect(arm.smokes[0].remaining > 10.96, "Pause freezes smoke")
	paused = false
	arm.cut_smoke(smoke + Vector3.UP * 1.6, Vector3.RIGHT)
	arm.cut_smoke(smoke + Vector3.LEFT * 4.51, Vector3.RIGHT)
	expect(arm.obscured(origin, far), "Frag must burst on the same floor within the smoke radius")
	arm._impact(smoke, "grenade", true, Vector3.RIGHT)
	expect(not arm.obscured(origin, far) and not arm.obscured(far, origin), "A frag opens the same sightline both ways")
	expect(arm.obscured(origin + Vector3.BACK * 1.11, far + Vector3.BACK * 1.11)
		and arm.obscured(origin + Vector3.BACK * 6, far - Vector3.BACK), "Outer and oblique rays still intersect smoke")
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://sight.gdshader")
	arm.upload_smokes(shade, origin)
	expect(is_equal_approx(arm._cut_mask[0].w, 1.1) and cloud.get_child(0).material_override is ShaderMaterial,
		"Veil and puffs share the 1.1 m opening")
	await frames(119)
	expect(not arm.obscured(origin + Vector3.BACK, far + Vector3.BACK), "Full slot remains open for two seconds")
	await frames(16)
	expect(not arm.obscured(origin, far) and arm.obscured(origin + Vector3.BACK, far + Vector3.BACK), "Slot closes over 0.5 s")
	await frames(16)
	arm.cut_smoke(smoke, Vector3.RIGHT)
	expect(arm.obscured(origin, far) and not cloud.get_child(0).material_override, "Closed slot cannot refresh for five seconds")
	await frames(151)
	arm.cut_smoke(smoke + Vector3.LEFT * 4.5, Vector3.RIGHT)
	expect(not arm.obscured(origin, far), "Another frag at exactly 4.5 m reopens a cooled cloud")
	await frames(298)
	expect(arm.obscured(origin, far) and cloud.scale.x < 1 and cloud.get_child(0).mesh.material.albedo_color.a < 0.4, "Smoke fades while still active")
	await frames(62)
	expect(arm.smokes.is_empty() and not arm.obscured(origin, far) and not is_instance_valid(cloud), "Smoke expires after eleven seconds")
	arm._smoke(Vector3(80, 0, 0))
	await frames(32)
	for i in [9, 7, 6, 5, 4, 3, 2, 1]:
		arm._smoke(Vector3(i * 10, 0, 0))
	var overflow: Node3D = arm.get_child(1)
	await frames(70)
	arm.upload_smokes(shade, Vector3.ZERO)
	expect(not overflow.visible and arm._smoke_mask[0].x == 10 and arm._smoke_mask[7].x == 80 and not arm.obscured(Vector3(85, 1, 0), Vector3(95, 1, 0)),
		"Ninth smoke is excluded consistently by distance")
	arm.upload_smokes(shade, Vector3(90, 0, 0))
	expect(overflow.visible and arm._smoke_mask[0].x == 90 and arm.obscured(Vector3(95, 1, 0), Vector3(85, 1, 0)), "Moving closer promotes the ninth cloud")
	arm.upload_smokes(shade, Vector3.ZERO)
	await frames(625)
	expect(arm.smokes.size() == 8 and overflow.visible and arm.obscured(Vector3(95, 1, 0), Vector3(85, 1, 0)),
		"Expiry restores both puffs and obstruction when nine clouds fall to eight")
	await frames(30)

	var wall := StaticBody3D.new()
	game.add_child(wall)
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = Vector3(0.4, 5, 5)
	wall.add_child(hit)
	wall.position = Vector3(2.6, 2.5, 0)
	await frames(2)
	var clipped: Vector3 = arm.landing(origin, far)
	expect(clipped.x < 2.4 and clipped.y < 0.2, "High wall forces grenade down on near side")
	clipped = arm.landing(origin, far, "smoke")
	expect(clipped.x < 2.4 and clipped.y < 0.2, "Smoke falls on near side of a wall")
	clipped = arm.landing(origin, far, "flash")
	expect(clipped.x < 2.4 and clipped.y < 0.2, "Flash falls to the foot of a wall before arming")
	await check_fire()

	var bare := soldier(-1, 0)
	var light := soldier(-2, 0, 1)
	var heavy := soldier(-1, 1, 2)
	var edge := soldier(0, 3.5)
	var armored_edge := soldier(0, 3.3, 2)
	var distant := soldier(0, 3.51)
	var hidden := soldier(3, 0)
	var player := soldier(-10, 0, 0, "player")
	var ally := soldier(0, -4, 0, "ally")
	var p := Vector3(0, 0.11, 0)
	# Test exact 3D boundaries at the height of the blast centre.
	light.position.y = p.y
	edge.position.y = p.y
	var above := soldier(0, 0)
	above.position.y = 3.8
	ally.position.y = p.y
	ally.down(false)
	expect(not game.safe_throw(p, player), "Downed ally at 4 m vetoes throw")
	ally.position.z -= 0.05
	expect(game.safe_throw(p, player), "Enemies do not block a safe throw")
	expect(game.safe_throw(p, player, true), "A downed ally outside 2.5 m does not block a flash")
	ally.position.z = -2.5
	expect(not game.safe_throw(p, player, true), "A downed ally inside 2.5 m still blocks a flash")
	ally.revive()
	ally.position.z = -4.05
	expect(not game.safe_throw(p, player, true), "Flash protection extends to 4.1 m")
	ally.position = Vector3(0, 0, -3.8)
	expect(game.safe_throw(p + Vector3.UP * 1.6, player), "Ruin throw uses diagonal distance to friend")
	ally.position = Vector3.ZERO
	expect(not game.safe_throw(p + Vector3.UP * 1.6, player), "Ruin too low to protect a friend directly below")
	expect(game.safe_throw(p + Vector3.UP * 3.8, player), "Ground friend clear of a tower frag")
	expect(not game.safe_throw(p + Vector3.UP * 3.8, player, true), "Tower flash still reaches ground")
	ally.position.z = -5.0
	expect(not game.safe_throw(p, bare), "Defenders check own teammates too")
	var close := soldier(0, -1.79)
	var prone := soldier(-1.8, 0)
	var outer := soldier(0, -3.5)
	var diver := soldier(-2.25, 0)
	diver.avatar.dive(Vector3.LEFT)
	for u in [close, prone, outer, player]:
		u.position.y = p.y
		u.avatar.crawling = true
		u.avatar.update_pose(0.3, Vector3.ZERO, false, false, 0)
		u.sync_pose()
	game._burst(p, "grenade", false)
	expect(close.condition == "dead", "Prone cannot save a soldier inside 1.8 m")
	for u in [prone, outer, diver]:
		expect(u.condition == "stun" and u.time_left == 0.8 and u.suppression == 1, "Prone at 1.8–3.5 m takes stun and full pressure")
	expect(bare.condition == "dead" and light.condition == "ready" and light.vest_hits_left == 0, "T1 absorbs the inner blast, unarmoured dies")
	expect(heavy.condition == "ready" and heavy.vest_hits_left == 1, "Heavy armour expends two layers")
	expect(armored_edge.condition == "ready" and armored_edge.vest_hits_left == 2, "Outer blast cannot bypass armour")
	expect(edge.condition == "down" and edge.suppression == 1, "Outer limit downs and fully suppresses")
	expect(distant.condition == "ready" and distant.suppression == 0, "Outside 3.5 m safe")
	expect(above.condition == "ready" and above.suppression == 0, "Tower height alone prevents injury and suppression")
	expect(hidden.condition == "ready" and hidden.suppression == 0, "Wall stops blast")
	edge.tick(30.1)
	expect(game.exp == 0 and edge.condition == "dead", "AI explosion grants no player EXP, including bleed-out")
	game._burst(p, "flash", false)
	expect(hidden.condition == "ready", "Wall stops a flash within 4.1 m")
	# Lower the same wall to the training sandbag profile, with only the head exposed.
	hit.shape.size = Vector3(0.65, 1.13, 5)
	wall.position = Vector3(2.325, 0.565, 0)
	await frames(2)
	var spark := Vector3(0.9, 0.08, 0)
	expect(not game._clear(spark, hidden.avatar.head_center()) and not game._clear(
		spark + Vector3.UP * 0.55, hidden.avatar.body_center()), "Only a raised flash can reach the head")
	game._burst(spark, "flash", false)
	expect(hidden.condition == "stun" and hidden.time_left == 2.5, "Flash reaches over low sandbags")
	hidden.tick(2.5)
	expect(not game._clear(p, hidden.avatar.body_center()) and game._clear(p, hidden.avatar.head_center()),
		"Sandbags shield the torso but leave the head in the blast")
	game._burst(p, "grenade", false)
	expect(hidden.condition == "down" and hidden.suppression == 1, "Fragments reach the exposed head")
	game._burst(player.position + Vector3.LEFT * 4.11, "flash", false)
	expect(player.condition == "ready", "Escaping the flash radius prevents stun")
	game._burst(player.position + Vector3.LEFT * 2.5, "flash", false)
	expect(player.condition == "stun" and player.time_left == 0.75, "Outer flash halves prone player stun")
	player.tick(0.75)
	ally.position = player.position + Vector3.LEFT * 3
	ally.avatar.crawling = true
	ally.avatar.update_pose(0.3, Vector3.ZERO, false, false, 0)
	game._burst(player.position, "flash", false)
	expect(player.time_left == 1.5 and ally.time_left == 2.5, "Close flash gives no prone relief, AI always takes 2.5 s")
	player.tick(1.5)
	player.avatar.crawling = false
	game._burst(player.position + Vector3.LEFT * 4.1, "flash", false)
	expect(player.time_left == 1.5, "Standing player takes full stun at 4.1 m")
	player.tick(1.5)
	player.avatar.update_pose(0.3, Vector3.ZERO, false, false, 0)
	player.avatar.dive(Vector3.RIGHT)
	game._burst(player.position + Vector3.LEFT * 3, "flash", false)
	expect(player.time_left == 0.75, "Diving player resists the outer flash before settling prone")
	game._burst(player.position + Vector3.UP * 0.11, "grenade", false)
	expect(player.condition == "dead", "AI blast hits the player")
	print("THROW CHECK  %d/%d" % [count - problems.size(), count])
	quit(int(not problems.is_empty()))

func check_fire() -> void:
	var arm = game.thrower
	var start := Vector3(-8, 1.4, 8)
	var goal := Vector3(12, 0, 8)
	var point: Vector3 = arm.landing(start, goal, "molotov")
	expect(is_equal_approx(point.x, 5), "Molotov reaches 13 m")
	arm.launch(start, goal, "molotov")
	await frames(65)
	expect(arm.fires.size() == 1 and arm.fires[0].position == point and arm.live_grenades.is_empty(),
		"Bottle breaks on first contact without a bounce or fuse")
	arm._ignite(point, true)
	var target := soldier(5, 8, 2)
	var runner := soldier(5, 10.59)
	var upper := soldier(5, 8)
	upper.position.y = 1.6
	var group := [target, runner, upper]
	arm.tick_fire(1.5, group)
	expect(target.condition == "ready" and not arm.in_fire(Vector3(5, 0, 10.61)), "Overlapping fire accumulates once within 2.6 m")
	runner.position.z = 11
	arm.tick_fire(0.25, group)
	expect(target.condition == "down" and target.vest_hits_left == 3 and target.player_credit, "Fire wounds through intact armour after 1.75 s")
	arm.tick_fire(0.25, group)
	runner.position.z = 8
	arm.tick_fire(1.5, group)
	expect(runner.condition == "ready" and upper.condition == "ready", "Half a second outside resets exposure, upper floor stays safe")
	arm.tick_fire(1.5, group)
	expect(arm.fires.is_empty() and target.condition == "down" and runner.condition == "down", "Fire ends at 5 s and never executes casualties")
	arm._ignite(Vector3(1.5, 0.08, 0), false)
	expect(not arm.in_fire(Vector3(3.1, 0, 0)), "Fire cannot burn through a wall")
	arm.tick_fire(5.15, group)
	arm._ignite(point, false)
	arm.tick_fire(0.15, group)
	expect(arm.fires[0].remaining == arm.FIRE_DURATION, "A fresh fire starts with a full tick")
