extends CanvasLayer

const MODALS_SCRIPT := preload("res://scripts/ui/modals_panel.gd")

const CORE_OPTIONS: Array[Dictionary] = [
	{"key": "", "label": "No Core", "hint": "Standard odds across all 6 symbols."},
	{"key": "loaded_dice", "label": "Loaded Dice", "hint": "Middle column has 65% chance to roll DRONE."},
	{"key": "frostbite", "label": "Frostbite", "hint": "Center cell has 80% chance to roll IMPRINT."},
	{"key": "golden_lever", "label": "Golden Lever", "hint": "Every 5th spin upgrades matched center-line rewards."},
	{"key": "black_note", "label": "Black Note", "hint": "Guarantees 1 JOKER wildcard on 1st spin of sector."},
	{"key": "bloodline_seal", "label": "Bloodline", "hint": "Absorbing a Drone primes 3 DRONEs next spin."},
]

# Top Combat HUD nodes
var top_margin: MarginContainer
var hp_bar: ProgressBar
var hp_label: Label
var hud_hull_label: Label
var hud_stats_label: Label
var dummy_dps_label: Label
var sector_status_label: Label
var tokens_label: Label
var workshop_toggle_btn: Button
var zone_map_btn: Button
var menu_btn: Button

# Workshop Overlay nodes
var workshop_backdrop: ColorRect
var workshop_panel: PanelContainer
var hull_list_box: VBoxContainer
var filter_relic_box: HBoxContainer
var stats_list_box: VBoxContainer
var inventory_list_box: VBoxContainer
var slot_count_label: Label
var filter_buttons: Dictionary = {}

# Smart Multi-Merge controls
var merge_target_label: Label
var merge_tier_label: Label
var merge_preview_label: Label
var merge_shard_chk: CheckBox
var merge_exec_btn: Button
var merge_status_label: Label

# Right Column Tabs: 3x3 Slot | Drone Squad | Essence Shop
var right_tab_buttons: Dictionary = {}
var slot_tab_box: VBoxContainer
var squad_tab_box: VBoxContainer
var shop_tab_box: VBoxContainer
var right_tab: String = "slot" # "slot" | "squad" | "shop"

# 3x3 Gift-Slot controls
var mode_nudge_btn: Button
var mode_blast_btn: Button
var core_buttons: Dictionary = {}
var core_hint_label: Label
var core_draft_row: HBoxContainer
var slot_cells: Array[Dictionary] = []
var nudge_row: HBoxContainer
var spin_btn: Button
var fate_btn: Button
var slot_result_label: Label

# Drone Squad & Essence Shop containers
var squad_list_box: VBoxContainer
var squad_header_label: Label
var absorb_mode_btn: Button
var shop_list_box: VBoxContainer
var shop_reroll_btn: Button

# Modals controller
var modals: HarvesterModals = HarvesterModals.new()

