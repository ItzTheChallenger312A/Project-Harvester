extends Node

signal loadout_changed
signal inventory_changed
signal tokens_changed(new_amount: int)
signal currencies_changed
signal sector_changed
signal squad_changed
signal settings_changed

enum Category { HULL, WEAPON, TECH, RELIC }

const SAVE_PATH := "user://harvester_save.json"

const TIER_NAMES: Array[String] = [
	"",
	"Scrap *1",
	"Tarnished *2",
	"Pure *3",
	"Toxic *4",
	"Frozen *5",
	"Geared *6",
	"Magmatic *7",
	"Gilded *8",
]

const HULL_DEFS: Dictionary = {
	"sleigh_crawler": {
		"name": "Sleigh-Crawler",
		"base_hp": 120.0,
		"speed": 260.0,
		"jump_velocity": -520.0,
		"weapon_slots": 3,
		"tech_slots": 4,
		"tech_slots_by_tier": [0, 4, 5, 6, 8, 10, 12, 14, 16],
		"can_dash": false,
		"dash_mortar_bonus": false,
		"accel": 2200.0,
		"friction": 2200.0,
		"sprite": "res://assets/sprites/hull_crawler.png",
	},
	"blizzard_dasher": {
		"name": "Blizzard-Dasher",
		"base_hp": 85.0,
		"speed": 340.0,
		"jump_velocity": -540.0,
		"weapon_slots": 2,
		"tech_slots": 3,
		"tech_slots_by_tier": [0, 3, 4, 5, 6, 8, 10, 12, 13],
		"can_dash": true,
		"dash_mortar_bonus": true,
		"accel": 2400.0,
		"friction": 1800.0,
		"sprite": "res://assets/sprites/hull_dasher.png",
	},
	"icebreaker_tank": {
		"name": "Icebreaker-Tank",
		"base_hp": 220.0,
		"speed": 200.0,
		"jump_velocity": -470.0,
		"weapon_slots": 3,
		"tech_slots": 6,
		"tech_slots_by_tier": [0, 6, 7, 8, 9, 10, 11, 12, 13],
		"can_dash": false,
		"dash_mortar_bonus": false,
		"accel": 1700.0,
		"friction": 2400.0,
		"sprite": "res://assets/sprites/hull_tank.png",
	},
	"reindeer_strider": {
		"name": "Reindeer-Strider",
		"base_hp": 100.0,
		"speed": 420.0,
		"jump_velocity": -560.0,
		"weapon_slots": 3,
		"tech_slots": 3,
		"tech_slots_by_tier": [0, 3, 4, 5, 7, 8, 10, 12, 14],
		"can_dash": false,
		"dash_mortar_bonus": false,
		"accel": 1450.0,
		"friction": 920.0,
		"sprite": "res://assets/sprites/hull_strider.png",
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
		"sprite": "res://assets/sprites/proj_bolt.png",
	},
	"icicle_ranger": {
		"name": "Icicle Ranger",
		"damage": 62.0,
		"fire_interval": 1.35,
		"projectile_speed": 1080.0,
		"gravity_scale": 0.0,
		"pierce": 1,
		"is_node": false,
		"tech_bonus": 0,
		"sprite": "res://assets/sprites/proj_icicle.png",
	},
	"frost_amp": {
		"name": "Frost Amp",
		"damage": 24.0,
		"fire_interval": 0.72,
		"projectile_speed": 0.0,
		"gravity_scale": 0.0,
		"is_amp": true,
		"chain_count": 4,
		"chain_range": 210.0,
		"is_node": false,
		"tech_bonus": 0,
	},
	"snow_mortar": {
		"name": "Snow Mortar",
		"damage": 38.0,
		"fire_interval": 0.75,
		"projectile_speed": 520.0,
		"gravity_scale": 1.0,
		"aoe_radius": 72.0,
		"is_node": false,
		"tech_bonus": 0,
		"sprite": "res://assets/sprites/proj_mortar.png",
	},
	"aurora_nova": {
		"name": "Aurora Nova",
		"damage": 10.0,
		"fire_interval": 0.12,
		"projectile_speed": 0.0,
		"gravity_scale": 0.0,
		"is_beam": true,
		"beam_range": 380.0,
		"close_mult": 2.8,
		"is_node": false,
		"tech_bonus": 0,
	},
	"ember_hearth": {
		"name": "Ember Hearth",
		"damage": 12.0,
		"fire_interval": 0.14,
		"projectile_speed": 420.0,
		"gravity_scale": 0.0,
		"is_flame": true,
		"burn_dps_ratio": 0.5,
		"burn_duration": 3.5,
		"is_node": false,
		"tech_bonus": 0,
	},
	"starlight_siphon": {
		"name": "Starlight Siphon",
		"damage": 65.0,
		"fire_interval": 1.4,
		"projectile_speed": 980.0,
		"gravity_scale": 0.0,
		"is_siphon": true,
		"pierce": 6,
		"is_node": false,
		"tech_bonus": 0,
		"sprite": "res://assets/sprites/proj_icicle.png",
	},
	"surge_ornament": {
		"name": "Surge Crystal",
		"damage": 0.0,
		"fire_interval": 999.0,
		"projectile_speed": 0.0,
		"gravity_scale": 0.0,
		"is_surge": true,
		"aoe_radius": 104.0,
		"spike_mult": 0.65,
		"hp_bonus": 24.0,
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
		"hp_bonus": 45.0,
	},
}

