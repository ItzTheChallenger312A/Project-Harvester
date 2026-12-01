extends CharacterBody2D

signal boss_phase_changed(phase: int, title: String)
signal boss_defeated

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
const LOOT_SCRIPT := preload("res://scripts/actors/loot_pickup.gd")
const HIT_SHADER := preload("res://shaders/hit_flash_tint.gdshader")

var max_hp: float = 2400.0
var hp: float = 2400.0
var tier: int = 6
var phase: int = 1 # 1: Heavy Santa, 2: Grinch Wildcard, 3: Super Santa
var staggered_80_dropped: bool = false
var _dead: bool = false

var attack_timer: float = 1.2
var cycle_idx: int = 0
var laser_telegraph: float = 0.0
var laser_angle: float = PI
var flash_timer: float = 0.0
var grinch_ghost: Sprite2D
var shader_mat: ShaderMaterial

@onready var sprite: Sprite2D = $Sprite2D
@onready var laser_line: Line2D = $LaserLine


func setup(p_tier: int = 6) -> void:
	tier = clampi(p_tier, 1, 7)
	max_hp = 2200.0 * pow(1.45, float(tier - 1))
	hp = max_hp


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 2
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	shader_mat = ShaderMaterial.new()
	shader_mat.shader = HIT_SHADER
	if sprite:
		if ResourceLoader.exists("res://assets/sprites/boss_santa.png"):
			sprite.texture = load("res://assets/sprites/boss_santa.png") as Texture2D
		sprite.material = shader_mat
	if laser_line:
		laser_line.visible = false
	boss_phase_changed.emit(1, "PHASE 1: HEAVY SANTA")


func get_contact_damage() -> float:
	return 26.0 * pow(1.3, float(tier - 1))


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if not is_on_floor():
		velocity += get_gravity() * delta

	if flash_timer > 0.0:
		flash_timer = maxf(flash_timer - delta, 0.0)
		if shader_mat:
			shader_mat.set_shader_parameter("flash_amount", flash_timer / 0.1)

	var p: Node2D = _find_player()
	if p == null:
		velocity.x = 0.0
		move_and_slide()
		return

	var dir_x: float = signf(p.global_position.x - global_position.x)
	if sprite and dir_x != 0.0:
		sprite.flip_h = (dir_x < 0.0)

	if laser_telegraph > 0.0:
		laser_telegraph -= delta
		if laser_line:
			laser_line.visible = true
			laser_line.width = 4.0 if GameState.high_contrast_telegraphs else 2.5
			laser_line.default_color = Color(1.0, 0.94, 0.25, 0.95)
			laser_line.points = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT.rotated(laser_angle) * 760.0])
		if laser_telegraph <= 0.0:
			_fire_super_laser()
	else:
		if laser_line:
			laser_line.visible = false

	attack_timer -= delta
	if attack_timer <= 0.0:
		_run_phase_attack(p, dir_x)

	velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
	move_and_slide()


func _run_phase_attack(p: Node2D, dir_x: float) -> void:
	var dmg: float = get_contact_damage()
	var aim: Vector2 = (p.global_position - global_position).normalized()
	cycle_idx += 1

	if phase == 1:
		match cycle_idx % 3:
			0: # Gatling Candy-Cane Barrage
				for i in range(-1, 2):
					_spawn_proj(aim.rotated(float(i) * 0.12), 460.0, dmg * 0.75, 0.0)
				attack_timer = 1.25
			1: # Explosive Gift Lob
				for sx: float in [-0.6, 0.0, 0.6]:
					_spawn_proj(Vector2(dir_x * 0.7 + sx * 0.3, -0.75).normalized(), 440.0, dmg, 0.95, 64.0)
				attack_timer = 1.65
			2: # Sleigh Charge
				velocity.x = dir_x * 460.0
				attack_timer = 1.4
	elif phase == 2:
		match cycle_idx % 3:
			0: # Grinch Thief Blink + Slow Net
				if grinch_ghost:
					grinch_ghost.position = Vector2(randf_range(-180.0, 180.0), -110.0)
				_spawn_proj(aim, 480.0, dmg * 0.7, 0.0, 0.0, true)
				attack_timer = 1.3
			1: # Hijacked Gift Turrets (max 2)
				_spawn_hijacked_turret(global_position + Vector2(-140.0, -90.0))
				attack_timer = 2.0
			2: # Crossfire Chaos
				for i in range(5):
					_spawn_proj(aim.rotated(float(i - 2) * 0.22), 410.0, dmg * 0.65, 0.3)
				attack_timer = 1.5
	else:
		match cycle_idx % 3:
			0: # Star-Topper Orbital Laser telegraph
				laser_angle = aim.angle()
				laser_telegraph = 0.75
				attack_timer = 1.9
			1: # Meteor Present Storm (guaranteed gaps)
				var base_x: float = p.global_position.x
				for offset_x: float in [-240.0, -80.0, 100.0, 260.0]:
					_spawn_proj_at(Vector2(base_x + offset_x, global_position.y - 380.0), Vector2.DOWN, 360.0, dmg, 0.0, 56.0)
				attack_timer = 1.6
			2: # Naughty Amogus Swarm (capped at 2)
				_spawn_swarm_raider(global_position + Vector2(dir_x * 80.0, -20.0))
				attack_timer = 1.7


func _fire_super_laser() -> void:
	var dmg: float = get_contact_damage() * 1.4
	for k in range(3):
		_spawn_proj(Vector2.RIGHT.rotated(laser_angle + float(k - 1) * 0.08), 860.0, dmg, 0.0)
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.feedback("medium", global_position, "laser")


