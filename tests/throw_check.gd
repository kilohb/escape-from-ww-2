extends "res://tests/range_check.gd"

const Field := preload("res://field.gd")
const Soldier := preload("res://field_unit.gd")
var events := []

func soldier(x: float, z: float, tier := 0, side := "enemy", no_hp := true) -> Soldier:
	var unit := Soldier.new()
	game.add_child(unit)
	unit.position = Vector3(x, 0, z)
	unit.setup(side, tier, null, no_hp)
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
	arm.launch(origin, far, "flash")
	await frames(55)
	expect(events.size() == 2 and events[1] == [flash, "flash", true] and arm.live_grenades.is_empty(), "Flash bursts on contact without a fuse")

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

	var bare := soldier(-1, 0)
	var light := soldier(-2, 0, 1)
	var heavy := soldier(-1, 1, 2)
	var legacy := soldier(0, -1, 1, "enemy", false)
	var edge := soldier(0, 3.5)
	var distant := soldier(0, 3.51)
	var hidden := soldier(3, 0)
	var player := soldier(-10, 0, 0, "player")
	var ally := soldier(0, -4, 0, "ally")
	var p := Vector3(0, 0.11, 0)
	ally.down(false)
	expect(not game.safe_throw(p, player), "Downed ally at 4 m vetoes throw")
	ally.position.z -= 0.05
	expect(game.safe_throw(p, player), "Enemies do not block a safe throw")
	expect(not game.safe_throw(p, bare), "Defenders check own teammates too")
	game._burst(p, "grenade", false)
	expect(bare.condition == "dead" and light.condition == "dead" and legacy.condition == "dead", "Lethal inner 2 m penetrates light armour")
	expect(heavy.condition == "ready" and heavy.vest_hits_left == 1, "Heavy armour expends two layers")
	expect(edge.condition == "down" and edge.suppression == 1, "Outer limit downs and fully suppresses")
	expect(distant.condition == "ready" and distant.suppression == 0, "Outside 3.5 m safe")
	expect(hidden.condition == "ready" and hidden.suppression == 0, "Wall stops blast")
	edge.tick(30.1)
	expect(game.exp == 0 and edge.condition == "dead", "AI explosion grants no player EXP, including bleed-out")
	game._burst(player.position + Vector3.UP * 0.11, "grenade", false)
	expect(player.condition == "dead", "AI blast hits the player")
	print("THROW CHECK  %d/%d" % [count - problems.size(), count])
	quit(int(not problems.is_empty()))
