## HUD Tactique Isométrique « Frise Haute + Fiche Actif / Minutes / Fiche Survolé + Alerte Charge 10 s » (1280×720).
extends Control

signal targeting_state_changed(target_kind: String, valid_ids: Array, action_id: String)
signal frise_actor_hovered(kind: String, entity_id: String)

const UiThemeFactoryScript: GDScript = preload("res://scripts/ui/ui_theme_factory.gd")
const FRISE_CARD_W: float = 76.0
const FRISE_CARD_H: float = 84.0
const FRISE_BUCKET_H: float = 104.0
const FRISE_EMPTY_W: float = 38.0
const FRISE_RAIL_SEP: float = 7.0

var input_blocked: bool = false

var _timeline: Node = null

# Zone 1 : Frise Chronologique en haut (cartes rectangulaires verticales)
var _top_panel: PanelContainer = null
var _lbl_header: Label = null
var _lbl_crs: Label = null
var _lbl_escape: Label = null
var _lbl_shield: Label = null
var _rail_hbox: HBoxContainer = null
var _frise_cards: Array[Control] = []

# Zone 2 : Fiche Personnage Actif bas-gauche (PJ ou PNJ)
var _active_sheet_panel: PanelContainer = null
var _active_sheet_style: StyleBoxFlat = null
var _active_sheet_vbox: VBoxContainer = null
var _actions_box: GridContainer = null

# Zone 3 : Minutes du Combat bas-centre
var _minutes_panel: PanelContainer = null
var _lbl_minutes_status: Label = null
var _bark_panel_style: StyleBoxFlat = null
var _lbl_bark: Label = null
var _minutes_scroll: ScrollContainer = null
var _lbl_log: Label = null
var _btn_step: Button = null
var _btn_cancel_target: Button = null

# Zone 4 : Fiche Personnage Survolé bas-droite (même format que la fiche active)
var _hover_panel: PanelContainer = null
var _hover_sheet_style: StyleBoxFlat = null
var _hover_sheet_vbox: VBoxContainer = null

# Zone 5 : Bandeau d'alerte Charge PNJ 10 s (centré haut du plateau, n'obstrue pas les pions)
var _charge_alert_panel: PanelContainer = null
var _lbl_charge_title: Label = null
var _lbl_charge_timer: Label = null
var _bar_charge_timer: ProgressBar = null
var _charge_btns_hbox: HBoxContainer = null

# État de ciblage sur pion & survol
var _pending_kind: String = "" # "" | "action" | "interrupt" | "restrain"
var _pending_id: String = ""
var _pending_target_kind: String = ""
var _pending_valid_targets: Array[String] = []
var _hovered_kind: String = ""
var _hovered_id: String = ""
var _current_action_ids: Array[String] = []
var _bark_override_text: String = ""
var _last_rendered_charge_key: String = ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	if get_tree().current_scene == self:
		UiThemeFactoryScript.apply_to_control(self)
		visible = true
	else:
		visible = false

## Lie ce panneau à l'instance TensionTimeline active.
func bind_timeline(tl: Node) -> void:
	_timeline = tl
	_timeline.timeline_updated.connect(refresh)
	_timeline.encounter_finished.connect(_on_encounter_finished)
	if _timeline.has_signal("combat_feedback_emitted"):
		_timeline.combat_feedback_emitted.connect(_on_combat_feedback)
	if _timeline.has_signal("charge_window_started"):
		_timeline.charge_window_started.connect(_on_charge_window_started)
	if _timeline.has_signal("charge_window_ticked"):
		_timeline.charge_window_ticked.connect(_on_charge_window_ticked)
	if _timeline.has_signal("charge_window_ended"):
		_timeline.charge_window_ended.connect(_on_charge_window_ended)

func _unhandled_input(event: InputEvent) -> void:
	if not visible or input_blocked or _timeline == null or not bool(_timeline.get("active")):
		return
	if event.is_echo():
		return
	var is_waiting: bool = bool(_timeline.get("awaiting_step"))
	var is_charge_win: bool = bool(_timeline.call("is_charge_window_active"))
	if event.is_action_pressed(&"combat_step"):
		if is_waiting and not is_charge_win and _pending_kind == "":
			_timeline.call("step_next_beat")
			get_viewport().set_input_as_handled()
		return
	if not is_waiting and not is_charge_win:
		for idx in range(1, 10):
			if event.is_action_pressed(StringName("combat_action_%d" % idx)):
				var act_idx: int = idx - 1
				if act_idx < _current_action_ids.size():
					select_action(_current_action_ids[act_idx])
					get_viewport().set_input_as_handled()
				return

func _build_ui() -> void:
	# 1. FRISE CHRONOLOGIQUE EN HAUT (x=10..1270, y=8..126)
	_top_panel = PanelContainer.new()
	_top_panel.position = Vector2(10, 8)
	_top_panel.size = Vector2(1260, 118)
	_top_panel.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.06, 0.08, 0.92), Color(0.95, 0.55, 0.16), 2, 6))
	add_child(_top_panel)

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 10)
	_top_panel.add_child(top_h)

	var status_col: VBoxContainer = VBoxContainer.new()
	status_col.custom_minimum_size = Vector2(158, 0)
	status_col.add_theme_constant_override("separation", 3)
	top_h.add_child(status_col)

	_lbl_header = Label.new()
	_lbl_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_header.add_theme_font_size_override("font_size", 12)
	_lbl_header.add_theme_color_override("font_color", Color(0.96, 0.58, 0.18))
	status_col.add_child(_lbl_header)

	_lbl_crs = Label.new()
	_lbl_crs.add_theme_font_size_override("font_size", 12)
	_lbl_crs.add_theme_color_override("font_color", Color(0.38, 0.72, 0.98))
	status_col.add_child(_lbl_crs)

	_lbl_escape = Label.new()
	_lbl_escape.add_theme_font_size_override("font_size", 11)
	_lbl_escape.add_theme_color_override("font_color", Color(0.96, 0.84, 0.34))
	status_col.add_child(_lbl_escape)

	_lbl_shield = Label.new()
	_lbl_shield.add_theme_font_size_override("font_size", 11)
	_lbl_shield.add_theme_color_override("font_color", Color(0.55, 0.88, 0.62))
	status_col.add_child(_lbl_shield)

	var rail_scroll: ScrollContainer = ScrollContainer.new()
	rail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	rail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	top_h.add_child(rail_scroll)

	_rail_hbox = HBoxContainer.new()
	_rail_hbox.add_theme_constant_override("separation", 7)
	rail_scroll.add_child(_rail_hbox)

	# 2. FICHE PERSONNAGE ACTIF BAS-GAUCHE (x=10..404, y=478..712)
	_active_sheet_panel = PanelContainer.new()
	_active_sheet_panel.position = Vector2(10, 478)
	_active_sheet_panel.size = Vector2(394, 234)
	_active_sheet_style = _make_box(Color(0.06, 0.07, 0.09, 0.96), Color(0.95, 0.55, 0.16), 2, 8)
	_active_sheet_panel.add_theme_stylebox_override("panel", _active_sheet_style)
	add_child(_active_sheet_panel)

	_active_sheet_vbox = VBoxContainer.new()
	_active_sheet_vbox.add_theme_constant_override("separation", 5)
	_active_sheet_panel.add_child(_active_sheet_vbox)

	# 3. MINUTES DU COMBAT BAS-CENTRE (x=412..868, y=478..712)
	_minutes_panel = PanelContainer.new()
	_minutes_panel.position = Vector2(412, 478)
	_minutes_panel.size = Vector2(456, 234)
	_minutes_panel.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.06, 0.08, 0.95), Color(0.42, 0.44, 0.50), 2, 8))
	add_child(_minutes_panel)

	var min_v: VBoxContainer = VBoxContainer.new()
	min_v.add_theme_constant_override("separation", 5)
	_minutes_panel.add_child(min_v)

	var min_head: HBoxContainer = HBoxContainer.new()
	min_head.add_theme_constant_override("separation", 8)
	min_v.add_child(min_head)

	var l_min_t: Label = Label.new()
	l_min_t.text = "MINUTES DU COMBAT"
	l_min_t.add_theme_font_size_override("font_size", 11)
	l_min_t.add_theme_color_override("font_color", Color(0.95, 0.55, 0.16))
	min_head.add_child(l_min_t)

	_lbl_minutes_status = Label.new()
	_lbl_minutes_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_minutes_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_minutes_status.add_theme_font_size_override("font_size", 11)
	_lbl_minutes_status.add_theme_color_override("font_color", Color(0.76, 0.80, 0.88))
	min_head.add_child(_lbl_minutes_status)

	var bark_panel: PanelContainer = PanelContainer.new()
	_bark_panel_style = _make_box(Color(0.10, 0.09, 0.12, 0.96), Color(0.86, 0.22, 0.22), 1, 5)
	bark_panel.add_theme_stylebox_override("panel", _bark_panel_style)
	min_v.add_child(bark_panel)

	_lbl_bark = Label.new()
	_lbl_bark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_bark.custom_minimum_size = Vector2(0, 32)
	_lbl_bark.add_theme_font_size_override("font_size", 12)
	_lbl_bark.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
	bark_panel.add_child(_lbl_bark)

	_minutes_scroll = ScrollContainer.new()
	_minutes_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_minutes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	min_v.add_child(_minutes_scroll)

	_lbl_log = Label.new()
	_lbl_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_log.add_theme_font_size_override("font_size", 11)
	_lbl_log.add_theme_color_override("font_color", Color(0.86, 0.85, 0.80))
	_minutes_scroll.add_child(_lbl_log)

	var min_foot: HBoxContainer = HBoxContainer.new()
	min_foot.add_theme_constant_override("separation", 6)
	min_v.add_child(min_foot)

	_btn_step = Button.new()
	_btn_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_step.custom_minimum_size = Vector2(0, 28)
	_btn_step.focus_mode = Control.FOCUS_NONE
	_btn_step.add_theme_font_size_override("font_size", 12)
	_btn_step.pressed.connect(func() -> void:
		if _timeline != null and bool(_timeline.get("awaiting_step")) and _pending_kind == "":
			_timeline.call("step_next_beat")
	)
	min_foot.add_child(_btn_step)

	_btn_cancel_target = Button.new()
	_btn_cancel_target.text = "✕ Annuler cible"
	_btn_cancel_target.custom_minimum_size = Vector2(126, 28)
	_btn_cancel_target.focus_mode = Control.FOCUS_NONE
	_btn_cancel_target.visible = false
	_btn_cancel_target.add_theme_font_size_override("font_size", 11)
	_btn_cancel_target.add_theme_stylebox_override("normal", _make_box(Color(0.32, 0.11, 0.12), Color(0.95, 0.34, 0.32), 1, 4))
	_btn_cancel_target.pressed.connect(cancel_targeting)
	min_foot.add_child(_btn_cancel_target)

	# 4. FICHE PERSONNAGE SURVOLÉ BAS-DROITE (x=876..1270, y=478..712 — même gabarit que gauche)
	_hover_panel = PanelContainer.new()
	_hover_panel.position = Vector2(876, 478)
	_hover_panel.size = Vector2(394, 234)
	_hover_panel.visible = false
	_hover_sheet_style = _make_box(Color(0.06, 0.07, 0.09, 0.96), Color(0.88, 0.86, 0.78), 2, 8)
	_hover_panel.add_theme_stylebox_override("panel", _hover_sheet_style)
	add_child(_hover_panel)

	_hover_sheet_vbox = VBoxContainer.new()
	_hover_sheet_vbox.add_theme_constant_override("separation", 5)
	_hover_panel.add_child(_hover_sheet_vbox)

	# 5. BANDEAU D'ALERTE CHARGE PNJ 10 s (x=230..1050, y=130..204 — dégage les pions dès y=214)
	_charge_alert_panel = PanelContainer.new()
	_charge_alert_panel.position = Vector2(230, 130)
	_charge_alert_panel.size = Vector2(820, 74)
	_charge_alert_panel.visible = false
	_charge_alert_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_charge_alert_panel.add_theme_stylebox_override("panel", _make_box(Color(0.20, 0.04, 0.05, 0.96), Color(1.0, 0.28, 0.24), 2, 6))
	add_child(_charge_alert_panel)

	var ch_v: VBoxContainer = VBoxContainer.new()
	ch_v.add_theme_constant_override("separation", 4)
	_charge_alert_panel.add_child(ch_v)

	var ch_head: HBoxContainer = HBoxContainer.new()
	ch_head.add_theme_constant_override("separation", 8)
	ch_v.add_child(ch_head)

	_lbl_charge_title = Label.new()
	_lbl_charge_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_charge_title.clip_text = true
	_lbl_charge_title.add_theme_font_size_override("font_size", 12)
	_lbl_charge_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	ch_head.add_child(_lbl_charge_title)

	_lbl_charge_timer = Label.new()
	_lbl_charge_timer.custom_minimum_size = Vector2(72, 0)
	_lbl_charge_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_charge_timer.add_theme_font_size_override("font_size", 13)
	_lbl_charge_timer.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
	ch_head.add_child(_lbl_charge_timer)

	_bar_charge_timer = ProgressBar.new()
	_bar_charge_timer.custom_minimum_size = Vector2(0, 7)
	_bar_charge_timer.show_percentage = false
	_bar_charge_timer.max_value = 10.0
	_bar_charge_timer.value = 10.0
	_bar_charge_timer.modulate = Color(1.0, 0.32, 0.28)
	ch_v.add_child(_bar_charge_timer)

	_charge_btns_hbox = HBoxContainer.new()
	_charge_btns_hbox.add_theme_constant_override("separation", 6)
	ch_v.add_child(_charge_btns_hbox)

