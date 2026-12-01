extends Node

signal loadout_changed
signal inventory_changed
signal tokens_changed(new_amount: int)

enum Category { HULL, WEAPON, TECH }

const TIER_NAMES: Array[String] = [
	"",
	"Scrap *1",
	"Tarnished *2",
	"Pure *3",
	"Toxic *4",
	"Frozen *5",
	"Geared *6",
	"Magmatic *7",
]

# Base definitions for Corebound-inspired winter parts
const HULL_DEFS: Dictionary = {
	"sleigh_crawler": {
		"name": "Sleigh-Crawler",
		"base_hp": 120.0,
		"speed": 260.0,
		"jump_velocity": -520.0,
		"weapon_slots": 3,
		"tech_slots": 4,
		"can_dash": false,
		"dash_mortar_bonus": false,
	},
	"blizzard_dasher": {
		"name": "Blizzard-Dasher",
		"base_hp": 80.0,
		"speed": 340.0,
		"jump_velocity": -540.0,
		"weapon_slots": 2,
		"tech_slots": 3,
		"can_dash": true,
		"dash_mortar_bonus": true,
	},
	"icebreaker_tank": {
		"name": "Icebreaker-Tank",
		"base_hp": 220.0,
		"speed": 200.0,
		"jump_velocity": -470.0,
		"weapon_slots": 3,
		"tech_slots": 6,
		"can_dash": false,
		"dash_mortar_bonus": false,
	},
}

const WEAPON_DEFS: Dictionary = {
	"candy_turret": {
		"name": "Candy Turret",
		"damage": 16.0,
		"fire_interval": 0.24,
		"projectile_speed": 720.0,
		"gravity_scale": 0.0,
		"is_node": false,
		"tech_bonus": 0,
	},
	"snow_mortar": {
		"name": "Snow Mortar",
		"damage": 38.0,
		"fire_interval": 0.75,
		"projectile_speed": 520.0,
		"gravity_scale": 1.0,
		"is_node": false,
		"tech_bonus": 0,
	},
	"starlight_siphon": {
		"name": "Starlight Siphon",
		"damage": 65.0,
		"fire_interval": 1.4,
		"projectile_speed": 980.0,
		"gravity_scale": 0.0,
		"is_node": false,
		"tech_bonus": 0,
	},
	"festive_node": {
		"name": "Festive Node",
		"damage": 0.0,
		"fire_interval": 999.0,
		"projectile_speed": 0.0,
		"gravity_scale": 0.0,
		"is_node": true,
		"tech_bonus": 2,
	},
}

const TECH_DEFS: Dictionary = {
	"grapple_hook": {"name": "Grapple Hookshot", "extra_jumps": 1},
	"overdrive_cell": {"name": "Overdrive Cell", "fire_rate_bonus": 0.18},
	"hull_shred": {"name": "Frost Plating", "hp_bonus": 40.0},
	"spike_bumper": {"name": "Candy Spike", "contact_damage": 20.0},
	"collector_drone": {"name": "Gift Drone", "auto_loot": true, "drone_dps": 8.0},
}

var inventory: Array[Dictionary] = []
var next_item_id: int = 1

var equipped_hull_id: int = -1
var equipped_weapon_ids: Array[int] = []
var equipped_tech_ids: Array[int] = []

var holiday_tokens: int = 3
var absorbed_drone_bonus: float = 0.0
var active_imprints: Array[String] = []


func _ready() -> void:
	if inventory.is_empty():
		seed_starter_inventory()


func seed_starter_inventory() -> void:
	inventory.clear()
	next_item_id = 1
	equipped_weapon_ids.clear()
	equipped_tech_ids.clear()

	var crawler_id: int = add_part(Category.HULL, "sleigh_crawler", 1, true)
	add_part(Category.HULL, "blizzard_dasher", 1, false)
	add_part(Category.HULL, "icebreaker_tank", 1, false)

	var turret_id: int = add_part(Category.WEAPON, "candy_turret", 1, true)
	add_part(Category.WEAPON, "snow_mortar", 1, false)
	add_part(Category.WEAPON, "festive_node", 1, false)

	# Extra scrap parts to test Smart Multi-Merge immediately
	for i in range(6):
		add_part(Category.WEAPON, "candy_turret", 1, false)

	var hook_id: int = add_part(Category.TECH, "grapple_hook", 1, true)
	var overdrive_id: int = add_part(Category.TECH, "overdrive_cell", 1, true)
	add_part(Category.TECH, "collector_drone", 1, false)

	equipped_hull_id = crawler_id
	equipped_weapon_ids = [turret_id]
	equipped_tech_ids = [hook_id, overdrive_id]
	loadout_changed.emit()
	inventory_changed.emit()


func add_part(category: Category, key: String, tier: int, locked: bool = false) -> int:
	var item_id: int = next_item_id
	next_item_id += 1
	inventory.append({
		"id": item_id,
		"category": category,
		"key": key,
		"tier": clampi(tier, 1, 7),
		"locked": locked,
	})
	inventory_changed.emit()
	return item_id


func get_item(item_id: int) -> Dictionary:
	for item in inventory:
		if int(item["id"]) == item_id:
			return item
	return {}


func is_equipped(item_id: int) -> bool:
	if item_id == equipped_hull_id:
		return true
	if item_id in equipped_weapon_ids:
		return true
	if item_id in equipped_tech_ids:
		return true
	return false


