extends "res://tests/accuracy_probe.gd"

# Use the real guard shot against an exposed, reusable target on the same lane.
func run() -> void:
	prepare()
	field.difficulty = 1
	player.position = Vector3(-6, 0, -8)
	game.player.position = player.position
	guard.avatar.rotation.y = PI / 2
	print("range,mode,stance,shots,contacts,heads")
	for distance in [3, 5, 8, 12]:
		guard.position = player.position + Vector3.RIGHT * distance
		field._pose(guard, 0.0)
		for side in [false, true]:
			var lane := ("side" if side else "front") + "_%dm" % distance
			game.avatar.rotation.y = 0.0 if side else -PI / 2.0
			for trial in [false, true]:
				game.no_hp = trial
				player.no_hp = trial
				var standing := 0
				for low in [false, true]:
					game.avatar.crawling = low
					game.avatar._time = 0.0
					game.avatar.update_pose(0.75, Vector3.ZERO, false, false, 0.0)
					player.sync_pose()
					await physics_frame
					await physics_frame
					_reset_counts(player)
					for i in N:
						guard.fire_delay = 0
						field._guard(guard)
					_report(lane, "F8" if trial else "HP", "prone" if low else "stand", player)
					if not low:
						standing = player.contacts
					elif player.contacts >= standing or (trial and player.heads > player.contacts * 0.25):
						push_error("Prone guard accuracy or head exposure in " + lane)
						failures += 1
	print("CRAWL PROBE  N=", N, " seed=", SEED, " failures=", failures)
	quit(int(failures > 0))