func take_damage(amount: float) -> void:
	if _dead or amount <= 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	flash_timer = 0.1
	var ratio: float = hp / maxf(max_hp, 1.0)

	# 80% HP Stagger Slotbound tie-in (BOSS_SPEC.md)
	if not staggered_80_dropped and ratio <= 0.80:
		staggered_80_dropped = true
		call_deferred("_drop_stagger_tokens")

	if phase == 1 and ratio <= 0.65:
		_enter_phase_2()
	elif phase == 2 and ratio <= 0.35:
		_enter_phase_3()

	if hp <= 0.0:
		_die()


func _drop_stagger_tokens() -> void:
	var p_node: Node = get_parent()
	if p_node == null:
		return
	for dx: float in [-32.0, 32.0]:
		var pk := Area2D.new()
		pk.set_script(LOOT_SCRIPT)
		var spawn_world: Vector2 = global_position + Vector2(dx, -20.0)
		pk.position = (p_node as Node2D).to_local(spawn_world) if p_node is Node2D else spawn_world
		pk.setup({"kind": LOOT_SCRIPT.PickupKind.TOKEN, "amount": 1})
		p_node.add_child(pk)
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.spawn_floating_text(p_node, global_position, "STAGGERED! +2 Tokens! Spin [E]!", Color(1.0, 0.86, 0.3, 1.0))


func _enter_phase_2() -> void:
	phase = 2
	boss_phase_changed.emit(2, "PHASE 2: GRINCH WILDCARD!")
	var p: Node2D = _find_player()
	if p and "ice_friction_mult" in p:
		p.set("ice_friction_mult", 0.45)
	if grinch_ghost == null:
		grinch_ghost = Sprite2D.new()
		if ResourceLoader.exists("res://assets/sprites/boss_grinch.png"):
			grinch_ghost.texture = load("res://assets/sprites/boss_grinch.png") as Texture2D
		grinch_ghost.position = Vector2(-120.0, -100.0)
		add_child(grinch_ghost)
	var am: Node = get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx("boss_alert")
		am.duck_music(true, -8.0)
		get_tree().create_timer(1.4, true, false, true).timeout.connect(func() -> void: am.duck_music(false))
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.feedback("large", global_position)


func _enter_phase_3() -> void:
	phase = 3
	boss_phase_changed.emit(3, "PHASE 3: SUPER SANTA!")
	var p: Node2D = _find_player()
	if p and "ice_friction_mult" in p:
		p.set("ice_friction_mult", 1.0)
	if grinch_ghost:
		grinch_ghost.queue_free()
		grinch_ghost = null
	if sprite and ResourceLoader.exists("res://assets/sprites/boss_super_santa.png"):
		sprite.texture = load("res://assets/sprites/boss_super_santa.png") as Texture2D
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.feedback("large", global_position, "boss_alert")


func _spawn_hijacked_turret(world_pos: Vector2) -> void:
	if get_tree().get_nodes_in_group("enemies").size() >= 6:
		return
	var p_node: Node = get_parent()
	if p_node == null:
		return
	var e := ENEMY_SCENE.instantiate()
	p_node.call_deferred("add_child", e)
	e.set_deferred("position", p_node.to_local(world_pos))
	e.call_deferred("setup", "icicle_sentry", maxi(1, tier - 2))


func _spawn_swarm_raider(world_pos: Vector2) -> void:
	if get_tree().get_nodes_in_group("enemies").size() >= 7:
		return
	var p_node: Node = get_parent()
	if p_node == null:
		return
	var e := ENEMY_SCENE.instantiate()
	p_node.call_deferred("add_child", e)
	e.set_deferred("position", p_node.to_local(world_pos))
	e.call_deferred("setup", "scrap_box", maxi(1, tier - 2))


func _spawn_proj(dir: Vector2, spd: float, dmg: float, grav: float, aoe_r: float = 0.0, is_slow: bool = false) -> void:
	_spawn_proj_at(global_position + Vector2(0.0, -12.0), dir, spd, dmg, grav, aoe_r, is_slow)


func _spawn_proj_at(world_pos: Vector2, dir: Vector2, spd: float, dmg: float, grav: float, aoe_r: float = 0.0, is_slow: bool = false) -> void:
	var p_node: Node = get_parent()
	if p_node == null:
		return
	var proj: Area2D = PROJECTILE_SCENE.instantiate() as Area2D
	p_node.add_child(proj)
	var local_spawn: Vector2 = (p_node as Node2D).to_local(world_pos) if p_node is Node2D else world_pos
	proj.setup(local_spawn, dir, spd, dmg, grav, Color(0.45, 0.96, 0.55, 1.0) if is_slow else Color(1.0, 0.42, 0.36, 1.0), {
		"enemy": true,
		"aoe_radius": aoe_r,
	})


func _die() -> void:
	if _dead:
		return
	_dead = true
	var p: Node = _find_player()
	if p and "ice_friction_mult" in p:
		p.set("ice_friction_mult", 1.0)
	GameState.boss_rush_unlocked = true
	GameState.endless_unlocked = true
	GameState.add_shards(8)
	GameState.add_originite(15)
	GameState.add_tokens(3)
	GameState.add_part(GameState.Category.WEAPON, "starlight_siphon", mini(tier + 1, 8), false)
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm:
		jm.feedback("large", global_position, "explosion")
	boss_defeated.emit()
	queue_free()


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node2D:
		return players[0] as Node2D
	return null
