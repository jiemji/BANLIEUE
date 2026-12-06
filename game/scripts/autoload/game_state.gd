## Source unique de vérité de la session active, découplée de tout scénario spécifique.
## Pilote le lancement d'un pack scénario isolé (neuf ou avec import de cassette Option 3A), les stats, l'équipement et les Jets de rue 2d6.
extends Node

const StreetRollEngineScript: GDScript = preload("res://scripts/systems/street_roll_engine.gd")
const ProgressionServiceScript: GDScript = preload("res://scripts/systems/progression_service.gd")

signal state_changed
signal phase_changed(new_phase: String)
signal active_group_changed(group_id: int)
signal zoom_changed(level: int, map_id: String)
signal log_added(entry: String)

var current_scenario_id: String = ""
var scenario_completed: bool = false
var unlocked_nodes: Array[String] = []

var phase: String = "day"
var clock_minutes: int = 17 * 60 + 30
var resources: Dictionary = {}

var flags: Dictionary = {}
var clues: Array[String] = []
var activity_log: Array[String] = []

var squad_members: Array[String] = []
var member_states: Dictionary = {} # char_id -> {moral, moral_max, location_id, group_id, order_label, stress_active}
var member_progression: Dictionary = {} # char_id -> {xp, skills, equipment, traits}
var box_stash: Array[String] = []
var active_group_id: int = 0
var current_station_idx: int = 0
var last_encounter_outcome: String = ""

var current_zoom_level: int = 4
var current_region_id: String = ""
var current_department_id: String = ""
var current_city_id: String = ""
var map_stack: Array[String] = []

var has_active_session: bool = false
var leader_profile: Dictionary = {}
var forced_roll_queue: Array = []

func _ready() -> void:
	reset_new_slice({})
	has_active_session = false

## Réinitialise une session pour le scénario demandé (supporte scenario_id et import_slot_idx dans profile).
func reset_new_slice(profile: Dictionary = {}) -> void:
	var target_scen: String = str(profile.get("scenario_id", current_scenario_id)).strip_edges()
	if target_scen == "":
		target_scen = DataLoader.active_scenario_id if DataLoader.active_scenario_id != "" else DataLoader.get_default_scenario_id()
	var import_slot: int = int(profile.get("import_slot_idx", 0))
	start_scenario_session(profile, target_scen, import_slot)

## Initialise une nouvelle partie sur un pack scénario isolé, avec bande neuve ou import d'une cassette (Option 3A).
func start_scenario_session(profile: Dictionary = {}, scenario_id: String = "", import_slot_idx: int = 0) -> void:
	var target_scen: String = scenario_id.strip_edges()
	if target_scen == "":
		target_scen = DataLoader.active_scenario_id if DataLoader.active_scenario_id != "" else DataLoader.get_default_scenario_id()
	DataLoader.ensure_scenario_loaded(target_scen)
	current_scenario_id = DataLoader.active_scenario_id
	scenario_completed = false

	var man: Dictionary = DataLoader.scenario_manifest
	var st_cfg_v: Variant = man.get("start_state", {})
	var st_cfg: Dictionary = st_cfg_v as Dictionary if st_cfg_v is Dictionary else {}
	var sh_cfg_v: Variant = man.get("start_hierarchy", {})
	var sh_cfg: Dictionary = sh_cfg_v as Dictionary if sh_cfg_v is Dictionary else {}

	phase = str(st_cfg.get("phase", "day"))
	clock_minutes = int(st_cfg.get("clock_minutes", 17 * 60 + 30))
	resources.clear()
	for rdef in DataLoader.get_resources_catalog():
		var rid: String = str(rdef.get("id", ""))
		if rid != "":
			resources[rid] = int(rdef.get("default", 0))
	var raw_res_cfg: Variant = st_cfg.get("resources", {})
	if raw_res_cfg is Dictionary:
		var rcfg: Dictionary = raw_res_cfg as Dictionary
		for rk in rcfg.keys():
			resources[str(rk)] = int(rcfg.get(rk, 0))

	flags.clear()
	clues.clear()
	activity_log.clear()
	unlocked_nodes.clear()
	squad_members.clear()
	member_states.clear()
	member_progression.clear()
	box_stash.clear()
	forced_roll_queue.clear()
	map_stack.clear()

	var raw_stash: Variant = st_cfg.get("stash_items", [])
	if raw_stash is Array:
		for si in (raw_stash as Array):
			var iid: String = str(si)
			if iid != "" and not DataLoader.get_equipment_def(iid).is_empty() and not box_stash.has(iid):
				box_stash.append(iid)

	active_group_id = 0
	current_station_idx = 0
	last_encounter_outcome = ""
	current_zoom_level = _snap_zoom_level(int(sh_cfg.get("zoom_level", 4)))
	current_region_id = str(sh_cfg.get("region_id", ""))
	if current_region_id == "" and not DataLoader.regions.is_empty():
		current_region_id = str(DataLoader.regions.keys()[0])
	current_department_id = str(sh_cfg.get("department_id", ""))
	if current_department_id == "" and not DataLoader.departments.is_empty():
		current_department_id = str(DataLoader.departments.keys()[0])
	current_city_id = str(sh_cfg.get("city_id", ""))
	if current_city_id == "" and not DataLoader.cities.is_empty():
		current_city_id = str(DataLoader.cities.keys()[0])

	var start_loc_id: String = str(sh_cfg.get("location_id", DataLoader.get_start_location_id()))
	var leader_cid: String = DataLoader.get_leader_char_id()

	var imported_data: Dictionary = {}
	if import_slot_idx > 0 and bool(man.get("allow_import_cassette", true)):
		imported_data = SaveManager.read_slot_full(import_slot_idx)

	var eff_profile: Dictionary = profile.duplicate(true)
	if not imported_data.is_empty():
		var saved_lp_v: Variant = imported_data.get("leader_profile", {})
		if saved_lp_v is Dictionary:
			var saved_lp: Dictionary = saved_lp_v as Dictionary
			for k_lp in saved_lp.keys():
				if not eff_profile.has(k_lp) or str(eff_profile.get(k_lp, "")) == "":
					eff_profile[k_lp] = saved_lp.get(k_lp)
			if str(profile.get("use_saved_identity", "true")) == "true":
				eff_profile["name"] = str(saved_lp.get("name", eff_profile.get("name", "")))
				eff_profile["archetype_id"] = str(saved_lp.get("archetype_id", eff_profile.get("archetype_id", "")))
				eff_profile["portrait_id"] = str(saved_lp.get("portrait_id", eff_profile.get("portrait_id", "")))

	var def_name: String = DataLoader.player_default_names[0] if not DataLoader.player_default_names.is_empty() else "Alex"
	var chosen_name: String = str(eff_profile.get("name", def_name)).strip_edges()
	if chosen_name == "":
		chosen_name = def_name
	var default_arch: String = str(DataLoader.player_archetypes[0].get("id", "")) if not DataLoader.player_archetypes.is_empty() else ""
	var chosen_arch_id: String = str(eff_profile.get("archetype_id", default_arch))
	if chosen_arch_id == "" and not DataLoader.player_archetypes.is_empty():
		chosen_arch_id = default_arch
	# Compatibility fallback when caller passes an archetype_id directly (e.g. unit tests)
	var arch_def: Dictionary = DataLoader.get_archetype_def(chosen_arch_id)
	if not arch_def.is_empty():
		chosen_arch_id = str(arch_def.get("id", chosen_arch_id))

	var default_port: String = str(DataLoader.player_portraits[0].get("id", "")) if not DataLoader.player_portraits.is_empty() else ""
	var chosen_port_id: String = str(eff_profile.get("portrait_id", default_port))
	var port_def: Dictionary = DataLoader.get_portrait_def(chosen_port_id)
	if not port_def.is_empty():
		chosen_port_id = str(port_def.get("id", chosen_port_id))

	var custom_squad: Array[String] = []
	var sel_sq_v: Variant = eff_profile.get("selected_squad_ids", [])
	if sel_sq_v is Array:
		for sv in (sel_sq_v as Array):
			var scid: String = str(sv).strip_edges()
			if scid != "" and DataLoader.characters.has(scid) and not custom_squad.has(scid):
				custom_squad.append(scid)
	if not custom_squad.is_empty():
		DataLoader.set_runtime_leader_char_id(custom_squad[0])
		leader_cid = custom_squad[0]
		var ldef_roster: Dictionary = DataLoader.get_character(leader_cid)
		var ldef_name: String = str(ldef_roster.get("name", leader_cid)).strip_edges()
		if ldef_name != "":
			chosen_name = ldef_name
	else:
		DataLoader.set_runtime_leader_char_id("")

	leader_profile = {
		"name": chosen_name,
		"archetype_id": chosen_arch_id,
		"portrait_id": chosen_port_id,
		"portrait_path": str(port_def.get("portrait", str(eff_profile.get("portrait_path", "")))),
		"head_path": str(port_def.get("head", str(eff_profile.get("head_path", "")))),
		"default_top_path": str(port_def.get("default_top", str(eff_profile.get("default_top_path", "")))),
		"default_bottom_path": str(port_def.get("default_bottom", str(eff_profile.get("default_bottom_path", "")))),
		"selected_squad_ids": custom_squad.duplicate()
	}
	if custom_squad.is_empty():
		DataLoader.apply_leader_profile(leader_profile)

	if not arch_def.is_empty():
		var rbon_v: Variant = arch_def.get("resource_bonuses", {})
		if rbon_v is Dictionary:
			var rbon_d: Dictionary = rbon_v as Dictionary
			for rbk in rbon_d.keys():
				modify_resource(str(rbk), int(rbon_d.get(rbk, 0)))
		var sf_var: Variant = arch_def.get("start_flags", [])
		if sf_var is Array:
			for fl_var in (sf_var as Array):
				var fl_name: String = str(fl_var)
				if fl_name != "":
					flags[fl_name] = true

	var start_loc: Dictionary = DataLoader.get_location(start_loc_id)
	var sp_var: Variant = start_loc.get("spawn", [3.0, 4.0])
	var sp_x: float = 3.0
	var sp_y: float = 4.0
	if sp_var is Array and (sp_var as Array).size() >= 2:
		var sp_arr: Array = sp_var as Array
		sp_x = float(sp_arr[0])
		sp_y = float(sp_arr[1])

	for cid_var in DataLoader.characters.keys():
		var cid: String = str(cid_var)
		var cdef: Dictionary = DataLoader.get_character(cid)
		var in_default: bool = custom_squad.has(cid) if not custom_squad.is_empty() else bool(cdef.get("in_squad_default", false))
		_ensure_progression_entry(cid, 40 if cid == leader_cid else (20 if in_default else 0))
		var g_map: Dictionary = {}
		var g_max_map: Dictionary = {}
		var start_g_v: Variant = cdef.get("start_gauges", {})
		var start_g: Dictionary = start_g_v as Dictionary if (start_g_v is Dictionary) else {}
		for gid_k in _get_active_gauge_ids():
			var gm: int = get_gauge_max(cid, gid_k)
			var gcur: int = int(start_g.get(gid_k, gm))
			g_max_map[gid_k] = gm
			g_map[gid_k] = clampi(gcur, 0, gm)
		member_states[cid] = {
			"gauges": g_map,
			"gauges_max": g_max_map,
			"location_id": start_loc_id,
			"grid_x": sp_x,
			"grid_y": sp_y,
			"group_id": 0,
			"order_label": "En bande",
			"stress_active": false
		}
		member_states[cid]["stress_active"] = is_member_critical(cid)
		if in_default:
			squad_members.append(cid)

	if not custom_squad.is_empty():
		squad_members = custom_squad.duplicate()

	if not imported_data.is_empty():
		_apply_cassette_import(imported_data, bool(man.get("allow_companion_import", true)), start_loc_id, sp_x, sp_y)

	var arch_title: String = str(arch_def.get("title", ""))
	if arch_title != "":
		var tpl_arch: String = str(st_cfg.get("opening_log_with_arch", "{leader_name} ({archetype_title}) entre en scène."))
		add_log(tpl_arch.replace("{leader_name}", chosen_name).replace("{archetype_title}", arch_title))
	else:
		var tpl_def: String = str(st_cfg.get("opening_log_default", "Début du scénario."))
		add_log(tpl_def.replace("{leader_name}", chosen_name))
	state_changed.emit()

