extends CharacterBody2D

signal player_died

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")
const DRONE_COMPANION_SCRIPT := preload("res://scripts/actors/drone_companion.gd")
const HIT_SHADER := preload("res://shaders/hit_flash_tint.gdshader")

const HULL_COLORS: Dictionary = {
	"Sleigh-Crawler": Color(0.35, 0.92, 0.58, 1.0),
	"Blizzard-Dasher": Color(0.3, 0.85, 1.0, 1.0),
	"Icebreaker-Tank": Color(0.95, 0.55, 0.25, 1.0),
	"Reindeer-Strider": Color(0.96, 0.82, 0.35, 1.0),
}

@onready var hull_visual: ColorRect = $HullVisual
@onready var muzzle: Marker2D = $Muzzle

var sprite: Sprite2D
var shield_ring: Line2D
var beam_line: Line2D
var hurtbox: Area2D
var shader_mat: ShaderMaterial

var stats: Dictionary = {}
var jumps_used: int = 0
var facing: float = 1.0
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var weapon_cooldowns: Dictionary = {}

var shield_active: bool = false
var shield_recharge_timer: float = 0.0
var stand_still_timer: float = 0.0
var i_frames: float = 0.0
var flash_timer: float = 0.0
var slow_timer: float = 0.0
var ice_friction_mult: float = 1.0
var drop_through_timer: float = 0.0
var crosshair_node: Node2D
var active_drones: Array[Node2D] = []


func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	collision_layer = 1
	collision_mask = 2 | 64 # solid world + one_way_platforms
	_setup_visuals_and_hurtbox()
	GameState.loadout_changed.connect(_refresh_stats)
	GameState.squad_changed.connect(_rebuild_drones)
	_refresh_stats()
	_rebuild_drones()


func _setup_visuals_and_hurtbox() -> void:
	sprite = get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
		add_child(sprite)
	shader_mat = ShaderMaterial.new()
	shader_mat.shader = HIT_SHADER
	sprite.material = shader_mat

	shield_ring = Line2D.new()
	shield_ring.width = 2.5
	shield_ring.default_color = Color(0.38, 0.86, 1.0, 0.78)
	var pts: PackedVector2Array = []
	for i in range(25):
		var a: float = float(i) / 24.0 * TAU
		pts.append(Vector2(cos(a) * 28.0, sin(a) * 30.0))
	shield_ring.points = pts
	shield_ring.visible = false
	add_child(shield_ring)

	beam_line = Line2D.new()
	beam_line.width = 4.0
	beam_line.default_color = Color(0.65, 0.96, 1.0, 0.9)
	beam_line.visible = false
	add_child(beam_line)

	hurtbox = get_node_or_null("Hurtbox") as Area2D
	if hurtbox == null:
		hurtbox = Area2D.new()
		hurtbox.name = "Hurtbox"
		hurtbox.collision_layer = 0
		hurtbox.collision_mask = 4 # enemies
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(38.0, 50.0)
		cs.shape = rect
		hurtbox.add_child(cs)
		add_child(hurtbox)
	hurtbox.body_entered.connect(_on_hurtbox_body_entered)

	if DisplayServer.get_name() != "headless":
		crosshair_node = Node2D.new()
		crosshair_node.z_index = 40
		var ring := Line2D.new()
		ring.width = 1.8
		ring.default_color = Color(0.45, 0.92, 1.0, 0.88)
		var ch_pts: PackedVector2Array = []
		for i in range(13):
			var a: float = float(i) / 12.0 * TAU
			ch_pts.append(Vector2(cos(a) * 9.0, sin(a) * 9.0))
		ring.points = ch_pts
		crosshair_node.add_child(ring)
		var dot := ColorRect.new()
		dot.offset_left = -2.0
		dot.offset_top = -2.0
		dot.offset_right = 2.0
		dot.offset_bottom = 2.0
		dot.color = Color(1.0, 0.9, 0.35, 0.95)
		crosshair_node.add_child(dot)
		add_child(crosshair_node)


func _refresh_stats() -> void:
	stats = GameState.get_effective_stats()
	var hull_name: String = str(stats.get("hull_name", "Sleigh-Crawler"))
	var spr_path: String = str(stats.get("hull_sprite", ""))
	if sprite and spr_path != "" and ResourceLoader.exists(spr_path):
		sprite.texture = load(spr_path) as Texture2D
		sprite.visible = true
		if hull_visual:
			hull_visual.visible = false
	elif hull_visual:
		hull_visual.visible = true
		hull_visual.color = HULL_COLORS.get(hull_name, HULL_COLORS["Sleigh-Crawler"])
	if shader_mat:
		shader_mat.set_shader_parameter("core_tint", GameState.get_core_tint())
	_rebuild_drones()


