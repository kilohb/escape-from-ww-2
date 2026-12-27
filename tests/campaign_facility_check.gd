extends SceneTree

const DB = preload("res://campaign/map_db.gd")
const State = preload("res://campaign/facility_state.gd")
var checks := 0
var failures := 0
var subject := ""

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(subject + " " + message)

func _initialize() -> void:
	for id in DB.IDS:
		var data: Dictionary = DB.load_map(id)
		subject = id
		expect(not data.is_empty(), "valid map")
		if data.is_empty():
			continue
		var pristine := data.duplicate(true)
		for site in data.facilities:
			subject = id + " " + site.id
			check_site(data, site)
		subject = id
		check_intel(data)
		check_bases(data)
		expect(data == pristine, "no state leaks into JSON records")
	print("CAMPAIGN FACILITIES  %d/%d" % [checks - failures, checks])
	quit(1 if failures else 0)

func check_site(data: Dictionary, site: Dictionary) -> void:
	var s := State.new(data)
	var f: Dictionary = s.facilities[site.id]
	var before := s.support("defend")
	expect(not s.demolish(site.linked_zone) and not s.capture("unknown"), "only designated targets")
	expect(f.status == "active" and f.faction == data.factions.defend, "initial control")
	expect(s.demolish(site.id) and f.status == "destroyed", "demolition")
	expect(s.rp == site.first_clear_rp and f.remaining == site.repair_time_s, "RP and repair deadline")
	var own := s.support()
	var enemy := s.support("defend")
	match site.type:
		"jammer_tower":
			expect(own.radio and enemy.command_delayed, "jammer offline")
		"aa_battery":
			expect(own.airstrike and own.airdrop and enemy.artillery, "AA independent of artillery")
		"artillery_site":
			expect(not own.artillery and not enemy.artillery, "guns silent")
		"supply_factory":
			expect(enemy.armor_rate < before.armor_rate and s.crates.size() == 1, "factory slows armor and drops supplies")
	expect(not s.tick(-1.0) and not s.tick(INF) and f.remaining == site.repair_time_s, "reject invalid time")
	expect(not s.tick(site.repair_time_s - 0.5) and f.remaining == 0.5, "no early repair")
	expect(not s.demolish(site.id) and f.remaining == 0.5, "no timer reset")
	expect(s.tick(0.5) and f.status == "active" and s.support("defend") == before, "automatic repair at deadline")
	expect(s.demolish(site.id) and s.rp == site.first_clear_rp, "no second RP on repair")
	expect(s.capture(site.id) and s.zones[site.linked_zone] == data.factions.defend, "seize outpost without capturing distant sector")
	expect(f.status == "captured" and f.faction == data.factions.attack and f.remaining == 0.0, "change colors and cancel repair")
	expect(not s.tick(9999.0) and not s.demolish(site.id) and not s.capture(site.id), "cannot sabotage own equipment")
	own = s.support()
	enemy = s.support("defend")
	match site.type:
		"jammer_tower":
			expect(own.radio and own.scouting and not enemy.radio and not enemy.command_delayed, "reverse jamming")
		"aa_battery":
			expect(own.airstrike and own.airdrop and not enemy.airstrike and not enemy.airdrop, "reverse AA")
		"artillery_site":
			expect(own.artillery and not enemy.artillery, "reverse artillery")
		"supply_factory":
			expect(own.armor_rate > 1.0 and own.repair_rate > 1.0 and own.supply, "friendly workshop online")
	expect(s.capture(site.id, "defend") and s.support("defend") == before, "enemy retake")
	expect(s.capture(site.id) and s.rp == site.first_clear_rp, "RP ledger survives retakes")
	var direct := State.new(data)
	expect(direct.capture_zone(site.linked_zone) and direct.rp == 0, "no remote rewards")
	expect(direct.facilities[site.id].status == "active" and direct.capture(site.id) and direct.rp == site.first_clear_rp, "on-site capture pays RP")
	expect(direct.facilities[site.id].status == "captured" and direct.crates.is_empty(), "no blast loot on capture")
	if site.type == "supply_factory":
		expect(s.crates.size() == 1, "a repair cannot replenish the supply crate")
		for i in 3:
			direct.capture(site.id,"defend")
			direct.demolish(site.id)
			direct.capture(site.id)
			expect(direct.crates.size() == 1 and direct.rp == site.first_clear_rp, "one crate even when captured first")

func check_intel(data: Dictionary) -> void:
	var s := State.new(data)
	var fob: String = data.hq_bases.filter(func(b): return b.side == "attack")[0].id
	var extraction: String = data.zones.filter(func(z): return z.extraction)[0].id
	expect(not s.pick_intel("unknown") and not s.raid("unknown"), "invalid intel")
	expect(not s.capture_zone(extraction, "unknown") and s.support("unknown").is_empty(), "invalid side")
	for q in data.side_quests:
		var funds := s.rp
		var experience := s.xp
		expect(s.pick_intel() and s.intel.quest.id == q.id, "cycle drops")
		expect(not s.pick_intel() and not s.raid(fob) and not s.sell_intel(extraction), "wrong target or enemy extraction")
		s.tick(q.time_limit_s)
		expect(s.intel.status == "expired" and not s.raid(q.target_poi) and not s.sell_intel(fob), "expiry boundary")
		expect(s.pick_intel(q.id) and s.sell_intel(fob) and not s.raid(q.target_poi), "sale excludes raid")
		expect(s.rp == funds + q.sell_rp and s.xp == experience + q.sell_xp, "FOB credit")
		expect(s.pick_intel(q.id), "new intel")
		s.tick(q.time_limit_s - 0.1)
		expect(s.raid(q.target_poi) and not s.raid(q.target_poi) and not s.sell_intel(fob), "one raid before deadline")
		expect(s.crates.back() == q.hunt_reward and s.rp == funds + q.sell_rp + q.hunt_rp, "correct cache and bounty")
	expect(s.capture_zone(extraction) and s.pick_intel() and s.sell_intel(extraction), "friendly extraction sale")
	var concurrent := State.new(data)
	var jammer: Dictionary = data.facilities[0]
	concurrent.demolish(jammer.id)
	concurrent.pick_intel()
	var duration := int(concurrent.intel.quest.time_limit_s)
	for frame in duration * 60:
		concurrent.tick(1.0 / 60.0)
	expect(concurrent.intel.status == "expired", "fractional frame countdown expires on time")
	expect(concurrent.tick(jammer.repair_time_s - duration), "parallel repair expires on time")

func check_bases(data: Dictionary) -> void:
	for base in data.hq_bases:
		var s := State.new(data)
		var side := "defend" if base.side == "attack" else "attack"
		expect(s.capture_zone(base.id, side) and s.winner == data.factions[side], "last headquarters decides winner")
		expect(not s.capture_zone(base.id, base.side) and not s.pick_intel(), "campaign ended")