const TECH_DEFS: Dictionary = {
	"grapple_hook": {"name": "Grapple Hookshot", "extra_jumps": 1},
	"overdrive_cell": {"name": "Overdrive Cell", "fire_rate_bonus": 0.18},
	"hull_shred": {"name": "Frost Plating", "hp_bonus": 40.0},
	"sleigh_motor": {"name": "Turbo Motor", "speed_bonus": 0.12},
	"coil_spring": {"name": "Coil Spring", "jump_bonus": 0.15},
	"leech_core": {"name": "Leech Core", "heal_on_kill": 12.0},
	"spike_bumper": {"name": "Candy Spike", "contact_damage": 20.0, "knockback_mult": 0.72},
	"collector_drone": {"name": "Gift Drone", "auto_loot": true, "drone_dps": 8.0},
	"shield_unit": {"name": "Shield Unit", "max_per_hull": 1, "shield_hp": 70.0, "shield_cd": 14.0},
	"magnifier": {"name": "Loot Magnifier", "loot_bonus": 0.25},
	"snow_propeller": {"name": "Snow Propeller", "propeller_glide": 0.24},
	"detacher": {"name": "Detacher Tether", "max_per_hull": 1, "range_bonus": 120.0, "auto_aim_mortar": true},
}

const CORE_FILTER_COLORS: Dictionary = {
	"default": {"name": "Arctic Cyan (Default)", "color": Color(0.86, 0.96, 1.0, 1.0)},
	"pink": {"name": "Sugarplum Pink", "color": Color(1.0, 0.56, 0.82, 1.0)},
	"lime": {"name": "Neon Lime", "color": Color(0.72, 1.0, 0.42, 1.0)},
	"yellow": {"name": "Starlight Gold", "color": Color(1.0, 0.88, 0.38, 1.0)},
	"green": {"name": "Pine Emerald", "color": Color(0.45, 0.96, 0.64, 1.0)},
	"orange": {"name": "Magma Hearth", "color": Color(1.0, 0.62, 0.30, 1.0)},
	"purple": {"name": "Aurora Violet", "color": Color(0.78, 0.56, 1.0, 1.0)},
	"white": {"name": "Blizzard Pure", "color": Color(1.0, 1.0, 1.0, 1.0)},
	"obsidian": {"name": "Obsidian Frost", "color": Color(0.55, 0.62, 0.78, 1.0)},
	"cyan": {"name": "Voltheart Cyan", "color": Color(0.32, 0.96, 1.0, 1.0)},
	"festive_red": {"name": "Crimson North", "color": Color(1.0, 0.42, 0.46, 1.0)},
}

const ZONE_DEFS: Array[Dictionary] = [
	{
		"id": 1,
		"name": "Frozen Scrapyard",
		"base_tier": 1,
		"crate": "Scrapyard Crate",
		"pool": ["candy_turret", "icicle_ranger", "grapple_hook", "hull_shred", "sleigh_motor", "overdrive_cell", "coil_spring"],
		"boss": "dreadnought",
		"secret": "spectrum",
	},
	{
		"id": 2,
		"name": "Frostbite Quarry",
		"base_tier": 2,
		"crate": "Quarry Crate",
		"pool": ["frost_amp", "snow_mortar", "leech_core", "spike_bumper", "shield_unit", "magnifier"],
		"boss": "orbital",
		"secret": "voltheart",
	},
	{
		"id": 3,
		"name": "Kinetic Toy Workshop",
		"base_tier": 4,
		"crate": "Workshop Crate",
		"pool": ["aurora_nova", "ember_hearth", "festive_node", "collector_drone", "snow_propeller", "detacher"],
		"boss": "stridelord",
		"secret": "",
	},
	{
		"id": 4,
		"name": "North Pole Core",
		"base_tier": 6,
		"crate": "North Pole Crate",
		"pool": ["starlight_siphon", "aurora_nova", "ember_hearth", "festive_node", "overdrive_cell", "detacher"],
		"boss": "santa_grinch",
		"secret": "",
	},
]

