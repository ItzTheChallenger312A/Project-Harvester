class_name SectorNavGrid
extends RefCounted

var astar: AStarGrid2D
var grid_size: Vector2i = Vector2i(56, 22)
var cell_size: Vector2 = Vector2(32.0, 32.0)


func _init(p_size: Vector2i = Vector2i(56, 22), p_cell: Vector2 = Vector2(32.0, 32.0)) -> void:
	grid_size = p_size
	cell_size = p_cell
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, grid_size)
	astar.cell_size = cell_size
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update() # Must be called BEFORE marking solid points (game-ai gotcha)


func set_solid_rect(world_rect: Rect2) -> void:
	var min_c := Vector2i(
		clampi(int(floor(world_rect.position.x / cell_size.x)), 0, grid_size.x - 1),
		clampi(int(floor(world_rect.position.y / cell_size.y)), 0, grid_size.y - 1)
	)
	var max_c := Vector2i(
		clampi(int(floor(world_rect.end.x / cell_size.x)), 0, grid_size.x - 1),
		clampi(int(floor(world_rect.end.y / cell_size.y)), 0, grid_size.y - 1)
	)
	for y in range(min_c.y, max_c.y + 1):
		for x in range(min_c.x, max_c.x + 1):
			astar.set_point_solid(Vector2i(x, y), true)


func find_world_path(from_pos: Vector2, to_pos: Vector2) -> PackedVector2Array:
	var c0: Vector2i = world_to_cell(from_pos)
	var c1: Vector2i = world_to_cell(to_pos)
	if astar.is_point_solid(c0) or astar.is_point_solid(c1):
		return PackedVector2Array()
	return astar.get_point_path(c0, c1)


func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(floor(pos.x / cell_size.x)), 0, grid_size.x - 1),
		clampi(int(floor(pos.y / cell_size.y)), 0, grid_size.y - 1)
	)


func compute_path_cost(cells: Array[Vector2i]) -> float:
	if cells.size() <= 1:
		return 0.0
	var cost: float = 0.0
	for i in range(1, cells.size()):
		var diff: Vector2i = cells[i] - cells[i - 1]
		cost += sqrt(2.0) if (absi(diff.x) + absi(diff.y) == 2) else 1.0
	return cost


func dijkstra_reference_cost(start_cell: Vector2i, goal_cell: Vector2i) -> float:
	if start_cell == goal_cell:
		return 0.0
	if astar.is_point_solid(start_cell) or astar.is_point_solid(goal_cell):
		return INF
	var dist: Dictionary = {start_cell: 0.0}
	var queue: Array[Vector2i] = [start_cell]
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	]
	while not queue.is_empty():
		var best_idx: int = 0
		var best_d: float = float(dist[queue[0]])
		for i in range(1, queue.size()):
			var d_i: float = float(dist[queue[i]])
			if d_i < best_d:
				best_d = d_i
				best_idx = i
		var cur: Vector2i = queue[best_idx]
		queue.remove_at(best_idx)
		if cur == goal_cell:
			return best_d
		for d: Vector2i in dirs:
			var nxt: Vector2i = cur + d
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= grid_size.x or nxt.y >= grid_size.y:
				continue
			if astar.is_point_solid(nxt):
				continue
			var is_diag: bool = (absi(d.x) + absi(d.y) == 2)
			if is_diag:
				if astar.is_point_solid(cur + Vector2i(d.x, 0)) or astar.is_point_solid(cur + Vector2i(0, d.y)):
					continue
			var step_cost: float = sqrt(2.0) if is_diag else 1.0
			var nd: float = best_d + step_cost
			if not dist.has(nxt) or nd < float(dist[nxt]):
				dist[nxt] = nd
				if not (nxt in queue):
					queue.append(nxt)
	return INF
