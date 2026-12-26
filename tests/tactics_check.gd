extends "res://tests/battle_check.gd"

const Peek := Battle.Fighter.Peek
const STEP := 1.0 / 60.0

func run() -> void:
	var map := Battle.Village.new()
	root.add_child(map)
	for i in 120:
		await physics_frame
		var nav := map.region.get_navigation_map()
		if NavigationServer3D.map_get_iteration_id(nav) > 0 and NavigationServer3D.map_get_closest_point_owner(nav, Vector3.ZERO).is_valid():
			break
	var options := Battle.formation_options(["--attack=6", "--defend=5", "--attack_commander=5", "--defend_commander=4"])
	expect(Battle.formation_options(["--attack=0"]).is_empty() and Battle.formation_options(["--defend=13"]).is_empty(), "Invalid squad sizes")
	game = Battle.new()
	root.add_child(game)
	game.start(map, 1945, null, options)
	game.set_physics_process(false)
	var a: Battle.Fighter = game.commanders[0]
	var b: Battle.Fighter = game.commanders[1]
	expect(game.strength == [6, 5] and a.weapon == 5 and b.weapon == 4, "Variable teams and commander guns")
	for side in 2:
		for soldier in game.snapshot(side).squad:
			expect(soldier.id == soldier.slot + (6 if side else 0) and soldier.is_commander == (soldier.slot == 0)
				and soldier.grenades == (1 if side else 2), "Slot, commander and stock")
	expect(a.peek_in >= 0.23 and a.peek_in <= 0.27 and b.peek_out >= 0.20 and b.peek_out <= 0.24
		and a.peek_in != b.peek_in and a.peek_out != b.peek_out, "Individual rise and drop times")
	await peek(a, b)
	var target: Battle.Fighter = game.fighters[7]
	place(target, 0, 1)
	for weapon in [0, a.weapon]:
		target.suppression = 0
		game._suppress(0, Vector3(-4, 1, 0), Vector3(4, 1, 0), weapon)
		expect(is_equal_approx(target.suppression, 0.238 if weapon == 0 else 0.476), "Commander bonus and LMG doubles pressure")
	b._die()
	target.suppression = 0
	game._suppress(0, Vector3(-4, 1, 0), Vector3(4, 1, 0), a.weapon)
	expect(is_equal_approx(target.suppression, 0.68), "Dead commander removes protection")
	await grenades(a, target)
	game.free()
	map.free()
	await mirror_tactics()
	print("TACTICS CHECK  %d/%d" % [count - problems.size(), count])
	quit(int(not problems.is_empty()))

func mirror_tactics() -> void:
	var map := preload("res://ai/mirror_map.gd").new()
	root.add_child(map)
	game = Battle.new()
	root.add_child(game)
	game.start(map, 1939)
	game.set_physics_process(false)
	await frames(2)
	var guard: Battle.Fighter = game.commanders[1]
	place(guard, 28, -2.5)
	game._decide(1)
	var posts := []
	for unit in game.fighters.slice(guard.id):
		var p: Vector3 = unit.intent.move_target
		expect(p in map.covers and p.length() <= 10 and p not in posts, "Separate midfield sandbags")
		posts.append(p)
	place(guard, 7.2, 2.5)
	game._decide(1)
	expect(guard.braced and guard.intent.move_target == posts[0], "Passing a gate does not reserve it")
	place(guard, posts[0].x, posts[0].z)
	game._decide(1)
	expect(guard.intent.peek and guard.intent.watch_target.x < guard.position.x, "Guard watches from assigned cover")
	game._decide(0)
	for slot in [3, 4]:
		var p: Vector3 = game.fighters[slot].intent.move_target
		var height := 0.41 if slot == 3 else 1.35
		expect(p.x >= -13 and p.x <= -11 and game._clear(p + Vector3.UP * height, Vector3.UP * 1.15),
			"Both support posts have a clear shot past the barn")
	var scout: Battle.Fighter = game.fighters[1]
	scout.suppression = 0.8
	game._decide(0)
	expect(scout.intent.stance == "prone" and scout.intent.move_target == scout.position, "Exposed scout goes prone first")
	game.remaining -= 1.4
	game._decide(0)
	expect(scout.intent.stance == "prone" and scout.intent.move_target.x > scout.position.x, "Scout crawls on under sustained fire")
	game.free()
	await wounded_crawl(map)

