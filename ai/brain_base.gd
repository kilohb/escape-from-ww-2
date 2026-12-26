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
#   contacts: personal enemy records before a village alarm, otherwise empty.
#   heard_from: last enemy gunshot origin within 12 m, heard_age: seconds or INF,
#   condition: ready/down/stun/dead, ammo, kits, vest, helmet: int,
#   weapon: int (index in WeaponData.GUNS), motion, heat: float [0, 1],
#   suppression: float [0, 1], visible: Array of enemy IDs in own sight.
#   suppressed_from: last near-shot origin (Vector3.ZERO if none), suppressed_age: seconds or INF.
# state.enemies: shared contacts with id, position, condition, in_cover (near low cover).
# Village defenders use individual contacts until a spotter survives the 1 s relay.
# state.alarm: bool, alarm_pos: Vector3 (reported sighting), alarm_age: seconds or INF.
# state.attack_axis: Vector3 from objective toward main approach, ZERO for unaware defenders.
# state.lookout_pos, ruin_pos: Vector3 (ZERO on mirror), patrol_points: Array[Vector3].
# state.smokes: Array of active {position: Vector3, radius: float, remaining: float}.
# state.last_seen: enemy ID -> last observed position. Never a fire solution.
# state.last_seen_age: enemy ID -> seconds since sighting (0 if in sight).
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
