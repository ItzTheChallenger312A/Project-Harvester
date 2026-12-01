extends Node2D

signal sector_state_changed(info: Dictionary)

const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
const BOSS_SCENE: PackedScene = preload("res://scenes/boss_santa.tscn")
const LOOT_SCRIPT := preload("res://scripts/actors/loot_pickup.gd")
const GATE_SHADER := preload("res://shaders/gate_portal.gdshader")

const MAX_ACTIVE_FLYERS: int = 3
const MAX_ACTIVE_SNIPERS: int = 2
const MAX_ACTIVE_TOTAL: int = 8

var nav_grid: SectorNavGrid = SectorNavGrid.new()
var dynamic_nodes: Array[Node] = []
var spawn_queue: Array[Dictionary] = []
var active_enemies: Array[Node2D] = []

var gate_area: Area2D
var gate_sprite: Sprite2D
var gate_shader: ShaderMaterial
var gate_unlocked: bool = false
var gate_locked_backtrack: bool = false

var crate_area: Area2D
var active_boss: Node2D = null
var boss_title: String = ""
var judgment_active: bool = false
var judgment_timer: float = 0.0
var _spawn_tick: float = 0.0


func _ready() -> void:
	var main_node: Node = get_parent()
	if main_node:
		var cam: Camera2D = main_node.get_node_or_null("Camera2D") as Camera2D
		var jm: Node = get_node_or_null("/root/JuiceManager")
		if cam and jm:
			jm.register_camera(cam)
		var player: Node = main_node.get_node_or_null("Player")
		if player and player.has_signal("player_died"):
			player.player_died.connect(_on_player_died)
	GameState.sector_changed.connect(_on_sector_changed)
	var am: Node = get_node_or_null("/root/AudioManager")
	if am:
		am.play_music("combat")
	call_deferred("build_current_sector")


func _on_sector_changed() -> void:
	build_current_sector()


func _on_player_died() -> void:
	GameState.current_hp = float(GameState.get_effective_stats()["max_hp"])
	GameState.currencies_changed.emit()
	var player: Node2D = get_parent().get_node_or_null("Player") as Node2D
	if player:
		player.global_position = Vector2(220.0, 580.0)
	build_current_sector()


func _clear_dynamic() -> void:
	for n: Node in dynamic_nodes:
		if is_instance_valid(n):
			n.queue_free()
	dynamic_nodes.clear()
	spawn_queue.clear()
	active_enemies.clear()
	active_boss = null
	boss_title = ""
	gate_unlocked = false
	judgment_active = false
	judgment_timer = 0.0
	gate_area = null
	crate_area = null


func build_current_sector() -> void:
	_clear_dynamic()
	var main_node: Node = get_parent()
	if main_node == null:
		return

	var dummy: Node2D = main_node.get_node_or_null("SandboxDummy") as Node2D
	if dummy:
		dummy.visible = GameState.sandbox_mode
		dummy.set_process(GameState.sandbox_mode)
		if dummy.has_node("CollisionShape2D"):
			(dummy.get_node("CollisionShape2D") as CollisionShape2D).set_deferred("disabled", not GameState.sandbox_mode)

	var sky: ColorRect = main_node.get_node_or_null("BackgroundLayer/WinterSky") as ColorRect
	if sky:
		var sky_colors: Array[Color] = [
			Color(0.08, 0.12, 0.20, 1.0),
			Color(0.08, 0.12, 0.20, 1.0), # Z1 Frozen Scrapyard
			Color(0.07, 0.14, 0.24, 1.0), # Z2 Frostbite Quarry
			Color(0.14, 0.11, 0.18, 1.0), # Z3 Kinetic Toy Workshop
			Color(0.16, 0.07, 0.11, 1.0), # Z4 North Pole Core
		]
		sky.color = sky_colors[clampi(GameState.current_zone, 1, 4)]

	# Rebuild NavGrid, Camera bounds & tiered procedural terrain
	nav_grid = SectorNavGrid.new(Vector2i(88, 28), Vector2(32.0, 32.0))
	nav_grid.set_solid_rect(Rect2(0.0, 630.0, 2800.0, 64.0))
	var cam: Node = main_node.get_node_or_null("Camera2D")
	if cam and cam.has_method("set_bounds"):
		cam.set_bounds(Rect2(0.0, 0.0, 2800.0, 820.0))

	_spawn_sector_platforms(main_node)
	_spawn_forward_gate(main_node)

	var tier: int = maxi(int(GameState.ZONE_DEFS[GameState.current_zone - 1]["base_tier"]), GameState.boost_tier)
	if GameState.mode_id == "boss_rush":
		_spawn_final_boss(main_node, maxi(tier, 5))
	elif GameState.mode_id == "endless":
		GameState.endless_wave += 1
		_queue_endless_wave(tier + GameState.endless_wave / 3)
	else:
		_populate_campaign_sector(main_node, tier)

	# Secret enemies (Spectrum in Z1, Voltheart in Z2) in high ceiling alcove
	if GameState.current_zone == 1 and GameState.current_sector >= 2:
		_spawn_enemy_now(main_node, "spectrum", tier, Vector2(1820.0, 190.0))
	elif GameState.current_zone == 2 and GameState.current_sector >= 2:
		_spawn_enemy_now(main_node, "voltheart", tier, Vector2(1820.0, 190.0))

	# One-way backtrack lock info (Corebound §1: S3 locks S1, S4 locks S2)
	gate_locked_backtrack = (GameState.current_sector >= 3)
	_emit_state()


