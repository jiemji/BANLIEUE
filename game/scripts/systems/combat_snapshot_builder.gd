## Constructeur de fiches et instantanés d'état tactique pour les alliés et ennemis de la Frise.
class_name CombatSnapshotBuilder
extends RefCounted

static func build_ally_sheet_data(tl: Node, entity_id: String, ally: Dictionary) -> Dictionary:
	var cdef: Dictionary = DataLoader.get_character(entity_id)
	var prog: Dictionary = GameState.get_member_progression(entity_id)
	if cdef.is_empty():
		return {}

	var crisis_queue: Array = tl.get("crisis_queue") as Array
	var cr_ticks: int = -1
	var cr_label: String = ""
	var in_crisis: bool = false
	for cr_v in crisis_queue:
		var cr: Dictionary = cr_v as Dictionary
		if str(cr.get("char_id", "")) == entity_id:
			in_crisis = true
			cr_ticks = int(cr.get("ticks_left", 1))
			cr_label = str(cr.get("label", "Crise d'autonomie"))
			break

	var sk_entries: Array[Dictionary] = []
	for sk_var in DataLoader.skills_catalog:
		if sk_var is Dictionary:
			var skd: Dictionary = sk_var as Dictionary
			var skid: String = str(skd.get("id", ""))
			var sval: int = GameState.get_effective_skill(entity_id, skid)
			if sval != 0:
				sk_entries.append({
					"name": str(skd.get("name", skid)).split(" ")[0],
					"val": sval,
					"score": abs(sval) * 10 + (1 if sval > 0 else 0)
				})
	sk_entries.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return int(x.get("score", 0)) > int(y.get("score", 0))
	)
	var top_skills: Array[String] = []
	for si in range(mini(4, sk_entries.size())):
		var se: Dictionary = sk_entries[si]
		top_skills.append("%s %+d" % [str(se.get("name", "")), int(se.get("val", 0))])

	var eq_names: Array[String] = []
	var eq_var: Variant = prog.get("equipment", {})
	if eq_var is Dictionary:
		var eq_d: Dictionary = eq_var as Dictionary
		for sl in DataLoader.get_equipment_slot_ids():
			var iid: String = str(eq_d.get(sl, ""))
			if iid != "":
				var idef: Dictionary = DataLoader.get_equipment_def(iid)
				eq_names.append(str(idef.get("name", iid)))

	var ch_map: Dictionary = {}
	for ch_def in DataLoader.get_characteristics_catalog():
		var ch_id: String = str(ch_def.get("id", ""))
		if ch_id != "":
			ch_map[ch_id] = GameState.get_effective_characteristic(entity_id, ch_id)
	var cov_ally: Dictionary = tl.call("get_entity_cover_info", "ally", entity_id) as Dictionary
	var default_mp: int = int(tl.call("compute_ally_move_points", entity_id))
	return {
		"kind": "ally",
		"id": entity_id,
		"name": str(cdef.get("name", entity_id)),
		"role": str(cdef.get("role", "")),
		"tribe": str(cdef.get("tribe", "")),
		"portrait": str(cdef.get("portrait", "")),
		"color_hex": str(cdef.get("color_hex", "#f28c28")),
		"gauges_summary": GameState.get_member_gauges_summary(entity_id),
		"ko": GameState.is_member_ko(entity_id),
		"critical": GameState.is_member_critical(entity_id),
		"characteristics": ch_map,
		"esprit": GameState.get_effective_characteristic(entity_id, DataLoader.get_mind_stat_id()),
		"corps": GameState.get_effective_characteristic(entity_id, DataLoader.get_body_stat_id()),
		"energie": GameState.get_effective_characteristic(entity_id, DataLoader.get_speed_stat_id()),
		"top_skills": top_skills,
		"equipped_items": eq_names,
		"specialty_id": str(ally.get("specialty_id", cdef.get("specialty_id", ""))),
		"specialty_name": str(ally.get("specialty_name", cdef.get("specialty_name", ""))),
		"specialty_desc": str(cdef.get("specialty_desc", "")),
		"reaction_ready": bool(ally.get("reaction_ready", false)),
		"stunned": bool(ally.get("stunned", false)),
		"grid_x": int(ally.get("grid_x", 3)),
		"grid_y": int(ally.get("grid_y", 6)),
		"move_points_left": int(ally.get("move_points_left", 0)),
		"move_points_max": int(ally.get("move_points_max", default_mp)),
		"in_cover": bool(cov_ally.get("in_cover", false)),
		"cover_label": str(cov_ally.get("label", "")),
		"cover_defense": int(cov_ally.get("defense_bonus", 0)),
		"cover_absorb": int(cov_ally.get("moral_absorb", 0)),
		"in_crisis": in_crisis,
		"crisis_ticks": cr_ticks,
		"crisis_label": cr_label,
		"next_tick": int(ally.get("next_tick", 0)),
		"present": bool(ally.get("present", false)),
		"reinforce_in_ticks": int(ally.get("reinforce_in_ticks", 0))
	}

static func build_enemy_sheet_data(tl: Node, entity_id: String, ed: Dictionary) -> Dictionary:
	if ed.is_empty():
		return {}
	var is_e_stun: bool = bool(ed.get("stunned", false))
	var cov_en: Dictionary = tl.call("get_entity_cover_info", "enemy", entity_id) as Dictionary
	var ch_active: bool = bool(tl.call("is_charge_window_active"))
	var pending_charge: Dictionary = tl.get("pending_enemy_charge") as Dictionary
	return {
		"kind": "enemy",
		"id": entity_id,
		"name": str(ed.get("name", entity_id)),
		"role": str(ed.get("role", "")),
		"portrait": str(ed.get("portrait", "res://assets/engine_defaults/default_portrait.png")),
		"color_hex": "#d92b2b",
		"gauges_summary": tl.call("get_enemy_gauges_summary", ed),
		"ko": bool(ed.get("defeated", false)),
		"pushed_since_turn": bool(ed.get("pushed_since_turn", false)),
		"resolve": int(ed.get("resolve", 1)),
		"resolve_max": int(ed.get("resolve_max", 1)),
		"dc_social": int(ed.get("dc_social", 11)),
		"dc_pression": int(ed.get("dc_pression", 11)),
		"intent_label": str(ed.get("intent_label", "")),
		"bark": str(ed.get("bark", "")),
		"counter_ready": bool(ed.get("counter_ready", false)) and not is_e_stun,
		"counter_label": str(ed.get("counter_label", "")),
		"stunned": is_e_stun,
		"is_charging": ch_active and str(pending_charge.get("enemy_id", "")) == entity_id,
		"grid_x": int(ed.get("grid_x", 4)),
		"grid_y": int(ed.get("grid_y", 2)),
		"move_points": int(ed.get("move_points", 2)),
		"in_cover": bool(cov_en.get("in_cover", false)),
		"cover_label": str(cov_en.get("label", "")),
		"cover_defense": int(cov_en.get("defense_bonus", 0)),
		"cover_absorb": int(cov_en.get("moral_absorb", 0)),
		"next_tick": int(ed.get("next_tick", 1)),
		"defeated": bool(ed.get("defeated", false))
	}
