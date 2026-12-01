class_name SlotMachineSystem
extends RefCounted

# Slotbound-inspired 3x3 Festive Gift-Slot Machine (Nudge + Blast + Joker + Cores)
const SYMBOLS: Array[String] = ["DRONE", "CANDY", "SNOW", "STAR", "TECH", "IMPRINT"]
const SYMBOL_WEIGHTS: Dictionary = {
	"DRONE": 0.22,
	"CANDY": 0.20,
	"SNOW": 0.18,
	"STAR": 0.15,
	"TECH": 0.15,
	"IMPRINT": 0.10,
}

const CORE_CATALOG: Dictionary = {
	"": {"name": "No Core", "hint": "Equal baseline odds."},
	"loaded_dice": {"name": "Loaded Dice", "hint": "Middle column has 65% chance to roll DRONE."},
	"frostbite": {"name": "Frostbite", "hint": "Center cell has 80% chance to roll IMPRINT."},
	"golden_lever": {"name": "Golden Lever", "hint": "Every 5th spin upgrades center-line matches (+1 Tier / 2* Drone)."},
	"black_note": {"name": "Black Note", "hint": "Guarantees 1 JOKER wildcard on your first spin each sector."},
	"bloodline_seal": {"name": "Bloodline Seal", "hint": "After absorbing a Drone, next spin guarantees 3 matching DRONE cells."},
	"wildcard": {"name": "Wildcard", "hint": "+8% JOKER rate per cell; Joker lines summon +1 extra Drone."},
	"witch_torch": {"name": "Witch's Torch", "hint": "On first win per sector, rerolls non-winning cells once."},
	"rebound_axis": {"name": "Rebound Axis", "hint": "+1 extra Nudge per sector."},
	"spore_shroom": {"name": "Spore Shroom", "hint": "Blast mode: next spin has 40% chance per cell to roll blasted symbol."},
	"burstberry": {"name": "Burstberry", "hint": "Blast mode: 5+ matching cells auto-blast free + summon 2 Drones."},
}

const LINES: Array[Array] = [
	[0, 1, 2], [3, 4, 5], [6, 7, 8], # rows
	[0, 3, 6], [1, 4, 7], [2, 5, 8], # cols
	[0, 4, 8], [2, 4, 6],            # diagonals
]


static func get_spin_cost(state: Node) -> int:
	return 1 + int(state.sector_spins)


static func is_spin_locked(state: Node) -> bool:
	return state.drone_squad.size() > int(state.command_limit)


static func _roll_symbol(state: Node, cell_idx: int, active_core: String, gen: RandomNumberGenerator) -> String:
	if active_core == "loaded_dice" and (cell_idx % 3) == 1 and gen.randf() < 0.65:
		return "DRONE"
	if active_core == "frostbite" and cell_idx == 4 and gen.randf() < 0.80:
		return "IMPRINT"
	if active_core == "wildcard" and gen.randf() < 0.08:
		return "JOKER"
	if state.spore_shroom_symbol != "" and active_core == "spore_shroom" and gen.randf() < 0.40:
		return str(state.spore_shroom_symbol)

	var r: float = gen.randf()
	var acc: float = 0.0
	for sym: String in SYMBOLS:
		acc += float(SYMBOL_WEIGHTS.get(sym, 0.15))
		if r <= acc:
			return sym
	return "DRONE"