## Indique si le joueur est en train de sélectionner une cible PJ ou PNJ sur le plateau isométrique.
func has_pending_targeting() -> bool:
	return _pending_kind != ""

## Annule le mode ciblage en cours et réinitialise la surbrillance sur la grille.
func cancel_targeting() -> void:
	if _pending_kind == "":
		return
	_clear_pending_targeting()
	targeting_state_changed.emit("", [], "")
	refresh()

func _clear_pending_targeting() -> void:
	_pending_kind = ""
	_pending_id = ""
	_pending_target_kind = ""
	_pending_valid_targets.clear()
	if _timeline != null:
		_timeline.set("auto_tick_paused_by_ui", false)

func _start_targeting(pk: String, pid: String, tkind: String) -> void:
	if _timeline == null:
		return
	if _pending_kind == pk and _pending_id == pid:
		cancel_targeting()
		return
	var valid_var: Variant = _timeline.call("get_valid_target_ids_for_action", pid) if pk == "action" else _timeline.call("get_valid_target_ids", tkind)
	var valid_arr: Array[String] = []
	if valid_var is Array:
		for vv in (valid_var as Array):
			valid_arr.append(str(vv))
	if valid_arr.is_empty():
		return
	_pending_kind = pk
	_pending_id = pid
	_pending_target_kind = tkind
	_pending_valid_targets = valid_arr
	targeting_state_changed.emit(tkind, valid_arr, pid if pk == "action" else "")
	refresh()

## Sélectionne une option du tour PJ actif (exécute si sans cible, sinon active le ciblage sur pion).
func select_action(action_id: String) -> void:
	if _timeline == null or not bool(_timeline.get("active")):
		return
	if bool(_timeline.get("awaiting_step")) or bool(_timeline.call("is_charge_window_active")):
		return
	var tkind: String = str(_timeline.call("get_action_target_kind", action_id))
	if tkind == "none":
		_clear_pending_targeting()
		targeting_state_changed.emit("", [], "")
		_timeline.call("execute_player_action", action_id)
	else:
		_start_targeting("action", action_id, tkind)

## Déclenche ou prépare le ciblage d'une Interruption hors-tour.
func select_interruption(char_id: String) -> void:
	if _timeline == null or not bool(_timeline.get("active")) or bool(_timeline.call("is_charge_window_active")):
		return
	var tkind: String = str(_timeline.call("get_interruption_target_kind", char_id))
	if tkind == "none":
		_clear_pending_targeting()
		targeting_state_changed.emit("", [], "")
		_timeline.call("trigger_interruption", char_id)
	else:
		_start_targeting("interrupt", char_id, tkind)

## Prépare le ciblage du pion PJ en Crise d'autonomie à retenir.
func select_restrain() -> void:
	if _timeline == null or not bool(_timeline.get("active")) or bool(_timeline.call("is_charge_window_active")):
		return
	_start_targeting("restrain", "restrain", "ally_crisis")

## Reçoit un clic sur une case vide de la grille isométrique (interactif à portée ou déplacement PM).
func on_stage_cell_clicked(gx: int, gy: int) -> void:
	if input_blocked or _timeline == null or not bool(_timeline.get("active")):
		return
	if _pending_kind != "" or bool(_timeline.get("awaiting_step")) or bool(_timeline.call("is_charge_window_active")):
		return
	var inter_v: Variant = _timeline.call("get_combat_interactable_at", gx, gy)
	if inter_v is Dictionary and not (inter_v as Dictionary).is_empty():
		var prop_id: String = str((inter_v as Dictionary).get("id", ""))
		if prop_id != "":
			var trig_v: Variant = _timeline.call("trigger_combat_interactable", prop_id)
			if trig_v is Dictionary and bool((trig_v as Dictionary).get("executed", false)):
				return
	_timeline.call("move_active_ally_to", gx, gy)

## Reçoit le survol d'un pion depuis le quadrillage isométrique central.
func on_stage_actor_hovered(kind: String, entity_id: String) -> void:
	_hovered_kind = kind
	_hovered_id = entity_id
	_rebuild_hover_panel()

## Reçoit un clic gauche sur un pion du quadrillage isométrique central.
func on_stage_actor_clicked(kind: String, entity_id: String) -> void:
	if _timeline == null or not bool(_timeline.get("active")):
		return
	if bool(_timeline.call("is_charge_window_active")) and kind == "enemy":
		var ch_v: Variant = _timeline.get("pending_enemy_charge")
		if ch_v is Dictionary and str((ch_v as Dictionary).get("enemy_id", "")) == entity_id:
			var cand_v: Variant = _timeline.call("get_charge_interceptor_candidates")
			if cand_v is Array and not (cand_v as Array).is_empty():
				var best_cid: String = ""
				var best_pct: int = -1
				for cv in (cand_v as Array):
					if cv is Dictionary:
						var cd: Dictionary = cv as Dictionary
						var pct_c: int = int(cd.get("chance_pct", 0)) + (1000 if bool(cd.get("is_target_ally", false)) else 0)
						if pct_c > best_pct:
							best_pct = pct_c
							best_cid = str(cd.get("char_id", ""))
				if best_cid != "":
					_timeline.call("trigger_charge_interception", best_cid)
					return
	if _pending_kind != "":
		var kind_ok: bool = ((_pending_target_kind == "enemy" and kind == "enemy") or ((_pending_target_kind == "ally" or _pending_target_kind == "ally_crisis") and kind == "ally"))
		if kind_ok and _pending_valid_targets.has(entity_id):
			var pk: String = _pending_kind
			var pid: String = _pending_id
			_clear_pending_targeting()
			targeting_state_changed.emit("", [], "")
			if pk == "action":
				_timeline.call("execute_player_action_on", pid, entity_id)
			elif pk == "interrupt":
				_timeline.call("trigger_interruption_on", pid, entity_id)
			elif pk == "restrain":
				_timeline.call("restrain_crisis", entity_id)
			return
	if kind == "enemy":
		_timeline.call("select_target", entity_id)
	_hovered_kind = kind
	_hovered_id = entity_id
	_rebuild_hover_panel()

