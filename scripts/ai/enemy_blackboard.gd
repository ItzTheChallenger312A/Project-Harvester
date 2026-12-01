class_name EnemyBlackboard
extends RefCounted

var target: Node2D = null
var target_pos: Vector2 = Vector2.ZERO
var last_known_pos: Vector2 = Vector2.ZERO
var dist_sq: float = INF
var can_see: bool = false
var awareness: float = 0.0
var facing: float = -1.0


func update_perception(
	agent_pos: Vector2,
	agent_rid: RID,
	space_state: PhysicsDirectSpaceState2D,
	candidate: Node2D,
	sight_range: float,
	dt: float
) -> void:
	target = candidate
	if candidate == null or not is_instance_valid(candidate):
		can_see = false
		dist_sq = INF
		awareness = maxf(awareness - dt * 0.5, 0.0)
		return

	target_pos = candidate.global_position
	dist_sq = agent_pos.distance_squared_to(target_pos)
	if dist_sq > sight_range * sight_range:
		can_see = false
		awareness = maxf(awareness - dt * 0.6, 0.0)
		return

	if space_state == null:
		can_see = true
		last_known_pos = target_pos
		awareness = minf(awareness + dt * 2.5, 1.0)
		return

	# Multi-point LOS check (chest + head) so low cover doesn't blind tall targets
	var seen: bool = false
	for off_y: float in [0.0, -16.0]:
		var query := PhysicsRayQueryParameters2D.create(agent_pos, target_pos + Vector2(0.0, off_y))
		query.collision_mask = 2 # world layer only
		query.exclude = [agent_rid]
		var res: Dictionary = space_state.intersect_ray(query)
		if res.is_empty():
			seen = true
			break

	can_see = seen
	if seen:
		last_known_pos = target_pos
		awareness = minf(awareness + dt * 3.0, 1.0)
	else:
		awareness = maxf(awareness - dt * 0.4, 0.0)
