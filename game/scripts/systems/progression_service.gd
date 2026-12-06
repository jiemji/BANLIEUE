## Service pur de progression (XP, compétences, traits) et gestion d'équipement/coffre.
class_name ProgressionService
extends RefCounted

static func get_progression_bounds() -> Vector2i:
	var p_v: Variant = DataLoader.get_ruleset_value("progression", {})
	if p_v is Dictionary:
		var pd: Dictionary = p_v as Dictionary
		return Vector2i(int(pd.get("skill_min", -3)), int(pd.get("skill_max", 5)))
	return Vector2i(-3, 5)

## Retourne le coût en XP du prochain rang de compétence (-1 si plafond atteint).
static func get_skill_upgrade_cost(current_val: int, is_new_learn: bool = false) -> int:
	var p_v: Variant = DataLoader.get_ruleset_value("progression", {})
	var pd: Dictionary = p_v as Dictionary if (p_v is Dictionary) else {}
	var sk_max: int = int(pd.get("skill_max", 5))
	if current_val >= sk_max:
		return -1
	if current_val < 0:
		return int(pd.get("below_zero_cost", 30))
	if current_val == 0 and is_new_learn:
		return int(pd.get("new_learn_cost", 50))
	var c_v: Variant = pd.get("costs_by_rank", {})
	if c_v is Dictionary:
		var cd: Dictionary = c_v as Dictionary
		var s_key: String = str(current_val)
		if cd.has(s_key):
			return int(cd.get(s_key, 40))
		if cd.has(current_val):
			return int(cd.get(current_val, 40))
	elif c_v is Array:
		var ca: Array = c_v as Array
		if current_val >= 0 and current_val < ca.size():
			return int(ca[current_val])
	if current_val == 0:
		return 40
	if current_val == 1:
		return 60
	if current_val == 2:
		return 90
	if current_val == 3:
		return 130
	return int(pd.get("default_high_cost", 180))

## Somme les bonus/malus d'une stat sur les équipements portés.
static func sum_equipment_stat_mod(equipped_ids: Array[String], stat_key: String) -> int:
	var total: int = 0
	for iid in equipped_ids:
		var idef: Dictionary = DataLoader.get_equipment_def(iid)
		var sm_var: Variant = idef.get("stat_mods", {})
		if sm_var is Dictionary:
			total += int((sm_var as Dictionary).get(stat_key, 0))
	return total

## Somme les modificateurs de compétence apportés par les objets équipés.
static func get_equipment_skill_bonus(equipped_ids: Array[String], skill_id: String) -> int:
	var bonus: int = 0
	for iid in equipped_ids:
		var idef: Dictionary = DataLoader.get_equipment_def(iid)
		var mods_var: Variant = idef.get("skill_mods", {})
		if mods_var is Dictionary:
			bonus += int((mods_var as Dictionary).get(skill_id, 0))
	return bonus

