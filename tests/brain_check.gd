extends SceneTree

const Brain := preload("res://ai/brain.gd")
var brain := Brain.new()
var count := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var state := {"squad": [], "enemies": [], "last_seen": {}, "covers": [], "held": 0.0,
		"safe_covers": [], "last_seen_age": {}, "smokes": [], "attack_axis": Vector3.LEFT,
		"attacking": true, "remaining": 90.0, "objective": Vector3.ZERO, "radius": 4.0}
	var team: Array = state.squad
	for i in 5:
		team.append({"id": i, "slot": i, "position": Vector3(-20, 0, i - 2), "condition": "ready",
			"suppressed_age": INF, "suppressed_from": Vector3.ZERO, "heat": 0.0, "motion": 0.0,
			"grenades": 2, "grenade_cd": 0.0, "flashes": 0, "flash_cd": 0.0, "casualty_age": INF,
			"braced": false, "in_cover": false, "is_lookout": false, "is_commander": i == 0,
			"weapon": [0, 2, 0, 5, 4][i], "manual": false, "kits": 1, "ammo": 3,
			"vest": 0, "helmet": 0, "visible": [], "live_grenades": [], "suppression": 0.0})
	var before := state.duplicate(true)
	var a := brain.decide(state)
	expect(state == before and brain.decide(state) == a, "Pure decision")
	expect(a.size() == 5 and a[0].order == "attack", "Attack at spawn")
	for u in team:
		expect(a[u.id].move_target != u.position, "Stay together before contact")
	state.last_seen_age = {5: 0.4}
	a = brain.decide(state)
	state.remaining -= 1.6
	var b := brain.decide(state)
	state.last_seen_age.clear()
	for i in 5:
		expect((a[i].move_target == team[i].position) != (b[i].move_target == team[i].position), "Alternate bounds")
		team[i].position = Vector3(-8, 0, -5)
	state.remaining = 9.0
	var posts := []
	for intent in brain.decide(state).values():
		expect(intent.move_target.length() < state.radius and intent.move_target not in posts, "Distinct posts after gate")
		posts.append(intent.move_target)
	state.remaining = 60.0
	state.enemies = [{"id": 5, "condition": "ready", "position": Vector3(8, 0, -5), "in_cover": false}]
	state.last_seen = {6: Vector3(-7, 0, -5)}
	state.last_seen_age = {6: 0.4}
	for i in [0, 1, 3, 4]:
		team[i].visible = [5]
	a = brain.decide(state)
	expect(a.values().all(func(it): return it.fire_target == -1 and it.throw_target == null), "Nobody reacts instantly")
	state.remaining -= 0.2
	a = brain.decide(state)
	expect(a[1].fire_target == 5 and a[1].delay > 0.05 and a[0].fire_target == -1, "Independent reaction clocks between polls")
	state.remaining -= 0.4
	a = brain.decide(state)
	expect(a[0].fire_target == 5 and a[2].fire_target == -1, "Only individual sight enables fire")
	state.enemies[0].id = 6
	team[0].visible = [6]
	expect(brain.decide(state)[0].fire_target == 6, "An alerted rifleman can track a second exposed enemy without starting over")
	state.enemies[0].id = 5
	team[0].visible = [5]
	expect(a[0].move_target == team[0].position and a[1].move_target != team[1].position, "MP closes where Kar holds")
	expect(a[3].stance == "prone" and a[4].move_target == team[4].position, "LMG prone and sniper stops")
	team[3].braced = true
	state.enemies[0].in_cover = true
	a = brain.decide(state)
	expect(a[3].peek and a[3].stance == "crouch", "LMG uses low cover to peek")
	expect(a[0].throw_target == null, "Engage with the rifle before committing to a grenade")
	state.remaining -= 0.4
	a = brain.decide(state)
	expect(a[0].throw_target == state.enemies[0].position, "Grenade against a sheltered enemy")
	team[0].grenade_cd = 1.0
	expect(brain.decide(state)[0].throw_target == null, "Cooldown prevents a second throw")
	team[0].grenade_cd = 0.0
	team[2].position = Vector3(4, 0, -5)
	expect(brain.decide(state)[0].throw_target == null, "A friendly four metres away vetoes grenade")
	team[2].position = team[0].position
	team[0].live_grenades = [team[0].position + Vector3.RIGHT]
	a = brain.decide(state)
	expect(a[0].move_target.x < team[0].position.x - 4 and a[0].fire_target == -1 and a[0].throw_target == null, "Run clear of a live grenade")
	expect(a[3].peek and a[3].move_target == team[3].position, "Unaware teammate keeps firing at the same position")
	team[0].live_grenades = []
	team[3].braced = false
	state.safe_covers = [Vector3(-7, 0, -6.5), Vector3(-5, 0, -6.5)]
	state.covers = [Vector3(-8, 0, -5.2)] + state.safe_covers
	team[0].suppression = 0.7
	team[1].suppression = 1.0
	a = brain.decide(state)
	expect(a[0].move_target == state.safe_covers[0] and a[1].move_target == state.safe_covers[1], "Reserve separate screened cover over nearer exposed cover")
	team[0].condition = "down"
	team[0].manual = true
	team[1].kits = 0
	team[2].position = Vector3(-4, 0, -5)
	team[3].condition = "dead"
	team[4].manual = true
	a = brain.decide(state)
	expect(a.size() == 2 and a.has(1) and a.has(2), "Skip manual and casualties")
	expect(a[2].move_target == team[0].position and a[2].stance == "stand" and a[2].fire_target == -1, "Medic with kit rescues player")
	state.attacking = false
	state.enemies = []
	expect(brain.decide(state)[2].order == "defend", "Defend objective")
	team[2].position = state.objective
	expect(brain.decide(state)[2].order == "ambush", "Ambush after losing sight")
	state.last_seen_age[6] = 5.0
	expect(brain.decide(state)[2].order == "defend", "Stale last sighting no longer triggers ambush")
	for n in [6, 7, 12]:
		team.clear()
		for slot in n:
			team.append({"id": 40 + slot, "slot": slot, "manual": false, "condition": "ready",
				"suppressed_age": INF, "motion": 0.0, "heat": 0.0, "live_grenades": [],
				"position": Vector3(5, 0, 0), "weapon": 0, "ammo": 5, "braced": false, "suppression": 0})
		posts.clear()
		a = brain.decide(state)
		expect(a.size() == n, "Variable squad size %d" % n)
		for slot in n:
			var post: Vector3 = a[40 + slot].move_target
			expect(post not in posts and post.length() < state.radius, "Unique objective post per slot")
			expect(posts.is_empty() or post.z >= posts[-1].z, "Reinforcements keep their flank into the square")
			posts.append(post)
	team[0].position = Vector3(1.2, 0, -1.4)
	team[1].position = Vector3(23, 0, 3)
	team[1].braced = true
	a = brain.decide(state)
	expect(a[40].move_target == team[0].position, "Hold the square without crossing teammates for an exact post")
	state.lookout_pos = Vector3.ZERO
	team[3].position = Vector3(7, 0, 2.5)
	team[3].weapon = 5
	team[3].braced = true
	var guard: Dictionary = brain.decide(state)[43]
	expect(guard.move_target == team[3].position and guard.stance == "crouch" and guard.peek, "Garrison watches from its assigned position")
	expect(a[41].move_target != team[1].position, "A distant last sighting cannot pin a defender at spawn")
	state.attacking = true
	state.held = 1.0
	team[1].position = Vector3(-3.6, 0, 0)
	a = brain.decide(state)
	expect(a[41].move_target == team[1].position and a[42].move_target == team[2].position, "Two soldiers hold the point while reserves guard the approach")
	check_arsenal(before.duplicate(true))
	check_lmg(before.duplicate(true))
	check_awareness(Brain.new(), before.duplicate(true))
	check_wings(Brain.new(), before.duplicate(true))
	check_pressure(Brain.new(), before.duplicate(true))
	check_medic(Brain.new(), before.duplicate(true))
	check_breach(Brain.new(), before.duplicate(true))
	check_cadence(Brain.new(), before.duplicate(true))
	check_targeting(Brain.new(), before.duplicate(true))
	check_roles(before)
	print("BRAIN CHECK  ", count - failures, "/", count, "  failures=", failures)
	quit(1 if failures else 0)

