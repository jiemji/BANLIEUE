## Gestionnaire d'emplacements de sauvegarde manuels et automatiques (avec espaces de noms par monde et migration de schéma v2 -> v3).
extends Node

const SAVE_DIR: String = "user://saves"
const SLOT_COUNT: int = 3
const SLOT_LETTERS: Array[String] = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L"]
const SCHEMA_VERSION: int = 3

var custom_namespace: String = ""

func get_slot_count() -> int:
	return clampi(int(DataLoader.scenario_manifest.get("save_slot_count", SLOT_COUNT)), 1, SLOT_LETTERS.size())

func get_active_save_dir() -> String:
	var ns: String = custom_namespace.strip_edges()
	if ns == "":
		ns = str(DataLoader.scenario_manifest.get("save_namespace", "")).strip_edges()
	if ns != "":
		return "%s/%s" % [SAVE_DIR, ns]
	return SAVE_DIR

## Retourne le libellé paramétrable d'un emplacement de sauvegarde (0 = Auto, 1..N = Manuel).
func get_slot_label(slot_idx: int) -> String:
	if slot_idx <= 0:
		return DataLoader.get_ui_string("save_auto_label", "Auto-Save")
	var cnt: int = get_slot_count()
	var idx: int = clampi(slot_idx, 1, cnt) - 1
	var prefix: String = DataLoader.get_ui_string("save_slot_prefix", "Cassette")
	return "%s %s" % [prefix, SLOT_LETTERS[idx]]

func get_slot_path(slot_idx: int) -> String:
	var base_d: String = get_active_save_dir()
	if slot_idx <= 0:
		return "%s/slot_auto.json" % base_d
	var safe_idx: int = clampi(slot_idx, 1, get_slot_count())
	return "%s/slot_%d.json" % [base_d, safe_idx]

func slot_exists(slot_idx: int) -> bool:
	return FileAccess.file_exists(get_slot_path(slot_idx))

## Indique si au moins un emplacement manuel contient déjà une sauvegarde dans l'espace actif.
func has_any_save() -> bool:
	var cnt: int = get_slot_count()
	for i in range(1, cnt + 1):
		if slot_exists(i):
			return true
	return false