## Met à jour le bandeau Bark BD et sa bordure/teinte selon la gravité de l'événement émis.
func _on_combat_feedback(event_data: Dictionary) -> void:
	var txt: String = str(event_data.get("text", ""))
	if txt != "":
		_bark_override_text = txt
	if _bark_panel_style != null:
		var k: String = str(event_data.get("kind", ""))
		if k == "ally_brilliant":
			_bark_panel_style.border_color = Color(0.98, 0.78, 0.24)
			_bark_panel_style.bg_color = Color(0.14, 0.11, 0.05, 0.96)
		elif k == "ally_flaw" or k == "enemy" or k == "crisis" or k == "counter" or k == "charge_alert":
			_bark_panel_style.border_color = Color(0.92, 0.24, 0.24)
			_bark_panel_style.bg_color = Color(0.14, 0.06, 0.07, 0.96)
		else:
			_bark_panel_style.border_color = Color(0.95, 0.55, 0.16)
			_bark_panel_style.bg_color = Color(0.10, 0.09, 0.12, 0.96)

func _on_charge_window_started(_charge_data: Dictionary) -> void:
	_last_rendered_charge_key = ""
	_sync_charge_alert_panel()

func _on_charge_window_ticked(time_left: float, time_max: float) -> void:
	if _lbl_charge_timer != null:
		_lbl_charge_timer.text = "⏱ %.1f s" % maxf(0.0, time_left)
	if _bar_charge_timer != null:
		_bar_charge_timer.max_value = maxf(0.1, time_max)
		_bar_charge_timer.value = clampf(time_left, 0.0, time_max)

func _on_charge_window_ended(_outcome: String, _summary: String) -> void:
	_last_rendered_charge_key = ""
	if _charge_alert_panel != null:
		_charge_alert_panel.visible = false

func _sync_charge_alert_panel() -> void:
	if _charge_alert_panel == null or _timeline == null:
		return
	var is_cw: bool = bool(_timeline.call("is_charge_window_active"))
	if not is_cw:
		_charge_alert_panel.visible = false
		_last_rendered_charge_key = ""
		return
	_charge_alert_panel.visible = true
	var ch_v: Variant = _timeline.get("pending_enemy_charge")
	var ch: Dictionary = ch_v as Dictionary if ch_v is Dictionary else {}
	var tl: float = float(ch.get("time_left", 10.0))
	var tm: float = float(ch.get("time_max", 10.0))
	_lbl_charge_timer.text = "⏱ %.1f s" % maxf(0.0, tl)
	_bar_charge_timer.max_value = maxf(0.1, tm)
	_bar_charge_timer.value = clampf(tl, 0.0, tm)

	var cands_v: Variant = _timeline.call("get_charge_interceptor_candidates")
	var cands: Array = cands_v as Array if cands_v is Array else []
	var cid_parts: Array[String] = []
	for cv in cands:
		if cv is Dictionary:
			cid_parts.append(str((cv as Dictionary).get("char_id", "")))
	var ename: String = str(ch.get("enemy_name", "PNJ"))
	var tname: String = str(ch.get("target_ally_name", "PJ"))
	var render_key: String = "%s|%s|%s" % [ename, tname, ",".join(cid_parts)]
	if render_key == _last_rendered_charge_key:
		return
	_last_rendered_charge_key = render_key

	_lbl_charge_title.text = "⚡ CHARGE PNJ ! %s fonce sur %s → (%d,%d) — Clique un PJ ou le pion pour INTERCEPTER (-2 rangs) !" % [
		ename, tname, int(ch.get("to_x", 0)), int(ch.get("to_y", 0))
	]
	for b in _charge_btns_hbox.get_children():
		b.queue_free()

	var l_int: Label = Label.new()
	l_int.text = "Interception (10 s) :"
	l_int.add_theme_font_size_override("font_size", 11)
	l_int.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	_charge_btns_hbox.add_child(l_int)

	if cands.is_empty():
		var l_none: Label = Label.new()
		l_none.text = "Aucun PJ avec Réaction disponible…"
		l_none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_none.add_theme_font_size_override("font_size", 11)
		l_none.add_theme_color_override("font_color", Color(0.75, 0.65, 0.65))
		_charge_btns_hbox.add_child(l_none)
	else:
		for cv2 in cands:
			if cv2 is Dictionary:
				var cd: Dictionary = cv2 as Dictionary
				var cid: String = str(cd.get("char_id", ""))
				var btn_i: Button = Button.new()
				btn_i.custom_minimum_size = Vector2(0, 26)
				btn_i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn_i.clip_text = true
				btn_i.focus_mode = Control.FOCUS_NONE
				btn_i.add_theme_font_size_override("font_size", 11)
				var tgt_tag: String = " [Cible]" if bool(cd.get("is_target_ally", false)) else ""
				btn_i.text = "⚡ %s%s · %d%%" % [str(cd.get("name", cid)), tgt_tag, int(cd.get("chance_pct", 50))]
				btn_i.tooltip_text = "%s vs DD %d — Réussite : %s ASSOMMÉ & perd 2 rangs !" % [str(cd.get("skill_name", "")), int(cd.get("dc", 11)), ename]
				btn_i.add_theme_stylebox_override("normal", _make_box(Color(0.12, 0.24, 0.36), Color(0.36, 0.86, 0.98), 1, 4))
				var cid_cap: String = cid
				btn_i.pressed.connect(func() -> void:
					if _timeline != null:
						_timeline.call("trigger_charge_interception", cid_cap)
				)
				_charge_btns_hbox.add_child(btn_i)

	var btn_pass: Button = Button.new()
	btn_pass.text = "Encaisser / Passer ▶"
	btn_pass.custom_minimum_size = Vector2(142, 26)
	btn_pass.focus_mode = Control.FOCUS_NONE
	btn_pass.add_theme_font_size_override("font_size", 10)
	btn_pass.add_theme_stylebox_override("normal", _make_box(Color(0.30, 0.14, 0.12), Color(0.90, 0.42, 0.32), 1, 4))
	btn_pass.pressed.connect(func() -> void:
		if _timeline != null:
			_timeline.call("resolve_pending_enemy_charge")
	)
	_charge_btns_hbox.add_child(btn_pass)

func _on_encounter_finished(_outcome_id: String, _summary: String) -> void:
	visible = false
	_clear_pending_targeting()
	_last_rendered_charge_key = ""
	if _charge_alert_panel != null:
		_charge_alert_panel.visible = false
	_hovered_kind = ""
	_hovered_id = ""
	_bark_override_text = ""
	targeting_state_changed.emit("", [], "")
	frise_actor_hovered.emit("", "")
	if _bark_panel_style != null:
		_bark_panel_style.border_color = Color(0.86, 0.22, 0.22)
		_bark_panel_style.bg_color = Color(0.10, 0.09, 0.12, 0.96)

## Reconstruit la Frise haute, le bandeau d'alerte Charge, la fiche active, les Minutes du combat et la fiche survolée.
func refresh() -> void:
	if _timeline == null:
		return
	var is_act: bool = bool(_timeline.get("active"))
	visible = is_act
	if not is_act:
		if _charge_alert_panel != null:
			_charge_alert_panel.visible = false
		return

	var is_cw_now: bool = bool(_timeline.call("is_charge_window_active"))
	if is_cw_now and _pending_kind != "":
		_clear_pending_targeting()
		targeting_state_changed.emit("", [], "")

	if _pending_kind != "":
		var valid_now_var: Variant = _timeline.call("get_valid_target_ids_for_action", _pending_id) if _pending_kind == "action" else _timeline.call("get_valid_target_ids", _pending_target_kind)
		var valid_now: Array[String] = []
		if valid_now_var is Array:
			for vn in (valid_now_var as Array):
				valid_now.append(str(vn))
		if valid_now.is_empty():
			_clear_pending_targeting()
			targeting_state_changed.emit("", [], "")
		else:
			_pending_valid_targets = valid_now
			targeting_state_changed.emit(_pending_target_kind, _pending_valid_targets, _pending_id if _pending_kind == "action" else "")

	_timeline.set("auto_tick_paused_by_ui", _pending_kind != "")
	_sync_charge_alert_panel()

	var turn_c: int = int(_timeline.get("turn_count"))
	var crs_t: int = int(_timeline.get("crs_ticks"))
	var shield_p: int = int(_timeline.get("interposition_shield"))
	var is_waiting: bool = bool(_timeline.get("awaiting_step"))
	var step_lbl: String = str(_timeline.get("pending_beat_label"))
	var esc_enabled: bool = bool(_timeline.call("is_escalation_enabled"))
	var esc_short: String = str(_timeline.call("get_escalation_short_label"))
	var escape_on: bool = bool(_timeline.call("is_escape_enabled"))
	var escape_lbl: String = str(_timeline.call("get_escape_status_label"))

	_lbl_header.text = "TOUR %d\n%s" % [turn_c, str(_timeline.get("encounter_title"))]
	_lbl_crs.visible = esc_enabled
	if esc_enabled:
		_lbl_crs.text = "%s : %d cran(s)" % [esc_short, maxi(0, crs_t)]
		_lbl_crs.add_theme_color_override("font_color", Color(1.0, 0.36, 0.34) if crs_t <= 2 else Color(0.38, 0.72, 0.98))
	_lbl_escape.visible = escape_on
	if escape_on:
		_lbl_escape.text = escape_lbl
	_lbl_shield.visible = shield_p > 0
	_lbl_shield.text = "Bouclier Interp. x%d" % shield_p

	_rebuild_top_frise()
	_rebuild_active_sheet_panel(is_waiting)
	_rebuild_minutes_panel(is_waiting, step_lbl)
	_rebuild_hover_panel()

