extends RefCounted

# Slot order matches the training inventory. Percentages are for a clear,
# stationary first shot. The range cutoff also applies to difficulty bonuses.
const COOLING := 0.84
const NORMAL_SIGHT := 45.0
const METRES := [5, 10, 20, 30, 45, 60, 80]
# Stance multipliers in order: standing, crouched, prone, braced.
const GUNS := [
	{
		"name": "Kar 98k", "rate": 0.65, "mag": 5, "reserve": 30, "reload": 1.6,
		"speed": 0.95, "stance": [1.0, 1.09, 1.12, 1.12],
		"sight_range": NORMAL_SIGHT,
		"settle": 0.40, "max_range": 52.0, "armor_power": 1.0, "automatic": false,
		"damage": 100, "head_damage": 150, "heat": 0.29, "motion_loss": 0.60,
		"accuracy": [85, 80, 62, 42, 18, 0],
		"rise": 15.0, "spread": 0.026, "aimed": 0.0165, "moving": 0.067, "hot": 0.048,
	},
	{
		"name": "MP 40", "rate": 0.10, "mag": 30, "reserve": 90, "reload": 1.8,
		"speed": 0.97, "stance": [1.0, 1.04, 0.97, 1.04],
		"sight_range": NORMAL_SIGHT,
		"settle": 0.15, "max_range": 30.0, "armor_power": 1.0, "automatic": true,
		"damage": 34, "head_damage": 105, "heat": 0.16, "heat_loss": 0.35, "motion_loss": 0.25,
		"accuracy": [68, 45, 12, 2, 0],
		"rise": 9.0, "spread": 0.030, "aimed": 0.024, "moving": 0.009, "hot": 0.085, "far_spread": 0.039,
	},
	{
		"name": "Kar 98k 狙擊版", "rate": 0.95, "mag": 5, "reserve": 20, "reload": 2.2,
		"speed": 0.95, "stance": [1.0, 1.05, 1.16, 1.16],
		"sight_range": 80.0,
		"settle": 0.70, "max_range": 85.0, "armor_power": 2.0, "automatic": false,
		"heavy": true, "damage": 150, "head_damage": 180, "heat": 0.29, "motion_loss": 0.90,
		"accuracy": [55, 65, 72, 82, 75, 62, 42],
		"rise": 22.0, "spread": 0.043, "aimed": 0.0088, "moving": 0.115, "hot": 0.057, "scope": true,
	},
	{
		"name": "LMG 原型", "rate": 0.095, "mag": 60, "reserve": 120, "reload": 3.6,
		"speed": 0.85, "stance": [1.0, 1.0, 1.0, 1.0],
		"sight_range": NORMAL_SIGHT, "needs_support": true, "suppression": 2.0,
		"settle": 0.75, "prone_settle": 0.50, "max_range": 55.0,
		"armor_power": 1.0, "automatic": true, "damage": 65, "head_damage": 125,
		"heat": 0.11, "motion_loss": 0.75, "accuracy": [16, 16, 8, 5, 2, 0],
		"prone_accuracy": [26, 26, 16, 11, 6, 0],
		"rise": 15.0, "spread": 0.046, "aimed": 0.036, "moving": 0.075, "hot": 0.060, "prone_spread": 0.5,
	},
]

static var _support := PhysicsShapeQueryParameters3D.new()

static func _static_init() -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = 1.2
	_support.shape = sphere
	_support.collision_mask = 1

static func braced(unit: Node3D) -> bool:
	_support.transform = Transform3D(Basis.IDENTITY, unit.global_position + Vector3.UP * 0.8)
	for hit in unit.get_world_3d().direct_space_state.intersect_shape(_support):
		if hit.collider.is_in_group("vault_fence"):
			return true
	return false

static func can_fire(slot: int, prone: bool, supported: bool) -> bool:
	return prone or supported or not GUNS[slot].get("needs_support", false)

# Carry the fractional tick across a burst (0.095 s is 5.7 ticks at 60 Hz).
static func cooldown_step(left: float, dt: float) -> float:
	var next := left - dt if left > 0 else 0.0
	return 0.0 if absf(next) < 0.00001 else next

static func settle_time(slot: int, prone: bool) -> float:
	var gun: Dictionary = GUNS[slot]
	return gun.get("prone_settle", gun.settle) if prone else gun.settle

static func chance(slot: int, distance: float, prone: bool, motion: float, heat: float, supported := false, crouched := false) -> float:
	var gun: Dictionary = GUNS[slot]
	if distance > gun.max_range:
		return 0.0
	var curve: Array = gun.get("prone_accuracy", gun.accuracy) if prone or supported else gun.accuracy
	var percent: float = curve[0]
	for i in range(1, curve.size()):
		var t := inverse_lerp(METRES[i - 1], METRES[i], distance)
		percent = lerpf(curve[i - 1], curve[i], clampf(t, 0, 1))
		if t <= 1.0:
			break
	var stance := 2 if prone else (3 if supported else int(crouched))
	percent *= gun.stance[stance]
	# Short bursts retain most accuracy. Sustained fire loses up to 68% by default.
	var heat_loss: float = gun.get("heat_loss", 0.68)
	return percent * 0.01 * (1.0 - motion * gun.motion_loss) * (1.0 - heat_loss * heat * heat)
