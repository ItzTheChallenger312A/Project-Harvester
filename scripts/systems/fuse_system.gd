class_name FuseSystem
extends RefCounted

# Corebound-inspired progressive fuse power with x4 same-key bonus
# Tier N -> N+1 requires base_cost fuse points (kept compact for 19-day side-quest pacing)
const UPGRADE_COST_BY_TIER: Dictionary = {
	1: 4,
	2: 8,
	3: 16,
	4: 32,
	5: 64,
	6: 128,
}


static func item_fuse_value(source_item: Dictionary, target_item: Dictionary) -> int:
	var tier: int = int(source_item.get("tier", 1))
	var base_val: int = int(pow(2.0, float(maxi(tier - 1, 0))))
	if str(source_item.get("key", "")) == str(target_item.get("key", "")):
		return base_val * 4
	return base_val


static func smart_multi_merge(target_id: int, target_tier: int, state: Node) -> Dictionary:
	var target: Dictionary = state.get_item(target_id)
	if target.is_empty():
		return {"ok": false, "reason": "Target item not found", "consumed": 0, "new_tier": 0}

	var current_tier: int = int(target["tier"])
	var clamped_goal: int = clampi(target_tier, current_tier, 7)
	if clamped_goal <= current_tier:
		return {"ok": false, "reason": "Already at or above target tier", "consumed": 0, "new_tier": current_tier}

	# Collect eligible unlocked, unequipped items of the same category
	var candidates: Array[Dictionary] = []
	for item in state.inventory:
		var iid: int = int(item["id"])
		if iid == target_id:
			continue
		if bool(item.get("locked", false)) or state.is_equipped(iid):
			continue
		if int(item.get("category", -1)) != int(target["category"]):
			continue
		candidates.append(item)

	# Prefer same-key items (x4 fuse bonus) and lower tiers first
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_same: int = 1 if str(a["key"]) == str(target["key"]) else 0
		var b_same: int = 1 if str(b["key"]) == str(target["key"]) else 0
		if a_same != b_same:
			return a_same > b_same
		return int(a["tier"]) < int(b["tier"])
	)

	var total_needed: int = 0
	for t in range(current_tier, clamped_goal):
		total_needed += int(UPGRADE_COST_BY_TIER.get(t, 9999))

	var accumulated: int = 0
	var consumed_ids: Array[int] = []
	for cand in candidates:
		if accumulated >= total_needed:
			break
		accumulated += item_fuse_value(cand, target)
		consumed_ids.append(int(cand["id"]))

	if accumulated < total_needed:
		return {
			"ok": false,
			"reason": "Need %d fuse power, only %d available from unlocked spare parts" % [total_needed, accumulated],
			"consumed": 0,
			"new_tier": current_tier,
		}

	# Remove consumed items from inventory
	var new_inv: Array[Dictionary] = []
	for item in state.inventory:
		if int(item["id"]) in consumed_ids:
			continue
		new_inv.append(item)
	state.inventory = new_inv

	# Upgrade target tier
	for item in state.inventory:
		if int(item["id"]) == target_id:
			item["tier"] = clamped_goal
			break

	state.loadout_changed.emit()
	state.inventory_changed.emit()
	return {"ok": true, "reason": "Upgraded", "consumed": consumed_ids.size(), "new_tier": clamped_goal}