## Clé stable d'une carte de Frise (un Renfort qui arrive garde la même carte que l'allié présent).
func _frise_key(ed: Dictionary) -> String:
	var k: String = str(ed.get("kind", ""))
	if k == "reinforcement":
		k = "ally"
	return "%s:%s" % [k, str(ed.get("id", ""))]

## Reconstruit la Frise en règle graduée (Cran 0, +1, +2… avec crans vides) et animation « FLIP » :
## chaque carte repart de sa position visuelle précédente et glisse vers son nouveau cran.
func _rebuild_top_frise() -> void:
	var prev_x: Dictionary = {}
	var prev_index: Dictionary = {}
	var prev_tick: Dictionary = {}
	var prev_acting: Dictionary = {}
	for i in range(_frise_cards.size()):
		var old_card: Control = _frise_cards[i]
		if not is_instance_valid(old_card):
			continue
		var ok_key: String = str(old_card.get_meta("frise_key", ""))
		if ok_key == "":
			continue
		prev_x[ok_key] = float(old_card.get_meta("frise_slot_x", 0.0)) + old_card.position.x
		prev_index[ok_key] = int(old_card.get_meta("frise_index", i))
		prev_tick[ok_key] = int(old_card.get_meta("frise_tick", 0))
		prev_acting[ok_key] = bool(old_card.get_meta("frise_acting", false))
	for c in _rail_hbox.get_children():
		c.queue_free()
	_frise_cards.clear()

	var entries_var: Variant = _timeline.call("get_ordered_rail_entries")
	if not (entries_var is Array):
		return
	var by_tick: Dictionary = {}
	var max_tick: int = 4
	for ed_var in (entries_var as Array):
		if not (ed_var is Dictionary):
			continue
		var ed: Dictionary = ed_var as Dictionary
		var tk: int = maxi(0, int(ed.get("tick", 0)))
		max_tick = maxi(max_tick, tk)
		if not by_tick.has(tk):
			var arr: Array[Dictionary] = []
			by_tick[tk] = arr
		(by_tick[tk] as Array[Dictionary]).append(ed)
	max_tick = clampi(max_tick, 4, 14)

	var first_build: bool = prev_x.is_empty()
	var cursor_x: float = 0.0
	var flat_idx: int = 0
	for t in range(max_tick + 1):
		var bucket_entries: Array = by_tick.get(t, []) as Array
		var n_cards: int = bucket_entries.size()
		var is_zero: bool = (t == 0)
		var bucket_w: float = FRISE_EMPTY_W if n_cards == 0 else maxf(82.0, float(n_cards) * FRISE_CARD_W + float(maxi(0, n_cards - 1)) * 4.0 + 8.0)

		var bucket: PanelContainer = PanelContainer.new()
		bucket.custom_minimum_size = Vector2(bucket_w, FRISE_BUCKET_H)
		bucket.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b_border: Color = Color(1.0, 0.80, 0.24, 0.92) if is_zero else (Color(0.34, 0.38, 0.48, 0.65) if n_cards > 0 else Color(0.22, 0.24, 0.30, 0.40))
		var b_bg: Color = Color(0.14, 0.11, 0.06, 0.88) if is_zero else (Color(0.08, 0.09, 0.12, 0.82) if n_cards > 0 else Color(0.05, 0.06, 0.08, 0.50))
		bucket.add_theme_stylebox_override("panel", _make_box(b_bg, b_border, 2 if is_zero else 1, 3))
		_rail_hbox.add_child(bucket)

		var b_vbox: VBoxContainer = VBoxContainer.new()
		b_vbox.add_theme_constant_override("separation", 2)
		b_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bucket.add_child(b_vbox)

		var hdr: Label = Label.new()
		hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hdr.add_theme_font_size_override("font_size", 9)
		if is_zero:
			hdr.text = "▶ CRAN 0"
			hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
		elif n_cards > 1:
			hdr.text = "CRAN +%d · ORDRE →" % t
			hdr.add_theme_color_override("font_color", Color(0.74, 0.86, 0.98))
		else:
			hdr.text = "+%d" % t if n_cards == 0 else "CRAN +%d" % t
			hdr.add_theme_color_override("font_color", Color(0.58, 0.62, 0.70) if n_cards == 0 else Color(0.76, 0.80, 0.88))
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_vbox.add_child(hdr)

		if n_cards == 0:
			var empty_lbl: Label = Label.new()
			empty_lbl.text = "—"
			empty_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_lbl.add_theme_font_size_override("font_size", 14)
			empty_lbl.add_theme_color_override("font_color", Color(0.36, 0.40, 0.48, 0.65))
			empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b_vbox.add_child(empty_lbl)
		else:
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b_vbox.add_child(row)
			for j in range(n_cards):
				var ed: Dictionary = bucket_entries[j] as Dictionary
				var key: String = _frise_key(ed)
				var slot_x: float = cursor_x + 4.0 + float(j) * (FRISE_CARD_W + 4.0)
				var slot: Control = Control.new()
				slot.custom_minimum_size = Vector2(FRISE_CARD_W, FRISE_CARD_H)
				slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var card: Control = _build_frise_vertical_card(ed)
				card.set_meta("frise_key", key)
				card.set_meta("frise_slot_x", slot_x)
				card.set_meta("frise_tick", t)
				card.set_meta("frise_index", flat_idx)
				card.set_meta("frise_acting", bool(ed.get("acting", false)))
				slot.add_child(card)
				card.position = Vector2.ZERO
				card.size = Vector2(FRISE_CARD_W, FRISE_CARD_H)
				card.pivot_offset = Vector2(FRISE_CARD_W * 0.5, FRISE_CARD_H * 0.5)
				row.add_child(slot)
				_frise_cards.append(card)
				if not first_build:
					_animate_frise_card(card, key, slot_x, t, flat_idx, prev_x, prev_tick, prev_index, prev_acting)
				flat_idx += 1

		cursor_x += bucket_w + FRISE_RAIL_SEP