# UI state
var inventory_filter: String = "all" # "all" | "weapon" | "tech" | "relic"
var selected_merge_id: int = -1
var merge_goal_tier: int = 2
var allow_shard_topup: bool = false
var selected_absorb_recipient: int = -1
var last_dummy_hit: float = 0.0
var last_dummy_dps: float = 0.0
var latest_sector_info: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	modals.setup(self, _sync_focus_traps)
	GameState.loadout_changed.connect(_refresh_all)
	GameState.inventory_changed.connect(_refresh_all)
	GameState.tokens_changed.connect(_on_tokens_changed)
	GameState.currencies_changed.connect(_refresh_all)
	GameState.squad_changed.connect(_refresh_all)
	_connect_scene_hooks()
	_set_workshop_open(false)
	_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_workshop"):
		modals.close_all()
		_set_workshop_open(not GameState.workshop_open)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("zone_map"):
		_set_workshop_open(false)
		modals.set_zone_open(not (modals.zone_panel != null and modals.zone_panel.visible))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if modals.is_any_open():
			modals.close_all()
		elif GameState.workshop_open:
			_set_workshop_open(false)
		else:
			modals.set_menu_open(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("fate_stone"):
		_on_use_fate_stone_pressed()
		get_viewport().set_input_as_handled()
	elif GameState.workshop_open and right_tab == "slot":
		if event.is_action_pressed("nudge_1"):
			_on_nudge_col(0)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("nudge_2"):
			_on_nudge_col(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("nudge_3"):
			_on_nudge_col(2)
			get_viewport().set_input_as_handled()
	elif GameState.workshop_open and event.is_action_pressed("absorb_mode"):
		_on_toggle_absorb_mode()
		get_viewport().set_input_as_handled()
	elif GameState.workshop_open and right_tab == "shop" and event.is_action_pressed("reroll_shop"):
		_on_reroll_shop_pressed()
		get_viewport().set_input_as_handled()


func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cur_mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or cur_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _set_workshop_open(open: bool) -> void:
	GameState.workshop_open = open
	if workshop_backdrop:
		workshop_backdrop.visible = open
	if workshop_panel:
		workshop_panel.visible = open
	if workshop_toggle_btn:
		workshop_toggle_btn.text = "Close [E]" if open else "Workshop [E]"
	if open:
		_refresh_all()
		if spin_btn and not spin_btn.disabled:
			spin_btn.call_deferred("grab_focus")
		elif workshop_toggle_btn:
			workshop_toggle_btn.call_deferred("grab_focus")
	_sync_focus_traps()


func _sync_focus_traps() -> void:
	var modal_up: bool = modals.is_any_open()
	var ws_up: bool = GameState.workshop_open
	if top_margin:
		top_margin.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if (modal_up or ws_up) else Control.FOCUS_BEHAVIOR_INHERITED
	if workshop_panel:
		workshop_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if modal_up else Control.FOCUS_BEHAVIOR_INHERITED


func _on_tokens_changed(_amount: int) -> void:
	_refresh_all()


func _connect_scene_hooks() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var dummy: Node = parent_node.get_node_or_null("SandboxDummy")
	if dummy and dummy.has_signal("dps_updated"):
		dummy.dps_updated.connect(_on_dummy_dps_updated)
	var sm: Node = parent_node.get_node_or_null("SectorManager")
	if sm and sm.has_signal("sector_state_changed"):
		sm.sector_state_changed.connect(_on_sector_state_changed)


func _on_dummy_dps_updated(last_hit: float, measured_dps: float) -> void:
	last_dummy_hit = last_hit
	last_dummy_dps = measured_dps
	if dummy_dps_label and (latest_sector_info.is_empty() or GameState.sandbox_mode):
		dummy_dps_label.text = "DUMMY 3s DPS: %.1f  |  Last Hit: %.0f" % [measured_dps, last_hit]


func _on_sector_state_changed(info: Dictionary) -> void:
	latest_sector_info = info
	if sector_status_label:
		var z_name: String = str(info.get("zone_name", "Frozen Scrapyard"))
		var sec: int = int(info.get("sector", 1))
		var boost: int = int(info.get("boost", 1))
		var rem: int = int(info.get("remaining", 0))
		var gate_txt: String = "GATE OPEN ->" if bool(info.get("gate_open", false)) else "Hostiles: %d" % rem
		var j_txt: String = " | JUDGMENT %.0fs" % float(info.get("judgment_time", 0.0)) if bool(info.get("judgment", false)) else ""
		sector_status_label.text = "Z%d %s (*%d) S%d/4  |  %s%s" % [int(info.get("zone", 1)), z_name, boost, sec, gate_txt, j_txt]
	if dummy_dps_label and float(info.get("boss_max_hp", 0.0)) > 0.0:
		dummy_dps_label.text = "%s  (%.0f / %.0f HP)" % [str(info.get("boss_title", "BOSS")), float(info.get("boss_hp", 0.0)), float(info.get("boss_max_hp", 1.0))]
	elif dummy_dps_label and not GameState.sandbox_mode:
		dummy_dps_label.text = "Squad: %d/%d  |  Absorb +%.0f%%  |  Fate Stones: %d" % [
			GameState.drone_squad.size(), GameState.command_limit, GameState.absorbed_drone_bonus * 100.0, GameState.fate_stones.size()
		]


# --- UI Construction ---

func _build_ui() -> void:
	_build_top_hud()
	_build_controls_hint()
	_build_workshop_overlay()


func _build_top_hud() -> void:
	top_margin = MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.offset_bottom = 86.0
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 10)
	add_child(top_margin)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 10)
	top_margin.add_child(top_row)

	# Left card: Hull + HP + Core stats
	var status_card := PanelContainer.new()
	status_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_card.size_flags_stretch_ratio = 1.05
	status_card.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_PANEL, WinterUITheme.BORDER_STEEL, 1, 6, 10, 7))
	top_row.add_child(status_card)

	var status_vbox := VBoxContainer.new()
	status_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_vbox.add_theme_constant_override("separation", 4)
	status_card.add_child(status_vbox)

	var hp_row := HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 8)
	status_vbox.add_child(hp_row)

	hud_hull_label = Label.new()
	hud_hull_label.add_theme_color_override("font_color", WinterUITheme.ACCENT_CYAN)
	hp_row.add_child(hud_hull_label)

	hp_bar = ProgressBar.new()
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.custom_minimum_size = Vector2(120, 16)
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("background", WinterUITheme.make_box(Color(0.05, 0.08, 0.12, 1.0), WinterUITheme.BORDER_STEEL, 1, 3, 0, 0))
	hp_bar.add_theme_stylebox_override("fill", WinterUITheme.make_box(WinterUITheme.ACCENT_GREEN, WinterUITheme.ACCENT_GREEN, 0, 3, 0, 0))
	hp_row.add_child(hp_bar)

	hp_label = Label.new()
	hp_label.add_theme_color_override("font_color", WinterUITheme.TEXT_PRIMARY)
	hp_row.add_child(hp_label)

	hud_stats_label = Label.new()
	hud_stats_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	hud_stats_label.add_theme_font_size_override("font_size", 12)
	status_vbox.add_child(hud_stats_label)

	# Center card: Sector/Boss & Live DPS
	var center_card := PanelContainer.new()
	center_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_card.size_flags_stretch_ratio = 1.15
	center_card.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_PANEL, WinterUITheme.BORDER_STEEL, 1, 6, 10, 7))
	top_row.add_child(center_card)

	var center_vbox := VBoxContainer.new()
	center_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vbox.add_theme_constant_override("separation", 4)
	center_card.add_child(center_vbox)

	dummy_dps_label = Label.new()
	dummy_dps_label.text = "DUMMY 3s DPS: 0.0  |  Last Hit: 0"
	dummy_dps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dummy_dps_label.add_theme_color_override("font_color", WinterUITheme.ACCENT_AMBER)
	center_vbox.add_child(dummy_dps_label)

	sector_status_label = Label.new()
	sector_status_label.text = "Z1 Frozen Scrapyard (*1) S1/4"
	sector_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sector_status_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	sector_status_label.add_theme_font_size_override("font_size", 12)
	center_vbox.add_child(sector_status_label)

	# Right card: Currencies + Quick Nav
	var action_card := PanelContainer.new()
	action_card.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_PANEL, WinterUITheme.BORDER_STEEL, 1, 6, 10, 7))
	top_row.add_child(action_card)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	action_card.add_child(action_row)

	tokens_label = Label.new()
	tokens_label.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
	tokens_label.add_theme_font_size_override("font_size", 13)
	action_row.add_child(tokens_label)

	workshop_toggle_btn = Button.new()
	workshop_toggle_btn.text = "Workshop [E]"
	WinterUITheme.style_button(workshop_toggle_btn, Color(0.14, 0.27, 0.42, 1.0), WinterUITheme.BORDER_ICE)
	workshop_toggle_btn.pressed.connect(func() -> void: _set_workshop_open(not GameState.workshop_open))
	action_row.add_child(workshop_toggle_btn)

	zone_map_btn = Button.new()
	zone_map_btn.text = "Zones [M]"
	WinterUITheme.style_button(zone_map_btn)
	zone_map_btn.pressed.connect(func() -> void:
		_set_workshop_open(false)
		modals.set_zone_open(true)
	)
	action_row.add_child(zone_map_btn)

	menu_btn = Button.new()
	menu_btn.text = "Menu [Esc]"
	WinterUITheme.style_button(menu_btn)
	menu_btn.pressed.connect(func() -> void:
		_set_workshop_open(false)
		modals.set_menu_open(true)
	)
	action_row.add_child(menu_btn)


func _build_controls_hint() -> void:
	var hint_panel := PanelContainer.new()
	hint_panel.anchor_left = 0.0
	hint_panel.anchor_top = 1.0
	hint_panel.anchor_right = 0.0
	hint_panel.anchor_bottom = 1.0
	hint_panel.offset_left = 14.0
	hint_panel.offset_bottom = -12.0
	hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(Color(0.05, 0.08, 0.13, 0.78), WinterUITheme.BORDER_STEEL, 1, 4, 10, 4))
	add_child(hint_panel)

	var hint_lbl := Label.new()
	hint_lbl.text = "[A/D] Move  [W/Space] Jump  [S] Drop  [Shift/K] Dash  [Mouse/J] Aim & Shoot  [E] Workshop  [Q] Fate  [M] Zones"
	hint_lbl.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_panel.add_child(hint_lbl)