func _rebuild_drones() -> void:
	for d: Node2D in active_drones:
		if is_instance_valid(d):
			if d.has_method("bank_carried_loot"):
				d.bank_carried_loot()
			d.queue_free()
	active_drones.clear()

	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var idx: int = 0
	if bool(stats.get("has_collector_drone", false)):
		var cd := Node2D.new()
		cd.set_script(DRONE_COMPANION_SCRIPT)
		cd.global_position = global_position + Vector2(-28.0, -32.0)
		parent_node.call_deferred("add_child", cd)
		cd.call_deferred("setup", self, idx, true, {})
		active_drones.append(cd)
		idx += 1

	for squad_d: Dictionary in GameState.drone_squad:
		var sd := Node2D.new()
		sd.set_script(DRONE_COMPANION_SCRIPT)
		sd.global_position = global_position + Vector2(28.0, -32.0)
		parent_node.call_deferred("add_child", sd)
		sd.call_deferred("setup", self, idx, false, squad_d)
		active_drones.append(sd)
		idx += 1


func bank_all_drone_loot() -> void:
	for d: Node2D in active_drones:
		if is_instance_valid(d) and d.has_method("bank_carried_loot"):
			d.bank_carried_loot()


func _physics_process(delta: float) -> void:
	if stats.is_empty():
		_refresh_stats()

	i_frames = maxf(i_frames - delta, 0.0)
	slow_timer = maxf(slow_timer - delta, 0.0)
	if drop_through_timer > 0.0:
		drop_through_timer = maxf(drop_through_timer - delta, 0.0)
		if drop_through_timer <= 0.0:
			collision_mask = 2 | 64
	if flash_timer > 0.0:
		flash_timer = maxf(flash_timer - delta, 0.0)
		if shader_mat:
			shader_mat.set_shader_parameter("flash_amount", flash_timer / 0.12)

	var fr_mult: float = float(stats.get("fire_rate_mult", 1.0))
	dash_cooldown = maxf(dash_cooldown - delta * fr_mult, 0.0)

	if dash_timer > 0.0:
		dash_timer -= delta
	else:
		if not is_on_floor():
			var grav_vec: Vector2 = get_gravity()
			# Snow Propeller glides when holding jump while descending
			if bool(stats.get("has_propeller", false)) and velocity.y > 0.0 and Input.is_action_pressed("jump"):
				velocity += grav_vec * 0.24 * delta
				velocity.y = minf(velocity.y, 130.0)
			else:
				velocity += grav_vec * delta
			coyote_timer = maxf(coyote_timer - delta, 0.0)
		else:
			jumps_used = 0
			coyote_timer = 0.10

	if GameState.workshop_open:
		if crosshair_node:
			crosshair_node.visible = false
		velocity.x = move_toward(velocity.x, 0.0, float(stats.get("speed", 260.0)) * delta * 8.0)
		move_and_slide()
		return

	# Continuous PC mouse aim + crosshair
	var aim_vec: Vector2 = _get_aim_direction()
	if absf(aim_vec.x) > 0.05:
		facing = signf(aim_vec.x)
		if sprite:
			sprite.flip_h = (facing < 0.0)
		if muzzle:
			muzzle.position.x = 24.0 * facing
	if crosshair_node:
		crosshair_node.visible = true
		crosshair_node.global_position = get_global_mouse_position()

	var dir: float = Input.get_axis("move_left", "move_right")
	if dir != 0.0 and DisplayServer.get_name() == "headless":
		facing = signf(dir)

	# Drop through one-way stairs/platforms with [S] / [Down]
	if Input.is_action_just_pressed("move_down") and is_on_floor():
		drop_through_timer = 0.18
		collision_mask = 2
		position.y += 2.0

	var move_speed: float = float(stats.get("speed", 260.0)) * (0.6 if slow_timer > 0.0 else 1.0)
	var accel: float = float(stats.get("accel", 2200.0))
	var friction: float = float(stats.get("friction", 2200.0)) * ice_friction_mult
	if dash_timer <= 0.0:
		if dir != 0.0:
			velocity.x = move_toward(velocity.x, dir * move_speed, accel * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, friction * delta)

	if sprite:
		var target_tilt: float = clampf(velocity.x / 3200.0, -0.09, 0.09)
		sprite.rotation = lerpf(sprite.rotation, target_tilt, clampf(delta * 14.0, 0.0, 1.0))

	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = 0.11
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)

	var max_jumps: int = 1 + int(stats.get("extra_jumps", 0))
	if jump_buffer_timer > 0.0:
		if coyote_timer > 0.0 or jumps_used < max_jumps:
			var is_air_hook: bool = not is_on_floor() and coyote_timer <= 0.0
			velocity.y = float(stats.get("jump_velocity", -520.0))
			jumps_used += 1
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			_on_jumped_effects(is_air_hook)

	# Dash (Blizzard-Dasher signature + Mortar synergy)
	if Input.is_action_just_pressed("dash") and bool(stats.get("can_dash", false)) and dash_cooldown <= 0.0:
		dash_timer = 0.16
		dash_cooldown = 0.75
		velocity.x = facing * move_speed * 2.4
		velocity.y = 0.0
		var jm: Node = get_node_or_null("/root/JuiceManager")
		if jm:
			jm.pop_scale(sprite if sprite and sprite.visible else self, Vector2(1.25, 0.78))
		var am: Node = get_node_or_null("/root/AudioManager")
		if am:
			am.play_sfx("dash")
		if bool(stats.get("dash_mortar_bonus", false)):
			_fire_dash_mortars()

	move_and_slide()
	_update_shield(delta, fr_mult)
	_process_weapons(delta)


