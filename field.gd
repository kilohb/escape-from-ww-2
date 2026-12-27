extends Node3D

const Soldier := preload("res://field_unit.gd")
const Climb := preload("res://field_climb.gd")
const Throw := preload("res://field_throw.gd")
const LootTable := preload("res://loadout/loot_table.gd")
const Gear := preload("res://field_gear.gd")
const KITS := ["medkit", "grenade", "flash", "smoke"]
const ROCKETS := ["faust", "at3_disp"]
const DB := LootTable.DB
const HIT_MASK := Soldier.NPC | Soldier.PRONE
const AID_RADIUS := 2.2
const NEAR_SIGHT := 3.8
const RACK := Vector3(2.5, 0, 8.6)
var game
var loot: Array[Dictionary] = []
var loot_rng := RandomNumberGenerator.new()
var spawn_point: Vector3
var level := 1
var difficulty := 1
var me: Soldier
var units: Array[Soldier] = []
var unseen: Array[RID] = []
var show_hitboxes := false
const BRUSH := preload("res://scenery.gd").BRUSH
var medic: Soldier
var exp := 0
var rp := 0
var notice := ""
var notice_left := 0.0
var kit := "medkit"
var quick_index := 0
var _rockets: Array[Dictionary] = []
var equipped := false
var stock := {"medkit": 3, "grenade": 2, "flash": 2, "smoke": 2}
var progress := 0.0
var patients: Array[Soldier] = []
var aid_held := false
var medic_time := 0.0
var target_point := Vector3.ZERO
var throw_blocked: bool:
	get:
		return stock.get(kit, 0) == 0 or game.cooldown > 0 or game.switch_time > 0 or (kit in ROCKETS and not _in_range())
var thrower := Throw.new()
var melee_pending := false
var started := false
var swing_left := 0.0
var toss_left := 0.0
const VAULT_SECONDS := 0.90
const VAULT_HEIGHT := 1.24
var vault_hint := ""
var vault_pending := false
var vaulting := false
var vault_phase := 0.0
var climb: Climb
var _takeoff := Vector3.ZERO
var _landing := Vector3.ZERO
var _grip := Vector3.ZERO
var _passage := PhysicsShapeQueryParameters3D.new()
var _clearance := BoxShape3D.new()

func _start_thrower() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	thrower.demo_mode = game != null and game.demo_mode
	add_child(thrower)
	thrower.burst.connect(_burst)
	if game:
		thrower.landed.connect(game.sounds.grenade_landed.unbind(1))
		thrower.smoking.connect(game.sounds.explosion.bind("smoke"))

func setup(controller, armor: int, mode: int) -> void:
	game = controller
	level = armor
	difficulty = mode
	_start_thrower()
	me = Soldier.new()
	add_child(me)
	me.position = game.player.position
	me.setup("player", level, game.avatar, game.rng)
	# Each training station is reachable without firing a shot.
	_spawn("ally", Vector3(1.60, 0, 4.15), 0, -0.95, true)
	_spawn("enemy", Vector3(5.25, 0, 4.15), 0, 0.5, true)
	_spawn("enemy", Vector3(-3.25, 0, 3.65), 0, PI/2)
	_spawn("enemy", Vector3(2.9, 0, -4.4), 1, -PI/2)
	_spawn("enemy", Vector3(-8.5, 0, -4.3), 2, 0)
	medic = _spawn("medic", Vector3(-4.55, 0, 6.10), 1, -0.65)
	medic.avatar.item = "medkit"
	_spawn("ally", Vector3(1.50, 0, 2.45), 0, -1.25, true)
	# Open terrain and a patch of tall grass on the northern approach.
	_spawn("enemy", Vector3(-3.8, 0, -14), 0, PI)
	_spawn("enemy", BRUSH, 1, PI)
	_spawn("enemy", Vector3(-18.5, 0, -7.5), 0, -PI/2)
	_spawn("enemy", Vector3(19, 0, 9), 0, PI/2)
	# An exposed 30 m sentry for comparing both weapons on the same sightline.
	_spawn("enemy", Vector3(-1.5, 0, -26.31), 0, PI)
	me.sync_pose()

func _spawn(team: String, pos: Vector3, tier: int, yaw: float, injured := false) -> Soldier:
	var unit := Soldier.new()
	add_child(unit)
	unit.position = pos
	unit.setup(team, tier, null, game.rng)
	unit.avatar.rotation.y = yaw
	units.append(unit)
	unit.died.connect(_on_death.bind(unit))
	if injured:
		unit.down(false)
		unit.grace = 0.0
	_pose(unit, 0.2)
	return unit

func _on_death(unit: Soldier) -> void:
	if unit.team == "enemy" and unit.player_credit:
		exp += 100
		say("擊殺   +100 EXP")

