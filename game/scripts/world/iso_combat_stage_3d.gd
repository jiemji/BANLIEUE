## Sous-système pur d'affichage 3D, ciblage et interpolation de la scène tactique 8x8.
class_name IsoCombatStage3D
extends RefCounted

const PawnActor3DScript: GDScript = preload("res://scripts/world/pawn_actor_3d.gd")
const Prop3DFactoryScript: GDScript = preload("res://scripts/world/prop_3d_factory.gd")
const CombatTileMaterial: ShaderMaterial = preload("res://shaders/combat_tile_3d_material.tres")

static func handle_combat_input(view: Node3D, event: InputEvent) -> void:
	var grid_w: int = int(view.get("grid_w"))
	var grid_h: int = int(view.get("grid_h"))
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if bool(view.get("_combat_pan_dragging")):
			var start_pos: Vector2 = view.get("_combat_pan_start_screen") as Vector2
			var was_moved: bool = bool(view.get("_combat_pan_moved"))
			if not was_moved and mm.position.distance_to(start_pos) > 4.0:
				was_moved = true
				view.set("_combat_pan_moved", true)
			if was_moved:
				var last_pos: Vector2 = view.get("_combat_pan_last_screen") as Vector2
				var d_screen: Vector2 = mm.position - last_pos
				view.set("_combat_pan_last_screen", mm.position)
				if d_screen != Vector2.ZERO:
					view.call("pan_combat_by_screen_delta", d_screen)
			view.get_viewport().set_input_as_handled()
			return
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

		var iso_v: Variant = view.call("screen_to_grid_3d", mm.position)
		var new_cell: Vector2i = Vector2i(-1, -1)
		if iso_v is Vector2:
			var iso_f: Vector2 = iso_v as Vector2
			var cgx: int = int(floor(iso_f.x))
			var cgy: int = int(floor(iso_f.y))
			if cgx >= 0 and cgx < grid_w and cgy >= 1 and cgy < grid_h:
				new_cell = Vector2i(cgx, cgy)
		var cell_changed: bool = (new_cell != (view.get("_combat_hovered_cell") as Vector2i))
		view.set("_combat_hovered_cell", new_cell)

		var hit_entries: Array[Dictionary] = view.get("_combat_hit_entries") as Array[Dictionary]
		var hit: Dictionary = pick_combat_actor_at(hit_entries, mm.position)
		var hk: String = str(hit.get("kind", ""))
		var hid: String = str(hit.get("id", ""))
		if hk != str(view.get("_combat_hovered_kind")) or hid != str(view.get("_combat_hovered_id")):
			view.set("_combat_hovered_kind", hk)
			view.set("_combat_hovered_id", hid)
			view.call("refresh_combat_stage")
			view.combat_actor_hovered.emit(hk, hid)
		elif cell_changed:
			view.call("queue_redraw")
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				if mb.position.y >= 126.0 and mb.position.y <= 478.0:
					view.set("_combat_pan_dragging", true)
					view.set("_combat_pan_start_screen", mb.position)
					view.set("_combat_pan_last_screen", mb.position)
					view.set("_combat_pan_moved", false)
				else:
					view.combat_cancel_requested.emit()
				view.get_viewport().set_input_as_handled()
				return
			else:
				var was_drag: bool = bool(view.get("_combat_pan_dragging"))
				var did_move: bool = bool(view.get("_combat_pan_moved"))
				view.set("_combat_pan_dragging", false)
				view.set("_combat_pan_moved", false)
				if was_drag:
					if not did_move:
						view.combat_cancel_requested.emit()
					view.get_viewport().set_input_as_handled()
				return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if mb.position.y >= 126.0 and mb.position.y <= 478.0:
				view.call("adjust_combat_zoom", 0.10)
				view.get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if mb.position.y >= 126.0 and mb.position.y <= 478.0:
				view.call("adjust_combat_zoom", -0.10)
				view.get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if mb.position.y < 126.0 or mb.position.y > 478.0:
				return
			var hit_entries_c: Array[Dictionary] = view.get("_combat_hit_entries") as Array[Dictionary]
			var hit_c: Dictionary = pick_combat_actor_at(hit_entries_c, mb.position)
			if not hit_c.is_empty():
				view.combat_actor_clicked.emit(str(hit_c.get("kind", "")), str(hit_c.get("id", "")))
				AudioEngine.play_cassette_click()
				view.get_viewport().set_input_as_handled()
				return
			var click_v: Variant = view.call("screen_to_grid_3d", mb.position)
			if click_v is Vector2:
				var click_iso: Vector2 = click_v as Vector2
				var gx_c: int = int(floor(click_iso.x))
				var gy_c: int = int(floor(click_iso.y))
				if gx_c >= 0 and gx_c < grid_w and gy_c >= 1 and gy_c < grid_h:
					view.combat_cell_clicked.emit(gx_c, gy_c)
					view.get_viewport().set_input_as_handled()

