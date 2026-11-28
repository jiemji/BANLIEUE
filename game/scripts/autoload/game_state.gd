## Source unique de vérité de la session active, découplée de tout scénario spécifique.
## Pilote le lancement d'un pack scénario isolé (neuf ou avec import de cassette Option 3A), les stats, l'équipement et les Jets de rue 2d6.
extends Node

signal state_changed
signal phase_changed(new_phase: String)
signal active_group_changed(group_id: int)
signal zoom_changed(level: int, map_id: String)
signal log_added(entry: String)

const EQUIP_SLOTS: Array[String] = ["look_top", "look_bottom", "tool", "fetish"]

var current_scenario_id: String = ""
var scenario_completed: bool = false
var unlocked_nodes: Array[String] = []

var phase: String = "day" # "day", "twilight", "night"
var clock_minutes: int = 17 * 60 + 30
var francs: int = 25
var faveurs: int = 0
var notoriete: int = 1
var aura_bonus: int = 0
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
	if st_cfg.has("francs") or not resources.has("francs"):
		resources["francs"] = int(st_cfg.get("francs", resources.get("francs", 25)))
	if st_cfg.has("faveurs") or not resources.has("faveurs"):
		resources["faveurs"] = int(st_cfg.get("faveurs", resources.get("faveurs", 0)))
	if st_cfg.has("notoriete") or not resources.has("notoriete"):
		resources["notoriete"] = int(st_cfg.get("notoriete", resources.get("notoriete", 1)))
	if st_cfg.has("aura_bonus") or not resources.has("aura_bonus"):
		resources["aura_bonus"] = int(st_cfg.get("aura_bonus", resources.get("aura_bonus", 0)))
	_sync_legacy_resources_from_dict()

	flags.clear()
	clues.clear()
	activity_log.clear()
	unlocked_nodes.clear()
	squad_members.clear()
	member_states.clear()
	member_progression.clear()
	box_stash.clear()
	forced_roll_queue.clear()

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

	leader_profile = {
		"name": chosen_name,
		"archetype_id": chosen_arch_id,
		"portrait_id": chosen_port_id,
		"portrait_path": str(port_def.get("portrait", str(eff_profile.get("portrait_path", "")))),
		"head_path": str(port_def.get("head", str(eff_profile.get("head_path", "")))),
		"default_top_path": str(port_def.get("default_top", str(eff_profile.get("default_top_path", "")))),
		"default_bottom_path": str(port_def.get("default_bottom", str(eff_profile.get("default_bottom_path", ""))))
	}
	DataLoader.apply_leader_profile(leader_profile)

	if not arch_def.is_empty():
		var rbon_v: Variant = arch_def.get("resource_bonuses", {})
		if rbon_v is Dictionary:
			var rbon_d: Dictionary = rbon_v as Dictionary
			for rbk in rbon_d.keys():
				modify_resource(str(rbk), int(rbon_d.get(rbk, 0)))
		if int(arch_def.get("francs_bonus", 0)) != 0:
			modify_resource("francs", int(arch_def.get("francs_bonus", 0)))
		if int(arch_def.get("faveurs_bonus", 0)) != 0:
			modify_resource("faveurs", int(arch_def.get("faveurs_bonus", 0)))
		if int(arch_def.get("aura_bonus", 0)) != 0:
			modify_resource("aura_bonus", int(arch_def.get("aura_bonus", 0)))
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
		var in_default: bool = bool(cdef.get("in_squad_default", false))
		_ensure_progression_entry(cid, 40 if cid == leader_cid else (20 if in_default else 0))
		var m_start: int = int(cdef.get("moral_start", 60))
		var m_max: int = get_effective_moral_max(cid)
		var threshold: int = get_effective_stress_threshold(cid)
		member_states[cid] = {
			"moral": clampi(m_start, 0, m_max),
			"moral_max": m_max,
			"location_id": start_loc_id,
			"grid_x": sp_x,
			"grid_y": sp_y,
			"group_id": 0,
			"order_label": "En bande",
			"stress_active": m_start <= threshold
		}
		if in_default:
			squad_members.append(cid)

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
	if gs_d.has("francs"):
		set_resource("francs", maxi(francs, int(gs_d.get("francs", francs))))
	if gs_d.has("faveurs"):
		set_resource("faveurs", maxi(faveurs, int(gs_d.get("faveurs", faveurs))))
	if gs_d.has("notoriete"):
		set_resource("notoriete", maxi(notoriete, int(gs_d.get("notoriete", notoriete))))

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

	add_log("Cassette importée : %s retrouve la bande (Notoriété %d, %d membres)." % [str(leader_profile.get("name", "Alex")), notoriete, squad_members.size()])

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

