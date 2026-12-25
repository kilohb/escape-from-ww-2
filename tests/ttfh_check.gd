extends SceneTree

# Normal difficulty, clear lane, perfectly aligned each shot. Measure the first
# effective contact before armour. Start either on stopping or already settled.
const WeaponData := preload("res://weapon_data.gd")
const N := 10000
const SEED := 1939
const CSV := "res://design/ttfh-alpha-02a2.csv"
const DISTANCES := [5, 10, 20, 30, 45, 60]
# Firing interval, magazine, reload, settle, range and armour power.
const SPECS := [
	[0.65, 5, 1.6, 0.40, 52.0, 1.0],
	[0.10, 30, 1.8, 0.15, 30.0, 1.0],
	[1.25, 5, 2.2, 0.70, 85.0, 2.0],
	[0.095, 60, 3.6, 0.75, 55.0, 1.0],
]
const ANCHORS := [
	{5: 85, 10: 80, 20: 62, 30: 42, 45: 18, 60: 0},
	{5: 68, 10: 45, 20: 12, 30: 2, 45: 0},
	{5: 30, 10: 45, 20: 72, 30: 82, 45: 75, 60: 62, 80: 42},
	{10: 16, 20: 8, 30: 5, 45: 2},
	{5: 26, 10: 26, 20: 16, 30: 11, 45: 6},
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
	for row in ANCHORS.size():
		var slot := mini(row, 3)
		var prone := row == 4
		var gun: Dictionary = WeaponData.GUNS[slot]
		if prone:
			expect(WeaponData.settle_time(slot, true) == 0.50, "Prone LMG settles in 0.50 s")
		else:
			var spec := [gun.rate, gun.mag, gun.reload, WeaponData.settle_time(slot, false),
				gun.max_range, gun.armor_power]
			expect(spec == SPECS[slot], "%s specs" % gun.name)
		for metres in ANCHORS[row]:
			var chance := WeaponData.chance(slot, metres, prone, 0, 0)
			expect(is_equal_approx(chance * 100, ANCHORS[row][metres]), "%s at %dm prone=%s" % [gun.name, metres, prone])
		expect(WeaponData.chance(slot, gun.max_range + 0.01, prone, 0, 0) == 0, "%s range" % gun.name)
		var hot := WeaponData.chance(slot, 10, prone, 0, 1)
		var retained := 0.65 if slot == 1 else 0.32
		expect(is_equal_approx(hot * 100, ANCHORS[row][10] * retained), "%s full heat prone=%s" % [gun.name, prone])
		var by_distance := {}
		for metres in DISTANCES:
			by_distance[metres] = sample(csv, slot, metres, prone)
		means.append(by_distance)
	for metres in [5, 10]:
		expect(means[1][metres] < means[0][metres], "MP 40 faster from stop at %d m" % metres)
	for metres in [20, 30]:
		expect(means[0][metres] < means[1][metres], "Kar 98k faster from stop at %d m" % metres)
	expect(is_inf(means[1][45]), "MP 40 cannot hit at 45 m")
	expect(absf(means[4][20] - 1.0) < 0.15, "Prone LMG 20 m TTFH near 1 s")
	csv.close()
	print("TTFH CHECK  ", checks - failures, "/", checks, "  N=", N, " seed=", SEED, " failures=", failures)
	quit(1 if failures else 0)

func sample(csv: FileAccess, slot: int, metres: int, prone: bool) -> float:
	var gun: Dictionary = WeaponData.GUNS[slot]
	var settle := WeaponData.settle_time(slot, prone)
	var first := WeaponData.chance(slot, metres, prone, 0, 0)
	var stance := "prone" if prone else ("braced" if gun.get("needs_support", false) else "standing")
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
			if rng.randf() < WeaponData.chance(slot, metres, prone, 0, heat):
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
