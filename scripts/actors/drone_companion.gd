extends Node2D

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")
const LOOT_SCRIPT := preload("res://scripts/actors/loot_pickup.gd")

var owner_player: Node2D
var orbit_index: int = 0
var is_collector: bool = false
var drone_data: Dictionary = {}
var carried_loot: Array[Dictionary] = []

var sprite: Sprite2D
var _orbit_t: float = 0.0
var _fire_cd: float = 0.5
var _shots_fired: int = 0
var _target_loot: Area2D = null


func setup(p_owner: Node2D, p_idx: int, p_collector: bool, p_data: Dictionary = {}) -> void:
	owner_player = p_owner
	orbit_index = p_idx
	is_collector = p_collector
	drone_data = p_data


func _ready() -> void:
	sprite = Sprite2D.new()
	var c_key: String = str(drone_data.get("class_key", ""))
	var tex_path: String = "res://assets/sprites/drone_gift.png" if is_collector else ("res://assets/sprites/drone_jester.png" if c_key == "jester" else "res://assets/sprites/drone_combat.png")
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path) as Texture2D
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if owner_player == null or not is_instance_valid(owner_player):
		queue_free()
		return

	_orbit_t += delta * 2.4
	var home_offset := Vector2(cos(_orbit_t + float(orbit_index) * 1.3) * 44.0, -34.0 + sin(_orbit_t * 1.5 + float(orbit_index)) * 12.0)
	var home_pos: Vector2 = owner_player.global_position + home_offset

	# Collector Drone autonomous ground-loot retrieval (Corebound §1)
	if is_collector and not GameState.workshop_open:
		if _target_loot == null or not is_instance_valid(_target_loot):
			_target_loot = _find_nearest_loot()
		if _target_loot != null and is_instance_valid(_target_loot):
			global_position = global_position.move_toward(_target_loot.global_position, 280.0 * delta)
			if global_position.distance_to(_target_loot.global_position) <= 18.0:
				if _target_loot.has_method("collect_now"):
					var reward: Dictionary = _target_loot.collect_now(true)
					if not reward.is_empty():
						carried_loot.append(reward)
				_target_loot = null
		else:
			global_position = global_position.lerp(home_pos, clampf(delta * 8.0, 0.0, 1.0))
			if not carried_loot.is_empty() and global_position.distance_to(owner_player.global_position) <= 68.0:
				bank_carried_loot()
	else:
		global_position = global_position.lerp(home_pos, clampf(delta * 8.0, 0.0, 1.0))

	if GameState.workshop_open:
		return

	var stats: Dictionary = GameState.get_effective_stats()
	var fr: float = float(stats.get("fire_rate_mult", 1.0))
	_fire_cd -= delta * fr
	if _fire_cd <= 0.0:
		var enemy: Node2D = _find_nearest_enemy(460.0)
		if enemy != null:
			_fire_at(enemy, stats)
		_fire_cd = 0.95 if is_collector else maxf(0.32, 0.85 - float(int(drone_data.get("stars", 1)) - 1) * 0.12)


func bank_carried_loot() -> void:
	for reward: Dictionary in carried_loot:
		LOOT_SCRIPT.apply_reward(reward)
	carried_loot.clear()


func discard_carried_loot() -> void:
	carried_loot.clear()


func _find_nearest_loot() -> Area2D:
	var best: Area2D = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group("loot_pickups"):
		if n is Area2D and is_instance_valid(n):
			var d: float = (n as Node2D).global_position.distance_squared_to(global_position)
			if d < best_d:
				best_d = d
				best = n as Area2D
	return best


func _find_nearest_enemy(max_range: float) -> Node2D:
	var best: Node2D = null
	var best_d: float = max_range * max_range
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if n is Node2D and is_instance_valid(n):
			if n.has_method("is_peaceful_secret") and n.is_peaceful_secret():
				continue
			var d: float = (n as Node2D).global_position.distance_squared_to(global_position)
			if d < best_d:
				best_d = d
				best = n as Node2D
	return best


func _fire_at(enemy: Node2D, stats: Dictionary) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var dir: Vector2 = (enemy.global_position - global_position).normalized()
	var stars: int = int(drone_data.get("stars", 1))
	var absorb_lv: int = int(drone_data.get("absorb_lv", 1))
	var dmg: float = 8.0 if is_collector else (10.0 + float(absorb_lv) * 2.5) * float(stars)
	dmg *= float(stats.get("dmg_mult", 1.0))

	var imprint: String = str(drone_data.get("imprint", ""))
	var imprint_lv: int = int(drone_data.get("imprint_lv", 1))
	var opts: Dictionary = {"sprite": "res://assets/sprites/proj_bolt.png"}
	if imprint == "Pierce":
		opts["pierce"] = imprint_lv
	elif imprint == "Chill":
		opts["chill_slow"] = 0.20 + float(imprint_lv) * 0.05

	_shots_fired += 1
	var proj: Area2D = PROJECTILE_SCENE.instantiate() as Area2D
	parent_node.add_child(proj)
	proj.setup(parent_node.to_local(global_position), dir, 660.0, dmg, 0.0, GameState.get_core_tint(), opts)

	if imprint == "Volley" and (_shots_fired % 3) == 0:
		var v_proj: Area2D = PROJECTILE_SCENE.instantiate() as Area2D
		parent_node.add_child(v_proj)
		v_proj.setup(parent_node.to_local(global_position), dir.rotated(0.14), 660.0, dmg * 0.65, 0.0, Color(0.65, 0.95, 1.0, 1.0), opts)
	elif imprint == "Lifesteal":
		GameState.heal_player(1.5 * float(imprint_lv))