func get_total_aura() -> int:
	var best_aura: int = 0
	var active_ids: Array[String] = get_active_group_members()
	for cid in active_ids:
		var cf: int = get_effective_aura_for(cid)
		if cf > best_aura:
			best_aura = cf
	var size_bonus: int = max(0, active_ids.size() - 1)
	return best_aura + aura_bonus + size_bonus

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
	var total: int = 0
	for iid in _get_equipped_item_ids(char_id):
		var idef: Dictionary = DataLoader.get_equipment_def(iid)
		var sm_var: Variant = idef.get("stat_mods", {})
		if sm_var is Dictionary:
			total += int((sm_var as Dictionary).get(stat_key, 0))
	return total

## Calcule la caractéristique effective (1..5) d'un PJ en cumulant base et bonus d'équipement.
func get_effective_characteristic(char_id: String, charac_id: String) -> int:
	var cdef: Dictionary = DataLoader.get_character(char_id)
	var ch_var: Variant = cdef.get("characteristics", {})
	var base: int = 3
	if ch_var is Dictionary:
		base = int((ch_var as Dictionary).get(charac_id, 3))
	return clampi(base + _sum_equipment_stat_mod(char_id, charac_id), 1, 5)

## Retourne la valeur de base (-3..+5) d'une compétence sur la fiche du PJ.
func get_base_skill(char_id: String, skill_id: String) -> int:
	var prog: Dictionary = get_member_progression(char_id)
	var sk_var: Variant = prog.get("skills", {})
	if sk_var is Dictionary:
		return clampi(int((sk_var as Dictionary).get(skill_id, 0)), -3, 5)
	return 0

## Somme les modificateurs de compétence apportés par les objets équipés du PJ.
func get_equipment_skill_bonus(char_id: String, skill_id: String) -> int:
	var bonus: int = 0
	for iid in _get_equipped_item_ids(char_id):
		var idef: Dictionary = DataLoader.get_equipment_def(iid)
		var mods_var: Variant = idef.get("skill_mods", {})
		if mods_var is Dictionary:
			bonus += int((mods_var as Dictionary).get(skill_id, 0))
	return bonus

## Calcule la compétence effective (-3..+5) incluant base, bonus d'équipement et déblocage minimal à +1.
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
	return clampi(total, -3, 5)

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
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for iid in _get_equipped_item_ids(char_id):
		var idef: Dictionary = DataLoader.get_equipment_def(iid)
		var acts_var: Variant = idef.get("unlocks_actions", [])
		if acts_var is Array:
			for av in (acts_var as Array):
				if av is Dictionary:
					var ad: Dictionary = av as Dictionary
					var aid: String = str(ad.get("id", ""))
					if aid != "" and not seen.has(aid):
						seen[aid] = true
						out.append(ad.duplicate(true))
	return out

## Enfile un lancer 2d6 déterministe (utilisé par les tests automatisés).
func enqueue_forced_roll(d1: int, d2: int) -> void:
	forced_roll_queue.append([clampi(d1, 1, 6), clampi(d2, 1, 6)])

