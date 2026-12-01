class_name DroneSquadSystem
extends RefCounted

# Slotbound-inspired Drone Classes, Imprints, Unit Traits, Star Promotions & Factions
const CLASS_DEFS: Dictionary = {
	"vanguard": {"name": "Vanguard", "imprint": "Majesty", "subclasses": ["", "Guard", "White Knight", "Grail Knight"], "faction": "Celestial"},
	"archer": {"name": "Archer", "imprint": "Volley", "subclasses": ["", "Ranger", "Cupid", "Seraph"], "faction": "Celestial"},
	"mage": {"name": "Mage", "imprint": "Chill", "subclasses": ["", "Caster", "Diviner", "Oracle"], "faction": "Arcane"},
	"spearman": {"name": "Spearman", "imprint": "Pierce", "subclasses": ["", "Lancer", "Spear Adept", "Lance Master"], "faction": "Engineer"},
	"duelist": {"name": "Duelist", "imprint": "Lifesteal", "subclasses": ["", "Blade", "Phantom", "Dullahan"], "faction": "Undead"},
	"jester": {"name": "Jester", "imprint": "Shrink", "subclasses": ["", "Jester", "Royal Jester", "Grand Jester"], "faction": "Outlaw"},
}

const TRAIT_POOLS: Dictionary = {
	"common": ["Lunchbox", "Golden Egg", "Bounty", "Opening Strike"],
	"rare": ["Rapid Strikes", "Calculated Luck", "Bloodbath"],
	"legend": ["Solitude", "Versatile"],
}

const FATE_STONES: Dictionary = {
	"origin_stone": {"name": "Origin Stone", "desc": "Summons 1 random 1* Drone immediately."},
	"omen_stone": {"name": "Omen Stone", "desc": "Summons 1 Drone biased toward your lead Drone's Class."},
	"special_stone": {"name": "Special Stone", "desc": "25% chance to summon a Special Jester Drone."},
	"mastery_stone": {"name": "Mastery Stone", "desc": "Summons an instant 2* Promoted Drone with Faction tag."},
}


static func _pick_trait(gen: RandomNumberGenerator) -> Dictionary:
	var roll: float = gen.randf()
	if roll < 0.70:
		var arr: Array = TRAIT_POOLS["common"]
		return {"name": str(arr[gen.randi_range(0, arr.size() - 1)]), "rarity": "Common"}
	elif roll < 0.95:
		var arr_r: Array = TRAIT_POOLS["rare"]
		return {"name": str(arr_r[gen.randi_range(0, arr_r.size() - 1)]), "rarity": "Rare"}
	var arr_l: Array = TRAIT_POOLS["legend"]
	return {"name": str(arr_l[gen.randi_range(0, arr_l.size() - 1)]), "rarity": "Legend"}