func start_loadout() -> void:
	spawn_point = game.player.position
	me.equip_inventory(me.vest)
	me.died.connect(_leave_bag)
	for unit in units:
		if not unit.inventory:
			unit.equip_inventory(unit.vest)
		if unit.team == "enemy":
			unit.died.connect(_enemy_bag.bind(unit), CONNECT_ONE_SHOT)
	var inv := me.inventory
	inv.setup(game.weapon)
	inv.set_vest(level if not game.village else 1)
	if not game.village:
		inv.helmet = mini(level, 2)
	stock = inv.stock
	sync_quick()
	me.avatar.set_gear("player", me.helmet, me.vest)
	if not game.village:
		_equipment_rack()
		for tier in [2, 3]:
			var items := LootTable.crate(tier, loot_rng)
			if tier == 2:
				items.append(LootTable.DB.item("armor_repair_kit"))
			_place_loot(game.SPAWN + Vector3(-1.45 if tier == 2 else 3.5, 0, 1.2),
				"T%d 軍箱" % tier, items, true)

func _equipment_rack() -> void:
	var timber := Color("805533")
	for side in [-1, 1]:
		var foot: Vector3 = RACK + Vector3.RIGHT * side * 1.15
		Gear._box(self, foot + Vector3.UP * 0.82, Vector3(0.12, 1.64, 0.13), timber)
		Gear._box(self, foot + Vector3.UP * 0.07, Vector3(0.20, 0.14, 0.91), timber)
	Gear._box(self, RACK + Vector3.UP * 1.55, Vector3(2.5, 0.13, 0.16), timber)
	for i in 3:
		var at := RACK + Vector3((i-1) * 0.73, 1.0, 0.08)
		var tint := Color("36433a").lightened(i * 0.12)
		Gear._box(self, at, Vector3(0.57, 0.70, 0.30), tint)
		for side in [-1, 1]:
			Gear._box(self, at + Vector3(side * 0.18, 0.46, 0), Vector3(0.12, 0.36, 0.22), tint)
		Gear._box(self, at + Vector3(0, 0, 0.16), Vector3(0.31, 0.10, 0.03), Color("ffcb61"))

func at_rack() -> bool:
	return not game.village and game.player.position.distance_to(RACK) <= 2.25

func _place_loot(at: Vector3, title: String, items: Array, crate := false, corpse := false) -> void:
	var node := Node3D.new()
	add_child(node)
	node.position = at
	loot.append({"node": node, "title": title, "items": items, "crate": crate, "corpse": corpse, "personal": corpse})
	# Low-profile, non-colliding supplies never change a shot, a vault or an AI path.
	var tint := Color("476044") if crate else Color("45473c")
	var strap := Color("ffcb61") if corpse else Color("c5a677")
	if crate:
		Gear._box(node, Vector3(0, 0.26, 0), Vector3(1.22, 0.5, 0.77), tint)
		Gear._box(node, Vector3(0, 0.55, 0), Vector3(1.29, 0.11, 0.82), tint.lightened(0.18))
		Gear._box(node, Vector3(0, 0.45, 0.42), Vector3(0.18, 0.23, 0.04), Color("34392e"))
		for side in [-1, 1]:
			Gear._box(node, Vector3(0.45 * side, 0.32, 0), Vector3(0.09, 0.6, 0.84), strap)
	else:
		node.rotation.y = -0.32
		Gear._box(node, Vector3(0, 0.17, 0), Vector3(1.06, 0.32, 0.58), tint)
		Gear._box(node, Vector3(0, 0.34, 0), Vector3(0.99, 0.10, 0.48), tint.lightened(0.13))
		for side in [-1, 1]:
			Gear._box(node, Vector3(0.32 * side, 0.21, 0), Vector3(0.08, 0.40, 0.60), strap)
		Gear._box(node, Vector3(0, 0.43, 0), Vector3(0.31, 0.10, 0.09), strap)

func nearby_loot() -> Dictionary:
	var nearest := {}
	var reach := 2.25
	for target in loot:
		var point: Vector3 = target.node.global_position
		var distance := point.distance_to(game.player.position)
		if is_equal_approx(distance, reach) and nearest.get("corpse", false):
			continue
		if distance <= reach and absf(point.y - game.player.position.y) < 0.8 and _clear(
				point + Vector3.UP * 0.65, game.player.position + Vector3.UP * 0.65):
			nearest = target
			reach = distance
	return nearest

func drop_item(item: Dictionary) -> void:
	for target in loot:
		if target.title == "地面物品" and game.player.position.distance_to(target.node.position) < 0.5:
			target.items.append(item)
			return
	_place_loot(game.player.position, "地面物品", [item])