const SHOP_ITEM_DEFS: Dictionary = {
	"necklace_unity": {"name": "Necklace of Unity", "cost": 4, "max_lv": 2, "desc": "+12% DMG per Class in Squad"},
	"rapid_manual": {"name": "Rapid Fire Manual", "cost": 3, "max_lv": 3, "desc": "+14% Weapon & Drone Fire Rate / Lv"},
	"frost_armor": {"name": "Frost Armor Relic", "cost": 3, "max_lv": 3, "desc": "+35 Max HP / Lv"},
	"guardian_totem": {"name": "Guardian Totem", "cost": 5, "max_lv": 2, "desc": "Shield Unit +35 Barrier & -15% CD"},
}

var inventory: Array[Dictionary] = []
var next_item_id: int = 1

var equipped_hull_id: int = -1
var equipped_weapon_ids: Array[int] = []
var equipped_tech_ids: Array[int] = []
var equipped_core_filter_id: int = -1

var holiday_tokens: int = 3
var shards: int = 10
var essence: int = 6
var originite: int = 0

var absorbed_drone_bonus: float = 0.0
var active_imprints: Array[String] = []
var selected_slot_core: String = "loaded_dice"
var unlocked_cores: Array[String] = ["", "loaded_dice", "frostbite", "golden_lever", "black_note", "bloodline_seal"]
var pending_core_draft: Array[String] = []
var slot_machine_mode: String = "nudge" # "nudge" | "blast"
var total_spins: int = 0
var sector_spins: int = 0
var nudges_left: int = 1
var blasts_left: int = 1
var last_slot_grid: Array[String] = []
var bloodline_seal_primed: String = ""
var spore_shroom_symbol: String = ""
var witch_torch_used_sector: bool = false

var drone_squad: Array[Dictionary] = []
var next_drone_id: int = 1
var command_limit: int = 4
var absorb_mode: bool = false
var fate_stones: Array[String] = ["origin_stone"]
var shop_offers: Array[Dictionary] = []
var owned_relics: Dictionary = {}

var current_zone: int = 1
var current_sector: int = 1
var boost_tier: int = 1
var highest_unlocked_zone: int = 1
var highest_cleared_tier: int = 1
var boss_rush_unlocked: bool = false
var endless_unlocked: bool = false
var endless_wave: int = 0
var mode_id: String = "campaign" # "campaign" | "boss_rush" | "endless"
var sandbox_mode: bool = true

var current_hp: float = 120.0
var workshop_open: bool = false

# Accessibility settings
var shake_strength: float = 1.0
var reduce_flashing: bool = false
var high_contrast_telegraphs: bool = false


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_min_size(Vector2i(480, 270))
	if inventory.is_empty():
		seed_starter_inventory()