static func spin(state: Node, active_core: String = "", rng: RandomNumberGenerator = null) -> Dictionary:
	if is_spin_locked(state):
		return {"ok": false, "reason": "Spin Locked: Absorb excess Drones (%d/%d)!" % [state.drone_squad.size(), int(state.command_limit)]}
	var cost: int = get_spin_cost(state)
	if int(state.holiday_tokens) < cost:
		if int(state.holiday_tokens) <= 0:
			return {"ok": false, "reason": "Not enough Holiday Tokens"}
		return {"ok": false, "reason": "Need %d Tokens for next spin this sector" % cost}

	state.add_tokens(-cost)
	state.total_spins = int(state.total_spins) + 1
	state.sector_spins = int(state.sector_spins) + 1

	var gen: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()

	var grid: Array[String] = []
	for i in range(9):
		grid.append(_roll_symbol(state, i, active_core, gen))

	if active_core == "black_note" and int(state.sector_spins) == 1:
		grid[4] = "JOKER"
	if state.bloodline_seal_primed != "":
		grid[0] = state.bloodline_seal_primed
		grid[1] = state.bloodline_seal_primed
		grid[2] = state.bloodline_seal_primed
		state.bloodline_seal_primed = ""
	state.spore_shroom_symbol = ""

	var is_golden: bool = (active_core == "golden_lever" and (int(state.total_spins) % 5) == 0)
	var eval: Dictionary = _evaluate_grid(state, grid, active_core, is_golden, gen)

	# Witch's Torch: on first winning spin of sector, reroll non-winning cells once
	if active_core == "witch_torch" and not bool(state.witch_torch_used_sector) and not (eval["matched_lines"] as Array).is_empty():
		state.witch_torch_used_sector = true
		var keep: Dictionary = {}
		for line_info: Dictionary in (eval["matched_lines"] as Array):
			for idx: Variant in (line_info["indices"] as Array):
				keep[int(idx)] = true
		for i in range(9):
			if not keep.has(i) and grid[i] != "JOKER":
				grid[i] = _roll_symbol(state, i, active_core, gen)
		eval = _evaluate_grid(state, grid, active_core, is_golden, gen)

	# Burstberry auto-blast when 5+ identical cells appear in Blast mode
	if active_core == "burstberry" and state.slot_machine_mode == "blast":
		var counts: Dictionary = {}
		for sym: String in grid:
			counts[sym] = int(counts.get(sym, 0)) + 1
		for sym: String in counts.keys():
			if int(counts[sym]) >= 5:
				DroneSquadSystem.summon_drone(state, "", 1, gen)
				DroneSquadSystem.summon_drone(state, "", 1, gen)
				eval["drones_gained"] = int(eval["drones_gained"]) + 2
				break

	# Even without 3-in-a-row, count 3+ scattered DRONE cells for steady bonus
	var drone_cells: int = 0
	for sym: String in grid:
		if sym == "DRONE":
			drone_cells += 1
	if drone_cells >= 3 and int(eval["drones_gained"]) == 0:
		state.absorbed_drone_bonus += 0.05

	state.last_slot_grid = grid.duplicate()
	_check_milestone_core_draft(state, gen)
	state.loadout_changed.emit()

	return {
		"ok": true,
		"grid": grid,
		"matched_lines": eval["matched_lines"],
		"drones_gained": eval["drones_gained"],
		"parts_gained": eval["parts_gained"],
		"imprints_gained": eval["imprints_gained"],
		"golden_spin": is_golden,
	}


static func nudge_column(state: Node, col: int, direction: int = 1) -> Dictionary:
	if state.slot_machine_mode != "nudge":
		return {"ok": false, "reason": "Switch to Nudge Machine to nudge columns."}
	if int(state.nudges_left) <= 0:
		return {"ok": false, "reason": "No Nudges left this sector."}
	if state.last_slot_grid.size() != 9:
		return {"ok": false, "reason": "Spin at least once before nudging."}
	if col < 0 or col > 2:
		return {"ok": false, "reason": "Invalid column."}

	state.nudges_left = int(state.nudges_left) - 1
	var grid: Array[String] = state.last_slot_grid.duplicate()
	var i0: int = col
	var i1: int = col + 3
	var i2: int = col + 6
	if direction >= 0:
		var tmp: String = grid[i2]
		grid[i2] = grid[i1]
		grid[i1] = grid[i0]
		grid[i0] = tmp
	else:
		var tmp_u: String = grid[i0]
		grid[i0] = grid[i1]
		grid[i1] = grid[i2]
		grid[i2] = tmp_u

	state.last_slot_grid = grid.duplicate()
	var gen := RandomNumberGenerator.new()
	gen.randomize()
	var eval: Dictionary = _evaluate_grid(state, grid, str(state.selected_slot_core), false, gen)
	state.loadout_changed.emit()
	return {
		"ok": true,
		"grid": grid,
		"matched_lines": eval["matched_lines"],
		"drones_gained": eval["drones_gained"],
		"parts_gained": eval["parts_gained"],
		"imprints_gained": eval["imprints_gained"],
	}


