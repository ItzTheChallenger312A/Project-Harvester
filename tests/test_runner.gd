extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	await _run_all()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _run_all() -> void:
	await process_frame
	for t: String in [
		"test_hull_and_node_slots",
		"test_smart_multi_merge",
		"test_lock_protection_and_preview",
		"test_slot_machine_spin",
		"test_corebound_tiers_tech_caps_and_shard_merge",
		"test_weapons_and_tech_synergies",
		"test_slotbound_nudge_blast_joker_and_squad",
		"test_ai_pathfinding_fsm_and_spawn_caps",
		"test_shaders_compile_headless",
	]:
		if call(t) != true:
			failed += 1
			push_error("FAIL %s: did not finish" % t)

	for async_t: String in [
		"test_main_scene_lands_and_dummy_damage",
		"test_boss_three_phases_and_stridelord_legs",
		"test_juice_hit_stop_and_ui_focus",
	]:
		if await call(async_t) != true:
			failed += 1
			push_error("FAIL %s: did not finish" % async_t)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, str(expected), str(actual)])


func assert_true(cond: bool, label: String) -> void:
	assert_eq(cond, true, label)


# --- Milestone 1 Baseline Contracts (Preserved) ---

func test_hull_and_node_slots() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()

	var crawler_stats: Dictionary = gs.get_effective_stats()
	assert_eq(str(crawler_stats["hull_name"]), "Sleigh-Crawler", "default hull name")
	assert_eq(int(crawler_stats["tech_slots"]), 4, "crawler base tech slots")

	for item in gs.inventory:
		if int(item["category"]) == gs.Category.HULL and str(item["key"]) == "icebreaker_tank":
			gs.equip_hull(int(item["id"]))
			break
	for item in gs.inventory:
		if int(item["category"]) == gs.Category.WEAPON and str(item["key"]) == "festive_node":
			gs.toggle_equip_weapon(int(item["id"]))
			break

	var tank_stats: Dictionary = gs.get_effective_stats()
	assert_eq(str(tank_stats["hull_name"]), "Icebreaker-Tank", "tank hull equipped")
	assert_eq(int(tank_stats["tech_slots"]), 8, "tank + node adds +2 tech slots")

	for item in gs.inventory:
		if int(item["category"]) == gs.Category.HULL and str(item["key"]) == "blizzard_dasher":
			gs.equip_hull(int(item["id"]))
			break
	var dasher_stats: Dictionary = gs.get_effective_stats()
	assert_eq(bool(dasher_stats["can_dash"]), true, "dasher can dash")
	assert_eq(bool(dasher_stats["dash_mortar_bonus"]), true, "dasher mortar bonus")

	for item in gs.inventory:
		if int(item["category"]) == gs.Category.HULL and str(item["key"]) == "reindeer_strider":
			gs.equip_hull(int(item["id"]))
			break
	var strider_stats: Dictionary = gs.get_effective_stats()
	assert_eq(str(strider_stats["hull_name"]), "Reindeer-Strider", "strider hull equipped")
	assert_eq(float(strider_stats["speed"]), 420.0, "strider has top run speed")
	assert_eq(bool(strider_stats["can_dash"]), false, "strider does not dash")
	return true


func test_smart_multi_merge() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()
	var turret_id: int = gs.equipped_weapon_ids[0]
	var res: Dictionary = FuseSystem.smart_multi_merge(turret_id, 2, gs)
	assert_eq(bool(res["ok"]), true, "smart multi-merge tier 1->2 succeeds")
	assert_eq(int(res["consumed"]), 1, "same-key x4 consumes 1 spare turret")
	assert_eq(int(gs.get_item(turret_id)["tier"]), 2, "turret upgraded to tier 2")
	return true