## Liste les actions spéciales débloquées par les équipements portés (dédupliquées).
static func get_unlocked_equipment_actions(equipped_ids: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for iid in equipped_ids:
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

## Analyse les équipements portés et retourne les capacités de tir et bonus de lancer.
static func get_ranged_combat_profile(equipped_ids: Array[String]) -> Dictionary:
	var has_ranged: bool = false
	var ranged_bonus: int = 0
	var ranged_label: String = ""
	var item_id: String = ""
	var item_name: String = ""
	var throw_bonus: int = 0
	var throw_label: String = ""
	for iid in equipped_ids:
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

## Dépense l'XP d'un PJ pour monter d'un cran une compétence (-3..+5).
static func upgrade_member_skill(gs: Node, char_id: String, skill_id: String) -> bool:
	var prog: Dictionary = gs.call("get_member_progression", char_id) as Dictionary
	var sk_var: Variant = prog.get("skills", {})
	var sk_d: Dictionary = sk_var as Dictionary if sk_var is Dictionary else {}
	var bounds: Vector2i = get_progression_bounds()
	var cur_val: int = clampi(int(sk_d.get(skill_id, 0)), bounds.x, bounds.y)
	if cur_val >= bounds.y:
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
	var mem_prog: Dictionary = gs.get("member_progression") as Dictionary
	mem_prog[char_id] = prog
	var sname: String = str(DataLoader.get_skill_def(skill_id).get("name", skill_id))
	var cname: String = str(cdef.get("name", char_id))
	gs.call("add_log", "%s progresse en %s (%+d)" % [cname, sname, cur_val + 1])
	gs.state_changed.emit()
	return true

## Inscrit un Trait narratif permanent sur la fiche d'un PJ s'il ne le possède pas encore.
static func add_trait(gs: Node, char_id: String, trait_label: String) -> void:
	if trait_label == "":
		return
	var prog: Dictionary = gs.call("get_member_progression", char_id) as Dictionary
	var tr_var: Variant = prog.get("traits", [])
	var tr_list: Array[String] = []
	if tr_var is Array:
		for tv in (tr_var as Array):
			tr_list.append(str(tv))
	if not tr_list.has(trait_label):
		tr_list.append(trait_label)
		prog["traits"] = tr_list
		var mem_prog: Dictionary = gs.get("member_progression") as Dictionary
		mem_prog[char_id] = prog
		var cname: String = str(DataLoader.get_character(char_id).get("name", char_id))
		gs.call("add_log", "Trait acquis (%s) : %s" % [cname, trait_label])
		gs.state_changed.emit()

## Équipe un objet depuis box_stash sur le PJ (en renvoyant l'éventuel objet remplacé au coffre).
static func equip_item(gs: Node, char_id: String, item_id: String) -> bool:
	var idef: Dictionary = DataLoader.get_equipment_def(item_id)
	var stash: Array = gs.get("box_stash") as Array
	if idef.is_empty() or not stash.has(item_id):
		return false
	var slot_name: String = str(idef.get("slot", ""))
	var slot_ids: Array[String] = DataLoader.get_equipment_slot_ids()
	if not slot_ids.has(slot_name):
		return false
	var prog: Dictionary = gs.call("get_member_progression", char_id) as Dictionary
	var eq_var: Variant = prog.get("equipment", {})
	var eq_d: Dictionary = (eq_var as Dictionary).duplicate(true) if eq_var is Dictionary else {}
	for sl_init in slot_ids:
		if not eq_d.has(sl_init):
			eq_d[sl_init] = ""
	var idx: int = stash.find(item_id)
	if idx >= 0:
		stash.remove_at(idx)
	var prev_id: String = str(eq_d.get(slot_name, ""))
	if prev_id != "":
		stash.append(prev_id)
	eq_d[slot_name] = item_id
	prog["equipment"] = eq_d
	var mem_prog: Dictionary = gs.get("member_progression") as Dictionary
	mem_prog[char_id] = prog
	gs.call("_sync_moral_bounds_for", char_id)
	var cname: String = str(DataLoader.get_character(char_id).get("name", char_id))
	gs.call("add_log", "%s équipe : %s" % [cname, str(idef.get("name", item_id))])
	gs.state_changed.emit()
	return true

## Retire l'objet porté sur l'emplacement donné et le replace dans le coffre partagé.
static func unequip_slot(gs: Node, char_id: String, slot_name: String) -> bool:
	var prog: Dictionary = gs.call("get_member_progression", char_id) as Dictionary
	var eq_var: Variant = prog.get("equipment", {})
	if not (eq_var is Dictionary):
		return false
	var eq_d: Dictionary = (eq_var as Dictionary).duplicate(true)
	var cur_id: String = str(eq_d.get(slot_name, ""))
	if cur_id == "":
		return false
	eq_d[slot_name] = ""
	prog["equipment"] = eq_d
	var mem_prog: Dictionary = gs.get("member_progression") as Dictionary
	mem_prog[char_id] = prog
	var stash: Array = gs.get("box_stash") as Array
	stash.append(cur_id)
	gs.call("_sync_moral_bounds_for", char_id)
	gs.state_changed.emit()
	return true

## Retire un objet du coffre partagé ou de l'équipement porté par un membre de l'équipe.
static func remove_item_from_group_or_stash(gs: Node, item_id: String) -> bool:
	if item_id == "":
		return false
	var stash: Array = gs.get("box_stash") as Array
	var st_idx: int = stash.find(item_id)
	if st_idx >= 0:
		stash.remove_at(st_idx)
		gs.state_changed.emit()
		return true
	var members: Array = gs.get("squad_members") as Array
	var mem_prog: Dictionary = gs.get("member_progression") as Dictionary
	for cid_var in members:
		var cid: String = str(cid_var)
		var prog: Dictionary = gs.call("get_member_progression", cid) as Dictionary
		var eq_var: Variant = prog.get("equipment", {})
		if eq_var is Dictionary:
			var eq_d: Dictionary = (eq_var as Dictionary).duplicate(true)
			for sl in DataLoader.get_equipment_slot_ids():
				if str(eq_d.get(sl, "")) == item_id:
					eq_d[sl] = ""
					prog["equipment"] = eq_d
					mem_prog[cid] = prog
					gs.call("_sync_moral_bounds_for", cid)
					gs.state_changed.emit()
					return true
	return false
