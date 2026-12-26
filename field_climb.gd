extends RefCounted

# Both entrances face south. Run the same path backwards to descend.
const Village := preload("res://ai/village_map.gd")
const Soldier := preload("res://field_unit.gd")
const STEP_IN := Vector3.FORWARD * 1.40
var low: Vector3
var high: Vector3
var grip: Vector3
var ladder: bool
var phase: float
var _end: float
var _released := false

static func entrance(map: Village, height: float, upstairs: bool) -> Vector3:
	var foot := map.ladder if height == Village.TOWER.y else map.ledge
	return foot + STEP_IN + Vector3.UP * height if upstairs else foot

static func on_deck(point: Vector3) -> bool:
	var d: Vector3
	if point.y == Village.TOWER.y:
		d = (point - Village.TOWER).abs()
		return d.x <= 1.6 and d.z <= 1.6
	if point.y == Village.RUIN.y:
		d = (point - Village.RUIN).abs()
		return d.x <= 2.6 and d.z <= 2.3
	return false

# Rails stop ordinary movement. Keep feet inside the opening until a descent starts.
static func walk(body: CharacterBody3D) -> void:
	var y := body.position.y
	body.move_and_slide()
	body.position.y = y
	if y > 0:
		var tower := y == Village.TOWER.y
		var centre := Village.TOWER if tower else Village.RUIN
		var room := Vector3(1.16, 0, 1.16) if tower else Vector3(2.16, 0, 1.86)
		body.position = body.position.clamp(centre - room, centre + room)

func _init(map: Village, feet: Vector3, height: float) -> void:
	ladder = height == Village.TOWER.y
	phase = float(feet.y > 0)
	_end = 1.0 - phase
	low = entrance(map, height, false)
	high = entrance(map, height, true)
	grip = low + Vector3.FORWARD * 0.50 if ladder else low + Vector3(0, height, -0.65)
	if phase == 0:
		low = feet
	else:
		high = feet

func blocked(body: CharacterBody3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.41
	query.shape = sphere
	query.transform.origin = (high if _end == 1 else low) + Vector3.UP * 0.65
	query.collision_mask = Soldier.NPC | Soldier.PLAYER | Soldier.PRONE
	return not body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func advance(body: CharacterBody3D, avatar, dt: float, held: bool, ready: bool) -> bool:
	if ladder and not held and not _released:
		_released = true
		_end = roundf(phase)
	var seconds := 2.65 if ladder else 0.95
	phase = move_toward(phase, _end, dt / (0.68 if _released else seconds))
	body.velocity = Vector3.ZERO
	if not ready or phase == _end:
		body.position = high if ready and phase >= 0.5 else low
		avatar.climbing = false
		avatar.vault_phase = 0
		return true
	avatar.rotation.y = 0
	avatar.crawling = false
	avatar.climbing = ladder
	avatar.vault_phase = phase
	avatar.vault_grip = grip
	if ladder:
		var rung := grip + Vector3.BACK * 0.4
		rung.y = high.y * clampf((phase - 0.08) / 0.78, 0, 1)
		body.position = low.lerp(rung, smoothstep(0, 0.08, phase)).lerp(high, smoothstep(0.86, 1, phase))
	else:
		var plant := Vector3(grip.x, 0, grip.z + 0.55)
		body.position = low.lerp(plant, smoothstep(0, 0.24, phase)).lerp(high, smoothstep(0.54, 0.94, phase))
		body.position.y = high.y * smoothstep(0.18, 0.63, phase) + 0.15 * sin(PI * phase)
	return false