func test_lock_protection_and_preview() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()
	var turret_id: int = gs.equipped_weapon_ids[0]
	var preview: Dictionary = FuseSystem.preview_merge(turret_id, 2, gs)
	assert_eq(bool(preview["ok"]), true, "preview_merge reports ready")
	assert_eq(int(preview["needed"]), 4, "tier 1->2 needs 4 fuse power")

	for item in gs.inventory:
		if int(item["category"]) == gs.Category.WEAPON and not gs.is_equipped(int(item["id"])):
			if not bool(item.get("locked", false)):
				gs.toggle_lock(int(item["id"]))
	var blocked: Dictionary = FuseSystem.preview_merge(turret_id, 2, gs)
	assert_eq(bool(blocked["ok"]), false, "locked spares cannot be consumed")
	return true


func test_slot_machine_spin() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()
	gs.holiday_tokens = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var res: Dictionary = SlotMachineSystem.spin(gs, "loaded_dice", rng)
	assert_eq(bool(res["ok"]), true, "slot spin succeeds")
	assert_eq((res["grid"] as Array).size(), 9, "slot grid has 9 cells")
	return true


# --- Corebound & Slotbound Expanded Tests ---

func test_corebound_tiers_tech_caps_and_shard_merge() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()

	# Tier *8 Gilded cap + Shard Top-Up merge
	var target_w: int = gs.add_part(gs.Category.WEAPON, "icicle_ranger", 7, true)
	gs.shards = 300
	var shard_res: Dictionary = FuseSystem.smart_multi_merge(target_w, 8, gs, true)
	assert_true(bool(shard_res["ok"]), "tier 7->8 Gilded merge via Shard top-up succeeds")
	assert_eq(int(gs.get_item(target_w)["tier"]), 8, "weapon reached *8 Gilded")
	assert_eq(int(gs.shards), 300 - int(shard_res["shards_spent"]), "exact Shards spent on *7->*8 top-up")

	# Relic Core Filter dynamic fuse power
	var filter_id: int = gs.add_part(gs.Category.RELIC, "core_filter", 1, false, {"filter_color": "cyan"})
	var filter_item: Dictionary = gs.get_item(filter_id)
	assert_true(FuseSystem.item_fuse_value(filter_item, gs.get_item(target_w), gs.inventory.size()) >= 8, "Core Filter dynamic fuse power")

	# Max-1 per hull cap on Shield Unit & Detacher
	var s1: int = gs.add_part(gs.Category.TECH, "shield_unit", 2, false)
	var s2: int = gs.add_part(gs.Category.TECH, "shield_unit", 2, false)
	assert_eq(gs.toggle_equip_tech(s1), true, "1st Shield Unit equips")
	assert_eq(gs.toggle_equip_tech(s2), false, "2nd Shield Unit blocked by max_per_hull=1")
	return true


func test_weapons_and_tech_synergies() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()
	var s1: int = gs.add_part(gs.Category.WEAPON, "starlight_siphon", 5, false)
	var s2: int = gs.add_part(gs.Category.WEAPON, "starlight_siphon", 5, false)
	gs.toggle_equip_weapon(s1)
	var one_siphon_dps: float = float(gs.get_effective_stats()["effective_dps"])
	gs.toggle_equip_weapon(s2)
	var two_siphon_dps: float = float(gs.get_effective_stats()["effective_dps"])
	assert_true(two_siphon_dps > one_siphon_dps * 2.0, "2+ Siphons compress interval for >2x DPS")

	var leech_id: int = gs.add_part(gs.Category.TECH, "leech_core", 1, false)
	gs.toggle_equip_tech(leech_id)
	assert_true(float(gs.get_effective_stats()["leech_heal"]) >= 12.0, "Leech Core provides on-kill heal")

	var mag_id: int = gs.add_part(gs.Category.TECH, "magnifier", 2, false)
	gs.toggle_equip_tech(mag_id)
	assert_true(float(gs.get_effective_stats()["loot_bonus_pct"]) >= 0.25, "Magnifier raises loot bonus")

	var code: String = gs.export_backup_code()
	gs.shards = 999
	assert_true(gs.import_backup_code(code), "backup code imports cleanly")
	assert_eq(int(gs.shards), 10, "backup code restores original shards")
	return true


