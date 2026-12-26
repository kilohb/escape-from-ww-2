extends NavigationAgent3D

const Soldier := preload("res://field_unit.gd")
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
	time_horizon_agents = 0.65
	path_desired_distance = 0.36
	target_desired_distance = 0.42
	path_max_distance = 1.2
	avoidance_enabled = true
	velocity_computed.connect(_move)


func steer(target: Vector3, speed: float) -> void:
	var p := unit.global_position
	# The navigation plane continues under the raised timber steps.
	if terrain:
		path_desired_distance = 0.36 + p.y
		path_max_distance = 1.2 + p.y
		p.y = 0
		target.y = 0
	_moving = false
	avoidance_enabled = unit.condition == "ready"
	var tasked := speed > 0 and avoidance_enabled and p.distance_to(target) > target_desired_distance
	avoidance_priority = 0.5 if tasked else 1.0
	if tasked:
		if _goal.distance_to(target) > 0.15:
			_goal = target
			target_position = target
		var step := get_next_path_position() - p
		step.y = 0
		if not is_navigation_finished():
			_moving = true
			velocity = step.normalized() * speed
	if not _moving:
		velocity = Vector3.ZERO
		unit.velocity = Vector3.ZERO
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
		unit.move_and_slide()
		# Tilted hit capsules must not lift a soldier over a teammate.
		unit.position.y = terrain.elevation(unit.position) if terrain else 0.0
	_moving = false
