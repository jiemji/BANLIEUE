## Moteur générique de résolution et de prévisualisation de jets de dés (2d6, 1d20, NdS, d100_under, pool).
class_name StreetRollEngine
extends RefCounted

static func _resolve_dice_cfg(dice_cfg: Dictionary) -> Dictionary:
	if not dice_cfg.is_empty():
		return dice_cfg
	return {}

## Calcule la probabilité exacte (%) de réussite selon dice_cfg (par défaut 2d6 + mod >= dc, double 1 = échec, double 6 = succès, borné 3..97 %).
static func compute_chance(mod: int, dc: int, dice_cfg: Dictionary = {}) -> int:
	var cfg: Dictionary = _resolve_dice_cfg(dice_cfg)
	var mode: String = str(cfg.get("mode", "sum"))
	var c_min: int = int(cfg.get("clamp_chance_min", 3))
	var c_max: int = int(cfg.get("clamp_chance_max", 97))

	if mode == "d100_under":
		var target_pct: int = 0
		if bool(cfg.get("direct_target", false)):
			target_pct = dc + mod
		else:
			var base_t: int = int(cfg.get("base_target", 50))
			var step_t: int = int(cfg.get("step_pct", 5))
			target_pct = base_t + (mod - dc + 10) * step_t
		return clampi(target_pct, c_min, c_max)

	if mode == "pool":
		var base_cnt: int = int(cfg.get("count", 3))
		var p_cnt: int = clampi(base_cnt + mod, 1, 16)
		var sides_p: int = maxi(2, int(cfg.get("sides", 6)))
		var hit_thr: int = clampi(int(cfg.get("hit_threshold", 5)), 2, sides_p)
		var needed: int = maxi(1, dc)
		var p_hit: float = float(sides_p - hit_thr + 1) / float(sides_p)
		# Distribution binomiale exacte
		var prob_win: float = 0.0
		for k in range(needed, p_cnt + 1):
			var comb: float = 1.0
			for j in range(1, k + 1):
				comb = comb * float(p_cnt - k + j) / float(j)
			prob_win += comb * pow(p_hit, float(k)) * pow(1.0 - p_hit, float(p_cnt - k))
		return clampi(int(round(prob_win * 100.0)), c_min, c_max)

	# Mode "sum" (2d6 par défaut, ou 1d20 / 3d6 / NdS)
	var count: int = clampi(int(cfg.get("count", 2)), 1, 8)
	var sides: int = clampi(int(cfg.get("sides", 6)), 2, 100)

	if count == 2 and sides == 6 and not cfg.has("crit_fail_max") and not cfg.has("crit_success_min"):
		var wins: int = 0
		for d1 in range(1, 7):
			for d2 in range(1, 7):
				if d1 == 1 and d2 == 1:
					continue
				if d1 == 6 and d2 == 6:
					wins += 1
				elif d1 + d2 + mod >= dc:
					wins += 1
		return clampi(int(round(float(wins) * 100.0 / 36.0)), c_min, c_max)

	if count == 1:
		var cf_max: int = int(cfg.get("crit_fail_max", 1))
		var cs_min: int = int(cfg.get("crit_success_min", sides))
		var wins_1: int = 0
		for face in range(1, sides + 1):
			if face <= cf_max:
				continue
			if face >= cs_min or face + mod >= dc:
				wins_1 += 1
		return clampi(int(round(float(wins_1) * 100.0 / float(sides))), c_min, c_max)

	# Convolution discrète exacte pour NdS quelconque
	var dist: Dictionary = {0: 1.0}
	for _i in range(count):
		var next_d: Dictionary = {}
		for sum_k in dist.keys():
			var w: float = float(dist[sum_k])
			for face in range(1, sides + 1):
				var ns: int = int(sum_k) + face
				next_d[ns] = float(next_d.get(ns, 0.0)) + w
		dist = next_d
	var total_outcomes: float = pow(float(sides), float(count))
	var min_sum: int = count
	var max_sum: int = count * sides
	var cf_sum: int = int(cfg.get("crit_fail_max", min_sum))
	var cs_sum: int = int(cfg.get("crit_success_min", max_sum))
	var win_weight: float = 0.0
	for sum_v in dist.keys():
		var sv: int = int(sum_v)
		if sv <= cf_sum:
			continue
		if sv >= cs_sum or sv + mod >= dc:
			win_weight += float(dist[sum_v])
	return clampi(int(round(win_weight * 100.0 / total_outcomes)), c_min, c_max)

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

## Prévisualise sans lancer les dés un jet (chance_pct, formule, modificateurs et état Faille).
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
	bonus_label: String = "",
	dice_cfg: Dictionary = {}
) -> Dictionary:
	var cfg: Dictionary = _resolve_dice_cfg(dice_cfg)
	var mod: int = charac_val + sk_val + bonus
	var chance_pct: int = compute_chance(mod, dc, cfg)
	var is_flaw: bool = sk_val < 0

	var sk_sign: String = "+" if sk_val >= 0 else "-"
	var sk_abs: int = abs(sk_val)
	var bonus_part: String = ""
	if bonus != 0:
		var b_sign: String = "+" if bonus > 0 else ""
		bonus_part = " (%s%d%s)" % [b_sign, bonus, (" " + bonus_label) if bonus_label != "" else ""]

	var mode: String = str(cfg.get("mode", "sum"))
	var dice_lbl: String = "2d6"
	if mode == "d100_under":
		dice_lbl = "1d100"
	elif mode == "pool":
		dice_lbl = "Pool d%d" % int(cfg.get("sides", 6))
	else:
		dice_lbl = "%dd%d" % [int(cfg.get("count", 2)), int(cfg.get("sides", 6))]
	var formula: String = "%s + %s %d %s %s %d%s vs DD %d" % [dice_lbl, charac_lbl, charac_val, sk_sign, sk_name, sk_abs, bonus_part, dc]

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

