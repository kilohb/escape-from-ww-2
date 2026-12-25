extends SceneTree

var brain := preload("res://ai/brain_astra.gd").new()
var count := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var state := {"squad": [], "enemies": [], "last_seen": {}, "covers": [],
		"attacking": true, "remaining": 90.0, "objective": Vector3.ZERO, "radius": 4.0}
	var team: Array = state.squad
	for i in 5:
		team.append({"id": i, "position": Vector3(-20, 0, i - 2), "condition": "ready",
			"weapon": [0, 1, 0, 3, 2][i], "manual": false, "kits": 1, "ammo": 3,
			"vest": 0, "helmet": 0, "visible": [], "suppression": 0.0})
	var before := state.duplicate(true)
	var a := brain.decide(state)
	expect(state == before and brain.decide(state) == a, "Pure decision")
	expect(a.size() == 5 and a[0].order == "attack", "Attack at spawn")
	state.remaining -= 1.6
	var b := brain.decide(state)
	for i in 5:
		expect((a[i].move_target == team[i].position) != (b[i].move_target == team[i].position), "Alternate bounds")
		team[i].position = Vector3(-8, 0, -5)
	state.remaining = 9.0
	var posts := []
	for intent in brain.decide(state).values():
		expect(intent.move_target.length() < state.radius and intent.move_target not in posts, "Distinct posts after gate")
		posts.append(intent.move_target)
	state.remaining = 60.0
	state.enemies = [{"id": 5, "condition": "ready", "position": Vector3(8, 0, -5)}]
	state.last_seen = {6: Vector3(-7, 0, -5)}
	for i in [0, 1, 3, 4]:
		team[i].visible = [5]
	a = brain.decide(state)
	expect(a[0].fire_target == 5 and a[2].fire_target == -1, "Only individual sight enables fire")
	expect(a[0].move_target == team[0].position and a[1].move_target != team[1].position, "MP closes where Kar holds")
	expect(a[3].stance == "prone" and a[4].move_target == team[4].position, "LMG prone and sniper stops")
	state.covers = [Vector3(-7, 0, -6.5), Vector3(-5, 0, -6.5)]
	team[0].suppression = 0.7
	team[1].suppression = 1.0
	a = brain.decide(state)
	expect(a[0].move_target == state.covers[0] and a[1].move_target == state.covers[1], "Reserve separate cover")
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
	print("BRAIN CHECK  ", count - failures, "/", count, "  failures=", failures)
	quit(1 if failures else 0)
