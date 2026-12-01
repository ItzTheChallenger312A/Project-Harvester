extends Camera2D

@export var follow_smooth: float = 8.5
@export var look_ahead_x: float = 85.0
@export var look_ahead_y: float = 48.0

var target: Node2D
var _desired_pos: Vector2 = Vector2(640.0, 360.0)


func _ready() -> void:
	ignore_rotation = false
	var jm: Node = get_node_or_null("/root/JuiceManager")
	if jm and jm.has_method("register_camera"):
		jm.register_camera(self)
	var parent_node: Node = get_parent()
	if parent_node:
		target = parent_node.get_node_or_null("Player") as Node2D
		if target:
			global_position = target.global_position
			_desired_pos = global_position


func set_bounds(bounds: Rect2) -> void:
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var look := Vector2.ZERO
	if not GameState.workshop_open and DisplayServer.get_name() != "headless":
		var view_rect: Rect2 = get_viewport_rect()
		if view_rect.size.x > 0.0 and view_rect.size.y > 0.0:
			var mouse_norm: Vector2 = (get_viewport().get_mouse_position() / view_rect.size) * 2.0 - Vector2.ONE
			look = Vector2(
				clampf(mouse_norm.x, -1.0, 1.0) * look_ahead_x,
				clampf(mouse_norm.y, -1.0, 1.0) * look_ahead_y
			)
	var goal: Vector2 = target.global_position + Vector2(0.0, -36.0) + look
	_desired_pos = _desired_pos.lerp(goal, clampf(delta * follow_smooth, 0.0, 1.0))
	global_position = _desired_pos
