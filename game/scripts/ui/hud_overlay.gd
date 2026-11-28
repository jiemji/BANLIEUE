## Bandeau supérieur et panneau latéral d'exploration, 100 % pilotés par les données du scénario actif.
extends Control

signal squad_regroup_requested
signal squad_split_2_1_requested
signal squad_split_1_1_1_requested
signal group_switch_requested(group_id: int)
signal group_order_cycle_requested(group_id: int)
signal location_travel_requested(location_id: String)
signal zoom_level_requested(level: int)
signal zoom_out_requested
signal twilight_requested
signal radio_zapped(station_idx: int)
signal restart_slice_requested
signal menu_requested
signal character_sheet_requested

var _top_bar: PanelContainer = null
var _side_panel: PanelContainer = null
var _lbl_loc: Label = null
var _lbl_phase: Label = null
var _lbl_stats: Label = null
var _btn_mute: Button = null
var _crumb_btns: Array[Button] = []
var _btn_zoom_out: Button = null
var _lbl_squad_head: Label = null
var _lbl_map_header: Label = null
var _btn_city_map: Button = null
var _btn_regroup: Button = null

var _groups_box: VBoxContainer = null
var _locations_box: VBoxContainer = null
var _btn_twilight: Button = null
var _radio_box: VBoxContainer = null
var _lbl_radio_title: Label = null
var _btn_zap: Button = null
var _lbl_radio_text: Label = null
var _lbl_journal_head: Label = null
var _lbl_clues: Label = null

var _radio_line_idx: int = 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	GameState.state_changed.connect(refresh)
	GameState.phase_changed.connect(_on_phase_changed)
	SettingsManager.settings_changed.connect(_sync_mute_button)
	_sync_mute_button()
	refresh()

func _exit_tree() -> void:
	if GameState != null:
		if GameState.state_changed.is_connected(refresh):
			GameState.state_changed.disconnect(refresh)
		if GameState.phase_changed.is_connected(_on_phase_changed):
			GameState.phase_changed.disconnect(_on_phase_changed)
	if SettingsManager != null and SettingsManager.settings_changed.is_connected(_sync_mute_button):
		SettingsManager.settings_changed.disconnect(_sync_mute_button)

func _on_phase_changed(_p: String) -> void:
	refresh()

