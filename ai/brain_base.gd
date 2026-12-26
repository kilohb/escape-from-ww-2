extends RefCounted

# One instance per squad per round. Called every 0.2 s with a read-only
# snapshot. Coordinates are world Vector3s (metres, Y up), time in seconds.
# No nodes, physics calls or shared combat state in a brain.
#
# state.squad: own soldiers in slot order, including casualties:
#   id: int (match-wide), slot: int (team index), position: Vector3,
#   manual, is_commander (slot 0), is_lookout, braced (low support), in_cover (crouched on it): bool,
#   grenades, smokes: int, grenade_cd, smoke_cd: float, reloading: bool,
#   attack_axis: Vector3 (this soldier's lane for a split assault).
#   contacts: enemies seen personally, facing: horizontal unit Vector3.
#   heard_from: last enemy gunshot origin within 22 m, heard_age: seconds or INF,
#   condition: ready/down/stun/dead, ammo, kits, vest, helmet: int,
#   weapon: int (index in WeaponData.GUNS), motion, heat: float [0, 1],
#   suppression: float [0, 1], visible: Array of enemy IDs in own sight.
#   suppressed_from: last near-shot origin (Vector3.ZERO if none), suppressed_age: seconds or INF.
# state.enemies: shared contacts with id, position, condition, in_cover (near low cover).
# Both sides share contacts after 1 s of continuous sight or a shot at the target.
# state.alarm: bool, alarm_pos: Vector3 (reported sighting), alarm_age: seconds or INF.
# state.attack_axis: approach for attackers, reported bearing or ZERO for defenders.
# state.lookout_pos, ruin_pos: Vector3 (ZERO on mirror), patrol_points: Array[Vector3].
# state.smokes: Array of active {position: Vector3, radius: float, remaining: float}.
# state.last_seen: enemy ID -> last observed position. Never a fire solution.
# state.last_seen_age: enemy ID -> seconds since the last shared sighting.
# state.covers: Array of known cover positions.
# state.safe_covers: Array[Vector3] screened at crouch height against current or recent threats (3 s).
# state.live_grenades: Array of Vector3 explosion points from touchdown to detonation.
# state.objective: centre, state.radius: float, state.remaining: float,
# state.attacking: bool, state.held: float. Hold a local majority for 15 s within 90 s.
#
# Return a Dictionary keyed by ready AI soldier ID. Each intent has:
#   move_target: Vector3 (own position to stop, preserve the Y of elevated posts)
#   stance: "stand" / "crouch" / "prone"
#   fire_target: int (one of that soldier's visible IDs, or -1 to hold fire)
#   delay: optional float, defer this shot by up to 0.2 s within the decision interval
#   order: "attack" / "defend" / "ambush"
#   throw_target, smoke_target: optional Vector3 or null (one grenade per order)
#   peek: bool (hold exposed overwatch), watch_target: optional Vector3 while idle
# Approach a downed ally standing with fire_target = -1 to give aid.
func decide(_state: Dictionary) -> Dictionary:
	return {}

const Guns := preload("res://weapon_data.gd")
var _focus := {}
var _listening := {}

func _scan(u: Dictionary, time: float) -> Vector3:
	return u.position + Vector3.LEFT.rotated(Vector3.UP, sin(time * 0.8 + u.slot) * 1.35)

func _reaction(u: Dictionary, target: Dictionary, time: float, pace: float, normal: float, timeout: float) -> float:
	if not target:
		if _focus.has(u.id):
			_focus[u.id].id = -1
		return 0
	var f: Dictionary = _focus.get_or_add(u.id, {})
	var fresh: bool = not f or f.seen - time > timeout
	if fresh or f.id != target.id:
		var offset: Vector3 = target.position - u.position
		offset.y = 0
		# A deployed gun has to reacquire when traversing to a different soldier.
		if u.get("facing", offset.normalized()).dot(offset) < offset.length() * 0.5:
			f.at = time - 0.45 - 0.35 * pace
		elif fresh or Guns.GUNS[u.weapon].get("needs_support", false):
			f.at = time - normal
	f.id = target.id
	f.seen = time
	return f.at - time

# One pause per burst. Only the nearest mobile listener leaves their post.
func _listen(ready: Array, time: float, order: String, medics: Dictionary) -> Dictionary:
	var scans := {}
	var scout := {}
	var nearest := INF
	for u in ready:
		if u.get("heard_age", INF) >= 2.2:
			_listening.erase(u.id)
			continue
		var age: float = _listening.get_or_add(u.id, time + u.heard_age) - time
		if age >= 2.2 or u.id in medics or u.contacts.any(func(e): return e.condition == "ready"):
			continue
		scans[u.id] = {"move_target": u.position, "watch_target": u.heard_from, "order": order, "fire_target": -1,
			"stance": "crouch" if age < 1 else "stand", "peek": age >= 1 and u.braced, "throw_target": null}
		if age < 1 or u.position.y > 0 or u.is_lookout or Guns.GUNS[u.weapon].role in ["lmg", "sniper"]:
			continue
		var d: float = u.position.distance_squared_to(u.heard_from)
		if d < nearest:
			nearest = d
			scout = scans[u.id]
	if scout:
		var point: Vector3 = scout.watch_target
		point.y = 0
		scout.move_target = scout.move_target.move_toward(point, 3.0)
	return scans
