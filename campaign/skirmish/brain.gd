extends "res://ai/brain.gd"

# Retain the infantry brain's reactions, rescue, grenades, peek and bounding.
# The squad supplies surveyed waypoints and separate firing sectors.
var committed := {}


func decide(state: Dictionary) -> Dictionary:
	committed.clear()
	return super.decide(state)


func _order(state: Dictionary, recent: bool) -> String:
	# Only known enemies contribute to the squad's estimate of control.
	var inside := func(u): return u.inside
	var margin: int = state.squad.filter(inside).size() - state.enemies.filter(inside).size()
	if margin < 0 or (state.attacking and margin == 0):
		return "attack"
	return "ambush" if margin > 0 and state.enemies.is_empty() and recent else "defend"


func _approach(_state: Dictionary, u: Dictionary, _role: String, _ready: int, _rush: bool) -> Vector3:
	return u.goal


func _mirror_post(_state: Dictionary, _u: Dictionary) -> Vector3:
	return Vector3.INF


func _post(state: Dictionary, slot: int, _order_name: String) -> Vector3:
	return state.squad[slot].goal


func _pick_target(u: Dictionary, _state: Dictionary) -> Dictionary:
	var best := {}
	var best_score := INF
	var sticky: int = _focus.get(u.id, {}).get("id", -1)
	for e in u.contacts:
		if e.condition != "ready" or e.get("blocked", false):
			continue
		var distance: float = u.position.distance_to(e.position)
		var score := distance - (3.0 if e.id == sticky else 0.0)
		if e.inside:
			score -= 5.0
		var counter: bool = u.suppressed_age < 1.2 and u.suppressed_from.distance_squared_to(e.position) < 6.25
		if distance > 8 and not counter and committed.get(e.id, 0) >= 2:
			score += 8.0
		if score < best_score:
			best_score = score
			best = e
	return best


func _prepare(state: Dictionary, u: Dictionary, target: Dictionary, elapsed: float, intent: Dictionary, volley: bool) -> bool:
	var launched := super._prepare(state,u,target,elapsed,intent,volley)
	# Count direct fire only, after reaction delay, weapon and throw decisions.
	if intent.fire_target >= 0 and launched == volley:
		committed[intent.fire_target] = committed.get(intent.fire_target,0) + 1
	return launched