## Migre silencieusement un payload de sauvegarde ancien (schema_version <= 2) vers le schéma v3 générique.
func migrate_save_payload(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {}
	var out: Dictionary = data.duplicate(true)
	var ver: int = int(out.get("schema_version", 1))
	if ver < 3:
		var gs_v: Variant = out.get("game_state", {})
		if gs_v is Dictionary:
			var gs_d: Dictionary = (gs_v as Dictionary).duplicate(true)
			var res_v: Variant = gs_d.get("resources", {})
			var res_d: Dictionary = (res_v as Dictionary).duplicate(true) if (res_v is Dictionary) else {}
			for leg_k in ["francs", "faveurs", "notoriete"]:
				if gs_d.has(leg_k) and not res_d.has(leg_k):
					res_d[leg_k] = int(gs_d.get(leg_k, 0))
				gs_d.erase(leg_k)
			gs_d.erase("aura_bonus")
			gs_d["resources"] = res_d
			out["game_state"] = gs_d
		var meta_v: Variant = out.get("meta", {})
		if meta_v is Dictionary:
			var meta_d: Dictionary = (meta_v as Dictionary).duplicate(true)
			if not meta_d.has("primary_resource_summary") and meta_d.has("francs"):
				meta_d["primary_resource_summary"] = "%d F" % int(meta_d.get("francs", 0))
			out["meta"] = meta_d
		out["schema_version"] = SCHEMA_VERSION
	return out

## Lit le contenu complet d'une sauvegarde JSON (migré en v3) sans modifier la session active.
func read_slot_full(slot_idx: int) -> Dictionary:
	var path: String = get_slot_path(slot_idx)
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var txt: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {}
	return migrate_save_payload(parsed as Dictionary)

## Lit uniquement le bloc meta et l'horodatage d'un emplacement sans charger la partie.
func read_slot_meta(slot_idx: int) -> Dictionary:
	var data: Dictionary = read_slot_full(slot_idx)
	if data.is_empty():
		return {}
	var meta_var: Variant = data.get("meta", {})
	var meta: Dictionary = (meta_var as Dictionary).duplicate(true) if (meta_var is Dictionary) else {}
	meta["saved_at"] = str(data.get("saved_at", ""))
	if not meta.has("slot_label"):
		meta["slot_label"] = get_slot_label(slot_idx)
	var lp_var: Variant = data.get("leader_profile", {})
	if lp_var is Dictionary:
		var lp: Dictionary = lp_var as Dictionary
		if not meta.has("portrait_path"):
			meta["portrait_path"] = str(lp.get("portrait_path", ""))
	if not meta.has("scenario_id"):
		meta["scenario_id"] = DataLoader.get_default_scenario_id()
	if not meta.has("scenario_title"):
		var sdef: Dictionary = DataLoader.get_scenario_def(str(meta.get("scenario_id", "")))
		meta["scenario_title"] = str(sdef.get("title", str(meta.get("scenario_id", ""))))
	return meta

func _build_primary_resource_summary() -> String:
	var cat: Array[Dictionary] = DataLoader.get_resources_catalog()
	if cat.is_empty():
		return ""
	var first_r: Dictionary = cat[0]
	var rid: String = str(first_r.get("id", ""))
	if rid == "":
		return ""
	var rval: int = GameState.get_resource(rid, 0)
	var sfx: String = str(first_r.get("suffix", "")).strip_edges()
	if sfx != "":
		return "%d %s" % [rval, sfx]
	return "%d %s" % [rval, str(first_r.get("label", rid))]

## Sauvegarde l'état courant de GameState, leader_profile et scenario_id sur l'emplacement demandé (0 = auto, 1..N = manuel).
func save_slot(slot_idx: int) -> bool:
	var abs_dir: String = ProjectSettings.globalize_path(get_active_save_dir())
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		push_error("SaveManager: impossible de créer le dossier de sauvegarde: " + abs_dir)
		return false

	var profile: Dictionary = GameState.leader_profile.duplicate(true)
	var arch_id: String = str(profile.get("archetype_id", ""))
	var arch_def: Dictionary = DataLoader.get_archetype_def(arch_id)
	var arch_title: String = str(arch_def.get("title", arch_id))
	var loc_id: String = GameState.get_active_location_id()
	var loc_def: Dictionary = DataLoader.get_location(loc_id)
	var loc_name: String = str(loc_def.get("name", loc_id))
	var saved_at: String = Time.get_datetime_string_from_system(false, false)
	var scen_id: String = GameState.current_scenario_id if GameState.current_scenario_id != "" else DataLoader.active_scenario_id
	var scen_title: String = str(DataLoader.scenario_manifest.get("title", scen_id))

	var payload: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"saved_at": saved_at,
		"meta": {
			"slot_label": get_slot_label(slot_idx),
			"world_id": DataLoader.get_active_world_id(scen_id),
			"scenario_id": scen_id,
			"scenario_title": scen_title,
			"scenario_completed": GameState.scenario_completed,
			"leader_name": str(profile.get("name", "Alex")),
			"archetype_id": arch_id,
			"archetype_title": arch_title,
			"portrait_id": str(profile.get("portrait_id", "")),
			"portrait_path": str(profile.get("portrait_path", "")),
			"location_id": loc_id,
			"location_name": loc_name,
			"phase": GameState.phase,
			"clock_text": GameState.format_clock(),
			"squad_count": GameState.squad_members.size(),
			"primary_resource_summary": _build_primary_resource_summary()
		},
		"leader_profile": profile,
		"game_state": GameState.to_save_dict()
	}

	var path: String = get_slot_path(slot_idx)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: impossible d'écrire: " + path)
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true

func save_auto() -> bool:
	return save_slot(0)

func load_auto() -> bool:
	return load_slot(0)

## Charge un emplacement existant (0 = auto, 1..N = manuel), bascule d'abord sur son pack scénario puis restaure GameState.
func load_slot(slot_idx: int) -> bool:
	var data: Dictionary = read_slot_full(slot_idx)
	if data.is_empty():
		return false
	var gs_var: Variant = data.get("game_state", {})
	var lp_var: Variant = data.get("leader_profile", {})
	var meta_var: Variant = data.get("meta", {})
	if not (gs_var is Dictionary) or not (lp_var is Dictionary):
		return false
	var gs_d: Dictionary = gs_var as Dictionary
	var meta_d: Dictionary = meta_var as Dictionary if meta_var is Dictionary else {}
	var scen_id: String = str(gs_d.get("scenario_id", str(meta_d.get("scenario_id", DataLoader.get_default_scenario_id()))))
	if not DataLoader.ensure_scenario_loaded(scen_id):
		return false
	GameState.load_from_save_dict(lp_var as Dictionary, gs_d)
	return true

## Supprime définitivement le fichier JSON d'un emplacement.
func delete_slot(slot_idx: int) -> bool:
	var path: String = get_slot_path(slot_idx)
	if not FileAccess.file_exists(path):
		return false
	var abs_path: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK

## Formate un horodatage ISO (YYYY-MM-DDTHH:MM:SS) en date lisible DD/MM/YYYY · HH:MM.
func format_saved_at(iso_str: String) -> String:
	if iso_str.length() < 16:
		return iso_str
	var date_part: String = iso_str.substr(0, 10)
	var time_part: String = iso_str.substr(11, 5)
	var parts: PackedStringArray = date_part.split("-")
	if parts.size() == 3:
		return "%s/%s/%s · %s" % [parts[2], parts[1], parts[0], time_part]
	return "%s · %s" % [date_part, time_part]