func check_targeting(b, s: Dictionary) -> void:
	var unit: Dictionary = s.squad[0]
	s.squad = [unit]
	unit.position = Vector3(-12, 0, 0)
	unit.visible = [8, 9]
	unit.contacts = [
		{"id": 8, "position": Vector3(-8, 0, 0), "condition": "ready", "in_cover": false},
		{"id": 9, "position": Vector3(-4, 0, 0), "condition": "ready", "in_cover": false}]
	b.decide(s)
	s.remaining -= 0.6
	expect(b.decide(s)[0].fire_target == 9, "Prioritise a soldier taking the objective over a nearer contact")
	unit.contacts[1].blocked = true
	expect(b.decide(s)[0].fire_target == 8, "A blocked objective target loses priority")
	unit.contacts[1].blocked = false
	expect(b.decide(s)[0].fire_target == 8, "Keep current aim when both scores are close")
	s.safe_covers = [Vector3(-9, 0, 0), Vector3(-15, 0, 0)]
	expect(b.decide(s)[0].move_target == s.safe_covers[0], "Step toward safe forward cover before becoming pinned")

func check_wings(b, s: Dictionary) -> void:
	const Fighter := preload("res://ai/fighter.gd")
	s.objective = Vector3(4, 0, -7)
	var full: Array = s.squad
	for i in 12:
		if i >= full.size():
			full.append(full[2].duplicate())
		full[i].id = i
		full[i].slot = i
		full[i].weapon = Fighter.LOADOUT[i - 1] if i else 1
	for n in [5, 6]:
		s.squad = full.slice(0, n)
		var wings := [0, 1, 2] if n == 5 else [0, 1, 2, 5]
		for axis: Vector3 in [Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var flank := axis.cross(Vector3.UP)
			for u in s.squad:
				u.attack_axis = axis
				u.position = s.objective + axis * 33 + flank * (2 - u.slot)
			var orders: Dictionary = b.decide(s)
			for pair in [[0, 1], [3, 4], [2, 5]]:
				if pair[1] < n:
					var gap: float = orders[pair[0]].move_target.distance_to(orders[pair[1]].move_target)
					expect(gap >= 2.5 and gap <= 5, "Buddy spacing %.2f m" % gap)
			for i in [3, 4]:
				var depth: float = (orders[i].move_target - s.objective).dot(axis)
				expect(depth >= 18 and depth <= 25, "Base of fire stages behind the wings")
			for i in wings:
				var side := 1 if i < 2 else -1
				var wide: Vector3 = orders[i].move_target - s.objective
				var lateral := wide.dot(flank) * side
				expect(lateral >= 9 and lateral <= 12, "Wide approach along each soldier's axis")
				s.squad[i].position = s.objective + axis * 12 + flank * side * 10
			orders = b.decide(s)
			for i in wings:
				var pinch: Vector3 = orders[i].move_target - s.objective
				var lateral := pinch.dot(flank) * (1 if i < 2 else -1)
				expect(lateral >= 5 and lateral <= 6 and pinch.dot(axis) >= 5.79 and pinch.dot(axis) <= 8.21,
					"Close on opposite sides of the objective")
			expect(orders[0].move_target.distance_to(orders[1].move_target) >= 2.5, "Maintain spacing at the inner posts")
	s.squad = full
	full[1].position = s.objective + Vector3.LEFT * 11
	expect(b._approach(s, full[3], "lmg", 12, false).distance_to(s.objective) < 15, "Blind support advances with the lead pair")
	for depth in [33, 12, 6]:
		for u in s.squad:
			u.attack_axis = Vector3.LEFT
			u.position = s.objective + u.attack_axis * depth
		if depth == 6:
			s.remaining = 24.0
		var goals := {}
		# Both halves of the bound must reach distinct posts, including reserves.
		for turn in 2:
			var orders: Dictionary = b.decide(s)
			for u in s.squad:
				var goal: Vector3 = orders[u.id].move_target
				if goal != u.position and (depth != 6 or goal.distance_to(s.objective) <= s.radius):
					goals[goal] = true
			s.remaining -= 1.6
		expect(goals.size() == 12, "Twelve distinct attack posts at depth %d m" % depth)

func check_pressure(b, s: Dictionary) -> void:
	var u: Dictionary = s.squad[1]
	var buddy: Dictionary = s.squad[0]
	s.squad = [buddy, u]
	u.contacts = []
	u.heard_from = u.position + Vector3.LEFT * 9
	u.heard_age = 0.0
	u.kits = 0
	expect(b.decide(s)[1].get("watch_target") == u.heard_from, "Unengaged attacker checks a gunshot")
	var cover: Vector3 = u.position + Vector3.BACK * 2
	s.safe_covers = [cover]
	s.covers = [u.position + Vector3.RIGHT, cover]
	u.suppression = 0.35
	expect(b.decide(s)[1].move_target == cover, "Suppression overrides listening")
	u.suppression = 0.0
	u.suppressed_age = 1.19
	expect(b.decide(s)[1].move_target == cover, "Recent near miss overrides listening")
	u.suppressed_age = INF
	buddy.position = u.position + Vector3.RIGHT * 9.9
	buddy.casualty_age = 2.9
	for condition in ["down", "dead"]:
		buddy.condition = condition
		expect(b.decide(s)[1].move_target == cover, "Nearby casualty prompts cover")
	s.safe_covers = []
	var exposed: Dictionary = b.decide(s)[1]
	expect(exposed.stance == "prone" and exposed.move_target == u.position, "Go prone when exposed")
	buddy.casualty_age = 3.1
	u.heard_age = INF
	expect(b.decide(s)[1].move_target != u.position, "Stale casualty cannot pin the squad")
	buddy.casualty_age = 0.1
	buddy.position = u.position + Vector3.RIGHT * 10.1
	expect(b.decide(s)[1].move_target != u.position, "Distant casualty cannot pin the squad")
	buddy.casualty_age = INF
	u.heard_age = 0.1
	u.position = Vector3(-5, 0, -2)
	s.last_seen_age = {9: 0.5}
	s.last_seen = {9: Vector3.ZERO}
	expect(b.decide(s)[1].get("watch_target") != u.heard_from, "Engaged attacker does not stop to listen")
	s.last_seen_age.clear()
	s.last_seen.clear()
	u.heard_age = INF
	b.decide(s)
	s.remaining = 27.9
	u.position = Vector3(-12, 0, 0)
	u.heard_age = 0.0
	expect(b.decide(s)[1].move_target.distance_to(s.objective) < s.radius, "Late breach ignores noise")

func check_medic(b, s: Dictionary) -> void:
	var medic: Dictionary = s.squad[0]
	var hurt: Dictionary = s.squad[1]
	s.attacking = false
	s.squad = [medic, hurt]
	hurt.condition = "down"
	hurt.position = medic.position + Vector3.RIGHT * 5
	hurt.aid_pos = medic.position + Vector3.RIGHT * 1.21
	s.enemies = [{"id": 7, "position": Vector3.ZERO, "condition": "ready", "in_cover": false}]
	medic.visible = [7]
	b.decide(s)
	s.remaining -= 0.6
	expect(b.decide(s)[0].fire_target == -1, "Travelling medic keeps moving to cover")
	hurt.aid_pos.x -= 0.02
	var waiting: Dictionary = b.decide(s)[0]
	expect(not medic.braced and waiting.stance == "crouch" and waiting.fire_target == 7,
		"Medic guards an unbraced corner until the casualty arrives")
	hurt.position = hurt.aid_pos
	expect(b.decide(s)[0].fire_target == -1, "Medic stops firing to treat the sheltered casualty")

	var nearby := hurt.duplicate()
	nearby.id = 2
	nearby.position = medic.position + Vector3.FORWARD * 0.9
	nearby.aid_pos = nearby.position
	s.squad.append(nearby)
	expect(b.decide(s)[0].move_target == nearby.position, "Prioritise the nearer casualty over squad slot order")
	s.enemies[0].position = nearby.position
	expect(b.decide(s)[0].move_target != nearby.position, "Hold aid while an enemy covers the rendezvous")

func check_breach(b, s: Dictionary) -> void:
	var u: Dictionary = s.squad[1]
	u.merge({"smokes": 1, "smoke_cd": 0.0, "reloading": false, "attack_axis": Vector3.LEFT})
	var smoke = b.decide(s)[1].get("smoke_target")
	expect(smoke is Vector3 and smoke.distance_to(u.position) <= 18, "Screen the approach before closing")
	u.smokes = 0
	u.position = Vector3(-12, 0, 0)
	expect(b.decide(s)[1].move_target.length() > s.radius, "Keep the crossfire angle until the smoke blooms")
	s.smokes = [{"position": Vector3(-7, 0, 0), "radius": 4.5, "remaining": 11.0}]
	expect(b.decide(s)[1].move_target.length() <= s.radius, "Advance under active smoke")
	s.squad[0].condition = "down"
	s.squad[0].casualty_age = 4.0
	expect(not b._breach(s, u), "Cover a nearby evacuation before breaking through smoke")
	s.squad[0].condition = "ready"
	s.squad[0].casualty_age = INF
	expect(b._breach(s, u), "Resume the breach when the buddy is rescued")
	s.smokes[0].position = Vector3(-15, 0, 0)
	expect(b.decide(s)[1].move_target.length() > s.radius, "Smoke behind the pair cannot screen a breach")
	s.smokes[0].position = Vector3(-8, 0, 6)
	expect(b.decide(s)[1].move_target.length() > s.radius, "Smoke on a different lane does not screen this advance")
	var mirror := s.duplicate(true)
	mirror.lookout_pos = Vector3.ZERO
	var mg: Dictionary = mirror.squad[3]
	mg.position = Vector3(-11.2, 0, 2.5)
	mg.visible = [8]
	mg.contacts = [{"id": 8, "position": Vector3(5, 0, -6), "condition": "ready", "in_cover": false}]
	b.decide(mirror)
	mirror.remaining -= 0.6
	var cover: Dictionary = b.decide(mirror)[3]
	expect(cover.stance == "prone" and cover.fire_target == 8, "Mirror gunner fires on a clear lane while smoke screens the advance")
	s.smokes.clear()
	u.position = Vector3(-8, 0, 0)
	u.contacts = [{"id": 9, "position": s.objective, "condition": "ready", "in_cover": true, "suppression": 0.0}]
	u.visible = [9]
	u.flashes = 1
	expect(b.decide(s)[1].get("flash_target") == null, "No instant flash on first sight")
	s.remaining -= 1.0
	var prep: Dictionary = b.decide(s)[1]
	expect(prep.get("flash_target") == s.objective and prep.get("throw_target") == null and prep.get("smoke_target") == null,
		"Breacher flashes a dug-in defender without throwing two items")
	u.grenade_cd = 0.5
	u.position.x = -13.5
	expect(b.decide(s)[1].get("flash_target") == s.objective, "Flash reaches 13.5 m during frag cooldown")
	u.flash_cd = 0.5
	expect(b.decide(s)[1].get("flash_target") == null, "Flash respects its own cooldown")
	u.flash_cd = 0.0
	s.last_seen = {9: s.objective}
	s.last_seen_age = {9: 2.49}
	u.visible = []
	prep = b.decide(s)[1]
	expect(prep.get("flash_target") == s.objective and prep.fire_target == -1 and prep.throw_target == null,
		"Recent shared cover permits a flash, never a blind shot or frag")
	s.last_seen_age[9] = 2.5
	expect(b.decide(s)[1].get("flash_target") == null, "Expired cover report cannot prompt a flash")
	u.visible = [9]
	u.flashes = 0
	u.position.x = -12
	u.contacts[0].suppression = 0.8
	expect(b.decide(s)[1].move_target.length() <= s.radius, "Push a suppressed defender")
	u.contacts[0].suppression = 0
	u.contacts[0].condition = "stun"
	expect(b.decide(s)[1].move_target.length() <= s.radius, "Push a stunned defender")

func check_awareness(b, s: Dictionary) -> void:
	s.attacking = false
	s.alarm = true
	s.alarm_pos = Vector3(-3, 0, 2)
	s.alarm_age = 1.8
	s.attack_axis = Vector3.LEFT
	s.lookout_pos = Vector3(0, 3.8, -10)
	s.ruin_pos = Vector3(9, 1.6, -1)
	var noise := Vector3(-30, 1, -1)
	s.last_seen = {9: Vector3(-30, 0, -1)}
	s.last_seen_age = {9: 0.2}
	for u in s.squad:
		u.contacts = []
		u.facing = Vector3.RIGHT
		u.heard_age = 0.0
		u.heard_from = noise
		u.is_lookout = u.id == 4
	var orders: Dictionary = b.decide(s)
	expect(orders[4].move_target == s.lookout_pos and orders[3].move_target == s.ruin_pos, "A sound cannot stop soldiers heading for their posts")
	expect(orders[4].watch_target == s.alarm_pos and orders[3].watch_target == s.alarm_pos,
		"Both high posts face the report without leaving the western wall")
	expect(s.squad.slice(0, 3).all(func(u):
		var intent: Dictionary = orders[u.id]
		return intent.move_target == u.position and intent.stance == "crouch" and intent.get("watch_target") == noise and intent.throw_target == null
	), "Even after alarm, listen without throwing at a report")
	s.remaining -= 1.2
	orders = b.decide(s)
	expect(orders[1].move_target.x < -20 and orders[1].move_target.y == 0 and s.squad.slice(0, 3).filter(
		func(u): return orders[u.id].move_target != u.position).size() == 1, "One nearby scout investigates despite repeated shots")
	s.remaining -= 1.2
	orders = b.decide(s)
	expect(orders[1].move_target.x > -20, "Sustained noise cannot freeze an advance")
	expect(orders.values().all(func(intent): return intent.throw_target == null), "No grenades from a squad report alone")
	expect(orders[0].move_target != orders[1].move_target and orders[1].move_target != orders[2].move_target
		and orders[0].move_target.x < 0, "Defenders spread across the reported sector")
	s.alarm_age = 8.1
	s.squad[4].position = s.lookout_pos
	var west: Dictionary = b.decide(s)[4]
	s.remaining -= 3.4
	expect(west.move_target == s.lookout_pos and b.decide(s)[4].watch_target == west.watch_target,
		"Lookout stops to observe after a stale alarm")
	s.remaining -= 1.0
	var north: Dictionary = b.decide(s)[4]
	s.remaining -= 4.2
	var south: Dictionary = b.decide(s)[4]
	expect(north.move_target.z < west.move_target.z and north.watch_target.z < west.watch_target.z
		and south.move_target.z > west.move_target.z and south.watch_target.z > west.watch_target.z, "Lookout walks and changes sector")
	var enemy := {"id": 9, "position": Vector3(7, 0, -14), "condition": "ready", "in_cover": false}
	for soldier in s.squad.slice(3):
		soldier.contacts = [enemy]
		soldier.visible = [9]
	orders = b.decide(s)
	expect(orders[3].watch_target == enemy.position and orders[4].watch_target == enemy.position
		and orders[4].move_target == s.squad[4].position, "Personal contact interrupts patrol and overrides the report")
	var rifle: Dictionary = s.squad[0]
	s.squad = [rifle]
	rifle.contacts = [{"position": rifle.position + Vector3.LEFT * 3, "id": 9, "condition": "ready", "in_cover": false}]
	rifle.visible = [9]
	var reaction: Dictionary = b.decide(s)[0]
	expect(reaction.fire_target == -1 and reaction.delay >= 0.45 and reaction.delay <= 0.80, "Startled by a rear contact")
	s.remaining -= 0.8
	rifle.facing = Vector3.LEFT
	expect(b.decide(s)[0].fire_target == 9 and s.enemies.is_empty(), "Can return fire before relay")
	rifle.contacts[0].id = 10
	rifle.contacts[0].position = rifle.position + Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(59)) * 3
	rifle.visible = [10]
	expect(b.decide(s)[0].fire_target == 10, "An alerted soldier can switch directly at 59 degrees")
	rifle.visible = []
	b.decide(s)
	rifle.contacts[0].position = rifle.position + Vector3.LEFT.rotated(Vector3.UP, deg_to_rad(61)) * 3
	rifle.visible = [10]
	expect(b.decide(s)[0].fire_target == -1, "Reacquiring a flanker at 61 degrees still takes time")