static func pick_combat_actor_at(hit_entries: Array[Dictionary], screen_pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_depth: float = 999999.0
	for he in hit_entries:
		var rect_v: Variant = he.get("rect", Rect2())
		if rect_v is Rect2 and (rect_v as Rect2).has_point(screen_pos):
			var d: float = float(he.get("depth", 0.0))
			if d < best_depth:
				best_depth = d
				best = he
	return best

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

static func sync_combat_pawns(view: Node3D) -> void:
	var hit_entries: Array[Dictionary] = view.get("_combat_hit_entries") as Array[Dictionary]
	hit_entries.clear()
	var grid_w: int = int(view.get("grid_w"))
	var grid_h: int = int(view.get("grid_h"))
	var px_per_meter: float = float(view.get("_px_per_meter"))
	var cam_basis: Basis = view.call("_get_cam_basis") as Basis
	var is_night: bool = (GameState.phase == "night")
	var low_moral: bool = GameState.get_lowest_moral() <= 40

	var npc_actors: Dictionary = view.get("_npc_actors") as Dictionary
	var pawn_actors: Dictionary = view.get("_pawn_actors") as Dictionary
	var enemy_actors: Dictionary = view.get("_combat_enemy_actors") as Dictionary
	var pawn_container: Node3D = view.get("_pawn_container") as Node3D
	var cam: Camera3D = view.get("_camera") as Camera3D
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
		if nvar is Node3D:
			(nvar as Node3D).visible = false
	for pkey_var in pawn_actors.keys():
		var pvar: Variant = pawn_actors.get(pkey_var, null)
		if pvar is Node3D:
			(pvar as Node3D).visible = false
	for ekey_var in enemy_actors.keys():
		var evar: Variant = enemy_actors.get(ekey_var, null)
		if evar is Node3D:
			(evar as Node3D).visible = false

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
			var wpos: Vector3 = Prop3DFactoryScript.grid_to_world(gx_vis, gy_vis, grid_w, grid_h)

			var actor: Node3D = null
			if pawn_actors.has(cid):
				var a_var: Variant = pawn_actors.get(cid, null)
				if a_var is Node3D:
					actor = a_var as Node3D
			if actor == null:
				actor = PawnActor3DScript.new()
				pawn_container.add_child(actor)
				pawn_actors[cid] = actor

			var pawn_tex: Texture2D = GameState.get_character_pawn_texture(cid)
			var port_fb: Texture2D = DataLoader.load_texture_safe(str(cdef.get("portrait", "")))
			var base_name: String = str(cdef.get("name", cid)).split(" ")[0]
			actor.visible = true
			actor.position = wpos
			var combat_pawn_h: float = 63.0 * maxf(0.25, float(DataLoader.get_ruleset_value("pawn_assembly.scale", 1.0)))
			actor.call("setup_bd_sprite", pawn_tex, base_name, col, "ally", combat_pawn_h, px_per_meter, cam_basis, port_fb)
			if Vector2(gx_vis, gy_vis).distance_to(Vector2(gx_log, gy_log)) < 0.05:
				actor.call("set_facing_yaw", -PI * 0.75)

			var is_a: bool = (act_kind == "ally" and act_id == cid)
			var is_t: bool = bool(view.call("_is_combat_targetable", "ally", cid))
			var is_h: bool = (eff_h_kind == "ally" and eff_h_id == cid)
			var is_dim: bool = (combat_target_kind != "" and not is_t and not is_a)
			var is_stun: bool = bool(al.get("stunned", false))
			var state_str: String = "stress" if bool(st.get("stress_active", false)) else ("moving" if Vector2(gx_vis, gy_vis).distance_to(Vector2(gx_log, gy_log)) > 0.08 else ("interacting" if is_a else "idle"))
			actor.call("update_state", state_str, is_night, low_moral)
			actor.call("set_combat_highlight", is_a, is_t, is_h, is_dim, "ally", pulse_time, is_stun, false)

			var bounds: Rect2 = actor.call("get_screen_bounds", cam) as Rect2
			var screen_pt: Vector2 = cam.unproject_position(wpos) if cam != null else Vector2.ZERO
			var depth: float = cam.global_position.distance_to(wpos) if cam != null else 0.0
			hit_entries.append({
				"kind": "ally",
				"id": cid,
				"grid": Vector2(gx_log, gy_log),
				"screen": screen_pt,
				"rect": bounds,
				"depth": depth,
				"actor": actor
			})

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
			var ewpos: Vector3 = Prop3DFactoryScript.grid_to_world(gxe_vis, gye_vis, grid_w, grid_h)

			var e_actor: Node3D = null
			if enemy_actors.has(eid):
				var ea_var: Variant = enemy_actors.get(eid, null)
				if ea_var is Node3D:
					e_actor = ea_var as Node3D
			if e_actor == null:
				e_actor = PawnActor3DScript.new()
				pawn_container.add_child(e_actor)
				enemy_actors[eid] = e_actor

			var e_name: String = str(en.get("name", eid))
			var e_col: Color = Color(0.88, 0.24, 0.24)
			var e_app_var: Variant = en.get("appearance", {})
			var e_app: Dictionary = e_app_var as Dictionary if e_app_var is Dictionary else {}
			var e_tex: Texture2D = DataLoader.get_appearance_pawn_texture(e_app)
			var e_port: Texture2D = DataLoader.load_texture_safe(str(en.get("portrait", "")))
			e_actor.visible = true
			e_actor.position = ewpos
			var e_combat_pawn_h: float = 63.0 * maxf(0.25, float(DataLoader.get_ruleset_value("pawn_assembly.scale", 1.0)))
			e_actor.call("setup_bd_sprite", e_tex, e_name, e_col, "enemy", e_combat_pawn_h, px_per_meter, cam_basis, e_port)
			if Vector2(gxe_vis, gye_vis).distance_to(Vector2(gxe_log, gye_log)) < 0.05:
				e_actor.call("set_facing_yaw", PI * 0.25)

			var e_is_a: bool = (act_kind == "enemy" and act_id == eid)
			var e_is_t: bool = bool(view.call("_is_combat_targetable", "enemy", eid))
			var e_is_h: bool = (eff_h_kind == "enemy" and eff_h_id == eid)
			var e_is_dim: bool = (combat_target_kind != "" and not e_is_t and not e_is_a)
			var e_is_stun: bool = bool(en.get("stunned", false))
			var e_is_ch: bool = (eid == charging_eid)
			var e_state: String = "moving" if Vector2(gxe_vis, gye_vis).distance_to(Vector2(gxe_log, gye_log)) > 0.08 else "idle"
			e_actor.call("update_state", e_state, is_night, low_moral)
			e_actor.call("set_combat_highlight", e_is_a, e_is_t, e_is_h, e_is_dim, "enemy", pulse_time, e_is_stun, e_is_ch)

			var e_bounds: Rect2 = e_actor.call("get_screen_bounds", cam) as Rect2
			var e_screen: Vector2 = cam.unproject_position(ewpos) if cam != null else Vector2.ZERO
			var e_depth: float = cam.global_position.distance_to(ewpos) if cam != null else 0.0
			hit_entries.append({
				"kind": "enemy",
				"id": eid,
				"grid": Vector2(gxe_log, gye_log),
				"screen": e_screen,
				"rect": e_bounds,
				"depth": e_depth,
				"actor": e_actor
			})

static func sync_combat_grid_3d(view: Node3D, grid_root: Node3D, tile_pool: Array[MeshInstance3D], arrow_root: Node3D) -> void:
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

	var needed: int = grid_w * grid_h
	while tile_pool.size() < needed:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(Prop3DFactoryScript.CELL_SIZE - 0.08, Prop3DFactoryScript.CELL_SIZE - 0.08)
		mi.mesh = qm
		mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		mi.material_override = CombatTileMaterial
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grid_root.add_child(mi)
		tile_pool.append(mi)

	for ti in range(tile_pool.size()):
		tile_pool[ti].visible = ti < needed

	var eff_h_kind: String = combat_hovered_kind if combat_hovered_id != "" else combat_ext_hovered_kind
	var eff_h_id: String = combat_hovered_id if combat_hovered_id != "" else combat_ext_hovered_id
	var active_ent: Dictionary = {}
	if timeline != null:
		var ae_var: Variant = timeline.call("get_active_turn_entity")
		if ae_var is Dictionary:
			active_ent = ae_var as Dictionary
	var act_k: String = str(active_ent.get("kind", ""))
	var act_id: String = str(active_ent.get("id", ""))

	var reach_d: Dictionary = {}
	if timeline != null and combat_target_kind == "":
		var reach_var: Variant = timeline.call("get_reachable_cells_for_active_ally")
		if reach_var is Dictionary:
			reach_d = reach_var as Dictionary

	var cov_map: Dictionary = {}
	var inter_map: Dictionary = {}
	if timeline != null:
		var cov_var: Variant = timeline.get("cover_tiles")
		if cov_var is Array:
			for cv in (cov_var as Array):
				if cv is Dictionary:
					var cd: Dictionary = cv as Dictionary
					cov_map["%d,%d" % [int(cd.get("x", 0)), int(cd.get("y", 1))]] = cd
		var inter_var: Variant = timeline.get("combat_interactables")
		if inter_var is Array:
			for iv in (inter_var as Array):
				if iv is Dictionary and not bool((iv as Dictionary).get("used", false)):
					var id_d: Dictionary = iv as Dictionary
					inter_map["%d,%d" % [int(id_d.get("x", 0)), int(id_d.get("y", 1))]] = id_d

	var range_min: int = 0
	var range_max: int = 0
	var range_origin: Vector2i = Vector2i(3, 6)
	var range_col: Color = Color(0.32, 0.88, 0.72)
	if timeline != null and combat_target_kind == "enemy" and combat_action_id != "" and act_k == "ally" and act_id != "":
		var rng_var: Variant = timeline.call("get_action_range", combat_action_id)
		var rng_d: Dictionary = rng_var as Dictionary if rng_var is Dictionary else {}
		range_min = int(rng_d.get("min", 0))
		range_max = int(rng_d.get("max", 0))
		var ap_var: Variant = timeline.call("get_entity_grid_pos", "ally", act_id)
		if ap_var is Vector2i:
			range_origin = ap_var as Vector2i
		var act_def_r: Dictionary = DataLoader.get_combat_action_def(combat_action_id)
		if str(act_def_r.get("movement_mode", "")) == "charge" or range_max <= 1:
			range_col = Color(0.98, 0.56, 0.20)

	var actor_ring_map: Dictionary = {}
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
			actor_ring_map["%d,%d" % [cx, cy]] = dcol

	var charge_land_cell: Vector2i = Vector2i(-1, -1)
	var charge_from_cell: Vector2i = Vector2i(-1, -1)
	var is_charge_mode: bool = (str(DataLoader.get_combat_action_def(combat_action_id).get("movement_mode", "")) == "charge")
	if timeline != null and is_charge_mode and eff_h_kind == "enemy" and bool(view.call("_is_combat_targetable", "enemy", eff_h_id)) and act_k == "ally":
		var ap2_v: Variant = timeline.call("get_entity_grid_pos", "ally", act_id)
		var ep2_v: Variant = timeline.call("get_entity_grid_pos", "enemy", eff_h_id)
		var ap2: Vector2i = ap2_v if ap2_v is Vector2i else Vector2i(3, 6)
		var ep2: Vector2i = ep2_v if ep2_v is Vector2i else Vector2i(4, 2)
		var land_v: Variant = timeline.call("find_closest_adjacent_cell", ap2.x, ap2.y, ep2.x, ep2.y, "ally", act_id)
		if land_v is Vector2i:
			charge_land_cell = land_v as Vector2i
			charge_from_cell = ap2

	for gy in range(grid_h):
		for gx in range(grid_w):
			var idx: int = gy * grid_w + gx
			var mi: MeshInstance3D = tile_pool[idx]
			var key: String = "%d,%d" % [gx, gy]
			mi.position = Prop3DFactoryScript.grid_to_world(float(gx) + 0.5, float(gy) + 0.5, grid_w, grid_h) + Vector3(0.0, 0.014, 0.0)

			var fill_c: Color = Color(0.06, 0.08, 0.12, 0.14)
			var line_c: Color = Color(0.84, 0.88, 0.96, 0.22)
			var bw: float = 0.035

			if gy == 0 or blocked_cells.has(key):
				fill_c = Color(0.04, 0.04, 0.06, 0.26)
				line_c = Color(0.45, 0.48, 0.54, 0.18)

			if cov_map.has(key):
				var blk_c: bool = bool((cov_map.get(key) as Dictionary).get("blocks_movement", false))
				fill_c = Color(0.18, 0.46, 0.34, 0.40 if blk_c else 0.26)
				line_c = Color(0.36, 0.86, 0.58, 0.85 if blk_c else 0.65)
				bw = 0.065

			if inter_map.has(key):
				var pulse_i: float = 0.28 + 0.12 * sin(pulse_time * 4.5)
				fill_c = Color(0.95, 0.66, 0.18, pulse_i)
				line_c = Color(1.0, 0.84, 0.32, 0.92)
				bw = 0.075

			if range_max > 0 and gy >= 1:
				var d_tile: int = maxi(absi(gx - range_origin.x), absi(gy - range_origin.y))
				if d_tile >= range_min and d_tile <= range_max:
					fill_c = Color(range_col.r, range_col.g, range_col.b, 0.16)
					line_c = Color(range_col.r, range_col.g, range_col.b, 0.48)
					bw = 0.05

			if reach_d.has(key):
				var is_h_cell: bool = (combat_hovered_cell.x == gx and combat_hovered_cell.y == gy)
				fill_c = Color(0.24, 0.68, 0.98, 0.38 if is_h_cell else 0.20)
				line_c = Color(0.42, 0.88, 1.0, 0.82 if is_h_cell else 0.52)
				bw = 0.07 if is_h_cell else 0.05

			if actor_ring_map.has(key):
				var ac: Color = actor_ring_map.get(key, Color.YELLOW) as Color
				fill_c = Color(ac.r, ac.g, ac.b, 0.26)
				line_c = ac
				bw = 0.075

			if charge_land_cell.x == gx and charge_land_cell.y == gy:
				fill_c = Color(1.0, 0.82, 0.24, 0.36)
				line_c = Color(1.0, 0.90, 0.36, 0.95)
				bw = 0.085

			if is_charge_win and not charge_data.is_empty():
				var tx: int = int(charge_data.get("to_x", 4))
				var ty: int = int(charge_data.get("to_y", 5))
				var px_t: int = int(charge_data.get("target_x", 3))
				var py_t: int = int(charge_data.get("target_y", 6))
				if gx == tx and gy == ty:
					fill_c = Color(0.98, 0.22, 0.20, 0.34 + 0.14 * sin(pulse_time * 8.0))
					line_c = Color(1.0, 0.32, 0.28, 0.96)
					bw = 0.09
				elif gx == px_t and gy == py_t:
					fill_c = Color(1.0, 0.52, 0.18, 0.28)
					line_c = Color(1.0, 0.68, 0.26, 0.90)
					bw = 0.08

			mi.set_instance_shader_parameter(&"fill_color", fill_c)
			mi.set_instance_shader_parameter(&"border_color", line_c)
			mi.set_instance_shader_parameter(&"border_width", bw)

	# Flèche 3D de Charge
	for ch in arrow_root.get_children():
		ch.queue_free()
	if charge_land_cell.x >= 0 and charge_from_cell.x >= 0:
		_spawn_3d_arrow(arrow_root, charge_from_cell, charge_land_cell, grid_w, grid_h, Color(1.0, 0.84, 0.24, 0.92))
	elif is_charge_win and not charge_data.is_empty():
		var f_cell: Vector2i = Vector2i(int(charge_data.get("from_x", 4)), int(charge_data.get("from_y", 2)))
		var t_cell: Vector2i = Vector2i(int(charge_data.get("to_x", 4)), int(charge_data.get("to_y", 5)))
		_spawn_3d_arrow(arrow_root, f_cell, t_cell, grid_w, grid_h, Color(1.0, 0.26, 0.24, 0.96))

static func _spawn_3d_arrow(parent: Node3D, from_c: Vector2i, to_c: Vector2i, grid_w: int, grid_h: int, col: Color) -> void:
	var p0: Vector3 = Prop3DFactoryScript.grid_to_world(float(from_c.x) + 0.5, float(from_c.y) + 0.5, grid_w, grid_h) + Vector3(0.0, 0.05, 0.0)
	var p1: Vector3 = Prop3DFactoryScript.grid_to_world(float(to_c.x) + 0.5, float(to_c.y) + 0.5, grid_w, grid_h) + Vector3(0.0, 0.05, 0.0)
	var diff: Vector3 = p1 - p0
	var dist: float = diff.length()
	if dist < 0.2:
		return
	var mid: Vector3 = (p0 + p1) * 0.5
	var yaw: float = atan2(diff.x, diff.z)
	var beam: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.18, 0.03, maxf(0.2, dist - 0.35))
	beam.mesh = bm
	beam.position = mid
	beam.rotation.y = yaw
	beam.material_override = CombatTileMaterial
	beam.set_instance_shader_parameter(&"fill_color", col)
	beam.set_instance_shader_parameter(&"border_color", col)
	beam.set_instance_shader_parameter(&"border_width", 0.01)
	parent.add_child(beam)