func seed_starter_inventory() -> void:
	inventory.clear()
	next_item_id = 1
	equipped_weapon_ids.clear()
	equipped_tech_ids.clear()
	equipped_core_filter_id = -1

	holiday_tokens = 3
	shards = 10
	essence = 6
	originite = 0

	absorbed_drone_bonus = 0.0
	active_imprints.clear()
	selected_slot_core = "loaded_dice"
	unlocked_cores = ["", "loaded_dice", "frostbite", "golden_lever", "black_note", "bloodline_seal"]
	pending_core_draft.clear()
	slot_machine_mode = "nudge"
	total_spins = 0
	sector_spins = 0
	nudges_left = 1
	blasts_left = 1
	last_slot_grid.clear()
	bloodline_seal_primed = ""
	spore_shroom_symbol = ""
	witch_torch_used_sector = false

	drone_squad.clear()
	next_drone_id = 1
	command_limit = 4
	absorb_mode = false
	fate_stones = ["origin_stone"]
	owned_relics.clear()
	roll_shop_offers()

	current_zone = 1
	current_sector = 1
	boost_tier = 1
	highest_unlocked_zone = 1
	highest_cleared_tier = 1
	boss_rush_unlocked = false
	endless_unlocked = false
	endless_wave = 0
	mode_id = "campaign"
	sandbox_mode = true
	workshop_open = false

	var crawler_id: int = add_part(Category.HULL, "sleigh_crawler", 1, true)
	add_part(Category.HULL, "blizzard_dasher", 1, false)
	add_part(Category.HULL, "icebreaker_tank", 1, false)
	add_part(Category.HULL, "reindeer_strider", 1, false)

	var turret_id: int = add_part(Category.WEAPON, "candy_turret", 1, true)
	add_part(Category.WEAPON, "snow_mortar", 1, false)
	add_part(Category.WEAPON, "starlight_siphon", 1, false)
	add_part(Category.WEAPON, "festive_node", 1, false)

	# Extra scrap parts to test Smart Multi-Merge immediately
	for i in range(6):
		add_part(Category.WEAPON, "candy_turret", 1, false)

	var hook_id: int = add_part(Category.TECH, "grapple_hook", 1, true)
	var overdrive_id: int = add_part(Category.TECH, "overdrive_cell", 1, true)
	add_part(Category.TECH, "hull_shred", 1, false)
	add_part(Category.TECH, "spike_bumper", 1, false)
	add_part(Category.TECH, "collector_drone", 1, false)

	equipped_hull_id = crawler_id
	equipped_weapon_ids = [turret_id]
	equipped_tech_ids = [hook_id, overdrive_id]
	_sync_hp_to_max(true)
	loadout_changed.emit()
	inventory_changed.emit()
	currencies_changed.emit()
	squad_changed.emit()


func add_part(category: Category, key: String, tier: int, locked: bool = false, extra: Dictionary = {}) -> int:
	var item_id: int = next_item_id
	next_item_id += 1
	var entry: Dictionary = {
		"id": item_id,
		"category": category,
		"key": key,
		"tier": clampi(tier, 1, 8),
		"locked": locked,
	}
	for k: String in extra.keys():
		entry[k] = extra[k]
	inventory.append(entry)
	inventory_changed.emit()
	return item_id


func get_item(item_id: int) -> Dictionary:
	for item in inventory:
		if int(item["id"]) == item_id:
			return item
	return {}


func is_equipped(item_id: int) -> bool:
	if item_id == equipped_hull_id or item_id == equipped_core_filter_id:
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
	_sync_hp_to_max(true)
	loadout_changed.emit()


func equip_core_filter(item_id: int) -> void:
	if item_id == -1 or item_id == equipped_core_filter_id:
		equipped_core_filter_id = -1
		loadout_changed.emit()
		return
	var item: Dictionary = get_item(item_id)
	if item.is_empty() or int(item["category"]) != Category.RELIC:
		return
	equipped_core_filter_id = item_id
	loadout_changed.emit()


func get_core_tint() -> Color:
	var item: Dictionary = get_item(equipped_core_filter_id)
	if item.is_empty():
		return CORE_FILTER_COLORS["default"]["color"] as Color
	var col_key: String = str(item.get("filter_color", "default"))
	return CORE_FILTER_COLORS.get(col_key, CORE_FILTER_COLORS["default"])["color"] as Color


func toggle_lock(item_id: int) -> void:
	var item: Dictionary = get_item(item_id)
	if item.is_empty():
		return
	item["locked"] = not bool(item.get("locked", false))
	inventory_changed.emit()


func set_slot_core(core_key: String) -> void:
	selected_slot_core = core_key
	loadout_changed.emit()


func get_part_display_name(item: Dictionary) -> String:
	var cat: int = int(item.get("category", -1))
	var key: String = str(item.get("key", ""))
	if cat == Category.HULL:
		return str(HULL_DEFS.get(key, {}).get("name", key))
	if cat == Category.WEAPON:
		return str(WEAPON_DEFS.get(key, {}).get("name", key))
	if cat == Category.TECH:
		return str(TECH_DEFS.get(key, {}).get("name", key))
	if cat == Category.RELIC:
		var c_key: String = str(item.get("filter_color", "cyan"))
		return "Core Filter (%s)" % str(CORE_FILTER_COLORS.get(c_key, {}).get("name", c_key))
	return key


func _sync_hp_to_max(reset_full: bool = false) -> void:
	var max_hp: float = float(get_effective_stats()["max_hp"])
	if reset_full:
		current_hp = max_hp
	else:
		current_hp = clampf(current_hp, 0.0, max_hp)


func heal_player(amount: float) -> void:
	if amount <= 0.0:
		return
	var max_hp: float = float(get_effective_stats()["max_hp"])
	current_hp = minf(current_hp + amount, max_hp)
	currencies_changed.emit()


