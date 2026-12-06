## Planificateur d'IA tactique PNJ piloté par rules/ai_profiles.json (et surcharges inline par ennemi).
class_name CombatAIPlanner
extends RefCounted

static func _get_act_cfg(actions_cfg: Dictionary, overrides: Dictionary, act_key: String, defaults: Dictionary) -> Dictionary:
	var out: Dictionary = defaults.duplicate(true)
	if actions_cfg.has(act_key) and actions_cfg[act_key] is Dictionary:
		var ac: Dictionary = actions_cfg[act_key] as Dictionary
		for k in ac.keys():
			out[k] = ac.get(k)
	if overrides.has(act_key) and overrides[act_key] is Dictionary:
		var ov: Dictionary = overrides[act_key] as Dictionary
		for ok in ov.keys():
			out[ok] = ov.get(ok)
	return out

## Sélectionne la meilleure action tactique ("fast_harass", "tactical_ranged", "heavy_charge", "heavy_melee") selon le profil d'IA et les caractéristiques effectives.
static func choose_enemy_action(
	enemy: Dictionary,
	dist: int,
	mp_e: int,
	can_ch_now: bool,
	e_mind: int,
	e_body: int,
	e_speed: int
) -> Dictionary:
	var prof_id: String = str(enemy.get("ai_profile", "default")).strip_edges()
	if prof_id == "":
		prof_id = "default"
	var prof: Dictionary = DataLoader.get_ai_profile(prof_id)
	var actions_v: Variant = prof.get("actions", {})
	var actions_cfg: Dictionary = actions_v as Dictionary if (actions_v is Dictionary) else {}
	var ov_v: Variant = enemy.get("ai_weights", {})
	var overrides: Dictionary = ov_v as Dictionary if (ov_v is Dictionary) else {}
	var last_act: String = str(enemy.get("last_ai_action", ""))

	var cfg_fast: Dictionary = _get_act_cfg(actions_cfg, overrides, "fast_harass", {
		"enabled": true, "stat_weight": 26, "base_bonus": 0, "close_range_max": 3, "close_bonus": 16, "repeat_penalty": 14, "tick_cost": 1
	})
	var cfg_tac: Dictionary = _get_act_cfg(actions_cfg, overrides, "tactical_ranged", {
		"enabled": true, "stat_weight": 27, "base_bonus": 0, "min_range": 2, "range_bonus": 16, "close_penalty": -6, "counter_bonus": 14, "repeat_penalty": 12, "tick_cost": 2
	})
	var cfg_ch: Dictionary = _get_act_cfg(actions_cfg, overrides, "heavy_charge", {
		"enabled": true, "stat_weight": 24, "speed_weight": 8, "base_bonus": 0, "opt_range_max": 4, "range_bonus": 12, "fragile_mind_penalty": 30, "repeat_penalty": 16, "tick_cost": 3
	})
	var cfg_heavy: Dictionary = _get_act_cfg(actions_cfg, overrides, "heavy_melee", {
		"enabled": true, "stat_weight": 27, "base_bonus": 0, "adjacent_bonus": 22, "reachable_bonus": 8, "far_penalty": -20, "repeat_penalty": 12, "tick_cost": 2
	})

	var sc_fast: int = -9999
	if bool(cfg_fast.get("enabled", true)):
		sc_fast = e_speed * int(cfg_fast.get("stat_weight", 26)) + int(cfg_fast.get("base_bonus", 0))
		if dist <= int(cfg_fast.get("close_range_max", 3)):
			sc_fast += int(cfg_fast.get("close_bonus", 16))
		if last_act == "fast_harass":
			sc_fast -= int(cfg_fast.get("repeat_penalty", 14))

	var sc_tac: int = -9999
	if bool(cfg_tac.get("enabled", true)):
		sc_tac = e_mind * int(cfg_tac.get("stat_weight", 27)) + int(cfg_tac.get("base_bonus", 0))
		sc_tac += int(cfg_tac.get("range_bonus", 16)) if dist >= int(cfg_tac.get("min_range", 2)) else int(cfg_tac.get("close_penalty", -6))
		if bool(enemy.get("has_counter_interrupt", false)) and not bool(enemy.get("counter_ready", false)):
			sc_tac += int(cfg_tac.get("counter_bonus", 14))
		if last_act == "tactical_ranged":
			sc_tac -= int(cfg_tac.get("repeat_penalty", 12))

	var sc_ch: int = -9999
	if can_ch_now and bool(cfg_ch.get("enabled", true)):
		sc_ch = e_body * int(cfg_ch.get("stat_weight", 24)) + e_speed * int(cfg_ch.get("speed_weight", 8)) + int(cfg_ch.get("base_bonus", 0))
		if dist <= int(cfg_ch.get("opt_range_max", 4)):
			sc_ch += int(cfg_ch.get("range_bonus", 12))
		if e_mind >= 4 and e_body <= 2:
			sc_ch -= int(cfg_ch.get("fragile_mind_penalty", 30))
		if last_act == "heavy_charge":
			sc_ch -= int(cfg_ch.get("repeat_penalty", 16))

	var sc_heavy: int = -9999
	if bool(cfg_heavy.get("enabled", true)):
		sc_heavy = e_body * int(cfg_heavy.get("stat_weight", 27)) + int(cfg_heavy.get("base_bonus", 0))
		if dist <= 1:
			sc_heavy += int(cfg_heavy.get("adjacent_bonus", 22))
		elif dist <= 1 + mp_e:
			sc_heavy += int(cfg_heavy.get("reachable_bonus", 8))
		else:
			sc_heavy += int(cfg_heavy.get("far_penalty", -20))
		if last_act == "heavy_melee":
			sc_heavy -= int(cfg_heavy.get("repeat_penalty", 12))

	var best_act: String = "fast_harass"
	var best_sc: int = sc_fast
	var best_cost: int = int(cfg_fast.get("tick_cost", 1))
	if sc_tac > best_sc:
		best_sc = sc_tac
		best_act = "tactical_ranged"
		best_cost = int(cfg_tac.get("tick_cost", 2))
	if sc_ch > best_sc:
		best_sc = sc_ch
		best_act = "heavy_charge"
		best_cost = int(cfg_ch.get("tick_cost", 3))
	if sc_heavy > best_sc:
		best_sc = sc_heavy
		best_act = "heavy_melee"
		best_cost = int(cfg_heavy.get("tick_cost", 2))

	return {
		"action": best_act,
		"score": best_sc,
		"tick_cost": maxi(1, best_cost)
	}
