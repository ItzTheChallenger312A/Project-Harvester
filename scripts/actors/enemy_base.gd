extends CharacterBody2D

signal enemy_defeated(enemy: Node2D, is_secret: bool)

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")
const LOOT_SCRIPT := preload("res://scripts/actors/loot_pickup.gd")
const BOOST_SHADER := preload("res://shaders/boost_aura.gdshader")

const ARCHETYPES: Dictionary = {
	"scrap_box": {"name": "Scrap Box", "hp": 65.0, "dmg": 12.0, "speed": 150.0, "flying": false, "sniper": false, "boss": false, "secret": false, "sprite": "res://assets/sprites/enemy_box.png", "drops": ["candy_turret", "hull_shred"]},
	"springling": {"name": "Springling", "hp": 55.0, "dmg": 10.0, "speed": 120.0, "flying": false, "sniper": false, "boss": false, "secret": false, "sprite": "res://assets/sprites/enemy_springling.png", "drops": ["candy_turret", "coil_spring"]},
	"icicle_sentry": {"name": "Icicle Sentry", "hp": 80.0, "dmg": 22.0, "speed": 0.0, "flying": false, "sniper": true, "boss": false, "secret": false, "sprite": "res://assets/sprites/enemy_sentry.png", "drops": ["icicle_ranger", "magnifier"]},
	"flareling": {"name": "Flareling", "hp": 75.0, "dmg": 14.0, "speed": 165.0, "flying": true, "sniper": false, "boss": false, "secret": false, "sprite": "res://assets/sprites/enemy_flareling.png", "drops": ["aurora_nova", "overdrive_cell"]},
	"thumper": {"name": "Nutcracker Thumper", "hp": 145.0, "dmg": 24.0, "speed": 95.0, "flying": false, "sniper": false, "boss": false, "secret": false, "sprite": "res://assets/sprites/enemy_thumper.png", "drops": ["festive_node", "spike_bumper"]},
	"pyroclast": {"name": "Pyroclast Sleigh", "hp": 160.0, "dmg": 20.0, "speed": 140.0, "flying": true, "sniper": false, "boss": false, "secret": false, "rideable": true, "sprite": "res://assets/sprites/enemy_pyroclast.png", "drops": ["ember_hearth", "icebreaker_tank"]},
	"spectrum": {"name": "Spectrum (Secret)", "hp": 120.0, "dmg": 0.0, "speed": 0.0, "flying": true, "sniper": false, "boss": false, "secret": true, "peaceful": true, "sprite": "res://assets/sprites/enemy_spectrum.png", "drops": []},
	"voltheart": {"name": "Voltheart (Secret)", "hp": 190.0, "dmg": 18.0, "speed": 0.0, "flying": true, "sniper": false, "boss": false, "secret": true, "sprite": "res://assets/sprites/enemy_voltheart.png", "drops": ["surge_ornament"]},
	"dreadnought": {"name": "Dreadnought", "hp": 360.0, "dmg": 16.0, "speed": 115.0, "flying": true, "sniper": false, "boss": true, "secret": false, "sprite": "res://assets/sprites/boss_dreadnought.png", "drops": ["candy_turret", "grapple_hook", "overdrive_cell"]},
	"orbital": {"name": "Orbital Core", "hp": 520.0, "dmg": 18.0, "speed": 135.0, "flying": true, "sniper": false, "boss": true, "secret": false, "sprite": "res://assets/sprites/boss_orbital.png", "drops": ["icicle_ranger", "overdrive_cell", "shield_unit"]},
	"stridelord": {"name": "Stridelord Mech", "hp": 840.0, "dmg": 24.0, "speed": 95.0, "flying": false, "sniper": false, "boss": true, "secret": false, "has_legs": true, "sprite": "res://assets/sprites/boss_stridelord.png", "drops": ["sleigh_crawler", "candy_turret", "hull_shred"]},
}

var archetype: String = "scrap_box"
var tier: int = 1
var is_flying: bool = false
var is_sniper: bool = false
var is_boss: bool = false
var is_secret: bool = false
var is_peaceful: bool = false
var is_rideable: bool = false
var has_legs: bool = false

var max_hp: float = 65.0
var hp: float = 65.0
var leg_hp: float = 0.0
var max_leg_hp: float = 0.0
var stun_timer: float = 0.0
var contact_dmg: float = 12.0

var blackboard: EnemyBlackboard = EnemyBlackboard.new()
var fsm: EnemyFSM = EnemyFSM.new("patrol", 0.35)
var nav_grid: SectorNavGrid = null
var cached_path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0
var repath_timer: float = 0.0
var sensor_timer: float = 0.0
var attack_timer: float = 0.8
var patrol_dir: float = -1.0