## Anime une carte vers son nouveau cran selon la nature du déplacement :
## « end_turn » (l'agissant file en queue), « pushed » (renvoyé en arrière : glissade brutale + secousse),
## « advance » (les suivants remontent d'un cran), « enter » (nouvelle carte), « settle » (reprise en vol).
func _animate_frise_card(card: Control, key: String, new_x: float, new_t: int, new_i: int, prev_x: Dictionary, prev_tick: Dictionary, prev_index: Dictionary, prev_acting: Dictionary) -> void:
	if not prev_x.has(key):
		card.modulate = Color(1, 1, 1, 0)
		card.position = Vector2(0, -18)
		var tw_in: Tween = card.create_tween().set_parallel(true)
		tw_in.tween_property(card, "modulate:a", 1.0, 0.28)
		tw_in.tween_property(card, "position:y", 0.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	var offset: float = float(prev_x[key]) - new_x
	if absf(offset) < 0.5:
		return
	var old_t: int = int(prev_tick.get(key, new_t))
	var old_i: int = int(prev_index.get(key, new_i))
	var was_acting: bool = bool(prev_acting.get(key, false))
	var style: String = "settle"
	if new_t > old_t or (new_t == old_t and new_i > old_i):
		style = "end_turn" if was_acting else "pushed"
	elif new_t < old_t or (new_t == old_t and new_i < old_i):
		style = "advance"
	card.position = Vector2(offset, 0)
	match style:
		"end_turn":
			card.z_index = 6
			card.modulate = Color(1.35, 1.2, 0.85)
			var tw_e: Tween = card.create_tween()
			tw_e.tween_property(card, "scale", Vector2(1.08, 1.08), 0.10)
			tw_e.tween_property(card, "position:x", 0.0, 0.55).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
			tw_e.parallel().tween_property(card, "modulate", Color.WHITE, 0.55)
			tw_e.tween_property(card, "scale", Vector2.ONE, 0.12)
			tw_e.tween_callback(func() -> void: card.z_index = 0)
		"pushed":
			card.z_index = 5
			card.modulate = Color(1.7, 0.55, 0.5)
			var tw_p: Tween = card.create_tween()
			tw_p.tween_property(card, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			for sx in [7.0, -5.0, 3.0, 0.0]:
				tw_p.tween_property(card, "position:x", float(sx), 0.04)
			tw_p.parallel().tween_property(card, "modulate", Color.WHITE, 0.30)
			tw_p.tween_callback(func() -> void: card.z_index = 0)
		"advance":
			var tw_a: Tween = card.create_tween()
			tw_a.tween_interval(0.12)
			tw_a.tween_property(card, "position:x", 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_:
			var tw_s: Tween = card.create_tween()
			tw_s.tween_property(card, "position:x", 0.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _build_frise_vertical_card(ed: Dictionary) -> Control:
	var kind: String = str(ed.get("kind", ""))
	var eid: String = str(ed.get("id", ""))
	var is_acting: bool = bool(ed.get("acting", false))
	var in_crisis: bool = bool(ed.get("in_crisis", false))
	var is_stun: bool = bool(ed.get("stunned", false))
	var tick_val: int = int(ed.get("tick", 0))
	var slot_ord: int = int(ed.get("slot_order", 1))
	var slot_cnt: int = int(ed.get("slot_count", 1))

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(FRISE_CARD_W, FRISE_CARD_H)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var ord_txt: String = "1er" if slot_ord == 1 else ("%de" % slot_ord)
	var spd_v: int = int(ed.get("speed_stat", 0))
	var ord_info: String = (" · %s sur ce cran (Vitesse %d, puis ordre d'arrivée)" % [ord_txt, spd_v]) if slot_cnt >= 2 else ((" · Vitesse %d" % spd_v) if (kind == "ally" or kind == "enemy") else "")
	card.tooltip_text = "%s — Cran %s%s" % [
		str(ed.get("label", eid)),
		("0 (Agit)" if tick_val == 0 else "+%d" % tick_val),
		ord_info
	]
	var col_char: Color = Color.html(str(ed.get("color", "#f28c28")))
	var b_col: Color = Color(1.0, 0.82, 0.24) if is_acting else (Color(1.0, 0.28, 0.28) if in_crisis else (Color(0.76, 0.52, 0.98) if is_stun else col_char))
	var bg_col: Color = Color(0.20, 0.14, 0.08, 0.96) if is_acting else (Color(0.22, 0.08, 0.09, 0.96) if in_crisis else (Color(0.16, 0.10, 0.22, 0.95) if is_stun else Color(0.10, 0.11, 0.14, 0.94)))
	card.add_theme_stylebox_override("panel", _make_box(bg_col, b_col, 3 if (is_acting or in_crisis or is_stun) else 1, 3))

	if kind == "ally" or kind == "enemy":
		var k_cap: String = kind
		var id_cap: String = eid
		card.mouse_entered.connect(func() -> void:
			frise_actor_hovered.emit(k_cap, id_cap)
			on_stage_actor_hovered(k_cap, id_cap)
		)
		card.mouse_exited.connect(func() -> void:
			frise_actor_hovered.emit("", "")
			on_stage_actor_hovered("", "")
		)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cv)

	var ptex: TextureRect = TextureRect.new()
	ptex.custom_minimum_size = Vector2(68, 48)
	ptex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ptex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ptex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ppath: String = str(ed.get("portrait", ""))
	if ppath != "":
		ptex.texture = _load_texture_safe(ppath)
	if kind == "reinforcement":
		ptex.modulate = Color(0.68, 0.76, 0.84)
	cv.add_child(ptex)
	# Pastille de cran (haut-gauche) + badge d'ordre FIFO 1er/2e (haut-droite si partage de cran)
	var badge: Label = Label.new()
	badge.text = "C0" if tick_val == 0 else "+%d" % tick_val
	badge.position = Vector2(0, 0)
	badge.add_theme_font_size_override("font_size", 9)
	badge.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if is_acting else Color(0.98, 0.95, 0.88))
	badge.add_theme_stylebox_override("normal", _make_box(Color(1.0, 0.82, 0.24, 0.95) if is_acting else Color(0.05, 0.05, 0.07, 0.85), b_col, 1, 2))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ptex.add_child(badge)

	if is_acting or (kind != "crs" and slot_cnt >= 2):
		var ord_badge: Label = Label.new()
		ord_badge.text = "▶" if is_acting else ord_txt
		ord_badge.position = Vector2(44, 0)
		ord_badge.add_theme_font_size_override("font_size", 9)
		var is_first_fifo: bool = is_acting or slot_ord == 1
		ord_badge.add_theme_color_override("font_color", Color(0.06, 0.08, 0.06) if is_first_fifo else Color(0.92, 0.94, 0.98))
		var ord_bg: Color = Color(1.0, 0.84, 0.28, 0.96) if is_acting else (Color(0.36, 0.86, 0.58, 0.95) if slot_ord == 1 else Color(0.18, 0.20, 0.26, 0.92))
		ord_badge.add_theme_stylebox_override("normal", _make_box(ord_bg, b_col, 1, 2))
		ord_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ptex.add_child(ord_badge)

	var is_anchored: bool = bool(ed.get("pushed_since_turn", false))
	var is_ko: bool = bool(ed.get("ko", false))
	var prefix_s: String = ("💀 " if is_ko else ("💫 " if is_stun else "")) + ("⚓ " if is_anchored else "")
	var l_name: Label = Label.new()
	l_name.text = prefix_s + str(ed.get("label", eid))
	l_name.clip_text = true
	l_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_name.add_theme_font_size_override("font_size", 10)
	l_name.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if is_acting else (Color(0.86, 0.72, 1.0) if is_stun else Color(0.95, 0.93, 0.88)))
	l_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(l_name)

	if kind == "crs" or kind == "clock":
		var gauge: ProgressBar = ProgressBar.new()
		gauge.custom_minimum_size = Vector2(0, 8)
		gauge.show_percentage = false
		gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cmax: int = maxi(4, int(ed.get("clock_max", 6)))
		gauge.max_value = cmax
		gauge.value = clampi(int(ed.get("tick", 0)), 0, cmax)
		gauge.modulate = Color(0.32, 0.68, 1.0)
		cv.add_child(gauge)
	else:
		var gs_v: Variant = ed.get("gauges_summary", [])
		if gs_v is Array and not (gs_v as Array).is_empty():
			var bars_row: HBoxContainer = HBoxContainer.new()
			bars_row.add_theme_constant_override("separation", 2)
			bars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var gs: Array = gs_v as Array
			for gi in range(gs.size()):
				var gd: Dictionary = gs[gi] as Dictionary
				var g_cur: int = int(gd.get("cur", 0))
				var g_max: int = maxi(1, int(gd.get("max", 1)))
				var g_bar: ProgressBar = ProgressBar.new()
				g_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				g_bar.custom_minimum_size = Vector2(0, 7)
				g_bar.show_percentage = false
				g_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
				g_bar.max_value = g_max
				g_bar.value = clampi(g_cur, 0, g_max)
				if g_cur <= 0:
					g_bar.modulate = Color(0.42, 0.42, 0.46)
				elif g_cur <= 2 or in_crisis:
					g_bar.modulate = Color(0.98, 0.30, 0.28)
				elif kind == "enemy":
					g_bar.modulate = Color(0.94, 0.42, 0.32) if gi == 1 else (Color(0.86, 0.56, 0.34) if gi == 0 else Color(0.96, 0.70, 0.28))
				else:
					g_bar.modulate = Color(0.38, 0.74, 0.96) if gi == 0 else (Color(0.34, 0.86, 0.48) if gi == 1 else Color(0.96, 0.78, 0.28))
				bars_row.add_child(g_bar)
			cv.add_child(bars_row)
		else:
			var gauge: ProgressBar = ProgressBar.new()
			gauge.custom_minimum_size = Vector2(0, 8)
			gauge.show_percentage = false
			gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var rmax: int = maxi(1, int(ed.get("resolve_max", 1)))
			gauge.max_value = rmax
			gauge.value = clampi(int(ed.get("resolve", 1)), 0, rmax)
			gauge.modulate = Color(0.95, 0.28, 0.26)
			cv.add_child(gauge)

	return card

func _rebuild_active_sheet_panel(is_waiting: bool) -> void:
	for c in _active_sheet_vbox.get_children():
		c.queue_free()
	_actions_box = null
	_current_action_ids.clear()

	var ent_var: Variant = _timeline.call("get_active_turn_entity")
	var ent: Dictionary = ent_var as Dictionary if ent_var is Dictionary else {}
	var kind: String = str(ent.get("kind", "ally"))
	var eid: String = str(ent.get("id", ""))
	if eid == "":
		return

	var sheet_var: Variant = _timeline.call("get_entity_sheet_data", kind, eid)
	var sheet: Dictionary = sheet_var as Dictionary if sheet_var is Dictionary else {}
	if sheet.is_empty():
		return

	var is_crisis_turn: bool = bool(ent.get("is_crisis_turn", false))
	var border_col: Color = Color(1.0, 0.28, 0.28) if (kind == "enemy" or is_crisis_turn) else Color(0.98, 0.78, 0.24)
	_active_sheet_style.border_color = border_col

	_populate_character_sheet_into(_active_sheet_vbox, sheet, "active", is_waiting, is_crisis_turn)

func _rebuild_hover_panel() -> void:
	for c in _hover_sheet_vbox.get_children():
		c.queue_free()
	if _timeline == null or not bool(_timeline.get("active")) or _hovered_id == "" or (_hovered_kind != "ally" and _hovered_kind != "enemy"):
		_hover_panel.visible = false
		return

	var sheet_var: Variant = _timeline.call("get_entity_sheet_data", _hovered_kind, _hovered_id)
	var sheet: Dictionary = sheet_var as Dictionary if sheet_var is Dictionary else {}
	if sheet.is_empty():
		_hover_panel.visible = false
		return

	_hover_panel.visible = true
	var is_valid_tgt: bool = false
	if _pending_kind != "":
		var kind_ok: bool = ((_pending_target_kind == "enemy" and _hovered_kind == "enemy") or ((_pending_target_kind == "ally" or _pending_target_kind == "ally_crisis") and _hovered_kind == "ally"))
		is_valid_tgt = kind_ok and _pending_valid_targets.has(_hovered_id)
	if is_valid_tgt:
		_hover_sheet_style.border_color = Color(0.98, 0.28, 0.28) if _hovered_kind == "enemy" else Color(0.32, 0.90, 0.98)
	else:
		_hover_sheet_style.border_color = Color.html(str(sheet.get("color_hex", "#e6e2d8")))

	_populate_character_sheet_into(_hover_sheet_vbox, sheet, "hover", bool(_timeline.get("awaiting_step")), false)

## Remplit indifféremment la fiche gauche (personnage actif) ou droite (personnage survolé) avec le même gabarit.
func _populate_character_sheet_into(parent: VBoxContainer, sheet: Dictionary, mode: String, is_waiting: bool, is_crisis_turn: bool) -> void:
	var kind: String = str(sheet.get("kind", "ally"))
	var eid: String = str(sheet.get("id", ""))

	# En-tête commun : Portrait + Identité + Stats utiles
	var head_h: HBoxContainer = HBoxContainer.new()
	head_h.add_theme_constant_override("separation", 8)
	parent.add_child(head_h)

	var ptex: TextureRect = TextureRect.new()
	ptex.custom_minimum_size = Vector2(54, 62)
	ptex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ptex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ptex.texture = _load_texture_safe(str(sheet.get("portrait", "")))
	head_h.add_child(ptex)

	var info_v: VBoxContainer = VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 2)
	head_h.add_child(info_v)

	var title_row: HBoxContainer = HBoxContainer.new()
	info_v.add_child(title_row)

	var l_name: Label = Label.new()
	l_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_name.clip_text = true
	l_name.text = "%s — %s" % [str(sheet.get("name", eid)), str(sheet.get("role", ""))]
	l_name.add_theme_font_size_override("font_size", 12)
	l_name.add_theme_color_override("font_color", Color.WHITE)
	title_row.add_child(l_name)

	var l_badge: Label = Label.new()
	if mode == "active":
		if is_crisis_turn:
			l_badge.text = "🔥 CRISE"
			l_badge.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))
		elif kind == "enemy":
			l_badge.text = "TOUR PNJ"
			l_badge.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
		else:
			l_badge.text = "TOUR PJ"
			l_badge.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	else:
		l_badge.text = "SURVOL"
		l_badge.add_theme_color_override("font_color", Color(0.82, 0.90, 0.98))
	l_badge.add_theme_font_size_override("font_size", 10)
	title_row.add_child(l_badge)

	if kind == "ally":
		var mp_l: int = int(sheet.get("move_points_left", 0))
		var mp_m: int = int(sheet.get("move_points_max", 2))
		var stun_s: String = " · 💫 ASSOMMÉ" if bool(sheet.get("stunned", false)) else ""
		var ko_s: String = " · 💀 KO" if bool(sheet.get("ko", false)) else (" · 🔥 CRITIQUE" if bool(sheet.get("critical", false)) else "")
		var cov_s: String = (" · 🛡 %s" % str(sheet.get("cover_label", "Abri"))) if bool(sheet.get("in_cover", false)) else ""
		var g_parts: Array[String] = []
		var gs_ally_v: Variant = sheet.get("gauges_summary", [])
		if gs_ally_v is Array:
			for gd_v in (gs_ally_v as Array):
				if gd_v is Dictionary:
					var gd: Dictionary = gd_v as Dictionary
					g_parts.append("%s %d/%d" % [str(gd.get("short", "St")), int(gd.get("cur", 0)), int(gd.get("max", 1))])
		var l_st1: Label = Label.new()
		l_st1.clip_text = true
		l_st1.text = "%s · PM %d/%d%s%s%s" % [
			" · ".join(g_parts),
			mp_l,
			mp_m,
			ko_s,
			stun_s,
			cov_s
		]
		l_st1.add_theme_font_size_override("font_size", 10)
		l_st1.add_theme_color_override("font_color", Color(0.98, 0.44, 0.40) if bool(sheet.get("critical", false)) else (Color(0.68, 0.96, 0.78) if bool(sheet.get("in_cover", false)) else Color(0.86, 0.90, 0.94)))
		info_v.add_child(l_st1)

		var sk_var: Variant = sheet.get("top_skills", [])
		var sk_str: String = ", ".join(sk_var as Array) if sk_var is Array else ""
		var ch_map_v: Variant = sheet.get("characteristics", {})
		var ch_map: Dictionary = ch_map_v as Dictionary if (ch_map_v is Dictionary) else {}
		var ch_parts: Array[String] = []
		for ch_def in DataLoader.get_characteristics_catalog():
			var cid_s: String = str(ch_def.get("id", ""))
			if cid_s == "":
				continue
			var clbl_s: String = str(ch_def.get("label", cid_s)).substr(0, 3)
			ch_parts.append("%s %d" % [clbl_s, int(ch_map.get(cid_s, sheet.get(cid_s, 3)))])
		var l_st2: Label = Label.new()
		l_st2.clip_text = true
		l_st2.text = "%s  |  %s" % [" · ".join(ch_parts), sk_str]
		l_st2.add_theme_font_size_override("font_size", 10)
		l_st2.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
		info_v.add_child(l_st2)
	else:
		var g_eparts: Array[String] = []
		var gs_en_v: Variant = sheet.get("gauges_summary", [])
		if gs_en_v is Array:
			for gd_v in (gs_en_v as Array):
				if gd_v is Dictionary:
					var gd: Dictionary = gd_v as Dictionary
					g_eparts.append("%s %d/%d" % [str(gd.get("short", "St")), int(gd.get("cur", 0)), int(gd.get("max", 1))])
		var stun_es: String = " · 💫 ASSOMMÉ" if bool(sheet.get("stunned", false)) else ""
		var anch_es: String = " · ⚓ En appui" if bool(sheet.get("pushed_since_turn", false)) else ""
		var cov_es: String = (" · 🛡 +%d dist" % int(sheet.get("cover_defense", 1))) if bool(sheet.get("in_cover", false)) else ""
		var l_es1: Label = Label.new()
		l_es1.clip_text = true
		l_es1.text = "%s · DD Soc %d · DD Pres %d%s%s%s" % [
			" · ".join(g_eparts), int(sheet.get("dc_social", 11)), int(sheet.get("dc_pression", 11)), stun_es, anch_es, cov_es
		]
		l_es1.add_theme_font_size_override("font_size", 10)
		l_es1.add_theme_color_override("font_color", Color(1.0, 0.68, 0.64))
		info_v.add_child(l_es1)

		var l_es2: Label = Label.new()
		l_es2.clip_text = true
		l_es2.text = ("⚠ Intercept./Contre prêt" if bool(sheet.get("counter_ready", false)) else "Pas de contre active") + "  ·  Cran +%d" % int(sheet.get("next_tick", 1))
		l_es2.add_theme_font_size_override("font_size", 10)
		l_es2.add_theme_color_override("font_color", Color(1.0, 0.40, 0.40) if bool(sheet.get("counter_ready", false)) else Color(0.76, 0.80, 0.86))
		info_v.add_child(l_es2)

	# Corps central spécifique Actif vs Survol
	var is_cw_sheet: bool = bool(_timeline.call("is_charge_window_active"))
	if mode == "active":
		if kind == "ally" and not is_crisis_turn and not is_waiting and not is_cw_sheet:
			var lvl_legend: HBoxContainer = HBoxContainer.new()
			lvl_legend.add_theme_constant_override("separation", 10)
			for leg_d in [
				{"txt": "▎Rapide (+1c)", "col": Color(0.28, 0.94, 0.80)},
				{"txt": "▎Standard (+2c)", "col": Color(0.48, 0.74, 1.0)},
				{"txt": "▎Lourde (+3c)", "col": Color(1.0, 0.60, 0.22)}
			]:
				var l_leg: Label = Label.new()
				l_leg.text = str(leg_d["txt"])
				l_leg.add_theme_font_size_override("font_size", 9)
				l_leg.add_theme_color_override("font_color", leg_d["col"] as Color)
				lvl_legend.add_child(l_leg)
			parent.add_child(lvl_legend)

			var act_scroll: ScrollContainer = ScrollContainer.new()
			act_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
			act_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			parent.add_child(act_scroll)

			_actions_box = GridContainer.new()
			_actions_box.columns = 2
			_actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_actions_box.add_theme_constant_override("h_separation", 6)
			_actions_box.add_theme_constant_override("v_separation", 4)
			act_scroll.add_child(_actions_box)

			var avail_var: Variant = _timeline.call("get_available_actions_for_actor")
			var avail_list: Array = avail_var as Array if avail_var is Array else []
			var slot_num: int = 1
			for av in avail_list:
				if not (av is Dictionary):
					continue
				var ad: Dictionary = av as Dictionary
				var aid: String = str(ad.get("id", ""))
				var is_eq: bool = bool(ad.get("is_equipment", false))
				var is_used: bool = bool(ad.get("used", false))
				var usable: bool = bool(ad.get("usable", true))
				var lock_r: String = str(ad.get("locked_reason", ""))
				var pct: int = int(ad.get("chance_pct", 0))
				var is_fl: bool = bool(ad.get("is_flaw", false))
				var c_tick: int = maxi(1, int(ad.get("cost_tick", 2)))
				var r_tag: String = str(ad.get("range_label", ""))
				var slbl: String = str(ad.get("short_label", aid))
				var has_r_in_lbl: bool = (r_tag != "" and (("[%s]" % r_tag) in slbl or ("(%s)" % r_tag) in slbl))
				var r_suffix: String = (" (%s)" % r_tag) if (r_tag != "" and r_tag != "∞" and r_tag != "0c" and not has_r_in_lbl) else ""
				var tkind: String = str(_timeline.call("get_action_target_kind", aid))
				var tgt_mark: String = " 🎯" if (tkind != "none" and usable) else ""
				_current_action_ids.append(aid)

				var btn: Button = Button.new()
				btn.custom_minimum_size = Vector2(0, 26)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.clip_text = true
				btn.focus_mode = Control.FOCUS_NONE
				btn.disabled = (is_used or not usable)
				btn.tooltip_text = str(ad.get("tooltip", slbl))
				btn.add_theme_font_size_override("font_size", 10)

				var is_sel_pending: bool = (_pending_kind == "action" and _pending_id == aid)
				if aid == "act_escape_now":
					btn.text = "[%d] %s" % [slot_num, slbl]
					btn.add_theme_stylebox_override("normal", _make_box(Color(0.28, 0.20, 0.07), Color(0.98, 0.78, 0.26), 2, 4))
				elif is_sel_pending:
					btn.text = "[%d] 🎯 CLIC PION…" % slot_num
					btn.add_theme_stylebox_override("normal", _make_box(Color(0.36, 0.22, 0.06), Color(1.0, 0.90, 0.34), 2, 4))
				elif is_eq:
					_apply_action_level_style(btn, c_tick, (is_used or not usable), is_fl)
					if is_used:
						btn.text = "[%d] ★ %s [Util.]" % [slot_num, slbl]
					elif not usable:
						btn.text = "[%d] ★ %s%s [H.P.]" % [slot_num, slbl, r_suffix]
					else:
						btn.text = "[%d] ★ %s%s%s · %d%%%s" % [slot_num, slbl, r_suffix, tgt_mark, pct, (" ⚠" if is_fl else "")]
				elif not usable:
					_apply_action_level_style(btn, c_tick, true, false)
					var lock_short: String = "Outil tir" if "Outil" in lock_r else "H.P."
					btn.text = "[%d] 🔒 %s%s · %s" % [slot_num, slbl, r_suffix, lock_short]
				else:
					_apply_action_level_style(btn, c_tick, false, is_fl)
					btn.text = "[%d] %s%s%s · %d%%%s" % [slot_num, slbl, r_suffix, tgt_mark, pct, (" ⚠" if is_fl else "")]

				var aid_cap: String = aid
				btn.pressed.connect(func() -> void: select_action(aid_cap))
				_actions_box.add_child(btn)
				slot_num += 1

			var inter_list_v: Variant = _timeline.call("get_available_combat_interactables")
			if inter_list_v is Array:
				for iv_b in (inter_list_v as Array):
					if not (iv_b is Dictionary):
						continue
					var ibd: Dictionary = iv_b as Dictionary
					if bool(ibd.get("used", false)):
						continue
					var ibid: String = str(ibd.get("id", ""))
					var iblbl: String = str(ibd.get("label", ibid))
					var in_r_ib: bool = bool(ibd.get("in_range", false))
					var pct_ib: int = int(ibd.get("chance_pct", 50))
					var c_tick_ib: int = maxi(1, int(ibd.get("cost_tick", 2)))
					var btn_ib: Button = Button.new()
					btn_ib.custom_minimum_size = Vector2(0, 26)
					btn_ib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					btn_ib.clip_text = true
					btn_ib.focus_mode = Control.FOCUS_NONE
					btn_ib.disabled = not in_r_ib
					btn_ib.add_theme_font_size_override("font_size", 10)
					_apply_action_level_style(btn_ib, c_tick_ib, not in_r_ib, false)
					if in_r_ib:
						btn_ib.text = "⚙ %s · %d%%" % [iblbl, pct_ib]
					else:
						btn_ib.text = "⚙ %s (%d/%dc)" % [iblbl, int(ibd.get("distance", 0)), int(ibd.get("max_range", 2))]
					btn_ib.tooltip_text = "%s (%s vs DD %d)\nCase (%d,%d) · Coût : → CRAN +%d" % [iblbl, str(ibd.get("skill_name", "")), int(ibd.get("dc", 9)), int(ibd.get("x", 0)), int(ibd.get("y", 1)), c_tick_ib]
					var ibid_cap: String = ibid
					btn_ib.pressed.connect(func() -> void:
						if _timeline != null:
							_clear_pending_targeting()
							targeting_state_changed.emit("", [], "")
							_timeline.call("trigger_combat_interactable", ibid_cap)
					)
					_actions_box.add_child(btn_ib)
		else:
			var desc_panel: PanelContainer = PanelContainer.new()
			desc_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
			desc_panel.add_theme_stylebox_override("panel", _make_box(Color(0.10, 0.10, 0.13, 0.95), Color(0.34, 0.34, 0.40), 1, 6))
			parent.add_child(desc_panel)

			var l_body: Label = Label.new()
			l_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l_body.add_theme_font_size_override("font_size", 11)
			if is_cw_sheet:
				l_body.text = "⚡ CHARGE EN COURS (%s) !\nClique un PJ sur le bandeau ci-dessus ou ce pion pour l'intercepter avant la fin des 10 s !" % str(sheet.get("name", ""))
				l_body.add_theme_color_override("font_color", Color(1.0, 0.62, 0.44))
			elif is_crisis_turn:
				l_body.text = "🔥 CRISE D'AUTONOMIE IMMINENTE : %s\nRetiens %s hors-frise ou résous avec [Espace]." % [str(sheet.get("crisis_label", "")), str(sheet.get("name", ""))]
				l_body.add_theme_color_override("font_color", Color(1.0, 0.58, 0.54))
			elif kind == "enemy":
				l_body.text = "Intention : %s\n%s" % [str(sheet.get("intent_label", "")), str(sheet.get("bark", ""))]
				l_body.add_theme_color_override("font_color", Color(0.95, 0.88, 0.82))
			elif bool(_timeline.get("auto_sliding_tick")):
				l_body.text = "⏩ Les crans avancent automatiquement vers le prochain tour…\n(Réactions ⚡ hors-frise utilisables ci-dessous.)"
				l_body.add_theme_color_override("font_color", Color(0.62, 0.88, 0.96))
			else:
				l_body.text = "⚠ Dernier cran avant expiration de l'Horloge !\nUtilise une Réaction ⚡ maintenant ou valide avec [Espace]."
				l_body.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
			desc_panel.add_child(l_body)

		# Pied de fiche active : Fin tour (+1c) + Réactions hors-frise + Retenir crise
		var react_h: HBoxContainer = HBoxContainer.new()
		react_h.add_theme_constant_override("separation", 4)
		parent.add_child(react_h)

		if kind == "ally" and not is_crisis_turn and not is_waiting and not is_cw_sheet:
			var btn_wait: Button = Button.new()
			btn_wait.text = "⏳ Fin"
			btn_wait.custom_minimum_size = Vector2(58, 26)
			btn_wait.focus_mode = Control.FOCUS_NONE
			btn_wait.tooltip_text = "Clôturer le tour sans attaquer (Rapide → CRAN +1, garde Réaction)"
			btn_wait.add_theme_font_size_override("font_size", 10)
			_apply_action_level_style(btn_wait, 1, false, false)
			btn_wait.pressed.connect(func() -> void:
				if _timeline != null:
					_clear_pending_targeting()
					targeting_state_changed.emit("", [], "")
					_timeline.call("end_active_ally_turn_wait")
			)
			react_h.add_child(btn_wait)

		var l_hr: Label = Label.new()
		l_hr.text = "Hors-frise:"
		l_hr.add_theme_font_size_override("font_size", 10)
		l_hr.add_theme_color_override("font_color", Color(0.42, 0.78, 0.98))
		react_h.add_child(l_hr)

		var rlist_var: Variant = _timeline.call("get_ready_reactions")
		if rlist_var is Array:
			for rv in (rlist_var as Array):
				if rv is Dictionary:
					var rd: Dictionary = rv as Dictionary
					var rcid: String = str(rd.get("char_id", ""))
					var btn_r: Button = Button.new()
					btn_r.custom_minimum_size = Vector2(0, 26)
					btn_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					btn_r.clip_text = true
					btn_r.focus_mode = Control.FOCUS_NONE
					btn_r.add_theme_font_size_override("font_size", 10)
					var r_tk: String = str(_timeline.call("get_interruption_target_kind", rcid))
					btn_r.text = ("🎯 " if (_pending_kind == "interrupt" and _pending_id == rcid) else "⚡ ") + str(rd.get("name", rcid))
					btn_r.tooltip_text = str(rd.get("specialty_name", "Interruption")) + (" (clic sur pion requis)" if r_tk != "none" else "")
					var rcid_cap: String = rcid
					btn_r.pressed.connect(func() -> void: select_interruption(rcid_cap))
					react_h.add_child(btn_r)

		var cq_var: Variant = _timeline.get("crisis_queue")
		if cq_var is Array and not (cq_var as Array).is_empty():
			var btn_ret: Button = Button.new()
			btn_ret.custom_minimum_size = Vector2(78, 26)
			btn_ret.focus_mode = Control.FOCUS_NONE
			btn_ret.add_theme_font_size_override("font_size", 10)
			btn_ret.text = "🛡 Retenir"
			btn_ret.add_theme_stylebox_override("normal", _make_box(Color(0.50, 0.14, 0.14), Color(1.0, 0.52, 0.34), 1, 3))
			btn_ret.pressed.connect(select_restrain)
			react_h.add_child(btn_ret)
	else:
		# Corps & Pied Fiche Survolée (droite) — même structure visuelle
		var mid_box: PanelContainer = PanelContainer.new()
		mid_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mid_box.add_theme_stylebox_override("panel", _make_box(Color(0.10, 0.10, 0.13, 0.95), Color(0.32, 0.34, 0.40), 1, 6))
		parent.add_child(mid_box)

		var mid_v: VBoxContainer = VBoxContainer.new()
		mid_v.add_theme_constant_override("separation", 4)
		mid_box.add_child(mid_v)

		var l_det: Label = Label.new()
		l_det.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l_det.add_theme_font_size_override("font_size", 11)
		if kind == "ally":
			var eq_var: Variant = sheet.get("equipped_items", [])
			var eq_str: String = ", ".join(eq_var as Array) if eq_var is Array and not (eq_var as Array).is_empty() else "Matériel léger"
			var cr_line: String = ("\n🔥 Crise : %s (+%dc)" % [str(sheet.get("crisis_label", "")), int(sheet.get("crisis_ticks", 0))]) if bool(sheet.get("in_crisis", false)) else ""
			l_det.text = "Spécialité : %s\nMatos : %s%s" % [str(sheet.get("specialty_name", "")), eq_str, cr_line]
			l_det.add_theme_color_override("font_color", Color(0.90, 0.90, 0.86))
		else:
			l_det.text = "Intention : %s\n%s" % [str(sheet.get("intent_label", "")), str(sheet.get("bark", ""))]
			l_det.add_theme_color_override("font_color", Color(0.96, 0.88, 0.82))
		mid_v.add_child(l_det)

		var l_pv_tgt: Label = Label.new()
		l_pv_tgt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l_pv_tgt.add_theme_font_size_override("font_size", 11)
		var dist_str: String = ""
		var ent_act_v: Variant = _timeline.call("get_active_turn_entity")
		if ent_act_v is Dictionary:
			var ent_act: Dictionary = ent_act_v as Dictionary
			var ak_act: String = str(ent_act.get("kind", ""))
			var aid_act: String = str(ent_act.get("id", ""))
			if aid_act != "" and not (ak_act == kind and aid_act == eid):
				var d_val: int = int(_timeline.call("get_distance_between", ak_act, aid_act, kind, eid))
				if d_val >= 0:
					dist_str = "Dist. : %d case(s) · " % d_val
		if _pending_kind != "":
			var k_ok: bool = ((_pending_target_kind == "enemy" and kind == "enemy") or ((_pending_target_kind == "ally" or _pending_target_kind == "ally_crisis") and kind == "ally"))
			if k_ok and _pending_valid_targets.has(eid):
				var pv_res: Dictionary = {}
				if _pending_kind == "action":
					var pva: Variant = _timeline.call("preview_player_action_on", _pending_id, eid)
					if pva is Dictionary:
						pv_res = pva as Dictionary
				elif _pending_kind == "interrupt":
					var pvi: Variant = _timeline.call("preview_interruption_on", _pending_id, eid)
					if pvi is Dictionary:
						pv_res = pvi as Dictionary
				elif _pending_kind == "restrain":
					var pvr: Variant = _timeline.call("preview_restrain", eid)
					if pvr is Dictionary:
						pv_res = pvr as Dictionary
				var pct_v: int = int(pv_res.get("chance_pct", 0))
				var pct_s: String = ("🎲 %d%% · " % pct_v) if pct_v > 0 else ""
				var warn_s: String = ""
				if bool(pv_res.get("counter_warning", false)):
					warn_s = "\n⚠ %s" % str(pv_res.get("counter_label", "INTERCEPTION / CONTRE PRÊT !"))
				elif bool(pv_res.get("is_flaw", false)):
					warn_s = "\n⚠ FAILLE (%s %+d)" % [str(pv_res.get("skill_name", "")), int(pv_res.get("skill_val", -1))]
				l_pv_tgt.text = "🎯 CIBLE VALIDE (%s%s)%s%s\n▸ Clic gauche sur le pion pour valider" % [dist_str, pct_s, str(pv_res.get("summary", "")), warn_s]
				l_pv_tgt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
			elif _pending_kind == "action" and kind == "enemy":
				var pva_bad: Variant = _timeline.call("preview_player_action_on", _pending_id, eid)
				var bad_r: String = str((pva_bad as Dictionary).get("reason", "Hors portée / non ciblable")) if pva_bad is Dictionary else "Non ciblable"
				l_pv_tgt.text = "%s🚫 %s" % [dist_str, bad_r]
				l_pv_tgt.add_theme_color_override("font_color", Color(0.95, 0.56, 0.44))
			else:
				l_pv_tgt.text = "%sNon ciblable pour l'option sélectionnée." % dist_str
				l_pv_tgt.add_theme_color_override("font_color", Color(0.62, 0.64, 0.70))
		else:
			var stun_tag: String = "💫 ASSOMMÉ · " if bool(sheet.get("stunned", false)) else ""
			l_pv_tgt.text = "%s%sProchain tour dans +%d cran(s)." % [dist_str, stun_tag, int(sheet.get("next_tick", 0))]
			l_pv_tgt.add_theme_color_override("font_color", Color(0.86, 0.74, 1.0) if bool(sheet.get("stunned", false)) else Color(0.70, 0.78, 0.88))
		mid_v.add_child(l_pv_tgt)

