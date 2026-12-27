extends SceneTree

# Normal difficulty, clear lane, perfectly aligned each shot. Measure the first
# effective contact before armour. Start either on stopping or already settled.
const WeaponData := preload("res://weapon_data.gd")
const N := 10000
const SEED := 1939
const CSV := "res://.godot/ttfh-alpha-03b2.csv"
const DISTANCES := [5, 10, 15, 20, 30, 45, 60]
# Firing interval, magazine, reload, settle, range, armour power, speed, heat and motion loss.
const SPECS := [
	[0.65, 5, 1.6, 0.40, 52.0, 1.0, 0.95, 0.29, 0.60],
	[0.275, 10, 2.0, 0.30, 48.0, 1.0, 0.96, 0.36, 0.50],
	[0.095, 32, 1.8, 0.15, 30.0, 1.0, 0.97, 0.16, 0.35],
	[0.72, 7, 2.2, 0.18, 16.0, 1.0, 0.96, 0.35, 0.25],
	[0.80, 5, 2.3, 0.70, 62.0, 2.0, 0.92, 0.29, 0.90],
	[0.08, 50, 3.6, 0.75, 55.0, 1.0, 0.85, 0.09, 0.75],
	[0.17, 8, 1.3, 0.10, 25.0, 1.0, 1.0, 0.24, 0.15],
	[0.72, 10, 2.6, 0.40, 50.0, 1.0, 0.95, 0.29, 0.60],
	[0.67, 5, 1.55, 0.42, 54.0, 1.0, 0.95, 0.29, 0.60],
	[0.75, 5, 2.2, 0.55, 52.0, 2.0, 0.94, 0.29, 0.82],
	[0.10, 32, 2.0, 0.16, 24.0, 1.0, 0.97, 0.16, 0.30],
	[0.132, 30, 2.4, 0.28, 44.0, 1.0, 0.95, 0.19, 0.50],
]
const ANCHORS := [
	{5: 88, 10: 84, 20: 72, 30: 60, 45: 36, 60: 0},
	{5: 82, 10: 75, 20: 60, 30: 44, 45: 22, 60: 0},
	{5: 68, 10: 46, 20: 18, 30: 5, 45: 0},
	{5: 74, 10: 52, 12: 42.8, 16: 24.4, 20: 0},
	{5: 68, 10: 73, 20: 81, 30: 85, 45: 76, 60: 60, 80: 0},
	{5: 48, 10: 44, 20: 32, 30: 22, 45: 12},
	{5: 74, 10: 54, 20: 22, 30: 0},
	{5: 85, 10: 81, 20: 69, 30: 55, 45: 32, 60: 0},
	{5: 86, 10: 82, 20: 73, 30: 63, 45: 40, 60: 0},
	{5: 73, 10: 78, 20: 80, 30: 79, 45: 62, 50: 49, 60: 0},
	{5: 64, 10: 43, 20: 14, 24: 9.2, 30: 0},
	{5: 70, 10: 59, 20: 42, 30: 26, 45: 0},
]
const STANCES := ["standing", "crouched", "prone", "braced"]
const RATIOS := [
	[1.0, 1.09, 1.12, 1.12], [1.0, 1.08, 1.12, 1.12], [1.0, 1.04, 0.97, 1.04],
	[1.0, 1.04, 1.04, 1.06], [1.0, 1.05, 1.16, 1.16], [0, 0, 1.0, 1.0], [1.0, 1.04, 1.04, 1.06],
	[1.0, 1.09, 1.12, 1.12], [1.0, 1.09, 1.12, 1.12], [1.0, 1.02, 1.04, 1.02],
	[1.0, 1.06, 1.11, 1.06], [1.0, 1.05, 0.99, 1.05],
]
var checks := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var csv := FileAccess.open(CSV, FileAccess.WRITE)
	if not csv:
		push_error("Cannot write " + CSV)
		quit(1)
		return
	csv.store_line("weapon,stance,m,first_chance,trials,hits,settle_s,stop_mean_s,stop_p50_s,stop_p90_s,ready_mean_s")
	var means := []
	for slot in ANCHORS.size():
		var gun: Dictionary = WeaponData.GUNS[slot]
		var spec := [gun.rate, gun.mag, gun.reload, WeaponData.settle_time(slot, false),
			gun.max_range, gun.armor_power, gun.speed, gun.heat, gun.motion_loss]
		expect(spec == SPECS[slot], "%s specs" % gun.name)
		means.append({})
		for i in STANCES.size():
			var stance: String = STANCES[i]
			var prone := stance == "prone"
			var supported := stance == "braced"
			var crouched := stance == "crouched"
			var ratio: float = RATIOS[slot][i]
			expect(WeaponData.can_fire(slot, prone, supported) == (ratio > 0), "%s %s support" % [gun.name, stance])
			if ratio == 0:
				continue
			for metres in ANCHORS[slot]:
				var chance := WeaponData.chance(slot, metres, prone, 0, 0, supported, crouched)
				expect(is_equal_approx(chance * 100, minf(100, ANCHORS[slot][metres] * ratio)), "%s at %dm %s" % [gun.name, metres, stance])
			expect(WeaponData.chance(slot, gun.max_range + 0.01, prone, 0, 0, supported, crouched) == 0, "%s range" % gun.name)
			var hot := WeaponData.chance(slot, 10, prone, 0, 1, supported, crouched)
			var retained: float = {"mp40": 0.65, "mg34": 0.55, "sten": 0.62, "stg": 0.45}.get(gun.id, 0.32)
			expect(is_equal_approx(hot * 100, ANCHORS[slot][10] * ratio * retained), "%s full heat %s" % [gun.name, stance])
			means[slot][stance] = {}
			for metres in DISTANCES:
				means[slot][stance][metres] = sample(csv, slot, metres, stance)
	for metres in [5, 10, 20]:
		expect(means[2].standing[metres] < means[0].standing[metres], "MP 40 faster from stop at %d m" % metres)
	for metres in [20, 30]:
		var kar: float = means[0].standing[metres] - WeaponData.settle_time(0, false)
		var mp: float = means[2].standing[metres] - WeaponData.settle_time(2, false)
		expect(kar < mp, "Settled Kar 98k hits sooner at %d m" % metres)
	expect(means[0].standing[30] < means[2].standing[30], "Kar 98k faster from stop at 30 m")
	expect(is_inf(means[2].standing[45]), "MP 40 cannot hit at 45 m")
	expect(WeaponData.GUNS[0].heavy, "Kar 98k is lethal on an unarmoured body hit")
	expect(WeaponData.GUNS[3].pellets == 7 and WeaponData.GUNS[3].pellet_spread == 0.16, "Shotgun pattern")
	expect(is_equal_approx(volley_chance(3, 10, false, 0, false, false), 1 - pow(0.48, 7)), "10 m reticle estimates a full shell")
	expect(WeaponData.settle_time(5, true) == 0.50, "Prone LMG settles in 0.50 s")
	expect(WeaponData.settle_time(5, false, true) == 0.50, "Braced LMG settles in 0.50 s")
	expect(absf(means[5].prone[20] - 0.67) < 0.02, "Prone MG 34 20 m TTFH near 0.67 s")
	expect(means[5].braced == means[5].prone, "Braced and prone MG 34 have equal TTFH at every range")
	csv.close()
	for metres in [10, 15]:
		check_vest_ttk(metres)
	print("TTFH CHECK  ", checks - failures, "/", checks, "  N=", N, " seed=", SEED, " failures=", failures)
	quit(1 if failures else 0)