func _build_workshop_overlay() -> void:
	workshop_backdrop = ColorRect.new()
	workshop_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	workshop_backdrop.color = Color(0.03, 0.05, 0.09, 0.68)
	workshop_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(workshop_backdrop)

	workshop_panel = PanelContainer.new()
	workshop_panel.anchor_left = 0.025
	workshop_panel.anchor_top = 0.125
	workshop_panel.anchor_right = 0.975
	workshop_panel.anchor_bottom = 0.94
	workshop_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_PANEL, WinterUITheme.BORDER_ICE, 2, 8, 14, 12))
	add_child(workshop_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	workshop_panel.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "WINTER WORKSHOP  //  COREBOUND LOADOUT + SLOTBOUND 3x3 MACHINE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", WinterUITheme.TEXT_PRIMARY)
	header.add_child(title)

	var dummy_toggle := Button.new()
	dummy_toggle.text = "Toggle Dummy"
	WinterUITheme.style_button(dummy_toggle)
	dummy_toggle.pressed.connect(func() -> void:
		GameState.sandbox_mode = not GameState.sandbox_mode
		GameState.sector_changed.emit()
	)
	header.add_child(dummy_toggle)

	var test_tokens_btn := Button.new()
	test_tokens_btn.text = "+3 Tokens"
	WinterUITheme.style_button(test_tokens_btn, Color(0.24, 0.20, 0.10, 1.0), WinterUITheme.BORDER_GOLD, WinterUITheme.BORDER_GOLD)
	test_tokens_btn.pressed.connect(func() -> void: GameState.add_tokens(3))
	header.add_child(test_tokens_btn)

	var close_btn := Button.new()
	close_btn.text = "Close [E]"
	WinterUITheme.style_button(close_btn, Color(0.26, 0.12, 0.14, 1.0), WinterUITheme.ACCENT_RED)
	close_btn.pressed.connect(func() -> void: _set_workshop_open(false))
	header.add_child(close_btn)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 10)
	root_vbox.add_child(columns)

	_build_hull_and_stats_column(columns)
	_build_inventory_and_merge_column(columns)
	_build_right_slotbound_column(columns)


func _build_hull_and_stats_column(parent: HBoxContainer) -> void:
	var col_panel := PanelContainer.new()
	col_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_panel.size_flags_stretch_ratio = 0.85
	col_panel.custom_minimum_size = Vector2(250, 0)
	col_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_CARD, WinterUITheme.BORDER_STEEL, 1, 6, 10, 8))
	parent.add_child(col_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	col_panel.add_child(vbox)

	var hull_hdr := Label.new()
	hull_hdr.text = "CHASSIS HULL"
	hull_hdr.add_theme_color_override("font_color", WinterUITheme.ACCENT_CYAN)
	vbox.add_child(hull_hdr)

	hull_list_box = VBoxContainer.new()
	hull_list_box.add_theme_constant_override("separation", 4)
	vbox.add_child(hull_list_box)

	var filter_hdr := Label.new()
	filter_hdr.text = "AUX RELIC: CORE FILTER"
	filter_hdr.add_theme_color_override("font_color", WinterUITheme.ACCENT_RELIC)
	filter_hdr.add_theme_font_size_override("font_size", 12)
	vbox.add_child(filter_hdr)

	filter_relic_box = HBoxContainer.new()
	filter_relic_box.add_theme_constant_override("separation", 4)
	vbox.add_child(filter_relic_box)

	var stats_hdr := Label.new()
	stats_hdr.text = "EFFECTIVE STATS"
	stats_hdr.add_theme_color_override("font_color", WinterUITheme.ACCENT_CYAN)
	vbox.add_child(stats_hdr)

	var stats_scroll := ScrollContainer.new()
	stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(stats_scroll)

	stats_list_box = VBoxContainer.new()
	stats_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_list_box.add_theme_constant_override("separation", 3)
	stats_scroll.add_child(stats_list_box)


func _build_inventory_and_merge_column(parent: HBoxContainer) -> void:
	var col_panel := PanelContainer.new()
	col_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_panel.size_flags_stretch_ratio = 1.4
	col_panel.custom_minimum_size = Vector2(360, 0)
	col_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_CARD, WinterUITheme.BORDER_STEEL, 1, 6, 10, 8))
	parent.add_child(col_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	col_panel.add_child(vbox)

	var top_bar := HBoxContainer.new()
	vbox.add_child(top_bar)

	var inv_hdr := Label.new()
	inv_hdr.text = "LOADOUT & PARTS"
	inv_hdr.add_theme_color_override("font_color", WinterUITheme.ACCENT_CYAN)
	top_bar.add_child(inv_hdr)

	slot_count_label = Label.new()
	slot_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slot_count_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	top_bar.add_child(slot_count_label)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 5)
	vbox.add_child(filter_row)

	for f_spec in [
		{"key": "all", "label": "All"},
		{"key": "weapon", "label": "Weapons"},
		{"key": "tech", "label": "Tech"},
		{"key": "relic", "label": "Relics"},
	]:
		var f_key: String = str(f_spec["key"])
		var btn := Button.new()
		btn.text = str(f_spec["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			inventory_filter = f_key
			_refresh_inventory()
			_refresh_filter_buttons()
		)
		filter_buttons[f_key] = btn
		filter_row.add_child(btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	inventory_list_box = VBoxContainer.new()
	inventory_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(inventory_list_box)

	# Smart Multi-Merge Panel (*1 -> *8 Gilded + Shard Top-Up)
	var merge_box := PanelContainer.new()
	merge_box.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_CARD_ALT, WinterUITheme.ACCENT_AMBER, 1, 5, 10, 7))
	vbox.add_child(merge_box)

	var merge_vbox := VBoxContainer.new()
	merge_vbox.add_theme_constant_override("separation", 5)
	merge_box.add_child(merge_vbox)

	var merge_top := HBoxContainer.new()
	merge_top.add_theme_constant_override("separation", 6)
	merge_vbox.add_child(merge_top)

	merge_target_label = Label.new()
	merge_target_label.text = "Select a part to Fuse"
	merge_target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	merge_target_label.add_theme_color_override("font_color", WinterUITheme.TEXT_PRIMARY)
	merge_top.add_child(merge_target_label)

	var tier_minus := Button.new()
	tier_minus.text = "-"
	WinterUITheme.style_button(tier_minus)
	tier_minus.pressed.connect(func() -> void:
		merge_goal_tier = maxi(merge_goal_tier - 1, 2)
		_refresh_merge_panel()
	)
	merge_top.add_child(tier_minus)

	merge_tier_label = Label.new()
	merge_tier_label.text = "-> *2"
	merge_tier_label.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
	merge_top.add_child(merge_tier_label)

	var tier_plus := Button.new()
	tier_plus.text = "+"
	WinterUITheme.style_button(tier_plus)
	tier_plus.pressed.connect(func() -> void:
		merge_goal_tier = mini(merge_goal_tier + 1, 8)
		_refresh_merge_panel()
	)
	merge_top.add_child(tier_plus)

	var merge_action_row := HBoxContainer.new()
	merge_action_row.add_theme_constant_override("separation", 6)
	merge_vbox.add_child(merge_action_row)

	merge_preview_label = Label.new()
	merge_preview_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	merge_preview_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	merge_preview_label.add_theme_font_size_override("font_size", 12)
	merge_action_row.add_child(merge_preview_label)

	merge_shard_chk = CheckBox.new()
	merge_shard_chk.text = "Use Shards"
	merge_shard_chk.toggled.connect(func(on: bool) -> void:
		allow_shard_topup = on
		_refresh_merge_panel()
	)
	merge_action_row.add_child(merge_shard_chk)

	merge_exec_btn = Button.new()
	merge_exec_btn.text = "Smart Multi-Merge"
	WinterUITheme.style_button(merge_exec_btn, Color(0.28, 0.21, 0.08, 1.0), WinterUITheme.ACCENT_AMBER, WinterUITheme.BORDER_GOLD)
	merge_exec_btn.pressed.connect(_on_smart_merge_pressed)
	merge_action_row.add_child(merge_exec_btn)

	merge_status_label = Label.new()
	merge_status_label.text = "x4 bonus for matching parts. Cap: *8 Gilded."
	merge_status_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	merge_status_label.add_theme_font_size_override("font_size", 11)
	merge_vbox.add_child(merge_status_label)