func _apply_cassette_import(imported_data: Dictionary, allow_companions: bool, start_loc_id: String, sp_x: float, sp_y: float) -> void:
	var gs_var: Variant = imported_data.get("game_state", {})
	if not (gs_var is Dictionary):
		return
	var gs_d: Dictionary = gs_var as Dictionary
	var leader_cid: String = DataLoader.get_leader_char_id()

	var src_res_v: Variant = gs_d.get("resources", {})
	if src_res_v is Dictionary:
		var src_res: Dictionary = src_res_v as Dictionary
		for rk in src_res.keys():
			var rks: String = str(rk)
			set_resource(rks, maxi(get_resource(rks, 0), int(src_res.get(rk, 0))))
	for leg_rk in ["francs", "faveurs", "notoriete"]:
		if gs_d.has(leg_rk):
			set_resource(leg_rk, maxi(get_resource(leg_rk, 0), int(gs_d.get(leg_rk, 0))))

	# Fusionner le coffre compatible sans dupliquer
	var saved_stash_v: Variant = gs_d.get("box_stash", [])
	if saved_stash_v is Array:
		for sv in (saved_stash_v as Array):
			var iid: String = str(sv)
			if iid != "" and not DataLoader.get_equipment_def(iid).is_empty() and not box_stash.has(iid):
				box_stash.append(iid)

	# Importer la progression compatible (Leader + compagnons présents dans ce scénario)
	var mp_var: Variant = gs_d.get("member_progression", {})
	if mp_var is Dictionary:
		var mp_d: Dictionary = mp_var as Dictionary
		for cid_k in mp_d.keys():
			var cid: String = str(cid_k)
			if not DataLoader.characters.has(cid):
				continue
			if cid != leader_cid and not allow_companions:
				continue
			var src_p_v: Variant = mp_d.get(cid_k, {})
			if not (src_p_v is Dictionary):
				continue
			var src_p: Dictionary = src_p_v as Dictionary
			var dst_p: Dictionary = get_member_progression(cid)
			dst_p["xp"] = maxi(int(dst_p.get("xp", 0)), int(src_p.get("xp", 0)))

			var dst_sk_v: Variant = dst_p.get("skills", {})
			var dst_sk: Dictionary = (dst_sk_v as Dictionary).duplicate(true) if dst_sk_v is Dictionary else {}
			var src_sk_v: Variant = src_p.get("skills", {})
			if src_sk_v is Dictionary:
				var src_sk: Dictionary = src_sk_v as Dictionary
				for sk_k in src_sk.keys():
					var skid: String = str(sk_k)
					if DataLoader.skills_by_id.has(skid):
						dst_sk[skid] = clampi(int(src_sk.get(sk_k, 0)), -3, 5)
			dst_p["skills"] = dst_sk

			var slot_ids: Array[String] = DataLoader.get_equipment_slot_ids()
			var dst_eq_v: Variant = dst_p.get("equipment", {})
			var dst_eq: Dictionary = (dst_eq_v as Dictionary).duplicate(true) if dst_eq_v is Dictionary else {}
			for sl_init in slot_ids:
				if not dst_eq.has(sl_init):
					dst_eq[sl_init] = ""
			var src_eq_v: Variant = src_p.get("equipment", {})
			if src_eq_v is Dictionary:
				var src_eq: Dictionary = src_eq_v as Dictionary
				for sl in slot_ids:
					var eq_id: String = str(src_eq.get(sl, ""))
					if eq_id != "" and not DataLoader.get_equipment_def(eq_id).is_empty():
						dst_eq[sl] = eq_id
						var st_idx: int = box_stash.find(eq_id)
						if st_idx >= 0:
							box_stash.remove_at(st_idx)
			dst_p["equipment"] = dst_eq

			var tr_out: Array[String] = []
			var src_tr_v: Variant = src_p.get("traits", [])
			if src_tr_v is Array:
				for tv in (src_tr_v as Array):
					var ts: String = str(tv)
					if ts != "" and not tr_out.has(ts):
						tr_out.append(ts)
			dst_p["traits"] = tr_out
			member_progression[cid] = dst_p
			_sync_moral_bounds_for(cid)

	# Importer les compagnons déjà recrutés qui existent dans ce scénario
	if allow_companions:
		var saved_sq_v: Variant = gs_d.get("squad_members", [])
		if saved_sq_v is Array:
			for sq_v in (saved_sq_v as Array):
				var rcid: String = str(sq_v)
				if rcid != "" and DataLoader.characters.has(rcid) and not squad_members.has(rcid) and squad_members.size() < 6:
					squad_members.append(rcid)
					var st_r: Dictionary = get_member_state(rcid)
					st_r["location_id"] = start_loc_id
					st_r["grid_x"] = sp_x
					st_r["grid_y"] = sp_y
					st_r["group_id"] = 0
					st_r["order_label"] = "En bande"
					member_states[rcid] = st_r

	add_log("Sauvegarde importée : %s retrouve la bande (%d membres)." % [str(leader_profile.get("name", "Alex")), squad_members.size()])