func _enemy_bag(unit: Soldier) -> void:
	var inv := unit.inventory
	var items := inv.enemy_loot(loot_rng)
	if game.village:
		items.append(DB.weapon(unit.weapon, unit.ammo))
		items.append_array(inv.ammo_slots)
		items.append_array(inv.pack)
	_place_loot(unit.position, "敵軍裝備袋", items)
	loot.back().node.reparent(unit) # Follow the same line-of-sight rules as the body.

func _leave_bag() -> void:
	game.loadout_ui.close()
	game.loadout_ui.hide()
	equip(false)
	game._update_cursor()
	var point: Vector3 = game.player.position
	if climb:
		point = climb.low
	elif vaulting:
		point = _takeoff if vault_phase < 0.5 else _landing
	var items: Array = me.inventory.death_bag()
	for target in loot:
		if target.personal:
			target.corpse = true
			target.title = "陣亡裝備袋"
			target.node.position = point
			target.items = items
			return
	_place_loot(point, "陣亡裝備袋", items, false, true)

func respawn() -> void:
	me.inventory.recruit(loot_rng)
	sync_quick()
	me._state("ready")
	me.collision_layer = Soldier.PLAYER
	me.grace = 0
	me.player_credit = false
	me.suppression = 0
	me.suppressed_age = INF
	me.position = spawn_point
	me.velocity = Vector3.ZERO
	vault_pending = false
	melee_pending = false
	toss_left = 0
	swing_left = 0
	vaulting = false
	climb = null
	medic_time = 0
	game.player.position = spawn_point
	game.player.velocity = Vector3.ZERO
	game.player.reset_physics_interpolation()

func say(text: String, duration := 1.65) -> void:
	notice = text
	notice_left = duration

func cancel_treatment() -> void:
	aid_held = false
	progress = 0
	game.avatar.treating = false

func equip(value: bool) -> void:
	if value or game.reload_time > 0 or game.sounds.cycle.time_left > 0:
		game.sounds.cancel_handling()
	cancel_treatment()
	equipped = value
	game.observing = false
	game.avatar.item = kit if value else ""
	game.reload_time = 0
	game.trigger = false
	game.tapped = false

func _kit_index(cycle := false) -> int:
	if not me.inventory:
		return (KITS.find(kit) + int(cycle)) % KITS.size()
	var slots := me.inventory.quick
	for i in slots.size():
		var index := (maxi(quick_index, 0) + int(cycle) + i) % slots.size()
		if slots[index]:
			return index
	return -1

func ready_kit(cycle := false) -> String:
	var index := _kit_index(cycle)
	if index < 0:
		return ""
	return me.inventory.quick[index].id if me.inventory else KITS[index]

func sync_quick(cycle := false) -> void:
	quick_index = _kit_index(cycle)
	if quick_index < 0:
		kit = ""
	else:
		kit = me.inventory.quick[quick_index].id if me.inventory else KITS[quick_index]

func _consume() -> void:
	if not me.inventory:
		stock[kit] -= 1
		return
	me.inventory.consume_kit(kit, quick_index)
	if not me.inventory.quick[quick_index]:
		equip(false)
	sync_quick()

func key_pressed(key: Key) -> void:
	if me.condition != "ready" or vaulting:
		return
	match key:
		KEY_SPACE:
			vault_pending = true
		KEY_E, KEY_Q:
			if key == KEY_E and equipped:
				equip(false)
				return
			sync_quick(key == KEY_Q)
			if kit:
				equip(true)
		KEY_V:
			melee_pending = true

func _find_vault(direction: Vector3) -> bool:
	if direction.is_zero_approx():
		direction = -game.avatar.basis.z
	var feet: Vector3 = game.player.position
	var ray := feet + Vector3.UP * 0.5
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(ray, ray + direction * 1.25, 1))
	if not hit or not hit.collider.is_in_group("vault_fence") or hit.collider.is_in_group("high_rail"):
		return false
	var rail: StaticBody3D = hit.collider
	# Only cross a long face, never jump along a fence from its end.
	if absf(hit.normal.dot(rail.global_basis.z)) < 0.95 or hit.normal.dot(direction) > -0.45:
		return false
	var panel := rail.get_child(0).shape as BoxShape3D
	var player: CharacterBody3D = game.player
	var hull := player.shape_owner_get_shape(player.get_shape_owners()[0], 0) as CylinderShape3D
	_takeoff = feet
	var depth := panel.size.z + hull.radius + 0.20
	_landing = feet - hit.normal * (depth + (feet - hit.position).dot(hit.normal))
	_landing.y = 0
	# Plant the gloves on the top edge. The wooden rail sits just off its posts.
	var along := clampf(rail.to_local(feet).x, -panel.size.x * 0.5 + 0.42, panel.size.x * 0.5 - 0.42)
	_grip = rail.to_global(Vector3(along, panel.size.y, 0.084 if panel.size.z < 0.3 else 0.0))
	# Check static clearance along the whole arc, not soldiers on either side.
	_clearance.size = Vector3(hull.radius * 2, hull.height + VAULT_HEIGHT, feet.distance_to(_landing) + hull.radius * 2)
	_passage.shape = _clearance
	_passage.transform = Transform3D(rail.global_basis, feet.lerp(_landing, 0.5) + Vector3.UP * _clearance.size.y * 0.5)
	_passage.collision_mask = 1
	_passage.exclude = [rail.get_rid()]
	return true

