extends NavigationAgent3D

const Soldier := preload("res://field_unit.gd")
const Climb := preload("res://field_climb.gd")
var climb: Climb
@onready var unit: Soldier = get_parent()
var stalls := 0
var terrain: Node3D
var _anchor := Vector3.ZERO
var _idle := 0.0
var _moving := false
var _goal := Vector3.INF


func _ready() -> void:
	radius = 0.44
	neighbor_distance = 4.0
	path_desired_distance = 0.36
	target_desired_distance = 0.42
	path_max_distance = 1.2
	avoidance_enabled = true
	velocity_computed.connect(_move)


func steer(target: Vector3, speed: float) -> void:
	var p := unit.global_position
	_moving = false
	avoidance_enabled = unit.condition == "ready" and not climb
	# Each small upper floor has one doorway and no interior obstacles.
	# Navigate to its foot on the baked mesh, then use the player's crossing.
	if not climb and terrain and p.y != target.y:
		var height := p.y if p.y > 0 else target.y
		target = Climb.entrance(terrain, height, p.y > 0)
		if speed > 0 and avoidance_enabled and p.distance_to(target) < 0.58:
			climb = Climb.new(terrain, p, height)
			if climb.blocked(unit):
				climb = null
	if climb:
		avoidance_enabled = false
		_goal = Vector3.INF
		_idle = 0
		if climb.advance(unit, unit.avatar, get_physics_process_delta_time(), true, unit.condition == "ready"):
			climb = null
		return
	var crawl := unit.condition == "down" and unit.grace <= 0 and p.y == target.y
	var tasked := speed > 0 and (avoidance_enabled or crawl) and p.distance_to(target) > target_desired_distance
	avoidance_priority = 0.5 if tasked else 1.0
	# In a queue, avoid immediate collisions instead of anticipating the
	# whole group around the corner. Keep the same physical separation.
	time_horizon_agents = 0.18 if tasked and _idle >= 0.5 else 0.65
	# A guard spawned upstairs also needs a target for avoidance to return motion.
	if tasked and _goal.distance_to(target) > 0.15:
		_goal = target
		target_position = target
	if tasked and p.y > 0:
		_moving = true
		velocity = p.direction_to(target) * speed
	elif tasked:
		var step := get_next_path_position() - p
		step.y = 0
		if not is_navigation_finished():
			_moving = true
			velocity = step.normalized() * speed
	if not _moving:
		velocity = Vector3.ZERO
		unit.velocity = Vector3.ZERO
	elif crawl:
		# Stay out of crowd avoidance so a waiting medic cannot block the casualty.
		unit.velocity = velocity
		Climb.walk(unit)
	if not tasked:
		_goal = Vector3.INF
	# Count an entire jam once. Replan at two seconds, reset on progress or a stop order.
	if not tasked or _anchor.distance_to(p) > 0.35:
		_anchor = p
		_idle = 0
	else:
		var dt := get_physics_process_delta_time()
		_idle += dt
		if _idle >= 2.0 and _idle - dt < 2.0:
			stalls += 1
			target_position = target


func _move(safe: Vector3) -> void:
	if _moving and unit.condition == "ready":
		unit.velocity = safe
		# Tilted hit capsules must not lift a soldier over a teammate.
		Climb.walk(unit)
	_moving = false