func toggle_equip_weapon(item_id: int) -> void:
	if item_id in equipped_weapon_ids:
		equipped_weapon_ids.erase(item_id)
		_clamp_equipped_slots()
		loadout_changed.emit()
		return
	var item: Dictionary = get_item(item_id)
	if item.is_empty() or int(item["category"]) != Category.WEAPON:
		return
	var stats: Dictionary = get_effective_stats()
	if equipped_weapon_ids.size() < int(stats["weapon_slots"]):
		equipped_weapon_ids.append(item_id)
		loadout_changed.emit()


func toggle_equip_tech(item_id: int) -> bool:
	if item_id in equipped_tech_ids:
		equipped_tech_ids.erase(item_id)
		loadout_changed.emit()
		return true
	var item: Dictionary = get_item(item_id)
	if item.is_empty() or int(item["category"]) != Category.TECH:
		return false
	var key: String = str(item.get("key", ""))
	var t_def: Dictionary = TECH_DEFS.get(key, {})
	var max_per_hull: int = int(t_def.get("max_per_hull", 99))
	if max_per_hull < 99:
		var count_same: int = 0
		for tid in equipped_tech_ids:
			var eq_item: Dictionary = get_item(tid)
			if str(eq_item.get("key", "")) == key:
				count_same += 1
		if count_same >= max_per_hull:
			return false

	var stats: Dictionary = get_effective_stats()
	if equipped_tech_ids.size() < int(stats["tech_slots"]):
		equipped_tech_ids.append(item_id)
		_sync_hp_to_max(false)
		loadout_changed.emit()
		return true
	return false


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


func get_faction_counts() -> Dictionary:
	var seen_subclasses: Dictionary = {}
	var counts: Dictionary = {}
	for d: Dictionary in drone_squad:
		if int(d.get("stars", 1)) < 2:
			continue
		var fac: String = str(d.get("faction", ""))
		if fac == "":
			continue
		var sub: String = str(d.get("subclass", d.get("class_key", "")))
		if seen_subclasses.has(sub):
			continue
		seen_subclasses[sub] = true
		counts[fac] = int(counts.get(fac, 0)) + 1
	return counts