# Perfect alignment assumes all pellets cross the target before hit rolls.
func volley_chance(slot: int, metres: int, prone: bool, heat: float, supported: bool, crouched: bool) -> float:
	var p := WeaponData.chance(slot, metres, prone, 0, heat, supported, crouched)
	return WeaponData.volley_chance(p, WeaponData.GUNS[slot])

func sample(csv: FileAccess, slot: int, metres: int, stance: String) -> float:
	var gun: Dictionary = WeaponData.GUNS[slot]
	var prone := stance == "prone"
	var supported := stance == "braced"
	var crouched := stance == "crouched"
	var settle := WeaponData.settle_time(slot, prone, supported)
	var first := volley_chance(slot, metres, prone, 0, supported, crouched)
	var prefix := "%s,%s,%d,%.4f,%d," % [gun.name, stance, metres, first, N]
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var times := PackedFloat64Array()
	var total := 0.0
	for trial in N:
		var heat := 0.0
		var elapsed := 0.0
		var rounds: int = gun.mag
		while true:
			if rng.randf() < volley_chance(slot, metres, prone, heat, supported, crouched):
				total += elapsed
				times.append(settle + elapsed)
				break
			if first == 0:
				break
			rounds -= 1
			# Press R immediately on empty. Infinite spares avoid bias from
			# dropping long runs. Reload overlaps the final shot cooldown.
			var delay: float = gun.rate
			if rounds == 0:
				delay = maxf(delay, gun.reload)
				rounds = gun.mag
			elapsed += delay
			heat = move_toward(minf(1, heat + gun.heat), 0, delay * WeaponData.COOLING)
	expect(times.size() == (N if metres <= gun.max_range else 0), prefix + " hit count")
	if times.is_empty():
		csv.store_line(prefix + "0,%.3f,,,," % settle)
		return INF
	times.sort()
	var ready := total / times.size()
	csv.store_line(prefix + "%d,%.3f,%.4f,%.4f,%.4f,%.4f" % [times.size(), settle, settle + ready,
		times[ceili(times.size() * 0.5) - 1], times[ceili(times.size() * 0.9) - 1], ready])
	return settle + ready

# Already braced. Track the torso through the fall, counting rounds fired during grace.
func check_vest_ttk(metres: int) -> void:
	const TRIALS := 2000
	var gun: Dictionary = WeaponData.GUNS[5]
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var target := preload("res://field_unit.gd").new()
	root.add_child(target)
	target.setup("enemy", 1, null, rng)
	var rounds := PackedInt32Array()
	var total := 0
	for trial in TRIALS:
		target._state("ready")
		target.vest = 1
		target.grace = 0.0
		var heat := 0.0
		for i in gun.mag:
			if rng.randf() < WeaponData.chance(5, metres, false, 0, heat, true):
				target.hit(false, false, false, gun.armor_power)
			if target.condition == "dead":
				rounds.append(i + 1)
				total += i + 1
				break
			target.tick(gun.rate)
			heat = move_toward(minf(1, heat + gun.heat), 0, gun.rate * WeaponData.COOLING)
	target.free()
	expect(rounds.size() == TRIALS, "MG 34 defeats Vest 1 within one magazine at %d m" % metres)
	if rounds.is_empty():
		return
	rounds.sort()
	var mean := float(total) / rounds.size()
	var median := rounds[(rounds.size() - 1) >> 1]
	var seconds: float = (mean - 1) * gun.rate
	print("MG 34 Vest 1 %dm N=%d rounds mean=%.2f median=%d TTK mean=%.3fs median=%.3fs" %
		[metres, rounds.size(), mean, median, seconds, (median - 1) * gun.rate])
	expect(rounds[0] == 8, "0.50 s grace blocks six follow-up rounds")
	expect(absf(seconds - (0.77 if metres == 10 else 0.83)) < 0.04, "MG 34 Vest 1 TTK at %d m" % metres)
