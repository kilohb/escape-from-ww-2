extends SceneTree

# godot --headless --fixed-fps 60 --script res://tests/ai_arena.gd -- --brain_a=astra --brain_b=astra --matches=4
const Battle := preload("res://ai/battle.gd")
const Brain := preload("res://ai/brain_base.gd")
var options := {"map": "village", "brain_a": "astra", "brain_b": "astra", "matches": "2", "seed": "1939", "csv": "user://ai_arena.csv"}

func _initialize() -> void:
	run.call_deferred()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func _brain(name: String) -> Script:
	var key := name.get_file().get_basename().trim_prefix("brain_")
	var path := "res://ai/brain_%s.gd" % key
	if not key.is_valid_identifier() or key == "base" or not ResourceLoader.exists(path):
		return null
	var script := load(path) as Script
	if not script or not script.can_instantiate() or not script.new() is Brain:
		return null
	return script

func run() -> void:
	var formation := Battle.formation_options(OS.get_cmdline_user_args())
	if formation.is_empty():
		return _fail("Expected --approach=random|west|north|south|split --attack=1..12 --defend=1..12 --attack_commander=0..6 --defend_commander=0..6")
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		if pair[0] in formation:
			continue
		if pair.size() != 2 or pair[0] not in options:
			return _fail("Expected --map=village|mirror --brain_a=astra --brain_b=astra --matches=2 --seed=1939 --csv=user://ai_arena.csv")
		options[pair[0]] = pair[1]
	if not options.matches.is_valid_int() or int(options.matches) < 1 or not options.seed.is_valid_int():
		return _fail("Expected a positive match count and an integer seed.")
	if options.map not in ["village", "mirror"]:
		return _fail("Expected --map=village or --map=mirror.")
	var scripts := [_brain(options.brain_a), _brain(options.brain_b)]
	if null in scripts:
		return _fail("Both brains must exist under ai/brain_NAME.gd and extend brain_base.gd.")
	var file := FileAccess.open(options.csv, FileAccess.WRITE)
	if not file:
		return _fail("Cannot open CSV: " + options.csv)
	file.store_csv_line(["match", "seed", "brain_a", "brain_b", "attacker", "winner", "breakthrough",
		"seconds", "first_fire_s", "deaths_a", "deaths_b", "down_a", "down_b", "stalls_a", "stalls_b",
		"shots_a", "shots_b", "rescues", "attack", "defend", "attack_commander", "defend_commander", "throws", "peek_shots", "map", "approach", "smokes", "alarm", "flashes", "dives"])
	var map := preload("res://ai/mirror_map.gd").new() if options.map == "mirror" else Battle.Village.new()
	root.add_child(map)
	await physics_frame
	await physics_frame
	var wins := [0, 0]
	var attacks := [0, 0]
	var breaches := [0, 0]
	var deaths := 0
	var stalls := 0
	var first := 0.0
	var contacts := 0
	var n := int(options.matches)
	for index in n:
		var side := index % 2
		var match_seed := int(options.seed) + (index >> 1)
		var game := Battle.new()
		root.add_child(game)
		game.start(map, [scripts[side].new(), scripts[1 - side].new()], match_seed, null, formation)
		if game.fighters.size() != formation.attack + formation.defend:
			return _fail("Unexpected number of deployed soldiers.")
		for tick in ceili((Battle.LIMIT + 1) * Engine.physics_ticks_per_second):
			await physics_frame
			if game.winner >= 0:
				break
		if game.winner < 0:
			return _fail("Battle exceeded time limit.")
		var winner := (side + game.winner) % 2
		wins[winner] += 1
		attacks[side] += 1
		breaches[side] += int(winner == side)
		var dead := [0, 0]
		var down := [0, 0]
		var stuck := [0, 0]
		var shots := [0, 0]
		for u in game.fighters:
			var team := (side + u.side) % 2
			dead[team] += int(u.condition == "dead")
			down[team] += int(u.condition == "down")
			stuck[team] += u.nav.stalls
			shots[team] += u.shots
		deaths += dead[0] + dead[1]
		stalls += stuck[0] + stuck[1]
		if game.first_fire >= 0:
			first += game.first_fire
			contacts += 1
		var row := [index + 1, match_seed, options.brain_a, options.brain_b, "AB"[side], "AB"[winner],
			int(winner == side), "%.2f" % (Battle.LIMIT - game.remaining),
			"%.2f" % game.first_fire if game.first_fire >= 0 else ""]
		row.append_array(dead + down + stuck + shots + [game.rescues, formation.attack, formation.defend,
			formation.attack_commander, formation.defend_commander, game.throws, game.peek_rounds, options.map,
			map.approach if options.map == "village" else "", game.smoke_throws, int(game.alarm), game.flash_throws, game.dives])
		file.store_csv_line(PackedStringArray(row))
		print("MATCH ", row)
		game.queue_free()
		await process_frame
	file.close()
	for side in 2:
		var rate := "%.1f%%" % (100.0 * breaches[side] / attacks[side]) if attacks[side] else "n/a"
		print("%s %s wins=%d/%d (%.1f%%) breakthrough=%s" % ["AB"[side],
			scripts[side].resource_path.get_file(), wins[side], n, 100.0 * wins[side] / n, rate])
	var average := "%.2fs" % (first / contacts) if contacts else "n/a"
	print("ARENA matches=%d breakthrough=%.1f%% first_fire=%s (%d contacts) deaths=%.2f stalls=%d csv=%s" %
		[n, 100.0 * (breaches[0] + breaches[1]) / n, average, contacts, float(deaths) / n, stalls,
		ProjectSettings.globalize_path(options.csv)])
	quit()