func _at_entrance(pressed: bool) -> bool:
	var terrain = game.scenery
	var feet: Vector3 = game.player.position
	var above := feet.y > 0
	for height: float in [terrain.TOWER.y, terrain.RUIN.y]:
		var entry := Climb.entrance(terrain, height, above)
		if feet.distance_to(entry) > 0.96:
			continue
		var ladder: bool = height == terrain.TOWER.y
		if ladder:
			vault_hint = "按住 Space 爬落" if above else "按住 Space 爬梯"
		else:
			vault_hint = "Space 跳落" if above else "Space 爬上"
		if pressed and (not ladder or Input.is_key_pressed(KEY_SPACE)):
			climb = Climb.new(terrain, feet, height)
			if climb.blocked(game.player):
				climb = null
				vault_hint = "落腳位受阻"
			else:
				vault_hint = ""
				vaulting = true
				melee_pending = false
				equip(equipped)
		return true
	return false

func move_vault(dt: float, direction: Vector3) -> bool:
	var pressed := vault_pending
	vault_pending = false
	vault_hint = ""
	var player: CharacterBody3D = game.player
	if not vaulting:
		if me.condition != "ready" or swing_left > 0 or toss_left > 0:
			return false
		if game.village and not game.mirrored and _at_entrance(pressed):
			if not climb:
				return false
		elif player.position.y > 0 or not _find_vault(direction):
			return false
	if climb:
		if climb.advance(player, game.avatar, dt, Input.is_key_pressed(KEY_SPACE), me.condition == "ready"):
			climb = null
			vaulting = false
		return true
	var blocked := not get_world_3d().direct_space_state.intersect_shape(_passage, 1).is_empty()
	if not vaulting:
		vault_hint = "落腳位受阻" if blocked else "Space"
		if not pressed or blocked:
			return false
		vault_hint = ""
		vaulting = true
		game.avatar.crawling = false
		vault_phase = 0
		game.avatar.vault_grip = _grip
		started = true
		melee_pending = false
		equip(equipped)
	if blocked or me.condition != "ready":
		player.position = _takeoff if blocked or vault_phase < 0.5 else _landing
		player.velocity = Vector3.ZERO
		game.avatar.vault_phase = 0.0
		vaulting = false
		return true
	vault_phase = minf(1, vault_phase + dt / VAULT_SECONDS)
	player.velocity = (_landing - _takeoff) / VAULT_SECONDS
	# Step in first so the reach stays the same even from the edge of the prompt.
	var forward := player.velocity.normalized()
	var centre := _takeoff + forward * (_grip - _takeoff).dot(forward)
	var plant := centre - forward * minf(_takeoff.distance_to(centre), 0.84)
	var push := _takeoff.lerp(plant, smoothstep(0.0, 0.24, vault_phase))
	player.position = push.lerp(_landing, smoothstep(0.34, 0.82, vault_phase))
	player.position.y = VAULT_HEIGHT * smoothstep(0.18, 0.44, vault_phase) * (1.0 - smoothstep(0.70, 0.90, vault_phase))
	game.avatar.vault_phase = vault_phase
	if vault_phase >= 1:
		player.position = _landing
		player.velocity = Vector3.ZERO
		game.avatar.vault_phase = 0.0
		vaulting = false
	return true

func advance(dt: float, moving: bool) -> void:
	if thrower.has_fire():
		thrower.tick_fire(dt, units + [me])
	if not _rockets.is_empty():
		_move_rockets(dt)
	notice_left = maxf(0, notice_left - dt)
	if notice_left == 0:
		notice = ""
	if not started and (moving or game.trigger or game.tapped or melee_pending):
		started = true
		game.sounds.music(true)
	if started:
		for unit in units:
			unit.tick(dt)
	var repairing: bool = me.inventory and me.inventory.repair_time > 0
	me.tick(dt)
	if repairing and me.inventory.repair_time <= 0:
		me.avatar.set_gear("player", me.helmet, me.vest)
		if equipped and kit == "armor_repair_kit":
			equip(false)
		sync_quick()
	swing_left = maxf(0, swing_left - dt)
	toss_left = maxf(0, toss_left - dt)
	me.avatar.swing = swing_left / 0.32
	me.avatar.toss = toss_left / 0.32
	if me.condition != "ready":
		equip(false)
		melee_pending = false

