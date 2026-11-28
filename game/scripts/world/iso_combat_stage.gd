## Sous-système pur d'affichage, ciblage et interpolation de la scène tactique isométrique 8x8.
class_name IsoCombatStage
extends RefCounted

const PawnActorScript: GDScript = preload("res://scripts/world/pawn_actor.gd")

## Gère les entrées souris/survol/clic sur le plateau tactique de combat.
static func handle_combat_input(view: Node2D, event: InputEvent) -> void:
	var grid_w: int = int(view.get("grid_w"))
	var grid_h: int = int(view.get("grid_h"))
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.position.y < 126.0 or mm.position.y > 478.0:
			var need_redraw_out: bool = false
			if (view.get("_combat_hovered_cell") as Vector2i) != Vector2i(-1, -1):
				view.set("_combat_hovered_cell", Vector2i(-1, -1))
				need_redraw_out = true
			if str(view.get("_combat_hovered_kind")) != "" or str(view.get("_combat_hovered_id")) != "":
				view.set("_combat_hovered_kind", "")
				view.set("_combat_hovered_id", "")
				view.combat_actor_hovered.emit("", "")
				need_redraw_out = true
			if need_redraw_out:
				view.call("refresh_combat_stage")
			return
		var world_pos: Vector2 = view.get_canvas_transform().affine_inverse() * mm.position
		var iso_f: Vector2 = view.call("screen_to_iso", world_pos) as Vector2
		var cgx: int = int(floor(iso_f.x))
		var cgy: int = int(floor(iso_f.y))
		var new_cell: Vector2i = Vector2i(cgx, cgy) if (cgx >= 0 and cgx < grid_w and cgy >= 1 and cgy < grid_h) else Vector2i(-1, -1)
		var cell_changed: bool = (new_cell != (view.get("_combat_hovered_cell") as Vector2i))
		view.set("_combat_hovered_cell", new_cell)

		var hit_entries: Array[Dictionary] = view.get("_combat_hit_entries") as Array[Dictionary]
		var hit: Dictionary = pick_combat_actor_at(hit_entries, world_pos)
		var hk: String = str(hit.get("kind", ""))
		var hid: String = str(hit.get("id", ""))
		if hk != str(view.get("_combat_hovered_kind")) or hid != str(view.get("_combat_hovered_id")):
			view.set("_combat_hovered_kind", hk)
			view.set("_combat_hovered_id", hid)
			view.call("refresh_combat_stage")
			view.combat_actor_hovered.emit(hk, hid)
		elif cell_changed:
			view.queue_redraw()
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			view.combat_cancel_requested.emit()
			view.get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if mb.position.y < 126.0 or mb.position.y > 478.0:
				return
			var click_world: Vector2 = view.get_canvas_transform().affine_inverse() * mb.position
			var hit_entries_c: Array[Dictionary] = view.get("_combat_hit_entries") as Array[Dictionary]
			var hit_c: Dictionary = pick_combat_actor_at(hit_entries_c, click_world)
			if not hit_c.is_empty():
				view.combat_actor_clicked.emit(str(hit_c.get("kind", "")), str(hit_c.get("id", "")))
				AudioRadio.play_cassette_click()
				view.get_viewport().set_input_as_handled()
				return
			var click_iso: Vector2 = view.call("screen_to_iso", click_world) as Vector2
			var gx_c: int = int(floor(click_iso.x))
			var gy_c: int = int(floor(click_iso.y))
			if gx_c >= 0 and gx_c < grid_w and gy_c >= 1 and gy_c < grid_h:
				view.combat_cell_clicked.emit(gx_c, gy_c)
				view.get_viewport().set_input_as_handled()