static func draw_combat_overlay_2d(view: Node3D, canvas: Control, cam: Camera3D) -> void:
	if cam == null:
		return
	var grid_w: int = int(view.get("grid_w"))
	var grid_h: int = int(view.get("grid_h"))
	var timeline: Node = view.get("_combat_timeline") as Node
	var pulse_time: float = float(view.get("_pulse_time"))
	var hit_entries: Array[Dictionary] = view.get("_combat_hit_entries") as Array[Dictionary]

	if timeline != null:
		var cov_var: Variant = timeline.get("cover_tiles")
		if cov_var is Array:
			for cv in (cov_var as Array):
				if cv is Dictionary:
					var cd: Dictionary = cv as Dictionary
					var wp: Vector3 = Prop3DFactoryScript.grid_to_world(float(int(cd.get("x", 0))) + 0.5, float(int(cd.get("y", 1))) + 0.5, grid_w, grid_h)
					var sp: Vector2 = cam.unproject_position(wp)
					canvas.draw_string(ThemeDB.fallback_font, sp + Vector2(-8.0, 4.0), "🛡", HORIZONTAL_ALIGNMENT_CENTER, 20, 12, Color(0.68, 0.98, 0.78))

		var inter_var: Variant = timeline.get("combat_interactables")
		if inter_var is Array:
			for iv in (inter_var as Array):
				if iv is Dictionary and not bool((iv as Dictionary).get("used", false)):
					var id_d: Dictionary = iv as Dictionary
					var wp2: Vector3 = Prop3DFactoryScript.grid_to_world(float(int(id_d.get("x", 0))) + 0.5, float(int(id_d.get("y", 1))) + 0.5, grid_w, grid_h)
					var sp2: Vector2 = cam.unproject_position(wp2 + Vector3(0.0, 0.65, 0.0))
					canvas.draw_string(ThemeDB.fallback_font, sp2 + Vector2(-46.0, 0.0), "⚙ " + str(id_d.get("label", "Objet")), HORIZONTAL_ALIGNMENT_CENTER, 92, 10, Color(1.0, 0.92, 0.54))

	var active_ent: Dictionary = {}
	if timeline != null:
		var ae_v: Variant = timeline.call("get_active_turn_entity")
		if ae_v is Dictionary:
			active_ent = ae_v as Dictionary
	var act_k: String = str(active_ent.get("kind", ""))
	var act_id: String = str(active_ent.get("id", ""))

	for he in hit_entries:
		var act_v: Variant = he.get("actor", null)
		if not (act_v is Node3D) or not is_instance_valid(act_v as Node):
			continue
		var act_n: Node3D = act_v as Node3D
		var head_wp: Vector3 = act_n.call("get_head_world_pos") as Vector3
		var head_sp: Vector2 = cam.unproject_position(head_wp)
		var k: String = str(he.get("kind", ""))
		var eid: String = str(he.get("id", ""))
		var is_a: bool = (k == act_k and eid == act_id)
		var is_stun: bool = bool(act_n.get("_combat_stunned"))

		if is_a:
			var cy: float = head_sp.y - 26.0 + sin(pulse_time * 5.0) * 2.5
			var arrow: PackedVector2Array = PackedVector2Array([
				Vector2(head_sp.x - 7.0, cy - 8.0),
				Vector2(head_sp.x + 7.0, cy - 8.0),
				Vector2(head_sp.x, cy)
			])
			canvas.draw_colored_polygon(arrow, Color(1.0, 0.86, 0.26))
			canvas.draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]]), Color(0.08, 0.08, 0.10), 1.4)

		if is_stun:
			var s_rect: Rect2 = Rect2(head_sp.x - 38.0, head_sp.y - 44.0, 76.0, 17.0)
			canvas.draw_rect(s_rect, Color(0.18, 0.09, 0.28, 0.94), true)
			canvas.draw_rect(s_rect, Color(0.84, 0.62, 1.0), false, 1.5)
			canvas.draw_string(ThemeDB.fallback_font, Vector2(s_rect.position.x + 4.0, s_rect.position.y + 12.0), "💫 ASSOMMÉ", HORIZONTAL_ALIGNMENT_CENTER, 68, 9, Color(1.0, 0.90, 0.56))
