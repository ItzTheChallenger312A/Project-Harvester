extends CharacterBody2D

var peer_id: int = 1
var target_pos: Vector2 = Vector2.ZERO
var sprite: Sprite2D
var tag_lbl: Label


func _enter_tree() -> void:
	var pid: int = name.to_int()
	if pid > 0:
		peer_id = pid
		set_multiplayer_authority(pid)


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	sprite = Sprite2D.new()
	var tex_path: String = "res://assets/sprites/hull_dasher.png"
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path) as Texture2D
	sprite.modulate = Color(0.55, 0.92, 1.0, 0.85)
	add_child(sprite)

	tag_lbl = Label.new()
	tag_lbl.text = "P%d" % peer_id
	tag_lbl.position = Vector2(-18.0, -40.0)
	tag_lbl.add_theme_font_size_override("font_size", 11)
	tag_lbl.add_theme_color_override("font_color", Color(0.65, 0.95, 1.0, 1.0))
	add_child(tag_lbl)
	target_pos = global_position


func _physics_process(delta: float) -> void:
	if is_multiplayer_authority() and multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		var dir: Vector2 = Input.get_vector("move_left", "move_right", "jump", "move_down")
		velocity = dir * 240.0
		move_and_slide()
		var nm: Node = get_node_or_null("/root/NetworkManager")
		if nm and nm.has_method("send_avatar_state"):
			nm.send_avatar_state(global_position)
	elif target_pos != Vector2.ZERO:
		global_position = global_position.lerp(target_pos, clampf(delta * 14.0, 0.0, 1.0))
