## Chargeur modulaire de Packs de Scénarios isolés (Option 1B) + Cache centralisé de textures et assemblage RGBA 256×526.
extends Node

const MODULAR_CANVAS_W: int = 256
const MODULAR_CANVAS_H: int = 526
const SCENARIOS_ROOT: String = "res://data/scenarios"
const WORLDS_ROOT: String = "res://worlds"
const USER_WORLDS_ROOT: String = "user://worlds"
const USER_PACKS_ROOT: String = "user://packs"
const SCENARIOS_INDEX_PATH: String = "res://data/scenarios_index.json"
const UiThemeFactoryScript: GDScript = preload("res://scripts/ui/ui_theme_factory.gd")
const EffectRegistryScript: GDScript = preload("res://scripts/systems/effect_registry.gd")

var scenarios_catalog: Array[Dictionary] = []
var scenarios_by_id: Dictionary = {}
var active_scenario_id: String = ""
var _runtime_leader_char_id: String = ""
var scenario_manifest: Dictionary = {}
var ui_theme: Dictionary = {}
var ui_strings: Dictionary = {}
var ui_locales: Dictionary = {}
var active_language: String = "fr"
var audio_config: Dictionary = {}

var characters: Dictionary = {}
var regions: Dictionary = {}
var departments: Dictionary = {}
var cities: Dictionary = {}
var interiors: Dictionary = {}
var locations: Dictionary = {}
var location_order: Array[String] = []
var dialogues: Dictionary = {}
var encounters: Dictionary = {}
var radio_stations: Array[Dictionary] = []

var player_portraits: Array[Dictionary] = []
var player_archetypes: Array[Dictionary] = []
var player_default_names: Array[String] = []
var skills_catalog: Array[Dictionary] = []
var skills_by_id: Dictionary = {}
var equipment_catalog: Dictionary = {}
var combat_actions_by_id: Dictionary = {}
var combat_actions_order: Array[String] = []
var specialties_by_id: Dictionary = {}
var props_catalog: Dictionary = {}
var resources_catalog: Array[Dictionary] = []
var resources_by_id: Dictionary = {}
var equipment_slots_catalog: Array[Dictionary] = []
var equipment_slots_by_id: Dictionary = {}
var ai_profiles_by_id: Dictionary = {}
var squad_orders_catalog: Array[String] = []
var ruleset: Dictionary = {}

var _base_leader_def: Dictionary = {}
var _part_image_cache: Dictionary = {}
var _modular_tex_cache: Dictionary = {}
var _texture_cache: Dictionary = {}
var _audio_cache: Dictionary = {}

func _ready() -> void:
	load_all()

## Vide les caches mémoire des pièces modulaires, textures assemblées et thèmes UI à la fermeture de l'arbre.
func _exit_tree() -> void:
	_part_image_cache.clear()
	_modular_tex_cache.clear()
	_texture_cache.clear()
	_audio_cache.clear()
	UiThemeFactoryScript.clear_cache()

## Monte automatiquement les archives externes (.pck / .zip) présentes dans user://packs/.
func mount_external_pcks() -> int:
	var mounted: int = 0
	var dir_p: DirAccess = DirAccess.open(USER_PACKS_ROOT)
	if dir_p == null:
		return 0
	dir_p.list_dir_begin()
	var fn: String = dir_p.get_next()
	while fn != "":
		if not dir_p.current_is_dir() and not fn.begins_with("."):
			var low: String = fn.to_lower()
			if low.ends_with(".pck") or low.ends_with(".zip"):
				var abs_pck: String = ProjectSettings.globalize_path("%s/%s" % [USER_PACKS_ROOT, fn])
				if ProjectSettings.load_resource_pack(abs_pck, false):
					mounted += 1
		fn = dir_p.get_next()
	dir_p.list_dir_end()
	return mounted

func _scan_worlds_root(w_root: String, discovered_dirs: Dictionary, found_dirs: Array[String]) -> void:
	var dir_w: DirAccess = DirAccess.open(w_root)
	if dir_w == null:
		return
	dir_w.list_dir_begin()
	var w_entry: String = dir_w.get_next()
	while w_entry != "":
		if dir_w.current_is_dir() and not w_entry.begins_with(".") and not w_entry.begins_with("_"):
			var w_cand: String = "%s/%s" % [w_root, w_entry]
			if _res_file_exists(w_cand + "/scenario.json") and not discovered_dirs.has(w_entry):
				discovered_dirs[w_entry] = w_cand
				found_dirs.append(w_entry)
			var sub_sc_root: String = w_cand + "/scenarios"
			var dir_sub: DirAccess = DirAccess.open(sub_sc_root)
			if dir_sub != null:
				dir_sub.list_dir_begin()
				var s_entry: String = dir_sub.get_next()
				while s_entry != "":
					if dir_sub.current_is_dir() and not s_entry.begins_with(".") and not s_entry.begins_with("_"):
						var sub_cand: String = "%s/%s" % [sub_sc_root, s_entry]
						if _res_file_exists(sub_cand + "/scenario.json") and not discovered_dirs.has(s_entry):
							discovered_dirs[s_entry] = sub_cand
							found_dirs.append(s_entry)
					s_entry = dir_sub.get_next()
				dir_sub.list_dir_end()
		w_entry = dir_w.get_next()
	dir_w.list_dir_end()

## Découvre automatiquement tous les packs isolés sous res://data/scenarios/, res://worlds/ et user://worlds/ (+ user://packs/*.pck).
func discover_scenarios() -> void:
	mount_external_pcks()
	scenarios_catalog.clear()
	scenarios_by_id.clear()
	var ordered_ids: Array[String] = []
	var discovered_dirs: Dictionary = {}

	if _res_file_exists(SCENARIOS_INDEX_PATH):
		var idx_var: Variant = _read_json(SCENARIOS_INDEX_PATH)
		if idx_var is Dictionary:
			var idx_d: Dictionary = idx_var as Dictionary
			var sc_arr_var: Variant = idx_d.get("scenarios", [])
			if sc_arr_var is Array:
				for sv in (sc_arr_var as Array):
					var sid: String = str(sv).strip_edges()
					if sid != "" and not ordered_ids.has(sid):
						ordered_ids.append(sid)

	var found_dirs: Array[String] = []
	var dir_sc: DirAccess = DirAccess.open(SCENARIOS_ROOT)
	if dir_sc != null:
		dir_sc.list_dir_begin()
		var entry: String = dir_sc.get_next()
		while entry != "":
			if dir_sc.current_is_dir() and not entry.begins_with(".") and not entry.begins_with("_"):
				var cand: String = "%s/%s" % [SCENARIOS_ROOT, entry]
				if _res_file_exists(cand + "/scenario.json") and not discovered_dirs.has(entry):
					discovered_dirs[entry] = cand
					found_dirs.append(entry)
			entry = dir_sc.get_next()
		dir_sc.list_dir_end()

	_scan_worlds_root(WORLDS_ROOT, discovered_dirs, found_dirs)
	_scan_worlds_root(USER_WORLDS_ROOT, discovered_dirs, found_dirs)

	found_dirs.sort()
	for fd in found_dirs:
		if not ordered_ids.has(fd):
			ordered_ids.append(fd)

	for sid in ordered_ids:
		var base_dir: String = str(discovered_dirs.get(sid, "%s/%s" % [SCENARIOS_ROOT, sid]))
		var manifest_path: String = "%s/scenario.json" % base_dir
		if not _res_file_exists(manifest_path):
			continue
		var man_var: Variant = _read_json(manifest_path)
		if man_var is Dictionary:
			var man: Dictionary = (man_var as Dictionary).duplicate(true)
			man["id"] = str(man.get("id", sid))
			man["base_dir"] = base_dir
			scenarios_catalog.append(man)
			scenarios_by_id[str(man.get("id", sid))] = man