func get_effective_stats() -> Dictionary:
	var hull_item: Dictionary = get_item(equipped_hull_id)
	var hull_tier: int = int(hull_item.get("tier", 1)) if not hull_item.is_empty() else 1
	var hull_def: Dictionary = get_equipped_hull_def()

	var tech_by_tier: Array = hull_def.get("tech_slots_by_tier", [])
	var base_tech_slots: int = int(hull_def["tech_slots"])
	if tech_by_tier.size() > hull_tier:
		base_tech_slots = int(tech_by_tier[hull_tier])

	var max_hp: float = float(hull_def["base_hp"]) * tier_multiplier(hull_tier)
	var speed: float = float(hull_def["speed"])
	var speed_mult: float = 1.0
	var jump_velocity: float = float(hull_def["jump_velocity"])
	var jump_mult: float = 1.0
	var weapon_slots: int = int(hull_def["weapon_slots"])
	var tech_slots: int = base_tech_slots
	var extra_jumps: int = 0
	var fire_rate_mult: float = 1.0 + absorbed_drone_bonus
	var contact_damage: float = 0.0
	var knockback_mult: float = 1.0
	var has_collector_drone: bool = false
	var drone_dps: float = 0.0
	var leech_heal: float = 0.0
	var loot_bonus_pct: float = 0.0
	var shield_max: float = 0.0
	var shield_cd: float = 14.0
	var has_propeller: bool = false
	var has_detacher: bool = false
	var range_bonus: float = 0.0
	var surge_radius: float = 0.0
	var surge_mult: float = 0.0
	var siphon_count: int = 0

	# Essence shop relics
	var frost_armor_lv: int = int(owned_relics.get("frost_armor", 0))
	max_hp += float(frost_armor_lv) * 35.0
	var rapid_manual_lv: int = int(owned_relics.get("rapid_manual", 0))
	fire_rate_mult += float(rapid_manual_lv) * 0.14

	# Faction synergies
	var factions: Dictionary = get_faction_counts()
	var dmg_mult: float = 1.0
	if int(factions.get("Engineer", 0)) >= 2:
		fire_rate_mult += 0.15
	if int(factions.get("Arcane", 0)) >= 2:
		dmg_mult += 0.18
	if int(factions.get("Outlaw", 0)) >= 2:
		dmg_mult += 0.14
	if int(factions.get("Undead", 0)) >= 2:
		dmg_mult += 0.12

	var unity_lv: int = int(owned_relics.get("necklace_unity", 0))
	if unity_lv > 0:
		var classes_seen: Dictionary = {}
		for d: Dictionary in drone_squad:
			classes_seen[str(d.get("class_key", ""))] = true
		dmg_mult += float(classes_seen.size()) * 0.12 * float(unity_lv)

	for wid in equipped_weapon_ids:
		var w_item: Dictionary = get_item(wid)
		if w_item.is_empty():
			continue
		var w_tier: int = int(w_item["tier"])
		var w_def: Dictionary = WEAPON_DEFS.get(str(w_item["key"]), {})
		if bool(w_def.get("is_node", false)):
			var bonus_t: int = int(w_def.get("tech_bonus", 2))
			if w_tier >= 5:
				bonus_t += 1
			tech_slots += bonus_t
			max_hp += float(w_def.get("hp_bonus", 0.0)) * tier_multiplier(w_tier)
		elif bool(w_def.get("is_surge", false)):
			surge_radius = maxf(surge_radius, float(w_def.get("aoe_radius", 104.0)) + float(w_tier - 1) * 10.0)
			surge_mult = maxf(surge_mult, float(w_def.get("spike_mult", 0.65)) + float(w_tier - 1) * 0.08)
			max_hp += float(w_def.get("hp_bonus", 24.0)) * tier_multiplier(w_tier)
		elif bool(w_def.get("is_siphon", false)):
			siphon_count += 1

	for tid in equipped_tech_ids:
		var t_item: Dictionary = get_item(tid)
		if t_item.is_empty():
			continue
		var t_tier: int = int(t_item["tier"])
		var t_def: Dictionary = TECH_DEFS.get(str(t_item["key"]), {})
		var mult: float = tier_multiplier(t_tier)
		if t_def.has("extra_jumps"):
			extra_jumps += int(t_def.get("extra_jumps", 0)) + (1 if t_tier >= 7 else 0)
		fire_rate_mult += float(t_def.get("fire_rate_bonus", 0.0)) * mult
		max_hp += float(t_def.get("hp_bonus", 0.0)) * mult
		speed_mult += float(t_def.get("speed_bonus", 0.0)) * (1.0 + float(t_tier - 1) * 0.25)
		jump_mult += float(t_def.get("jump_bonus", 0.0)) * (1.0 + float(t_tier - 1) * 0.2)
		leech_heal += float(t_def.get("heal_on_kill", 0.0)) * mult
		loot_bonus_pct += float(t_def.get("loot_bonus", 0.0)) * (1.0 + float(t_tier - 1) * 0.2)
		if t_def.has("contact_damage"):
			contact_damage += float(t_def.get("contact_damage", 0.0)) * mult
			knockback_mult = minf(knockback_mult, maxf(0.33, float(t_def.get("knockback_mult", 0.72)) - float(t_tier - 1) * 0.05))
		if bool(t_def.get("auto_loot", false)):
			has_collector_drone = true
			drone_dps += float(t_def.get("drone_dps", 0.0)) * mult
		if t_def.has("shield_hp"):
			var totem_lv: int = int(owned_relics.get("guardian_totem", 0))
			shield_max = float(t_def.get("shield_hp", 70.0)) * mult + float(totem_lv) * 35.0
			shield_cd = maxf(6.0, float(t_def.get("shield_cd", 14.0)) - float(t_tier - 1) * 0.9) * pow(0.85, float(totem_lv))
		if t_def.has("propeller_glide"):
			has_propeller = true
			speed_mult += 0.08
		if bool(t_def.get("auto_aim_mortar", false)):
			has_detacher = true
			range_bonus += float(t_def.get("range_bonus", 120.0))

	# Squad drones active combat DPS contribution
	for d: Dictionary in drone_squad:
		var d_stars: int = int(d.get("stars", 1))
		var d_lv: int = int(d.get("absorb_lv", 1))
		drone_dps += (7.0 + float(d_lv) * 2.5) * float(d_stars) * fire_rate_mult

	var total_dps: float = drone_dps
	for wid in equipped_weapon_ids:
		var w_item: Dictionary = get_item(wid)
		if w_item.is_empty():
			continue
		var w_def: Dictionary = WEAPON_DEFS.get(str(w_item["key"]), {})
		if bool(w_def.get("is_node", false)) or bool(w_def.get("is_surge", false)):
			continue
		var dmg: float = float(w_def.get("damage", 0.0)) * tier_multiplier(int(w_item["tier"])) * dmg_mult
		var base_iv: float = float(w_def.get("fire_interval", 0.5))
		if bool(w_def.get("is_siphon", false)) and siphon_count >= 2:
			base_iv = maxf(0.45, base_iv - 0.25 * float(siphon_count - 1))
		var interval: float = maxf(base_iv / fire_rate_mult, 0.06)
		total_dps += dmg / interval

	return {
		"hull_name": str(hull_def["name"]),
		"hull_key": str(hull_item.get("key", "sleigh_crawler")),
		"hull_sprite": str(hull_def.get("sprite", "res://assets/sprites/hull_crawler.png")),
		"accel": float(hull_def.get("accel", 2200.0)),
		"friction": float(hull_def.get("friction", 2200.0)),
		"max_hp": max_hp,
		"speed": speed * speed_mult,
		"jump_velocity": jump_velocity * jump_mult,
		"weapon_slots": weapon_slots,
		"tech_slots": tech_slots,
		"extra_jumps": extra_jumps,
		"fire_rate_mult": fire_rate_mult,
		"dmg_mult": dmg_mult,
		"contact_damage": contact_damage,
		"knockback_mult": knockback_mult,
		"surge_radius": surge_radius,
		"surge_mult": surge_mult,
		"siphon_count": siphon_count,
		"leech_heal": leech_heal,
		"loot_bonus_pct": loot_bonus_pct,
		"shield_max": shield_max,
		"shield_cd": shield_cd,
		"has_propeller": has_propeller,
		"has_detacher": has_detacher,
		"range_bonus": range_bonus,
		"can_dash": bool(hull_def.get("can_dash", false)),
		"dash_mortar_bonus": bool(hull_def.get("dash_mortar_bonus", false)),
		"has_collector_drone": has_collector_drone,
		"faction_bonuses": factions,
		"effective_dps": total_dps,
	}


