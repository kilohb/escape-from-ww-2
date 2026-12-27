extends "res://ai/brain.gd"

# West approach. Give each soldier a separate destination well inside the ring.
const OFFSETS := [Vector3.ZERO, Vector3(0.34, 0, -0.32), Vector3(0.34, 0, 0.32),
		Vector3(-0.37, 0, -0.28), Vector3(-0.37, 0, 0.28)]
var _routes := {}


func _approach(state: Dictionary, u: Dictionary, _role: String, _ready: int, rush: bool) -> Vector3:
	var route: Array = state.routes[int(u.slot in [2, 4])]
	var pos: Vector3 = u.position
	var goal: Vector3 = state.objective + OFFSETS[u.slot] * state.radius
	var path: Dictionary = _routes.get_or_add(u.id, {"site": state.site, "next": 0, "best": INF})
	if path.site != state.site:
		# Rejoin the new lane ahead of the current position, never via spawn.
		path.site = state.site
		path.next = route.size()
		path.best = INF
		var nearest := pos.distance_to(goal)
		for i in route.size():
			var mark: Vector3 = route[i]
			if mark.x >= pos.x and pos.distance_to(mark) < nearest:
				nearest = pos.distance_to(mark)
				path.next = i
	if rush or state.held > 0 or pos.distance_to(state.objective) <= state.radius:
		path.next = route.size()
	while path.next < route.size():
		var point: Vector3 = route[path.next]
		var distance := pos.distance_to(point)
		if distance < path.best - 0.4:
			path.best = distance
			path.since = state.remaining
		# Let the navigator replan first. A blocked corner must not hold the squad indefinitely.
		if distance > 1.4 and path.since - state.remaining < 4.0:
			return point
		path.next += 1
		path.best = INF
	return goal


func _post(state: Dictionary, slot: int, _order: String) -> Vector3:
	return state.posts[slot]


func _mirror_post(state: Dictionary, u: Dictionary) -> Vector3:
	# Keep the new assignment even while the other side has capture progress.
	return Vector3.INF if state.attacking else state.posts[u.slot]


func decide(state: Dictionary) -> Dictionary:
	var orders := super.decide(state)
	if not state.attacking:
		for u in state.squad:
			var order: Dictionary = orders.get(u.id, {})
			# Preserve live targets and turns towards gunfire.
			if u.contacts.is_empty() and order.get("watch_target") == state.objective:
				order.watch_target = u.position + Vector3.LEFT * 10.0
	return orders