func _on_jumped_effects(is_air_hook: bool) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx("jump")
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.pop_scale(sprite if sprite and sprite.visible else self, Vector2(0.82, 1.24))
	# Corebound Mortar fires on every Jump / Hookshot jump
	_fire_jump_mortars()
	if is_air_hook and jm:
		jm.spawn_floating_text(get_parent(), global_position, "Hook!", Color(0.65, 0.92, 1.0, 1.0))


func _update_shield(delta: float, fr_mult: float) -> void:
	var shield_max: float = float(stats.get("shield_max", 0.0))
	if shield_max <= 0.0:
		shield_active = false
		if shield_ring:
			shield_ring.visible = false
		return

	if shield_recharge_timer > 0.0:
		shield_recharge_timer = maxf(shield_recharge_timer - delta * fr_mult, 0.0)

	# Shield Unit activates only when standing still (Corebound §3.3)
	if velocity.length() < 12.0 and is_on_floor():
		stand_still_timer += delta
		if not shield_active and shield_recharge_timer <= 0.0 and stand_still_timer >= 0.35:
			shield_active = true
	else:
		stand_still_timer = 0.0
		shield_active = false

	if shield_ring:
		shield_ring.visible = shield_active


func _process_weapons(delta: float) -> void:
	var fire_rate_mult: float = float(stats.get("fire_rate_mult", 1.0))
	var dmg_mult: float = float(stats.get("dmg_mult", 1.0))
	var siphon_count: int = int(stats.get("siphon_count", 0))
	var firing: bool = Input.is_action_pressed("shoot")
	var any_beam_drawn: bool = false

	for wid in GameState.equipped_weapon_ids:
		var cd: float = float(weapon_cooldowns.get(wid, 0.0)) - delta
		if firing and cd <= 0.0:
			var w_item: Dictionary = GameState.get_item(wid)
			if w_item.is_empty():
				continue
			var w_key: String = str(w_item["key"])
			var w_def: Dictionary = GameState.WEAPON_DEFS.get(w_key, {})
			if bool(w_def.get("is_node", false)) or bool(w_def.get("is_surge", false)):
				continue

			var dmg: float = float(w_def.get("damage", 16.0)) * GameState.tier_multiplier(int(w_item["tier"])) * dmg_mult
			var spd: float = float(w_def.get("projectile_speed", 700.0))
			var grav: float = float(w_def.get("gravity_scale", 0.0))
			var aim_dir: Vector2 = _get_aim_direction()
			var tint: Color = GameState.get_core_tint()

			if bool(w_def.get("is_amp", false)):
				_fire_frost_amp(dmg, int(w_def.get("chain_count", 4)), float(w_def.get("chain_range", 210.0)) + float(stats.get("range_bonus", 0.0)))
			elif bool(w_def.get("is_beam", false)):
				_fire_aurora_nova(dmg, aim_dir, float(w_def.get("beam_range", 380.0)) + float(stats.get("range_bonus", 0.0)), float(w_def.get("close_mult", 2.8)))
				any_beam_drawn = true
			elif bool(w_def.get("is_flame", false)):
				_spawn_projectile(aim_dir.rotated(randf_range(-0.14, 0.14)), spd, dmg, 0.0, Color(1.0, 0.56, 0.24, 1.0), {
					"lifetime": 0.42,
					"burn_dps": dmg * float(w_def.get("burn_dps_ratio", 0.5)),
					"burn_duration": float(w_def.get("burn_duration", 3.5)),
				})
			else:
				if grav > 0.0:
					aim_dir = _get_mortar_aim_dir()
				var opts: Dictionary = {
					"pierce": int(w_def.get("pierce", 0)),
					"aoe_radius": float(w_def.get("aoe_radius", 0.0)),
					"sprite": str(w_def.get("sprite", "")),
				}
				_spawn_projectile(aim_dir, spd, dmg, grav, tint, opts)
				var am: Node = get_node_or_null("/root/AudioManager")
				if am:
					am.play_sfx("mortar" if grav > 0.0 else ("laser" if bool(w_def.get("is_siphon", false)) else "shoot"))

			var base_iv: float = float(w_def.get("fire_interval", 0.3))
			if bool(w_def.get("is_siphon", false)) and siphon_count >= 2:
				base_iv = maxf(0.45, base_iv - 0.25 * float(siphon_count - 1))
			cd = maxf(base_iv / fire_rate_mult, 0.06)
		weapon_cooldowns[wid] = maxf(cd, 0.0)

	if beam_line and not any_beam_drawn and not firing:
		beam_line.visible = false