var chill_mult: float = 1.0
var chill_timer: float = 0.0
var burn_dps: float = 0.0
var burn_timer: float = 0.0
var flash_timer: float = 0.0
var _dead: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bar: ProgressBar = $HPBar
@onready var telegraph_line: Line2D = $TelegraphLine
var shader_mat: ShaderMaterial


func setup(p_archetype: String, p_tier: int = 1, p_nav: SectorNavGrid = null) -> void:
	archetype = p_archetype
	tier = clampi(p_tier, 1, 7)
	nav_grid = p_nav
	_apply_archetype()


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4 # enemies
	collision_mask = 2 | 64 # world + one_way_platforms
	_apply_archetype()


func _apply_archetype() -> void:
	var def: Dictionary = ARCHETYPES.get(archetype, ARCHETYPES["scrap_box"])
	is_flying = bool(def.get("flying", false))
	is_sniper = bool(def.get("sniper", false))
	is_boss = bool(def.get("boss", false))
	is_secret = bool(def.get("secret", false))
	is_peaceful = bool(def.get("peaceful", false))
	is_rideable = bool(def.get("rideable", false))
	has_legs = bool(def.get("has_legs", false))

	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING if (is_flying or is_sniper) else CharacterBody2D.MOTION_MODE_GROUNDED
	var hp_scale: float = pow(1.65, float(tier - 1))
	var dmg_scale: float = pow(1.38, float(tier - 1))
	max_hp = float(def["hp"]) * hp_scale
	hp = max_hp
	contact_dmg = float(def["dmg"]) * dmg_scale
	if has_legs:
		max_leg_hp = max_hp * 0.45
		leg_hp = max_leg_hp

	if sprite:
		var spr_path: String = str(def["sprite"])
		if ResourceLoader.exists(spr_path):
			sprite.texture = load(spr_path) as Texture2D
		shader_mat = ShaderMaterial.new()
		shader_mat.shader = BOOST_SHADER
		shader_mat.set_shader_parameter("boost_color", WinterUITheme.tier_color(tier))
		shader_mat.set_shader_parameter("boost_intensity", 0.75 if tier >= 2 else 0.0)
		sprite.material = shader_mat

	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = hp
		hp_bar.visible = not is_peaceful

	if telegraph_line:
		telegraph_line.visible = false


func is_peaceful_secret() -> bool:
	return is_peaceful


func get_contact_damage() -> float:
	if is_peaceful or stun_timer > 0.0:
		return 0.0
	return contact_dmg


func _physics_process(delta: float) -> void:
	if _dead:
		return

	if flash_timer > 0.0:
		flash_timer = maxf(flash_timer - delta, 0.0)
		if shader_mat:
			shader_mat.set_shader_parameter("flash_amount", flash_timer / 0.1)

	if chill_timer > 0.0:
		chill_timer -= delta
		if chill_timer <= 0.0:
			chill_mult = 1.0

	if burn_timer > 0.0:
		burn_timer -= delta
		take_damage(burn_dps * delta)
		if _dead:
			return

	if stun_timer > 0.0:
		stun_timer -= delta
		velocity.x = 0.0
		if not is_flying and not is_on_floor():
			velocity += get_gravity() * delta
		move_and_slide()
		return

	# Layer 1: Staggered 8 Hz perception
	sensor_timer -= delta
	if sensor_timer <= 0.0:
		sensor_timer = 0.125
		var player: Node2D = _find_player()
		blackboard.update_perception(global_position, get_rid(), get_world_2d().direct_space_state, player, 620.0, 0.125)

	# Layer 2: FSM decision with hysteresis
	fsm.step(delta)
	var dist: float = sqrt(blackboard.dist_sq) if blackboard.dist_sq < INF else INF
	fsm.evaluate_range_hysteresis(dist, 460.0, 600.0, "patrol", "engage")

	# Layer 3 & 4: Path & Steering
	_execute_behavior(delta)
	move_and_slide()


