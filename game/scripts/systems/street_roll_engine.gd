## Moteur pur de résolution et de prévisualisation des jets 2d6 + Caractéristique + Compétence.
class_name StreetRollEngine
extends RefCounted

## Calcule la probabilité exacte (3..97 %) de réussir 2d6 + mod >= dc (double 1 = échec, double 6 = succès).
static func compute_chance(mod: int, dc: int) -> int:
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

## Sélectionne le meilleur lanceur parmi les candidats pour un test de compétence.
static func pick_best_roller(
	candidates: Array[String],
	skill_id: String,
	leader_cid: String,
	charac_id: String,
	charac_lbl: String,
	sk_name: String,
	get_charac_cb: Callable,
	get_skill_cb: Callable,
	get_char_name_cb: Callable
) -> Dictionary:
	if candidates.is_empty():
		candidates = [leader_cid]
	var best_cid: String = candidates[0]
	var best_total: int = -999
	var best_sk: int = -999
	for cid in candidates:
		var c_val: int = int(get_charac_cb.call(cid, charac_id))
		var s_val: int = int(get_skill_cb.call(cid, skill_id))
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

	var chosen_charac: int = int(get_charac_cb.call(best_cid, charac_id))
	var chosen_sk: int = int(get_skill_cb.call(best_cid, skill_id))
	var cname: String = str(get_char_name_cb.call(best_cid))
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

## Prévisualise sans lancer les dés un Jet de rue (chance_pct, formule, modificateurs et état Faille).
static func build_preview(
	char_id: String,
	cname: String,
	charac_id: String,
	charac_lbl: String,
	charac_val: int,
	skill_id: String,
	sk_name: String,
	sk_val: int,
	dc: int,
	bonus: int = 0,
	bonus_label: String = ""
) -> Dictionary:
	var mod: int = charac_val + sk_val + bonus
	var chance_pct: int = compute_chance(mod, dc)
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

## Résout un Jet de rue 2d6 (ou consomme forced_queue) et retourne le verdict complet.
static func resolve_roll(preview: Dictionary, forced_queue: Array) -> Dictionary:
	var res: Dictionary = preview.duplicate(true)
	var d1: int = randi_range(1, 6)
	var d2: int = randi_range(1, 6)
	if not forced_queue.is_empty():
		var f_var: Variant = forced_queue[0]
		forced_queue.remove_at(0)
		if f_var is Array and (f_var as Array).size() >= 2:
			var f_arr: Array = f_var as Array
			d1 = clampi(int(f_arr[0]), 1, 6)
			d2 = clampi(int(f_arr[1]), 1, 6)

	var is_crit_fail: bool = (d1 == 1 and d2 == 1)
	var is_crit_success: bool = (d1 == 6 and d2 == 6)
	var dice_sum: int = d1 + d2
	var mod: int = int(res.get("mod", 0))
	var dc: int = int(res.get("dc", 10))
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

	var cname: String = str(res.get("char_name", ""))
	var charac_lbl: String = str(res.get("charac_label", "Esprit"))
	var charac_val: int = int(res.get("charac_val", 3))
	var sk_name: String = str(res.get("skill_name", ""))
	var sk_val: int = int(res.get("skill_val", 0))
	var bonus: int = int(res.get("bonus", 0))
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