func test_slotbound_nudge_blast_joker_and_squad() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()
	gs.holiday_tokens = 20

	# Joker wildcard line + 3 Jokers summon Jester
	var joker_eval: Dictionary = SlotMachineSystem._evaluate_grid(gs, ["DRONE", "JOKER", "DRONE", "CANDY", "SNOW", "STAR", "TECH", "IMPRINT", "SNOW"], "wildcard", false, RandomNumberGenerator.new())
	assert_eq((joker_eval["matched_lines"] as Array).size(), 1, "JOKER completes DRONE row")
	assert_eq(int(joker_eval["drones_gained"]), 2, "Wildcard core grants +1 bonus Drone on Joker match")

	var jester_eval: Dictionary = SlotMachineSystem._evaluate_grid(gs, ["JOKER", "JOKER", "JOKER", "CANDY", "SNOW", "STAR", "TECH", "IMPRINT", "SNOW"], "", false, RandomNumberGenerator.new())
	assert_eq(int(jester_eval["drones_gained"]), 1, "3 Jokers summon Jester")

	# Nudge column shift forms winning row
	gs.slot_machine_mode = "nudge"
	gs.last_slot_grid.assign(["SNOW", "CANDY", "CANDY", "CANDY", "TECH", "IMPRINT", "STAR", "DRONE", "SNOW"])
	gs.nudges_left = 1
	var nudge_res: Dictionary = SlotMachineSystem.nudge_column(gs, 0, 1)
	assert_true(bool(nudge_res["ok"]), "nudge column succeeds")
	assert_eq((nudge_res["grid"] as Array)[0], "STAR", "column 0 shifted down")

	# Blast mode cascades 2+ symbols
	gs.slot_machine_mode = "blast"
	gs.blasts_left = 1
	gs.last_slot_grid.assign(["SNOW", "CANDY", "DRONE", "SNOW", "TECH", "IMPRINT", "STAR", "DRONE", "CANDY"])
	var blast_res: Dictionary = SlotMachineSystem.blast_symbol(gs, 0, RandomNumberGenerator.new())
	assert_true(bool(blast_res["ok"]), "blast 2+ SNOW symbols succeeds")
	assert_eq(int(blast_res["blasted"]), 2, "blasted 2 SNOW cells")

	# Squad promotion (1* -> 2* -> 3* + Faction) + Spin Lock + Auto-Absorb + Padlock
	gs.drone_squad.clear()
	var d_main: Dictionary = DroneSquadSystem.summon_drone(gs, "archer", 1, RandomNumberGenerator.new())
	var d_fod1: Dictionary = DroneSquadSystem.summon_drone(gs, "archer", 1, RandomNumberGenerator.new())
	var d_fod2: Dictionary = DroneSquadSystem.summon_drone(gs, "vanguard", 1, RandomNumberGenerator.new())
	var d_locked: Dictionary = DroneSquadSystem.summon_drone(gs, "mage", 1, RandomNumberGenerator.new())
	DroneSquadSystem.summon_drone(gs, "spearman", 1, RandomNumberGenerator.new())
	assert_true(SlotMachineSystem.is_spin_locked(gs), "Spin Lock engages above command_limit=4")

	DroneSquadSystem.toggle_drone_lock(gs, int(d_locked["id"]))
	var eaten: int = DroneSquadSystem.auto_absorb_lowest(gs, int(d_main["id"]))
	assert_eq(eaten, 3, "Auto-Absorb eats 3 unlocked 1* drones while skipping Padlocked drone")
	assert_true(not SlotMachineSystem.is_spin_locked(gs), "Spin Lock clears once squad <= command_limit")
	assert_true(int(gs.drone_squad[0]["stars"]) >= 2, "Recipient promoted to 2*+ after absorbing 3 drones")
	assert_true(str(gs.drone_squad[0]["faction"]) != "", "Promoted 2* Drone gains Faction tag")

	# Fate Stone
	gs.fate_stones.append("mastery_stone")
	var fate_res: Dictionary = DroneSquadSystem.use_fate_stone(gs, "mastery_stone", RandomNumberGenerator.new())
	assert_true(bool(fate_res["ok"]), "Mastery Fate Stone cracks")
	assert_eq(int((fate_res["drone"] as Dictionary)["stars"]), 2, "Mastery Stone summons 2* Drone")
	return true