## Vide la file des lancers 2d6 forcés.
func clear_forced_rolls() -> void:
	forced_roll_queue.clear()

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
	var has_ranged: bool = false
	var ranged_bonus: int = 0
	var ranged_label: String = ""
	var item_id: String = ""
	var item_name: String = ""
	var throw_bonus: int = 0
	var throw_label: String = ""
	for iid in _get_equipped_item_ids(char_id):
		var idef: Dictionary = DataLoader.get_equipment_def(iid)
		var ct_v: Variant = idef.get("combat_tags", [])
		if ct_v is Array:
			var ct_arr: Array = ct_v as Array
			if ct_arr.has("ranged_shoot"):
				has_ranged = true
				var rb: int = int(idef.get("ranged_bonus", 0))
				if rb >= ranged_bonus:
					ranged_bonus = rb
					ranged_label = str(idef.get("ranged_label", idef.get("name", iid)))
					item_id = iid
					item_name = str(idef.get("name", iid))
			if ct_arr.has("throw_bonus"):
				var tb: int = int(idef.get("throw_bonus", 1))
				throw_bonus += tb
				throw_label = str(idef.get("ranged_label", idef.get("name", iid)))
	return {
		"has_ranged": has_ranged,
		"ranged_bonus": ranged_bonus,
		"ranged_label": ranged_label,
		"item_id": item_id,
		"item_name": item_name,
		"throw_bonus": throw_bonus,
		"throw_label": throw_label
	}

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

	var best_cid: String = candidates[0]
	var best_total: int = -999
	var best_sk: int = -999
	for cid in candidates:
		var c_val: int = get_effective_characteristic(cid, charac_id)
		var s_val: int = get_effective_skill(cid, skill_id)
		var t_val: int = c_val + s_val
		var is_better: bool = false
		if t_val > best_total:
			is_better = true
		elif t_val == best_total:
			if s_val > best_sk:
				is_better = true
			elif s_val == best_sk and cid == leader_cid and best_cid != leader_cid:
				is_better = true
		if is_better:
			best_total = t_val
			best_sk = s_val
			best_cid = cid

	var chosen_charac: int = get_effective_characteristic(best_cid, charac_id)
	var chosen_sk: int = get_effective_skill(best_cid, skill_id)
	var cname: String = str(DataLoader.get_character(best_cid).get("name", best_cid))
	return {
		"char_id": best_cid,
		"char_name": cname,
		"charac_id": charac_id,
		"charac_label": charac_lbl,
		"charac_val": chosen_charac,
		"skill_id": skill_id,
		"skill_name": sk_name,
		"skill_val": chosen_sk,
		"mod": chosen_charac + chosen_sk,
		"is_flaw": chosen_sk < 0
	}

## Calcule la probabilité exacte (3..97 %) de réussir 2d6 + mod >= dc (double 1 = échec, double 6 = succès).
func compute_street_roll_chance(mod: int, dc: int) -> int:
	var wins: int = 0
	for d1 in range(1, 7):
		for d2 in range(1, 7):
			if d1 == 1 and d2 == 1:
				continue
			if d1 == 6 and d2 == 6:
				wins += 1
			elif d1 + d2 + mod >= dc:
				wins += 1
	return clampi(int(round(float(wins) * 100.0 / 36.0)), 3, 97)