func add_log(msg: String) -> void:
	if msg == "":
		return
	activity_log.append(msg)
	if activity_log.size() > 40:
		activity_log.remove_at(0)
	log_added.emit(msg)

## Retourne l'intitulé du coffre partagé défini dans le manifeste du scénario actif.
func get_stash_label() -> String:
	var st_v: Variant = DataLoader.scenario_manifest.get("start_state", {})
	if st_v is Dictionary:
		var lbl: String = str((st_v as Dictionary).get("stash_label", ""))
		if lbl != "":
			return lbl
	return "COFFRE DE LA BANDE"

## Débloque dynamiquement un nœud cartographique ou un intérieur (N1 à N4) en cours de scénario.
func unlock_node(node_id: String) -> void:
	if node_id != "" and not unlocked_nodes.has(node_id):
		unlocked_nodes.append(node_id)
		state_changed.emit()

## Indique si un nœud cartographique est jouable (statut JSON "playable" ou débloqué dynamiquement).
func is_node_playable(node_dict: Dictionary) -> bool:
	var nid: String = str(node_dict.get("id", ""))
	if nid != "" and unlocked_nodes.has(nid):
		return true
	var req_flag: String = str(node_dict.get("unlock_if_flag", ""))
	if req_flag != "" and has_flag(req_flag):
		return true
	return str(node_dict.get("status", "undescribed")) == "playable"

## Indique si un lieu est complété selon son champ déclaratif completed_if_flag.
func is_location_completed(loc_id: String, node_dict: Dictionary = {}) -> bool:
	var fl: String = str(node_dict.get("completed_if_flag", ""))
	if fl == "":
		var ldef: Dictionary = DataLoader.get_location(loc_id)
		fl = str(ldef.get("completed_if_flag", ""))
	return fl != "" and has_flag(fl)