func equip_hull(item_id: int) -> void:
	var item: Dictionary = get_item(item_id)
	if item.is_empty() or int(item["category"]) != Category.HULL:
		return
	equipped_hull_id = item_id
	_clamp_equipped_slots()
	loadout_changed.emit()


func toggle_equip_weapon(item_id: int) -> void:
	if item_id in equipped_weapon_ids:
		equipped_weapon_ids.erase(item_id)
		_clamp_equipped_slots()
		loadout_changed.emit()
		return
	var stats: Dictionary = get_effective_stats()
	if equipped_weapon_ids.size() < int(stats["weapon_slots"]):
		equipped_weapon_ids.append(item_id)
		loadout_changed.emit()


func toggle_equip_tech(item_id: int) -> void:
	if item_id in equipped_tech_ids:
		equipped_tech_ids.erase(item_id)
		loadout_changed.emit()
		return
	var stats: Dictionary = get_effective_stats()
	if equipped_tech_ids.size() < int(stats["tech_slots"]):
		equipped_tech_ids.append(item_id)
		loadout_changed.emit()


func _clamp_equipped_slots() -> void:
	var hull_def: Dictionary = get_equipped_hull_def()
	var max_w: int = int(hull_def.get("weapon_slots", 3))
	while equipped_weapon_ids.size() > max_w:
		equipped_weapon_ids.pop_back()
	var stats: Dictionary = get_effective_stats()
	var max_t: int = int(stats["tech_slots"])
	while equipped_tech_ids.size() > max_t:
		equipped_tech_ids.pop_back()


func get_equipped_hull_def() -> Dictionary:
	var item: Dictionary = get_item(equipped_hull_id)
	if item.is_empty():
		return HULL_DEFS["sleigh_crawler"]
	var key: String = str(item["key"])
	return HULL_DEFS.get(key, HULL_DEFS["sleigh_crawler"])


func tier_multiplier(tier: int) -> float:
	return pow(1.45, float(maxi(tier - 1, 0)))


func get_effective_stats() -> Dictionary:
	var hull_item: Dictionary = get_item(equipped_hull_id)
	var hull_tier: int = int(hull_item.get("tier", 1)) if not hull_item.is_empty() else 1
	var hull_def: Dictionary = get_equipped_hull_def()

	var max_hp: float = float(hull_def["base_hp"]) * tier_multiplier(hull_tier)
	var speed: float = float(hull_def["speed"])
	var jump_velocity: float = float(hull_def["jump_velocity"])
	var weapon_slots: int = int(hull_def["weapon_slots"])
	var tech_slots: int = int(hull_def["tech_slots"])
	var extra_jumps: int = 0
	var fire_rate_mult: float = 1.0 + absorbed_drone_bonus
	var contact_damage: float = 0.0
	var has_collector_drone: bool = false
	var drone_dps: float = 0.0

	for wid in equipped_weapon_ids:
		var w_item: Dictionary = get_item(wid)
		if w_item.is_empty():
			continue
		var w_def: Dictionary = WEAPON_DEFS.get(str(w_item["key"]), {})
		if bool(w_def.get("is_node", false)):
			tech_slots += int(w_def.get("tech_bonus", 2))

	for tid in equipped_tech_ids:
		var t_item: Dictionary = get_item(tid)
		if t_item.is_empty():
			continue
		var t_tier: int = int(t_item["tier"])
		var t_def: Dictionary = TECH_DEFS.get(str(t_item["key"]), {})
		var mult: float = tier_multiplier(t_tier)
		extra_jumps += int(t_def.get("extra_jumps", 0))
		fire_rate_mult += float(t_def.get("fire_rate_bonus", 0.0)) * mult
		max_hp += float(t_def.get("hp_bonus", 0.0)) * mult
		contact_damage += float(t_def.get("contact_damage", 0.0)) * mult
		if bool(t_def.get("auto_loot", false)):
			has_collector_drone = true
			drone_dps += float(t_def.get("drone_dps", 0.0)) * mult

	var total_dps: float = drone_dps
	for wid in equipped_weapon_ids:
		var w_item: Dictionary = get_item(wid)
		if w_item.is_empty():
			continue
		var w_def: Dictionary = WEAPON_DEFS.get(str(w_item["key"]), {})
		if bool(w_def.get("is_node", false)):
			continue
		var dmg: float = float(w_def.get("damage", 0.0)) * tier_multiplier(int(w_item["tier"]))
		var interval: float = maxf(float(w_def.get("fire_interval", 0.5)) / fire_rate_mult, 0.06)
		total_dps += dmg / interval

	return {
		"hull_name": str(hull_def["name"]),
		"max_hp": max_hp,
		"speed": speed,
		"jump_velocity": jump_velocity,
		"weapon_slots": weapon_slots,
		"tech_slots": tech_slots,
		"extra_jumps": extra_jumps,
		"fire_rate_mult": fire_rate_mult,
		"contact_damage": contact_damage,
		"can_dash": bool(hull_def.get("can_dash", false)),
		"dash_mortar_bonus": bool(hull_def.get("dash_mortar_bonus", false)),
		"has_collector_drone": has_collector_drone,
		"effective_dps": total_dps,
	}


func add_tokens(amount: int) -> void:
	holiday_tokens = maxi(holiday_tokens + amount, 0)
	tokens_changed.emit(holiday_tokens)