func _build_right_slotbound_column(parent: HBoxContainer) -> void:
	var col_panel := PanelContainer.new()
	col_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_panel.size_flags_stretch_ratio = 1.15
	col_panel.custom_minimum_size = Vector2(340, 0)
	col_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_CARD, WinterUITheme.BORDER_STEEL, 1, 6, 10, 8))
	parent.add_child(col_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	col_panel.add_child(vbox)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 5)
	vbox.add_child(tab_row)

	for t_spec: Dictionary in [
		{"key": "slot", "label": "3x3 Slot"},
		{"key": "squad", "label": "Drone Squad"},
		{"key": "shop", "label": "Essence Shop"},
	]:
		var t_key: String = str(t_spec["key"])
		var t_btn := Button.new()
		t_btn.text = str(t_spec["label"])
		t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_btn.pressed.connect(func() -> void:
			right_tab = t_key
			_refresh_right_tabs()
		)
		right_tab_buttons[t_key] = t_btn
		tab_row.add_child(t_btn)

	# Sub-tab 1: 3x3 Slot Machine
	slot_tab_box = VBoxContainer.new()
	slot_tab_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_tab_box.add_theme_constant_override("separation", 6)
	vbox.add_child(slot_tab_box)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	slot_tab_box.add_child(mode_row)

	mode_nudge_btn = Button.new()
	mode_nudge_btn.text = "Nudge Machine"
	mode_nudge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_nudge_btn.pressed.connect(func() -> void:
		GameState.slot_machine_mode = "nudge"
		_refresh_slot_controls()
	)
	mode_row.add_child(mode_nudge_btn)

	mode_blast_btn = Button.new()
	mode_blast_btn.text = "Blast Machine"
	mode_blast_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_blast_btn.pressed.connect(func() -> void:
		GameState.slot_machine_mode = "blast"
		_refresh_slot_controls()
	)
	mode_row.add_child(mode_blast_btn)

	var core_grid := GridContainer.new()
	core_grid.columns = 3
	core_grid.add_theme_constant_override("h_separation", 4)
	core_grid.add_theme_constant_override("v_separation", 4)
	slot_tab_box.add_child(core_grid)

	for opt in CORE_OPTIONS:
		var c_key: String = str(opt["key"])
		var btn := Button.new()
		btn.text = str(opt["label"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void: GameState.set_slot_core(c_key))
		core_buttons[c_key] = btn
		core_grid.add_child(btn)

	core_hint_label = Label.new()
	core_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	core_hint_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	core_hint_label.add_theme_font_size_override("font_size", 11)
	slot_tab_box.add_child(core_hint_label)

	core_draft_row = HBoxContainer.new()
	core_draft_row.visible = false
	core_draft_row.add_theme_constant_override("separation", 4)
	slot_tab_box.add_child(core_draft_row)

	var grid_center := CenterContainer.new()
	slot_tab_box.add_child(grid_center)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid_center.add_child(grid)

	slot_cells.clear()
	for i in range(9):
		var cell_panel := PanelContainer.new()
		cell_panel.custom_minimum_size = Vector2(96, 62)
		cell_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_CARD_ALT, WinterUITheme.BORDER_STEEL, 1, 6, 4, 4))
		grid.add_child(cell_panel)

		var cell_btn := Button.new()
		cell_btn.flat = true
		cell_btn.text = ""
		cell_btn.pressed.connect(func() -> void:
			if GameState.slot_machine_mode == "blast":
				_on_blast_cell(i)
		)
		cell_panel.add_child(cell_btn)

		var cell_lbl := Label.new()
		cell_lbl.text = "?"
		cell_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell_lbl.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
		cell_panel.add_child(cell_lbl)
		slot_cells.append({"panel": cell_panel, "label": cell_lbl, "button": cell_btn})

	nudge_row = HBoxContainer.new()
	nudge_row.add_theme_constant_override("separation", 6)
	slot_tab_box.add_child(nudge_row)
	for col in range(3):
		var nb := Button.new()
		nb.text = "Nudge C%d [%d]" % [col + 1, col + 1]
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		WinterUITheme.style_button(nb)
		nb.pressed.connect(func() -> void: _on_nudge_col(col))
		nudge_row.add_child(nb)

	var spin_row := HBoxContainer.new()
	spin_row.add_theme_constant_override("separation", 6)
	slot_tab_box.add_child(spin_row)

	spin_btn = Button.new()
	spin_btn.text = "Spin (1 Token)"
	spin_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_btn.custom_minimum_size = Vector2(0, 36)
	WinterUITheme.style_button(spin_btn, Color(0.14, 0.30, 0.22, 1.0), WinterUITheme.ACCENT_GREEN, Color.WHITE)
	spin_btn.pressed.connect(_on_spin_slot_pressed)
	spin_row.add_child(spin_btn)

	fate_btn = Button.new()
	fate_btn.text = "Fate [Q]"
	WinterUITheme.style_button(fate_btn, Color(0.24, 0.16, 0.34, 1.0), Color(0.76, 0.56, 0.98, 1.0))
	fate_btn.pressed.connect(_on_use_fate_stone_pressed)
	spin_row.add_child(fate_btn)

	slot_result_label = Label.new()
	slot_result_label.text = "Match 3 in 8 lines. Nudge [1/2/3] or switch to Blast & click 2+ symbols."
	slot_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slot_result_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_result_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	slot_result_label.add_theme_font_size_override("font_size", 12)
	slot_tab_box.add_child(slot_result_label)

	# Sub-tab 2: Drone Squad & Absorption
	squad_tab_box = VBoxContainer.new()
	squad_tab_box.visible = false
	squad_tab_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	squad_tab_box.add_theme_constant_override("separation", 6)
	vbox.add_child(squad_tab_box)

	var sq_top := HBoxContainer.new()
	squad_tab_box.add_child(sq_top)
	squad_header_label = Label.new()
	squad_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_header_label.add_theme_color_override("font_color", WinterUITheme.ACCENT_CYAN)
	sq_top.add_child(squad_header_label)

	absorb_mode_btn = Button.new()
	absorb_mode_btn.text = "Absorb [A]: OFF"
	WinterUITheme.style_button(absorb_mode_btn)
	absorb_mode_btn.pressed.connect(_on_toggle_absorb_mode)
	sq_top.add_child(absorb_mode_btn)

	var sq_scroll := ScrollContainer.new()
	sq_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	squad_tab_box.add_child(sq_scroll)

	squad_list_box = VBoxContainer.new()
	squad_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_list_box.add_theme_constant_override("separation", 5)
	sq_scroll.add_child(squad_list_box)

	# Sub-tab 3: Essence Shop
	shop_tab_box = VBoxContainer.new()
	shop_tab_box.visible = false
	shop_tab_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_tab_box.add_theme_constant_override("separation", 6)
	vbox.add_child(shop_tab_box)

	var sh_top := HBoxContainer.new()
	shop_tab_box.add_child(sh_top)
	var sh_lbl := Label.new()
	sh_lbl.text = "ESSENCE RELICS & MANUALS"
	sh_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh_lbl.add_theme_color_override("font_color", WinterUITheme.ACCENT_GREEN)
	sh_top.add_child(sh_lbl)

	shop_reroll_btn = Button.new()
	shop_reroll_btn.text = "Reroll [R] (1E)"
	WinterUITheme.style_button(shop_reroll_btn)
	shop_reroll_btn.pressed.connect(_on_reroll_shop_pressed)
	sh_top.add_child(shop_reroll_btn)

	shop_list_box = VBoxContainer.new()
	shop_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_list_box.add_theme_constant_override("separation", 6)
	shop_tab_box.add_child(shop_list_box)