func _make_panel_style(bg: Color, border: Color, border_w: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(8)
	return sb

func _build_ui() -> void:
	# 1. Bandeau supérieur
	_top_bar = PanelContainer.new()
	_top_bar.position = Vector2(10, 6)
	_top_bar.size = Vector2(1260, 44)
	_top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.08, 0.10, 0.94), Color(0.85, 0.17, 0.17)))
	add_child(_top_bar)

	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 8)
	_top_bar.add_child(top_hbox)

	var crumb_defaults: Array[String] = ["N1", "N2", "N3", "Intérieur"]
	_crumb_btns.clear()
	for idx in range(crumb_defaults.size()):
		var b_cr: Button = Button.new()
		b_cr.text = crumb_defaults[idx]
		b_cr.add_theme_font_size_override("font_size", 11)
		var lvl_cap: int = idx + 1
		b_cr.pressed.connect(func() -> void: zoom_level_requested.emit(lvl_cap))
		top_hbox.add_child(b_cr)
		_crumb_btns.append(b_cr)

	_btn_zoom_out = Button.new()
	_btn_zoom_out.text = "▲"
	_btn_zoom_out.tooltip_text = "Dézoomer d'un niveau (Backspace)"
	_btn_zoom_out.add_theme_font_size_override("font_size", 11)
	_btn_zoom_out.pressed.connect(func() -> void: zoom_out_requested.emit())
	top_hbox.add_child(_btn_zoom_out)

	_lbl_loc = Label.new()
	_lbl_loc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_loc.clip_text = true
	_lbl_loc.add_theme_font_size_override("font_size", 13)
	_lbl_loc.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	top_hbox.add_child(_lbl_loc)

	_lbl_phase = Label.new()
	_lbl_phase.add_theme_font_size_override("font_size", 14)
	_lbl_phase.add_theme_color_override("font_color", Color(0.95, 0.55, 0.16))
	top_hbox.add_child(_lbl_phase)

	_lbl_stats = Label.new()
	_lbl_stats.add_theme_font_size_override("font_size", 13)
	_lbl_stats.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92))
	top_hbox.add_child(_lbl_stats)

	var btn_sheets: Button = Button.new()
	btn_sheets.text = "Fiches [F]"
	btn_sheets.tooltip_text = "Carnet de Bande / Fiches PJ (F)"
	btn_sheets.pressed.connect(func() -> void: character_sheet_requested.emit())
	top_hbox.add_child(btn_sheets)

	_btn_mute = Button.new()
	_btn_mute.text = "Son: ON"
	_btn_mute.pressed.connect(_on_mute_pressed)
	top_hbox.add_child(_btn_mute)

	var btn_menu: Button = Button.new()
	btn_menu.text = "Menu"
	btn_menu.tooltip_text = "Menu Principal / Pause (Échap)"
	btn_menu.pressed.connect(func() -> void: menu_requested.emit())
	top_hbox.add_child(btn_menu)

	# 2. Panneau latéral droit (Bande / Lieux / Radio FM / Pistes)
	_side_panel = PanelContainer.new()
	_side_panel.position = Vector2(918, 56)
	_side_panel.size = Vector2(352, 656)
	_side_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.09, 0.11, 0.93), Color(0.22, 0.23, 0.27)))
	add_child(_side_panel)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side_panel.add_child(scroll)

	var side_vbox: VBoxContainer = VBoxContainer.new()
	side_vbox.custom_minimum_size = Vector2(326, 0)
	side_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(side_vbox)

	# -- Bande modulable
	_lbl_squad_head = Label.new()
	_lbl_squad_head.text = "BANDE MODULABLE (Touches 1–6)"
	_lbl_squad_head.add_theme_font_size_override("font_size", 13)
	_lbl_squad_head.add_theme_color_override("font_color", Color(0.95, 0.55, 0.16))
	side_vbox.add_child(_lbl_squad_head)

	var split_row: HBoxContainer = HBoxContainer.new()
	split_row.add_theme_constant_override("separation", 4)
	side_vbox.add_child(split_row)

	_btn_regroup = Button.new()
	_btn_regroup.text = "Soudés"
	_btn_regroup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_regroup.pressed.connect(func() -> void: squad_regroup_requested.emit())
	split_row.add_child(_btn_regroup)

	var b_21: Button = Button.new()
	b_21.text = "2 + 1"
	b_21.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_21.pressed.connect(func() -> void: squad_split_2_1_requested.emit())
	split_row.add_child(b_21)

	var b_111: Button = Button.new()
	b_111.text = "Éclatés"
	b_111.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_111.pressed.connect(func() -> void: squad_split_1_1_1_requested.emit())
	split_row.add_child(b_111)

	_groups_box = VBoxContainer.new()
	_groups_box.add_theme_constant_override("separation", 4)
	side_vbox.add_child(_groups_box)

	side_vbox.add_child(HSeparator.new())

	# -- Atlas & Ville active
	_lbl_map_header = Label.new()
	_lbl_map_header.text = "ATLAS & QUARTIERS"
	_lbl_map_header.add_theme_font_size_override("font_size", 13)
	_lbl_map_header.add_theme_color_override("font_color", Color(0.95, 0.55, 0.16))
	side_vbox.add_child(_lbl_map_header)

	_btn_city_map = Button.new()
	_btn_city_map.text = "Plan de ville (N3) [M]"
	_btn_city_map.pressed.connect(func() -> void: zoom_level_requested.emit(3))
	side_vbox.add_child(_btn_city_map)

	_locations_box = VBoxContainer.new()
	_locations_box.add_theme_constant_override("separation", 3)
	side_vbox.add_child(_locations_box)

	_btn_twilight = Button.new()
	_btn_twilight.text = "Passer au Crépuscule"
	_btn_twilight.pressed.connect(func() -> void: twilight_requested.emit())
	side_vbox.add_child(_btn_twilight)

	side_vbox.add_child(HSeparator.new())

	# -- Radio FM (masquable via theme.json["features"]["show_radio_widget"])
	_radio_box = VBoxContainer.new()
	_radio_box.add_theme_constant_override("separation", 6)
	side_vbox.add_child(_radio_box)

	var radio_head: HBoxContainer = HBoxContainer.new()
	_radio_box.add_child(radio_head)

	_lbl_radio_title = Label.new()
	_lbl_radio_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_radio_title.add_theme_font_size_override("font_size", 12)
	_lbl_radio_title.add_theme_color_override("font_color", Color(0.32, 0.68, 0.95))
	radio_head.add_child(_lbl_radio_title)

	_btn_zap = Button.new()
	_btn_zap.text = "Zapper FM"
	_btn_zap.pressed.connect(_on_zap_pressed)
	radio_head.add_child(_btn_zap)

	_lbl_radio_text = Label.new()
	_lbl_radio_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_radio_text.add_theme_font_size_override("font_size", 11)
	_lbl_radio_text.add_theme_color_override("font_color", Color(0.82, 0.85, 0.88))
	_radio_box.add_child(_lbl_radio_text)

	_radio_box.add_child(HSeparator.new())

	# -- Pistes & Journal
	_lbl_journal_head = Label.new()
	_lbl_journal_head.text = "PISTES & CARNET DE RUE"
	_lbl_journal_head.add_theme_font_size_override("font_size", 12)
	_lbl_journal_head.add_theme_color_override("font_color", Color(0.95, 0.55, 0.16))
	side_vbox.add_child(_lbl_journal_head)

	_lbl_clues = Label.new()
	_lbl_clues.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_clues.add_theme_font_size_override("font_size", 11)
	_lbl_clues.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78))
	side_vbox.add_child(_lbl_clues)

