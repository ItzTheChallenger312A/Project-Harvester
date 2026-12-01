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
		"test_slot_machine_spin",
	]:
		if call(t) != true:
			failed += 1
			push_error("FAIL %s: did not finish" % t)

	if await test_main_scene_lands_and_dummy_damage() != true:
		failed += 1
		push_error("FAIL test_main_scene_lands_and_dummy_damage: did not finish")


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, str(expected), str(actual)])


func test_hull_and_node_slots() -> bool:
	var gs: Node = root.get_node("GameState")
	gs.seed_starter_inventory()

	var crawler_stats: Dictionary = gs.get_effective_stats()
	assert_eq(str(crawler_stats["hull_name"]), "Sleigh-Crawler", "default hull name")
	assert_eq(int(crawler_stats["tech_slots"]), 4, "crawler base tech slots")

	# Equip Icebreaker-Tank and Festive Node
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

	# Equip Blizzard-Dasher
	for item in gs.inventory:
		if int(item["category"]) == gs.Category.HULL and str(item["key"]) == "blizzard_dasher":
			gs.equip_hull(int(item["id"]))
			break
	var dasher_stats: Dictionary = gs.get_effective_stats()
	assert_eq(bool(dasher_stats["can_dash"]), true, "dasher can dash")
	assert_eq(bool(dasher_stats["dash_mortar_bonus"]), true, "dasher mortar bonus")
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


func test_main_scene_lands_and_dummy_damage() -> bool:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	assert_eq(packed != null, true, "main.tscn loads")
	var main_inst: Node = packed.instantiate()
	root.add_child(main_inst)
	for i in range(45):
		await physics_frame
	var player: CharacterBody2D = main_inst.get_node("Player") as CharacterBody2D
	var dummy: StaticBody2D = main_inst.get_node("SandboxDummy") as StaticBody2D
	assert_eq(player.is_on_floor(), true, "player lands on winter ground")
	dummy.take_damage(25.0)
	assert_eq(dummy.last_damage, 25.0, "dummy records hit damage")
	main_inst.queue_free()
	await process_frame
	return true