func check_arsenal(s: Dictionary) -> void:
	s.enemies = [{"id": 7, "position": Vector3(2, 0, 0), "in_cover": false, "condition": "ready"}]
	s.last_seen_age = {7: 0.0}
	var soldier: Dictionary = s.squad[0]
	s.squad.clear()
	for i in 7:
		var u := soldier.duplicate()
		u.id = i
		u.slot = i
		u.weapon = i
		u.position = Vector3(-15, 0, i - 3)
		u.visible = [7]
		u.grenades = 0
		s.squad.append(u)
	var b := Brain.new()
	s.squad[5].braced = false
	var orders: Dictionary = b.decide(s)
	for i in [0, 1, 4]:
		expect(orders[i].move_target == s.squad[i].position, "Rifles hold at mid range")
	var first := orders
	expect(orders[5].stance == "prone", "Unsupported MG 34 goes prone")
	s.squad[5].braced = true
	s.remaining -= 0.6
	orders = b.decide(s)
	expect(orders[5].peek and orders[5].stance == "crouch", "Supported MG 34 uses overwatch")
	expect(orders[3].fire_target == -1 and orders[1].fire_target == 7, "Shotgun holds fire where G43 engages")
	s.squad[3].position = Vector3(-10.01, 0, 0)
	var close: Dictionary = b.decide(s)[3]
	expect(close.fire_target == -1, "Shotgun holds fire beyond 12 m")
	s.squad[3].position.x = -10
	expect(b.decide(s)[3].fire_target == 7, "Shotgun fires at 12 m")
	s.squad[3].position.x = -15
	s.remaining -= 1.0
	orders = b.decide(s)
	for i in [2, 3, 6]:
		expect(first[i].stance == "crouch" and (first[i].move_target.x > -15) != (orders[i].move_target.x > -15),
			"SMG, shotgun and pistol alternate low advances with covering their buddy")

