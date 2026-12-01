extends CanvasLayer

@onready var hud_stats: Label = %HudStats
@onready var workshop_panel: PanelContainer = %WorkshopPanel
@onready var loadout_summary: Label = %LoadoutSummary
@onready var slot_result_label: Label = %SlotResultLabel
@onready var merge_status_label: Label = %MergeStatusLabel


func _ready() -> void:
	GameState.loadout_changed.connect(_refresh_ui)
	GameState.tokens_changed.connect(_on_tokens_changed)
	if workshop_panel:
		workshop_panel.visible = false
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_workshop"):
		_toggle_workshop()


func _toggle_workshop() -> void:
	if workshop_panel:
		workshop_panel.visible = not workshop_panel.visible


func _on_tokens_changed(_amount: int) -> void:
	_refresh_ui()


func _refresh_ui() -> void:
	var stats: Dictionary = GameState.get_effective_stats()
	var summary: String = "Hull: %s | HP: %.0f | Est DPS: %.1f | Slots W:%d/%d T:%d/%d | Tokens: %d | Absorbed Drone +%.0f%%" % [
		str(stats["hull_name"]),
		float(stats["max_hp"]),
		float(stats["effective_dps"]),
		GameState.equipped_weapon_ids.size(),
		int(stats["weapon_slots"]),
		GameState.equipped_tech_ids.size(),
		int(stats["tech_slots"]),
		GameState.holiday_tokens,
		GameState.absorbed_drone_bonus * 100.0,
	]
	if hud_stats:
		hud_stats.text = summary + "\n[A/D] Move  [W/Space] Jump  [Shift/K] Dash  [Click/J] Shoot  [E/Tab] Workshop"
	if loadout_summary:
		loadout_summary.text = summary


func _on_hull_button_pressed(hull_key: String) -> void:
	for item in GameState.inventory:
		if int(item["category"]) == GameState.Category.HULL and str(item["key"]) == hull_key:
			GameState.equip_hull(int(item["id"]))
			return


func _on_toggle_weapon_pressed(weapon_key: String) -> void:
	for item in GameState.inventory:
		if int(item["category"]) == GameState.Category.WEAPON and str(item["key"]) == weapon_key:
			GameState.toggle_equip_weapon(int(item["id"]))
			return


func _on_smart_merge_pressed() -> void:
	var target_id: int = -1
	for wid in GameState.equipped_weapon_ids:
		var item: Dictionary = GameState.get_item(wid)
		if not item.is_empty() and str(item["key"]) == "candy_turret":
			target_id = wid
			break
	if target_id == -1:
		if merge_status_label:
			merge_status_label.text = "Equip Candy Turret first to test Smart Multi-Merge."
		return
	var cur_tier: int = int(GameState.get_item(target_id)["tier"])
	var res: Dictionary = FuseSystem.smart_multi_merge(target_id, cur_tier + 1, GameState)
	if merge_status_label:
		if bool(res["ok"]):
			merge_status_label.text = "Merged! Consumed %d spares -> Tier *%d" % [int(res["consumed"]), int(res["new_tier"])]
		else:
			merge_status_label.text = str(res["reason"])


func _on_spin_slot_pressed() -> void:
	var res: Dictionary = SlotMachineSystem.spin(GameState, "loaded_dice")
	if not bool(res["ok"]):
		if slot_result_label:
			slot_result_label.text = str(res["reason"])
		return
	var g: Array[String] = res["grid"]
	var text: String = "[%s | %s | %s]\n[%s | %s | %s]\n[%s | %s | %s]\nMatches: %d | Drones: +%d" % [
		g[0], g[1], g[2],
		g[3], g[4], g[5],
		g[6], g[7], g[8],
		(res["matched_lines"] as Array).size(),
		int(res["drones_gained"]),
	]
	if slot_result_label:
		slot_result_label.text = text