func _execute_behavior(delta: float) -> void:
	var def: Dictionary = ARCHETYPES.get(archetype, ARCHETYPES["scrap_box"])
	var spd: float = float(def["speed"]) * chill_mult
	var dmg: float = contact_dmg

	if not is_flying and not is_sniper:
		if not is_on_floor():
			velocity += get_gravity() * delta

	if is_peaceful:
		velocity = Vector2(0.0, sin(Time.get_ticks_msec() * 0.003) * 18.0)
		return

	if archetype == "voltheart":
		attack_timer -= delta * chill_mult
		if attack_timer <= 0.0 and blackboard.dist_sq <= 140.0 * 140.0:
			attack_timer = 1.6
			if blackboard.target and blackboard.target.has_method("take_damage"):
				blackboard.target.take_damage(dmg, (blackboard.target_pos - global_position).normalized() * 200.0)
		return

	if is_sniper:
		_run_sniper(delta, dmg)
		return

	if fsm.current_state == "patrol" or not blackboard.can_see:
		if is_on_wall():
			patrol_dir *= -1.0
		velocity.x = patrol_dir * spd * 0.55
		if is_flying:
			velocity.y = sin(Time.get_ticks_msec() * 0.004) * 28.0
		if telegraph_line:
			telegraph_line.visible = false
		return

	# Engage behavior
	var to_target: Vector2 = blackboard.target_pos - global_position
	var dir_x: float = signf(to_target.x) if absf(to_target.x) > 8.0 else patrol_dir
	if sprite:
		sprite.flip_h = (dir_x < 0.0)

	if is_flying:
		# A* waypoint steering for flyers (Flareling, Pyroclast, Dreadnought, Orbital)
		repath_timer -= delta
		if nav_grid != null and repath_timer <= 0.0:
			repath_timer = 0.35
			cached_path = nav_grid.find_world_path(global_position, blackboard.target_pos + Vector2(0.0, -70.0))
			path_index = 0
		if cached_path.size() > 1 and path_index < cached_path.size():
			var wp: Vector2 = cached_path[path_index]
			if global_position.distance_to(wp) <= maxf(20.0, spd * delta):
				path_index += 1
			var steer_dir: Vector2 = (wp - global_position).normalized()
			velocity = steer_dir * spd
		else:
			var desired_pos: Vector2 = blackboard.target_pos + Vector2(-dir_x * 160.0, -90.0)
			velocity = (desired_pos - global_position).normalized() * spd
	else:
		# Grounded enemies (Box, Springling, Thumper, Stridelord)
		if archetype == "springling":
			velocity.x = dir_x * spd if absf(to_target.x) > 190.0 else 0.0
			if is_on_floor() and absf(to_target.x) > 190.0 and attack_timer <= 0.4:
				velocity.y = -360.0
		else:
			velocity.x = dir_x * spd

	# Ranged attacks
	attack_timer -= delta * chill_mult
	if attack_timer <= 0.0:
		if archetype == "springling":
			_fire_enemy_bullet(Vector2(dir_x, 0.0), 420.0, dmg)
			attack_timer = 1.6
		elif archetype == "flareling":
			for ang: float in [-0.35, 0.35, PI - 0.35, PI + 0.35]:
				_fire_enemy_bullet(Vector2.RIGHT.rotated(ang), 340.0, dmg)
			attack_timer = 1.9
		elif archetype == "thumper" and is_on_floor():
			for sx: float in [-1.0, 1.0]:
				_fire_enemy_bullet(Vector2(sx, -0.25).normalized(), 320.0, dmg, 0.7)
			attack_timer = 2.1
		elif archetype == "pyroclast":
			_fire_enemy_bullet(Vector2(0.0, 1.0), 280.0, dmg)
			attack_timer = 1.4
		elif archetype == "dreadnought":
			var aim: Vector2 = to_target.normalized()
			_fire_enemy_bullet(aim.rotated(-0.14), 440.0, dmg)
			_fire_enemy_bullet(aim.rotated(0.14), 440.0, dmg)
			attack_timer = 1.35
		elif archetype == "orbital":
			for k in range(4):
				var a: float = float(k) * PI * 0.5 + Time.get_ticks_msec() * 0.002
				_fire_enemy_bullet(Vector2.RIGHT.rotated(a), 360.0, dmg)
			attack_timer = 1.45
		elif archetype == "stridelord":
			var aim_s: Vector2 = to_target.normalized()
			_fire_enemy_bullet(aim_s, 460.0, dmg, 0.2, 48.0)
			attack_timer = 1.55
		else:
			attack_timer = 1.5


func _run_sniper(delta: float, dmg: float) -> void:
	if not blackboard.can_see:
		if telegraph_line:
			telegraph_line.visible = false
		return
	attack_timer -= delta * chill_mult
	var aim: Vector2 = (blackboard.target_pos - global_position).normalized()
	if telegraph_line:
		telegraph_line.visible = true
		telegraph_line.points = PackedVector2Array([Vector2.ZERO, aim * 440.0])
		telegraph_line.width = 3.0 if GameState.high_contrast_telegraphs else 1.8
		telegraph_line.default_color = Color(1.0, 0.92, 0.22, 0.95) if GameState.high_contrast_telegraphs else Color(1.0, 0.35, 0.35, 0.78)
	if attack_timer <= 0.0:
		_fire_enemy_bullet(aim, 680.0, dmg)
		attack_timer = 2.4


func _fire_enemy_bullet(dir: Vector2, spd: float, dmg: float, grav: float = 0.0, aoe_r: float = 0.0) -> void:
	var p_node: Node = get_parent()
	if p_node == null:
		return
	var proj: Area2D = PROJECTILE_SCENE.instantiate() as Area2D
	p_node.add_child(proj)
	proj.setup(p_node.to_local(global_position), dir, spd, dmg, grav, Color(1.0, 0.42, 0.38, 1.0), {
		"enemy": true,
		"aoe_radius": aoe_r,
		"sprite": "res://assets/sprites/proj_icicle.png",
	})


