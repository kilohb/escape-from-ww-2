extends "res://tests/range_check.gd"

const Field := preload("res://field.gd")
const Soldier := preload("res://field_unit.gd")
var events := []

func soldier(x: float, z: float, tier := 0, side := "enemy") -> Soldier:
	var unit := Soldier.new()
	game.add_child(unit)
	unit.position = Vector3(x, 0, z)
	unit.setup(side, tier)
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
			expect(arm.live_grenades == [rest], "AI gets predicted blast point on contact")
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
	await frames(63)
	expect(events.size() == 2 and events[1] == [flash, "flash", true] and arm.live_grenades.is_empty(), "Flash bursts on contact without a fuse")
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
	expect(events.size() == 2 and arm.live_grenades.is_empty(), "Smoke never explodes or signals a frag")
	expect(arm.smokes.size() == 1 and arm.smokes[0].position == smoke and arm.smokes[0].radius == 4.5, "Active smoke matches preview")
	expect(arm.obscured(origin, far) and arm.obscured(smoke, origin), "Crossing or starting inside smoke blocks sight")
	expect(not arm.obscured(origin, Vector3.ZERO) and not arm.obscured(origin + Vector3.UP * 5, far + Vector3.UP * 5), "Smoke beyond a target or below a ray is clear")
	paused = true
	await frames(30)
	expect(arm.smokes[0].remaining > 10.96, "Pause freezes smoke")
	paused = false
	await frames(600)
	expect(arm.obscured(origin, far) and cloud.scale.x < 1 and cloud.get_child(0).mesh.material.albedo_color.a < 0.4, "Smoke fades while still active")
	await frames(62)
	expect(arm.smokes.is_empty() and not arm.obscured(origin, far) and not is_instance_valid(cloud), "Smoke expires after eleven seconds")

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

	var bare := soldier(-1, 0)
	var light := soldier(-2, 0, 1)
	var heavy := soldier(-1, 1, 2)
	var edge := soldier(0, 3.5)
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
	game._burst(p, "grenade", false)
	expect(bare.condition == "dead" and light.condition == "dead", "Lethal inner 2 m penetrates light armour")
	expect(heavy.condition == "ready" and heavy.vest_hits_left == 1, "Heavy armour expends two layers")
	expect(edge.condition == "down" and edge.suppression == 1, "Outer limit downs and fully suppresses")
	expect(distant.condition == "ready" and distant.suppression == 0, "Outside 3.5 m safe")
	expect(above.condition == "ready" and above.suppression == 0, "Tower height alone prevents injury and suppression")
	expect(hidden.condition == "ready" and hidden.suppression == 0, "Wall stops blast")
	edge.tick(30.1)
	expect(game.exp == 0 and edge.condition == "dead", "AI explosion grants no player EXP, including bleed-out")
	ally.position = player.position + Vector3.LEFT
	game._burst(player.position, "flash", false)
	expect(player.condition == "stun" and ally.condition == "stun", "Flash affects player and ally alike")
	game._burst(player.position + Vector3.UP * 0.11, "grenade", false)
	expect(player.condition == "dead", "AI blast hits the player")
	print("THROW CHECK  %d/%d" % [count - problems.size(), count])
	quit(int(not problems.is_empty()))