## Met à jour le libellé du bouton Son selon l'état global SettingsManager.muted.
func _sync_mute_button() -> void:
	if _btn_mute != null:
		_btn_mute.text = "Son: OFF" if SettingsManager.muted else "Son: ON"

func _on_mute_pressed() -> void:
	AudioRadio.toggle_mute()
	_sync_mute_button()

func _on_zap_pressed() -> void:
	var idx: int = GameState.cycle_station()
	_radio_line_idx = (_radio_line_idx + 1) % 2
	AudioRadio.play_radio_zap()
	radio_zapped.emit(idx)
	refresh()

func refresh() -> void:
	if _lbl_loc == null:
		return
	var col_bg_top: Color = DataLoader.get_theme_color("bg_panel", Color(0.08, 0.08, 0.10, 0.94))
	var col_border_top: Color = DataLoader.get_theme_color("border_primary", Color(0.85, 0.17, 0.17))
	var col_bg_side: Color = DataLoader.get_theme_color("bg_side", Color(0.09, 0.09, 0.11, 0.93))
	var col_border_side: Color = DataLoader.get_theme_color("border_secondary", Color(0.22, 0.23, 0.27))
	var col_accent: Color = DataLoader.get_theme_color("accent_primary", Color(0.95, 0.55, 0.16))
	var col_accent2: Color = DataLoader.get_theme_color("accent_secondary", Color(0.32, 0.68, 0.95))
	if _top_bar != null:
		_top_bar.add_theme_stylebox_override("panel", _make_panel_style(col_bg_top, col_border_top))
	if _side_panel != null:
		_side_panel.add_theme_stylebox_override("panel", _make_panel_style(col_bg_side, col_border_side))
	if _lbl_squad_head != null:
		_lbl_squad_head.text = DataLoader.get_ui_string("squad_header", "BANDE MODULABLE (Touches 1–6)")
		_lbl_squad_head.add_theme_color_override("font_color", col_accent)
	if _lbl_journal_head != null:
		_lbl_journal_head.text = DataLoader.get_ui_string("journal_header", "PISTES & CARNET DE RUE")
		_lbl_journal_head.add_theme_color_override("font_color", col_accent)
	if _lbl_phase != null:
		_lbl_phase.add_theme_color_override("font_color", col_accent)
	if _lbl_radio_title != null:
		_lbl_radio_title.add_theme_color_override("font_color", col_accent2)
	if _btn_zap != null:
		_btn_zap.text = DataLoader.get_ui_string("radio_zap_button", "Zapper FM")
	if _lbl_map_header != null:
		_lbl_map_header.add_theme_color_override("font_color", col_accent)

	var loc_id: String = GameState.get_active_location_id()
	var loc: Dictionary = DataLoader.get_location(loc_id)
	var reg: Dictionary = DataLoader.get_region(GameState.current_region_id)
	var dept: Dictionary = DataLoader.get_department(GameState.current_department_id)
	var city: Dictionary = DataLoader.get_city(GameState.current_city_id)

	var reg_short: String = str(reg.get("short_name", str(reg.get("name", "N1")).split(" ")[0]))
	var dept_short: String = str(dept.get("short_name", str(dept.get("code", "N2"))))
	var city_short: String = str(city.get("short_name", str(city.get("name", "Ville")).split(" ")[0]))
	var city_full: String = str(city.get("name", city_short))

	var interior_lbl: String = DataLoader.get_ui_string("interior_crumb_label", "Intérieur")
	var dyn_crumbs: Array[String] = [reg_short, dept_short, city_short, interior_lbl]
	var map_lvls: Array[int] = DataLoader.get_map_levels()
	var min_lvl: int = DataLoader.get_min_map_level()
	var zl: int = GameState.current_zoom_level
	for i in range(_crumb_btns.size()):
		var b_cr: Button = _crumb_btns[i]
		b_cr.visible = map_lvls.has(i + 1)
		b_cr.text = dyn_crumbs[i]
		var is_here: bool = (i + 1 == zl)
		b_cr.disabled = is_here
		b_cr.modulate = Color(1.0, 0.72, 0.32) if is_here else Color.WHITE

	if _btn_zoom_out != null:
		_btn_zoom_out.visible = map_lvls.size() > 1
		_btn_zoom_out.disabled = (zl <= min_lvl)
	if _lbl_map_header != null:
		_lbl_map_header.text = "ATLAS & %s" % city_full.to_upper()
	if _btn_city_map != null:
		_btn_city_map.visible = map_lvls.has(3)
		_btn_city_map.text = "Revenir à l'intérieur (N4) [M]" if zl < 4 else ("Plan de %s (N3) [M]" % city_short)
	if _btn_regroup != null:
		_btn_regroup.text = "%d Soudés" % GameState.squad_members.size()

	if zl == 1:
		_lbl_loc.text = " N1 · %s" % str(reg.get("name", reg_short))
	elif zl == 2:
		_lbl_loc.text = " N2 · %s" % str(dept.get("name", dept_short))
	elif zl == 3:
		_lbl_loc.text = " N3 · %s" % city_full
	else:
		var gw: int = int(loc.get("grid_w", 8))
		var gh: int = int(loc.get("grid_h", 8))
		var rmode: String = "BD" if str(loc.get("render_mode", "backdrop")) == "backdrop" else "Modulaire"
		_lbl_loc.text = " %s (%dx%d · %s)" % [str(loc.get("name", loc_id)), gw, gh, rmode]

	var phase_label: String = "JOUR"
	if GameState.phase == "twilight":
		phase_label = "CRÉPUSCULE"
	elif GameState.phase == "night":
		phase_label = "NUIT"
	_lbl_phase.text = "[%s · %s]" % [phase_label, GameState.format_clock()]

	if not DataLoader.resources_catalog.is_empty():
		var stat_parts: Array[String] = []
		for rdef in DataLoader.resources_catalog:
			if not bool(rdef.get("show_in_hud", true)):
				continue
			var rid: String = str(rdef.get("id", ""))
			if rid == "":
				continue
			var rval: int = GameState.get_resource(rid, int(rdef.get("default", 0)))
			var sfx: String = str(rdef.get("suffix", ""))
			var rlbl: String = str(rdef.get("label", rid.capitalize()))
			if sfx != "":
				stat_parts.append("%d %s" % [rval, sfx])
			else:
				stat_parts.append("%s: %d" % [rlbl, rval])
		if bool(DataLoader.get_theme_flag("show_aura_in_hud", true)):
			var aura_lbl_dyn: String = DataLoader.get_ui_string("resource_aura_label", "Aura")
			stat_parts.append("%s: %d" % [aura_lbl_dyn, GameState.get_total_aura()])
		_lbl_stats.text = "  |  ".join(stat_parts)
	else:
		var cur_sfx: String = DataLoader.get_ui_string("resource_currency_suffix", "F")
		var fav_lbl: String = DataLoader.get_ui_string("resource_favors_label", "Faveurs")
		var aura_lbl: String = DataLoader.get_ui_string("resource_aura_label", "Aura")
		var not_lbl: String = DataLoader.get_ui_string("resource_notoriety_label", "Notoriété")
		_lbl_stats.text = "%d %s  |  %s: %d  |  %s: %d  |  %s: %d" % [
			GameState.francs, cur_sfx, fav_lbl, GameState.faveurs, aura_lbl, GameState.get_total_aura(), not_lbl, GameState.notoriete
		]

	# Rafraîchir groupes
	for c in _groups_box.get_children():
		c.queue_free()

	var gids: Array[int] = GameState.get_present_group_ids()
	for gid in gids:
		var members: Array[String] = GameState.get_group_members(gid)
		if members.is_empty():
			continue
		var is_act: bool = (gid == GameState.active_group_id)
		var first_st: Dictionary = GameState.get_member_state(members[0])
		var g_loc_id: String = str(first_st.get("location_id", loc_id))
		var g_loc: String = str(DataLoader.get_location(g_loc_id).get("name", g_loc_id))
		var g_order: String = str(first_st.get("order_label", "Guetter"))

		var card: VBoxContainer = VBoxContainer.new()
		var row: HBoxContainer = HBoxContainer.new()
		card.add_child(row)

		var btn_g: Button = Button.new()
		btn_g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var names_arr: Array[String] = []
		for cid in members:
			var cdef: Dictionary = DataLoader.get_character(cid)
			var st: Dictionary = GameState.get_member_state(cid)
			var m_val: int = int(st.get("moral", 60))
			var tag_stress: String = " [STRESS!]" if bool(st.get("stress_active", false)) else ""
			names_arr.append("%s (%d%s)" % [str(cdef.get("name", cid)).split(" ")[0], m_val, tag_stress])

		btn_g.text = ("%s Groupe %d : %s" % ["►" if is_act else " ", gid + 1, ", ".join(names_arr)])
		btn_g.clip_text = true
		btn_g.tooltip_text = btn_g.text
		var gid_capture: int = gid
		btn_g.pressed.connect(func() -> void: group_switch_requested.emit(gid_capture))
		row.add_child(btn_g)

		if not is_act:
			var btn_ord: Button = Button.new()
			btn_ord.text = g_order
			btn_ord.pressed.connect(func() -> void: group_order_cycle_requested.emit(gid_capture))
			row.add_child(btn_ord)

		var sub_loc: Label = Label.new()
		sub_loc.text = "   @ " + g_loc
		sub_loc.add_theme_font_size_override("font_size", 11)
		sub_loc.add_theme_color_override("font_color", Color(0.68, 0.72, 0.78))
		card.add_child(sub_loc)
		_groups_box.add_child(card)

	# Rafraîchir carte des lieux de la ville active (ou tous les lieux connus du scénario)
	for c in _locations_box.get_children():
		c.queue_free()

	var city_loc_ids: Array[String] = []
	var city_ch_v: Variant = city.get("children", [])
	if city_ch_v is Array and not (city_ch_v as Array).is_empty():
		var playable_map: Dictionary = {}
		for bc_v in (city_ch_v as Array):
			if bc_v is Dictionary:
				var bcd: Dictionary = bc_v as Dictionary
				var bid: String = str(bcd.get("id", ""))
				if bid != "" and GameState.is_node_playable(bcd):
					playable_map[bid] = bcd
		var ord_v: Variant = city.get("locations_order", [])
		if ord_v is Array:
			for ov in (ord_v as Array):
				var olid: String = str(ov)
				if playable_map.has(olid):
					city_loc_ids.append(olid)
		for pk in playable_map.keys():
			var pks: String = str(pk)
			if not city_loc_ids.has(pks):
				city_loc_ids.append(pks)
	else:
		for lid_all in DataLoader.location_order:
			city_loc_ids.append(lid_all)

	for lid in city_loc_ids:
		var ldef: Dictionary = DataLoader.get_location(lid)
		var here_tags: Array[String] = []
		for gid in gids:
			var gm: Array[String] = GameState.get_group_members(gid)
			if not gm.is_empty():
				var st_g: Dictionary = GameState.get_member_state(gm[0])
				if str(st_g.get("location_id", "")) == lid:
					here_tags.append("G%d" % (gid + 1))

		var b_loc: Button = Button.new()
		var mark_here: String = (" [" + ",".join(here_tags) + "]") if not here_tags.is_empty() else ""
		var done_mark: String = " ✓" if GameState.is_location_completed(lid, ldef) else ""
		b_loc.text = "%s%s%s" % [str(ldef.get("name", lid)), mark_here, done_mark]
		b_loc.clip_text = true
		b_loc.tooltip_text = b_loc.text
		b_loc.disabled = (lid == loc_id)
		var lid_cap: String = lid
		b_loc.pressed.connect(func() -> void: location_travel_requested.emit(lid_cap))
		_locations_box.add_child(b_loc)

	var pt_v: Variant = DataLoader.scenario_manifest.get("phase_transitions", {})
	if pt_v is Dictionary:
		_btn_twilight.text = str((pt_v as Dictionary).get("twilight_button_label", "Passer au Crépuscule"))
	_btn_twilight.visible = (GameState.phase == "day")

	# Radio FM
	var show_radio: bool = DataLoader.get_theme_flag("show_radio_widget", true) and not DataLoader.radio_stations.is_empty()
	if _radio_box != null:
		_radio_box.visible = show_radio
	if show_radio:
		var st_idx: int = GameState.current_station_idx % DataLoader.radio_stations.size()
		var st_dict: Dictionary = DataLoader.radio_stations[st_idx]
		_lbl_radio_title.text = "FM : %s — %s" % [str(st_dict.get("freq", "")), str(st_dict.get("name", ""))]
		var lines_key: String = "night_lines" if GameState.phase == "night" else "day_lines"
		var lines_var: Variant = st_dict.get(lines_key, [])
		if lines_var is Array and not (lines_var as Array).is_empty():
			var arr: Array = lines_var as Array
			_lbl_radio_text.text = str(arr[_radio_line_idx % arr.size()])
		else:
			_lbl_radio_text.text = "[Grésillements...]"

	# Pistes
	var out_lines: Array[String] = []
	for clue in GameState.clues:
		out_lines.append("• " + clue)
	if out_lines.is_empty():
		var st_cfg_v: Variant = DataLoader.scenario_manifest.get("start_state", {})
		var def_hint: String = "Explore les alentours."
		if st_cfg_v is Dictionary:
			def_hint = str((st_cfg_v as Dictionary).get("initial_hint", def_hint))
		out_lines.append("• " + def_hint)
	_lbl_clues.text = "\n".join(out_lines)