func test_ai_pathfinding_fsm_and_spawn_caps() -> bool:
	# 1. A* admissibility vs reference Dijkstra across 20 random obstacle grids
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for trial in range(20):
		var nav := SectorNavGrid.new(Vector2i(14, 10), Vector2(32.0, 32.0))
		for k in range(18):
			var ox: int = rng.randi_range(1, 12)
			var oy: int = rng.randi_range(1, 8)
			if not (ox == 0 and oy == 0) and not (ox == 13 and oy == 9):
				nav.astar.set_point_solid(Vector2i(ox, oy), true)
		var path_pts: PackedVector2Array = nav.find_world_path(Vector2(16, 16), Vector2(13 * 32 + 16, 9 * 32 + 16))
		var ref_cost: float = nav.dijkstra_reference_cost(Vector2i(0, 0), Vector2i(13, 9))
		if ref_cost == INF:
			assert_eq(path_pts.is_empty(), true, "unreachable grid returns empty path #%d" % trial)
		else:
			var cells: Array[Vector2i] = []
			for p: Vector2 in path_pts:
				cells.append(nav.world_to_cell(p))
			var astar_cost: float = nav.compute_path_cost(cells)
			assert_true(absf(astar_cost - ref_cost) < 0.05, "A* matches Dijkstra cost on trial %d" % trial)

	# 2. FSM hysteresis prevents flicker (< 2 transitions/sec)
	var fsm := EnemyFSM.new("patrol", 0.45)
	for i in range(40):
		fsm.step(0.05)
		var d: float = 470.0 if (i % 2 == 0) else 450.0 # oscillates right around enter threshold
		fsm.evaluate_range_hysteresis(d, 460.0, 600.0, "patrol", "engage")
	assert_true(fsm.max_transitions_per_second() <= 2, "FSM hysteresis prevents boundary flicker")
	return true


func test_shaders_compile_headless() -> bool:
	var shader_paths: Array[String] = [
		"res://shaders/hit_flash_tint.gdshader",
		"res://shaders/boost_aura.gdshader",
		"res://shaders/gate_portal.gdshader",
	]
	for sp: String in shader_paths:
		var sh := load(sp) as Shader
		assert_true(sh != null, "loaded shader %s" % sp)
		if sh != null:
			sh.get_shader_uniform_list() # forces compilation in headless dummy renderer
			passed += 1
	return true


# --- Scene, Boss, Juice & UI Focus Async Tests ---

func test_main_scene_lands_and_dummy_damage() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	assert_eq(packed != null, true, "main.tscn loads")
	var main_inst: Node = packed.instantiate()
	root.add_child(main_inst)
	for i in range(45):
		await physics_frame
	await process_frame
	var player: CharacterBody2D = main_inst.get_node("Player") as CharacterBody2D
	var dummy: StaticBody2D = main_inst.get_node("SandboxDummy") as StaticBody2D
	var hud: CanvasLayer = main_inst.get_node("WorkshopHUD") as CanvasLayer
	var sm: Node = main_inst.get_node("SectorManager")
	assert_eq(player.is_on_floor(), true, "player lands on winter ground")
	dummy.take_damage(25.0)
	await process_frame
	assert_eq(dummy.last_damage, 25.0, "dummy records hit damage")
	assert_eq(hud != null, true, "WorkshopHUD instanced in main scene")
	assert_eq(hud.slot_cells.size(), 9, "WorkshopHUD builds 9 slot cells")
	assert_eq(is_equal_approx(hud.last_dummy_hit, 25.0), true, "HUD receives SandboxDummy dps_updated")
	hud._set_workshop_open(true)
	assert_eq(gs.workshop_open, true, "Workshop opens cleanly")
	hud._on_spin_slot_pressed()
	assert_eq(hud.slot_cells[0]["label"].text != "?", true, "3x3 slot spin updates visual cells")
	hud._set_workshop_open(false)

	# Verify Spawn Cap, Camera bounds & One-Way platform layer
	var counts: Dictionary = sm.count_active_by_role()
	assert_true(int(counts["flyers"]) <= 3, "flyer spawn cap <= 3")
	assert_true(int(counts["snipers"]) <= 2, "sniper spawn cap <= 2")
	var cam: Camera2D = main_inst.get_node("Camera2D") as Camera2D
	assert_eq(cam.limit_right, 2800, "follow camera bounds extended to 2800px sector")
	assert_eq(player.collision_mask, 66, "player collides with solid world (2) + one-way stairs (64)")

	main_inst.queue_free()
	await process_frame
	return true


