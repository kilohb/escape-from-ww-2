extends SceneTree

# Normal difficulty, clear lane, perfectly aligned each shot. Measure the first
# effective contact before armour. Start either on stopping or already settled.
const WeaponData := preload("res://weapon_data.gd")
const N := 10000
const SEED := 1939
const CSV := "res://.godot/ttfh-alpha-02c.csv"
const DISTANCES := [5, 10, 20, 30, 45, 60]
# Firing interval, magazine, reload, settle, range and armour power, then speed.
const SPECS := [
	[0.65, 5, 1.6, 0.40, 52.0, 1.0, 0.95],
	[0.26, 10, 2.0, 0.30, 48.0, 1.0, 0.96],
	[0.10, 30, 1.8, 0.15, 30.0, 1.0, 0.97],
	[0.78, 5, 2.2, 0.18, 22.0, 1.0, 0.96],
	[0.95, 5, 2.2, 0.70, 85.0, 2.0, 0.95],
	[0.095, 60, 3.6, 0.75, 55.0, 1.0, 0.85],
	[0.22, 8, 1.3, 0.10, 25.0, 1.0, 1.0],
]
const ANCHORS := [
	{5: 85, 10: 80, 20: 62, 30: 42, 45: 18, 60: 0},
	{5: 82, 10: 76, 20: 56, 30: 36, 45: 14, 60: 0},
	{5: 68, 10: 45, 20: 12, 30: 2, 45: 0},
	{5: 48, 10: 30, 20: 12, 30: 0},
	{5: 55, 10: 65, 20: 72, 30: 82, 45: 75, 60: 62, 80: 42},
	{5: 26, 10: 26, 20: 16, 30: 11, 45: 6},
	{5: 74, 10: 52, 20: 20, 30: 0},
]
const STANCES := ["standing", "crouched", "prone", "braced"]
const RATIOS := [
	[1.0, 1.09, 1.12, 1.12], [1.0, 1.08, 1.12, 1.12], [1.0, 1.04, 0.97, 1.04],
	[1.0, 1.04, 1.04, 1.06], [1.0, 1.05, 1.16, 1.16], [0, 0, 1.0, 1.0], [1.0, 1.04, 1.04, 1.06],
]
var checks := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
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
			gun.max_range, gun.armor_power, gun.speed]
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
				expect(is_equal_approx(chance * 100, ANCHORS[slot][metres] * ratio), "%s at %dm %s" % [gun.name, metres, stance])
			expect(WeaponData.chance(slot, gun.max_range + 0.01, prone, 0, 0, supported, crouched) == 0, "%s range" % gun.name)
			var hot := WeaponData.chance(slot, 10, prone, 0, 1, supported, crouched)
			var retained := 0.65 if slot == 2 else 0.32
			expect(is_equal_approx(hot * 100, ANCHORS[slot][10] * ratio * retained), "%s full heat %s" % [gun.name, stance])
			means[slot][stance] = {}
			for metres in DISTANCES:
				means[slot][stance][metres] = sample(csv, slot, metres, stance)
	for metres in [5, 10]:
		expect(means[2].standing[metres] < means[0].standing[metres], "MP 40 faster from stop at %d m" % metres)
	for metres in [20, 30]:
		expect(means[0].standing[metres] < means[2].standing[metres], "Kar 98k faster from stop at %d m" % metres)
	expect(is_inf(means[2].standing[45]), "MP 40 cannot hit at 45 m")
	expect(WeaponData.settle_time(5, true) == 0.50, "Prone LMG settles in 0.50 s")
	expect(absf(means[5].prone[20] - 1.0) < 0.15, "Prone LMG 20 m TTFH near 1 s")
	expect(is_equal_approx(means[5].braced[20] - means[5].prone[20], 0.25), "Only settle time differs on a supported LMG")
	csv.close()
	print("TTFH CHECK  ", checks - failures, "/", checks, "  N=", N, " seed=", SEED, " failures=", failures)
	quit(1 if failures else 0)

# Perfect alignment assumes all pellets cross the target before hit rolls.
func volley_chance(slot: int, metres: int, prone: bool, heat: float, supported: bool, crouched: bool) -> float:
	var p := WeaponData.chance(slot, metres, prone, 0, heat, supported, crouched)
	return 1.0 - pow(1.0 - p, WeaponData.GUNS[slot].get("pellets", 1))

func sample(csv: FileAccess, slot: int, metres: int, stance: String) -> float:
	var gun: Dictionary = WeaponData.GUNS[slot]
	var prone := stance == "prone"
	var supported := stance == "braced"
	var crouched := stance == "crouched"
	var settle := WeaponData.settle_time(slot, prone)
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
