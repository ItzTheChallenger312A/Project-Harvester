extends Area2D

@export var speed: float = 700.0
@export var damage: float = 16.0
@export var gravity_scale: float = 0.0
@export var lifetime: float = 2.0

var velocity: Vector2 = Vector2.RIGHT * 700.0


func setup(start_pos: Vector2, dir: Vector2, spd: float, dmg: float, grav_scale: float, tint: Color) -> void:
	position = start_pos
	speed = spd
	damage = dmg
	gravity_scale = grav_scale
	velocity = dir.normalized() * spd
	var visual: ColorRect = get_node_or_null("Visual") as ColorRect
	if visual:
		visual.color = tint


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if gravity_scale != 0.0:
		velocity.y += 980.0 * gravity_scale * delta
	position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage)
		queue_free()
	elif body is StaticBody2D:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area.has_method("take_damage"):
		area.take_damage(damage)
		queue_free()