func take_damage(amount: float, hit_leg: bool = false) -> void:
	if _dead or amount <= 0.0:
		return
	var mult: float = 1.5 if stun_timer > 0.0 else 1.0
	var applied: float = amount * mult
	hp = maxf(hp - applied, 0.0)
	if has_legs and hit_leg and leg_hp > 0.0:
		leg_hp = maxf(leg_hp - applied, 0.0)
		if leg_hp <= 0.0:
			stun_timer = 3.5
			var jm_l: Node = get_node_or_null("/root/JuiceManager")
			if jm_l:
				jm_l.spawn_floating_text(get_parent(), global_position, "LEG BROKEN! STUNNED!", Color(1.0, 0.86, 0.32, 1.0))

	flash_timer = 0.1
	if hp_bar:
		hp_bar.value = hp
		hp_bar.visible = true

	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm and is_boss:
		jm.add_trauma(0.18)

	if hp <= 0.0:
		_die()


func apply_chill(slow_ratio: float, duration: float) -> void:
	chill_mult = clampf(1.0 - slow_ratio, 0.35, 1.0)
	chill_timer = maxf(chill_timer, duration)


func apply_burn(dps: float, duration: float) -> void:
	burn_dps = maxf(burn_dps, dps)
	burn_timer = maxf(burn_timer, duration)


func _die() -> void:
	if _dead:
		return
	_dead = true
	var p: Node = _find_player()
	if p and p.has_method("on_enemy_killed"):
		p.on_enemy_killed()
	call_deferred("_spawn_drops_and_free")


func _spawn_drops_and_free() -> void:
	var p_node: Node = get_parent()
	if p_node != null:
		var stats: Dictionary = GameState.get_effective_stats()
		var loot_pct: float = float(stats.get("loot_bonus_pct", 0.0))
		var mult: float = 3.0 if is_boss else 2.0
		var total_pct: float = (0.55 + loot_pct) * mult
		var guaranteed_parts: int = int(floor(total_pct))
		if randf() < (total_pct - float(guaranteed_parts)):
			guaranteed_parts += 1
		if archetype == "voltheart":
			guaranteed_parts = maxi(guaranteed_parts, 1)

		var def: Dictionary = ARCHETYPES.get(archetype, ARCHETYPES["scrap_box"])
		var drop_pool: Array = def.get("drops", ["candy_turret"])
		if archetype == "spectrum":
			var filter_keys: Array[String] = ["pink", "lime", "yellow", "green", "orange", "purple", "white", "obsidian"]
			var pick_col: String = filter_keys[randi() % filter_keys.size()]
			_spawn_pickup(p_node, global_position, {"kind": LOOT_SCRIPT.PickupKind.RELIC_FILTER, "filter_color": pick_col})
		else:
			for i in range(guaranteed_parts):
				if drop_pool.is_empty():
					break
				var p_key: String = str(drop_pool[i % drop_pool.size()])
				if archetype == "voltheart" and i == 0:
					p_key = "surge_ornament"
				var cat: int = _infer_category(p_key)
				_spawn_pickup(p_node, global_position + Vector2(float(i - 1) * 18.0, -8.0), {
					"kind": LOOT_SCRIPT.PickupKind.PART,
					"category": cat,
					"key": p_key,
					"tier": clampi(tier, 1, 7),
				})
		if is_boss or randf() < 0.35:
			_spawn_pickup(p_node, global_position + Vector2(16.0, -12.0), {"kind": LOOT_SCRIPT.PickupKind.TOKEN, "amount": 2 if is_boss else 1})
		if is_boss or randf() < 0.28:
			_spawn_pickup(p_node, global_position + Vector2(-16.0, -12.0), {"kind": LOOT_SCRIPT.PickupKind.SHARD, "amount": 3 if is_boss else 1})

	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.feedback("large" if is_boss else "small", global_position, "explosion" if is_boss else "hit")
	enemy_defeated.emit(self, is_secret)
	queue_free()


func _spawn_pickup(parent_node: Node, world_pos: Vector2, opts: Dictionary) -> void:
	var pk := Area2D.new()
	pk.set_script(LOOT_SCRIPT)
	pk.position = parent_node.to_local(world_pos)
	pk.setup(opts)
	parent_node.add_child(pk)


func _infer_category(key: String) -> int:
	if GameState.HULL_DEFS.has(key):
		return GameState.Category.HULL
	if GameState.WEAPON_DEFS.has(key):
		return GameState.Category.WEAPON
	return GameState.Category.TECH


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node2D:
		return players[0] as Node2D
	return null