func _fire_jump_mortars() -> void:
	for wid in GameState.equipped_weapon_ids:
		var w_item: Dictionary = GameState.get_item(wid)
		if w_item.is_empty() or str(w_item["key"]) != "snow_mortar":
			continue
		var dmg: float = 38.0 * GameState.tier_multiplier(int(w_item["tier"])) * float(stats.get("dmg_mult", 1.0))
		_spawn_projectile(_get_mortar_aim_dir(), 520.0, dmg, 1.0, Color(0.55, 0.92, 1.0, 1.0), {
			"aoe_radius": 72.0,
			"sprite": "res://assets/sprites/proj_mortar.png",
		})


func _fire_dash_mortars() -> void:
	for wid in GameState.equipped_weapon_ids:
		var w_item: Dictionary = GameState.get_item(wid)
		if w_item.is_empty() or str(w_item["key"]) != "snow_mortar":
			continue
		var dmg: float = 38.0 * GameState.tier_multiplier(int(w_item["tier"])) * float(stats.get("dmg_mult", 1.0))
		_spawn_projectile(Vector2(facing * 0.65, -0.75).normalized(), 500.0, dmg, 1.0, Color(0.5, 0.9, 1.0, 1.0), {"aoe_radius": 72.0})
		_spawn_projectile(Vector2(facing * 0.85, -0.5).normalized(), 560.0, dmg, 1.0, Color(0.5, 0.9, 1.0, 1.0), {"aoe_radius": 72.0})


func _get_mortar_aim_dir() -> Vector2:
	if bool(stats.get("has_detacher", false)):
		var enemy: Node2D = _find_nearest_enemy(520.0)
		if enemy != null:
			var delta_v: Vector2 = enemy.global_position - global_position
			return Vector2(clampf(delta_v.x / 260.0, -0.95, 0.95), -0.72).normalized()
	return Vector2(facing * 0.8, -0.6).normalized()


func _find_nearest_enemy(max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_sq: float = max_dist * max_dist
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if e is Node2D and is_instance_valid(e):
			var sq: float = (e as Node2D).global_position.distance_squared_to(global_position)
			if sq < best_sq:
				best_sq = sq
				best = e as Node2D
	return best


func _fire_frost_amp(dmg: float, chain_count: int, chain_range: float) -> void:
	var targets: Array[Node2D] = []
	var origin: Vector2 = global_position
	var used: Dictionary = {}
	for _i in range(chain_count):
		var best: Node2D = null
		var best_sq: float = chain_range * chain_range
		for e: Node in get_tree().get_nodes_in_group("enemies"):
			if not (e is Node2D) or not is_instance_valid(e):
				continue
			if used.has(e.get_instance_id()):
				continue
			var sq: float = (e as Node2D).global_position.distance_squared_to(origin)
			if sq < best_sq:
				best_sq = sq
				best = e as Node2D
		if best == null:
			break
		used[best.get_instance_id()] = true
		targets.append(best)
		origin = best.global_position

	for t: Node2D in targets:
		if t.has_method("take_damage"):
			t.take_damage(dmg)
	if beam_line and not targets.is_empty():
		var pts: PackedVector2Array = [Vector2.ZERO]
		for t: Node2D in targets:
			pts.append(to_local(t.global_position))
		beam_line.points = pts
		beam_line.default_color = Color(0.48, 0.92, 1.0, 0.92)
		beam_line.visible = true
		var am: Node = get_node_or_null("/root/AudioManager")
		if am:
			am.play_sfx("laser")


func _fire_aurora_nova(base_dmg: float, aim_dir: Vector2, beam_range: float, close_mult: float) -> void:
	var start_pos: Vector2 = muzzle.global_position if muzzle else global_position
	var end_pos: Vector2 = start_pos + aim_dir * beam_range
	var best_hit: Node2D = null
	var best_t: float = beam_range
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node2D) or not is_instance_valid(e):
			continue
		var rel: Vector2 = (e as Node2D).global_position - start_pos
		var proj: float = rel.dot(aim_dir)
		if proj >= 0.0 and proj <= best_t:
			var perp: float = absf(rel.cross(aim_dir))
			if perp <= 34.0:
				best_t = proj
				best_hit = e as Node2D

	if best_hit != null:
		end_pos = best_hit.global_position
		var proximity: float = 1.0 - clampf(best_t / maxf(beam_range, 1.0), 0.0, 1.0)
		var dmg: float = base_dmg * lerpf(1.0, close_mult, proximity)
		if best_hit.has_method("take_damage"):
			best_hit.take_damage(dmg)

	if beam_line:
		beam_line.points = PackedVector2Array([to_local(start_pos), to_local(end_pos)])
		beam_line.default_color = GameState.get_core_tint()
		beam_line.visible = true


