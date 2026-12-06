## Machine virtuelle déclarative des briques d'effets tactiques JSON et formateur de logs de combat.
class_name CombatEffectVM
extends RefCounted

const EffectRegistryScript: GDScript = preload("res://scripts/systems/effect_registry.gd")

## Formate un gabarit de log de combat avec les variables contextuelles de la Frise.
static func format_combat_log(
	tpl: String,
	ctx: Dictionary,
	escalation_short: String,
	escape_progress: int,
	escape_req: int,
	interposition_absorb: int
) -> String:
	if tpl == "":
		return ""
	var s: String = tpl
	s = s.replace("{actor}", str(ctx.get("actor", "")))
	s = s.replace("{enemy}", str(ctx.get("enemy", "")))
	s = s.replace("{target}", str(ctx.get("target", "")))
	s = s.replace("{tool}", str(ctx.get("tool", "")))
	s = s.replace("{dmg}", str(ctx.get("dmg", 0)))
	s = s.replace("{push}", str(ctx.get("push", 0)))
	s = s.replace("{clock}", str(ctx.get("clock", 0)))
	s = s.replace("{clock_short}", escalation_short)
	s = s.replace("{escape}", str(escape_progress))
	s = s.replace("{escape_req}", str(escape_req))
	s = s.replace("{moral}", str(ctx.get("moral", 0)))
	s = s.replace("{absorb}", str(ctx.get("absorb", interposition_absorb)))
	s = s.replace("{cut_suffix}", str(ctx.get("cut_suffix", "")))
	s = s.replace("{from_tick}", str(ctx.get("from_tick", 0)))
	s = s.replace("{to_tick}", str(ctx.get("to_tick", 0)))
	return s

## Simule sans mutation les effets d'une liste de briques pour les aperçus HUD.
static func simulate_effects(effects_var: Variant, roll_bonus: int, scaled_active: bool) -> Dictionary:
	var res: Dictionary = {
		"resolve_delta": 0,
		"stat_target": "body",
		"push_delta": 0,
		"crs_delta": 0,
		"escape_delta": 0,
		"shield_delta": 0,
		"moral_delta": 0,
		"cuts_counter": false,
		"other_dmg": 0,
		"notoriete_delta": 0,
		"delays_crisis": false
	}
	if not (effects_var is Array):
		return res
	for eff_v in (effects_var as Array):
		if not (eff_v is Dictionary):
			continue
		var eff: Dictionary = eff_v as Dictionary
		var op: String = str(eff.get("op", ""))
		if bool(eff.get("only_if_brilliant", false)):
			continue
		if op == "damage_resolve" or op == "damage_stat":
			var d: int = int(eff.get("amount", 1))
			if roll_bonus > 0 and eff.has("bonus_if_roll_bonus"):
				d += int(eff.get("bonus_if_roll_bonus", 0))
			if scaled_active and eff.has("scaled_bonus"):
				d += int(eff.get("scaled_bonus", 0))
			var sc: String = str(eff.get("scope", "target"))
			if eff.has("stat"):
				res["stat_target"] = str(eff.get("stat", "body"))
			if sc == "target":
				res["resolve_delta"] = int(res["resolve_delta"]) - d
			else:
				res["other_dmg"] = int(res["other_dmg"]) + d
		elif op == "push_ticks":
			var p: int = int(eff.get("amount", 1))
			if scaled_active and eff.has("scaled_bonus"):
				p += int(eff.get("scaled_bonus", 0))
			res["push_delta"] = int(res["push_delta"]) + p
		elif op == "cut_counter":
			res["cuts_counter"] = true
		elif op == "modify_escalation_clock":
			var c: int = int(eff.get("amount", 0))
			if scaled_active and eff.has("scaled_bonus"):
				c += int(eff.get("scaled_bonus", 0))
			res["crs_delta"] = int(res["crs_delta"]) + c
		elif op == "advance_escape":
			res["escape_delta"] = int(res["escape_delta"]) + int(eff.get("amount", 1))
		elif op == "add_shield":
			res["shield_delta"] = int(res["shield_delta"]) + int(eff.get("amount", 1))
		elif op == "modify_moral" or op == "modify_stat":
			var m: int = int(eff.get("amount", 0))
			if scaled_active and eff.has("scaled_bonus"):
				m += int(eff.get("scaled_bonus", 0))
			if op == "modify_moral" and not eff.has("stat") and absi(m) >= 4:
				m = (1 if m > 0 else -1) * clampi(int(round(float(absi(m)) / 3.0)), 1, 3)
			res["moral_delta"] = int(res["moral_delta"]) + m
		elif op == "modify_resource":
			res["resource_delta"] = int(res.get("resource_delta", 0)) + int(eff.get("amount", 1))
		elif op == "delay_crises":
			res["delays_crisis"] = true
	return res