## Prévisualise sans lancer les dés un Jet de rue (chance_pct, formule, modificateurs et état Faille).
func preview_street_roll(char_id: String, skill_id: String, dc: int, bonus: int = 0, bonus_label: String = "") -> Dictionary:
	var charac_id: String = get_skill_charac_id(skill_id)
	var charac_lbl: String = get_charac_label(charac_id)
	var charac_val: int = get_effective_characteristic(char_id, charac_id)
	var sk_def: Dictionary = DataLoader.get_skill_def(skill_id)
	var sk_name: String = str(sk_def.get("name", skill_id))
	var sk_val: int = get_effective_skill(char_id, skill_id)
	var cdef: Dictionary = DataLoader.get_character(char_id)
	var cname: String = str(cdef.get("name", char_id))
	var mod: int = charac_val + sk_val + bonus
	var chance_pct: int = compute_street_roll_chance(mod, dc)
	var is_flaw: bool = sk_val < 0

	var sk_sign: String = "+" if sk_val >= 0 else "-"
	var sk_abs: int = abs(sk_val)
	var bonus_part: String = ""
	if bonus != 0:
		var b_sign: String = "+" if bonus > 0 else ""
		bonus_part = " (%s%d%s)" % [b_sign, bonus, (" " + bonus_label) if bonus_label != "" else ""]
	var formula: String = "2d6 + %s %d %s %s %d%s vs DD %d" % [charac_lbl, charac_val, sk_sign, sk_name, sk_abs, bonus_part, dc]

	return {
		"char_id": char_id,
		"char_name": cname,
		"charac_id": charac_id,
		"charac_label": charac_lbl,
		"charac_val": charac_val,
		"skill_id": skill_id,
		"skill_name": sk_name,
		"skill_val": sk_val,
		"bonus": bonus,
		"bonus_label": bonus_label,
		"mod": mod,
		"dc": dc,
		"chance_pct": chance_pct,
		"is_flaw": is_flaw,
		"formula": formula
	}

## Exécute un Jet de rue 2d6 + Carac + Comp (ou consomme forced_roll_queue) et produit le verdict complet.
func perform_street_roll(char_id: String, skill_id: String, dc: int, bonus: int = 0, bonus_label: String = "") -> Dictionary:
	var res: Dictionary = preview_street_roll(char_id, skill_id, dc, bonus, bonus_label)
	var d1: int = randi_range(1, 6)
	var d2: int = randi_range(1, 6)
	if not forced_roll_queue.is_empty():
		var f_var: Variant = forced_roll_queue[0]
		forced_roll_queue.remove_at(0)
		if f_var is Array and (f_var as Array).size() >= 2:
			var f_arr: Array = f_var as Array
			d1 = clampi(int(f_arr[0]), 1, 6)
			d2 = clampi(int(f_arr[1]), 1, 6)

	var is_crit_fail: bool = (d1 == 1 and d2 == 1)
	var is_crit_success: bool = (d1 == 6 and d2 == 6)
	var dice_sum: int = d1 + d2
	var mod: int = int(res.get("mod", 0))
	var total: int = dice_sum + mod
	var success: bool = is_crit_success or (not is_crit_fail and total >= dc)
	var margin: int = total - dc
	var is_brilliant: bool = is_crit_success or (success and margin >= 3)
	var is_flaw: bool = bool(res.get("is_flaw", false))
	var is_flaw_blunder: bool = (not success) and (is_crit_fail or is_flaw)

	var verdict_label: String = "RATÉ"
	if is_crit_success:
		verdict_label = "COUP D'ÉCLAT (DOUBLE 6) !"
	elif is_brilliant:
		verdict_label = "COUP D'ÉCLAT !"
	elif success:
		verdict_label = "RÉUSSITE"
	elif is_flaw_blunder and is_flaw:
		verdict_label = "FAILLE QUI CRAQUE !"
	elif is_crit_fail:
		verdict_label = "ÉCHEC CRITIQUE !"

	var cname: String = str(res.get("char_name", char_id))
	var charac_lbl: String = str(res.get("charac_label", "Esprit"))
	var charac_val: int = int(res.get("charac_val", 3))
	var sk_name: String = str(res.get("skill_name", skill_id))
	var sk_val: int = int(res.get("skill_val", 0))
	var sk_str: String = "%+d" % sk_val
	var b_str: String = (" %+d" % bonus) if bonus != 0 else ""
	var roll_summary: String = "%s 🎲 %d+%d + %s %d (%s %s%s) = %d / DD %d → %s" % [
		cname, d1, d2, charac_lbl, charac_val, sk_name, sk_str, b_str, total, dc, verdict_label
	]

	res["d1"] = d1
	res["d2"] = d2
	res["dice_sum"] = dice_sum
	res["total"] = total
	res["margin"] = margin
	res["success"] = success
	res["is_crit_success"] = is_crit_success
	res["is_crit_fail"] = is_crit_fail
	res["is_brilliant"] = is_brilliant
	res["is_flaw_blunder"] = is_flaw_blunder
	res["verdict_label"] = verdict_label
	res["roll_summary"] = roll_summary
	return res