func _on_hurtbox_body_entered(body: Node) -> void:
	if body == null or not body.is_in_group("enemies"):
		return
	var contact_dmg: float = float(stats.get("contact_damage", 0.0))
	if contact_dmg > 0.0 and body.has_method("take_damage"):
		body.take_damage(contact_dmg)
		var surge_r: float = float(stats.get("surge_radius", 0.0))
		if surge_r > 0.0:
			var shock_dmg: float = contact_dmg * float(stats.get("surge_mult", 0.65))
			for e: Node in get_tree().get_nodes_in_group("enemies"):
				if e != body and e is Node2D and (e as Node2D).global_position.distance_to(global_position) <= surge_r:
					if e.has_method("take_damage"):
						e.take_damage(shock_dmg)
	if body.has_method("get_contact_damage"):
		var e_dmg: float = float(body.get_contact_damage())
		if e_dmg > 0.0:
			var push: Vector2 = (global_position - (body as Node2D).global_position).normalized() * 210.0
			take_damage(e_dmg, push)


func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0.0 or i_frames > 0.0:
		return
	if shield_active:
		# Shield Unit blocks 1 hit + overflow completely (Corebound §3.3)
		shield_active = false
		shield_recharge_timer = float(stats.get("shield_cd", 14.0))
		stand_still_timer = 0.0
		if shield_ring:
			shield_ring.visible = false
		i_frames = 0.35
		var jm_s: Node = get_node_or_null("/root/JuiceManager")
		if jm_s:
			jm_s.spawn_floating_text(get_parent(), global_position, "SHIELDED!", Color(0.45, 0.92, 1.0, 1.0))
			jm_s.feedback("small", global_position, "hit")
		return

	i_frames = 0.45
	flash_timer = 0.12
	GameState.current_hp = maxf(GameState.current_hp - amount, 0.0)
	GameState.currencies_changed.emit()

	var kb_mult: float = float(stats.get("knockback_mult", 1.0))
	velocity += knockback * kb_mult
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.feedback("medium", global_position, "hit")
		jm.spawn_floating_text(get_parent(), global_position, "-%.0f" % amount, Color(1.0, 0.42, 0.42, 1.0))

	if GameState.current_hp <= 0.0:
		for d: Node2D in active_drones:
			if is_instance_valid(d) and d.has_method("discard_carried_loot"):
				d.discard_carried_loot()
		player_died.emit()


func apply_slow(duration: float) -> void:
	slow_timer = maxf(slow_timer, minf(duration, 1.8))


func on_enemy_killed() -> void:
	var leech: float = float(stats.get("leech_heal", 0.0))
	if leech > 0.0:
		GameState.heal_player(leech)


func _get_aim_direction() -> Vector2:
	if DisplayServer.get_name() != "headless":
		var origin: Vector2 = muzzle.global_position if muzzle else global_position
		var dir: Vector2 = get_global_mouse_position() - origin
		if dir.length_squared() > 4.0:
			return dir.normalized()
	return Vector2(facing, 0.0)


func _spawn_projectile(dir: Vector2, spd: float, dmg: float, grav: float, tint: Color, opts: Dictionary = {}) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var proj: Area2D = PROJECTILE_SCENE.instantiate() as Area2D
	var spawn_world: Vector2 = muzzle.global_position if muzzle else global_position
	parent_node.add_child(proj)
	proj.setup(parent_node.to_local(spawn_world), dir, spd, dmg, grav, tint, opts)
