extends SceneTree

# Standalone measurement. No changes to damage, RNG or hitboxes in the game.
# Count a contact before equipment reacts, so a target can be reused unchanged.
class Target extends "res://field_unit.gd":
	var contacts := 0
	var heads := 0

	func hit(head: bool, _credit: bool, _silent_kill := false, _armor_power := 1.0, _heavy := false,
			_ai_shot := false, _origin: Vector3 = position) -> String:
		contacts += 1
		heads += int(head)
		return ""

class RangeProbe extends "res://range.gd":
	var traces := 0

	func _tracer(_start: Vector3, _ends: PackedVector3Array, _warm := false, _show_muzzle := true) -> void:
		traces += 1

	func _sparks(_point: Vector3, _scored: bool) -> void:
		pass

	func _impact(_point: Vector3) -> void:
		pass

const N := 1000
const SEED := 1939
var game := RangeProbe.new()
var field := preload("res://field.gd").new()
var player := Target.new()
var guard := Target.new()
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func prepare() -> void:
	game.start_in_field = false
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.sounds.process_mode = Node.PROCESS_MODE_DISABLED
	game.set_process_input(false)
	game.props.enable_targets(false)
	game.add_child(field)
	field.add_child(field.thrower)
	game.field = field
	field.game = game
	field.me = player
	field.add_child(player)
	player.setup("player", 1, game.avatar)
	field.add_child(guard)
	guard.setup("enemy", 1)
	guard.alert = true
	field.units.append(guard)

func run() -> void:
	prepare()
	print("scenario,shooter,aim,shots,contacts,heads")
	for distance in [4, 8, 12, -4, -8, -12, 0]:
		var label := "right_%dm" % distance
		# Two clear lanes on different screen axes, then the sentry behind the sandbags.
		if distance > 0:
			game.player.position = Vector3(-6, 0, -8)
			guard.position = game.player.position + Vector3.RIGHT * distance
			guard.avatar.rotation.y = PI / 2
		elif distance < 0:
			label = "up_%dm" % -distance
			game.player.position = Vector3(9, 0, 5.5)
			guard.position = game.player.position + Vector3.BACK * distance
			guard.avatar.rotation.y = PI / 2
		else:
			label = "spawn"
			game.player.position = game.SPAWN
			guard.position = Vector3(2.9, 0, -4.4)
			guard.avatar.rotation.y = -PI / 2
		player.position = game.player.position
		# Measure the normal gun with the camera already looking down the lane.
		game.pointer_seen = true
		var lane := guard.position - player.position
		game.mouse = root.get_visible_rect().size * (Vector2(0.5, 0.5) + Vector2(lane.x, lane.z).normalized() * 0.25)
		game._move_camera(1.0)
		field._pose(guard, 0.0)
		await physics_frame
		field.difficulty = 1
		for weapon in [0, 2]:
			game.weapon = weapon
			var gun := "Kar98k" if weapon == 0 else "MP40"
			_sample_player(label, gun, "head", guard.avatar.head_center(), 0.0)
			_sample_player(label, gun, "body", guard.avatar.body_center(), 0.0)
			if weapon == 2:
				_sample_player(label, gun, "head_max_heat", guard.avatar.head_center(), 1.0)
		# Use the normal alert routine, including its own aim selection and hit roll.
		guard.avatar.rotation.y = atan2(guard.position.x - player.position.x, guard.position.z - player.position.z)
		game.kick = 0
		game._aim_at_cursor(0.0)
		player.sync_pose()
		await physics_frame
		for difficulty in 3:
			field.difficulty = difficulty
			_reset_counts(player)
			for i in N:
				guard.fire_delay = 0
				field._guard(guard)
			_report(label, "AI_" + ["easy", "normal", "hard"][difficulty], "auto", player)
	print("ACCURACY PROBE  N=", N, " seed=", SEED, " failures=", failures)
	quit(0 if failures == 0 else 1)

func _sample_player(label: String, gun: String, aim: String, point: Vector3, heat: float) -> void:
	game.mouse = game.camera.unproject_position(point)
	game.kick = 0
	game.heat = heat
	game._aim_at_cursor(0.0)
	if not game.get_viewport().get_visible_rect().has_point(game.mouse):
		push_error("Target outside camera: " + label)
		failures += 1
	if aim == "head" and game.weapon == 0:
		var offset: float = (point - game.origin).cross(game.aim_dir).length()
		print("# ", label, " aim_depth_error_m=%.4f unspread_line_to_head_center_m=%.4f head_radius_m=%.4f" % [
			game.aim.distance_to(point), offset, guard._head.shape.radius])
	_reset_counts(guard)
	for i in N:
		game.ammo[game.weapon] = 1
		game.heat = heat
		game.kick = 0
		game.fire()
	_report(label, gun, aim, guard)

func _reset_counts(subject: Target) -> void:
	game.rng.seed = SEED
	game.shots = 0
	game.traces = 0
	subject.contacts = 0
	subject.heads = 0

func _report(label: String, shooter: String, aim: String, subject: Target) -> void:
	# Count trigger pulls, independent of pellet count or tracer colour.
	var rounds: int = game.traces if subject == player else game.shots
	print("%s,%s,%s,%d,%d,%d" % [label, shooter, aim, rounds, subject.contacts, subject.heads])
	if rounds != N or subject.heads > subject.contacts or subject.contacts > N or subject.contacts == 0:
		push_error("Invalid sample " + label + "/" + shooter + "/" + aim)
		failures += 1