func interact(dt: float) -> void:
	me.position = game.player.position
	me.velocity = game.player.velocity
	me.sync_pose()
	patients.clear()
	if me.condition != "ready" or vaulting or game.avatar.dive_left > 0:
		return
	for unit in units:
		if unit.condition == "down" and _reachable(unit, AID_RADIUS):
			patients.append(unit)
	if melee_pending:
		melee_pending = false
		if game.cooldown <= 0:
			_melee()
		return
	if not equipped:
		return
	if kit == "armor_repair_kit":
		if game.tapped and me.inventory.repair_time <= 0:
			if not me.inventory.repair(quick_index):
				say(me.inventory.message)
		return
	var desired := _ground_aim()
	if kit in ROCKETS:
		target_point = desired
	elif kit != "medkit":
		target_point = thrower.landing(game.origin, desired, kit)
	if not game.trigger and not game.tapped:
		cancel_treatment()
		return
	if throw_blocked:
		if game.tapped and kit in ROCKETS and not _in_range():
			say("射程 %d–%d m" % [DB.ITEMS[kit].min_range, DB.ITEMS[kit].max_range])
		elif game.tapped and stock[kit] == 0:
			say("副手已用完　Q 切換")
		return
	if kit == "medkit":
		_treat(dt)
	elif game.tapped:
		if kit in ROCKETS:
			_launch_rockets(desired)
		else:
			thrower.launch(game.origin, desired, kit)
		if me.inventory:
			me.inventory.recon_time = 6.0
		_consume()
		toss_left = 0.32
		game.cooldown = 0.6

func _in_range() -> bool:
	var data: Dictionary = DB.ITEMS[kit]
	var distance := Vector2(target_point.x - me.position.x, target_point.z - me.position.z).length()
	return distance >= data.min_range and distance <= data.max_range

func _launch_rockets(point: Vector3) -> void:
	var data: Dictionary = DB.ITEMS[kit]
	var start: Vector3 = game.origin
	var side := start.direction_to(point).cross(Vector3.UP).normalized()
	for i in data.salvo:
		var end: Vector3 = point + side * (i - (data.salvo - 1) * 0.5) * 0.45
		var bolt := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.08, 0.08, 0.75)
		mesh.material = game._glow(Color("ffae54"))
		bolt.mesh = mesh
		add_child(bolt)
		bolt.position = start
		bolt.look_at(end)
		_rockets.append({"node": bolt, "start": me.position, "end": end, "id": kit})
	game.sounds.fired("shotgun", false)