func check_cadence(b, s: Dictionary) -> void:
	s.attacking = false
	s.enemies = [{"id": 24, "position": Vector3(-8, 0, 0), "condition": "ready", "in_cover": false}]
	var sample: Dictionary = s.squad[0]
	s.squad = []
	for i in 7:
		var u := sample.duplicate()
		u.id = i
		u.slot = i
		u.weapon = i
		u.position = Vector3(1, 0, 0)
		u.visible = [24]
		u.braced = true
		u.grenades = 0
		u.ammo = 30
		s.squad.append(u)
	var pulls := [[], [], [], [], [], [], []]
	var exposed := true
	for tick in 21:
		s.remaining = 120 - tick * 0.2
		var orders: Dictionary = b.decide(s)
		for u in s.squad:
			var intent: Dictionary = orders[u.id]
			exposed = exposed and intent.peek
			if intent.fire_target == 24:
				pulls[u.id].append(tick)
				u.ammo -= 1
	expect(exposed, "Every weapon maintains overwatch between bursts")
	for slot in [0, 3, 4]:
		var shots: Array = pulls[slot]
		expect(shots.size() >= 2 and shots[1] - shots[0] in range(5, 9), "Single shot followed by observation, slot %d" % slot)
	for slot in [1, 6]:
		var shots: Array = pulls[slot]
		expect(shots.size() >= 4 and shots[1] - shots[0] == 2 and (shots[2] - shots[1] >= 4 or
			(shots[2] - shots[1] == 2 and shots[3] - shots[2] >= 4)), "Two or three paced shots before observing, slot %d" % slot)
	for slot in [2, 5]:
		var shots: Array = pulls[slot]
		expect(shots.size() >= 5 and shots[1] == shots[0] + 1 and shots.any(func(t): return t + 1 not in shots and t + 4 < shots.back()),
			"Automatic bursts have an observation gap, slot %d" % slot)