func _rebuild_minutes_panel(is_waiting: bool, step_lbl: String) -> void:
	var is_cw_min: bool = bool(_timeline.call("is_charge_window_active"))
	var is_auto_sl: bool = bool(_timeline.get("auto_sliding_tick"))
	if is_cw_min:
		_lbl_minutes_status.text = "⚡ CHARGE PNJ — INTERCEPTE OU ENCAISSE !"
		_lbl_minutes_status.add_theme_color_override("font_color", Color(1.0, 0.36, 0.32))
	elif _pending_kind != "":
		_lbl_minutes_status.text = "🎯 Clique le pion ciblé sur la scène"
		_lbl_minutes_status.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	elif is_waiting and is_auto_sl:
		_lbl_minutes_status.text = "⏩ Glissement automatique des crans…"
		_lbl_minutes_status.add_theme_color_override("font_color", Color(0.42, 0.88, 0.96))
	elif is_waiting:
		_lbl_minutes_status.text = "BEAT PRÊT ([Espace])"
		_lbl_minutes_status.add_theme_color_override("font_color", Color(0.98, 0.72, 0.24))
	else:
		_lbl_minutes_status.text = "Tour PJ — Case bleue (PM) ou Action [1–9]"
		_lbl_minutes_status.add_theme_color_override("font_color", Color(0.70, 0.88, 0.74))

	var bark_txt: String = _bark_override_text
	if bark_txt == "":
		var log_var: Variant = _timeline.get("combat_log")
		if log_var is Array and not (log_var as Array).is_empty():
			bark_txt = str((log_var as Array)[(log_var as Array).size() - 1])
	_lbl_bark.text = "▸ " + bark_txt

	var log_arr_var: Variant = _timeline.get("combat_log")
	if log_arr_var is Array:
		var lines: Array[String] = []
		for lv in (log_arr_var as Array):
			lines.append("▸ " + str(lv))
		_lbl_log.text = "\n".join(lines)
		_minutes_scroll.set_deferred("scroll_vertical", 99999)

	_btn_cancel_target.visible = (_pending_kind != "")
	if is_waiting and not is_cw_min and _pending_kind == "":
		_btn_step.disabled = false
		if is_auto_sl:
			_btn_step.text = "⏩ %s" % step_lbl
			_btn_step.add_theme_stylebox_override("normal", _make_box(Color(0.10, 0.20, 0.26), Color(0.36, 0.78, 0.94), 1, 4))
		else:
			_btn_step.text = "[Espace] %s ▶" % step_lbl
			_btn_step.add_theme_stylebox_override("normal", _make_box(Color(0.46, 0.18, 0.10), Color(0.98, 0.72, 0.24), 2, 4))
	else:
		_btn_step.disabled = true
		_btn_step.text = "Alerte Charge (10 s) en cours…" if is_cw_min else ("Sélectionne un pion sur la scène…" if _pending_kind != "" else "Case bleue (PM) · Action [1–9] · ⚡")
		_btn_step.add_theme_stylebox_override("normal", _make_box(Color(0.14, 0.14, 0.18), Color(0.36, 0.38, 0.44), 1, 4))