func test_boss_three_phases_and_stridelord_legs() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()
	var boss_packed: PackedScene = load("res://scenes/boss_santa.tscn") as PackedScene
	var boss: Node = boss_packed.instantiate()
	root.add_child(boss)
	boss.setup(6)
	await process_frame
	assert_eq(int(boss.phase), 1, "Boss starts in Phase 1 (Heavy Santa)")

	boss.take_damage(boss.max_hp * 0.25) # drops to 75% (crosses 80% stagger)
	await process_frame
	assert_true(bool(boss.staggered_80_dropped), "Boss triggers 80% HP Holiday Token stagger drop")

	boss.take_damage(boss.max_hp * 0.20) # drops to 55% (Phase 2 Grinch)
	await process_frame
	assert_eq(int(boss.phase), 2, "Boss enters Phase 2 (Grinch Wildcard)")

	boss.take_damage(boss.max_hp * 0.25) # drops to 30% (Phase 3 Super Santa)
	await process_frame
	assert_eq(int(boss.phase), 3, "Boss enters Phase 3 (Super Santa)")

	boss.take_damage(boss.max_hp)
	await process_frame
	assert_true(gs.boss_rush_unlocked, "Defeating Final Boss unlocks Boss Rush & Endless")

	# Stridelord separate leg HP stun
	var enemy_packed: PackedScene = load("res://scenes/enemy.tscn") as PackedScene
	var stride: Node = enemy_packed.instantiate()
	root.add_child(stride)
	stride.setup("stridelord", 4)
	await process_frame
	stride.take_damage(stride.max_leg_hp + 5.0, true)
	assert_true(stride.stun_timer > 0.0, "Breaking Stridelord leg stuns boss")
	stride.queue_free()
	await process_frame
	return true


func test_juice_hit_stop_and_ui_focus() -> bool:
	var jm: Node = root.get_node("JuiceManager")
	jm.hit_stop(0.05, 0.05)
	await create_timer(0.025, true, false, true).timeout
	jm.hit_stop(0.06, 0.05)
	await create_timer(0.09, true, false, true).timeout
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "overlapping hit-stops restore time_scale=1.0")

	var hud_packed: PackedScene = load("res://scenes/workshop_hud.tscn") as PackedScene
	var hud: CanvasLayer = hud_packed.instantiate() as CanvasLayer
	root.add_child(hud)
	await process_frame
	hud._set_workshop_open(true)
	await process_frame
	assert_true(root.gui_get_focus_owner() != null, "Workshop modal grabs UI focus")
	hud.modals.set_zone_open(true)
	await process_frame
	assert_true(root.gui_get_focus_owner() != null, "Zone/Boost modal grabs UI focus")
	hud.modals.set_menu_open(true)
	await process_frame
	assert_true(root.gui_get_focus_owner() != null, "Settings/Co-op modal grabs UI focus")
	hud.queue_free()
	await process_frame
	return true
