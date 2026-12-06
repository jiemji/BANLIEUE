## Contrôleur pur de la fenêtre temps réel de Charge PNJ et de contre-interception PJ.
class_name CombatChargeController
extends RefCounted

## Calcule la durée (s) du bandeau d'alerte de Charge selon ruleset.json ("fixed" ou "energy_diff").
static func compute_window_seconds(attacker_stat: int, defender_stat: int, default_seconds: float) -> float:
	var cw_v: Variant = DataLoader.get_ruleset_value("charge_window", {})
	var cw: Dictionary = cw_v as Dictionary if (cw_v is Dictionary) else {}
	var mode: String = str(cw.get("mode", "fixed"))
	var min_sec: float = maxf(1.0, float(cw.get("min_seconds", 5.0)))
	var base_sec: float = float(cw.get("base_seconds", default_seconds if mode == "fixed" else 5.0))
	if mode == "energy_diff":
		return maxf(min_sec, base_sec + float(defender_stat) + float(defender_stat - attacker_stat))
	return maxf(1.0, base_sec)

## Résout la compétence, le DD et le bonus de ligne d'un PJ intercepteur face à une Charge PNJ.
static func get_ally_intercept_params(tl: Node, char_id: String, enemy: Dictionary) -> Dictionary:
	var ally: Dictionary = tl.call("_find_ally", char_id) as Dictionary
	var spec_id: String = str(ally.get("specialty_id", ""))
	var spec_def: Dictionary = DataLoader.get_specialty_def(spec_id)
	var eid: String = str(enemy.get("id", ""))
	var dc: int = int(enemy.get("dc_pression", 11))

	var ic_v: Variant = DataLoader.get_ruleset_value("intercept", {})
	var ic_d: Dictionary = ic_v as Dictionary if (ic_v is Dictionary) else {}
	var sk_id: String = str(ic_d.get("default_skill_id", "baston_pression"))
	var isk_var: Variant = spec_def.get("intercept_skills", [])
	if isk_var is Array and not (isk_var as Array).is_empty():
		var best_pct: int = -1
		for sk_v in (isk_var as Array):
			var cand_sk: String = str(sk_v)
			if cand_sk == "":
				continue
			var pv_sk: Dictionary = GameState.preview_street_roll(char_id, cand_sk, dc, 0, "")
			var pct_sk: int = int(pv_sk.get("chance_pct", 0))
			if pct_sk > best_pct:
				best_pct = pct_sk
				sk_id = cand_sk

	var pend_ch: Dictionary = tl.get("pending_enemy_charge") as Dictionary
	var tgt_aid: String = str(pend_ch.get("target_ally_id", ""))
	var dist: int = int(tl.call("get_distance_between", "ally", char_id, "enemy", eid))
	var bonus: int = 1 if (char_id == tgt_aid or (dist >= 0 and dist <= 3)) else 0
	var blbl: String = "En ligne" if bonus > 0 else ""
	return {
		"skill_id": sk_id,
		"dc": dc,
		"bonus": bonus,
		"bonus_label": blbl,
		"is_target_ally": char_id == tgt_aid,
		"distance": dist
	}