func check_lmg(s: Dictionary) -> void:
	var u: Dictionary = s.squad[3]
	s.squad = [u]
	u.position = Vector3(-35, 0, 0)
	u.visible = [24]
	u.grenades = 0
	s.safe_covers = [u.position + Vector3.RIGHT * 4.0]
	s.enemies = [{"id": 24, "position": Vector3.ZERO, "condition": "ready", "in_cover": false}]
	var b := Brain.new()
	u.id = 12 # Fastest reaction in a 12v12 match.
	u.ammo = 3
	u.suppression = 0
	u.suppressed_age = INF
	u.weapon = 5
	var opening := []
	var held := true
	for tick in 42:
		s.remaining = 90 - tick * 0.2
		var order: Dictionary = b.decide(s)[u.id]
		held = held and order.stance == "prone" and order.move_target == u.position
		if tick < 11:
			opening.append(order.fire_target == 24)
	expect(opening == [false, true, true, true, true, true, false, false, false, false, true], "MG reacts, sustains first burst, rests and resumes")
	expect(held, "Unsupported MG stays prone on target past maximum dwell")
	s.enemies[0].blocked = true
	var shift: Dictionary = b.decide(s)[u.id]
	expect(shift.move_target != u.position and shift.fire_target == -1, "MG shifts when a rail blocks the prone firing lane")
	s.enemies[0].erase("blocked")
	s.enemies[0].id = 25
	u.visible = [25]
	expect(b.decide(s)[u.id].fire_target == -1, "MG must reacquire a new target")
	s.enemies[0].id = 24
	u.visible = [24]
	u.ammo = 0
	expect(b.decide(s)[u.id].move_target != u.position, "Empty MG leaves its firing position")
	s.remaining = 20
	u.ammo = 3
	u.suppression = 0.5
	u.suppressed_age = 0.1
	for gun in [5, 4]:
		u.weapon = gun
		var late: Dictionary = b.decide(s)[u.id]
		expect(late.move_target.length() < s.radius, "Lone support pushes through moderate suppression on the final rush")
		if gun == 5:
			expect(late.fire_target == -1 and late.stance != "prone", "Advancing MG cannot hip-fire")