func add_tokens(amount: int) -> void:
	holiday_tokens = maxi(holiday_tokens + amount, 0)
	tokens_changed.emit(holiday_tokens)
	currencies_changed.emit()


func add_shards(amount: int) -> void:
	shards = maxi(shards + amount, 0)
	currencies_changed.emit()


func add_essence(amount: int) -> void:
	essence = maxi(essence + amount, 0)
	currencies_changed.emit()


func add_originite(amount: int) -> void:
	originite = maxi(originite + amount, 0)
	currencies_changed.emit()


func roll_shop_offers(rng: RandomNumberGenerator = null) -> void:
	var gen: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()
	var keys: Array[String] = []
	for k: String in SHOP_ITEM_DEFS.keys():
		keys.append(k)
	shop_offers.clear()
	for i in range(3):
		var pick: String = keys[gen.randi_range(0, keys.size() - 1)]
		var def: Dictionary = SHOP_ITEM_DEFS[pick]
		shop_offers.append({
			"key": pick,
			"name": str(def["name"]),
			"cost": int(def["cost"]),
			"desc": str(def["desc"]),
			"bought": false,
		})


func buy_shop_offer(index: int) -> Dictionary:
	if index < 0 or index >= shop_offers.size():
		return {"ok": false, "reason": "Invalid shop slot"}
	var offer: Dictionary = shop_offers[index]
	if bool(offer.get("bought", false)):
		return {"ok": false, "reason": "Already bought"}
	var key: String = str(offer["key"])
	var def: Dictionary = SHOP_ITEM_DEFS[key]
	var cur_lv: int = int(owned_relics.get(key, 0))
	if cur_lv >= int(def["max_lv"]):
		return {"ok": false, "reason": "Max level reached"}
	var cost: int = int(offer["cost"])
	if essence < cost:
		return {"ok": false, "reason": "Need %d Essence" % cost}
	essence -= cost
	owned_relics[key] = cur_lv + 1
	offer["bought"] = true
	_sync_hp_to_max(false)
	currencies_changed.emit()
	loadout_changed.emit()
	return {"ok": true, "name": str(offer["name"]), "level": cur_lv + 1}


func reroll_shop() -> bool:
	if essence < 1:
		return false
	essence -= 1
	roll_shop_offers()
	currencies_changed.emit()
	return true


func advance_sector_reset() -> void:
	sector_spins = 0
	nudges_left = 2 if selected_slot_core == "rebound_axis" else 1
	blasts_left = 1
	witch_torch_used_sector = false
	# Tactical Interest: +1 passive token if holding >= 5 tokens
	if holiday_tokens >= 5:
		add_tokens(1)
	sector_changed.emit()