func _spawn_sector_platforms(main_node: Node) -> void:
	# Tiered elevation & one-way stairs across the 2800px run
	var steps: Array[Dictionary] = [
		{"pos": Vector2(560.0, 585.0), "size": Vector2(120.0, 18.0), "one_way": true},
		{"pos": Vector2(700.0, 535.0), "size": Vector2(120.0, 18.0), "one_way": true},
		{"pos": Vector2(850.0, 485.0), "size": Vector2(150.0, 18.0), "one_way": true},
		{"pos": Vector2(1180.0, 540.0), "size": Vector2(260.0, 26.0), "one_way": false},
		{"pos": Vector2(1480.0, 440.0), "size": Vector2(220.0, 18.0), "one_way": true},
		{"pos": Vector2(1780.0, 350.0), "size": Vector2(240.0, 18.0), "one_way": true},
		{"pos": Vector2(2080.0, 460.0), "size": Vector2(200.0, 18.0), "one_way": true},
		{"pos": Vector2(2260.0, 565.0), "size": Vector2(140.0, 18.0), "one_way": true},
	]
	for st: Dictionary in steps:
		var pos: Vector2 = st["pos"] as Vector2
		var sz: Vector2 = st["size"] as Vector2
		var one_way: bool = bool(st["one_way"])
		pos.y += float((GameState.current_sector * 13) % 24 - 12)

		var sb := StaticBody2D.new()
		sb.collision_layer = 64 if one_way else 2
		sb.position = pos
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = sz
		cs.shape = rect
		cs.one_way_collision = one_way
		sb.add_child(cs)

		var body_vis := ColorRect.new()
		body_vis.offset_left = -sz.x * 0.5
		body_vis.offset_top = -sz.y * 0.5
		body_vis.offset_right = sz.x * 0.5
		body_vis.offset_bottom = sz.y * 0.5
		body_vis.color = Color(0.40, 0.58, 0.76, 1.0) if one_way else Color(0.28, 0.42, 0.58, 1.0)
		sb.add_child(body_vis)

		var snow_cap := ColorRect.new()
		snow_cap.offset_left = -sz.x * 0.5
		snow_cap.offset_top = -sz.y * 0.5
		snow_cap.offset_right = sz.x * 0.5
		snow_cap.offset_bottom = -sz.y * 0.5 + 5.0
		snow_cap.color = Color(0.92, 0.97, 1.0, 1.0)
		sb.add_child(snow_cap)

		main_node.add_child(sb)
		dynamic_nodes.append(sb)
		if not one_way:
			nav_grid.set_solid_rect(Rect2(pos.x - sz.x * 0.5, pos.y - sz.y * 0.5, sz.x, sz.y))


