class_name FuseSystem
extends RefCounted

# Corebound-inspired progressive fuse power (*1 Scrap -> *8 Gilded) with x4 same-key bonus
const UPGRADE_COST_BY_TIER: Dictionary = {
	1: 4,
	2: 8,
	3: 16,
	4: 32,
	5: 64,
	6: 128,
	7: 256,
}


static func item_fuse_value(source_item: Dictionary, target_item: Dictionary, inventory_count: int = 12) -> int:
	if int(source_item.get("category", -1)) == GameState.Category.RELIC:
		# Core Filters scale Fuse Power dynamically with collection size (Corebound §2)
		return maxi(8, inventory_count * 2)
	var tier: int = int(source_item.get("tier", 1))
	var base_val: int = int(pow(2.0, float(maxi(tier - 1, 0))))
	if str(source_item.get("key", "")) == str(target_item.get("key", "")):
		return base_val * 4
	return base_val


static func preview_merge(
	target_id: int,
	target_tier: int,
	state: Node,
	allow_shard_topup: bool = false
) -> Dictionary:
	return _plan_merge(target_id, target_tier, state, allow_shard_topup)


static func smart_multi_merge(
	target_id: int,
	target_tier: int,
	state: Node,
	allow_shard_topup: bool = false
) -> Dictionary:
	var plan: Dictionary = _plan_merge(target_id, target_tier, state, allow_shard_topup)
	if not bool(plan["ok"]):
		return plan

	var consumed_ids: Array[int] = plan["consumed_ids"]
	var shards_spent: int = int(plan.get("shards_spent", 0))
	var clamped_goal: int = int(plan["new_tier"])

	if shards_spent > 0:
		state.add_shards(-shards_spent)

	var new_inv: Array[Dictionary] = []
	for item in state.inventory:
		if int(item["id"]) in consumed_ids:
			continue
		new_inv.append(item)
	state.inventory = new_inv

	for item in state.inventory:
		if int(item["id"]) == target_id:
			item["tier"] = clamped_goal
			break

	if state.has_method("_sync_hp_to_max"):
		state._sync_hp_to_max(false)
	state.loadout_changed.emit()
	state.inventory_changed.emit()
	return {
		"ok": true,
		"reason": "Upgraded",
		"consumed": consumed_ids.size(),
		"shards_spent": shards_spent,
		"new_tier": clamped_goal,
	}


static func _plan_merge(
	target_id: int,
	target_tier: int,
	state: Node,
	allow_shard_topup: bool = false
) -> Dictionary:
	var target: Dictionary = state.get_item(target_id)
	if target.is_empty():
		return {"ok": false, "reason": "Target item not found", "consumed": 0, "shards_spent": 0, "new_tier": 0, "needed": 0, "available": 0, "consumed_ids": [] as Array[int]}

	var current_tier: int = int(target["tier"])
	var clamped_goal: int = clampi(target_tier, current_tier, 8)
	if clamped_goal <= current_tier:
		return {"ok": false, "reason": "Already at or above target tier", "consumed": 0, "shards_spent": 0, "new_tier": current_tier, "needed": 0, "available": 0, "consumed_ids": [] as Array[int]}

	var inv_size: int = state.inventory.size()
	var candidates: Array[Dictionary] = []
	for item in state.inventory:
		var iid: int = int(item["id"])
		if iid == target_id:
			continue
		if bool(item.get("locked", false)) or state.is_equipped(iid):
			continue
		var cat: int = int(item.get("category", -1))
		# Same category OR universal Relic (Core Filter) fuse fodder
		if cat != int(target["category"]) and cat != state.Category.RELIC:
			continue
		candidates.append(item)

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_same: int = 1 if str(a["key"]) == str(target["key"]) else 0
		var b_same: int = 1 if str(b["key"]) == str(target["key"]) else 0
		if a_same != b_same:
			return a_same > b_same
		var a_relic: int = 1 if int(a["category"]) == state.Category.RELIC else 0
		var b_relic: int = 1 if int(b["category"]) == state.Category.RELIC else 0
		if a_relic != b_relic:
			return a_relic < b_relic # use regular spare parts before burning Relics
		return int(a["tier"]) < int(b["tier"])
	)

	var total_needed: int = 0
	for t in range(current_tier, clamped_goal):
		total_needed += int(UPGRADE_COST_BY_TIER.get(t, 9999))

	var total_available: int = 0
	for cand in candidates:
		total_available += item_fuse_value(cand, target, inv_size)

	var accumulated: int = 0
	var consumed_ids: Array[int] = []
	for cand in candidates:
		if accumulated >= total_needed:
			break
		accumulated += item_fuse_value(cand, target, inv_size)
		consumed_ids.append(int(cand["id"]))

	var missing: int = maxi(total_needed - accumulated, 0)
	var shards_spent: int = 0
	if missing > 0:
		if allow_shard_topup and int(state.shards) >= missing:
			shards_spent = missing
		else:
			return {
				"ok": false,
				"reason": "Need %d fuse power, only %d avail from spares" % [total_needed, accumulated],
				"consumed": 0,
				"shards_spent": 0,
				"new_tier": current_tier,
				"needed": total_needed,
				"available": total_available,
				"consumed_ids": [] as Array[int],
			}

	return {
		"ok": true,
		"reason": "Ready (+%d Shards)" % shards_spent if shards_spent > 0 else "Ready",
		"consumed": consumed_ids.size(),
		"shards_spent": shards_spent,
		"new_tier": clamped_goal,
		"needed": total_needed,
		"available": total_available,
		"consumed_ids": consumed_ids,
	}