# --- Refresh Logic ---

func _refresh_all() -> void:
	_refresh_top_hud()
	_refresh_hull_list()
	_refresh_stats_panel()
	_refresh_filter_buttons()
	_refresh_inventory()
	_refresh_merge_panel()
	_refresh_right_tabs()
	_refresh_slot_controls()
	_refresh_squad_tab()
	_refresh_shop_tab()


func _refresh_top_hud() -> void:
	var stats: Dictionary = GameState.get_effective_stats()
	var max_hp: float = float(stats["max_hp"])
	var cur_hp: float = clampf(GameState.current_hp, 0.0, max_hp)

	if hud_hull_label:
		hud_hull_label.text = str(stats["hull_name"])
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = cur_hp
	if hp_label:
		hp_label.text = "%.0f / %.0f" % [cur_hp, max_hp]
	if hud_stats_label:
		hud_stats_label.text = "SPD %.0f | DPS %.1f | W %d/%d | T %d/%d" % [
			float(stats["speed"]),
			float(stats["effective_dps"]),
			GameState.equipped_weapon_ids.size(),
			int(stats["weapon_slots"]),
			GameState.equipped_tech_ids.size(),
			int(stats["tech_slots"]),
		]
	if tokens_label:
		tokens_label.text = "T:%d  S:%d  E:%d" % [GameState.holiday_tokens, GameState.shards, GameState.essence]


func _refresh_hull_list() -> void:
	if hull_list_box != null:
		for child in hull_list_box.get_children():
			child.queue_free()
		for item in GameState.inventory:
			if int(item["category"]) != GameState.Category.HULL:
				continue
			var iid: int = int(item["id"])
			var key: String = str(item["key"])
			var h_def: Dictionary = GameState.HULL_DEFS.get(key, {})
			var is_eq: bool = (iid == GameState.equipped_hull_id)
			var btn := Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.text = "%s%s (*%d)" % ["[ON] " if is_eq else "", str(h_def.get("name", key)), int(item["tier"])]
			WinterUITheme.style_button(btn, Color(0.14, 0.30, 0.42, 1.0) if is_eq else Color(0.11, 0.17, 0.25, 1.0), WinterUITheme.BORDER_ICE if is_eq else WinterUITheme.BORDER_STEEL)
			btn.pressed.connect(func() -> void: GameState.equip_hull(iid))
			hull_list_box.add_child(btn)

	if filter_relic_box != null:
		for child in filter_relic_box.get_children():
			child.queue_free()
		var default_btn := Button.new()
		default_btn.text = "Default"
		WinterUITheme.style_button(default_btn, Color(0.16, 0.28, 0.42, 1.0) if GameState.equipped_core_filter_id == -1 else Color(0.10, 0.15, 0.22, 1.0))
		default_btn.pressed.connect(func() -> void: GameState.equip_core_filter(-1))
		filter_relic_box.add_child(default_btn)
		for item in GameState.inventory:
			if int(item["category"]) != GameState.Category.RELIC:
				continue
			var rid: int = int(item["id"])
			var r_col: String = str(item.get("filter_color", "cyan"))
			var r_btn := Button.new()
			r_btn.text = r_col.capitalize()
			WinterUITheme.style_button(r_btn, Color(0.24, 0.16, 0.32, 1.0) if GameState.equipped_core_filter_id == rid else Color(0.10, 0.15, 0.22, 1.0), WinterUITheme.ACCENT_RELIC)
			r_btn.pressed.connect(func() -> void: GameState.equip_core_filter(rid))
			filter_relic_box.add_child(r_btn)


func _refresh_stats_panel() -> void:
	if stats_list_box == null:
		return
	for child in stats_list_box.get_children():
		child.queue_free()

	var stats: Dictionary = GameState.get_effective_stats()
	var rows: Array[Array] = [
		["Max HP", "%.0f" % float(stats["max_hp"])],
		["Move Speed", "%.0f" % float(stats["speed"])],
		["Est. DPS", "%.1f" % float(stats["effective_dps"])],
		["Fire Rate", "%.2fx" % float(stats["fire_rate_mult"])],
		["Leech Heal", "%.0f / kill" % float(stats["leech_heal"])],
		["Loot Bonus", "+%.0f%%" % (float(stats["loot_bonus_pct"]) * 100.0)],
		["Shield", "%.0f HP" % float(stats["shield_max"]) if float(stats["shield_max"]) > 0.0 else "None"],
		["Extra Jumps", "+%d" % int(stats["extra_jumps"])],
		["Collector", "ON" if bool(stats["has_collector_drone"]) else "OFF"],
		["Squad", "%d / %d" % [GameState.drone_squad.size(), GameState.command_limit]],
	]
	for r in rows:
		var row := HBoxContainer.new()
		stats_list_box.add_child(row)
		var k_lbl := Label.new()
		k_lbl.text = str(r[0])
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k_lbl.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
		k_lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(k_lbl)
		var v_lbl := Label.new()
		v_lbl.text = str(r[1])
		v_lbl.add_theme_color_override("font_color", WinterUITheme.TEXT_PRIMARY)
		v_lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(v_lbl)


func _refresh_filter_buttons() -> void:
	for f_key in filter_buttons.keys():
		var btn: Button = filter_buttons[f_key]
		var active: bool = (str(f_key) == inventory_filter)
		WinterUITheme.style_button(btn, Color(0.16, 0.30, 0.44, 1.0) if active else Color(0.10, 0.15, 0.22, 1.0), WinterUITheme.BORDER_ICE if active else WinterUITheme.BORDER_STEEL)


func _refresh_inventory() -> void:
	if inventory_list_box == null:
		return
	for child in inventory_list_box.get_children():
		child.queue_free()

	var stats: Dictionary = GameState.get_effective_stats()
	if slot_count_label:
		slot_count_label.text = "W: %d/%d  |  T: %d/%d" % [GameState.equipped_weapon_ids.size(), int(stats["weapon_slots"]), GameState.equipped_tech_ids.size(), int(stats["tech_slots"])]

	var first_eligible_id: int = -1
	var selected_still_exists: bool = false
	for item in GameState.inventory:
		var cat: int = int(item["category"])
		if cat == GameState.Category.HULL:
			continue
		if inventory_filter == "weapon" and cat != GameState.Category.WEAPON:
			continue
		if inventory_filter == "tech" and cat != GameState.Category.TECH:
			continue
		if inventory_filter == "relic" and cat != GameState.Category.RELIC:
			continue
		var iid: int = int(item["id"])
		if first_eligible_id == -1 and cat != GameState.Category.RELIC:
			first_eligible_id = iid
		if iid == selected_merge_id:
			selected_still_exists = true
		inventory_list_box.add_child(_create_inventory_row(item, stats))

	if not selected_still_exists:
		selected_merge_id = first_eligible_id
		if selected_merge_id != -1:
			var sel_item: Dictionary = GameState.get_item(selected_merge_id)
			merge_goal_tier = clampi(int(sel_item.get("tier", 1)) + 1, 2, 8)