func _spawn_forward_gate(main_node: Node) -> void:
	gate_area = Area2D.new()
	gate_area.position = Vector2(2620.0, 588.0)
	gate_area.collision_layer = 0
	gate_area.collision_mask = 1
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(44.0, 76.0)
	cs.shape = rect
	gate_area.add_child(cs)

	gate_sprite = Sprite2D.new()
	if ResourceLoader.exists("res://assets/sprites/gate_portal.png"):
		gate_sprite.texture = load("res://assets/sprites/gate_portal.png") as Texture2D
	gate_shader = ShaderMaterial.new()
	gate_shader.shader = GATE_SHADER
	gate_shader.set_shader_parameter("gate_open", false)
	gate_shader.set_shader_parameter("portal_color", GameState.get_core_tint())
	gate_sprite.material = gate_shader
	gate_area.add_child(gate_sprite)

	var lbl := Label.new()
	lbl.name = "GateLabel"
	lbl.position = Vector2(-50.0, -56.0)
	lbl.custom_minimum_size = Vector2(100.0, 18.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.text = "GATE LOCKED"
	gate_area.add_child(lbl)

	gate_area.body_entered.connect(_on_gate_entered)
	main_node.add_child(gate_area)
	dynamic_nodes.append(gate_area)


func _populate_campaign_sector(main_node: Node, tier: int) -> void:
	var z: int = GameState.current_zone
	var s: int = GameState.current_sector

	if s == 4:
		if z == 4:
			_spawn_final_boss(main_node, tier)
		else:
			var boss_type: String = str(GameState.ZONE_DEFS[z - 1]["boss"])
			_spawn_enemy_now(main_node, boss_type, tier, Vector2(960.0, 520.0))
			_queue_enemy("scrap_box", tier, Vector2(760.0, 560.0))
		return

	# Judgment Wave in Z2 S2 and Z3 S2
	if (z == 2 or z == 3) and s == 2:
		judgment_active = true
		judgment_timer = 30.0
		_queue_enemy("thumper", tier, Vector2(820.0, 560.0))
		_queue_enemy("flareling", tier, Vector2(940.0, 290.0))
		_queue_enemy("icicle_sentry", tier, Vector2(680.0, 260.0))
		_queue_enemy("springling", tier, Vector2(1020.0, 560.0))
		return

	var base_pool: Array[String] = ["scrap_box", "springling"]
	if z == 2:
		base_pool = ["springling", "icicle_sentry", "flareling"]
	elif z == 3:
		base_pool = ["thumper", "icicle_sentry", "flareling"]
	elif z == 4:
		base_pool = ["thumper", "pyroclast", "flareling", "icicle_sentry"]

	if GameState.boost_tier >= 3 and not ("flareling" in base_pool):
		base_pool.append("flareling")
	if GameState.boost_tier >= 5 and not ("pyroclast" in base_pool):
		base_pool.append("pyroclast")

	var total_count: int = 2 + s if (z > 1 or s > 1) else 2
	for i in range(total_count):
		var arch: String = base_pool[i % base_pool.size()]
		var spawn_y: float = 260.0 if (arch in ["flareling", "icicle_sentry", "pyroclast"]) else 560.0
		_queue_enemy(arch, tier, Vector2(920.0 + float(i * 290), spawn_y))


func _queue_endless_wave(tier: int) -> void:
	var pool: Array[String] = ["scrap_box", "springling", "icicle_sentry", "flareling", "thumper", "pyroclast"]
	var count: int = mini(4 + GameState.endless_wave, 10)
	for i in range(count):
		var arch: String = pool[i % pool.size()]
		var sy: float = 270.0 if (arch in ["flareling", "icicle_sentry", "pyroclast"]) else 560.0
		_queue_enemy(arch, tier, Vector2(640.0 + float((i % 5) * 110), sy))


func _queue_enemy(arch: String, tier: int, pos: Vector2) -> void:
	spawn_queue.append({"archetype": arch, "tier": tier, "pos": pos})


func _process(delta: float) -> void:
	if judgment_active:
		judgment_timer = maxf(judgment_timer - delta, 0.0)
		if judgment_timer <= 0.0 and active_non_secret_count() > 0:
			judgment_active = false
			_emit_state()

	_spawn_tick -= delta
	if _spawn_tick <= 0.0 and not spawn_queue.is_empty():
		_spawn_tick = 0.25
		_flush_spawn_queue()

	_check_sector_clear()


func _flush_spawn_queue() -> void:
	var main_node: Node = get_parent()
	if main_node == null:
		return
	var counts: Dictionary = count_active_by_role()
	if int(counts["total"]) >= MAX_ACTIVE_TOTAL:
		return

	for i in range(spawn_queue.size()):
		var item: Dictionary = spawn_queue[i]
		var arch: String = str(item["archetype"])
		var def: Dictionary = load("res://scripts/actors/enemy_base.gd").ARCHETYPES.get(arch, {})
		if bool(def.get("flying", false)) and int(counts["flyers"]) >= MAX_ACTIVE_FLYERS:
			continue
		if bool(def.get("sniper", false)) and int(counts["snipers"]) >= MAX_ACTIVE_SNIPERS:
			continue
		spawn_queue.remove_at(i)
		_spawn_enemy_now(main_node, arch, int(item["tier"]), item["pos"] as Vector2)
		return


func count_active_by_role() -> Dictionary:
	var flyers: int = 0
	var snipers: int = 0
	var total: int = 0
	for e: Node2D in active_enemies:
		if not is_instance_valid(e):
			continue
		total += 1
		if bool(e.get("is_flying")):
			flyers += 1
		if bool(e.get("is_sniper")):
			snipers += 1
	return {"flyers": flyers, "snipers": snipers, "total": total}


func active_non_secret_count() -> int:
	var c: int = 0
	for e: Node2D in active_enemies:
		if is_instance_valid(e) and not bool(e.get("is_secret")):
			c += 1
	if active_boss != null and is_instance_valid(active_boss):
		c += 1
	for item: Dictionary in spawn_queue:
		c += 1
	return c


func _spawn_enemy_now(main_node: Node, arch: String, tier: int, pos: Vector2) -> Node2D:
	var e := ENEMY_SCENE.instantiate() as Node2D
	e.position = pos
	main_node.call_deferred("add_child", e)
	e.call_deferred("setup", arch, tier, nav_grid)
	if e.has_signal("enemy_defeated"):
		e.enemy_defeated.connect(_on_enemy_defeated)
	active_enemies.append(e)
	dynamic_nodes.append(e)
	return e


func _spawn_final_boss(main_node: Node, tier: int) -> void:
	var boss := BOSS_SCENE.instantiate() as Node2D
	boss.position = Vector2(960.0, 520.0)
	main_node.call_deferred("add_child", boss)
	boss.call_deferred("setup", tier)
	if boss.has_signal("boss_phase_changed"):
		boss.boss_phase_changed.connect(func(_ph: int, title: String) -> void:
			boss_title = title
			_emit_state()
		)
	if boss.has_signal("boss_defeated"):
		boss.boss_defeated.connect(func() -> void:
			active_boss = null
			_spawn_end_crate(main_node)
			_check_sector_clear()
		)
	active_boss = boss
	dynamic_nodes.append(boss)


func _on_enemy_defeated(enemy: Node2D, _is_secret: bool) -> void:
	active_enemies.erase(enemy)
	_check_sector_clear()


func _check_sector_clear() -> void:
	if gate_unlocked:
		return
	if active_non_secret_count() > 0:
		_emit_state()
		return

	gate_unlocked = true
	if gate_shader:
		gate_shader.set_shader_parameter("gate_open", true)
	if gate_area:
		var lbl: Label = gate_area.get_node_or_null("GateLabel") as Label
		if lbl:
			lbl.text = "ENTER GATE"

	var player: Node = get_parent().get_node_or_null("Player")
	if player and player.has_method("bank_all_drone_loot"):
		player.bank_all_drone_loot()

	if judgment_active:
		judgment_active = false
		GameState.add_shards(2)
		GameState.add_originite(3)
		var stone_pool: Array[String] = ["omen_stone", "special_stone", "mastery_stone"]
		GameState.fate_stones.append(stone_pool[randi() % stone_pool.size()])
		GameState.currencies_changed.emit()

	if GameState.current_sector == 4 and crate_area == null:
		_spawn_end_crate(get_parent())

	_emit_state()


func _spawn_end_crate(main_node: Node) -> void:
	if main_node == null or crate_area != null:
		return
	crate_area = Area2D.new()
	crate_area.position = Vector2(2480.0, 598.0)
	crate_area.collision_layer = 0
	crate_area.collision_mask = 1
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(44.0, 40.0)
	cs.shape = rect
	crate_area.add_child(cs)
	var sp := Sprite2D.new()
	if ResourceLoader.exists("res://assets/sprites/crate_winter.png"):
		sp.texture = load("res://assets/sprites/crate_winter.png") as Texture2D
	crate_area.add_child(sp)
	var lbl := Label.new()
	lbl.text = "READY"
	lbl.position = Vector2(-28.0, -40.0)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
	crate_area.add_child(lbl)

	crate_area.body_entered.connect(func(body: Node) -> void:
		if body and body.is_in_group("player") and crate_area != null:
			_open_zone_crate()
	)
	main_node.call_deferred("add_child", crate_area)
	dynamic_nodes.append(crate_area)


func _open_zone_crate() -> void:
	if crate_area == null:
		return
	crate_area.queue_free()
	crate_area = null
	var z_def: Dictionary = GameState.ZONE_DEFS[GameState.current_zone - 1]
	var pool: Array = z_def["pool"]
	var tier: int = maxi(int(z_def["base_tier"]), GameState.boost_tier)
	var pick: String = str(pool[randi() % pool.size()])
	var cat: int = GameState.Category.WEAPON if GameState.WEAPON_DEFS.has(pick) else GameState.Category.TECH
	GameState.add_part(cat as GameState.Category, pick, mini(tier + (1 if randf() < 0.25 else 0), 8), false)
	GameState.add_tokens(2)
	GameState.add_shards(2)
	GameState.add_essence(3)
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.spawn_floating_text(get_parent(), Vector2(1050.0, 560.0), "%s OPENED!" % str(z_def["crate"]), WinterUITheme.BORDER_GOLD)


func _on_gate_entered(body: Node) -> void:
	if not gate_unlocked or body == null or not body.is_in_group("player"):
		return
	call_deferred("_advance_next_sector")


func _advance_next_sector() -> void:
	if GameState.mode_id == "endless":
		GameState.advance_sector_reset()
		build_current_sector()
		return
	if GameState.mode_id == "boss_rush":
		GameState.add_tokens(2)
		GameState.advance_sector_reset()
		build_current_sector()
		return

	if GameState.current_sector < 4:
		GameState.current_sector += 1
		GameState.sandbox_mode = false
		GameState.add_tokens(1)
	else:
		var cleared_tier: int = maxi(int(GameState.ZONE_DEFS[GameState.current_zone - 1]["base_tier"]), GameState.boost_tier)
		GameState.unlock_zone(mini(GameState.current_zone + 1, 4), cleared_tier)
		if GameState.current_zone < 4:
			GameState.current_zone += 1
			GameState.current_sector = 1
			GameState.add_tokens(2)
		else:
			GameState.current_sector = 1

	var player: Node2D = get_parent().get_node_or_null("Player") as Node2D
	if player:
		player.global_position = Vector2(220.0, 580.0)
	GameState.advance_sector_reset()


func _emit_state() -> void:
	var z_name: String = str(GameState.ZONE_DEFS[GameState.current_zone - 1]["name"])
	sector_state_changed.emit({
		"zone": GameState.current_zone,
		"zone_name": z_name,
		"sector": GameState.current_sector,
		"boost": GameState.boost_tier,
		"remaining": active_non_secret_count(),
		"gate_open": gate_unlocked,
		"backtrack_locked": gate_locked_backtrack,
		"judgment": judgment_active,
		"judgment_time": judgment_timer,
		"boss_hp": float(active_boss.get("hp")) if (active_boss and is_instance_valid(active_boss)) else 0.0,
		"boss_max_hp": float(active_boss.get("max_hp")) if (active_boss and is_instance_valid(active_boss)) else 0.0,
		"boss_title": boss_title,
	})
