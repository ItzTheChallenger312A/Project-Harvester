class_name SlotMachineSystem
extends RefCounted

# Slotbound-inspired 3x3 Festive Gift-Slot Machine
const SYMBOLS: Array[String] = ["DRONE", "CANDY", "SNOW", "STAR", "IMPRINT"]

const LINES: Array[Array] = [
	[0, 1, 2], [3, 4, 5], [6, 7, 8], # rows
	[0, 3, 6], [1, 4, 7], [2, 5, 8], # cols
	[0, 4, 8], [2, 4, 6],            # diagonals
]


static func spin(state: Node, active_core: String = "", rng: RandomNumberGenerator = null) -> Dictionary:
	if int(state.holiday_tokens) <= 0:
		return {"ok": false, "reason": "Not enough Holiday Tokens"}

	state.add_tokens(-1)
	var gen: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()

	var grid: Array[String] = []
	for i in range(9):
		var sym: String = SYMBOLS[gen.randi_range(0, SYMBOLS.size() - 1)]
		# Core odds manipulation (Slotbound mechanic)
		if active_core == "loaded_dice" and (i % 3) == 1 and gen.randf() < 0.65:
			sym = "DRONE"
		elif active_core == "frostbite" and i == 4 and gen.randf() < 0.8:
			sym = "IMPRINT"
		grid.append(sym)

	var matched_lines: Array[Dictionary] = []
	var drones_gained: int = 0
	var parts_gained: int = 0
	var imprints_gained: int = 0

	for line in LINES:
		var a: String = grid[int(line[0])]
		var b: String = grid[int(line[1])]
		var c: String = grid[int(line[2])]
		if a == b and b == c:
			matched_lines.append({"symbol": a, "indices": line})
			if a == "DRONE":
				drones_gained += 1
				state.absorbed_drone_bonus += 0.12
			elif a == "IMPRINT":
				imprints_gained += 1
				state.active_imprints.append("Frostbite +10% Crit")
			elif a == "STAR":
				state.add_tokens(2)
			else:
				parts_gained += 1
				state.add_part(state.Category.WEAPON, "candy_turret", 1, false)

	# Even without 3-in-a-row, count absorbed scrap drones for steady progression
	var drone_cells: int = 0
	for sym in grid:
		if sym == "DRONE":
			drone_cells += 1
	if drone_cells >= 3 and drones_gained == 0:
		state.absorbed_drone_bonus += 0.05

	state.loadout_changed.emit()
	return {
		"ok": true,
		"grid": grid,
		"matched_lines": matched_lines,
		"drones_gained": drones_gained,
		"parts_gained": parts_gained,
		"imprints_gained": imprints_gained,
	}