func wounded_crawl(map: Battle.Village) -> void:
	var cover := Vector3(7, 0, 2.5)
	game = Battle.new()
	root.add_child(game)
	game.start(map, 1939, null,
		Battle.formation_options(["--attack=1", "--defend=2"]))
	game.brains[0] = preload("res://ai/brain_base.gd").new()
	game.set_physics_process(false)
	var hurt: Battle.Fighter = game.commanders[1]
	var medic: Battle.Fighter = game.fighters[2]
	place(hurt, 7, -0.6)
	place(medic, 7, 6.5)
	var source := Vector3(-2, 1.35, 0)
	hurt.suppressed_from = source
	hurt.suppressed_age = 0
	hurt.down(false)
	map.covers.clear()
	expect(game.snapshot(1).squad[0].aid_pos == null, "No medic is called into an exposed lane under fire")
	hurt.revive()
	map.covers.assign([cover, Vector3(7, 0, 6.5)]) # Two sandbag positions on the same side of the road.
	hurt.down(false)
	var rendezvous := false
	var exposed := false
	for tick in 480:
		await physics_frame
		game._physics_process(STEP)
		if hurt.condition != "down":
			break
		if hurt.position.z > 0 and hurt.position.z < 1.6 and hurt.avatar.head_center().y < 0.8 and not hurt.can_shoot():
			rendezvous = rendezvous or medic.intent.get("move_target") == cover
		if medic.avatar.treating and (not medic.crouched or game._clear(source, medic.position + Vector3.UP * 0.75)):
			exposed = true
	expect(rendezvous, "Wounded soldier crawls unarmed while medic heads to the sheltered rendezvous")
	expect(hurt.condition == "ready" and game.rescues == 1 and medic.kits == 0 and not exposed
		and not game._clear(source, hurt.position + Vector3.UP * 0.5), "One kit revives the casualty behind sandbags")
	game.free()

func step_peek(a: Battle.Fighter, b: Battle.Fighter, steps: int) -> void:
	for i in steps:
		a.tick(STEP)
		a.follow(STEP, b.position, true)
		if game._sees(a, b):
			game._shoot(a, b)

func peek(a: Battle.Fighter, b: Battle.Fighter) -> void:
	# Take the scoped commander out of his initial tower crouch to face the test wall.
	b.avatar.rotation.y = PI / 2
	b.crouched = false
	b._pose(0.2)
	place(a, game.BRUSH.x, game.BRUSH.z)
	place(b, a.position.x + 12.1, a.position.z)
	expect(game._sees(b, a), "Training grass coordinates do not conceal troops in the village")
	place(a, -29, -14.8)
	place(b, -25, -14.8)
	expect(not game._sees(b, a), "Tree still blocks AI sight")
	place(a, -7, 2.5)
	place(b, 0, 2.5)
	for u in game.fighters:
		if u.side == 1 and u != b:
			place(u, 18, u.slot)
	b.grace = 5
	place(a, -16.45, 2.61)
	a.avatar.rotation.y = -PI / 2
	b.crouched = true
	b._pose(0.4)
	var lane: Dictionary = game.snapshot(0).squad[0]
	expect(not lane.braced and b.id in lane.visible and lane.contacts.any(func(e): return e.id == b.id and e.blocked),
		"Western gunner sees the crouched defender but cannot fire through the garden wall")
	place(a, -7, 2.5)
	b.crouched = false
	b._pose(0.4)
	a.peek_in = 0.33
	a.peek_out = 0.26
	a.intent = {"stance": "crouch", "peek": false}
	a.motion = 1
	expect(game.snapshot(0).squad[0].braced, "LMG has real wall support")
	step_peek(a, b, 17)
	var low: float = a.avatar.head_center().y
	expect(game.snapshot(0).squad[0].in_cover and game._sees(b, a) and game._sees(a, b), "Both AI can spot through stonework")
	var start: Vector3 = b.position + Vector3.UP * b.avatar.bore_height(false)
	expect(b.can_shoot() and not game._clear(start, a.avatar.head_center())
		and not game._clear(start, a.torso_aim_from(start)), "Both head and body stay protected")
	game._shoot(b, a)
	expect(b.shots == 0 and b.ammo == Battle.Guns.GUNS[b.weapon].mag, "Seeing a protected target does not spend ammo")
	a.intent.peek = true
	step_peek(a, b, 10)
	var middle: float = a.avatar.head_center().y
	expect(middle > low + 0.15 and a.phase == Peek.RISE and a.shots == 0, "Visible rise before firing")
	expect(a._head.global_position.is_equal_approx(a.avatar.head_center()), "Head collider follows rising model")
	step_peek(a, b, 2)
	expect(a.motion > 0, "Supported AI MG 34 still settling at 29 ticks")
	step_peek(a, b, 1)
	expect(is_zero_approx(a.motion), "Supported AI MG 34 settles in 0.50 s")
	step_peek(a, b, 6)
	expect(a.shots == 0 and a.phase == Peek.RISE, "No shot before configured rise time")
	step_peek(a, b, 1)
	expect(a.avatar.head_center().y > middle + 0.15 and game._sees(b, a) and a.shots == 1, "Braced LMG shoots when fully exposed")
	step_peek(a, b, 65)
	expect(a.phase == Peek.FIRE and game.peek_rounds >= 10 and game._sees(b, a), "Sustained fire stays exposed")
	for i in 60:
		a.follow(STEP, b.position, false)
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(b.avatar.head_center(), a.avatar.head_center(), 1 | game.HIT_MASK)
	ray.exclude = [b.get_rid()]
	var hit := a.get_world_3d().direct_space_state.intersect_ray(ray)
	expect(a.phase == Peek.FIRE and hit.get("collider") == a and hit.shape == 0, "Exposed head can be hit between bursts")
	a.suppression = 0.64
	a.follow(STEP, b.position, false)
	expect(a.phase == Peek.FIRE, "Light pressure does not end overwatch")
	a.suppression = 0.65
	for i in 8:
		a.follow(STEP, b.position, false)
	expect(absf(a.avatar.head_center().y - middle) < 0.12 and a.phase == Peek.LOWER, "Gradual return to cover")
	for i in 8:
		a.follow(STEP, b.position, false)
	expect(a.phase == Peek.COVER and game._sees(b, a) and not a.can_shoot(), "Pinned but visible under cover at 0.65")
	a.suppression = 0
	step_peek(a, b, 21)
	expect(a.phase == Peek.FIRE, "Resumes watch when pressure eases")
	a.ammo = 0
	step_peek(a, b, 17)
	expect(a.phase == Peek.COVER and game.snapshot(0).squad[0].reloading and game._sees(b, a), "Ducks to reload without vanishing")
	a.reload_left = STEP
	step_peek(a, b, 22)
	a.intent.peek = false
	step_peek(a, b, 17)
	expect(a.phase == Peek.COVER and game._sees(b, a) and not game._clear(start, a.avatar.head_center()), "Ambush protects the visible head")