func _make_box(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb

## Applique un style visuel par niveau d'action (+1c Rapide, +2c Standard, +3c Lourde) avec liseré gauche 4 px.
func _apply_action_level_style(btn: Button, cost_tick: int, is_disabled: bool, is_flaw: bool) -> void:
	var accent: Color = Color(0.22, 0.90, 0.76)
	var bg_norm: Color = Color(0.06, 0.19, 0.19, 0.96)
	var bg_hov: Color = Color(0.10, 0.27, 0.27, 0.98)
	var bg_dis: Color = Color(0.05, 0.11, 0.12, 0.78)
	var bd_dis: Color = Color(0.16, 0.50, 0.44, 0.65)
	var fg_norm: Color = Color(0.84, 1.0, 0.96)
	var fg_dis: Color = Color(0.52, 0.74, 0.70, 0.80)
	if cost_tick == 2:
		accent = Color(0.38, 0.66, 0.98)
		bg_norm = Color(0.08, 0.13, 0.22, 0.96)
		bg_hov = Color(0.13, 0.20, 0.32, 0.98)
		bg_dis = Color(0.06, 0.09, 0.14, 0.78)
		bd_dis = Color(0.24, 0.38, 0.58, 0.65)
		fg_norm = Color(0.88, 0.94, 1.0)
		fg_dis = Color(0.56, 0.65, 0.78, 0.80)
	elif cost_tick >= 3:
		accent = Color(0.98, 0.54, 0.16)
		bg_norm = Color(0.22, 0.12, 0.05, 0.96)
		bg_hov = Color(0.31, 0.17, 0.07, 0.98)
		bg_dis = Color(0.13, 0.08, 0.05, 0.78)
		bd_dis = Color(0.56, 0.33, 0.14, 0.65)
		fg_norm = Color(1.0, 0.90, 0.78)
		fg_dis = Color(0.76, 0.62, 0.50, 0.80)

	var make_lvl_sb: Callable = func(bg: Color, bd: Color) -> StyleBoxFlat:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = bd
		sb.border_width_left = 4
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.content_margin_left = 6
		sb.content_margin_right = 4
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		return sb

	if is_flaw and not is_disabled:
		btn.add_theme_stylebox_override("normal", make_lvl_sb.call(Color(0.20, 0.09, 0.10, 0.96), accent) as StyleBoxFlat)
		btn.add_theme_stylebox_override("hover", make_lvl_sb.call(Color(0.28, 0.12, 0.13, 0.98), Color(0.96, 0.42, 0.40)) as StyleBoxFlat)
		btn.add_theme_stylebox_override("pressed", make_lvl_sb.call(Color(0.34, 0.14, 0.15, 0.98), accent) as StyleBoxFlat)
		btn.add_theme_color_override("font_color", Color(1.0, 0.62, 0.58))
	else:
		btn.add_theme_stylebox_override("normal", make_lvl_sb.call(bg_norm, accent) as StyleBoxFlat)
		btn.add_theme_stylebox_override("hover", make_lvl_sb.call(bg_hov, accent.lightened(0.15)) as StyleBoxFlat)
		btn.add_theme_stylebox_override("pressed", make_lvl_sb.call(bg_hov.lightened(0.08), Color.WHITE) as StyleBoxFlat)
		btn.add_theme_color_override("font_color", fg_norm)
	btn.add_theme_stylebox_override("disabled", make_lvl_sb.call(bg_dis, bd_dis) as StyleBoxFlat)
	btn.add_theme_color_override("font_disabled_color", fg_dis)

func _load_texture_safe(res_path: String) -> Texture2D:
	return DataLoader.load_texture_safe(res_path)
