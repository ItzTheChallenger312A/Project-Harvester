class_name EnemyFSM
extends RefCounted

var current_state: String = ""
var time_in_state: float = 0.0
var min_state_time: float = 0.35
var _queued_state: String = ""
var _transitioning: bool = false
var transition_timestamps: Array[float] = []
var now_time: float = 0.0


func _init(initial_state: String = "patrol", p_min_time: float = 0.35) -> void:
	min_state_time = p_min_time
	change_state(initial_state, true)


func step(dt: float) -> void:
	time_in_state += dt
	now_time += dt
	if _queued_state != "" and not _transitioning:
		var q: String = _queued_state
		_queued_state = ""
		change_state(q, false)


func change_state(next_state: String, force: bool = false) -> bool:
	if next_state == current_state or next_state == "":
		return false
	if not force and time_in_state < min_state_time:
		return false
	if _transitioning:
		_queued_state = next_state
		return false
	_transitioning = true
	current_state = next_state
	time_in_state = 0.0
	transition_timestamps.append(now_time)
	_transitioning = false
	if _queued_state != "":
		var follow: String = _queued_state
		_queued_state = ""
		change_state(follow, false)
	return true


func evaluate_range_hysteresis(dist: float, enter_dist: float, exit_dist: float, idle_state: String = "patrol", engage_state: String = "engage") -> void:
	if current_state == idle_state and dist <= enter_dist:
		change_state(engage_state)
	elif current_state == engage_state and dist >= exit_dist:
		change_state(idle_state)


func max_transitions_per_second() -> int:
	var best: int = 0
	for i in range(transition_timestamps.size()):
		var t0: float = transition_timestamps[i]
		var count: int = 0
		for j in range(i, transition_timestamps.size()):
			if transition_timestamps[j] - t0 <= 1.0:
				count += 1
		best = maxi(best, count)
	return best