func _create_inventory_row(item: Dictionary, stats: Dictionary) -> PanelContainer:
	var iid: int = int(item["id"])
	var cat: int = int(item["category"])
	var tier: int = int(item["tier"])
	var locked: bool = bool(item.get("locked", false))
	var equipped: bool = GameState.is_equipped(iid)
	var is_selected: bool = (iid == selected_merge_id)

	var border: Color = WinterUITheme.BORDER_GOLD if is_selected else (WinterUITheme.ACCENT_GREEN if equipped else WinterUITheme.BORDER_STEEL)
	var bg: Color = Color(0.12, 0.21, 0.28, 0.96) if equipped else WinterUITheme.BG_CARD_ALT
	var row_panel := PanelContainer.new()
	row_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(bg, border, 1, 4, 8, 4))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 5)
	row_panel.add_child(hbox)

	var tag_lbl := Label.new()
	tag_lbl.text = "[R]" if cat == GameState.Category.RELIC else ("[W]" if cat == GameState.Category.WEAPON else "[T]")
	tag_lbl.add_theme_color_override("font_color", WinterUITheme.ACCENT_RELIC if cat == GameState.Category.RELIC else (WinterUITheme.ACCENT_CYAN if cat == GameState.Category.WEAPON else WinterUITheme.ACCENT_GREEN))
	tag_lbl.add_theme_font_size_override("font_size", 11)
	hbox.add_child(tag_lbl)

	var tier_lbl := Label.new()
	tier_lbl.text = "Relic" if cat == GameState.Category.RELIC else ("*%d" % tier)
	tier_lbl.add_theme_color_override("font_color", WinterUITheme.tier_color(99 if cat == GameState.Category.RELIC else tier))
	tier_lbl.add_theme_font_size_override("font_size", 12)
	hbox.add_child(tier_lbl)

	var name_lbl := Label.new()
	name_lbl.text = "%s (%s)" % [GameState.get_part_display_name(item), _part_stat_hint(item)]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_color_override("font_color", WinterUITheme.TEXT_PRIMARY)
	name_lbl.add_theme_font_size_override("font_size", 12)
	hbox.add_child(name_lbl)

	var equip_btn := Button.new()
	equip_btn.text = "Unequip" if equipped else "Equip"
	if not equipped and cat != GameState.Category.RELIC:
		var full: bool = (GameState.equipped_weapon_ids.size() >= int(stats["weapon_slots"])) if cat == GameState.Category.WEAPON else (GameState.equipped_tech_ids.size() >= int(stats["tech_slots"]))
		equip_btn.disabled = full
	WinterUITheme.style_button(equip_btn, Color(0.14, 0.30, 0.20, 1.0) if equipped else Color(0.14, 0.22, 0.32, 1.0), WinterUITheme.ACCENT_GREEN if equipped else WinterUITheme.BORDER_STEEL)
	equip_btn.pressed.connect(func() -> void:
		if cat == GameState.Category.WEAPON:
			GameState.toggle_equip_weapon(iid)
		elif cat == GameState.Category.TECH:
			GameState.toggle_equip_tech(iid)
		else:
			GameState.equip_core_filter(iid)
	)
	hbox.add_child(equip_btn)

	var lock_btn := Button.new()
	lock_btn.text = "Locked" if locked else "Lock"
	WinterUITheme.style_button(lock_btn, Color(0.28, 0.21, 0.10, 1.0) if locked else Color(0.11, 0.16, 0.23, 1.0), WinterUITheme.BORDER_GOLD if locked else WinterUITheme.BORDER_STEEL)
	lock_btn.pressed.connect(func() -> void: GameState.toggle_lock(iid))
	hbox.add_child(lock_btn)

	if cat != GameState.Category.RELIC:
		var fuse_sel_btn := Button.new()
		fuse_sel_btn.text = "Target" if is_selected else "Fuse"
		WinterUITheme.style_button(fuse_sel_btn, Color(0.28, 0.20, 0.08, 1.0) if is_selected else Color(0.12, 0.17, 0.25, 1.0), WinterUITheme.BORDER_GOLD if is_selected else WinterUITheme.BORDER_STEEL)
		fuse_sel_btn.pressed.connect(func() -> void:
			selected_merge_id = iid
			merge_goal_tier = clampi(tier + 1, 2, 8)
			_refresh_inventory()
			_refresh_merge_panel()
		)
		hbox.add_child(fuse_sel_btn)

	return row_panel


func _part_stat_hint(item: Dictionary) -> String:
	var cat: int = int(item["category"])
	if cat == GameState.Category.RELIC:
		return "Fuse %d" % FuseSystem.item_fuse_value(item, item, GameState.inventory.size())
	var key: String = str(item["key"])
	var mult: float = GameState.tier_multiplier(int(item["tier"]))
	if cat == GameState.Category.WEAPON:
		var w_def: Dictionary = GameState.WEAPON_DEFS.get(key, {})
		if bool(w_def.get("is_node", false)):
			return "+%d Tech" % (int(w_def.get("tech_bonus", 2)) + (1 if int(item["tier"]) >= 5 else 0))
		if bool(w_def.get("is_surge", false)):
			return "Shock AoE"
		return "%.0f dmg" % (float(w_def.get("damage", 0.0)) * mult)
	var t_def: Dictionary = GameState.TECH_DEFS.get(key, {})
	if t_def.has("extra_jumps"):
		return "+%d Jump" % (int(t_def["extra_jumps"]) + (1 if int(item["tier"]) >= 7 else 0))
	if t_def.has("fire_rate_bonus"):
		return "+%.0f%% FR" % (float(t_def["fire_rate_bonus"]) * mult * 100.0)
	if t_def.has("hp_bonus"):
		return "+%.0f HP" % (float(t_def["hp_bonus"]) * mult)
	if t_def.has("contact_damage"):
		return "%.0f Bump" % (float(t_def["contact_damage"]) * mult)
	if t_def.has("heal_on_kill"):
		return "+%.0f/kill" % (float(t_def["heal_on_kill"]) * mult)
	if t_def.has("shield_hp"):
		return "Shield Max1"
	if t_def.has("loot_bonus"):
		return "+%.0f%% Loot" % (float(t_def["loot_bonus"]) * 100.0)
	if bool(t_def.get("auto_loot", false)):
		return "Loot+DPS"
	return key.capitalize()


