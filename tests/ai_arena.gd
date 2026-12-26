extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/ai_arena.gd -- --matches=4
const Battle := preload("res://ai/battle.gd")
var options := {"map": "village", "matches": "2", "seed": "1939", "csv": "user://ai_arena.csv"}

func _initialize() -> void:
	run.call_deferred()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func run() -> void:
	var formation := Battle.formation_options(OS.get_cmdline_user_args())
	if formation.is_empty():
		return _fail("Expected --approach=random|west|north|south|split --attack=1..12 --defend=1..12 --attack_commander=0..6 --defend_commander=0..6")
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		if pair[0] in formation:
			continue
		if pair.size() != 2 or pair[0] not in options:
			return _fail("Expected --map=village|mirror --matches=2 --seed=1939 --csv=user://ai_arena.csv")
		options[pair[0]] = pair[1]
	if not options.matches.is_valid_int() or int(options.matches) < 1 or not options.seed.is_valid_int():
		return _fail("Expected a positive match count and an integer seed.")
	if options.map not in ["village", "mirror"]:
		return _fail("Expected --map=village or --map=mirror.")
	var file := FileAccess.open(options.csv, FileAccess.WRITE)
	if not file:
		return _fail("Cannot open CSV: " + options.csv)
	file.store_csv_line(["match", "seed", "winner", "breakthrough",
		"seconds", "first_fire_s", "deaths_a", "deaths_b", "down_a", "down_b", "stalls_a", "stalls_b",
		"shots_a", "shots_b", "rescues", "attack", "defend", "attack_commander", "defend_commander", "throws", "peek_shots", "map", "approach", "smokes", "alarm", "flashes", "dives"])
	var map := preload("res://ai/mirror_map.gd").new() if options.map == "mirror" else Battle.Village.new()
	root.add_child(map)
	await physics_frame
	await physics_frame
	var breaches := 0
	var deaths := 0
	var stalls := 0
	var first := 0.0
	var contacts := 0
	var n := int(options.matches)
	for index in n:
		var match_seed := int(options.seed) + index
		var game := Battle.new()
		root.add_child(game)
		game.start(map, match_seed, null, formation)
		if game.fighters.size() != formation.attack + formation.defend:
			return _fail("Unexpected number of deployed soldiers.")
		for tick in ceili((Battle.LIMIT + 1) * Engine.physics_ticks_per_second):
			await physics_frame
			if game.winner >= 0:
				break
		if game.winner < 0:
			return _fail("Battle exceeded time limit.")
		breaches += int(game.winner == 0)
		var dead := [0, 0]
		var down := [0, 0]
		var stuck := [0, 0]
		var shots := [0, 0]
		for u in game.fighters:
			var team := u.side
			dead[team] += int(u.condition == "dead")
			down[team] += int(u.condition == "down")
			stuck[team] += u.nav.stalls
			shots[team] += u.shots
		deaths += dead[0] + dead[1]
		stalls += stuck[0] + stuck[1]
		if game.first_fire >= 0:
			first += game.first_fire
			contacts += 1
		var row := [index + 1, match_seed, "attack" if game.winner == 0 else "defend",
			int(game.winner == 0), "%.2f" % (Battle.LIMIT - game.remaining),
			"%.2f" % game.first_fire if game.first_fire >= 0 else ""]
		row.append_array(dead + down + stuck + shots + [game.rescues, formation.attack, formation.defend,
			formation.attack_commander, formation.defend_commander, game.throws, game.peek_rounds, options.map,
			map.approach if options.map == "village" else "", game.smoke_throws, int(game.alarm), game.flash_throws, game.dives])
		file.store_csv_line(PackedStringArray(row))
		print("MATCH ", row)
		game.queue_free()
		await process_frame
	file.close()
	var average := "%.2fs" % (first / contacts) if contacts else "n/a"
	print("ARENA matches=%d breakthrough=%.1f%% first_fire=%s (%d contacts) deaths=%.2f stalls=%d csv=%s" %
		[n, 100.0 * breaches / n, average, contacts, float(deaths) / n, stalls,
		ProjectSettings.globalize_path(options.csv)])
	quit()