func grenades(a: Battle.Fighter, target: Battle.Fighter) -> void:
	var ally: Battle.Fighter = game.fighters[1]
	place(a, -5)
	place(target, 5)
	a.avatar.rotation.y = PI / 2
	a.follow(STEP, target.position, true)
	expect(a.avatar.rotation.y != PI / 2 and not a.facing(target.position), "Turning to a target behind takes time")
	for i in 32:
		a.follow(STEP, target.position, true)
	expect(a.facing(target.position), "A completed turn brings the gun to bear")
	place(ally, 1)
	ally.position.y = 0.11 # Same height as the frag centre for the exact 4 m boundary.
	game._throw(a, target.position, "flash")
	expect(a.flashes == 1 and game.flash_throws == 0, "AI holds a flash when a teammate is inside its radius")
	a.flashes = 0
	game._throw(a, target.position)
	ally.down(false)
	game._throw(a, target.position)
	expect(a.grenades == 2 and game.throws == 0, "Even wounded friends veto a throw exactly four metres away")
	place(ally, -20)
	game._throw(a, a.position + Vector3.RIGHT * 16.1)
	expect(a.grenades == 2, "Reject out-of-range throw")
	game._decide(0)
	expect(a.grenades == 2, "No instant throw at first contact")
	game.remaining -= 0.8
	game.act(STEP)
	expect(a.grenades == 1 and game.throws == 1, "AI throws after reacting to the target")
	game._throw(a, target.position)
	expect(a.grenades == 1 and a.grenade_cd == 6 and game.throws == 1, "AI throws once and observes cooldown")
	game.random.seed = REACTION_SEED
	await game.thrower.landed
	expect(game.thrower.live_grenades.size() == 1, "Grenade lands before soldiers react")
	for tick in 26:
		await physics_frame
		if target.avatar.dive_left > 0:
			break
	expect(game.snapshot(1).squad[target.slot].live_grenades.size() == 1, "A quick responder notices the grenade")
	game._decide(1)
	expect(not target.intent.has("fire_target") and target.intent.move_target.distance_to(target.position) > 4.0, "AI breaks contact to dodge")
	for i in 70:
		target.follow(STEP, target.position, false)
		await physics_frame
	expect(game.thrower.live_grenades.is_empty() and target.condition in ["ready", "stun"]
		and target.position.distance_to(Vector3(5, 0, 0)) > 1.8, "Dive or sidestep clears the lethal core")
	for i in 360:
		a.follow(STEP, a.position, false)
	game._throw(a, Vector3(5, 0, 0))
	expect(game.throws == 2 and a.grenades == 0, "Second frag available after six seconds")
