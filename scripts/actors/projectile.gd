extends Area2D

@export var speed: float = 700.0
@export var damage: float = 16.0
@export var gravity_scale: float = 0.0
@export var lifetime: float = 2.0

var velocity: Vector2 = Vector2.RIGHT * 700.0
var is_enemy_projectile: bool = false
var pierce_left: int = 0
var aoe_radius: float = 0.0
var chill_slow: float = 0.0
var burn_dps: float = 0.0
var burn_duration: float = 0.0
var hit_ids: Dictionary = {}
var _exploded: bool = false


func setup(
	start_pos: Vector2,
	dir: Vector2,
	spd: float,
	dmg: float,
	grav_scale: float,
	tint: Color,
	opts: Dictionary = {}
) -> void:
	position = start_pos
	speed = spd
	damage = dmg
	gravity_scale = grav_scale
	velocity = dir.normalized() * spd
	is_enemy_projectile = bool(opts.get("enemy", false))
	pierce_left = int(opts.get("pierce", 0))
	aoe_radius = float(opts.get("aoe_radius", 0.0))
	chill_slow = float(opts.get("chill_slow", 0.0))
	burn_dps = float(opts.get("burn_dps", 0.0))
	burn_duration = float(opts.get("burn_duration", 0.0))
	lifetime = float(opts.get("lifetime", 2.4))

	if is_enemy_projectile:
		collision_layer = 16 # enemy_projectiles
		collision_mask = 3   # player + world
	else:
		collision_layer = 8  # player_projectiles
		collision_mask = 6   # world + enemies

	var visual: ColorRect = get_node_or_null("Visual") as ColorRect
	var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
	var sprite_path: String = str(opts.get("sprite", ""))
	if sprite and sprite_path != "" and ResourceLoader.exists(sprite_path):
		sprite.texture = load(sprite_path) as Texture2D
		sprite.modulate = tint
		sprite.visible = true
		if visual:
			visual.visible = false
	elif sprite and aoe_radius > 0.0 and ResourceLoader.exists("res://assets/sprites/proj_mortar.png"):
		sprite.texture = load("res://assets/sprites/proj_mortar.png") as Texture2D
		sprite.modulate = tint
		sprite.visible = true
		if visual:
			visual.visible = false
	else:
		if sprite:
			sprite.visible = false
		if visual:
			visual.visible = true
			visual.color = tint
	rotation = dir.angle()


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if gravity_scale != 0.0:
		velocity.y += 980.0 * gravity_scale * delta
		rotation = velocity.angle()
	position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		if aoe_radius > 0.0:
			_trigger_explosion()
		else:
			queue_free()


func _on_body_entered(body: Node) -> void:
	if body == null:
		return
	if is_enemy_projectile:
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(damage, velocity.normalized() * 180.0)
			if aoe_radius > 0.0:
				_trigger_explosion()
			else:
				queue_free()
		elif body is StaticBody2D and not body.is_in_group("enemies"):
			if aoe_radius > 0.0:
				_trigger_explosion()
			else:
				queue_free()
		return

	# Player projectile hitting enemies or world
	var iid: int = body.get_instance_id()
	if hit_ids.has(iid):
		return
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		hit_ids[iid] = true
		if aoe_radius > 0.0:
			_trigger_explosion()
			return
		_apply_hit_effects(body)
		if pierce_left > 0:
			pierce_left -= 1
		else:
			queue_free()
	elif body is StaticBody2D and not body.is_in_group("enemies"):
		if aoe_radius > 0.0:
			_trigger_explosion()
		else:
			queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area == null:
		return
	var iid: int = area.get_instance_id()
	if hit_ids.has(iid):
		return
	if not is_enemy_projectile and area.has_method("take_damage"):
		hit_ids[iid] = true
		if aoe_radius > 0.0:
			_trigger_explosion()
			return
		area.take_damage(damage)
		if pierce_left > 0:
			pierce_left -= 1
		else:
			queue_free()


func _apply_hit_effects(target: Node) -> void:
	if target.has_method("take_damage"):
		target.take_damage(damage)
	if chill_slow > 0.0 and target.has_method("apply_chill"):
		target.apply_chill(chill_slow, 2.5)
	if burn_dps > 0.0 and target.has_method("apply_burn"):
		target.apply_burn(burn_dps, burn_duration)


func _trigger_explosion() -> void:
	if _exploded:
		return
	_exploded = true
	set_deferred("monitoring", false)
	call_deferred("_resolve_explosion_deferred")


func _resolve_explosion_deferred() -> void:
	if not is_inside_tree():
		queue_free()
		return
	var r_sq: float = aoe_radius * aoe_radius
	if is_enemy_projectile:
		for p: Node in get_tree().get_nodes_in_group("player"):
			if p is Node2D and (p as Node2D).global_position.distance_squared_to(global_position) <= r_sq:
				if p.has_method("take_damage"):
					p.take_damage(damage, ((p as Node2D).global_position - global_position).normalized() * 200.0)
	else:
		for e: Node in get_tree().get_nodes_in_group("enemies"):
			if e is Node2D and (e as Node2D).global_position.distance_squared_to(global_position) <= r_sq:
				_apply_hit_effects(e)
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm and jm.has_method("feedback"):
		jm.feedback("small", global_position, "explosion")
	queue_free()
