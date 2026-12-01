extends CharacterBody2D

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")

@onready var hull_visual: ColorRect = $HullVisual
@onready var muzzle: Marker2D = $Muzzle

var stats: Dictionary = {}
var jumps_used: int = 0
var facing: float = 1.0
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var weapon_cooldowns: Dictionary = {}


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	GameState.loadout_changed.connect(_refresh_stats)
	_refresh_stats()


func _refresh_stats() -> void:
	stats = GameState.get_effective_stats()
	if hull_visual:
		var hull_name: String = str(stats.get("hull_name", "Sleigh-Crawler"))
		if hull_name == "Blizzard-Dasher":
			hull_visual.color = Color(0.3, 0.85, 1.0, 1.0)
		elif hull_name == "Icebreaker-Tank":
			hull_visual.color = Color(0.95, 0.55, 0.25, 1.0)
		else:
			hull_visual.color = Color(0.35, 0.92, 0.58, 1.0)


func _physics_process(delta: float) -> void:
	if stats.is_empty():
		_refresh_stats()

	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	if dash_timer > 0.0:
		dash_timer -= delta
	else:
		if not is_on_floor():
			velocity += get_gravity() * delta
		else:
			jumps_used = 0

	var dir: float = Input.get_axis("move_left", "move_right")
	if dir != 0.0:
		facing = signf(dir)
		if muzzle:
			muzzle.position.x = 24.0 * facing

	var move_speed: float = float(stats.get("speed", 260.0))
	if dash_timer <= 0.0:
		if dir != 0.0:
			velocity.x = dir * move_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, move_speed)

	# Jump + Hookshot extra jumps
	var max_jumps: int = 1 + int(stats.get("extra_jumps", 0))
	if Input.is_action_just_pressed("jump"):
		if is_on_floor() or jumps_used < max_jumps:
			velocity.y = float(stats.get("jump_velocity", -520.0))
			jumps_used += 1

	# Dash (Blizzard-Dasher signature + Mortar synergy)
	if Input.is_action_just_pressed("dash") and bool(stats.get("can_dash", false)) and dash_cooldown <= 0.0:
		dash_timer = 0.16
		dash_cooldown = 0.75
		velocity.x = facing * move_speed * 2.4
		velocity.y = 0.0
		if bool(stats.get("dash_mortar_bonus", false)):
			_fire_dash_mortars()

	move_and_slide()
	_process_weapons(delta)


func _process_weapons(delta: float) -> void:
	var fire_rate_mult: float = float(stats.get("fire_rate_mult", 1.0))
	var firing: bool = Input.is_action_pressed("shoot")

	for wid in GameState.equipped_weapon_ids:
		var cd: float = float(weapon_cooldowns.get(wid, 0.0)) - delta
		if firing and cd <= 0.0:
			var w_item: Dictionary = GameState.get_item(wid)
			if w_item.is_empty():
				continue
			var w_def: Dictionary = GameState.WEAPON_DEFS.get(str(w_item["key"]), {})
			if bool(w_def.get("is_node", false)):
				continue
			var dmg: float = float(w_def.get("damage", 16.0)) * GameState.tier_multiplier(int(w_item["tier"]))
			var spd: float = float(w_def.get("projectile_speed", 700.0))
			var grav: float = float(w_def.get("gravity_scale", 0.0))
			var aim_dir: Vector2 = _get_aim_direction()
			if grav > 0.0:
				aim_dir = Vector2(facing * 0.8, -0.6).normalized()
			_spawn_projectile(aim_dir, spd, dmg, grav, Color(0.95, 0.98, 1.0, 1.0))
			cd = maxf(float(w_def.get("fire_interval", 0.3)) / fire_rate_mult, 0.06)
		weapon_cooldowns[wid] = maxf(cd, 0.0)


func _fire_dash_mortars() -> void:
	for wid in GameState.equipped_weapon_ids:
		var w_item: Dictionary = GameState.get_item(wid)
		if w_item.is_empty() or str(w_item["key"]) != "snow_mortar":
			continue
		var dmg: float = 38.0 * GameState.tier_multiplier(int(w_item["tier"]))
		_spawn_projectile(Vector2(facing * 0.65, -0.75).normalized(), 500.0, dmg, 1.0, Color(0.5, 0.9, 1.0, 1.0))
		_spawn_projectile(Vector2(facing * 0.85, -0.5).normalized(), 560.0, dmg, 1.0, Color(0.5, 0.9, 1.0, 1.0))


func _get_aim_direction() -> Vector2:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var origin: Vector2 = muzzle.global_position if muzzle else global_position
		var dir: Vector2 = get_global_mouse_position() - origin
		if dir.length_squared() > 1.0:
			return dir.normalized()
	return Vector2(facing, 0.0)


func _spawn_projectile(dir: Vector2, spd: float, dmg: float, grav: float, tint: Color) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var proj: Area2D = PROJECTILE_SCENE.instantiate() as Area2D
	var spawn_world: Vector2 = muzzle.global_position if muzzle else global_position
	parent_node.add_child(proj)
	proj.setup(parent_node.to_local(spawn_world), dir, spd, dmg, grav, tint)