func _refresh_merge_panel() -> void:
	if merge_target_label == null:
		return
	var target: Dictionary = GameState.get_item(selected_merge_id)
	if target.is_empty():
		merge_target_label.text = "No part selected"
		merge_tier_label.text = "--"
		merge_preview_label.text = "Select a Weapon or Tech above."
		merge_exec_btn.disabled = true
		return

	var cur_tier: int = int(target["tier"])
	merge_goal_tier = clampi(merge_goal_tier, mini(cur_tier + 1, 8), 8)
	merge_target_label.text = "Fuse: %s (*%d)" % [GameState.get_part_display_name(target), cur_tier]
	merge_tier_label.text = "-> *%d" % merge_goal_tier

	var preview: Dictionary = FuseSystem.preview_merge(selected_merge_id, merge_goal_tier, GameState, allow_shard_topup)
	if bool(preview["ok"]):
		merge_preview_label.text = "Pwr %d/%d (%d spares, %d Shards)" % [int(preview["needed"]), int(preview["available"]), int(preview["consumed"]), int(preview.get("shards_spent", 0))]
		merge_exec_btn.disabled = false
	else:
		merge_preview_label.text = str(preview["reason"])
		merge_exec_btn.disabled = true


func _refresh_right_tabs() -> void:
	for k: String in right_tab_buttons.keys():
		var b: Button = right_tab_buttons[k]
		var on: bool = (k == right_tab)
		WinterUITheme.style_button(b, Color(0.16, 0.30, 0.44, 1.0) if on else Color(0.10, 0.15, 0.22, 1.0), WinterUITheme.BORDER_ICE if on else WinterUITheme.BORDER_STEEL)
	if slot_tab_box:
		slot_tab_box.visible = (right_tab == "slot")
	if squad_tab_box:
		squad_tab_box.visible = (right_tab == "squad")
	if shop_tab_box:
		shop_tab_box.visible = (right_tab == "shop")


func _refresh_slot_controls() -> void:
	if mode_nudge_btn and mode_blast_btn:
		var is_nudge: bool = (GameState.slot_machine_mode == "nudge")
		WinterUITheme.style_button(mode_nudge_btn, Color(0.16, 0.30, 0.44, 1.0) if is_nudge else Color(0.10, 0.15, 0.22, 1.0), WinterUITheme.BORDER_ICE if is_nudge else WinterUITheme.BORDER_STEEL)
		WinterUITheme.style_button(mode_blast_btn, Color(0.30, 0.18, 0.12, 1.0) if not is_nudge else Color(0.10, 0.15, 0.22, 1.0), WinterUITheme.BORDER_GOLD if not is_nudge else WinterUITheme.BORDER_STEEL)
	if nudge_row:
		nudge_row.visible = (GameState.slot_machine_mode == "nudge")
		for idx in range(nudge_row.get_child_count()):
			var b: Button = nudge_row.get_child(idx) as Button
			if b:
				b.disabled = (GameState.nudges_left <= 0 or GameState.last_slot_grid.size() != 9)

	for opt in CORE_OPTIONS:
		var c_key: String = str(opt["key"])
		var btn: Button = core_buttons.get(c_key)
		if btn == null:
			continue
		var active: bool = (GameState.selected_slot_core == c_key)
		WinterUITheme.style_button(btn, Color(0.16, 0.28, 0.42, 1.0) if active else Color(0.10, 0.15, 0.22, 1.0), WinterUITheme.BORDER_GOLD if active else WinterUITheme.BORDER_STEEL)
		if active and core_hint_label:
			core_hint_label.text = "Core: %s" % str(opt["hint"])

	if core_draft_row:
		for ch in core_draft_row.get_children():
			ch.queue_free()
		core_draft_row.visible = not GameState.pending_core_draft.is_empty()
		for dk: String in GameState.pending_core_draft:
			var c_name: String = str(SlotMachineSystem.CORE_CATALOG.get(dk, {}).get("name", dk))
			var db := Button.new()
			db.text = "Unlock %s" % c_name
			db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			WinterUITheme.style_button(db, Color(0.24, 0.20, 0.08, 1.0), WinterUITheme.BORDER_GOLD)
			db.pressed.connect(func() -> void:
				if not (dk in GameState.unlocked_cores):
					GameState.unlocked_cores.append(dk)
				GameState.set_slot_core(dk)
				GameState.pending_core_draft.clear()
				_refresh_slot_controls()
			)
			core_draft_row.add_child(db)

	if spin_btn:
		var cost: int = SlotMachineSystem.get_spin_cost(GameState)
		var locked: bool = SlotMachineSystem.is_spin_locked(GameState)
		spin_btn.disabled = locked or (GameState.holiday_tokens < cost)
		spin_btn.text = "SPIN LOCKED (Absorb!)" if locked else "Spin 3x3 (%dT | Have %d)" % [cost, GameState.holiday_tokens]
	if fate_btn:
		fate_btn.disabled = GameState.fate_stones.is_empty()
		fate_btn.text = "Fate [Q] (%d)" % GameState.fate_stones.size()


func _refresh_squad_tab() -> void:
	if squad_header_label:
		squad_header_label.text = "Squad: %d / %d  |  Bonus +%.0f%% FR" % [GameState.drone_squad.size(), GameState.command_limit, GameState.absorbed_drone_bonus * 100.0]
	if absorb_mode_btn:
		absorb_mode_btn.text = "Absorb [A]: ON" if GameState.absorb_mode else "Absorb [A]: OFF"
		WinterUITheme.style_button(absorb_mode_btn, Color(0.32, 0.14, 0.18, 1.0) if GameState.absorb_mode else Color(0.12, 0.18, 0.26, 1.0), WinterUITheme.BORDER_GOLD if GameState.absorb_mode else WinterUITheme.BORDER_STEEL)
	if squad_list_box == null:
		return
	for ch in squad_list_box.get_children():
		ch.queue_free()

	if GameState.drone_squad.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No Squad Drones yet. Spin DRONE lines or crack a Fate Stone [Q]."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
		squad_list_box.add_child(empty_lbl)
		return

	if selected_absorb_recipient == -1 and not GameState.drone_squad.is_empty():
		selected_absorb_recipient = int(GameState.drone_squad[0]["id"])

	for d: Dictionary in GameState.drone_squad:
		var did: int = int(d["id"])
		var is_rec: bool = (did == selected_absorb_recipient)
		var is_locked: bool = bool(d.get("locked", false))
		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_CARD_ALT, WinterUITheme.BORDER_GOLD if is_rec else WinterUITheme.BORDER_STEEL, 1, 4, 8, 4))
		squad_list_box.add_child(row_p)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		row_p.add_child(hbox)

		var lbl := Label.new()
		var fac_s: String = " [%s]" % str(d["faction"]) if str(d.get("faction", "")) != "" else ""
		lbl.text = "%d* %s Lv.%d (%s | %s)%s" % [int(d["stars"]), str(d["name"]), int(d["absorb_lv"]), str(d["imprint"]), str(d["trait"]), fac_s]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 11)
		hbox.add_child(lbl)

		var pad_btn := Button.new()
		pad_btn.text = "Padlock" if is_locked else "Free"
		WinterUITheme.style_button(pad_btn, Color(0.28, 0.21, 0.10, 1.0) if is_locked else Color(0.11, 0.16, 0.23, 1.0))
		pad_btn.pressed.connect(func() -> void: DroneSquadSystem.toggle_drone_lock(GameState, did))
		hbox.add_child(pad_btn)

		var act_btn := Button.new()
		if GameState.absorb_mode and not is_rec:
			act_btn.text = "Feed -> Rec"
			act_btn.disabled = is_locked
			WinterUITheme.style_button(act_btn, Color(0.32, 0.14, 0.14, 1.0), WinterUITheme.ACCENT_RED)
			act_btn.pressed.connect(func() -> void: DroneSquadSystem.absorb_drone(GameState, did, selected_absorb_recipient))
		else:
			act_btn.text = "Recipient" if is_rec else "Pick Rec"
			WinterUITheme.style_button(act_btn, Color(0.16, 0.30, 0.42, 1.0) if is_rec else Color(0.12, 0.17, 0.25, 1.0))
			act_btn.pressed.connect(func() -> void:
				selected_absorb_recipient = did
				_refresh_squad_tab()
			)
		hbox.add_child(act_btn)

	var auto_btn := Button.new()
	auto_btn.text = "Auto-Absorb Lowest 1* -> Selected Recipient"
	WinterUITheme.style_button(auto_btn, Color(0.28, 0.18, 0.10, 1.0), WinterUITheme.ACCENT_AMBER)
	auto_btn.pressed.connect(func() -> void:
		if selected_absorb_recipient != -1:
			DroneSquadSystem.auto_absorb_lowest(GameState, selected_absorb_recipient)
	)
	squad_list_box.add_child(auto_btn)