static func summon_drone(
	state: Node,
	class_key: String = "",
	start_stars: int = 1,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var gen: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()

	var chosen_key: String = class_key
	if chosen_key == "" or not CLASS_DEFS.has(chosen_key):
		var std_keys: Array[String] = ["vanguard", "archer", "mage", "spearman", "duelist"]
		chosen_key = std_keys[gen.randi_range(0, std_keys.size() - 1)]

	var c_def: Dictionary = CLASS_DEFS[chosen_key]
	var stars: int = clampi(start_stars, 1, 3)
	var absorb_lv: int = 1 if stars == 1 else (3 if stars == 2 else 6)
	var trait_info: Dictionary = _pick_trait(gen)
	var subs: Array = c_def["subclasses"]
	var sub_name: String = str(subs[stars])
	var fac: String = str(c_def["faction"]) if stars >= 2 else ""

	var did: int = int(state.next_drone_id)
	state.next_drone_id = did + 1
	var drone: Dictionary = {
		"id": did,
		"class_key": chosen_key,
		"name": sub_name,
		"subclass": sub_name,
		"stars": stars,
		"absorb_lv": absorb_lv,
		"imprint": str(c_def["imprint"]),
		"imprint_lv": 1,
		"trait": str(trait_info["name"]),
		"trait_rarity": str(trait_info["rarity"]),
		"faction": fac,
		"awakened": false,
		"locked": false,
	}
	state.drone_squad.append(drone)
	recompute_squad_bonuses(state)
	state.squad_changed.emit()
	state.loadout_changed.emit()
	return drone


static func toggle_drone_lock(state: Node, drone_id: int) -> void:
	for d: Dictionary in state.drone_squad:
		if int(d["id"]) == drone_id:
			d["locked"] = not bool(d.get("locked", false))
			state.squad_changed.emit()
			return


static func absorb_drone(state: Node, donor_id: int, recipient_id: int) -> Dictionary:
	if donor_id == recipient_id:
		return {"ok": false, "reason": "Cannot absorb self"}
	var donor_idx: int = -1
	var rec_idx: int = -1
	for i in range(state.drone_squad.size()):
		var did: int = int(state.drone_squad[i]["id"])
		if did == donor_id:
			donor_idx = i
		elif did == recipient_id:
			rec_idx = i
	if donor_idx == -1 or rec_idx == -1:
		return {"ok": false, "reason": "Drone not found"}

	var donor: Dictionary = state.drone_squad[donor_idx]
	if bool(donor.get("locked", false)):
		return {"ok": false, "reason": "Donor is Padlock-protected"}
	var rec: Dictionary = state.drone_squad[rec_idx]

	var lv_gain: int = maxi(1, int(donor.get("absorb_lv", 1)))
	var same_imprint: bool = str(donor.get("imprint", "")) == str(rec.get("imprint", ""))
	if same_imprint:
		rec["imprint_lv"] = mini(int(rec.get("imprint_lv", 1)) + 1, 5)
		lv_gain += 1
	if str(donor.get("trait", "")) == "Lunchbox":
		lv_gain += 2
	elif str(donor.get("trait", "")) == "Golden Egg":
		state.add_essence(3)

	rec["absorb_lv"] = int(rec.get("absorb_lv", 1)) + lv_gain
	var new_lv: int = int(rec["absorb_lv"])
	var c_def: Dictionary = CLASS_DEFS.get(str(rec["class_key"]), CLASS_DEFS["vanguard"])
	var subs: Array = c_def["subclasses"]

	var promoted: bool = false
	if new_lv >= 6 and int(rec["stars"]) < 3:
		rec["stars"] = 3
		rec["subclass"] = str(subs[3])
		rec["name"] = str(subs[3])
		rec["faction"] = str(c_def["faction"])
		promoted = true
	elif new_lv >= 3 and int(rec["stars"]) < 2:
		rec["stars"] = 2
		rec["subclass"] = str(subs[2])
		rec["name"] = str(subs[2])
		rec["faction"] = str(c_def["faction"])
		promoted = true

	if new_lv >= 10 and not bool(rec.get("awakened", false)):
		rec["awakened"] = true

	# Bloodline Seal Core: first absorb of sector primes next spin for 3 matching symbols
	if state.selected_slot_core == "bloodline_seal":
		state.bloodline_seal_primed = "DRONE"

	state.drone_squad.remove_at(donor_idx)
	recompute_squad_bonuses(state)
	state.squad_changed.emit()
	state.loadout_changed.emit()
	return {
		"ok": true,
		"recipient_name": str(rec["name"]),
		"new_lv": new_lv,
		"stars": int(rec["stars"]),
		"promoted": promoted,
		"same_imprint": same_imprint,
	}


static func auto_absorb_lowest(state: Node, recipient_id: int) -> int:
	var rec_exists: bool = false
	for d: Dictionary in state.drone_squad:
		if int(d["id"]) == recipient_id:
			rec_exists = true
			break
	if not rec_exists:
		return 0

	var donors: Array[Dictionary] = []
	for d: Dictionary in state.drone_squad:
		var did: int = int(d["id"])
		if did == recipient_id or bool(d.get("locked", false)):
			continue
		if int(d.get("stars", 1)) > 1:
			continue
		donors.append(d)

	donors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("absorb_lv", 1)) < int(b.get("absorb_lv", 1))
	)

	var count: int = 0
	for donor in donors:
		var res: Dictionary = absorb_drone(state, int(donor["id"]), recipient_id)
		if bool(res.get("ok", false)):
			count += 1
	return count


static func recompute_squad_bonuses(state: Node) -> void:
	var total_lv: int = 0
	var imprints: Array[String] = []
	for d: Dictionary in state.drone_squad:
		total_lv += maxi(0, int(d.get("absorb_lv", 1)) - 1)
		var imp_tag: String = "%s Lv.%d" % [str(d.get("imprint", "")), int(d.get("imprint_lv", 1))]
		if not (imp_tag in imprints):
			imprints.append(imp_tag)
	# Preserve any direct imprint procs while keeping drone absorb fire-rate scaling responsive
	state.absorbed_drone_bonus = maxf(state.absorbed_drone_bonus, float(total_lv) * 0.06)
	for imp: String in imprints:
		if not (imp in state.active_imprints):
			state.active_imprints.append(imp)


static func use_fate_stone(state: Node, stone_key: String = "", rng: RandomNumberGenerator = null) -> Dictionary:
	if state.fate_stones.is_empty():
		return {"ok": false, "reason": "No Fate Stones available"}
	var chosen_stone: String = stone_key
	if chosen_stone == "" or not (chosen_stone in state.fate_stones):
		chosen_stone = str(state.fate_stones[0])
	var idx: int = state.fate_stones.find(chosen_stone)
	if idx != -1:
		state.fate_stones.remove_at(idx)

	var gen: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()

	var class_key: String = ""
	var stars: int = 1
	if chosen_stone == "omen_stone" and not state.drone_squad.is_empty():
		class_key = str(state.drone_squad[0].get("class_key", ""))
	elif chosen_stone == "special_stone" and gen.randf() < 0.25:
		class_key = "jester"
	elif chosen_stone == "mastery_stone":
		stars = 2

	var drone: Dictionary = summon_drone(state, class_key, stars, gen)
	return {"ok": true, "stone": chosen_stone, "drone": drone}