func get_member_state(char_id: String) -> Dictionary:
	var val: Variant = member_states.get(char_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_active_location_id() -> String:
	var fallback_loc: String = DataLoader.get_start_location_id()
	for cid in squad_members:
		var st: Dictionary = get_member_state(cid)
		if int(st.get("group_id", 0)) == active_group_id:
			return str(st.get("location_id", fallback_loc))
	return fallback_loc

func get_group_members(group_id: int) -> Array[String]:
	var res: Array[String] = []
	for cid in squad_members:
		var st: Dictionary = get_member_state(cid)
		if int(st.get("group_id", 0)) == group_id:
			res.append(cid)
	return res

func get_active_group_members() -> Array[String]:
	return get_group_members(active_group_id)

func get_present_group_ids() -> Array[int]:
	var ids: Array[int] = []
	for cid in squad_members:
		var st: Dictionary = get_member_state(cid)
		var gid: int = int(st.get("group_id", 0))
		if not ids.has(gid):
			ids.append(gid)
	ids.sort()
	return ids

func get_groups_in_location(loc_id: String) -> Array[int]:
	var fallback_loc: String = DataLoader.get_start_location_id()
	var ids: Array[int] = []
	for cid in squad_members:
		var st: Dictionary = get_member_state(cid)
		if str(st.get("location_id", fallback_loc)) == loc_id:
			var gid: int = int(st.get("group_id", 0))
			if not ids.has(gid):
				ids.append(gid)
	ids.sort()
	return ids

func get_group_grid_pos(group_id: int) -> Vector2:
	var fallback_loc: String = DataLoader.get_start_location_id()
	for cid in squad_members:
		var st: Dictionary = get_member_state(cid)
		if int(st.get("group_id", 0)) == group_id:
			if st.has("grid_x") and st.has("grid_y"):
				return Vector2(float(st.get("grid_x", 3.0)), float(st.get("grid_y", 4.0)))
			var lid: String = str(st.get("location_id", fallback_loc))
			var ldef: Dictionary = DataLoader.get_location(lid)
			var sp_var: Variant = ldef.get("spawn", [3.0, 4.0])
			if sp_var is Array and (sp_var as Array).size() >= 2:
				var arr: Array = sp_var as Array
				return Vector2(float(arr[0]), float(arr[1]))
	return Vector2(3.0, 4.0)

func get_active_group_grid_pos() -> Vector2:
	return get_group_grid_pos(active_group_id)

func set_group_grid_pos(group_id: int, pos: Vector2) -> void:
	for cid in squad_members:
		var st: Dictionary = get_member_state(cid)
		if int(st.get("group_id", 0)) == group_id:
			st["grid_x"] = pos.x
			st["grid_y"] = pos.y
			member_states[cid] = st

func is_member_in_active_group(char_id: String) -> bool:
	var active_ids: Array[String] = get_active_group_members()
	return active_ids.has(char_id)

## Retourne le meilleur score Corps/Impact effectif du sous-groupe actif + bonus de bande.
func get_total_group_body() -> int:
	var best_body: int = 0
	var active_ids: Array[String] = get_active_group_members()
	var body_id: String = DataLoader.get_body_stat_id()
	for cid in active_ids:
		var cb: int = get_effective_characteristic(cid, body_id)
		if cb > best_body:
			best_body = cb
	var size_bonus: int = max(0, active_ids.size() - 1)
	return best_body + get_resource("body_bonus", 0) + size_bonus

func get_total_aura() -> int:
	return get_total_group_body()

func _ensure_progression_entry(char_id: String, initial_xp: int = 0) -> void:
	if member_progression.has(char_id):
		return
	var cdef: Dictionary = DataLoader.get_character(char_id)
	var base_skills: Dictionary = {}
	var raw_sk: Variant = cdef.get("skills", {})
	if raw_sk is Dictionary:
		var skd: Dictionary = raw_sk as Dictionary
		for sk_k in skd.keys():
			base_skills[str(sk_k)] = int(skd.get(sk_k, 0))
	var base_eq: Dictionary = {}
	var slot_ids: Array[String] = DataLoader.get_equipment_slot_ids()
	for sl_init in slot_ids:
		base_eq[sl_init] = ""
	var raw_eq: Variant = cdef.get("default_equipment", {})
	if raw_eq is Dictionary:
		var eqd: Dictionary = raw_eq as Dictionary
		for sl_k in slot_ids:
			base_eq[sl_k] = str(eqd.get(sl_k, ""))
	var empty_traits: Array[String] = []
	member_progression[char_id] = {
		"xp": initial_xp,
		"skills": base_skills,
		"equipment": base_eq,
		"traits": empty_traits
	}

## Retourne (et initialise au besoin) l'entrée de progression d'un PJ (xp, compétences, équipement, traits).
func get_member_progression(char_id: String) -> Dictionary:
	if not member_progression.has(char_id):
		_ensure_progression_entry(char_id, 0)
	var val: Variant = member_progression.get(char_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func _get_equipped_item_ids(char_id: String) -> Array[String]:
	var res: Array[String] = []
	var prog: Dictionary = get_member_progression(char_id)
	var eq_var: Variant = prog.get("equipment", {})
	if eq_var is Dictionary:
		var eq_d: Dictionary = eq_var as Dictionary
		for slot_k in DataLoader.get_equipment_slot_ids():
			var iid: String = str(eq_d.get(slot_k, ""))
			if iid != "":
				res.append(iid)
	return res

## Retourne les chemins modulaires effectifs (head, top, bottom) d'un personnage selon son apparence et ses vêtements équipés.
func get_character_modular_paths(char_id: String) -> Dictionary:
	var cdef: Dictionary = DataLoader.get_character(char_id)
	var app_var: Variant = cdef.get("appearance", {})
	var app: Dictionary = app_var as Dictionary if app_var is Dictionary else {}
	var head_p: String = str(app.get("head", ""))
	var top_p: String = str(app.get("default_top", ""))
	var bot_p: String = str(app.get("default_bottom", ""))

	if squad_members.has(char_id) or member_progression.has(char_id):
		var prog: Dictionary = get_member_progression(char_id)
		var eq_var: Variant = prog.get("equipment", {})
		if eq_var is Dictionary:
			var eq_d: Dictionary = eq_var as Dictionary
			var top_id: String = str(eq_d.get("look_top", ""))
			if top_id != "":
				var top_sp: String = str(DataLoader.get_equipment_def(top_id).get("sprite", ""))
				if top_sp != "":
					top_p = top_sp
			var bot_id: String = str(eq_d.get("look_bottom", ""))
			if bot_id != "":
				var bot_sp: String = str(DataLoader.get_equipment_def(bot_id).get("sprite", ""))
				if bot_sp != "":
					bot_p = bot_sp

	return {"head": head_p, "top": top_p, "bottom": bot_p}

## Retourne le sprite en pied 256x526 assemblé (ou un sprite complet unique si "sprite" est défini) pour ce PJ ou PNJ.
func get_character_pawn_texture(char_id: String) -> Texture2D:
	var cdef: Dictionary = DataLoader.get_character(char_id)
	var single_sp: String = str(cdef.get("sprite", "")).strip_edges()
	if single_sp == "":
		var app_v: Variant = cdef.get("appearance", {})
		if app_v is Dictionary:
			single_sp = str((app_v as Dictionary).get("sprite", "")).strip_edges()
	if single_sp != "":
		return DataLoader.load_texture_safe(single_sp)
	var mp: Dictionary = get_character_modular_paths(char_id)
	return DataLoader.assemble_modular_pawn(
		str(mp.get("head", "")),
		str(mp.get("top", "")),
		str(mp.get("bottom", ""))
	)

func _sum_equipment_stat_mod(char_id: String, stat_key: String) -> int:
	return ProgressionServiceScript.sum_equipment_stat_mod(_get_equipped_item_ids(char_id), stat_key)

func _is_single_pool_mode() -> bool:
	return str(DataLoader.get_gauges_config().get("mode", "per_stat")) == "single_pool"

func _get_single_pool_id() -> String:
	return str(DataLoader.get_gauges_config().get("single_pool_id", "hp")).strip_edges()

func _get_single_pool_label() -> String:
	return str(DataLoader.get_gauges_config().get("single_pool_label", "PV")).strip_edges()

func _get_active_gauge_ids() -> Array[String]:
	if _is_single_pool_mode():
		var out_sp: Array[String] = [_get_single_pool_id()]
		return out_sp
	return DataLoader.get_characteristic_ids()

func _get_gauge_multiplier() -> int:
	return maxi(1, int(DataLoader.get_gauges_config().get("multiplier", 2)))

## Calcule la caractéristique maximale d'un PJ en cumulant base et bonus d'équipement.
func get_max_characteristic(char_id: String, charac_id: String) -> int:
	var cdef: Dictionary = DataLoader.get_character(char_id)
	var ch_var: Variant = cdef.get("characteristics", {})
	var base: int = 3
	if ch_var is Dictionary:
		base = int((ch_var as Dictionary).get(charac_id, 3))
	var max_stat_cap: int = int(DataLoader.get_gauges_config().get("stat_max", 5))
	return clampi(base + _sum_equipment_stat_mod(char_id, charac_id), 1, maxi(1, max_stat_cap))

## Retourne la jauge maximale d'un PJ pour une caractéristique (ou la jauge unique single_pool).
func get_gauge_max(char_id: String, charac_id: String) -> int:
	var gcfg: Dictionary = DataLoader.get_gauges_config()
	if _is_single_pool_mode():
		var sp_id: String = _get_single_pool_id()
		var base_pool: int = int(gcfg.get("single_pool_max", 12))
		var scale_stat: String = str(gcfg.get("single_pool_stat_id", "")).strip_edges()
		if scale_stat != "":
			base_pool += get_max_characteristic(char_id, scale_stat) * _get_gauge_multiplier()
		return maxi(1, base_pool + _sum_equipment_stat_mod(char_id, sp_id + "_gauge"))
	var mult: int = _get_gauge_multiplier()
	var max_cap: int = int(gcfg.get("gauge_max_cap", 12))
	return clampi(get_max_characteristic(char_id, charac_id) * mult + _sum_equipment_stat_mod(char_id, charac_id + "_gauge"), mult, maxi(mult, max_cap))

## Retourne la jauge courante (0..Max) d'un PJ pour une caractéristique (ou single_pool).
func get_gauge_value(char_id: String, charac_id: String) -> int:
	var target_id: String = _get_single_pool_id() if _is_single_pool_mode() else charac_id
	var gmax: int = get_gauge_max(char_id, target_id)
	if member_states.has(char_id):
		var st: Dictionary = member_states[char_id] as Dictionary
		var gv: Variant = st.get("gauges", {})
		if gv is Dictionary and (gv as Dictionary).has(target_id):
			return clampi(int((gv as Dictionary).get(target_id, gmax)), 0, gmax)
	return gmax

## Calcule la caractéristique effective d'un PJ (ceil(cur / mult) si degrade_effective_stat actif, sinon max).
func get_effective_characteristic(char_id: String, charac_id: String) -> int:
	var gcfg: Dictionary = DataLoader.get_gauges_config()
	var degrade: bool = bool(gcfg.get("degrade_effective_stat", not _is_single_pool_mode()))
	if not degrade or _is_single_pool_mode():
		return get_max_characteristic(char_id, charac_id)
	if member_states.has(char_id):
		var st: Dictionary = member_states[char_id] as Dictionary
		var gv: Variant = st.get("gauges", {})
		if gv is Dictionary and (gv as Dictionary).has(charac_id):
			var mult: int = _get_gauge_multiplier()
			var max_stat_cap: int = int(gcfg.get("stat_max", 5))
			var cur: int = clampi(int((gv as Dictionary).get(charac_id, 6)), 0, get_gauge_max(char_id, charac_id))
			return clampi(int((cur + mult - 1) / mult), 0, maxi(1, max_stat_cap))
	return get_max_characteristic(char_id, charac_id)

## Retourne le résumé ordonné des jauges du PJ (N caractéristiques en per_stat, ou 1 jauge en single_pool).
func get_member_gauges_summary(char_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _is_single_pool_mode():
		var sp_id: String = _get_single_pool_id()
		var sp_lbl: String = _get_single_pool_label()
		var cur_sp: int = get_gauge_value(char_id, sp_id)
		var max_sp: int = get_gauge_max(char_id, sp_id)
		out.append({
			"id": sp_id,
			"label": sp_lbl,
			"short": sp_lbl.substr(0, 3),
			"cur": cur_sp,
			"max": max_sp,
			"eff": cur_sp
		})
		return out
	var mult: int = _get_gauge_multiplier()
	for cdef in DataLoader.get_characteristics_catalog():
		var ch_id: String = str(cdef.get("id", "")).strip_edges()
		if ch_id == "":
			continue
		var lbl: String = str(cdef.get("label", ch_id))
		var cur: int = get_gauge_value(char_id, ch_id)
		var gmax: int = get_gauge_max(char_id, ch_id)
		out.append({
			"id": ch_id,
			"label": lbl,
			"short": lbl.substr(0, 3),
			"cur": cur,
			"max": gmax,
			"eff": clampi(int((cur + mult - 1) / mult), 0, 10)
		})
	return out

func is_member_ko(char_id: String) -> bool:
	if not bool(DataLoader.get_gauges_config().get("ko_at_zero", true)):
		return false
	for gid_k in _get_active_gauge_ids():
		if get_gauge_value(char_id, gid_k) <= 0:
			return true
	return false

func is_member_critical(char_id: String) -> bool:
	if is_member_ko(char_id):
		return false
	var crit_thr: int = int(DataLoader.get_gauges_config().get("crisis_threshold", 2))
	if crit_thr <= 0:
		return false
	for gid_k in _get_active_gauge_ids():
		if get_gauge_value(char_id, gid_k) <= crit_thr:
			return true
	return false

## Retourne l'ID de jauge le plus entamé (ou le plus bas si prefer_lowest).
func get_most_wounded_stat_id(char_id: String, prefer_lowest: bool = false) -> String:
	if _is_single_pool_mode():
		return _get_single_pool_id()
	var best_id: String = DataLoader.get_body_stat_id()
	var best_score: int = -999
	for ch_id in DataLoader.get_characteristic_ids():
		var cur: int = get_gauge_value(char_id, ch_id)
		var gmax: int = get_gauge_max(char_id, ch_id)
		var score: int = (100 - cur) if prefer_lowest else ((gmax - cur) * 10 + (10 - cur))
		if score > best_score:
			best_score = score
			best_id = ch_id
	return best_id

## Retourne la valeur de base d'une compétence sur la fiche du PJ.
func get_base_skill(char_id: String, skill_id: String) -> int:
	var prog: Dictionary = get_member_progression(char_id)
	var sk_var: Variant = prog.get("skills", {})
	if sk_var is Dictionary:
		var bounds: Vector2i = ProgressionServiceScript.get_progression_bounds()
		return clampi(int((sk_var as Dictionary).get(skill_id, 0)), bounds.x, bounds.y)
	return 0

## Somme les modificateurs de compétence apportés par les objets équipés du PJ.
func get_equipment_skill_bonus(char_id: String, skill_id: String) -> int:
	return ProgressionServiceScript.get_equipment_skill_bonus(_get_equipped_item_ids(char_id), skill_id)

## Calcule la compétence effective incluant base, bonus d'équipement et déblocage minimal à +1.
func get_effective_skill(char_id: String, skill_id: String) -> int:
	var base: int = get_base_skill(char_id, skill_id)
	var bonus: int = get_equipment_skill_bonus(char_id, skill_id)
	var total: int = base + bonus
	var unlocked_by_item: bool = false
	for iid in _get_equipped_item_ids(char_id):
		var idef: Dictionary = DataLoader.get_equipment_def(iid)
		var unl_var: Variant = idef.get("unlocks_skills", [])
		if unl_var is Array:
			for u_v in (unl_var as Array):
				if str(u_v) == skill_id:
					unlocked_by_item = true
					break
	if unlocked_by_item and total < 1:
		total = 1
	var bounds_eff: Vector2i = ProgressionServiceScript.get_progression_bounds()
	return clampi(total, bounds_eff.x, bounds_eff.y)

## Retourne le meilleur score effectif du sous-groupe actif pour une compétence donnée.
func get_best_active_group_skill(skill_id: String) -> int:
	var best: int = -3
	var active_ids: Array[String] = get_active_group_members()
	if active_ids.is_empty():
		return 0
	for cid in active_ids:
		var val: int = get_effective_skill(cid, skill_id)
		if val > best:
			best = val
	return best

## Retourne l'Attitude effective d'un PJ (base + bonus d'équipement).
func get_effective_attitude_for(char_id: String) -> int:
	var cdef: Dictionary = DataLoader.get_character(char_id)
	return maxi(0, int(cdef.get("attitude", 60)) + _sum_equipment_stat_mod(char_id, "attitude"))

## Retourne l'Aura effective d'un PJ (base + bonus d'équipement).
func get_effective_aura_for(char_id: String) -> int:
	var cdef: Dictionary = DataLoader.get_character(char_id)
	return maxi(0, int(cdef.get("aura", 2)) + _sum_equipment_stat_mod(char_id, "aura"))

## Retourne le plafond de Moral effectif d'un PJ (plancher 20).
func get_effective_moral_max(char_id: String) -> int:
	var cdef: Dictionary = DataLoader.get_character(char_id)
	return maxi(20, int(cdef.get("moral_max", 100)) + _sum_equipment_stat_mod(char_id, "moral_max"))

## Retourne le seuil de basculement en Crise d'autonomie (borné 5..90).
func get_effective_stress_threshold(char_id: String) -> int:
	var cdef: Dictionary = DataLoader.get_character(char_id)
	return clampi(int(cdef.get("stress_threshold", 35)) + _sum_equipment_stat_mod(char_id, "stress_threshold"), 5, 90)

## Liste les actions spéciales débloquées par les équipements portés par un PJ (dédupliquées).
func get_unlocked_equipment_actions(char_id: String) -> Array[Dictionary]:
	return ProgressionServiceScript.get_unlocked_equipment_actions(_get_equipped_item_ids(char_id))

## Enfile un lancer déterministe (utilisé par les tests automatisés).
func enqueue_forced_roll(d1: int, d2: int = 0) -> void:
	if d2 > 0:
		forced_roll_queue.append([clampi(d1, 1, 100), clampi(d2, 1, 100)])
	else:
		forced_roll_queue.append([clampi(d1, 1, 100)])

## Vide la file des lancers 2d6 forcés.
func clear_forced_rolls() -> void:
	forced_roll_queue.clear()
	map_stack.clear()

## Indique si un PJ possède l'action d'équipement demandée via son matériel porté.
func has_equipped_action(char_id: String, action_id: String) -> bool:
	for ad in get_unlocked_equipment_actions(char_id):
		if str(ad.get("id", "")) == action_id:
			return true
	return false

## Retourne l'ID du premier membre du sous-groupe actif équipé pour une action donnée (sinon "").
func get_active_group_member_with_action(action_id: String) -> String:
	for cid in get_active_group_members():
		if has_equipped_action(cid, action_id):
			return cid
	return ""

## Indique si au moins un membre du sous-groupe actif débloque l'action d'équipement demandée.
func has_action_in_active_group(action_id: String) -> bool:
	return get_active_group_member_with_action(action_id) != ""

## Retourne le nom affiché de l'objet porté par le PJ qui débloque l'action donnée.
func get_equipped_action_item_name(char_id: String, action_id: String) -> String:
	for iid in _get_equipped_item_ids(char_id):
		var idef: Dictionary = DataLoader.get_equipment_def(iid)
		var acts_var: Variant = idef.get("unlocks_actions", [])
		if acts_var is Array:
			for av in (acts_var as Array):
				if av is Dictionary and str((av as Dictionary).get("id", "")) == action_id:
					return str(idef.get("name", iid))
	return ""

## Analyse les équipements portés par un PJ et retourne ses capacités de tir et bonus de lancer.
func get_ranged_combat_profile(char_id: String) -> Dictionary:
	return ProgressionServiceScript.get_ranged_combat_profile(_get_equipped_item_ids(char_id))

## Retourne l'identifiant de caractéristique rattaché à une compétence (esprit, corps ou energie).
func get_skill_charac_id(skill_id: String) -> String:
	var sk_def: Dictionary = DataLoader.get_skill_def(skill_id)
	return str(sk_def.get("charac", "esprit"))

## Retourne le libellé lisible d'une caractéristique selon le ruleset du pack actif.
func get_charac_label(charac_id: String) -> String:
	return DataLoader.get_characteristic_label(charac_id)

## Sélectionne le meilleur lanceur du groupe actif (ou le personnage imposé) pour un test de compétence.
func get_best_active_group_roller(skill_id: String, specific_char_id: String = "") -> Dictionary:
	var leader_cid: String = DataLoader.get_leader_char_id()
	var charac_id: String = get_skill_charac_id(skill_id)
	var charac_lbl: String = get_charac_label(charac_id)
	var sk_name: String = str(DataLoader.get_skill_def(skill_id).get("name", skill_id))
	var candidates: Array[String] = []
	if specific_char_id != "" and DataLoader.characters.has(specific_char_id):
		candidates.append(specific_char_id)
	else:
		candidates = get_active_group_members()
		if candidates.is_empty():
			candidates = [leader_cid]
	return StreetRollEngineScript.pick_best_roller(
		candidates, skill_id, leader_cid, charac_id, charac_lbl, sk_name,
		Callable(self, "get_effective_characteristic"),
		Callable(self, "get_effective_skill"),
		func(cid: String) -> String: return str(DataLoader.get_character(cid).get("name", cid))
	)

func _get_active_dice_cfg() -> Dictionary:
	var dv: Variant = DataLoader.get_ruleset_value("dice", {})
	return dv as Dictionary if (dv is Dictionary) else {}

## Calcule la probabilité exacte (%) de réussite selon ruleset.dice (par défaut 2d6 + mod >= dc).
func compute_street_roll_chance(mod: int, dc: int) -> int:
	return StreetRollEngineScript.compute_chance(mod, dc, _get_active_dice_cfg())

## Prévisualise sans lancer les dés un jet (chance_pct, formule, modificateurs et état Faille).
func preview_street_roll(char_id: String, skill_id: String, dc: int, bonus: int = 0, bonus_label: String = "") -> Dictionary:
	var charac_id: String = get_skill_charac_id(skill_id)
	var charac_lbl: String = get_charac_label(charac_id)
	var charac_val: int = get_effective_characteristic(char_id, charac_id)
	var sk_def: Dictionary = DataLoader.get_skill_def(skill_id)
	var sk_name: String = str(sk_def.get("name", skill_id))
	var sk_val: int = get_effective_skill(char_id, skill_id)
	var cname: String = str(DataLoader.get_character(char_id).get("name", char_id))
	return StreetRollEngineScript.build_preview(char_id, cname, charac_id, charac_lbl, charac_val, skill_id, sk_name, sk_val, dc, bonus, bonus_label, _get_active_dice_cfg())

## Exécute un jet selon ruleset.dice (ou consomme forced_roll_queue) et produit le verdict complet.
func perform_street_roll(char_id: String, skill_id: String, dc: int, bonus: int = 0, bonus_label: String = "") -> Dictionary:
	var pv: Dictionary = preview_street_roll(char_id, skill_id, dc, bonus, bonus_label)
	return StreetRollEngineScript.resolve_roll(pv, forced_roll_queue, _get_active_dice_cfg())

## Retourne le coût en XP du prochain rang de compétence (-1 si plafond +5 atteint).
func get_skill_upgrade_cost(current_val: int, is_new_learn: bool = false) -> int:
	return ProgressionServiceScript.get_skill_upgrade_cost(current_val, is_new_learn)

## Attribue de l'XP à un PJ ou à l'ensemble de la bande ("all").
func add_xp(char_id: String, amount: int) -> void:
	if amount <= 0:
		return
	if char_id == "all":
		for cid in squad_members:
			add_xp(cid, amount)
		return
	var prog: Dictionary = get_member_progression(char_id)
	prog["xp"] = int(prog.get("xp", 0)) + amount
	member_progression[char_id] = prog
	var cname: String = str(DataLoader.get_character(char_id).get("name", char_id))
	add_log("XP %s : +%d XP" % [cname, amount])
	state_changed.emit()

## Dépense l'XP d'un PJ pour monter d'un cran une compétence (-3..+5) si le budget le permet.
func upgrade_member_skill(char_id: String, skill_id: String) -> bool:
	return ProgressionServiceScript.upgrade_member_skill(self, char_id, skill_id)

## Inscrit un Trait narratif permanent sur la fiche d'un PJ s'il ne le possède pas encore.
func add_trait(char_id: String, trait_label: String) -> void:
	ProgressionServiceScript.add_trait(self, char_id, trait_label)

## Ajoute un équipement connu au coffre partagé de la bande sans doublon.
func add_to_box_stash(item_id: String) -> void:
	if item_id == "" or DataLoader.get_equipment_def(item_id).is_empty():
		return
	if not box_stash.has(item_id):
		box_stash.append(item_id)
		var iname: String = str(DataLoader.get_equipment_def(item_id).get("name", item_id))
		add_log("%s : +%s" % [get_stash_label(), iname])
		state_changed.emit()

## Retire un objet du coffre partagé ou de l'équipement porté par un membre de la bande.
func remove_item_from_group_or_stash(item_id: String) -> bool:
	return ProgressionServiceScript.remove_item_from_group_or_stash(self, item_id)

## Vérifie si un objet est présent dans le coffre partagé ou porté dans le groupe actif.
func has_item_in_active_group_or_stash(item_id: String) -> bool:
	if box_stash.has(item_id):
		return true
	for cid in get_active_group_members():
		if _get_equipped_item_ids(cid).has(item_id):
			return true
	return false

## Équipe un objet depuis box_stash sur le PJ (en renvoyant l'éventuel objet remplacé au coffre).
func equip_item(char_id: String, item_id: String) -> bool:
	return ProgressionServiceScript.equip_item(self, char_id, item_id)

## Retire l'objet porté sur l'emplacement donné et le replace dans le coffre partagé.
func unequip_slot(char_id: String, slot_name: String) -> bool:
	return ProgressionServiceScript.unequip_slot(self, char_id, slot_name)

func _sync_gauge_bounds_for(char_id: String) -> void:
	if not member_states.has(char_id):
		return
	var st: Dictionary = get_member_state(char_id)
	var gv: Variant = st.get("gauges", {})
	var g_map: Dictionary = (gv as Dictionary).duplicate(true) if (gv is Dictionary) else {}
	var gmv: Variant = st.get("gauges_max", {})
	var gm_map: Dictionary = (gmv as Dictionary).duplicate(true) if (gmv is Dictionary) else {}
	for gid_k in _get_active_gauge_ids():
		var new_max: int = get_gauge_max(char_id, gid_k)
		var old_max: int = int(gm_map.get(gid_k, new_max))
		var cur: int = int(g_map.get(gid_k, new_max))
		if g_map.has(gid_k) and new_max != old_max:
			cur = clampi(cur + (new_max - old_max), 1 if cur > 0 else 0, new_max)
		else:
			cur = clampi(cur, 0, new_max)
		g_map[gid_k] = cur
		gm_map[gid_k] = new_max
	st["gauges"] = g_map
	st["gauges_max"] = gm_map
	st["stress_active"] = is_member_critical(char_id)
	member_states[char_id] = st

func _sync_moral_bounds_for(char_id: String) -> void:
	_sync_gauge_bounds_for(char_id)

func get_lowest_vital_ratio() -> int:
	var low_pct: int = 100
	for cid in squad_members:
		for gid_k in _get_active_gauge_ids():
			var cur: int = get_gauge_value(cid, gid_k)
			var gmax: int = maxi(1, get_gauge_max(cid, gid_k))
			var pct: int = int((cur * 100) / gmax)
			if pct < low_pct:
				low_pct = pct
	return low_pct

func get_lowest_moral() -> int:
	return get_lowest_vital_ratio()

## Modifie la jauge (0..Max) d'une caractéristique (ou single_pool / "wounded") d'un PJ ou de toute l'escouade ("all").
func modify_charac_gauge(char_id: String, stat_alias_or_id: String, delta: int) -> int:
	if char_id == "all":
		for cid in squad_members:
			modify_charac_gauge(cid, stat_alias_or_id, delta)
		return delta
	if not member_states.has(char_id):
		return 0
	_sync_gauge_bounds_for(char_id)
	var st: Dictionary = get_member_state(char_id)
	var g_map: Dictionary = (st.get("gauges", {}) as Dictionary).duplicate(true)
	var stat_id: String = ""
	if _is_single_pool_mode():
		stat_id = _get_single_pool_id()
	elif stat_alias_or_id == "wounded" or (delta > 0 and stat_alias_or_id == ""):
		stat_id = get_most_wounded_stat_id(char_id, false)
	else:
		stat_id = DataLoader.resolve_stat_alias(stat_alias_or_id)
	var g_max: int = get_gauge_max(char_id, stat_id)
	var old_g: int = int(g_map.get(stat_id, g_max))
	var new_g: int = clampi(old_g + delta, 0, g_max)
	g_map[stat_id] = new_g
	st["gauges"] = g_map
	st["stress_active"] = is_member_critical(char_id)
	member_states[char_id] = st
	if delta != 0 and squad_members.has(char_id):
		var cdef: Dictionary = DataLoader.get_character(char_id)
		var cname: String = str(cdef.get("name", char_id))
		var slbl: String = _get_single_pool_label() if _is_single_pool_mode() else DataLoader.get_characteristic_label(stat_id)
		var sign_txt: String = "+" if delta > 0 else ""
		var mult: int = _get_gauge_multiplier()
		add_log("%s — %s %s%d (%d/%d, niv. %d)" % [cname, slbl, sign_txt, delta, new_g, g_max, clampi(int((new_g + mult - 1) / mult), 0, 10)])
	state_changed.emit()
	return new_g - old_g

## Récupération post-rencontre : relève toute jauge à 0 à post_combat_recover_to (2 par défaut), ou restaure tout si full_rest.
func recover_after_encounter(full_rest: bool = false) -> void:
	var rec_to: int = int(DataLoader.get_gauges_config().get("post_combat_recover_to", 2))
	for cid in squad_members:
		if not member_states.has(cid):
			continue
		_sync_gauge_bounds_for(cid)
		var st: Dictionary = get_member_state(cid)
		var g_map: Dictionary = (st.get("gauges", {}) as Dictionary).duplicate(true)
		for gid_k in _get_active_gauge_ids():
			var g_max: int = get_gauge_max(cid, gid_k)
			var cur: int = int(g_map.get(gid_k, g_max))
			if full_rest:
				g_map[gid_k] = g_max
			elif cur <= 0:
				g_map[gid_k] = mini(rec_to, g_max)
			elif cur < g_max:
				g_map[gid_k] = mini(g_max, cur + 1)
		st["gauges"] = g_map
		st["stress_active"] = is_member_critical(cid)
		member_states[cid] = st
	state_changed.emit()

func modify_moral(char_id: String, delta: int) -> void:
	if delta == 0:
		return
	var scaled: int = clampi(int(round(float(absi(delta)) / 3.0)), 1, 3)
	if delta > 0:
		modify_charac_gauge(char_id, "wounded", scaled)
	else:
		modify_charac_gauge(char_id, "mind", -scaled)

func recruit_member(char_id: String) -> void:
	if not DataLoader.characters.has(char_id):
		return
	if not squad_members.has(char_id):
		squad_members.append(char_id)
		var active_pos: Vector2 = get_active_group_grid_pos()
		var st: Dictionary = get_member_state(char_id)
		st["location_id"] = get_active_location_id()
		st["grid_x"] = active_pos.x
		st["grid_y"] = active_pos.y
		st["group_id"] = active_group_id
		st["order_label"] = "Recruté"
		member_states[char_id] = st
		var cdef: Dictionary = DataLoader.get_character(char_id)
		var st_cfg_v: Variant = DataLoader.scenario_manifest.get("start_state", {})
		var tpl: String = "{name} rejoint la bande !"
		if st_cfg_v is Dictionary:
			tpl = str((st_cfg_v as Dictionary).get("recruit_log_template", tpl))
		add_log(tpl.replace("{name}", str(cdef.get("name", char_id))))
		state_changed.emit()

func set_flag(flag_name: String, val: bool = true) -> void:
	flags[flag_name] = val
	state_changed.emit()

func has_flag(flag_name: String) -> bool:
	return bool(flags.get(flag_name, false))

func unlock_clue(clue_text: String) -> void:
	if clue_text != "" and not clues.has(clue_text):
		clues.append(clue_text)
		add_log("Piste : " + clue_text)
		state_changed.emit()

func set_phase(new_phase: String) -> void:
	if phase == new_phase:
		return
	phase = new_phase
	var pt_v: Variant = DataLoader.scenario_manifest.get("phase_transitions", {})
	var pt: Dictionary = pt_v as Dictionary if pt_v is Dictionary else {}
	if new_phase == "twilight":
		clock_minutes = int(pt.get("twilight_clock_minutes", 20 * 60 + 15))
	elif new_phase == "night":
		clock_minutes = int(pt.get("night_clock_minutes", 22 * 60 + 10))
	phase_changed.emit(new_phase)
	state_changed.emit()

func advance_clock(minutes_add: int) -> void:
	clock_minutes = posmod(clock_minutes + minutes_add, 24 * 60)
	state_changed.emit()

func format_clock() -> String:
	var h: int = int(clock_minutes / 60) % 24
	var m: int = clock_minutes % 60
	return "%02d h %02d" % [h, m]

func cycle_station() -> int:
	if DataLoader.radio_stations.is_empty():
		return 0
	current_station_idx = (current_station_idx + 1) % DataLoader.radio_stations.size()
	state_changed.emit()
	return current_station_idx

func _snap_zoom_level(raw_lvl: int) -> int:
	var lvls: Array[int] = DataLoader.get_map_levels()
	var clamped: int = clampi(raw_lvl, 1, 4)
	if lvls.has(clamped):
		return clamped
	for l in lvls:
		if l >= clamped:
			return l
	return 4

func set_zoom_view(level: int, map_id: String = "") -> void:
	var target_lvl: int = _snap_zoom_level(level)
	current_zoom_level = target_lvl
	if target_lvl == 1 and map_id != "":
		current_region_id = map_id
	elif target_lvl == 2 and map_id != "":
		current_department_id = map_id
	elif target_lvl == 3 and map_id != "":
		current_city_id = map_id

	var emit_id: String = map_id
	if emit_id == "":
		if target_lvl == 1:
			emit_id = current_region_id
		elif target_lvl == 2:
			emit_id = current_department_id
		elif target_lvl == 3:
			emit_id = current_city_id
		else:
			emit_id = get_active_location_id()
	zoom_changed.emit(current_zoom_level, emit_id)
	state_changed.emit()

## Sérialise l'état complet de la partie dans un Dictionnaire prêt pour l'export JSON.
func to_save_dict() -> Dictionary:
	var clues_copy: Array[String] = []
	for c in clues:
		clues_copy.append(c)
	var log_copy: Array[String] = []
	for entry in activity_log:
		log_copy.append(entry)
	var squad_copy: Array[String] = []
	for sid in squad_members:
		squad_copy.append(sid)
	var stash_copy: Array[String] = []
	for iid in box_stash:
		stash_copy.append(iid)
	var unl_copy: Array[String] = []
	for nid in unlocked_nodes:
		unl_copy.append(nid)
	return {
		"scenario_id": current_scenario_id,
		"scenario_completed": scenario_completed,
		"unlocked_nodes": unl_copy,
		"phase": phase,
		"clock_minutes": clock_minutes,
		"resources": resources.duplicate(true),
		"flags": flags.duplicate(true),
		"clues": clues_copy,
		"activity_log": log_copy,
		"squad_members": squad_copy,
		"member_states": member_states.duplicate(true),
		"member_progression": member_progression.duplicate(true),
		"box_stash": stash_copy,
		"active_group_id": active_group_id,
		"current_station_idx": current_station_idx,
		"last_encounter_outcome": last_encounter_outcome,
		"current_zoom_level": current_zoom_level,
		"current_region_id": current_region_id,
		"current_department_id": current_department_id,
		"current_city_id": current_city_id,
		"map_stack": map_stack.duplicate(),
		"leader_char_id": DataLoader.get_leader_char_id()
	}

## Restaure le profil du protagoniste et l'état complet d'une session depuis une sauvegarde JSON.
func load_from_save_dict(profile_data: Dictionary, state_data: Dictionary) -> void:
	var saved_scen: String = str(state_data.get("scenario_id", DataLoader.get_default_scenario_id()))
	DataLoader.ensure_scenario_loaded(saved_scen)
	current_scenario_id = DataLoader.active_scenario_id
	scenario_completed = bool(state_data.get("scenario_completed", false))

	leader_profile = profile_data.duplicate(true)
	var saved_lcid: String = str(state_data.get("leader_char_id", "")).strip_edges()
	var saved_sq_v: Variant = leader_profile.get("selected_squad_ids", [])
	var is_roster_save: bool = (saved_sq_v is Array and not (saved_sq_v as Array).is_empty())
	if saved_lcid != "" and DataLoader.characters.has(saved_lcid):
		DataLoader.set_runtime_leader_char_id(saved_lcid)
	var lp_name: String = str(leader_profile.get("name", "Alex")).strip_edges()
	if lp_name == "":
		lp_name = "Alex"
	leader_profile["name"] = lp_name
	if not is_roster_save:
		DataLoader.apply_leader_profile(leader_profile)

	var st_cfg_v: Variant = DataLoader.scenario_manifest.get("start_state", {})
	var st_cfg: Dictionary = st_cfg_v as Dictionary if st_cfg_v is Dictionary else {}
	var sh_cfg_v: Variant = DataLoader.scenario_manifest.get("start_hierarchy", {})
	var sh_cfg: Dictionary = sh_cfg_v as Dictionary if sh_cfg_v is Dictionary else {}

	phase = str(state_data.get("phase", str(st_cfg.get("phase", "day"))))
	clock_minutes = int(state_data.get("clock_minutes", int(st_cfg.get("clock_minutes", 1050))))
	resources.clear()
	for rdef in DataLoader.get_resources_catalog():
		var rid: String = str(rdef.get("id", ""))
		if rid != "":
			resources[rid] = int(rdef.get("default", 0))
	var st_res_v: Variant = st_cfg.get("resources", {})
	if st_res_v is Dictionary:
		var st_res: Dictionary = st_res_v as Dictionary
		for rk in st_res.keys():
			resources[str(rk)] = int(st_res.get(rk, 0))
	var saved_res_v: Variant = state_data.get("resources", {})
	if saved_res_v is Dictionary:
		var saved_res: Dictionary = saved_res_v as Dictionary
		for srk in saved_res.keys():
			resources[str(srk)] = int(saved_res.get(srk, 0))
	for leg_rk in ["francs", "faveurs", "notoriete"]:
		if state_data.has(leg_rk) and not (saved_res_v is Dictionary and (saved_res_v as Dictionary).has(leg_rk)):
			resources[leg_rk] = int(state_data.get(leg_rk, 0))

	unlocked_nodes.clear()
	var unl_var: Variant = state_data.get("unlocked_nodes", [])
	if unl_var is Array:
		for uv in (unl_var as Array):
			unlocked_nodes.append(str(uv))

	flags.clear()
	var fl_var: Variant = state_data.get("flags", {})
	if fl_var is Dictionary:
		var fl_d: Dictionary = fl_var as Dictionary
		for fk in fl_d.keys():
			flags[str(fk)] = bool(fl_d.get(fk, false))

	clues.clear()
	var cl_var: Variant = state_data.get("clues", [])
	if cl_var is Array:
		for cv in (cl_var as Array):
			clues.append(str(cv))

	activity_log.clear()
	var log_var: Variant = state_data.get("activity_log", [])
	if log_var is Array:
		for lv in (log_var as Array):
			activity_log.append(str(lv))

	squad_members.clear()
	var sq_var: Variant = state_data.get("squad_members", [])
	if sq_var is Array:
		for sv in (sq_var as Array):
			squad_members.append(str(sv))

	member_states.clear()
	var ms_var: Variant = state_data.get("member_states", {})
	if ms_var is Dictionary:
		var ms_d: Dictionary = ms_var as Dictionary
		for cid_k in ms_d.keys():
			var st_v: Variant = ms_d.get(cid_k, {})
			if st_v is Dictionary:
				member_states[str(cid_k)] = (st_v as Dictionary).duplicate(true)

	member_progression.clear()
	var mp_var: Variant = state_data.get("member_progression", {})
	if mp_var is Dictionary:
		var mp_d: Dictionary = mp_var as Dictionary
		for pid_k in mp_d.keys():
			var p_v: Variant = mp_d.get(pid_k, {})
			if p_v is Dictionary:
				member_progression[str(pid_k)] = (p_v as Dictionary).duplicate(true)
	for cid_var in DataLoader.characters.keys():
		_ensure_progression_entry(str(cid_var), 0)
		_sync_gauge_bounds_for(str(cid_var))

	box_stash.clear()
	if state_data.has("box_stash"):
		var bs_var: Variant = state_data.get("box_stash", [])
		if bs_var is Array:
			for iv in (bs_var as Array):
				box_stash.append(str(iv))
	else:
		var raw_def_stash: Variant = st_cfg.get("stash_items", [])
		if raw_def_stash is Array:
			for ds in (raw_def_stash as Array):
				box_stash.append(str(ds))
	forced_roll_queue.clear()
	map_stack.clear()

	active_group_id = int(state_data.get("active_group_id", 0))
	current_station_idx = int(state_data.get("current_station_idx", 0))
	last_encounter_outcome = str(state_data.get("last_encounter_outcome", ""))
	current_zoom_level = _snap_zoom_level(int(state_data.get("current_zoom_level", int(sh_cfg.get("zoom_level", 4)))))
	current_region_id = str(state_data.get("current_region_id", str(sh_cfg.get("region_id", ""))))
	current_department_id = str(state_data.get("current_department_id", str(sh_cfg.get("department_id", ""))))
	current_city_id = str(state_data.get("current_city_id", str(sh_cfg.get("city_id", ""))))
	map_stack.clear()
	var ms_stack_v: Variant = state_data.get("map_stack", [])
	if ms_stack_v is Array:
		for msv in (ms_stack_v as Array):
			var ms_str: String = str(msv).strip_edges()
			if ms_str != "":
				map_stack.append(ms_str)
	if map_stack.is_empty():
		for legacy_nid in [current_region_id, current_department_id, current_city_id]:
			if legacy_nid != "":
				map_stack.append(legacy_nid)
	has_active_session = true

	var emit_id: String = current_region_id
	if current_zoom_level == 2:
		emit_id = current_department_id
	elif current_zoom_level == 3:
		emit_id = current_city_id
	elif current_zoom_level == 4:
		emit_id = get_active_location_id()

	phase_changed.emit(phase)
	active_group_changed.emit(active_group_id)
	zoom_changed.emit(current_zoom_level, emit_id)
	state_changed.emit()

## Empile un nœud hiérarchique de carte dans map_stack et synchronise les champs hérités.
func push_map_node(node_id: String) -> void:
	var nid: String = node_id.strip_edges()
	if nid == "":
		return
	if map_stack.is_empty() or map_stack[map_stack.size() - 1] != nid:
		map_stack.append(nid)
	if map_stack.size() >= 1:
		current_region_id = map_stack[0]
	if map_stack.size() >= 2:
		current_department_id = map_stack[1]
	if map_stack.size() >= 3:
		current_city_id = map_stack[2]

## Dépile le dernier nœud hiérarchique de carte (en conservant la racine) et retourne le nœud actif.
func pop_map_node() -> String:
	if map_stack.size() > 1:
		map_stack.pop_back()
	if map_stack.is_empty():
		return ""
	return map_stack[map_stack.size() - 1]

## Retourne la valeur courante d'une ressource générique.
func get_resource(res_id: String, fallback: int = 0) -> int:
	return int(resources.get(res_id, fallback))

## Définit la valeur d'une ressource en respectant les bornes min/max éventuelles de rules/resources.json.
func set_resource(res_id: String, value: int) -> void:
	var rdef: Dictionary = DataLoader.get_resource_def(res_id)
	var clamped: int = value
	if rdef.has("min"):
		clamped = maxi(int(rdef.get("min", clamped)), clamped)
	if rdef.has("max"):
		clamped = mini(int(rdef.get("max", clamped)), clamped)
	resources[res_id] = clamped

## Applique un delta positif ou négatif sur une ressource générique et retourne sa nouvelle valeur.
func modify_resource(res_id: String, delta: int) -> int:
	var next_v: int = get_resource(res_id, 0) + delta
	set_resource(res_id, next_v)
	return get_resource(res_id, 0)