## Exécute une liste de briques d'effets déclaratifs sur l'instance TensionTimeline fournie.
static func execute_effects(tl: Node, effects_var: Variant, ctx: Dictionary) -> void:
	if not (effects_var is Array):
		return
	var is_bril: bool = bool(ctx.get("is_brilliant", false))
	var is_crit_s: bool = bool(ctx.get("is_crit_success", false))
	var roll_bonus: int = int(ctx.get("roll_bonus", 0))
	var scaled_active: bool = bool(ctx.get("scaled_active", false))
	var actor_id: String = str(ctx.get("actor_id", ""))
	var target_enemy: Dictionary = ctx.get("target_enemy", {}) as Dictionary if ctx.get("target_enemy", {}) is Dictionary else {}
	var source_enemy: Dictionary = ctx.get("source_enemy", {}) as Dictionary if ctx.get("source_enemy", {}) is Dictionary else {}
	var enemies_arr: Array = tl.get("enemies") as Array
	var crisis_q: Array = tl.get("crisis_queue") as Array

	for eff_v in (effects_var as Array):
		if not (eff_v is Dictionary):
			continue
		var eff: Dictionary = eff_v as Dictionary
		var op: String = str(eff.get("op", ""))

		if op == "damage_resolve" or op == "damage_stat":
			var base_d: int = int(eff.get("amount", 1))
			if roll_bonus > 0 and eff.has("bonus_if_roll_bonus"):
				base_d += int(eff.get("bonus_if_roll_bonus", 0))
			if is_bril and eff.has("brilliant_amount"):
				base_d = maxi(base_d, int(eff.get("brilliant_amount", base_d)))
			if is_crit_s and eff.has("crit_bonus"):
				base_d += int(eff.get("crit_bonus", 0))
			if scaled_active and eff.has("scaled_bonus"):
				base_d += int(eff.get("scaled_bonus", 0))
			var tgt_stat: String = str(eff.get("stat", "body"))
			var scope: String = str(eff.get("scope", "target"))
			if scope == "target":
				if not target_enemy.is_empty():
					tl.call("damage_enemy_stat", target_enemy, tgt_stat, base_d)
					ctx["dmg"] = base_d
			elif scope == "other_enemies":
				var main_eid: String = str(target_enemy.get("id", ""))
				for oe in enemies_arr:
					if str((oe as Dictionary).get("id", "")) != main_eid and not bool((oe as Dictionary).get("defeated", false)):
						tl.call("damage_enemy_stat", oe, tgt_stat, base_d)
			elif scope == "all_enemies":
				for ae in enemies_arr:
					if not bool((ae as Dictionary).get("defeated", false)):
						tl.call("damage_enemy_stat", ae, tgt_stat, base_d)

		elif op == "push_ticks":
			if bool(eff.get("only_if_brilliant", false)) and not is_bril:
				continue
			var push_c: int = int(eff.get("amount", 1))
			if is_crit_s and eff.has("crit_amount"):
				push_c = int(eff.get("crit_amount", push_c))
			if scaled_active and eff.has("scaled_bonus"):
				push_c += int(eff.get("scaled_bonus", 0))
			if not target_enemy.is_empty():
				var push_res: Variant = tl.call("apply_push_to_enemy", target_enemy, push_c, is_bril)
				var actual_p: int = int((push_res as Dictionary).get("applied", 0)) if push_res is Dictionary else int(push_res)
				ctx["push"] = actual_p

		elif op == "cut_counter":
			if bool(eff.get("only_if_brilliant", false)) and not (is_bril or is_crit_s):
				continue
			if not target_enemy.is_empty() and bool(target_enemy.get("counter_ready", false)):
				target_enemy["counter_ready"] = false
				ctx["cut_suffix"] = " + garde coupée !"

		elif op == "set_counter_ready":
			var val_cr: bool = bool(eff.get("value", true))
			if not source_enemy.is_empty():
				source_enemy["counter_ready"] = val_cr
			elif not target_enemy.is_empty():
				target_enemy["counter_ready"] = val_cr

		elif op == "modify_escalation_clock":
			if not bool(tl.call("is_escalation_enabled")):
				continue
			var c_amt: int = int(eff.get("amount", 0))
			if is_bril and eff.has("brilliant_amount"):
				c_amt = int(eff.get("brilliant_amount", c_amt))
			if scaled_active and eff.has("scaled_bonus"):
				c_amt += int(eff.get("scaled_bonus", 0))
			var cur_clk: int = int(tl.get("clock_ticks"))
			if eff.has("min_val"):
				tl.set("clock_ticks", maxi(int(eff.get("min_val", 0)), cur_clk + c_amt))
			else:
				tl.set("clock_ticks", cur_clk + c_amt)
			ctx["clock"] = c_amt

		elif op == "advance_escape":
			var e_amt: int = int(eff.get("amount", 1))
			tl.set("escape_progress", int(tl.get("escape_progress")) + e_amt)

		elif op == "add_shield":
			var sh_amt: int = int(eff.get("amount", 1))
			var raw_abs: int = int(ctx.get("absorb", int(eff.get("absorb", 2))))
			var abs_pow: int = clampi(int(round(float(raw_abs) / 3.0)), 1, 3) if raw_abs >= 4 else maxi(1, raw_abs)
			tl.set("_interposition_absorb", maxi(int(tl.get("_interposition_absorb")), abs_pow))
			tl.set("interposition_shield", int(tl.get("interposition_shield")) + sh_amt)

		elif op == "modify_moral" or op == "modify_stat":
			var m_amt: int = int(eff.get("amount", 0))
			if is_bril and eff.has("brilliant_amount"):
				m_amt = int(eff.get("brilliant_amount", m_amt))
			if scaled_active and eff.has("scaled_bonus"):
				m_amt += int(eff.get("scaled_bonus", 0))
			if op == "modify_moral" and not eff.has("stat") and absi(m_amt) >= 4:
				m_amt = (1 if m_amt > 0 else -1) * clampi(int(round(float(absi(m_amt)) / 3.0)), 1, 3)
			var stat_key: String = str(eff.get("stat", "wounded" if m_amt > 0 else "body"))
			var use_sh: bool = bool(eff.get("use_shield", m_amt < 0))
			var m_tgt: String = str(eff.get("target", "self"))
			var resolved_cid: String = actor_id
			if m_tgt == "all_allies" or m_tgt == "all":
				resolved_cid = "all"
			elif m_tgt == "ally_target":
				resolved_cid = str(ctx.get("ally_target_id", actor_id))
			elif m_tgt == "crisis_ally":
				resolved_cid = str(ctx.get("crisis_ally_id", actor_id))
			elif m_tgt == "target_ally":
				resolved_cid = str(ctx.get("enemy_target_ally_id", actor_id))
			elif m_tgt == "second_ally":
				resolved_cid = str(tl.call("_pick_secondary_present_ally_id", str(ctx.get("enemy_target_ally_id", ""))))
			if resolved_cid != "":
				tl.call("apply_ally_stat_hit", resolved_cid, stat_key, m_amt, use_sh)
				ctx["moral"] = m_amt

		elif op == "delay_crises":
			var d_amt: int = int(eff.get("amount", 1))
			var d_tgt: String = str(eff.get("target", "all"))
			if d_tgt == "all":
				tl.call("_delay_crises_by", d_amt)
			elif d_tgt == "ally_target":
				tl.call("_delay_crisis_for", str(ctx.get("ally_target_id", actor_id)), d_amt)
			else:
				tl.call("_delay_crisis_for", actor_id, d_amt)

		elif op == "cancel_crisis":
			var cr_cid: String = str(ctx.get("crisis_ally_id", ""))
			if cr_cid != "":
				for ci in range(crisis_q.size() - 1, -1, -1):
					if str((crisis_q[ci] as Dictionary).get("char_id", "")) == cr_cid:
						crisis_q.remove_at(ci)
				tl.call("_remove_pending_crisis", cr_cid)

		elif op == "advance_turn_counter":
			tl.set("turn_count", int(tl.get("turn_count")) + int(eff.get("amount", 1)))
			tl.call("_check_timed_events")

		elif op == "modify_resource":
			var res_id: String = str(eff.get("resource", "notoriete")).strip_edges()
			if res_id != "":
				GameState.modify_resource(res_id, int(eff.get("amount", 1)))

		elif op == "set_flag":
			var fl_n: String = str(eff.get("flag", ""))
			if fl_n != "":
				GameState.set_flag(fl_n, bool(eff.get("value", true)))

		else:
			EffectRegistryScript.execute_effect(eff, ctx)