func check_roles(s: Dictionary) -> void:
	brain = Brain.new()
	s.remaining = 60
	s.enemies = [{"id": 5, "position": Vector3(7, 0, -2), "in_cover": false, "condition": "ready"}]
	s.last_seen = {5: s.enemies[0].position}
	s.last_seen_age = {5: 0.0}
	for u in s.squad:
		u.braced = true
		u.position = Vector3(-7, 0, -2)
		u.visible = [5]
		u.grenades = 0
	var a := brain.decide(s)
	expect(a[0].peek and a[1].peek and a[4].peek, "All three roles start in cover")
	s.squad[4].motion = 1.0
	s.remaining -= 0.6
	a = brain.decide(s)
	expect(a[4].fire_target == -1 and a[1].fire_target == 5, "Moving sniper passes a poor shot while MP engages")
	s.squad[4].motion = 0.0
	s.remaining -= 0.2
	a = brain.decide(s)
	expect(a[4].fire_target == 5 and a[1].fire_target == -1, "Settled sniper opens fire while MP pauses")
	s.remaining = 58.4
	a = brain.decide(s)
	s.remaining -= 1.6
	var next := brain.decide(s)
	var flanker: Dictionary = next[1] if a[1].move_target == s.squad[1].position else a[1]
	expect(flanker.move_target.z < 0 and flanker.move_target.length() <= s.radius and a[0].peek, "MP flanks on its next bound while the rifle holds")
	s.remaining = 54.8
	a = brain.decide(s)
	s.remaining -= 1.6
	next = brain.decide(s)
	expect(a[0].move_target != next[0].move_target and a[4].move_target == next[4].move_target and a[4].peek, "Rifle moves before the sniper")
	s.remaining = 49.8
	a = brain.decide(s)
	s.remaining -= 1.6
	next = brain.decide(s)
	expect(a[4].peek and next[4].peek and a[4].move_target != next[4].move_target, "Sniper rejoins the advance while keeping watch")
	s.remaining = 25
	s.squad[2].suppression = 0.9
	s.squad[2].suppressed_age = 0.1
	s.squad[2].suppressed_from = Vector3(4, 1, -2)
	s.safe_covers = [Vector3(-6, 0, -2), Vector3(-8, 0, -2)]
	a = brain.decide(s)
	expect(a[2].move_target == s.safe_covers[1], "Late push still shelters away from incoming fire")
	expect(a[3].peek and a[0].move_target.length() <= s.radius, "LMG covers a late rifle advance")
	s.squad[3].braced = false
	s.squad[2].suppression = 0
	s.squad[2].suppressed_age = INF
	expect(brain.decide(s)[3].move_target.length() <= s.radius, "Unbraced MG joins the late assault")
	s.remaining -= 2.0
	expect(brain.decide(s)[0].fire_target == -1, "A fresh encounter requires a new reaction")
