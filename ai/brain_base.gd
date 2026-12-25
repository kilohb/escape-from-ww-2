extends RefCounted

# One instance per squad per round. Called every 0.2 s with a read-only
# snapshot. Coordinates are world Vector3s (metres, Y up), time in seconds.
# No nodes, physics calls or shared combat state in a brain.
#
# state.squad: own soldiers in slot order, including casualties:
#   id: int (0–4 attacking, 5–9 defending), position, manual: bool,
#   condition: ready/down/stun/dead, ammo, kits, vest, helmet: int,
#   weapon: int (index in WeaponData.GUNS),
#   suppression: float [0, 1], visible: Array of enemy IDs in own sight.
# state.enemies: squad contacts, each with id, position and condition.
# state.last_seen: enemy ID -> last observed position. Never a fire solution.
# state.covers: Array of known cover positions.
# state.objective: centre, state.radius: float, state.remaining: float,
# state.attacking: bool. Attackers need a local majority for 3 s within 90 s.
#
# Return a Dictionary keyed by ready AI soldier ID. Each intent has:
#   move_target: Vector3 (own position to stop)
#   stance: "stand" / "crouch" / "prone"
#   fire_target: int (one of that soldier's visible IDs, or -1 to hold fire)
#   order: "attack" / "defend" / "ambush"
# Approach a downed ally standing with fire_target = -1 to give aid.
func decide(_state: Dictionary) -> Dictionary:
	return {}
