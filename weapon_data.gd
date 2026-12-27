extends RefCounted

# Slot order matches the training inventory. Percentages are for a clear,
# stationary first shot. The range cutoff also applies to difficulty bonuses.
const COOLING := 0.84
const NORMAL_SIGHT := 38.0
const METRES := [5, 10, 20, 30, 45, 60, 80]
# Stance multipliers in order: standing, crouched, prone, braced.
const DEMO_GUNS := [
	{
		"name": "Kar 98k", "role": "rifle", "rate": 0.65, "mag": 5, "reserve": 30, "reload": 1.6,
		"speed": 0.95, "stance": [1.0, 1.09, 1.12, 1.12],
		"sight_range": NORMAL_SIGHT,
		"settle": 0.40, "max_range": 52.0, "armor_power": 1.0, "automatic": false,
		"heavy": true, "heat": 0.29, "motion_loss": 0.60,
		"accuracy": [88, 84, 72, 60, 36, 0],
		"rise": 15.0, "spread": 0.026, "aimed": 0.0165, "moving": 0.067, "hot": 0.048,
	},
	{
		"name": "G43", "role": "semi", "rate": 0.275, "mag": 10, "reserve": 50, "reload": 2.0,
		"speed": 0.96, "stance": [1.0, 1.08, 1.12, 1.12], "sight_range": NORMAL_SIGHT,
		"settle": 0.30, "max_range": 48.0, "armor_power": 1.0, "automatic": false,
		"heat": 0.36, "motion_loss": 0.50, "accuracy": [82, 75, 60, 44, 22, 0],
		"rise": 12.0, "spread": 0.03, "aimed": 0.019, "moving": 0.06, "hot": 0.05,
	},
	{
		"name": "MP 40", "role": "smg", "rate": 0.095, "mag": 32, "reserve": 90, "reload": 1.8,
		"speed": 0.97, "stance": [1.0, 1.04, 0.97, 1.04],
		"sight_range": NORMAL_SIGHT,
		"settle": 0.15, "max_range": 30.0, "armor_power": 1.0, "automatic": true,
		"heat": 0.16, "heat_loss": 0.35, "motion_loss": 0.35,
		"accuracy": [68, 46, 18, 5, 0],
		"rise": 9.0, "spread": 0.030, "aimed": 0.024, "moving": 0.009, "hot": 0.085, "far_spread": 0.039,
	},
	{
		"name": "M1897", "role": "shotgun", "rate": 0.72, "mag": 7, "reserve": 25, "reload": 2.2,
		"speed": 0.96, "stance": [1.0, 1.04, 1.04, 1.06], "sight_range": NORMAL_SIGHT,
		"settle": 0.18, "max_range": 16.0, "armor_power": 1.0, "automatic": false,
		"pellets": 7, "pellet_spread": 0.16,
		"heat": 0.35, "motion_loss": 0.25, "accuracy": [74, 52, 6, 0, 0],
		"rise": 20.0, "spread": 0.024, "aimed": 0.016, "moving": 0.045, "hot": 0.05,
	},
	{
		"name": "Kar 98k 狙擊版", "role": "sniper", "rate": 0.75, "mag": 5, "reserve": 20, "reload": 2.2,
		"speed": 0.95, "stance": [1.0, 1.05, 1.16, 1.16],
		"sight_range": 80.0,
		"settle": 0.65, "max_range": 85.0, "armor_power": 2.0, "automatic": false,
		"heavy": true, "heat": 0.29, "motion_loss": 0.90,
		"accuracy": [82, 84, 86, 88, 80, 66, 46],
		"rise": 22.0, "spread": 0.043, "aimed": 0.0088, "moving": 0.115, "hot": 0.057, "scope": true,
	},
	{
		"name": "MG 34", "role": "lmg", "rate": 0.08, "mag": 50, "reserve": 120, "reload": 3.6,
		"speed": 0.85, "stance": [1.0, 1.0, 1.0, 1.0],
		"sight_range": NORMAL_SIGHT, "needs_support": true, "suppression": 2.0,
		"settle": 0.75, "prone_settle": 0.50, "max_range": 55.0,
		"armor_power": 1.0, "automatic": true,
		"heat": 0.09, "heat_loss": 0.45, "motion_loss": 0.75, "accuracy": [16, 16, 8, 5, 2, 0],
		"prone_accuracy": [48, 44, 32, 22, 12, 0],
		"rise": 15.0, "spread": 0.046, "aimed": 0.036, "moving": 0.075, "hot": 0.060, "prone_spread": 0.5,
	},
	{
		"name": "P08", "role": "pistol", "rate": 0.17, "mag": 8, "reserve": 32, "reload": 1.3,
		"speed": 1.00, "stance": [1.0, 1.04, 1.04, 1.06], "sight_range": NORMAL_SIGHT,
		"settle": 0.10, "max_range": 25.0, "armor_power": 1.0, "automatic": false,
		"heat": 0.24, "motion_loss": 0.15, "accuracy": [74, 54, 22, 5, 0],
		"rise": 8.0, "spread": 0.04, "aimed": 0.023, "moving": 0.035, "hot": 0.055,
	},
]