static func blast_symbol(state: Node, cell_index: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if state.slot_machine_mode != "blast":
		return {"ok": false, "reason": "Switch to Blast Machine to detonate symbols."}
	if int(state.blasts_left) <= 0:
		return {"ok": false, "reason": "No Blast charges left this sector."}
	if state.last_slot_grid.size() != 9 or cell_index < 0 or cell_index >= 9:
		return {"ok": false, "reason": "Spin first, then click a symbol appearing 2+ times."}

	var target_sym: String = state.last_slot_grid[cell_index]
	var matching_count: int = 0
	for sym: String in state.last_slot_grid:
		if sym == target_sym:
			matching_count += 1
	if matching_count < 2:
		return {"ok": false, "reason": "Need 2+ matching %s cells to Blast." % target_sym}

	state.blasts_left = int(state.blasts_left) - 1
	state.spore_shroom_symbol = target_sym
	var gen: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()

	var grid: Array[String] = state.last_slot_grid.duplicate()
	# Cascade per column
	for col in range(3):
		var kept: Array[String] = []
		for row in range(2, -1, -1):
			var idx: int = row * 3 + col
			if grid[idx] != target_sym:
				kept.append(grid[idx])
		for row in range(2, -1, -1):
			var idx_w: int = row * 3 + col
			var k_idx: int = 2 - row
			if k_idx < kept.size():
				grid[idx_w] = kept[k_idx]
			else:
				grid[idx_w] = _roll_symbol(state, idx_w, str(state.selected_slot_core), gen)

	if matching_count >= 4:
		state.add_tokens(1)

	state.last_slot_grid = grid.duplicate()
	var eval: Dictionary = _evaluate_grid(state, grid, str(state.selected_slot_core), false, gen)
	state.loadout_changed.emit()
	return {
		"ok": true,
		"blasted": matching_count,
		"symbol": target_sym,
		"grid": grid,
		"matched_lines": eval["matched_lines"],
		"drones_gained": eval["drones_gained"],
		"parts_gained": eval["parts_gained"],
		"imprints_gained": eval["imprints_gained"],
	}


static func _line_match_symbol(a: String, b: String, c: String) -> String:
	var non_joker: Array[String] = []
	for s: String in [a, b, c]:
		if s != "JOKER":
			non_joker.append(s)
	if non_joker.is_empty():
		return "JOKER"
	var first: String = non_joker[0]
	for s: String in non_joker:
		if s != first:
			return ""
	return first


static func _evaluate_grid(
	state: Node,
	grid: Array[String],
	active_core: String,
	is_golden: bool,
	gen: RandomNumberGenerator
) -> Dictionary:
	var matched_lines: Array[Dictionary] = []
	var drones_gained: int = 0
	var parts_gained: int = 0
	var imprints_gained: int = 0

	for line in LINES:
		var idx0: int = int(line[0])
		var idx1: int = int(line[1])
		var idx2: int = int(line[2])
		var a: String = grid[idx0]
		var b: String = grid[idx1]
		var c: String = grid[idx2]
		var win_sym: String = _line_match_symbol(a, b, c)
		if win_sym == "":
			continue

		var line_golden: bool = is_golden and (4 in [idx0, idx1, idx2])
		var has_joker: bool = ("JOKER" in [a, b, c])
		matched_lines.append({"symbol": win_sym, "indices": line, "golden": line_golden})

		if win_sym == "JOKER":
			drones_gained += 1
			DroneSquadSystem.summon_drone(state, "jester", 2 if line_golden else 1, gen)
		elif win_sym == "DRONE":
			drones_gained += 1
			state.absorbed_drone_bonus += 0.12
			DroneSquadSystem.summon_drone(state, "", 2 if line_golden else 1, gen)
			if has_joker and active_core == "wildcard":
				drones_gained += 1
				DroneSquadSystem.summon_drone(state, "", 1, gen)
		elif win_sym == "IMPRINT":
			imprints_gained += 1
			state.active_imprints.append("Frostbite +10% Crit")
			state.add_essence(2)
		elif win_sym == "STAR":
			state.add_tokens(2)
			state.add_shards(2)
		elif win_sym == "TECH":
			parts_gained += 1
			var tech_pool: Array[String] = ["overdrive_cell", "hull_shred", "leech_core", "spike_bumper", "magnifier"]
			var t_pick: String = tech_pool[gen.randi_range(0, tech_pool.size() - 1)]
			state.add_part(state.Category.TECH, t_pick, 2 if line_golden else 1, false)
		else:
			parts_gained += 1
			var w_pool: Array[String] = ["candy_turret", "icicle_ranger", "frost_amp", "snow_mortar"]
			var w_pick: String = w_pool[gen.randi_range(0, w_pool.size() - 1)]
			state.add_part(state.Category.WEAPON, w_pick, 2 if line_golden else 1, false)

	return {
		"matched_lines": matched_lines,
		"drones_gained": drones_gained,
		"parts_gained": parts_gained,
		"imprints_gained": imprints_gained,
	}


static func _check_milestone_core_draft(state: Node, gen: RandomNumberGenerator) -> void:
	if not ([5, 12, 20, 30].has(int(state.total_spins))):
		return
	var locked_pool: Array[String] = []
	for k: String in CORE_CATALOG.keys():
		if k != "" and not (k in state.unlocked_cores):
			locked_pool.append(k)
	if locked_pool.is_empty():
		return
	var draft: Array[String] = []
	while draft.size() < 3 and not locked_pool.is_empty():
		var idx: int = gen.randi_range(0, locked_pool.size() - 1)
		draft.append(locked_pool[idx])
		locked_pool.remove_at(idx)
	state.pending_core_draft = draft
