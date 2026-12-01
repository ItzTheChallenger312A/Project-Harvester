class_name HarvesterModals
extends RefCounted

# Builds and manages Zone/Boost Map [M] and Settings/Accessibility/Save/Co-op [Esc] modals
var zone_backdrop: ColorRect
var zone_panel: PanelContainer
var zone_cards_box: VBoxContainer
var boost_label: Label
var selected_boost: int = 1

var menu_backdrop: ColorRect
var menu_panel: PanelContainer
var coop_status_label: Label
var backup_input: LineEdit
var save_status_label: Label

var host_hud: CanvasLayer
var _on_modal_changed: Callable


func setup(parent_hud: CanvasLayer, on_changed: Callable) -> void:
	host_hud = parent_hud
	_on_modal_changed = on_changed
	_build_zone_modal()
	_build_menu_modal()
	set_zone_open(false)
	set_menu_open(false)


func is_any_open() -> bool:
	return (zone_panel != null and zone_panel.visible) or (menu_panel != null and menu_panel.visible)


func close_all() -> void:
	set_zone_open(false)
	set_menu_open(false)


func set_zone_open(open: bool) -> void:
	if zone_backdrop:
		zone_backdrop.visible = open
	if zone_panel:
		zone_panel.visible = open
	if open:
		set_menu_open(false)
		selected_boost = GameState.boost_tier
		refresh_zone_modal()
	if _on_modal_changed.is_valid():
		_on_modal_changed.call()


func set_menu_open(open: bool) -> void:
	if menu_backdrop:
		menu_backdrop.visible = open
	if menu_panel:
		menu_panel.visible = open
	if open:
		set_zone_open(false)
		refresh_menu_modal()
	if _on_modal_changed.is_valid():
		_on_modal_changed.call()


func _build_zone_modal() -> void:
	zone_backdrop = ColorRect.new()
	zone_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	zone_backdrop.color = Color(0.02, 0.04, 0.08, 0.72)
	zone_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	host_hud.add_child(zone_backdrop)

	zone_panel = PanelContainer.new()
	zone_panel.anchor_left = 0.14
	zone_panel.anchor_top = 0.14
	zone_panel.anchor_right = 0.86
	zone_panel.anchor_bottom = 0.88
	zone_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_PANEL, WinterUITheme.BORDER_ICE, 2, 8, 16, 14))
	host_hud.add_child(zone_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	zone_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "WINTER CAMPAIGN MAP  //  ZONES 1-4, LEVEL BOOST & ENDGAME MODES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", WinterUITheme.ACCENT_CYAN)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close [M]"
	WinterUITheme.style_button(close_btn, Color(0.26, 0.12, 0.14, 1.0), WinterUITheme.ACCENT_RED)
	close_btn.pressed.connect(func() -> void: set_zone_open(false))
	hdr.add_child(close_btn)

	# Boost Selector
	var boost_row := HBoxContainer.new()
	boost_row.add_theme_constant_override("separation", 8)
	vbox.add_child(boost_row)

	var b_minus := Button.new()
	b_minus.text = "- Boost"
	WinterUITheme.style_button(b_minus)
	b_minus.pressed.connect(func() -> void:
		selected_boost = maxi(1, selected_boost - 1)
		refresh_zone_modal()
	)
	boost_row.add_child(b_minus)

	boost_label = Label.new()
	boost_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boost_label.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
	boost_row.add_child(boost_label)

	var b_plus := Button.new()
	b_plus.text = "+ Boost"
	WinterUITheme.style_button(b_plus)
	b_plus.pressed.connect(func() -> void:
		selected_boost = mini(7, selected_boost + 1)
		refresh_zone_modal()
	)
	boost_row.add_child(b_plus)

	zone_cards_box = VBoxContainer.new()
	zone_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	zone_cards_box.add_theme_constant_override("separation", 8)
	vbox.add_child(zone_cards_box)