func set_zone_boost(zone_id: int, new_boost: int, new_mode: String = "campaign") -> void:
	current_zone = clampi(zone_id, 1, 4)
	current_sector = 1
	boost_tier = clampi(new_boost, 1, 7)
	mode_id = new_mode
	sandbox_mode = (current_zone == 1 and current_sector == 1 and mode_id == "campaign")
	_sync_hp_to_max(true)
	advance_sector_reset()


func unlock_zone(zone_id: int, cleared_tier: int) -> void:
	highest_unlocked_zone = maxi(highest_unlocked_zone, clampi(zone_id, 1, 4))
	highest_cleared_tier = maxi(highest_cleared_tier, clampi(cleared_tier, 1, 7))
	sector_changed.emit()


func export_backup_code() -> String:
	var payload: Dictionary = {
		"v": 2,
		"tokens": holiday_tokens,
		"shards": shards,
		"essence": essence,
		"originite": originite,
		"zone": current_zone,
		"sector": current_sector,
		"boost": boost_tier,
		"max_zone": highest_unlocked_zone,
		"max_tier": highest_cleared_tier,
		"boss_rush": boss_rush_unlocked,
		"endless": endless_unlocked,
		"selected_core": selected_slot_core,
		"unlocked_cores": unlocked_cores,
		"inventory": inventory,
		"eq_hull": equipped_hull_id,
		"eq_weapons": equipped_weapon_ids,
		"eq_techs": equipped_tech_ids,
		"eq_filter": equipped_core_filter_id,
		"squad": drone_squad,
		"owned_relics": owned_relics,
		"fate_stones": fate_stones,
	}
	return Marshalls.utf8_to_base64(JSON.stringify(payload))


func import_backup_code(code: String) -> bool:
	var trimmed: String = code.strip_edges()
	if trimmed == "":
		return false
	var json_str: String = Marshalls.base64_to_utf8(trimmed)
	var parsed: Variant = JSON.parse_string(json_str)
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed as Dictionary
	if not d.has("inventory"):
		return false

	holiday_tokens = int(d.get("tokens", 3))
	shards = int(d.get("shards", 10))
	essence = int(d.get("essence", 6))
	originite = int(d.get("originite", 0))
	current_zone = clampi(int(d.get("zone", 1)), 1, 4)
	current_sector = clampi(int(d.get("sector", 1)), 1, 4)
	boost_tier = clampi(int(d.get("boost", 1)), 1, 7)
	highest_unlocked_zone = clampi(int(d.get("max_zone", 1)), 1, 4)
	highest_cleared_tier = clampi(int(d.get("max_tier", 1)), 1, 7)
	boss_rush_unlocked = bool(d.get("boss_rush", false))
	endless_unlocked = bool(d.get("endless", false))
	selected_slot_core = str(d.get("selected_core", "loaded_dice"))

	inventory.clear()
	var max_id: int = 0
	for raw_item: Variant in (d.get("inventory", []) as Array):
		if raw_item is Dictionary:
			var item_d: Dictionary = (raw_item as Dictionary).duplicate(true)
			inventory.append(item_d)
			max_id = maxi(max_id, int(item_d.get("id", 0)))
	next_item_id = max_id + 1

	equipped_hull_id = int(d.get("eq_hull", -1))
	equipped_weapon_ids.clear()
	for wid: Variant in (d.get("eq_weapons", []) as Array):
		equipped_weapon_ids.append(int(wid))
	equipped_tech_ids.clear()
	for tid: Variant in (d.get("eq_techs", []) as Array):
		equipped_tech_ids.append(int(tid))
	equipped_core_filter_id = int(d.get("eq_filter", -1))

	drone_squad.clear()
	for raw_d: Variant in (d.get("squad", []) as Array):
		if raw_d is Dictionary:
			drone_squad.append((raw_d as Dictionary).duplicate(true))
	owned_relics = (d.get("owned_relics", {}) as Dictionary).duplicate(true)

	fate_stones.clear()
	for s: Variant in (d.get("fate_stones", []) as Array):
		fate_stones.append(str(s))

	_sync_hp_to_max(true)
	loadout_changed.emit()
	inventory_changed.emit()
	currencies_changed.emit()
	squad_changed.emit()
	sector_changed.emit()
	return true


func save_to_disk() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(export_backup_code())
	f.close()
	return true


func load_from_disk() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt: String = f.get_as_text()
	f.close()
	return import_backup_code(txt)