## Retourne la liste des PJ pouvant déclencher une Interception pendant la fenêtre de Charge PNJ.
static func get_interceptor_candidates(tl: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not bool(tl.call("is_charge_window_active")):
		return out
	var pend_ch: Dictionary = tl.get("pending_enemy_charge") as Dictionary
	var eid: String = str(pend_ch.get("enemy_id", ""))
	var enemy: Dictionary = tl.call("_find_enemy", eid) as Dictionary
	if enemy.is_empty():
		return out
	var att_var: Variant = pend_ch.get("attempted_allies", [])
	var attempted: Array = att_var as Array if att_var is Array else []
	var allies_arr: Array = tl.get("allies") as Array
	for a_var in allies_arr:
		var a: Dictionary = a_var as Dictionary
		if not bool(a.get("present", false)) or bool(a.get("stunned", false)) or not bool(a.get("reaction_ready", false)):
			continue
		var cid: String = str(a.get("char_id", ""))
		if attempted.has(cid):
			continue
		var prm: Dictionary = get_ally_intercept_params(tl, cid, enemy)
		var rp: Dictionary = GameState.preview_street_roll(cid, str(prm.get("skill_id", "baston_pression")), int(prm.get("dc", 11)), int(prm.get("bonus", 0)), str(prm.get("bonus_label", "")))
		out.append({
			"char_id": cid,
			"name": str(a.get("name", cid)).split(" ")[0],
			"skill_id": str(prm.get("skill_id", "")),
			"skill_name": str(rp.get("skill_name", "")),
			"dc": int(prm.get("dc", 11)),
			"bonus": int(prm.get("bonus", 0)),
			"bonus_label": str(prm.get("bonus_label", "")),
			"chance_pct": int(rp.get("chance_pct", 50)),
			"is_flaw": bool(rp.get("is_flaw", false)),
			"is_target_ally": bool(prm.get("is_target_ally", false)),
			"distance": int(prm.get("distance", -1))
		})
	return out

## Tente une Interception depuis un PJ contre le PNJ qui charge pendant la fenêtre temps réel.
static func trigger_interception(tl: Node, ally_id: String, stun_rank_penalty: int) -> Dictionary:
	if not bool(tl.call("is_charge_window_active")):
		return {"executed": false}
	var ally: Dictionary = tl.call("_find_ally", ally_id) as Dictionary
	if ally.is_empty() or not bool(ally.get("present", false)) or bool(ally.get("stunned", false)) or not bool(ally.get("reaction_ready", false)):
		return {"executed": false}
	var pend_ch: Dictionary = tl.get("pending_enemy_charge") as Dictionary
	var eid: String = str(pend_ch.get("enemy_id", ""))
	var enemy: Dictionary = tl.call("_find_enemy", eid) as Dictionary
	if enemy.is_empty():
		pend_ch.clear()
		tl.call("_sync_step_state")
		tl.timeline_updated.emit()
		return {"executed": false}
	var att_var: Variant = pend_ch.get("attempted_allies", [])
	var attempted: Array = att_var as Array if att_var is Array else []
	if attempted.has(ally_id):
		return {"executed": false}

	attempted.append(ally_id)
	pend_ch["attempted_allies"] = attempted
	ally["reaction_ready"] = false

	var prm: Dictionary = get_ally_intercept_params(tl, ally_id, enemy)
	var roll_res: Dictionary = GameState.perform_street_roll(
		ally_id,
		str(prm.get("skill_id", "baston_pression")),
		int(prm.get("dc", 11)),
		int(prm.get("bonus", 0)),
		str(prm.get("bonus_label", ""))
	)
	var ok: bool = bool(roll_res.get("success", false))
	var is_bril: bool = bool(roll_res.get("is_brilliant", false))
	var cname: String = str(ally.get("name", ally_id))
	var ename: String = str(enemy.get("name", eid))
	tl.call("_push_log", str(roll_res.get("roll_summary", "")))

	if ok:
		pend_ch.clear()
		var pen_ticks: int = int(enemy.get("speed", 2)) + stun_rank_penalty
		enemy["stunned"] = true
		enemy["counter_ready"] = false
		enemy["next_tick"] = pen_ticks
		enemy["arrival_seq"] = int(tl.call("allocate_arrival_seq"))
		if is_bril:
			tl.call("damage_enemy_stat", enemy, "body", 2)
		var win_msg: String = "🛑 INTERCEPTION ! %s stoppe la charge de %s : %s est ASSOMMÉ et perd 2 rangs (+%d crans)%s !" % [
			cname, ename, ename, pen_ticks, (" (-2 %s)" % DataLoader.get_characteristic_label(DataLoader.get_body_stat_id()) if is_bril else "")
		]
		tl.call("_push_log", win_msg)
		AudioEngine.play_interrupt_hit()
		tl.call("_emit_feedback", "interrupt", ally_id, cname, win_msg, true)
		tl.charge_window_ended.emit("intercepted", win_msg)
		if bool(tl.call("_all_enemies_defeated")):
			tl.call("_finish", "social_win", str(tl.call("_get_win_summary")))
			return {"executed": true, "success": true}
		tl.call("_ensure_valid_target")
		tl.call("_check_crisis_triggers")
		tl.call("_sync_step_state")
		tl.timeline_updated.emit()
		return {"executed": true, "success": true, "summary": win_msg}

	var fail_msg: String = "❌ Interception de %s ratée face à la charge de %s !" % [cname, ename]
	tl.call("_push_log", fail_msg)
	tl.call("_emit_feedback", "ally_flaw", ally_id, cname, fail_msg, false)
	if get_interceptor_candidates(tl).is_empty():
		resolve_pending_charge(tl)
	else:
		tl.timeline_updated.emit()
	return {"executed": true, "success": false, "summary": fail_msg}

## Clôt la fenêtre temps réel et fait aboutir la Charge PNJ (impact au corps à corps).
static func resolve_pending_charge(tl: Node) -> void:
	if not bool(tl.call("is_charge_window_active")):
		return
	var pend_ch: Dictionary = tl.get("pending_enemy_charge") as Dictionary
	var ch: Dictionary = pend_ch.duplicate(true)
	pend_ch.clear()
	var eid: String = str(ch.get("enemy_id", ""))
	var enemy: Dictionary = tl.call("_find_enemy", eid) as Dictionary
	if not enemy.is_empty() and not bool(enemy.get("defeated", false)):
		var lx: int = int(ch.get("to_x", int(enemy.get("grid_x", 4))))
		var ly: int = int(ch.get("to_y", int(enemy.get("grid_y", 2))))
		var tgt_aid: String = str(ch.get("target_ally_id", DataLoader.get_leader_char_id()))
		var tgt_aname: String = str(ch.get("target_ally_name", tgt_aid))
		if not bool(tl.call("is_combat_cell_walkable", lx, ly, "enemy", eid)):
			var fb: Vector2i = tl.call("find_closest_adjacent_cell", int(enemy.get("grid_x", 4)), int(enemy.get("grid_y", 2)), int(ch.get("target_x", 3)), int(ch.get("target_y", 6)), "enemy", eid) as Vector2i
			if fb.x >= 0:
				lx = fb.x
				ly = fb.y
		if bool(tl.call("is_combat_cell_walkable", lx, ly, "enemy", eid)):
			enemy["grid_x"] = lx
			enemy["grid_y"] = ly
		tl.call("_apply_enemy_attack_hit", eid, enemy, tgt_aid, tgt_aname, true)
		enemy["next_tick"] = 3
		enemy["arrival_seq"] = int(tl.call("allocate_arrival_seq"))
		var imp_msg: String = "💥 CHARGE SUBIE : %s bondit sur (%d,%d) et percute %s !" % [str(enemy.get("name", eid)), lx, ly, tgt_aname]
		tl.call("_push_log", imp_msg)
		AudioEngine.play_interrupt_hit()
		tl.call("_emit_feedback", "enemy", eid, str(enemy.get("name", eid)), imp_msg, true)
		tl.charge_window_ended.emit("impacted", imp_msg)
	tl.call("_ensure_valid_target")
	tl.call("_check_crisis_triggers")
	tl.call("_sync_step_state")
	tl.timeline_updated.emit()
