extends Node

const TIERS: Dictionary = {
	"small": {"trauma": 0.14, "hit_stop": 0.0, "slow": 1.0},
	"medium": {"trauma": 0.36, "hit_stop": 0.045, "slow": 0.08},
	"large": {"trauma": 0.78, "hit_stop": 0.11, "slow": 0.05},
}

var camera: Camera2D
var trauma: float = 0.0
var _shake_time: float = 0.0
var _decay: float = 1.4
var _max_offset: Vector2 = Vector2(14.0, 9.0)
var _max_roll: float = 0.04
var _hit_stop_id: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func register_camera(cam: Camera2D) -> void:
	camera = cam
	if camera:
		camera.ignore_rotation = false


func _process(delta: float) -> void:
	if camera == null or not is_instance_valid(camera):
		trauma = 0.0
		return
	if trauma <= 0.0:
		camera.offset = Vector2.ZERO
		camera.rotation = 0.0
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.0001)
	trauma = maxf(trauma - _decay * real_dt, 0.0)
	var gs: Node = get_node_or_null("/root/GameState")
	var strength: float = float(gs.shake_strength) if gs != null else 1.0
	var shake: float = trauma * trauma * clampf(strength, 0.0, 1.0)
	_shake_time += real_dt * 32.0
	camera.offset = Vector2(
		_max_offset.x * shake * sin(_shake_time * 1.7),
		_max_offset.y * shake * sin(_shake_time * 2.3)
	)
	camera.rotation = _max_roll * shake * sin(_shake_time * 1.1)
	if trauma == 0.0:
		camera.offset = Vector2.ZERO
		camera.rotation = 0.0


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func hit_stop(duration: float = 0.06, slow: float = 0.06) -> void:
	if duration <= 0.0:
		return
	_hit_stop_id += 1
	var my_id: int = _hit_stop_id
	Engine.time_scale = clampf(slow, 0.02, 1.0)
	await get_tree().create_timer(duration, true, false, true).timeout
	if my_id == _hit_stop_id:
		Engine.time_scale = 1.0


func reset_time_scale() -> void:
	_hit_stop_id += 1
	Engine.time_scale = 1.0
	trauma = 0.0


func feedback(tier: String, world_pos: Vector2 = Vector2.ZERO, sfx_key: String = "") -> void:
	var cfg: Dictionary = TIERS.get(tier, TIERS["small"])
	add_trauma(float(cfg["trauma"]))
	var hs: float = float(cfg["hit_stop"])
	if hs > 0.0:
		hit_stop(hs, float(cfg["slow"]))
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio and sfx_key != "":
		audio.play_sfx(sfx_key)
	var tree := get_tree()
	if tree and tree.current_scene and world_pos != Vector2.ZERO and DisplayServer.get_name() != "headless":
		_spawn_burst(tree.current_scene, world_pos, tier)


func pop_scale(node: Node2D, burst_scale: Vector2 = Vector2(1.26, 0.76)) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_meta("_pop_tween"):
		var old_tw: Variant = node.get_meta("_pop_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	node.scale = burst_scale
	var tw: Tween = node.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(node, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	node.set_meta("_pop_tween", tw)


func spawn_floating_text(parent: Node, world_pos: Vector2, text_str: String, color: Color = Color.WHITE) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var lbl := Label.new()
	lbl.text = text_str
	lbl.position = world_pos + Vector2(-36.0, -32.0)
	lbl.z_index = 50
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.12, 1.0))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_font_size_override("font_size", 14)
	parent.add_child(lbl)
	var tw: Tween = lbl.create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 34.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)


func _spawn_burst(parent: Node, world_pos: Vector2, tier: String) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and bool(gs.reduce_flashing):
		return
	var p := CPUParticles2D.new()
	p.position = world_pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.35
	p.amount = 18 if tier == "large" else (10 if tier == "medium" else 4)
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 180.0 if tier == "large" else 120.0
	p.scale_amount_min = 2.5
	p.scale_amount_max = 4.5
	p.color = Color(0.95, 0.96, 1.0, 0.9)
	p.emitting = true
	parent.add_child(p)
	get_tree().create_timer(0.5, true, false, true).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)