## Retourne l'identifiant du scénario par défaut défini dans scenarios_index.json (ou le premier pack découvert).
func get_default_scenario_id() -> String:
	if scenarios_catalog.is_empty():
		discover_scenarios()
	if _res_file_exists(SCENARIOS_INDEX_PATH):
		var idx_var: Variant = _read_json(SCENARIOS_INDEX_PATH)
		if idx_var is Dictionary:
			var def_id: String = str((idx_var as Dictionary).get("default_scenario_id", ""))
			if def_id != "" and scenarios_by_id.has(def_id):
				return def_id
	if not scenarios_catalog.is_empty():
		return str(scenarios_catalog[0].get("id", ""))
	return ""

## Retourne le manifeste d'un scénario par son identifiant.
func get_scenario_def(scenario_id: String) -> Dictionary:
	if scenarios_by_id.is_empty():
		discover_scenarios()
	var val: Variant = scenarios_by_id.get(scenario_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

## Retourne le dossier racine res:// du pack scénario demandé (ou du scénario actif).
func get_scenario_base_dir(scenario_id: String = "") -> String:
	var sid: String = scenario_id if scenario_id != "" else active_scenario_id
	var sdef: Dictionary = get_scenario_def(sid)
	var bdir: String = str(sdef.get("base_dir", ""))
	if bdir != "":
		return bdir
	return "%s/%s" % [SCENARIOS_ROOT, sid]

## Retourne l'identifiant du monde parent du scénario actif (world_id du manifeste, ou dossier sous worlds/, sinon active_scenario_id).
func get_active_world_id(scenario_id: String = "") -> String:
	var sid: String = scenario_id if scenario_id != "" else active_scenario_id
	var sdef: Dictionary = get_scenario_def(sid)
	var wid: String = str(sdef.get("world_id", "")).strip_edges()
	if wid != "":
		return wid
	var bdir: String = get_scenario_base_dir(sid)
	for prefix in [WORLDS_ROOT + "/", USER_WORLDS_ROOT + "/"]:
		if bdir.begins_with(prefix):
			var rest: String = bdir.substr(prefix.length())
			return rest.split("/")[0]
	return sid

## Résout un chemin relatif au pack scénario courant, world://, ou conserve un chemin res:// / user:// absolu normalisé.
func resolve_scenario_path(path: String, scenario_id: String = "") -> String:
	var p: String = path.strip_edges()
	if p == "":
		return ""
	if p.begins_with("res://") or p.begins_with("user://"):
		return p.simplify_path()
	if p.begins_with("world://"):
		var rel_w: String = p.substr(8).trim_prefix("/")
		var bdir_w: String = get_scenario_base_dir(scenario_id)
		var parent_d: String = bdir_w.get_base_dir()
		if parent_d.get_file() == "scenarios":
			return ("%s/%s" % [parent_d.get_base_dir(), rel_w]).simplify_path()
		return ("%s/%s" % [bdir_w, rel_w]).simplify_path()
	return ("%s/%s" % [get_scenario_base_dir(scenario_id), p.trim_prefix("/")]).simplify_path()

## S'assure que le pack du scénario demandé est chargé comme scénario actif.
func ensure_scenario_loaded(scenario_id: String) -> bool:
	if scenarios_catalog.is_empty():
		discover_scenarios()
	var target_id: String = scenario_id if (scenario_id != "" and scenarios_by_id.has(scenario_id)) else get_default_scenario_id()
	if target_id == "":
		return false
	if active_scenario_id != target_id or characters.is_empty():
		load_all(target_id)
	return active_scenario_id == target_id

## Charge intégralement les catalogues isolés du pack scénario demandé.
func load_all(scenario_id: String = "") -> void:
	discover_scenarios()
	var target_id: String = scenario_id.strip_edges()
	if target_id == "" or not scenarios_by_id.has(target_id):
		target_id = active_scenario_id if (active_scenario_id != "" and scenarios_by_id.has(active_scenario_id)) else get_default_scenario_id()

	characters.clear()
	regions.clear()
	departments.clear()
	cities.clear()
	interiors.clear()
	locations.clear()
	location_order.clear()
	dialogues.clear()
	encounters.clear()
	radio_stations.clear()
	player_portraits.clear()
	player_archetypes.clear()
	player_default_names.clear()
	skills_catalog.clear()
	skills_by_id.clear()
	equipment_catalog.clear()
	combat_actions_by_id.clear()
	combat_actions_order.clear()
	specialties_by_id.clear()
	props_catalog.clear()
	resources_catalog.clear()
	resources_by_id.clear()
	equipment_slots_catalog.clear()
	equipment_slots_by_id.clear()
	ai_profiles_by_id.clear()
	squad_orders_catalog.clear()
	ruleset.clear()
	_base_leader_def.clear()
	ui_theme.clear()
	ui_strings.clear()
	ui_locales.clear()
	audio_config.clear()
	EffectRegistryScript.clear_custom_handlers()
	_part_image_cache.clear()
	_modular_tex_cache.clear()
	_texture_cache.clear()
	_audio_cache.clear()

	if target_id == "":
		push_error("DataLoader: aucun pack de scénario trouvé dans " + SCENARIOS_ROOT)
		return

	active_scenario_id = target_id
	_runtime_leader_char_id = ""
	scenario_manifest = get_scenario_def(target_id).duplicate(true)
	var pack_root: String = get_scenario_base_dir(target_id)
	var leader_cid: String = get_leader_char_id()

	# 0. Thème UI et lexique diégétique optionnels (pack + overrides inline du manifeste)
	_load_theme_and_strings(pack_root)
	_run_world_bootstrap(pack_root)

	# 1. Règles partagées éventuelles (extends_rules : String ou Array) puis règles locales du pack
	var ext_raw: Variant = scenario_manifest.get("extends_rules", "")
	var ext_dirs: Array[String] = []
	if ext_raw is String:
		var es: String = (ext_raw as String).strip_edges()
		if es != "":
			ext_dirs.append(es)
	elif ext_raw is Array:
		for ev_item in (ext_raw as Array):
			var es_i: String = str(ev_item).strip_edges()
			if es_i != "":
				ext_dirs.append(es_i)
	for ext_rules_dir in ext_dirs:
		for shared_rf in _list_json_files(resolve_scenario_path(ext_rules_dir, target_id)):
			var sh_data: Variant = _read_json(shared_rf)
			if sh_data is Dictionary:
				_ingest_rules_dict(sh_data as Dictionary)
	for rule_file in _list_json_files(pack_root + "/rules"):
		var rdata: Variant = _read_json(rule_file)
		if rdata is Dictionary:
			_ingest_rules_dict(rdata as Dictionary)

	# 2. Équipements (et compétences éventuelles intégrées)
	for eq_file in _list_json_files(pack_root + "/equipment"):
		var eq_var: Variant = _read_json(eq_file)
		if eq_var is Dictionary:
			_ingest_equipment_dict(eq_var as Dictionary)

	# 3. Personnages & Profils joueur
	for ch_file in _list_json_files(pack_root + "/characters"):
		var ch_var: Variant = _read_json(ch_file)
		if ch_var is Dictionary:
			_ingest_characters_or_profiles(ch_var as Dictionary, leader_cid)

	# 4. Hiérarchie cartographique N1-N4 + intérieurs autonomes éventuels
	_load_world_hierarchy(pack_root)
	for int_file in _list_json_files(pack_root + "/maps/interiors"):
		var int_var: Variant = _read_json(int_file)
		if int_var is Dictionary:
			var ind: Dictionary = int_var as Dictionary
			var lid: String = str(ind.get("id", ""))
			if lid != "" and not interiors.has(lid):
				interiors[lid] = ind
				locations[lid] = ind
				location_order.append(lid)

	# 5. Dialogues
	for dlg_file in _list_json_files(pack_root + "/dialogues"):
		var dlg_var: Variant = _read_json(dlg_file)
		if dlg_var is Dictionary:
			var dmap_v: Variant = (dlg_var as Dictionary).get("dialogues", {})
			if dmap_v is Dictionary:
				var dmap: Dictionary = dmap_v as Dictionary
				for dk in dmap.keys():
					var dv: Variant = dmap.get(dk)
					if dv is Dictionary:
						dialogues[str(dk)] = dv as Dictionary

	# 6. Rencontres tactiques
	for enc_file in _list_json_files(pack_root + "/encounters"):
		var enc_var: Variant = _read_json(enc_file)
		if enc_var is Dictionary:
			var emap_v: Variant = (enc_var as Dictionary).get("encounters", {})
			if emap_v is Dictionary:
				var emap: Dictionary = emap_v as Dictionary
				for ek in emap.keys():
					var ev: Variant = emap.get(ek)
					if ev is Dictionary:
						encounters[str(ek)] = ev as Dictionary

	# 7. Bande FM (radio_fm.json ou dossier radio/)
	var radio_single: String = pack_root + "/radio_fm.json"
	if _res_file_exists(radio_single):
		var rad_v: Variant = _read_json(radio_single)
		if rad_v is Dictionary:
			_ingest_radio_dict(rad_v as Dictionary)
	for rad_file in _list_json_files(pack_root + "/radio"):
		var rad_v2: Variant = _read_json(rad_file)
		if rad_v2 is Dictionary:
			_ingest_radio_dict(rad_v2 as Dictionary)

func _list_json_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	var names: Array[String] = []
	dir.list_dir_begin()
	var fn: String = dir.get_next()
	while fn != "":
		if not dir.current_is_dir() and fn.ends_with(".json"):
			names.append(fn)
		fn = dir.get_next()
	dir.list_dir_end()
	names.sort()
	for n in names:
		out.append("%s/%s" % [dir_path, n])
	return out

func _ingest_rules_dict(rd: Dictionary) -> void:
	var sk_var: Variant = rd.get("skills_catalog", [])
	if sk_var is Array:
		for sv in (sk_var as Array):
			if sv is Dictionary:
				var sd: Dictionary = sv as Dictionary
				var sid: String = str(sd.get("id", ""))
				if sid != "":
					skills_by_id[sid] = sd
					var sk_replaced: bool = false
					for ski in range(skills_catalog.size()):
						if str(skills_catalog[ski].get("id", "")) == sid:
							skills_catalog[ski] = sd
							sk_replaced = true
							break
					if not sk_replaced:
						skills_catalog.append(sd)

	var act_var: Variant = rd.get("actions", [])
	if act_var is Array:
		for av in (act_var as Array):
			if av is Dictionary:
				var ad: Dictionary = av as Dictionary
				var aid: String = str(ad.get("id", ""))
				if aid != "":
					combat_actions_by_id[aid] = ad
					if not combat_actions_order.has(aid):
						combat_actions_order.append(aid)

	var sp_var: Variant = rd.get("specialties", [])
	if sp_var is Array:
		for spv in (sp_var as Array):
			if spv is Dictionary:
				var spd: Dictionary = spv as Dictionary
				var spid: String = str(spd.get("id", ""))
				if spid != "":
					specialties_by_id[spid] = spd

	var pr_var: Variant = rd.get("props", {})
	if pr_var is Dictionary:
		var prd: Dictionary = pr_var as Dictionary
		for pk in prd.keys():
			var pv: Variant = prd.get(pk)
			if pv is Dictionary:
				props_catalog[str(pk)] = pv as Dictionary

	var res_var: Variant = rd.get("resources", [])
	if res_var is Array:
		for rv in (res_var as Array):
			if rv is Dictionary:
				var r_dict: Dictionary = rv as Dictionary
				var rid: String = str(r_dict.get("id", ""))
				if rid != "":
					resources_by_id[rid] = r_dict
					var replaced: bool = false
					for ri in range(resources_catalog.size()):
						if str(resources_catalog[ri].get("id", "")) == rid:
							resources_catalog[ri] = r_dict
							replaced = true
							break
					if not replaced:
						resources_catalog.append(r_dict)

	var sl_var: Variant = rd.get("equipment_slots", [])
	if sl_var is Array:
		for slv in (sl_var as Array):
			if slv is Dictionary:
				var s_dict: Dictionary = slv as Dictionary
				var slid: String = str(s_dict.get("id", ""))
				if slid != "":
					equipment_slots_by_id[slid] = s_dict
					var sl_replaced: bool = false
					for si in range(equipment_slots_catalog.size()):
						if str(equipment_slots_catalog[si].get("id", "")) == slid:
							equipment_slots_catalog[si] = s_dict
							sl_replaced = true
							break
					if not sl_replaced:
						equipment_slots_catalog.append(s_dict)

	var aip_var: Variant = rd.get("ai_profiles", [])
	if aip_var is Array:
		for apv in (aip_var as Array):
			if apv is Dictionary:
				var ap_dict: Dictionary = (apv as Dictionary).duplicate(true)
				var apid: String = str(ap_dict.get("id", "")).strip_edges()
				if apid != "":
					if ai_profiles_by_id.has(apid):
						var prev_ap: Dictionary = (ai_profiles_by_id[apid] as Dictionary).duplicate(true)
						var prev_acts_v: Variant = prev_ap.get("actions", {})
						var prev_acts: Dictionary = (prev_acts_v as Dictionary).duplicate(true) if (prev_acts_v is Dictionary) else {}
						var new_acts_v: Variant = ap_dict.get("actions", {})
						if new_acts_v is Dictionary:
							var new_acts: Dictionary = new_acts_v as Dictionary
							for ak in new_acts.keys():
								var av_sub: Variant = new_acts.get(ak)
								if prev_acts.has(ak) and prev_acts[ak] is Dictionary and av_sub is Dictionary:
									var merged_act: Dictionary = (prev_acts[ak] as Dictionary).duplicate(true)
									var new_act_d: Dictionary = av_sub as Dictionary
									for nak in new_act_d.keys():
										merged_act[nak] = new_act_d.get(nak)
									prev_acts[ak] = merged_act
								else:
									prev_acts[ak] = av_sub
						for top_apk in ap_dict.keys():
							if str(top_apk) != "actions":
								prev_ap[top_apk] = ap_dict.get(top_apk)
						prev_ap["actions"] = prev_acts
						ai_profiles_by_id[apid] = prev_ap
					else:
						ai_profiles_by_id[apid] = ap_dict

	var sqo_var: Variant = rd.get("squad_orders", [])
	if sqo_var is Array and not (sqo_var as Array).is_empty():
		var new_orders: Array[String] = []
		for o_item in (sqo_var as Array):
			if o_item is Dictionary:
				var olbl: String = str((o_item as Dictionary).get("label", (o_item as Dictionary).get("id", ""))).strip_edges()
				if olbl != "" and not new_orders.has(olbl):
					new_orders.append(olbl)
			else:
				var ostr: String = str(o_item).strip_edges()
				if ostr != "" and not new_orders.has(ostr):
					new_orders.append(ostr)
		if not new_orders.is_empty():
			squad_orders_catalog = new_orders

	var rs_var: Variant = rd.get("ruleset", {})
	if rs_var is Dictionary:
		var rs_d: Dictionary = rs_var as Dictionary
		for rsk in rs_d.keys():
			ruleset[str(rsk)] = rs_d.get(rsk)
	for top_rk in ["characteristics", "charge_window", "roll_system", "vital_gauge", "movement", "intercept", "combat", "gauges", "dice", "progression", "pawn_assembly"]:
		if rd.has(top_rk):
			ruleset[top_rk] = rd.get(top_rk)

func _ingest_equipment_dict(eqd: Dictionary) -> void:
	_ingest_rules_dict(eqd)
	var it_var: Variant = eqd.get("equipment", [])
	if it_var is Array:
		for iv in (it_var as Array):
			if iv is Dictionary:
				var idict: Dictionary = iv as Dictionary
				var iid: String = str(idict.get("id", ""))
				if iid != "":
					equipment_catalog[iid] = idict
					# Permet à un équipement de déclarer directement son bloc combat_action sans toucher rules/combat_actions.json
					var acts_var: Variant = idict.get("unlocks_actions", [])
					if acts_var is Array:
						for uav in (acts_var as Array):
							if uav is Dictionary:
								var uad: Dictionary = uav as Dictionary
								var uaid: String = str(uad.get("id", ""))
								if uaid != "" and uad.has("combat_action") and uad.get("combat_action") is Dictionary:
									var cad: Dictionary = (uad.get("combat_action") as Dictionary).duplicate(true)
									cad["id"] = uaid
									cad["is_equipment"] = true
									if not cad.has("short_label"):
										cad["short_label"] = str(uad.get("label", uaid))
									combat_actions_by_id[uaid] = cad

func _ingest_characters_or_profiles(d: Dictionary, leader_cid: String) -> void:
	var char_list: Variant = d.get("characters", [])
	if char_list is Array:
		for item in (char_list as Array):
			if item is Dictionary:
				var cd: Dictionary = item as Dictionary
				var cid: String = str(cd.get("id", ""))
				if cid != "":
					characters[cid] = cd
					if cid == leader_cid:
						_base_leader_def = cd.duplicate(true)
	elif d.has("id") and d.has("appearance") and not d.has("archetypes"):
		var single_id: String = str(d.get("id", ""))
		if single_id != "":
			characters[single_id] = d
			if single_id == leader_cid:
				_base_leader_def = d.duplicate(true)

	var dn_var: Variant = d.get("default_names", [])
	if dn_var is Array:
		for nv in (dn_var as Array):
			var ns: String = str(nv).strip_edges()
			if ns != "" and not player_default_names.has(ns):
				player_default_names.append(ns)

	var port_var: Variant = d.get("portraits", [])
	if port_var is Array:
		for pv in (port_var as Array):
			if pv is Dictionary:
				player_portraits.append(pv as Dictionary)

	var arch_var: Variant = d.get("archetypes", [])
	if arch_var is Array:
		for av in (arch_var as Array):
			if av is Dictionary:
				player_archetypes.append(av as Dictionary)

func _ingest_radio_dict(rd: Dictionary) -> void:
	var st_list: Variant = rd.get("stations", [])
	if st_list is Array:
		for item in (st_list as Array):
			if item is Dictionary:
				radio_stations.append(item as Dictionary)

func _load_world_hierarchy(pack_root: String) -> void:
	var root_rel: String = str(scenario_manifest.get("world_root_file", "world/idf.json")).strip_edges()
	if root_rel == "":
		return
	var root_path: String = resolve_scenario_path(root_rel)
	if root_path == "" or not _res_file_exists(root_path):
		return
	var reg_var: Variant = _read_json(root_path)
	if not (reg_var is Dictionary):
		return
	var reg: Dictionary = reg_var as Dictionary
	var rid: String = str(reg.get("id", "region_0"))
	regions[rid] = reg

	var dept_children_var: Variant = reg.get("children", [])
	if not (dept_children_var is Array):
		return
	for dc_var in (dept_children_var as Array):
		if not (dc_var is Dictionary):
			continue
		var dc: Dictionary = dc_var as Dictionary
		var dept_file: String = resolve_scenario_path(str(dc.get("child_file", "")))
		if dept_file == "" or not _res_file_exists(dept_file):
			continue
		var dept_var: Variant = _read_json(dept_file)
		if not (dept_var is Dictionary):
			continue
		var dept: Dictionary = dept_var as Dictionary
		var did: String = str(dept.get("id", ""))
		if did != "":
			departments[did] = dept

		var city_children_var: Variant = dept.get("children", [])
		if not (city_children_var is Array):
			continue
		for cc_var in (city_children_var as Array):
			if not (cc_var is Dictionary):
				continue
			var cc: Dictionary = cc_var as Dictionary
			var city_file: String = resolve_scenario_path(str(cc.get("child_file", "")))
			if city_file == "" or not _res_file_exists(city_file):
				continue
			var city_var: Variant = _read_json(city_file)
			if not (city_var is Dictionary):
				continue
			var city: Dictionary = city_var as Dictionary
			var cid: String = str(city.get("id", ""))
			if cid != "":
				cities[cid] = city

			var by_id_file: Dictionary = {}
			var b_children_var: Variant = city.get("children", [])
			if b_children_var is Array:
				for bc_var in (b_children_var as Array):
					if bc_var is Dictionary:
						var bc: Dictionary = bc_var as Dictionary
						var bid: String = str(bc.get("id", ""))
						var bfile: String = resolve_scenario_path(str(bc.get("interior_file", "")))
						if bid != "" and bfile != "":
							by_id_file[bid] = bfile

			var ordered_ids: Array[String] = []
			var order_var: Variant = city.get("locations_order", [])
			if order_var is Array:
				for ov in (order_var as Array):
					var olid: String = str(ov)
					if olid != "" and by_id_file.has(olid):
						ordered_ids.append(olid)
			for key_var in by_id_file.keys():
				var klid: String = str(key_var)
				if not ordered_ids.has(klid):
					ordered_ids.append(klid)

			for lid in ordered_ids:
				var ifile: String = str(by_id_file.get(lid, ""))
				if ifile == "" or not _res_file_exists(ifile):
					continue
				var int_var: Variant = _read_json(ifile)
				if int_var is Dictionary:
					var ind: Dictionary = int_var as Dictionary
					interiors[lid] = ind
					locations[lid] = ind
					if not location_order.has(lid):
						location_order.append(lid)

	if pack_root == "":
		return

func _read_json(path: String) -> Variant:
	var resolved: String = resolve_scenario_path(path)
	if not FileAccess.file_exists(resolved):
		push_error("DataLoader: fichier JSON introuvable: " + resolved)
		return null
	var file: FileAccess = FileAccess.open(resolved, FileAccess.READ)
	if file == null:
		push_error("DataLoader: impossible d'ouvrir: " + resolved)
		return null
	var txt: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed == null:
		push_error("DataLoader: JSON invalide dans: " + resolved)
	return parsed

## Retourne l'identifiant du personnage Leader défini par la session active ou le manifeste du scénario.
func get_leader_char_id() -> String:
	if _runtime_leader_char_id != "" and characters.has(_runtime_leader_char_id):
		return _runtime_leader_char_id
	var lcid: String = str(scenario_manifest.get("leader_char_id", "leader"))
	return lcid if lcid != "" else "leader"

## Définit un Leader dynamique pour la session en cours (ex. mode squad_selection = roster_pick).
func set_runtime_leader_char_id(cid: String) -> void:
	_runtime_leader_char_id = cid.strip_edges()

## Retourne la configuration optionnelle de sélection d'équipe du scénario actif (`squad_selection`).
func get_squad_selection_config() -> Dictionary:
	var sq_v: Variant = scenario_manifest.get("squad_selection", {})
	if sq_v is Dictionary:
		return sq_v as Dictionary
	return {}

## Retourne les IDs des personnages sélectionnables en mode `roster_pick` (via `pool_ids` ou `selectable: true`).
func get_selectable_roster_ids() -> Array[String]:
	var out: Array[String] = []
	var cfg: Dictionary = get_squad_selection_config()
	var pool_v: Variant = cfg.get("pool_ids", [])
	if pool_v is Array and not (pool_v as Array).is_empty():
		for pv in (pool_v as Array):
			var cid: String = str(pv).strip_edges()
			if cid != "" and characters.has(cid) and not out.has(cid):
				out.append(cid)
		return out
	for ck in characters.keys():
		var cdef_v: Variant = characters.get(ck, {})
		if cdef_v is Dictionary and bool((cdef_v as Dictionary).get("selectable", false)):
			out.append(str(ck))
	return out

## Retourne l'identifiant du lieu de départ défini par le scénario actif.
func get_start_location_id() -> String:
	var sh_v: Variant = scenario_manifest.get("start_hierarchy", {})
	if sh_v is Dictionary:
		var lid: String = str((sh_v as Dictionary).get("location_id", ""))
		if lid != "":
			return lid
	if not location_order.is_empty():
		return location_order[0]
	return ""

func get_character(char_id: String) -> Dictionary:
	var val: Variant = characters.get(char_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_region(region_id: String) -> Dictionary:
	var val: Variant = regions.get(region_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_department(dept_id: String) -> Dictionary:
	var val: Variant = departments.get(dept_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_city(city_id: String) -> Dictionary:
	var val: Variant = cities.get(city_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_interior(loc_id: String) -> Dictionary:
	var val: Variant = interiors.get(loc_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_location(loc_id: String) -> Dictionary:
	return get_interior(loc_id)

func get_dialogue(dlg_id: String) -> Dictionary:
	var val: Variant = dialogues.get(dlg_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_encounter(enc_id: String) -> Dictionary:
	var val: Variant = encounters.get(enc_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_skill_def(skill_id: String) -> Dictionary:
	var val: Variant = skills_by_id.get(skill_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_equipment_def(item_id: String) -> Dictionary:
	var val: Variant = equipment_catalog.get(item_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_combat_action_def(action_id: String) -> Dictionary:
	var val: Variant = combat_actions_by_id.get(action_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_specialty_def(spec_id: String) -> Dictionary:
	var val: Variant = specialties_by_id.get(spec_id, {})
	if val is Dictionary:
		return val as Dictionary
	return {}

func get_prop_def(prop_type: String) -> Dictionary:
	var val: Variant = props_catalog.get(prop_type, {})
	if val is Dictionary:
		return val as Dictionary
	var fb: Variant = props_catalog.get("box", {})
	if fb is Dictionary:
		return fb as Dictionary
	return {}

func get_all_skill_ids() -> Array[String]:
	var res: Array[String] = []
	for sd in skills_catalog:
		res.append(str(sd.get("id", "")))
	return res

## Retourne la définition d'un portrait joueur depuis player_profiles.json (ou le premier disponible).
func get_portrait_def(portrait_id: String) -> Dictionary:
	for pv in player_portraits:
		if str(pv.get("id", "")) == portrait_id:
			return pv
	if not player_portraits.is_empty():
		return player_portraits[0]
	return {}

## Retourne la définition d'un archétype social joueur depuis player_profiles.json.
func get_archetype_def(archetype_id: String) -> Dictionary:
	for av in player_archetypes:
		if str(av.get("id", "")) == archetype_id:
			return av
	if not player_archetypes.is_empty():
		return player_archetypes[0]
	return {}

func _res_file_exists(res_path: String) -> bool:
	var resolved: String = resolve_scenario_path(res_path)
	if resolved == "":
		return false
	if ResourceLoader.exists(resolved):
		return true
	var abs_path: String = ProjectSettings.globalize_path(resolved)
	return FileAccess.file_exists(abs_path)

## Charge et met en cache une Texture2D depuis un chemin res:// ou relatif au pack scénario actif.
func load_texture_safe(res_path: String) -> Texture2D:
	var resolved: String = resolve_scenario_path(res_path)
	if resolved == "":
		return null
	if _texture_cache.has(resolved):
		var cached: Variant = _texture_cache.get(resolved, null)
		if cached is Texture2D:
			return cached as Texture2D
		return null
	var tex: Texture2D = null
	if ResourceLoader.exists(resolved):
		var loaded: Resource = load(resolved)
		if loaded is Texture2D:
			tex = loaded as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	_texture_cache[resolved] = tex
	return tex

## Charge et normalise en RGBA8 (avec cache mémoire) une pièce graphique modulaire (tête, haut ou bas).
func _load_part_image(res_path: String) -> Image:
	var resolved: String = resolve_scenario_path(res_path)
	if resolved == "":
		return null
	if _part_image_cache.has(resolved):
		var cached_v: Variant = _part_image_cache.get(resolved, null)
		if cached_v is Image:
			return cached_v as Image
		return null
	var img: Image = null
	if ResourceLoader.exists(resolved):
		var loaded: Resource = load(resolved)
		if loaded is Texture2D:
			var timg: Image = (loaded as Texture2D).get_image()
			if timg != null and not timg.is_empty():
				img = timg.duplicate()
	if img == null:
		var abs_path: String = ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_path):
			var disk_img: Image = Image.load_from_file(abs_path)
			if disk_img != null and not disk_img.is_empty():
				img = disk_img
	if img != null:
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
	_part_image_cache[resolved] = img
	return img

## Blende une sous-région d'une pièce modulaire centrée horizontalement et alignée sur le bas du canevas paramétrable.
func _blend_part_region(canvas: Image, part_img: Image, region: Rect2i, canvas_w: int = MODULAR_CANVAS_W, canvas_h: int = MODULAR_CANVAS_H) -> void:
	if part_img == null or part_img.is_empty():
		return
	var pw: int = part_img.get_width()
	var ph: int = part_img.get_height()
	var ox: int = int((canvas_w - pw) * 0.5)
	var oy: int = canvas_h - ph
	var full_src: Rect2i = Rect2i(region.position.x - ox, region.position.y - oy, region.size.x, region.size.y)
	var clamped: Rect2i = full_src.intersection(Rect2i(0, 0, pw, ph))
	if clamped.size.x <= 0 or clamped.size.y <= 0:
		return
	var dst_pos: Vector2i = Vector2i(ox + clamped.position.x, oy + clamped.position.y)
	canvas.blend_rect(part_img, clamped, dst_pos)

## Assemble et met en cache un sprite en pied paramétrable (défaut 256x526) à partir de 3 calques RGBA (tête, haut+bras, bas+pieds).
func assemble_modular_pawn(head_path: String, top_path: String, bottom_path: String) -> Texture2D:
	var rh: String = resolve_scenario_path(head_path)
	var rt: String = resolve_scenario_path(top_path)
	var rb: String = resolve_scenario_path(bottom_path)
	var pa_v: Variant = ruleset.get("pawn_assembly", {})
	var pa: Dictionary = pa_v as Dictionary if pa_v is Dictionary else {}
	var cw: int = maxi(16, int(pa.get("canvas_width", MODULAR_CANVAS_W)))
	var ch: int = maxi(16, int(pa.get("canvas_height", MODULAR_CANVAS_H)))
	var cache_key: String = "%s|%s|%s|%dx%d" % [rh, rt, rb, cw, ch]
	if _modular_tex_cache.has(cache_key):
		var c_tex_v: Variant = _modular_tex_cache.get(cache_key, null)
		if c_tex_v is Texture2D:
			return c_tex_v as Texture2D
		return null

	var h_img: Image = _load_part_image(rh)
	var t_img: Image = _load_part_image(rt)
	var b_img: Image = _load_part_image(rb)
	if h_img == null and t_img == null and b_img == null:
		_modular_tex_cache[cache_key] = null
		return null

	var canvas: Image = Image.create_empty(cw, ch, false, Image.FORMAT_RGBA8)
	var custom_layers: Variant = pa.get("layers", [])
	if custom_layers is Array and not (custom_layers as Array).is_empty():
		var part_map: Dictionary = {"head": h_img, "top": t_img, "bottom": b_img}
		for lv in (custom_layers as Array):
			if not (lv is Dictionary):
				continue
			var ld: Dictionary = lv as Dictionary
			var pk: String = str(ld.get("part", ""))
			var p_img: Image = part_map.get(pk, null) as Image
			if p_img == null:
				continue
			var rv: Variant = ld.get("rect", [0, 0, cw, ch])
			if rv is Array and (rv as Array).size() >= 4:
				var ra: Array = rv as Array
				_blend_part_region(canvas, p_img, Rect2i(int(ra[0]), int(ra[1]), int(ra[2]), int(ra[3])), cw, ch)
			else:
				_blend_part_region(canvas, p_img, Rect2i(0, 0, cw, ch), cw, ch)
	else:
		if b_img != null:
			_blend_part_region(canvas, b_img, Rect2i(0, 0, cw, ch), cw, ch)
		if h_img != null:
			_blend_part_region(canvas, h_img, Rect2i(0, 96, cw, 48), cw, ch)
		if t_img != null:
			_blend_part_region(canvas, t_img, Rect2i(0, 0, cw, ch), cw, ch)
		if h_img != null:
			_blend_part_region(canvas, h_img, Rect2i(0, 0, cw, 102), cw, ch)
			_blend_part_region(canvas, h_img, Rect2i(0, 102, 104, 34), cw, ch)
			_blend_part_region(canvas, h_img, Rect2i(152, 102, 104, 34), cw, ch)

	var tex: ImageTexture = ImageTexture.create_from_image(canvas)
	_modular_tex_cache[cache_key] = tex
	return tex

## Retourne la texture assemblée 256x526 depuis un dictionnaire d'apparence ({head, top/default_top, bottom/default_bottom}).
func get_appearance_pawn_texture(appearance: Dictionary) -> Texture2D:
	if appearance.is_empty():
		return null
	var single_sp: String = str(appearance.get("sprite", "")).strip_edges()
	if single_sp != "":
		return load_texture_safe(single_sp)
	var head_p: String = str(appearance.get("head", ""))
	var top_p: String = str(appearance.get("top", str(appearance.get("default_top", ""))))
	var bot_p: String = str(appearance.get("bottom", str(appearance.get("default_bottom", ""))))
	return assemble_modular_pawn(head_p, top_p, bot_p)

## Applique le profil du protagoniste (nom, portrait BD, apparence modulaire 3 parties, stats et spécialité) sur le personnage Leader.
func apply_leader_profile(profile: Dictionary) -> void:
	var leader_cid: String = get_leader_char_id()
	if _base_leader_def.is_empty():
		var existing: Variant = characters.get(leader_cid, {})
		if existing is Dictionary:
			_base_leader_def = (existing as Dictionary).duplicate(true)
	var merged: Dictionary = _base_leader_def.duplicate(true)

	var default_name: String = player_default_names[0] if not player_default_names.is_empty() else "Alex"
	var chosen_name: String = str(profile.get("name", default_name)).strip_edges()
	if chosen_name != "":
		merged["name"] = chosen_name

	var port_id: String = str(profile.get("portrait_id", ""))
	var port_def: Dictionary = get_portrait_def(port_id)
	var p_path: String = str(port_def.get("portrait", str(profile.get("portrait_path", ""))))
	if _res_file_exists(p_path):
		merged["portrait"] = p_path

	var base_app_var: Variant = _base_leader_def.get("appearance", {})
	var base_app: Dictionary = (base_app_var as Dictionary).duplicate(true) if (base_app_var is Dictionary) else {}
	var head_p: String = str(port_def.get("head", str(profile.get("head_path", str(base_app.get("head", ""))))))
	var top_p: String = str(port_def.get("default_top", str(profile.get("default_top_path", str(base_app.get("default_top", ""))))))
	var bot_p: String = str(port_def.get("default_bottom", str(profile.get("default_bottom_path", str(base_app.get("default_bottom", ""))))))
	merged["appearance"] = {
		"head": head_p if _res_file_exists(head_p) else str(base_app.get("head", "")),
		"default_top": top_p if _res_file_exists(top_p) else str(base_app.get("default_top", "")),
		"default_bottom": bot_p if _res_file_exists(bot_p) else str(base_app.get("default_bottom", ""))
	}

	var arch_id: String = str(profile.get("archetype_id", ""))
	var arch_def: Dictionary = get_archetype_def(arch_id)
	if not arch_def.is_empty():
		var keys_to_copy: Array[String] = [
			"attitude", "aura", "moral_start", "moral_max", "stress_threshold",
			"stress_name", "crisis_label", "crisis", "specialty_id", "specialty_name", "specialty_desc",
			"age", "home_location", "characteristics", "skills", "default_equipment"
		]
		for k in keys_to_copy:
			if arch_def.has(k):
				var v: Variant = arch_def.get(k)
				if v is Dictionary:
					merged[k] = (v as Dictionary).duplicate(true)
				elif v is Array:
					merged[k] = (v as Array).duplicate(true)
				else:
					merged[k] = v
		var arch_title: String = str(arch_def.get("title", ""))
		if arch_title != "":
			merged["role"] = arch_title
		var arch_story: String = str(arch_def.get("story", ""))
		if arch_story != "":
			merged["bio"] = arch_story
		var arch_stakes: String = str(arch_def.get("stakes", ""))
		if arch_stakes != "":
			merged["arc_summary"] = arch_stakes

	characters[leader_cid] = merged

func _run_world_bootstrap(pack_root: String) -> void:
	var candidates: Array[String] = [
		resolve_scenario_path("world://world_bootstrap.gd"),
		pack_root + "/world_bootstrap.gd"
	]
	var loaded_paths: Dictionary = {}
	for cand in candidates:
		if cand == "" or loaded_paths.has(cand):
			continue
		loaded_paths[cand] = true
		if ResourceLoader.exists(cand):
			var scr: GDScript = load(cand) as GDScript
			if scr != null:
				if scr.has_method(&"register_world_extensions"):
					scr.call(&"register_world_extensions", EffectRegistryScript)
				else:
					var inst: Variant = scr.new()
					if inst is Object and (inst as Object).has_method(&"register_world_extensions"):
						(inst as Object).call(&"register_world_extensions", EffectRegistryScript)

func _load_theme_and_strings(pack_root: String) -> void:
	if _res_file_exists(pack_root + "/theme.json"):
		var th_var: Variant = _read_json(pack_root + "/theme.json")
		if th_var is Dictionary:
			ui_theme = (th_var as Dictionary).duplicate(true)
	if _res_file_exists(pack_root + "/strings.json"):
		var st_var: Variant = _read_json(pack_root + "/strings.json")
		if st_var is Dictionary:
			ui_strings = (st_var as Dictionary).duplicate(true)
	var inline_th: Variant = scenario_manifest.get("theme", {})
	if inline_th is Dictionary:
		_merge_theme_dict(inline_th as Dictionary)
	var inline_st: Variant = scenario_manifest.get("strings", {})
	if inline_st is Dictionary:
		for sk in (inline_st as Dictionary).keys():
			ui_strings[str(sk)] = str((inline_st as Dictionary).get(sk, ""))
	if _res_file_exists(pack_root + "/audio.json"):
		var au_var: Variant = _read_json(pack_root + "/audio.json")
		if au_var is Dictionary:
			audio_config = (au_var as Dictionary).duplicate(true)
	var inline_au: Variant = scenario_manifest.get("audio", {})
	if inline_au is Dictionary:
		for ak in (inline_au as Dictionary).keys():
			audio_config[str(ak)] = (inline_au as Dictionary).get(ak)
	var loc_file: String = "%s/locales/%s.json" % [pack_root, active_language]
	if not _res_file_exists(loc_file) and active_language != "fr":
		loc_file = pack_root + "/locales/fr.json"
	if _res_file_exists(loc_file):
		var loc_var: Variant = _read_json(loc_file)
		if loc_var is Dictionary:
			for lk in (loc_var as Dictionary).keys():
				ui_locales[str(lk)] = str((loc_var as Dictionary).get(lk, ""))
	var inline_loc: Variant = scenario_manifest.get("locales", {})
	if inline_loc is Dictionary:
		var loc_lang_v: Variant = (inline_loc as Dictionary).get(active_language, {})
		if loc_lang_v is Dictionary:
			for ilk in (loc_lang_v as Dictionary).keys():
				ui_locales[str(ilk)] = str((loc_lang_v as Dictionary).get(ilk, ""))

func _merge_theme_dict(src: Dictionary) -> void:
	for sec_k in ["colors", "features"]:
		var sub_v: Variant = src.get(sec_k, {})
		if sub_v is Dictionary:
			var dst_v: Variant = ui_theme.get(sec_k, {})
			var dst_d: Dictionary = (dst_v as Dictionary).duplicate(true) if (dst_v is Dictionary) else {}
			for k in (sub_v as Dictionary).keys():
				dst_d[str(k)] = (sub_v as Dictionary).get(k)
			ui_theme[sec_k] = dst_d
	for top_k in src.keys():
		var ks: String = str(top_k)
		if ks != "colors" and ks != "features":
			ui_theme[ks] = src.get(top_k)

## Retourne une couleur issue du theme.json actif (chaîne hex "#rrggbb" ou tableau [r, g, b(, a)]) avec fallback.
func get_theme_color(key: String, fallback: Color) -> Color:
	var cols_v: Variant = ui_theme.get("colors", {})
	if cols_v is Dictionary:
		var cols: Dictionary = cols_v as Dictionary
		if cols.has(key):
			var raw: Variant = cols.get(key)
			if raw is String:
				return Color.from_string(str(raw), fallback)
			elif raw is Array:
				var arr: Array = raw as Array
				if arr.size() >= 3:
					var a: float = float(arr[3]) if arr.size() >= 4 else 1.0
					return Color(float(arr[0]), float(arr[1]), float(arr[2]), a)
	return fallback

## Retourne un drapeau booléen de fonctionnalité UI issu de theme.json["features"] avec fallback.
func get_theme_flag(key: String, fallback: bool = true) -> bool:
	var feat_v: Variant = ui_theme.get("features", {})
	if feat_v is Dictionary:
		var feat: Dictionary = feat_v as Dictionary
		if feat.has(key):
			return bool(feat.get(key))
	return fallback

## Retourne un libellé diégétique issu de strings.json (ou fallback si absent ou vide).
func get_ui_string(key: String, fallback: String = "") -> String:
	if ui_strings.has(key):
		var val: String = str(ui_strings.get(key, ""))
		if val != "":
			return val
	return fallback

## Traduit une clé UI via locales/<lang>.json puis strings.json puis fallback, avec substitution {clé}.
func tr_ui(key: String, fallback: String = "", params: Dictionary = {}) -> String:
	var txt: String = ""
	if ui_locales.has(key):
		txt = str(ui_locales.get(key, ""))
	if txt == "":
		txt = get_ui_string(key, fallback)
	if txt == "":
		txt = fallback
	for pk in params.keys():
		txt = txt.replace("{%s}" % str(pk), str(params.get(pk, "")))
	return txt

## Parse une couleur hex "#rrggbb" ou tableau [r, g, b(, a)] avec fallback.
func parse_theme_color_value(raw: Variant, fallback: Color) -> Color:
	if raw is String:
		return Color.from_string(str(raw), fallback)
	elif raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 3:
			var a: float = float(arr[3]) if arr.size() >= 4 else 1.0
			return Color(float(arr[0]), float(arr[1]), float(arr[2]), a)
	return fallback

## Retourne la configuration d'éclairage et d'atmosphère d'une phase depuis theme.json["phases"], avec défauts neutres.
func get_phase_visual_config(phase_id: String) -> Dictionary:
	var is_night_def: bool = (phase_id == "night")
	var is_twilight_def: bool = (phase_id == "twilight")
	var defaults: Dictionary = {
		"night_mix": 1.0 if is_night_def else (0.45 if is_twilight_def else 0.0),
		"room_night": is_night_def,
		"sun_color": Color(0.54, 0.64, 0.92) if is_night_def else Color(1.0, 0.96, 0.88),
		"sun_energy": 0.68 if is_night_def else 1.35,
		"bg_color": Color(0.05, 0.06, 0.09) if is_night_def else Color(0.10, 0.11, 0.14),
		"backdrop_bg_color": Color(0.078, 0.078, 0.094),
		"ambient_color": Color(0.32, 0.38, 0.56) if is_night_def else Color(0.76, 0.78, 0.84),
		"ambient_energy": 0.45 if is_night_def else 0.62
	}
	var phases_v: Variant = ui_theme.get("phases", {})
	if phases_v is Dictionary:
		var p_v: Variant = (phases_v as Dictionary).get(phase_id, {})
		if p_v is Dictionary:
			var pd: Dictionary = p_v as Dictionary
			if pd.has("night_mix"):
				defaults["night_mix"] = float(pd.get("night_mix", defaults["night_mix"]))
			if pd.has("room_night"):
				defaults["room_night"] = bool(pd.get("room_night", defaults["room_night"]))
			if pd.has("sun_color"):
				defaults["sun_color"] = parse_theme_color_value(pd.get("sun_color"), defaults["sun_color"] as Color)
			if pd.has("sun_energy"):
				defaults["sun_energy"] = float(pd.get("sun_energy", defaults["sun_energy"]))
			if pd.has("bg_color"):
				defaults["bg_color"] = parse_theme_color_value(pd.get("bg_color"), defaults["bg_color"] as Color)
			if pd.has("backdrop_bg_color"):
				defaults["backdrop_bg_color"] = parse_theme_color_value(pd.get("backdrop_bg_color"), defaults["backdrop_bg_color"] as Color)
			if pd.has("ambient_color"):
				defaults["ambient_color"] = parse_theme_color_value(pd.get("ambient_color"), defaults["ambient_color"] as Color)
			if pd.has("ambient_energy"):
				defaults["ambient_energy"] = float(pd.get("ambient_energy", defaults["ambient_energy"]))
	return defaults

## Retourne le catalogue de ressources déclaré par le pack actif (ou les ressources Banlieue par défaut).
func get_resources_catalog() -> Array[Dictionary]:
	if not resources_catalog.is_empty():
		return resources_catalog
	return [
		{"id": "francs", "label": "Francs", "suffix": "F", "default": 25, "min": 0, "show_in_hud": true},
		{"id": "faveurs", "label": "Faveurs", "suffix": "", "default": 0, "show_in_hud": true},
		{"id": "notoriete", "label": "Notoriété", "suffix": "", "default": 1, "min": 0, "show_in_hud": true}
	]

## Retourne la définition d'une ressource par identifiant.
func get_resource_def(res_id: String) -> Dictionary:
	if resources_by_id.has(res_id):
		var val: Variant = resources_by_id.get(res_id, {})
		if val is Dictionary:
			return val as Dictionary
	for rdef in get_resources_catalog():
		if str(rdef.get("id", "")) == res_id:
			return rdef
	return {}

## Retourne la liste ordonnée des emplacements d'équipement du pack actif.
func get_equipment_slot_ids() -> Array[String]:
	if not equipment_slots_catalog.is_empty():
		var out: Array[String] = []
		for sdef in equipment_slots_catalog:
			var sid: String = str(sdef.get("id", ""))
			if sid != "":
				out.append(sid)
		if not out.is_empty():
			return out
	return ["look_top", "look_bottom", "tool", "fetish"]

## Retourne la définition d'un emplacement d'équipement par identifiant.
func get_equipment_slot_def(slot_id: String) -> Dictionary:
	if equipment_slots_by_id.has(slot_id):
		var val: Variant = equipment_slots_by_id.get(slot_id, {})
		if val is Dictionary:
			return val as Dictionary
	return {}

## Retourne la liste des caractéristiques principales définies par ruleset.json (ou Esprit/Corps/Énergie par défaut).
func get_characteristics_catalog() -> Array[Dictionary]:
	var ch_v: Variant = ruleset.get("characteristics", [])
	if ch_v is Array and not (ch_v as Array).is_empty():
		var out: Array[Dictionary] = []
		for item in (ch_v as Array):
			if item is Dictionary:
				out.append(item as Dictionary)
		if not out.is_empty():
			return out
	return [
		{"id": "esprit", "label": "Esprit"},
		{"id": "corps", "label": "Corps"},
		{"id": "energie", "label": "Énergie"}
	]

## Retourne le libellé lisible d'une caractéristique selon ruleset.json.
func get_characteristic_label(charac_id: String) -> String:
	for cdef in get_characteristics_catalog():
		if str(cdef.get("id", "")) == charac_id:
			var lbl: String = str(cdef.get("label", "")).strip_edges()
			if lbl != "":
				return lbl
	if charac_id == "corps":
		return "Corps"
	if charac_id == "energie":
		return "Énergie"
	if charac_id == "esprit":
		return "Esprit"
	return charac_id.capitalize()

## Retourne la liste ordonnée des 3 IDs de caractéristiques du scénario actif.
func get_characteristic_ids() -> Array[String]:
	var out: Array[String] = []
	for cdef in get_characteristics_catalog():
		var cid: String = str(cdef.get("id", "")).strip_edges()
		if cid != "":
			out.append(cid)
	return out

## Retourne l'ID de caractéristique à la position slot_idx (0=Esprit/Tactique, 1=Corps/Impact, 2=Énergie/Vitesse).
func get_stat_id_by_slot(slot_idx: int) -> String:
	var ids: Array[String] = get_characteristic_ids()
	if ids.is_empty():
		return ""
	return ids[clampi(slot_idx, 0, ids.size() - 1)]

func get_mind_stat_id() -> String:
	return get_stat_id_by_slot(0)

func get_body_stat_id() -> String:
	return get_stat_id_by_slot(1)

func get_speed_stat_id() -> String:
	return get_stat_id_by_slot(2)

## Résout un alias générique ("mind", "body", "speed") ou un ID exact vers la caractéristique du pack actif.
func resolve_stat_alias(alias_or_id: String) -> String:
	var k: String = alias_or_id.strip_edges()
	if k == "" or k == "body" or k == "physical":
		return get_body_stat_id()
	if k == "mind" or k == "mental" or k == "social" or k == "tactical":
		return get_mind_stat_id()
	if k == "speed" or k == "energy" or k == "agility":
		return get_speed_stat_id()
	var ids: Array[String] = get_characteristic_ids()
	if ids.has(k):
		return k
	return get_body_stat_id()

## Retourne une entrée arbitraire de ruleset.json avec fallback typé.
func get_ruleset_value(key: String, fallback: Variant) -> Variant:
	if ruleset.has(key):
		return ruleset.get(key)
	return fallback

## Retourne une règle tactique depuis ruleset.combat[key] avec fallback.
func get_combat_rule(key: String, fallback: Variant) -> Variant:
	var c_v: Variant = ruleset.get("combat", {})
	if c_v is Dictionary and (c_v as Dictionary).has(key):
		return (c_v as Dictionary).get(key)
	return fallback

## Retourne le bloc de configuration des jauges ruleset.gauges (vide = C2 par défaut).
func get_gauges_config() -> Dictionary:
	var g_v: Variant = ruleset.get("gauges", {})
	if g_v is Dictionary:
		return g_v as Dictionary
	return {}

## Retourne un profil d'IA PNJ par identifiant (avec repli sur "default" puis vide).
func get_ai_profile(profile_id: String = "default") -> Dictionary:
	if ai_profiles_by_id.has(profile_id):
		var v: Variant = ai_profiles_by_id.get(profile_id, {})
		if v is Dictionary:
			return v as Dictionary
	if profile_id != "default" and ai_profiles_by_id.has("default"):
		var vd: Variant = ai_profiles_by_id.get("default", {})
		if vd is Dictionary:
			return vd as Dictionary
	return {}

## Retourne la liste ordonnée des ordres de groupe d'escouade configurés.
func get_squad_orders_catalog() -> Array[String]:
	if not squad_orders_catalog.is_empty():
		return squad_orders_catalog.duplicate()
	return ["Guetter", "Bricoler", "Attendre"]

## Retourne la liste ordonnée des niveaux de carte actifs (1..4) définis par scenario.json["map_levels"].
func get_map_levels() -> Array[int]:
	var out: Array[int] = []
	var raw_v: Variant = scenario_manifest.get("map_levels", [1, 2, 3, 4])
	if raw_v is Array:
		for item in (raw_v as Array):
			var lvl: int = clampi(int(item), 1, 4)
			if not out.has(lvl):
				out.append(lvl)
	if not out.has(4):
		out.append(4)
	out.sort()
	return out

## Retourne le niveau de carte le plus large disponible dans le pack actif (par défaut 1).
func get_min_map_level() -> int:
	var lvls: Array[int] = get_map_levels()
	return lvls[0] if not lvls.is_empty() else 4

## Résout le chemin d'une piste audio déclarée dans audio.json ("music" ou "sfx").
func get_audio_track_path(section: String, key: String) -> String:
	var sec_v: Variant = audio_config.get(section, {})
	if sec_v is Dictionary:
		var rel: String = str((sec_v as Dictionary).get(key, "")).strip_edges()
		if rel != "":
			return resolve_scenario_path(rel)
	return ""

## Charge et met en cache un flux AudioStream (.ogg / .wav) depuis res:// ou relatif au pack actif.
func load_audio_stream_safe(path: String) -> AudioStream:
	var resolved: String = resolve_scenario_path(path)
	if resolved == "":
		return null
	if _audio_cache.has(resolved):
		var c_v: Variant = _audio_cache.get(resolved, null)
		return c_v as AudioStream if (c_v is AudioStream) else null
	var stream: AudioStream = null
	if ResourceLoader.exists(resolved):
		var loaded: Resource = load(resolved)
		if loaded is AudioStream:
			stream = loaded as AudioStream
	if stream == null:
		var abs_path: String = ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_path):
			var low: String = abs_path.to_lower()
			if low.ends_with(".ogg"):
				stream = AudioStreamOggVorbis.load_from_file(abs_path)
			elif low.ends_with(".wav"):
				stream = AudioStreamWAV.load_from_file(abs_path)
	_audio_cache[resolved] = stream
	return stream