## Résout un jet selon dice_cfg (ou consomme forced_queue) et retourne le verdict complet.
static func resolve_roll(preview: Dictionary, forced_queue: Array, dice_cfg: Dictionary = {}) -> Dictionary:
	var cfg: Dictionary = _resolve_dice_cfg(dice_cfg)
	var res: Dictionary = preview.duplicate(true)
	var mode: String = str(cfg.get("mode", "sum"))
	var mod: int = int(res.get("mod", 0))
	var dc: int = int(res.get("dc", 10))
	var bril_margin: int = int(cfg.get("brilliant_margin", 3))

	var forced_arr: Array = []
	if not forced_queue.is_empty():
		var f_var: Variant = forced_queue[0]
		forced_queue.remove_at(0)
		if f_var is Array:
			forced_arr = f_var as Array
		elif f_var is int or f_var is float:
			forced_arr = [int(f_var)]

	var d1: int = 1
	var d2: int = 0
	var dice_sum: int = 0
	var total: int = 0
	var margin: int = 0
	var is_crit_fail: bool = false
	var is_crit_success: bool = false
	var success: bool = false
	var roll_dice_txt: String = ""

	if mode == "d100_under":
		d1 = clampi(int(forced_arr[0]), 1, 100) if not forced_arr.is_empty() else randi_range(1, 100)
		var target_pct: int = (dc + mod) if bool(cfg.get("direct_target", false)) else (int(cfg.get("base_target", 50)) + (mod - dc + 10) * int(cfg.get("step_pct", 5)))
		target_pct = clampi(target_pct, int(cfg.get("clamp_chance_min", 3)), int(cfg.get("clamp_chance_max", 97)))
		is_crit_success = d1 <= int(cfg.get("crit_success_max", 5))
		is_crit_fail = d1 >= int(cfg.get("crit_fail_min", 96))
		dice_sum = d1
		total = d1
		margin = target_pct - d1
		success = is_crit_success or (not is_crit_fail and d1 <= target_pct)
		roll_dice_txt = "%d%% (<= %d%%)" % [d1, target_pct]
	elif mode == "pool":
		var base_cnt: int = int(cfg.get("count", 3))
		var p_cnt: int = clampi(base_cnt + mod, 1, 16)
		var sides_p: int = maxi(2, int(cfg.get("sides", 6)))
		var hit_thr: int = clampi(int(cfg.get("hit_threshold", 5)), 2, sides_p)
		var needed: int = maxi(1, dc)
		var hits: int = 0
		var ones: int = 0
		var faces_str: Array[String] = []
		for pi in range(p_cnt):
			var fv: int = clampi(int(forced_arr[pi]), 1, sides_p) if pi < forced_arr.size() else randi_range(1, sides_p)
			if pi == 0:
				d1 = fv
			elif pi == 1:
				d2 = fv
			if fv >= hit_thr:
				hits += 1
			if fv == 1:
				ones += 1
			faces_str.append(str(fv))
		dice_sum = hits
		total = hits
		margin = hits - needed
		is_crit_fail = (hits == 0 and ones >= int(ceil(float(p_cnt) * 0.5)))
		is_crit_success = (hits >= needed + 2)
		success = hits >= needed
		roll_dice_txt = "[%s] (%d succès / %d)" % [",".join(faces_str), hits, needed]
	else:
		var count: int = clampi(int(cfg.get("count", 2)), 1, 8)
		var sides: int = clampi(int(cfg.get("sides", 6)), 2, 100)
		var rolls: Array[int] = []
		var r_strs: Array[String] = []
		for ri in range(count):
			var rv: int = clampi(int(forced_arr[ri]), 1, sides) if ri < forced_arr.size() else randi_range(1, sides)
			rolls.append(rv)
			r_strs.append(str(rv))
			dice_sum += rv
		d1 = rolls[0]
		d2 = rolls[1] if rolls.size() >= 2 else 0
		if count == 2 and sides == 6 and not cfg.has("crit_fail_max") and not cfg.has("crit_success_min"):
			is_crit_fail = (d1 == 1 and d2 == 1)
			is_crit_success = (d1 == 6 and d2 == 6)
		elif count == 1:
			is_crit_fail = d1 <= int(cfg.get("crit_fail_max", 1))
			is_crit_success = d1 >= int(cfg.get("crit_success_min", sides))
		else:
			is_crit_fail = dice_sum <= int(cfg.get("crit_fail_max", count))
			is_crit_success = dice_sum >= int(cfg.get("crit_success_min", count * sides))
		total = dice_sum + mod
		margin = total - dc
		success = is_crit_success or (not is_crit_fail and total >= dc)
		roll_dice_txt = "+".join(r_strs)

	var is_brilliant: bool = is_crit_success or (success and margin >= bril_margin)
	var is_flaw: bool = bool(res.get("is_flaw", false))
	var is_flaw_blunder: bool = (not success) and (is_crit_fail or is_flaw)

	var verdict_label: String = "RATÉ"
	if is_crit_success:
		verdict_label = "COUP D'ÉCLAT (CRITIQUE) !" if (str(cfg.get("mode", "sum")) != "sum" or int(cfg.get("count", 2)) != 2 or int(cfg.get("sides", 6)) != 6) else "COUP D'ÉCLAT (DOUBLE 6) !"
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
	var roll_summary: String = "%s 🎲 %s + %s %d (%s %s%s) = %d / DD %d → %s" % [
		cname, roll_dice_txt, charac_lbl, charac_val, sk_name, sk_str, b_str, total, dc, verdict_label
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