static var DEMO := OS.has_feature("release_demo") or "--demo" in OS.get_cmdline_user_args() or "--demo" in OS.get_cmdline_args()
const PLAYABLE := 12
static var GUNS: Array = DEMO_GUNS
static var _support := PhysicsShapeQueryParameters3D.new()

static func _catalogue() -> Array:
	var guns := DEMO_GUNS.duplicate(true)
	for i in guns.size():
		var gun: Dictionary = guns[i]
		gun.erase("reserve")
		gun.id = ["kar98k", "g43", "mp40", "m1897", "sniper", "mg34", "p08"][i]
		gun.tier = [0, 1, 1, 1, 2, 1, 0][i]
		gun.rp = [0, 35, 35, 30, 115, 55, 0][i]
		gun.ammo_type = ["medium", "medium", "light", "shotgun", "heavy", "heavy", "light"][i]
	guns[3].layer_cap = 2
	guns[4].merge({"name": "Kar 98k 4×", "rate": 0.8, "reload": 2.3, "speed": 0.92, "settle": 0.7,
		"sight_range": 60.0, "max_range": 62.0, "accuracy": [68,73,81,85,76,60,0]}, true)
	guns.append(guns[0].merged({"id": "lee", "name": "Lee-Enfield No.4", "mag": 10, "rate": 0.72,
		"reload": 2.6, "max_range": 50.0, "accuracy": [85,81,69,55,32,0]}, true))
	guns.append(guns[0].merged({"id": "mosin", "name": "Mosin-Nagant", "rate": 0.67, "reload": 1.55,
		"settle": 0.42, "max_range": 54.0, "accuracy": [86,82,73,63,40,0]}, true))
	guns.append(guns[4].merged({"id": "scout", "name": "Kar 98k 2×", "tier": 1, "rp": 60, "rate": 0.75,
		"reload": 2.2, "speed": 0.94, "stance": [1.0,1.02,1.04,1.02], "sight_range": 50.0, "settle": 0.55,
		"max_range": 52.0, "motion_loss": 0.82, "accuracy": [73,78,80,79,62,23,0]}, true))
	guns.append(guns[2].merged({"id": "sten", "name": "Sten Mk IIS", "tier": 2, "rp": 95, "rate": 0.10,
		"reload": 2.0, "stance": [1.0,1.06,1.11,1.06], "settle": 0.16, "max_range": 24.0, "suppressed": true,
		"heat_loss": 0.38, "motion_loss": 0.30, "accuracy": [64,43,14,2,0]}, true))
	guns.append(guns[1].merged({"id": "stg", "name": "StG 44", "tier": 2, "rp": 125, "rate": 0.132,
		"mag": 30, "reload": 2.4, "speed": 0.95, "stance": [1.0,1.05,0.99,1.05], "settle": 0.28,
		"max_range": 44.0, "automatic": true, "heat": 0.19, "heat_loss": 0.55, "accuracy": [70,59,42,26,10,0]}, true))
	guns.append(guns[4].merged({"id": "g43s", "name": "G43 精密型 6×", "tier": 3, "rp": -1, "rate": 0.55,
		"mag": 10, "reload": 3.0, "speed": 0.86, "stance": [1.0,1.05,1.05,1.05], "sight_range": 80.0,
		"settle": 0.95, "max_range": 82.0, "heat": 0.68, "motion_loss": 0.95, "heat_loss": 0.74,
		"accuracy": [50,59,71,78,73,60,42]}, true))
	return guns

static func _static_init() -> void:
	if not DEMO:
		GUNS = _catalogue()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.2
	_support.shape = sphere
	_support.collision_mask = 1

static func braced(unit: Node3D) -> bool:
	_support.transform = Transform3D(Basis.IDENTITY, unit.global_position + Vector3.UP * 0.8)
	for hit in unit.get_world_3d().direct_space_state.intersect_shape(_support):
		var rail: Node3D = hit.collider
		if rail.is_in_group("vault_fence") and (not rail.is_in_group("high_rail") or absf(rail.global_position.y - unit.global_position.y) < 0.5):
			return true
	return false

static func can_fire(slot: int, prone: bool, supported: bool) -> bool:
	return prone or supported or not GUNS[slot].get("needs_support", false)

# Sample a disc inside the full cone angle, in radians.
static func pellet_offset(gun: Dictionary, rng: RandomNumberGenerator) -> Vector2:
	return Vector2.from_angle(rng.randf() * TAU) * (sqrt(rng.randf()) * gun.pellet_spread * 0.5)

# Carry the fractional tick across a burst (0.095 s is 5.7 ticks at 60 Hz).
static func cooldown_step(left: float, dt: float) -> float:
	var next := left - dt if left > 0 else 0.0
	return 0.0 if absf(next) < 0.00001 else next

static func settle_time(slot: int, prone: bool, supported := false) -> float:
	var gun: Dictionary = GUNS[slot]
	return gun.get("prone_settle", gun.settle) if prone or supported else gun.settle

static func volley_chance(p: float, gun: Dictionary) -> float:
	return 1.0 - pow(1.0 - p, gun.pellets) if gun.has("pellets") else p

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
	return minf(1.0, percent * 0.01 * (1.0 - motion * gun.motion_loss) * (1.0 - heat_loss * heat * heat))