## Retourne l'acteur de combat le plus au premier plan sous world_pos.
static func pick_combat_actor_at(hit_entries: Array[Dictionary], world_pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_y: float = -99999.0
	for he in hit_entries:
		var sp: Vector2 = he.get("screen", Vector2.ZERO) as Vector2
		var hh: float = float(he.get("hit_h", 132.0))
		var rect: Rect2 = Rect2(sp.x - 38.0, sp.y - hh, 76.0, hh + 14.0)
		if rect.has_point(world_pos) and sp.y > best_y:
			best_y = sp.y
			best = he
	return best

## Interpole visuellement les positions des pions sur la grille 8x8 pendant le combat.
static func step_visual_interpolation(timeline: Node, visual_grid: Dictionary, delta: float) -> void:
	if timeline == null or not bool(timeline.get("active")):
		return
	var speed: float = delta * 7.8
	var allies_var: Variant = timeline.get("allies")
	if allies_var is Array:
		for av in (allies_var as Array):
			if av is Dictionary and bool((av as Dictionary).get("present", false)):
				var ad: Dictionary = av as Dictionary
				var cid: String = str(ad.get("char_id", ""))
				var key: String = "ally:" + cid
				var tgt: Vector2 = Vector2(float(int(ad.get("grid_x", 3))) + 0.5, float(int(ad.get("grid_y", 6))) + 0.5)
				if visual_grid.has(key):
					var cur_v: Variant = visual_grid.get(key, tgt)
					var cur: Vector2 = cur_v if cur_v is Vector2 else tgt
					visual_grid[key] = cur.move_toward(tgt, speed)
				else:
					visual_grid[key] = tgt
	var enemies_var: Variant = timeline.get("enemies")
	if enemies_var is Array:
		for ev in (enemies_var as Array):
			if ev is Dictionary and not bool((ev as Dictionary).get("defeated", false)):
				var ed: Dictionary = ev as Dictionary
				var eid: String = str(ed.get("id", ""))
				var ekey: String = "enemy:" + eid
				var etgt: Vector2 = Vector2(float(int(ed.get("grid_x", 4))) + 0.5, float(int(ed.get("grid_y", 2))) + 0.5)
				if visual_grid.has(ekey):
					var ecur_v: Variant = visual_grid.get(ekey, etgt)
					var ecur: Vector2 = ecur_v if ecur_v is Vector2 else etgt
					visual_grid[ekey] = ecur.move_toward(etgt, speed)
				else:
					visual_grid[ekey] = etgt

## Dessine le quadrillage isométrique 8x8, les cases de déplacement, les couronnes de portée et la flèche de Charge.
static func draw_combat_iso_grid(view: Node2D) -> void:
	var grid_w: int = int(view.get("grid_w"))
	var grid_h: int = int(view.get("grid_h"))
	var blocked_cells: Dictionary = view.get("_blocked_cells") as Dictionary
	var timeline: Node = view.get("_combat_timeline") as Node
	var pulse_time: float = float(view.get("_pulse_time"))
	var combat_hovered_kind: String = str(view.get("_combat_hovered_kind"))
	var combat_hovered_id: String = str(view.get("_combat_hovered_id"))
	var combat_ext_hovered_kind: String = str(view.get("_combat_ext_hovered_kind"))
	var combat_ext_hovered_id: String = str(view.get("_combat_ext_hovered_id"))
	var combat_target_kind: String = str(view.get("_combat_target_kind"))
	var combat_action_id: String = str(view.get("_combat_action_id"))
	var combat_hovered_cell: Vector2i = view.get("_combat_hovered_cell") as Vector2i
	var hit_entries: Array[Dictionary] = view.get("_combat_hit_entries") as Array[Dictionary]

	for gy in range(grid_h):
		for gx in range(grid_w):
			var fill_col: Color = Color(0.06, 0.08, 0.12, 0.16)
			var line_col: Color = Color(0.84, 0.88, 0.96, 0.22)
			if gy == 0 or blocked_cells.has("%d,%d" % [gx, gy]):
				fill_col = Color(0.04, 0.04, 0.06, 0.24)
				line_col = Color(0.45, 0.48, 0.54, 0.16)
			view.call("_draw_iso_tile", gx, gy, fill_col, line_col, 1.0)

	# 0. Couverts tactiques et objets interactifs du décor sur la grille 8x8
	if timeline != null:
		var cov_var: Variant = timeline.get("cover_tiles")
		if cov_var is Array:
			for cv in (cov_var as Array):
				if cv is Dictionary:
					var cd: Dictionary = cv as Dictionary
					var cx_c: int = int(cd.get("x", 0))
					var cy_c: int = int(cd.get("y", 1))
					var blk_c: bool = bool(cd.get("blocks_movement", false))
					var c_fill: Color = Color(0.18, 0.46, 0.34, 0.42 if blk_c else 0.26)
					var c_line: Color = Color(0.36, 0.86, 0.58, 0.85 if blk_c else 0.65)
					view.call("_draw_iso_tile", cx_c, cy_c, c_fill, c_line, 2.0 if blk_c else 1.5)
					var sc_cov: Vector2 = view.call("iso_to_screen", float(cx_c) + 0.5, float(cy_c) + 0.5) as Vector2
					view.draw_string(ThemeDB.fallback_font, sc_cov + Vector2(-8.0, 4.0), "🛡", HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Color(0.68, 0.98, 0.78))

		var inter_var: Variant = timeline.get("combat_interactables")
		if inter_var is Array:
			var pulse_i: float = 0.28 + 0.12 * sin(pulse_time * 4.5)
			for iv in (inter_var as Array):
				if iv is Dictionary and not bool((iv as Dictionary).get("used", false)):
					var id_d: Dictionary = iv as Dictionary
					var ix_i: int = int(id_d.get("x", 0))
					var iy_i: int = int(id_d.get("y", 1))
					view.call("_draw_iso_tile", ix_i, iy_i, Color(0.95, 0.66, 0.18, pulse_i), Color(1.0, 0.84, 0.32, 0.92), 2.2)
					var sc_int: Vector2 = view.call("iso_to_screen", float(ix_i) + 0.5, float(iy_i) + 0.5) as Vector2
					view.draw_string(ThemeDB.fallback_font, sc_int + Vector2(-42.0, -8.0), "⚙ " + str(id_d.get("label", "Objet")), HORIZONTAL_ALIGNMENT_CENTER, 92, 10, Color(1.0, 0.92, 0.54))

	var eff_h_kind: String = combat_hovered_kind if combat_hovered_id != "" else combat_ext_hovered_kind
	var eff_h_id: String = combat_hovered_id if combat_hovered_id != "" else combat_ext_hovered_id
	var active_ent: Dictionary = {}
	if timeline != null:
		var ae_var: Variant = timeline.call("get_active_turn_entity")
		if ae_var is Dictionary:
			active_ent = ae_var as Dictionary
	var act_k: String = str(active_ent.get("kind", ""))
	var act_id: String = str(active_ent.get("id", ""))

	# 1. Couronne de portée si action ciblée sélectionnée
	if timeline != null and combat_target_kind == "enemy" and combat_action_id != "" and act_k == "ally" and act_id != "":
		var rng_var: Variant = timeline.call("get_action_range", combat_action_id)
		var rng_d: Dictionary = rng_var as Dictionary if rng_var is Dictionary else {}
		var min_r: int = int(rng_d.get("min", 0))
		var max_r: int = int(rng_d.get("max", 0))
		if max_r > 0:
			var ap_var: Variant = timeline.call("get_entity_grid_pos", "ally", act_id)
			var ap: Vector2i = ap_var if ap_var is Vector2i else Vector2i(3, 6)
			var act_def_r: Dictionary = DataLoader.get_combat_action_def(combat_action_id)
			var is_close_or_charge: bool = (str(act_def_r.get("movement_mode", "")) == "charge" or max_r <= 1)
			var r_col: Color = Color(0.98, 0.56, 0.20) if is_close_or_charge else Color(0.32, 0.88, 0.72)
			for gy2 in range(1, grid_h):
				for gx2 in range(grid_w):
					var d_tile: int = maxi(absi(gx2 - ap.x), absi(gy2 - ap.y))
					if d_tile >= min_r and d_tile <= max_r:
						view.call("_draw_iso_tile", gx2, gy2, Color(r_col.r, r_col.g, r_col.b, 0.10), Color(r_col.r, r_col.g, r_col.b, 0.34), 1.2)

	# 2. Cases bleues accessibles par PM pendant le tour PJ (hors mode ciblage et alerte charge)
	if timeline != null and combat_target_kind == "":
		var reach_var: Variant = timeline.call("get_reachable_cells_for_active_ally")
		if reach_var is Dictionary:
			var reach_d: Dictionary = reach_var as Dictionary
			for rk_var in reach_d.keys():
				var parts: PackedStringArray = str(rk_var).split(",")
				if parts.size() >= 2:
					var rx: int = int(parts[0])
					var ry: int = int(parts[1])
					var is_h_cell: bool = (combat_hovered_cell.x == rx and combat_hovered_cell.y == ry)
					var a_fill: float = 0.36 if is_h_cell else 0.18
					view.call("_draw_iso_tile", rx, ry, Color(0.24, 0.68, 0.98, a_fill), Color(0.42, 0.88, 1.0, 0.75 if is_h_cell else 0.48), 2.0 if is_h_cell else 1.4)

	# 3. Anneaux d'acteurs (actif, survolé, ciblable, assommé, charge)
	var charging_eid: String = ""
	var is_charge_win: bool = (timeline != null and bool(timeline.call("is_charge_window_active")))
	var charge_data: Dictionary = {}
	if is_charge_win:
		var ch_v: Variant = timeline.get("pending_enemy_charge")
		if ch_v is Dictionary:
			charge_data = ch_v as Dictionary
			charging_eid = str(charge_data.get("enemy_id", ""))

	for he in hit_entries:
		var k: String = str(he.get("kind", ""))
		var eid: String = str(he.get("id", ""))
		var gpos: Vector2 = he.get("grid", Vector2.ZERO) as Vector2
		var cx: int = clampi(int(floor(gpos.x)), 0, grid_w - 1)
		var cy: int = clampi(int(floor(gpos.y)), 0, grid_h - 1)
		var is_a: bool = (k == act_k and eid == act_id)
		var is_h: bool = (k == eff_h_kind and eid == eff_h_id)
		var is_t: bool = bool(view.call("_is_combat_targetable", k, eid))
		var is_ch: bool = (k == "enemy" and eid == charging_eid)
		if is_a or is_h or is_t or is_ch:
			var dcol: Color = Color(1.0, 0.84, 0.24)
			if is_ch:
				dcol = Color(1.0, 0.24, 0.22)
			elif is_h:
				dcol = Color(1.0, 0.94, 0.56)
			elif is_t and not is_a:
				dcol = Color(0.98, 0.28, 0.28) if k == "enemy" else Color(0.32, 0.88, 0.96)
			view.call("_draw_iso_tile", cx, cy, Color(dcol.r, dcol.g, dcol.b, 0.24), dcol, 2.4)

	# 4. Aperçu case d'atterrissage Charge PJ -> PNJ survolé
	var is_charge_mode: bool = (str(DataLoader.get_combat_action_def(combat_action_id).get("movement_mode", "")) == "charge")
	if timeline != null and is_charge_mode and eff_h_kind == "enemy" and bool(view.call("_is_combat_targetable", "enemy", eff_h_id)) and act_k == "ally":
		var ap2_v: Variant = timeline.call("get_entity_grid_pos", "ally", act_id)
		var ep2_v: Variant = timeline.call("get_entity_grid_pos", "enemy", eff_h_id)
		var ap2: Vector2i = ap2_v if ap2_v is Vector2i else Vector2i(3, 6)
		var ep2: Vector2i = ep2_v if ep2_v is Vector2i else Vector2i(4, 2)
		var land_v: Variant = timeline.call("find_closest_adjacent_cell", ap2.x, ap2.y, ep2.x, ep2.y, "ally", act_id)
		var land: Vector2i = land_v if land_v is Vector2i else Vector2i(-1, -1)
		if land.x >= 0:
			view.call("_draw_iso_tile", land.x, land.y, Color(1.0, 0.82, 0.24, 0.34), Color(1.0, 0.90, 0.36, 0.95), 2.6)
			var sc_from_p: Vector2 = view.call("iso_to_screen", float(ap2.x) + 0.5, float(ap2.y) + 0.5) as Vector2
			var sc_to_p: Vector2 = view.call("iso_to_screen", float(land.x) + 0.5, float(land.y) + 0.5) as Vector2
			view.call("_draw_iso_arrow", sc_from_p, sc_to_p, Color(1.0, 0.84, 0.24, 0.92), 3.0)

	# 5. Alerte visuelle Charge PNJ (flèche rouge trajectoire pendant la fenêtre 10 s)
	if is_charge_win and not charge_data.is_empty():
		var fx: int = int(charge_data.get("from_x", 4))
		var fy: int = int(charge_data.get("from_y", 2))
		var tx: int = int(charge_data.get("to_x", 4))
		var ty: int = int(charge_data.get("to_y", 5))
		var px_t: int = int(charge_data.get("target_x", 3))
		var py_t: int = int(charge_data.get("target_y", 6))
		var pulse_a: float = 0.32 + 0.14 * sin(pulse_time * 8.0)
		view.call("_draw_iso_tile", tx, ty, Color(0.98, 0.22, 0.20, pulse_a), Color(1.0, 0.32, 0.28, 0.96), 2.8)
		view.call("_draw_iso_tile", px_t, py_t, Color(1.0, 0.52, 0.18, 0.26), Color(1.0, 0.68, 0.26, 0.90), 2.4)
		var sc_from: Vector2 = view.call("iso_to_screen", float(fx) + 0.5, float(fy) + 0.5) as Vector2
		var sc_land: Vector2 = view.call("iso_to_screen", float(tx) + 0.5, float(ty) + 0.5) as Vector2
		view.call("_draw_iso_arrow", sc_from, sc_land, Color(1.0, 0.26, 0.24, 0.96), 4.0)

## Déploie les héros présents et les PNJ à leurs vraies coordonnées tactiques avec interpolation visuelle.
static func sync_combat_pawns(view: Node2D) -> void:
	var hit_entries: Array[Dictionary] = view.get("_combat_hit_entries") as Array[Dictionary]
	hit_entries.clear()
	var current_loc_id: String = str(view.get("current_loc_id"))
	var loc: Dictionary = DataLoader.get_location(current_loc_id)
	var is_night: bool = (GameState.phase == "night")
	var low_moral: bool = GameState.get_lowest_moral() <= 40

	var screen_lights: Array[Dictionary] = []
	var raw_lights: Variant = loc.get("lights", [])
	if raw_lights is Array:
		for lv in (raw_lights as Array):
			if lv is Dictionary:
				var ld: Dictionary = lv as Dictionary
				var lpos: Vector2 = view.call("iso_to_screen", float(ld.get("grid_x", 0.0)), float(ld.get("grid_y", 0.0))) as Vector2
				screen_lights.append({
					"screen_pos": lpos,
					"radius": float(ld.get("radius", 320.0)),
					"strength": float(ld.get("strength", 1.0))
				})

	var npc_actors: Dictionary = view.get("_npc_actors") as Dictionary
	var pawn_actors: Dictionary = view.get("_pawn_actors") as Dictionary
	var enemy_actors: Dictionary = view.get("_combat_enemy_actors") as Dictionary
	var pawn_container: Node2D = view.get("_pawn_container") as Node2D
	var timeline: Node = view.get("_combat_timeline") as Node
	var visual_grid: Dictionary = view.get("_combat_visual_grid") as Dictionary
	var pulse_time: float = float(view.get("_pulse_time"))
	var combat_target_kind: String = str(view.get("_combat_target_kind"))
	var combat_hovered_kind: String = str(view.get("_combat_hovered_kind"))
	var combat_hovered_id: String = str(view.get("_combat_hovered_id"))
	var combat_ext_hovered_kind: String = str(view.get("_combat_ext_hovered_kind"))
	var combat_ext_hovered_id: String = str(view.get("_combat_ext_hovered_id"))

	for nkey_var in npc_actors.keys():
		var nvar: Variant = npc_actors.get(nkey_var, null)
		if nvar is Node2D:
			(nvar as Node2D).visible = false
	for pkey_var in pawn_actors.keys():
		var pvar: Variant = pawn_actors.get(pkey_var, null)
		if pvar is Node2D:
			(pvar as Node2D).visible = false
	for ekey_var in enemy_actors.keys():
		var evar: Variant = enemy_actors.get(ekey_var, null)
		if evar is Node2D:
			(evar as Node2D).visible = false

	var active_ent: Dictionary = {}
	var ae_var: Variant = timeline.call("get_active_turn_entity")
	if ae_var is Dictionary:
		active_ent = ae_var as Dictionary
	var act_kind: String = str(active_ent.get("kind", ""))
	var act_id: String = str(active_ent.get("id", ""))
	var charging_eid: String = ""
	if bool(timeline.call("is_charge_window_active")):
		var ch_v2: Variant = timeline.get("pending_enemy_charge")
		if ch_v2 is Dictionary:
			charging_eid = str((ch_v2 as Dictionary).get("enemy_id", ""))
	var eff_h_kind: String = combat_hovered_kind if combat_hovered_id != "" else combat_ext_hovered_kind
	var eff_h_id: String = combat_hovered_id if combat_hovered_id != "" else combat_ext_hovered_id
	var target_h: float = 126.0

	# 1. Héros présents
	var allies_var: Variant = timeline.get("allies")
	if allies_var is Array:
		for av in (allies_var as Array):
			if not (av is Dictionary):
				continue
			var al: Dictionary = av as Dictionary
			if not bool(al.get("present", false)):
				continue
			var cid: String = str(al.get("char_id", ""))
			var cdef: Dictionary = DataLoader.get_character(cid)
			var st: Dictionary = GameState.get_member_state(cid)
			var col: Color = Color.html(str(cdef.get("color_hex", "#f28c28")))
			var gx_log: float = float(int(al.get("grid_x", 3))) + 0.5
			var gy_log: float = float(int(al.get("grid_y", 6))) + 0.5
			var akey: String = "ally:" + cid
			var gx_vis: float = gx_log
			var gy_vis: float = gy_log
			if visual_grid.has(akey):
				var vpos_v: Variant = visual_grid.get(akey, Vector2(gx_log, gy_log))
				if vpos_v is Vector2:
					gx_vis = (vpos_v as Vector2).x
					gy_vis = (vpos_v as Vector2).y
			else:
				visual_grid[akey] = Vector2(gx_log, gy_log)
			var pos: Vector2 = view.call("iso_to_screen", gx_vis, gy_vis) as Vector2

			var actor: Node2D = null
			if pawn_actors.has(cid):
				var a_var: Variant = pawn_actors.get(cid, null)
				if a_var is Node2D:
					actor = a_var as Node2D
			if actor == null:
				actor = PawnActorScript.new()
				pawn_container.add_child(actor)
				pawn_actors[cid] = actor

			var pawn_tex: Texture2D = GameState.get_character_pawn_texture(cid)
			var base_name: String = str(cdef.get("name", cid)).split(" ")[0]
			actor.visible = true
			actor.position = pos
			actor.z_index = clampi(int(pos.y), -3500, 3500)
			if pawn_tex != null:
				actor.call("setup_character", pawn_tex, base_name, col, target_h)
			else:
				var ptex_fb: Texture2D = view.call("_load_texture_safe", str(cdef.get("portrait", ""))) as Texture2D
				actor.call("setup_standee_character", ptex_fb, base_name, col, target_h)

			var is_a: bool = (act_kind == "ally" and act_id == cid)
			var is_t: bool = bool(view.call("_is_combat_targetable", "ally", cid))
			var is_h: bool = (eff_h_kind == "ally" and eff_h_id == cid)
			var is_dim: bool = (combat_target_kind != "" and not is_t and not is_a)
			var is_stun: bool = bool(al.get("stunned", false))
			var state_str: String = "stress" if bool(st.get("stress_active", false)) else ("interacting" if is_a else "idle")
			actor.call("update_state", state_str, is_night, low_moral, screen_lights)
			actor.call("set_combat_highlight", is_a, is_t, is_h, is_dim, "ally", pulse_time, is_stun, false)
			hit_entries.append({
				"kind": "ally",
				"id": cid,
				"grid": Vector2(gx_log, gy_log),
				"screen": pos,
				"hit_h": target_h + 10.0,
				"actor": actor
			})

	# 2. PNJ ennemis actifs
	var enemies_var: Variant = timeline.get("enemies")
	if enemies_var is Array:
		for ev in (enemies_var as Array):
			if not (ev is Dictionary):
				continue
			var en: Dictionary = ev as Dictionary
			if bool(en.get("defeated", false)):
				continue
			var eid: String = str(en.get("id", ""))
			var gxe_log: float = float(int(en.get("grid_x", 4))) + 0.5
			var gye_log: float = float(int(en.get("grid_y", 2))) + 0.5
			var ekey: String = "enemy:" + eid
			var gxe_vis: float = gxe_log
			var gye_vis: float = gye_log
			if visual_grid.has(ekey):
				var evpos_v: Variant = visual_grid.get(ekey, Vector2(gxe_log, gye_log))
				if evpos_v is Vector2:
					gxe_vis = (evpos_v as Vector2).x
					gye_vis = (evpos_v as Vector2).y
			else:
				visual_grid[ekey] = Vector2(gxe_log, gye_log)
			var epos: Vector2 = view.call("iso_to_screen", gxe_vis, gye_vis) as Vector2

			var e_actor: Node2D = null
			if enemy_actors.has(eid):
				var ea_var: Variant = enemy_actors.get(eid, null)
				if ea_var is Node2D:
					e_actor = ea_var as Node2D
			if e_actor == null:
				e_actor = PawnActorScript.new()
				pawn_container.add_child(e_actor)
				enemy_actors[eid] = e_actor

			var e_name: String = str(en.get("name", eid))
			var e_app_var: Variant = en.get("appearance", {})
			var e_app: Dictionary = e_app_var as Dictionary if e_app_var is Dictionary else {}
			var e_tex: Texture2D = DataLoader.get_appearance_pawn_texture(e_app)
			var e_col: Color = Color(0.88, 0.24, 0.24)
			e_actor.visible = true
			e_actor.position = epos
			e_actor.z_index = clampi(int(epos.y), -3500, 3500)
			if e_tex != null:
				e_actor.call("setup_character", e_tex, e_name, e_col, target_h)
			else:
				var e_port: Texture2D = view.call("_load_texture_safe", str(en.get("portrait", ""))) as Texture2D
				e_actor.call("setup_standee_character", e_port, e_name, e_col, target_h)

			var e_is_a: bool = (act_kind == "enemy" and act_id == eid)
			var e_is_t: bool = bool(view.call("_is_combat_targetable", "enemy", eid))
			var e_is_h: bool = (eff_h_kind == "enemy" and eff_h_id == eid)
			var e_is_dim: bool = (combat_target_kind != "" and not e_is_t and not e_is_a)
			var e_is_stun: bool = bool(en.get("stunned", false))
			var e_is_ch: bool = (eid == charging_eid)
			e_actor.call("update_state", "idle", is_night, low_moral, screen_lights)
			e_actor.call("set_combat_highlight", e_is_a, e_is_t, e_is_h, e_is_dim, "enemy", pulse_time, e_is_stun, e_is_ch)
			hit_entries.append({
				"kind": "enemy",
				"id": eid,
				"grid": Vector2(gxe_log, gye_log),
				"screen": epos,
				"hit_h": target_h + 10.0,
				"actor": e_actor
			})