func refresh_zone_modal() -> void:
	if boost_label:
		boost_label.text = "Level Boost: %s (Cross-zone Elites + Higher Tier Drops)" % GameState.TIER_NAMES[clampi(selected_boost, 1, 7)]
	if zone_cards_box == null:
		return
	for c in zone_cards_box.get_children():
		c.queue_free()

	var first_btn: Button = null
	for z_def: Dictionary in GameState.ZONE_DEFS:
		var zid: int = int(z_def["id"])
		var unlocked: bool = (zid <= GameState.highest_unlocked_zone or GameState.boss_rush_unlocked)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_CARD, WinterUITheme.BORDER_ICE if zid == GameState.current_zone else WinterUITheme.BORDER_STEEL, 1, 6, 10, 8))
		zone_cards_box.add_child(card)

		var row := HBoxContainer.new()
		card.add_child(row)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sec_txt: String = " | Secret: %s" % str(z_def["secret"]).capitalize() if str(z_def["secret"]) != "" else ""
		info.text = "Zone %d: %s  (Base *%d | Boss: %s%s)" % [zid, str(z_def["name"]), int(z_def["base_tier"]), str(z_def["boss"]).capitalize(), sec_txt]
		info.add_theme_color_override("font_color", WinterUITheme.TEXT_PRIMARY if unlocked else WinterUITheme.TEXT_MUTED)
		row.add_child(info)

		var deploy_btn := Button.new()
		deploy_btn.text = "Deploy Zone %d" % zid if unlocked else "Locked (Clear Z%d)" % (zid - 1)
		deploy_btn.disabled = not unlocked
		WinterUITheme.style_button(deploy_btn, Color(0.14, 0.30, 0.22, 1.0), WinterUITheme.ACCENT_GREEN)
		deploy_btn.pressed.connect(func() -> void:
			GameState.set_zone_boost(zid, maxi(selected_boost, int(z_def["base_tier"])), "campaign")
			set_zone_open(false)
		)
		row.add_child(deploy_btn)
		if first_btn == null and not deploy_btn.disabled:
			first_btn = deploy_btn

	# Boss Rush & Endless Winter row
	var end_row := HBoxContainer.new()
	end_row.add_theme_constant_override("separation", 10)
	zone_cards_box.add_child(end_row)

	var rush_btn := Button.new()
	rush_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rush_btn.text = "Boss Rush (Santa & Grinch)" if GameState.boss_rush_unlocked else "Boss Rush (Beat Zone 4 to Unlock)"
	rush_btn.disabled = not GameState.boss_rush_unlocked
	WinterUITheme.style_button(rush_btn, Color(0.28, 0.14, 0.16, 1.0), WinterUITheme.ACCENT_RED)
	rush_btn.pressed.connect(func() -> void:
		GameState.set_zone_boost(4, maxi(selected_boost, 6), "boss_rush")
		set_zone_open(false)
	)
	end_row.add_child(rush_btn)

	var end_btn := Button.new()
	end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_btn.text = "Endless Winter (Wave %d)" % (GameState.endless_wave + 1) if GameState.endless_unlocked else "Endless Winter (Beat Zone 4 to Unlock)"
	end_btn.disabled = not GameState.endless_unlocked
	WinterUITheme.style_button(end_btn, Color(0.20, 0.16, 0.32, 1.0), WinterUITheme.BORDER_GOLD)
	end_btn.pressed.connect(func() -> void:
		GameState.set_zone_boost(4, maxi(selected_boost, 5), "endless")
		set_zone_open(false)
	)
	end_row.add_child(end_btn)

	if first_btn != null and zone_panel.visible:
		first_btn.call_deferred("grab_focus")