func _refresh_shop_tab() -> void:
	if shop_reroll_btn:
		shop_reroll_btn.disabled = (GameState.essence < 1)
	if shop_list_box == null:
		return
	for ch in shop_list_box.get_children():
		ch.queue_free()

	for i in range(GameState.shop_offers.size()):
		var offer: Dictionary = GameState.shop_offers[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_CARD_ALT, WinterUITheme.BORDER_STEEL, 1, 5, 8, 6))
		shop_list_box.add_child(card)

		var row := HBoxContainer.new()
		card.add_child(row)
		var lbl := Label.new()
		var cur_lv: int = int(GameState.owned_relics.get(str(offer["key"]), 0))
		lbl.text = "%s (Lv.%d)\n%s" % [str(offer["name"]), cur_lv, str(offer["desc"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var buy_btn := Button.new()
		var bought: bool = bool(offer.get("bought", false))
		buy_btn.text = "Owned" if bought else "%d E" % int(offer["cost"])
		buy_btn.disabled = bought or (GameState.essence < int(offer["cost"]))
		WinterUITheme.style_button(buy_btn, Color(0.14, 0.28, 0.20, 1.0), WinterUITheme.ACCENT_GREEN)
		buy_btn.pressed.connect(func() -> void: GameState.buy_shop_offer(i))
		row.add_child(buy_btn)


# --- Actions ---

func _on_smart_merge_pressed() -> void:
	if selected_merge_id == -1:
		return
	var res: Dictionary = FuseSystem.smart_multi_merge(selected_merge_id, merge_goal_tier, GameState, allow_shard_topup)
	if merge_status_label:
		if bool(res["ok"]):
			merge_status_label.text = "Merged! %d spares + %d Shards -> Tier *%d" % [int(res["consumed"]), int(res.get("shards_spent", 0)), int(res["new_tier"])]
			merge_status_label.add_theme_color_override("font_color", WinterUITheme.ACCENT_GREEN)
			var am: Node = get_node_or_null("/root/AudioManager")
			if am:
				am.play_sfx("fuse")
		else:
			merge_status_label.text = str(res["reason"])
			merge_status_label.add_theme_color_override("font_color", WinterUITheme.ACCENT_RED)


func _on_spin_slot_pressed() -> void:
	var res: Dictionary = SlotMachineSystem.spin(GameState, GameState.selected_slot_core)
	_apply_slot_visual_result(res)


func _on_nudge_col(col: int) -> void:
	var res: Dictionary = SlotMachineSystem.nudge_column(GameState, col, 1)
	_apply_slot_visual_result(res)


func _on_blast_cell(idx: int) -> void:
	var res: Dictionary = SlotMachineSystem.blast_symbol(GameState, idx)
	_apply_slot_visual_result(res)


func _apply_slot_visual_result(res: Dictionary) -> void:
	if not bool(res["ok"]):
		if slot_result_label:
			slot_result_label.text = str(res["reason"])
			slot_result_label.add_theme_color_override("font_color", WinterUITheme.ACCENT_RED)
		return

	var am: Node = get_node_or_null("/root/AudioManager")
	var grid_vals: Array[String] = res["grid"]
	var matched_indices: Dictionary = {}
	for line_info in (res["matched_lines"] as Array):
		for idx in (line_info["indices"] as Array):
			matched_indices[int(idx)] = true

	for i in range(9):
		var sym: String = grid_vals[i]
		var sym_col: Color = WinterUITheme.SLOT_SYMBOL_COLORS.get(sym, WinterUITheme.TEXT_PRIMARY)
		var is_match: bool = matched_indices.has(i)
		var cell_panel: PanelContainer = slot_cells[i]["panel"]
		var cell_lbl: Label = slot_cells[i]["label"]
		var bg: Color = Color(0.14, 0.28, 0.22, 0.98) if is_match else WinterUITheme.BG_CARD_ALT
		var border: Color = WinterUITheme.BORDER_GOLD if is_match else sym_col
		cell_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(bg, border, 2 if is_match else 1, 6, 4, 4))
		cell_lbl.text = sym
		cell_lbl.add_theme_color_override("font_color", Color.WHITE if is_match else sym_col)

	var lines_count: int = (res["matched_lines"] as Array).size()
	if am:
		am.play_sfx("slot_win" if lines_count > 0 else "slot_spin")
	if slot_result_label:
		slot_result_label.text = "Lines: %d | Drones: +%d | Parts: +%d | Imprints: +%d | Nudges: %d" % [
			lines_count,
			int(res["drones_gained"]),
			int(res["parts_gained"]),
			int(res["imprints_gained"]),
			GameState.nudges_left,
		]
		slot_result_label.add_theme_color_override("font_color", WinterUITheme.BORDER_MATCH if lines_count > 0 else WinterUITheme.TEXT_PRIMARY)
	_refresh_slot_controls()


func _on_use_fate_stone_pressed() -> void:
	var res: Dictionary = DroneSquadSystem.use_fate_stone(GameState)
	if slot_result_label:
		if bool(res["ok"]):
			var d: Dictionary = res["drone"]
			slot_result_label.text = "Fate Stone cracked! Summoned %d* %s (%s)" % [int(d["stars"]), str(d["name"]), str(d["imprint"])]
			slot_result_label.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
		else:
			slot_result_label.text = str(res["reason"])
			slot_result_label.add_theme_color_override("font_color", WinterUITheme.ACCENT_RED)


func _on_toggle_absorb_mode() -> void:
	GameState.absorb_mode = not GameState.absorb_mode
	_refresh_squad_tab()


func _on_reroll_shop_pressed() -> void:
	if GameState.reroll_shop():
		_refresh_shop_tab()
