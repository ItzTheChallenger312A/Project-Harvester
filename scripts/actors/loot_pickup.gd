extends Area2D

enum PickupKind { PART, TOKEN, SHARD, ESSENCE, RELIC_FILTER }

var kind: PickupKind = PickupKind.PART
var category: int = 1
var item_key: String = "candy_turret"
var tier: int = 1
var amount: int = 1
var filter_color: String = "cyan"

var _bob_t: float = 0.0
var _base_y: float = 0.0
var _collected: bool = false
var sprite: Sprite2D
var label: Label


func setup(opts: Dictionary) -> void:
	kind = int(opts.get("kind", PickupKind.PART)) as PickupKind
	category = int(opts.get("category", GameState.Category.WEAPON))
	item_key = str(opts.get("key", "candy_turret"))
	tier = int(opts.get("tier", 1))
	amount = int(opts.get("amount", 1))
	filter_color = str(opts.get("filter_color", "cyan"))


func _ready() -> void:
	add_to_group("loot_pickups")
	collision_layer = 32 # pickups
	collision_mask = 1   # player
	_base_y = position.y

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 16.0
	col.shape = shape
	add_child(col)

	sprite = Sprite2D.new()
	var tex_path: String = "res://assets/sprites/pickup_part.png"
	if kind == PickupKind.TOKEN:
		tex_path = "res://assets/sprites/pickup_token.png"
	elif kind == PickupKind.SHARD or kind == PickupKind.ESSENCE:
		tex_path = "res://assets/sprites/pickup_shard.png"
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path) as Texture2D
	if kind == PickupKind.ESSENCE:
		sprite.modulate = Color(0.45, 0.98, 0.72, 1.0)
	elif kind == PickupKind.RELIC_FILTER:
		sprite.modulate = GameState.CORE_FILTER_COLORS.get(filter_color, GameState.CORE_FILTER_COLORS["cyan"])["color"] as Color
	elif kind == PickupKind.PART:
		sprite.modulate = WinterUITheme.tier_color(tier)
	add_child(sprite)

	label = Label.new()
	label.position = Vector2(-42.0, -30.0)
	label.custom_minimum_size = Vector2(84.0, 18.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 11)
	if kind == PickupKind.TOKEN:
		label.text = "+%d Token" % amount
	elif kind == PickupKind.SHARD:
		label.text = "+%d Shard" % amount
	elif kind == PickupKind.ESSENCE:
		label.text = "+%d Essence" % amount
	elif kind == PickupKind.RELIC_FILTER:
		label.text = "Filter:%s" % filter_color
	else:
		label.text = "%s *%d" % [item_key.replace("_", " ").capitalize(), tier]
	add_child(label)

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_bob_t += delta * 4.0
	if sprite:
		sprite.position.y = sin(_bob_t) * 3.0


func _on_body_entered(body: Node) -> void:
	if _collected or body == null:
		return
	if body.is_in_group("player"):
		collect_now(false)


func to_reward_dict() -> Dictionary:
	return {
		"kind": kind,
		"category": category,
		"key": item_key,
		"tier": tier,
		"amount": amount,
		"filter_color": filter_color,
	}


func collect_now(deferred_via_drone: bool = false) -> Dictionary:
	if _collected:
		return {}
	_collected = true
	set_deferred("monitoring", false)
	var reward: Dictionary = to_reward_dict()
	if not deferred_via_drone:
		apply_reward(reward)
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm and jm.has_method("feedback"):
		jm.feedback("small", global_position, "pickup")
	queue_free()
	return reward


static func apply_reward(reward: Dictionary) -> void:
	var k: int = int(reward.get("kind", PickupKind.PART))
	if k == PickupKind.TOKEN:
		GameState.add_tokens(int(reward.get("amount", 1)))
	elif k == PickupKind.SHARD:
		GameState.add_shards(int(reward.get("amount", 1)))
	elif k == PickupKind.ESSENCE:
		GameState.add_essence(int(reward.get("amount", 1)))
	elif k == PickupKind.RELIC_FILTER:
		GameState.add_part(GameState.Category.RELIC, "core_filter", 1, false, {"filter_color": str(reward.get("filter_color", "cyan"))})
	else:
		GameState.add_part(int(reward.get("category", GameState.Category.WEAPON)) as GameState.Category, str(reward.get("key", "candy_turret")), int(reward.get("tier", 1)), false)