func _build_menu_modal() -> void:
	menu_backdrop = ColorRect.new()
	menu_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_backdrop.color = Color(0.02, 0.04, 0.08, 0.72)
	menu_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	host_hud.add_child(menu_backdrop)

	menu_panel = PanelContainer.new()
	menu_panel.anchor_left = 0.16
	menu_panel.anchor_top = 0.12
	menu_panel.anchor_right = 0.84
	menu_panel.anchor_bottom = 0.90
	menu_panel.add_theme_stylebox_override("panel", WinterUITheme.make_box(WinterUITheme.BG_PANEL, WinterUITheme.BORDER_ICE, 2, 8, 16, 14))
	host_hud.add_child(menu_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	menu_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "SETTINGS  //  AUDIO, ACCESSIBILITY, SAVE BACKUP & LAN CO-OP"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", WinterUITheme.ACCENT_CYAN)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.name = "MenuCloseBtn"
	close_btn.text = "Resume [Esc]"
	WinterUITheme.style_button(close_btn, Color(0.14, 0.30, 0.22, 1.0), WinterUITheme.ACCENT_GREEN)
	close_btn.pressed.connect(func() -> void: set_menu_open(false))
	hdr.add_child(close_btn)

	# Audio Sliders
	var audio_hdr := Label.new()
	audio_hdr.text = "AUDIO MIX (0% = Muted)"
	audio_hdr.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
	vbox.add_child(audio_hdr)

	for bus_spec: Dictionary in [
		{"bus": "Master", "val": 0.9},
		{"bus": "Music", "val": 0.65},
		{"bus": "SFX", "val": 0.85},
		{"bus": "UI", "val": 0.85},
	]:
		var b_name: String = str(bus_spec["bus"])
		var row := HBoxContainer.new()
		vbox.add_child(row)
		var lbl := Label.new()
		lbl.text = b_name
		lbl.custom_minimum_size = Vector2(90, 0)
		row.add_child(lbl)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(bus_spec["val"])
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(func(v: float) -> void:
			var am: Node = host_hud.get_node_or_null("/root/AudioManager")
			if am:
				am.set_bus_volume(StringName(b_name), v)
		)
		row.add_child(slider)

	# Accessibility
	var acc_hdr := Label.new()
	acc_hdr.text = "ACCESSIBILITY"
	acc_hdr.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
	vbox.add_child(acc_hdr)

	var acc_row := HBoxContainer.new()
	acc_row.add_theme_constant_override("separation", 14)
	vbox.add_child(acc_row)

	var shake_chk := CheckBox.new()
	shake_chk.text = "Reduced Shake (25%)"
	shake_chk.toggled.connect(func(on: bool) -> void: GameState.shake_strength = 0.25 if on else 1.0)
	acc_row.add_child(shake_chk)

	var flash_chk := CheckBox.new()
	flash_chk.text = "Reduce Flashing"
	flash_chk.toggled.connect(func(on: bool) -> void: GameState.reduce_flashing = on)
	acc_row.add_child(flash_chk)

	var tel_chk := CheckBox.new()
	tel_chk.text = "High-Contrast Telegraphs"
	tel_chk.toggled.connect(func(on: bool) -> void: GameState.high_contrast_telegraphs = on)
	acc_row.add_child(tel_chk)

	# Save & Backup Code
	var save_hdr := Label.new()
	save_hdr.text = "SAVE & BACKUP EXPORT CODE"
	save_hdr.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
	vbox.add_child(save_hdr)

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	vbox.add_child(save_row)

	var save_btn := Button.new()
	save_btn.text = "Save to Disk"
	WinterUITheme.style_button(save_btn)
	save_btn.pressed.connect(func() -> void:
		var ok: bool = GameState.save_to_disk()
		if save_status_label:
			save_status_label.text = "Saved to user://harvester_save.json" if ok else "Save failed"
	)
	save_row.add_child(save_btn)

	var export_btn := Button.new()
	export_btn.text = "Export Code"
	WinterUITheme.style_button(export_btn)
	export_btn.pressed.connect(func() -> void:
		if backup_input:
			backup_input.text = GameState.export_backup_code()
		if save_status_label:
			save_status_label.text = "Backup code generated below."
	)
	save_row.add_child(export_btn)

	var import_btn := Button.new()
	import_btn.text = "Import Code"
	WinterUITheme.style_button(import_btn)
	import_btn.pressed.connect(func() -> void:
		var ok: bool = GameState.import_backup_code(backup_input.text if backup_input else "")
		if save_status_label:
			save_status_label.text = "Backup imported!" if ok else "Invalid backup code."
	)
	save_row.add_child(import_btn)

	backup_input = LineEdit.new()
	backup_input.placeholder_text = "Paste backup code here or click Export Code..."
	vbox.add_child(backup_input)

	save_status_label = Label.new()
	save_status_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	save_status_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(save_status_label)

	# LAN Co-op
	var net_hdr := Label.new()
	net_hdr.text = "LAN CO-OP (ENet Port 7000)"
	net_hdr.add_theme_color_override("font_color", WinterUITheme.BORDER_GOLD)
	vbox.add_child(net_hdr)

	var net_row := HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 8)
	vbox.add_child(net_row)

	var ip_edit := LineEdit.new()
	ip_edit.text = "127.0.0.1"
	ip_edit.custom_minimum_size = Vector2(150, 0)
	net_row.add_child(ip_edit)

	var host_btn := Button.new()
	host_btn.text = "Host Co-op"
	WinterUITheme.style_button(host_btn, Color(0.14, 0.28, 0.22, 1.0), WinterUITheme.ACCENT_GREEN)
	host_btn.pressed.connect(func() -> void:
		var nm: Node = host_hud.get_node_or_null("/root/NetworkManager")
		if nm:
			nm.host(7000)
			refresh_menu_modal()
	)
	net_row.add_child(host_btn)

	var join_btn := Button.new()
	join_btn.text = "Join IP"
	WinterUITheme.style_button(join_btn)
	join_btn.pressed.connect(func() -> void:
		var nm: Node = host_hud.get_node_or_null("/root/NetworkManager")
		if nm:
			nm.join(ip_edit.text, 7000)
			refresh_menu_modal()
	)
	net_row.add_child(join_btn)

	var leave_btn := Button.new()
	leave_btn.text = "Disconnect"
	WinterUITheme.style_button(leave_btn, Color(0.26, 0.12, 0.14, 1.0), WinterUITheme.ACCENT_RED)
	leave_btn.pressed.connect(func() -> void:
		var nm: Node = host_hud.get_node_or_null("/root/NetworkManager")
		if nm:
			nm.leave()
			refresh_menu_modal()
	)
	net_row.add_child(leave_btn)

	coop_status_label = Label.new()
	coop_status_label.text = "Status: Offline"
	coop_status_label.add_theme_color_override("font_color", WinterUITheme.TEXT_MUTED)
	vbox.add_child(coop_status_label)


func refresh_menu_modal() -> void:
	var nm: Node = host_hud.get_node_or_null("/root/NetworkManager")
	if coop_status_label and nm:
		coop_status_label.text = "Status: %s" % str(nm.status_message)
	if menu_panel and menu_panel.visible:
		var close_b: Button = menu_panel.find_child("MenuCloseBtn", true, false) as Button
		if close_b:
			close_b.call_deferred("grab_focus")