## Retourne le coût en XP du prochain rang de compétence (-1 si plafond +5 atteint).
func get_skill_upgrade_cost(current_val: int, is_new_learn: bool = false) -> int:
	if current_val >= 5:
		return -1
	if current_val < 0:
		return 30
	if current_val == 0:
		return 50 if is_new_learn else 40
	if current_val == 1:
		return 60
	if current_val == 2:
		return 90
	if current_val == 3:
		return 130
	return 180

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
	var prog: Dictionary = get_member_progression(char_id)
	var sk_var: Variant = prog.get("skills", {})
	var sk_d: Dictionary = sk_var as Dictionary if sk_var is Dictionary else {}
	var cur_val: int = clampi(int(sk_d.get(skill_id, 0)), -3, 5)
	if cur_val >= 5:
		return false
	var cdef: Dictionary = DataLoader.get_character(char_id)
	var profile_sk_var: Variant = cdef.get("skills", {})
	var in_profile: bool = (profile_sk_var is Dictionary) and (profile_sk_var as Dictionary).has(skill_id)
	var is_new_learn: bool = (cur_val == 0) and (not in_profile) and (not sk_d.has(skill_id))
	var cost: int = get_skill_upgrade_cost(cur_val, is_new_learn)
	var xp_avail: int = int(prog.get("xp", 0))
	if cost < 0 or xp_avail < cost:
		return false
	prog["xp"] = xp_avail - cost
	sk_d[skill_id] = cur_val + 1
	prog["skills"] = sk_d
	member_progression[char_id] = prog
	var sname: String = str(DataLoader.get_skill_def(skill_id).get("name", skill_id))
	var cname: String = str(cdef.get("name", char_id))
	add_log("%s progresse en %s (%+d)" % [cname, sname, cur_val + 1])
	state_changed.emit()
	return true

## Inscrit un Trait narratif permanent sur la fiche d'un PJ s'il ne le possède pas encore.
func add_trait(char_id: String, trait_label: String) -> void:
	if trait_label == "":
		return
	var prog: Dictionary = get_member_progression(char_id)
	var tr_var: Variant = prog.get("traits", [])
	var tr_list: Array[String] = []
	if tr_var is Array:
		for tv in (tr_var as Array):
			tr_list.append(str(tv))
	if not tr_list.has(trait_label):
		tr_list.append(trait_label)
		prog["traits"] = tr_list
		member_progression[char_id] = prog
		var cname: String = str(DataLoader.get_character(char_id).get("name", char_id))
		add_log("Trait acquis (%s) : %s" % [cname, trait_label])
		state_changed.emit()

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
	if item_id == "":
		return false
	var st_idx: int = box_stash.find(item_id)
	if st_idx >= 0:
		box_stash.remove_at(st_idx)
		state_changed.emit()
		return true
	for cid in squad_members:
		var prog: Dictionary = get_member_progression(cid)
		var eq_var: Variant = prog.get("equipment", {})
		if eq_var is Dictionary:
			var eq_d: Dictionary = (eq_var as Dictionary).duplicate(true)
			for sl in DataLoader.get_equipment_slot_ids():
				if str(eq_d.get(sl, "")) == item_id:
					eq_d[sl] = ""
					prog["equipment"] = eq_d
					member_progression[cid] = prog
					_sync_moral_bounds_for(cid)
					state_changed.emit()
					return true
	return false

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
	var idef: Dictionary = DataLoader.get_equipment_def(item_id)
	if idef.is_empty() or not box_stash.has(item_id):
		return false
	var slot_name: String = str(idef.get("slot", ""))
	var slot_ids: Array[String] = DataLoader.get_equipment_slot_ids()
	if not slot_ids.has(slot_name):
		return false
	var prog: Dictionary = get_member_progression(char_id)
	var eq_var: Variant = prog.get("equipment", {})
	var eq_d: Dictionary = (eq_var as Dictionary).duplicate(true) if eq_var is Dictionary else {}
	for sl_init in slot_ids:
		if not eq_d.has(sl_init):
			eq_d[sl_init] = ""
	var idx: int = box_stash.find(item_id)
	if idx >= 0:
		box_stash.remove_at(idx)
	var prev_id: String = str(eq_d.get(slot_name, ""))
	if prev_id != "":
		box_stash.append(prev_id)
	eq_d[slot_name] = item_id
	prog["equipment"] = eq_d
	member_progression[char_id] = prog
	_sync_moral_bounds_for(char_id)
	var cname: String = str(DataLoader.get_character(char_id).get("name", char_id))
	add_log("%s équipe : %s" % [cname, str(idef.get("name", item_id))])
	state_changed.emit()
	return true