func _move_rockets(dt: float) -> void:
	for i in range(_rockets.size()-1, -1, -1):
		var rocket := _rockets[i]
		var bolt: MeshInstance3D = rocket.node
		var next := bolt.position.move_toward(rocket.end, 55.0 * dt)
		var ray := PhysicsRayQueryParameters3D.create(bolt.position, next, 1 | HIT_MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		bolt.position = hit.get("position", next)
		if hit.is_empty() and not next.is_equal_approx(rocket.end):
			continue
		var data: Dictionary = DB.ITEMS[rocket.id]
		var travel: Vector3 = bolt.position - rocket.start
		if Vector2(travel.x, travel.z).length() >= data.min_range:
			var target: Object = hit.get("collider")
			if target and target.has_method("take_vehicle_damage"):
				target.take_vehicle_damage(data.vehicle_hp)
			elif target and target.has_meta("vehicle_damage"):
				# The static training tank records hits without changing cover.
				var total: int = target.get_meta("vehicle_damage") + data.vehicle_hp
				target.set_meta("vehicle_damage", total)
				say("靶車累計損傷　%d HP" % total)
			var impact: Vector3 = bolt.position + hit.get("normal", Vector3.UP) * 0.04
			thrower.rocket_fx(impact)
			_burst(impact, rocket.id)
		bolt.queue_free()
		_rockets.remove_at(i)

func _ground_aim() -> Vector3:
	var start: Vector3 = game.camera.project_ray_origin(game.mouse)
	var dir: Vector3 = game.camera.project_ray_normal(game.mouse)
	if game.village and not game.mirrored:
		for height: float in [game.scenery.TOWER.y, game.scenery.RUIN.y]:
			var point := start + dir * ((height - start.y) / dir.y)
			point.y = height
			if Climb.on_deck(point):
				return point
	return start - dir * (start.y / dir.y)

func _clear(a: Vector3, b: Vector3, vision := false) -> bool:
	if vision and thrower.obscured(a, b):
		return false
	var ray := PhysicsRayQueryParameters3D.create(a, b, 1)
	ray.hit_from_inside = true
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	# Only spotting skips rails. Keep testing for solid walls behind them.
	while vision and hit and hit.collider.is_in_group("vault_fence"):
		ray.exclude += [hit.rid]
		hit = space.intersect_ray(ray)
	return hit.is_empty()

func _vision_clear(eye: Vector3, target: Soldier, distance: float, scoped := false) -> bool:
	if distance > 12.0 and not scoped and game and not game.village and target.position.distance_squared_to(BRUSH) < 1.25 * 1.25:
		return false
	return _clear(eye, target.avatar.head_center(), true) or _clear(eye, target.avatar.body_center(), true)

func update_sight() -> void:
	# Hide enemy models and markers together. Blind fire still uses physical
	# colliders, while aiming feedback ignores anything the player cannot see.
	var forward: Vector3 = game.sight_direction()
	var boundary := cos(deg_to_rad(game.sight_angle() * 0.5))
	var eye: Vector3 = game.avatar.head_center()
	if game.avatar.crawling:
		# The prone head can reach past the thin rail at the edge of the walk collider.
		eye = Vector3(game.player.position.x, eye.y, game.player.position.z)
	var reach: float = game.sight_range()
	unseen.clear()
	for unit in units:
		if unit.team != "enemy":
			continue
		var delta: Vector3 = unit.position - game.player.position
		delta.y = 0.0
		var distance := delta.length()
		# Local awareness relaxes direction only. Solid cover still wins.
		var in_view := distance <= NEAR_SIGHT or (distance <= reach and delta.dot(forward) >= distance * boundary)
		unit.visible = in_view and _vision_clear(eye, unit, distance, game.extended)
		if not unit.visible:
			unseen.append(unit.get_rid())

func _reachable(unit: Soldier, reach: float) -> bool:
	return me.position.distance_to(unit.position) <= reach and _clear(
		me.position + Vector3.UP * 0.65, unit.position + Vector3.UP * 0.65)

func _treat(dt: float) -> void:
	# A kit covers all reachable casualties around the player in one use.
	if game.tapped:
		aid_held = true
		if patients.is_empty():
			say("行近傷兵，再按住左鍵")
	if not aid_held or patients.is_empty():
		cancel_treatment()
		return
	game.avatar.treating = true
	progress += dt / 1.5
	if progress < 0.9999:
		return
	var friendly := 0
	for unit in patients:
		unit.revive()
		if unit.team != "enemy":
			friendly += 1
	_consume()
	game.sounds.alert.play()
	exp += 50 * friendly
	rp += 25 * friendly
	var result := "救起友軍 × %d   +%d EXP   +%d RP" % [friendly, 50 * friendly, 25 * friendly] if friendly else ""
	if friendly < patients.size():
		result += "   敵軍恢復戰鬥！"
	say(result)
	patients.clear()
	cancel_treatment()

func _melee() -> void:
	equip(false)
	game.cooldown = 0.52
	swing_left = 0.32
	var forward: Vector3 = -game.avatar.basis.z
	var best: Soldier
	var best_angle := 0.48
	for unit in units:
		if unit.team != "enemy" or unit.condition == "dead" or not _reachable(unit, 1.95):
			continue
		var toward := me.position.direction_to(unit.position)
		if toward.dot(forward) > best_angle:
			best = unit
			best_angle = toward.dot(forward)
	if not best:
		say("近戰落空", 0.7)
		return
	var behind: bool = (-best.avatar.basis.z).dot(best.position.direction_to(me.position)) < -0.25
	var silent: bool = behind and not best.alert and best.condition == "ready"
	_strike(best, false, silent, 1.0, true)
	if silent:
		say("無聲擊殺   +100 EXP")

func _strike(unit: Soldier, head: bool, silent := false, armor_power := 1.0, heavy := false) -> void:
	if unit.team != "enemy":
		return
	var result := unit.hit(head, true, silent, armor_power, heavy, false, game.origin)
	if result == "":
		return
	game.hit_time = 0.18
	if unit.condition == "dead":
		if head:
			say("爆頭擊殺   +100 EXP")
	else:
		say(result, 0.95)
		_alert(unit)

func _alert(unit: Soldier) -> void:
	if not unit.alert and unit.team == "enemy" and unit.condition != "dead":
		unit.alert = true
		unit.fire_delay = [1.8, 1.3, 0.9][difficulty]

# Both sides use the same clear-shot table. Guards carry the basic rifle.
func trial_chance(distance: float, player_shot: bool, through_smoke := false) -> float:
	var slot: int = game.weapon if player_shot else 0
	var chance: float = game.WeaponData.chance(slot, distance, player_shot and game.avatar.low_profile(),
		game.stance_motion if player_shot else 0.0, game.heat if player_shot else 0.0,
		player_shot and game.braced, player_shot and game.crouching)
	if chance <= 0:
		return 0.0
	if player_shot:
		if difficulty == 0:
			chance *= 1.08
	else:
		chance += [-0.27, 0.0, 0.10][difficulty]
		chance *= me.cover_factor(0.75 if game.avatar.low_profile() else 1.0)
	return clampf(chance, 0.0, 1.0) * (thrower.SMOKE_PENALTY if through_smoke else 1.0)

func trial_shot(contact: Dictionary, start: Vector3, player_shot: bool) -> Dictionary:
	var target := contact.get("collider") as Soldier
	if not target:
		return contact
	var feet: Vector3 = game.player.position if player_shot else start
	var delta := target.position - feet
	delta.y = 0
	var chance := trial_chance(delta.length(), player_shot, thrower.obscured(start, contact.position))
	var direction: Vector3 = start.direction_to(contact.position)
	var mask := 1
	if chance > 0:
		var roll: float = game.rng.randf()
		if roll < chance or chance >= 1.0:
			return contact
		if not player_shot or not game.WeaponData.GUNS[game.weapon].has("pellets"):
			# Use the same roll to choose a side. Aim just outside the projected
			# head and capsule, including a prone soldier lying across the lane.
			var side := delta.cross(Vector3.UP).normalized()
			if roll < (1.0 + chance) * 0.5:
				side = -side
			var body := target._body
			var reach: float = (body.shape.height * 0.5 - body.shape.radius) * absf(body.global_basis.y.dot(side))
			var edge := maxf((body.global_position - target.position).dot(side) + reach + body.shape.radius,
				(target._head.global_position - target.position).dot(side) + target._head.shape.radius)
			var miss := target.position + side * (edge + 0.06)
			miss.y = contact.position.y
			direction = start.direction_to(miss)
		mask |= HIT_MASK if player_shot else Soldier.PLAYER
	# Outside effective range, keep the physical wall impact without a damage roll.
	var end: Vector3 = start + direction * game.MAX_RANGE
	var ray := PhysicsRayQueryParameters3D.create(start, end, mask)
	ray.exclude = [target.get_rid()]
	ray.hit_from_inside = true
	var space := get_world_3d().direct_space_state
	var result := space.intersect_ray(ray)
	var other := result.get("collider") as Soldier
	if other:
		var offset := other.position - feet
		offset.y = 0
		var blind_miss: bool = thrower.obscured(start, result.position) and game.rng.randf() >= thrower.SMOKE_PENALTY
		if blind_miss or trial_chance(offset.length(), player_shot) <= 0:
			ray.collision_mask = 1
			result = space.intersect_ray(ray)
	return {"position": end, "collider": null} if result.is_empty() else result

func gunshot(actual: Dictionary) -> void:
	var gun: Dictionary = game.WeaponData.GUNS[game.weapon]
	if actual.collider is Soldier:
		var head: bool = actual.shape == 0
		if actual.has("volley"):
			actual.collider.collect_pellet(actual.volley, head)
		else:
			_strike(actual.collider, head, false, gun.armor_power, gun.get("heavy", false))
	if not gun.get("suppressed", false) and not actual.has("volley"):
		_noise(me.position, 11.0)

func resolve_volley(volley: Dictionary, gun: Dictionary, player_shot: bool, origin: Vector3) -> void:
	if player_shot and not gun.get("suppressed", false):
		_noise(me.position, 11.0)
	var targets: Dictionary = volley.get("targets", {})
	for victim: Soldier in targets:
		var hit: Dictionary = targets[victim]
		var power := mini(hit.body, gun.get("layer_cap", 1))
		if player_shot:
			_strike(victim, hit.head, false, power)
		else:
			victim.hit(hit.head, false, false, power, false, true, origin)

func _noise(source: Vector3, reach: float) -> void:
	for unit in units:
		if source.distance_to(unit.position) <= reach:
			_alert(unit)

func safe_throw(point: Vector3, thrower_unit: Soldier, flash := false) -> bool:
	for unit in units + [me]:
		if not unit or unit == thrower_unit or unit.condition == "dead":
			continue
		if (unit.team == "enemy") == (thrower_unit.team == "enemy"):
			if not Throw.blast_safe(point - unit.position, flash, unit.condition == "down"):
				return false
	return true

func _burst(point: Vector3, kind: String, credit := true) -> void:
	var flash := kind == "flash"
	var rocket := kind in ROCKETS
	var outer := 1.8 if rocket else Throw.FRAG_RADIUS
	var source := point + Vector3.UP * 0.55 if flash else point
	if game:
		game.sounds.explosion(point, "grenade" if rocket else kind)
	_noise(point, 12.0)
	for unit in units + [me]:
		if not unit or unit.condition == "dead":
			continue
		var distance := Throw.blast_distance(point - unit.position)
		if distance > (Throw.FLASH_RADIUS if flash else outer):
			continue
		if not _clear(source, unit.avatar.body_center()) and not _clear(source, unit.avatar.head_center()):
			continue
		if flash:
			var duration := 2.5
			if unit == me:
				duration = 0.75 if distance >= 2.5 and unit.avatar.low_profile() else 1.5
			unit.stun(duration)
			if game and unit == me and unit.condition == "stun":
				game.sounds.ring.play(1.5 - duration)
		else:
			unit.suppress(point, 1.0)
			var credited: bool = credit and unit.team == "enemy"
			if distance >= 1.8 and unit.avatar.low_profile():
				unit.stun(0.8)
			elif distance <= (1.0 if rocket else 2.0):
				unit.hit(false, credited, false, 2.0, true)
			elif unit.inventory and unit.vest > 0 and unit.condition != "down":
				unit.hit(false, credited)
			elif unit.condition != "down":
				if unit.inventory:
					unit.inventory.on_hit()
				unit.down(credited)
			if credited and game:
				game.hit_time = 0.18

func _pose(unit: Soldier, dt: float) -> void:
	unit.avatar.update_pose(dt, unit.avatar.basis.inverse() * unit.velocity,
		false, false, unit.muzzle_kick, false)
	unit.sync_pose()

func act(dt: float) -> void:
	for unit in units:
		var escape := thrower.fire_escape(unit.position) if thrower.has_fire() else Vector3.INF
		if escape.is_finite() and unit.condition == "ready":
			unit.avatar.treating = false
			if unit == medic:
				medic_time = 0
			unit.velocity = unit.position.direction_to(escape) * Soldier.RUN_SPEED
			unit.move_and_slide()
		elif unit == medic:
			_rescue(dt)
		elif unit.team == "enemy" and unit.condition == "ready" and started and me.condition == "ready":
			_guard(unit)
		_pose(unit, dt)

func _guard(unit: Soldier) -> void:
	var delta := me.position - unit.position
	var distance := delta.length()
	if distance > 13.0 or distance < 0.01:
		return
	var eye: Vector3 = unit.avatar.head_center()
	var face: Vector3 = me.avatar.head_center()
	if not unit.alert:
		var facing: Vector3 = -unit.avatar.basis.z
		if distance > (4.0 if game.crouching or game.avatar.crawling else 7.0) * me.recon_factor() or facing.dot(delta.normalized()) < 0.48:
			return
	if not _vision_clear(eye, me, distance):
		return
	_alert(unit)
	unit.avatar.rotation.y = atan2(-delta.x, -delta.z)
	if unit.fire_delay > 0:
		return
	var start: Vector3 = unit.position + Vector3.UP * unit.avatar.STANDING_BORE
	var aim := face if game.rng.randf() < 0.12 else me.torso_aim_from(start)
	if not _clear(start, aim):
		return
	unit.fire_delay = [2.5, 2.1, 1.7][difficulty]
	unit.muzzle_kick = 1
	var end := start + start.direction_to(aim) * (distance + 1.5)
	var query := PhysicsRayQueryParameters3D.create(start, end, 1 | Soldier.PLAYER)
	query.hit_from_inside = true
	var hit := trial_shot(get_world_3d().direct_space_state.intersect_ray(query), start, false)
	var impact: Vector3 = hit.get("position", end)
	game.sounds.enemy_fire(start)
	game._tracer(unit.avatar.muzzle_position(), PackedVector3Array([impact]), false, unit.visible)
	if hit.get("collider") and hit.collider.collision_layer == 1:
		game._sparks(impact, false)
	if hit.get("collider") == me:
		var head: bool = hit.shape == 0
		var rifle: Dictionary = game.WeaponData.GUNS[0]
		var result := me.hit(head, false, false, rifle.armor_power, rifle.heavy)
		say("中彈　" + result, 0.9)

func _rescue(dt: float) -> void:
	medic.velocity = Vector3.ZERO
	medic.avatar.treating = false
	var distance := medic.position.distance_to(me.position)
	if medic.condition != "ready" or me.condition != "down" or thrower.in_fire(me.position) or distance > 6.0 or not _clear(
			medic.position + Vector3.UP * 0.5, me.position + Vector3.UP * 0.5):
		medic_time = 0
		return
	var toward := medic.position.direction_to(me.position)
	medic.avatar.rotation.y = atan2(-toward.x, -toward.z)
	if distance > 1.5:
		medic_time = 0
		medic.velocity = toward * 3.0
		medic.move_and_slide()
		medic.position.y = 0.0
		return
	medic.avatar.treating = true
	medic_time += dt
	if medic_time >= 2.0:
		me.revive()
		game.sounds.alert.play()
		for unit in units:
			if unit.team == "enemy" and unit.alert:
				unit.fire_delay = maxf(unit.fire_delay, 1.3)
		medic_time = 0
		say("救護兵已救起你")