## Retire l'objet porté sur l'emplacement donné et le replace dans le coffre partagé.
func unequip_slot(char_id: String, slot_name: String) -> bool:
	var prog: Dictionary = get_member_progression(char_id)
	var eq_var: Variant = prog.get("equipment", {})
	if not (eq_var is Dictionary):
		return false
	var eq_d: Dictionary = (eq_var as Dictionary).duplicate(true)
	var cur_id: String = str(eq_d.get(slot_name, ""))
	if cur_id == "":
		return false
	eq_d[slot_name] = ""
	prog["equipment"] = eq_d
	member_progression[char_id] = prog
	box_stash.append(cur_id)
	_sync_moral_bounds_for(char_id)
	state_changed.emit()
	return true

func _sync_moral_bounds_for(char_id: String) -> void:
	if not member_states.has(char_id):
		return
	var st: Dictionary = get_member_state(char_id)
	var m_max: int = get_effective_moral_max(char_id)
	var threshold: int = get_effective_stress_threshold(char_id)
	var cur_m: int = clampi(int(st.get("moral", 60)), 0, m_max)
	st["moral"] = cur_m
	st["moral_max"] = m_max
	st["stress_active"] = cur_m <= threshold
	member_states[char_id] = st

func get_lowest_moral() -> int:
	var low: int = 100
	for cid in squad_members:
		var st: Dictionary = get_member_state(cid)
		var m: int = int(st.get("moral", 60))
		if m < low:
			low = m
	return low

func modify_moral(char_id: String, delta: int) -> void:
	if char_id == "all":
		for cid in squad_members:
			modify_moral(cid, delta)
		return
	if not member_states.has(char_id):
		return
	var st: Dictionary = get_member_state(char_id)
	var cdef: Dictionary = DataLoader.get_character(char_id)
	var m_max: int = get_effective_moral_max(char_id)
	var old_m: int = int(st.get("moral", 60))
	var new_m: int = clampi(old_m + delta, 0, m_max)
	var threshold: int = get_effective_stress_threshold(char_id)
	st["moral"] = new_m
	st["moral_max"] = m_max
	st["stress_active"] = new_m <= threshold
	member_states[char_id] = st
	if delta != 0 and squad_members.has(char_id):
		var sign_txt: String = "+" if delta > 0 else ""
		var cname: String = str(cdef.get("name", char_id))
		add_log("Moral %s : %s%d (%d/%d)" % [cname, sign_txt, delta, new_m, m_max])
	state_changed.emit()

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
		"francs": francs,
		"faveurs": faveurs,
		"notoriete": notoriete,
		"aura_bonus": aura_bonus,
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
		"current_city_id": current_city_id
	}

## Restaure le profil du protagoniste et l'état complet d'une session depuis une sauvegarde JSON.
func load_from_save_dict(profile_data: Dictionary, state_data: Dictionary) -> void:
	var saved_scen: String = str(state_data.get("scenario_id", DataLoader.get_default_scenario_id()))
	DataLoader.ensure_scenario_loaded(saved_scen)
	current_scenario_id = DataLoader.active_scenario_id
	scenario_completed = bool(state_data.get("scenario_completed", false))

	leader_profile = profile_data.duplicate(true)
	var lp_name: String = str(leader_profile.get("name", "Alex")).strip_edges()
	if lp_name == "":
		lp_name = "Alex"
	leader_profile["name"] = lp_name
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
	if state_data.has("francs") or st_cfg.has("francs") or not resources.has("francs"):
		resources["francs"] = int(state_data.get("francs", int(st_cfg.get("francs", resources.get("francs", 25)))))
	if state_data.has("faveurs") or st_cfg.has("faveurs") or not resources.has("faveurs"):
		resources["faveurs"] = int(state_data.get("faveurs", int(st_cfg.get("faveurs", resources.get("faveurs", 0)))))
	if state_data.has("notoriete") or st_cfg.has("notoriete") or not resources.has("notoriete"):
		resources["notoriete"] = int(state_data.get("notoriete", int(st_cfg.get("notoriete", resources.get("notoriete", 1)))))
	if state_data.has("aura_bonus") or state_data.has("fasa_bonus") or not resources.has("aura_bonus"):
		resources["aura_bonus"] = int(state_data.get("aura_bonus", state_data.get("fasa_bonus", resources.get("aura_bonus", 0))))
	_sync_legacy_resources_from_dict()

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

	active_group_id = int(state_data.get("active_group_id", 0))
	current_station_idx = int(state_data.get("current_station_idx", 0))
	last_encounter_outcome = str(state_data.get("last_encounter_outcome", ""))
	current_zoom_level = _snap_zoom_level(int(state_data.get("current_zoom_level", int(sh_cfg.get("zoom_level", 4)))))
	current_region_id = str(state_data.get("current_region_id", str(sh_cfg.get("region_id", ""))))
	current_department_id = str(state_data.get("current_department_id", str(sh_cfg.get("department_id", ""))))
	current_city_id = str(state_data.get("current_city_id", str(sh_cfg.get("city_id", ""))))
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

func _sync_legacy_resources_from_dict() -> void:
	francs = int(resources.get("francs", francs))
	faveurs = int(resources.get("faveurs", faveurs))
	notoriete = int(resources.get("notoriete", notoriete))
	aura_bonus = int(resources.get("aura_bonus", aura_bonus))

## Retourne la valeur courante d'une ressource générique (ou l'un des champs historiques francs/faveurs/notoriete/aura_bonus).
func get_resource(res_id: String, fallback: int = 0) -> int:
	if res_id == "francs":
		return francs
	if res_id == "faveurs":
		return faveurs
	if res_id == "notoriete":
		return notoriete
	if res_id == "aura_bonus":
		return aura_bonus
	return int(resources.get(res_id, fallback))

## Définit la valeur d'une ressource en respectant les bornes min/max éventuelles de rules/resources.json.
func set_resource(res_id: String, value: int) -> void:
	var rdef: Dictionary = DataLoader.get_resource_def(res_id)
	var clamped: int = value
	if rdef.has("min"):
		clamped = maxi(int(rdef.get("min", clamped)), clamped)
	elif res_id == "francs" or res_id == "notoriete":
		clamped = maxi(0, clamped)
	if rdef.has("max"):
		clamped = mini(int(rdef.get("max", clamped)), clamped)
	resources[res_id] = clamped
	_sync_legacy_resources_from_dict()

## Applique un delta positif ou négatif sur une ressource générique et retourne sa nouvelle valeur.
func modify_resource(res_id: String, delta: int) -> int:
	var next_v: int = get_resource(res_id, 0) + delta
	set_resource(res_id, next_v)
	return get_resource(res_id, 0)
