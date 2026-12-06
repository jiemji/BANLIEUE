extends SceneTree

var _failed: int = 0
var _step: int = 0
var _main_node: Node = null

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		push_error("ASSERT FAILED: " + msg)
		print("FAIL: " + msg)
	else:
		print("OK: " + msg)

func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		return false
	if _step == 2:
		_run_unit_checks()
		var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
		_assert(main_packed != null, "main.tscn loads cleanly")
		if main_packed != null:
			_main_node = main_packed.instantiate()
			root.add_child(_main_node)
		return false
	if _step == 3:
		_run_ui_pre_new_game_checks()
		return false
	if _step == 4:
		_run_ui_checks()
		if _main_node != null:
			_main_node.queue_free()
		if _failed > 0:
			print("=== SMOKE TEST FAILED (%d errors) ===" % _failed)
			quit(1)
		else:
			print("=== SMOKE TEST PASSED (0 errors) ===")
			quit(0)
		return true
	return false

func _run_unit_checks() -> void:
	print("=== BANLIEUE SMOKE TEST START ===")
	var dl: Node = root.get_node_or_null("DataLoader")
	var sm: Node = root.get_node_or_null("SettingsManager")
	var gs: Node = root.get_node_or_null("GameState")
	var svm: Node = root.get_node_or_null("SaveManager")
	var ar: Node = root.get_node_or_null("AudioEngine")

	_assert(dl != null, "Autoload DataLoader present")
	_assert(sm != null, "Autoload SettingsManager present")
	_assert(gs != null, "Autoload GameState present")
	_assert(svm != null, "Autoload SaveManager present")
	_assert(ar != null, "Autoload AudioEngine present")
	if dl == null or sm == null or gs == null or svm == null:
		return

	var portraits_var: Variant = dl.get("player_portraits")
	var archetypes_var: Variant = dl.get("player_archetypes")
	var portraits: Array = portraits_var as Array if portraits_var is Array else []
	var archetypes: Array = archetypes_var as Array if archetypes_var is Array else []
	_assert(portraits.size() == 8, "8 player portraits loaded (got %d)" % portraits.size())
	_assert(archetypes.size() == 4, "4 player archetypes loaded (got %d)" % archetypes.size())

	var arch_checks: Dictionary = {
		"enfant_dalle": {"francs": 35, "faveurs": 0, "flag": "bg_dalle", "spec": "reflexe_rue"},
		"grande_gueule": {"francs": 25, "faveurs": 1, "flag": "bg_bourg", "spec": "moquerie"},
		"mains_noires": {"francs": 25, "faveurs": 0, "flag": "bg_atelier", "spec": "interposition"},
		"echappe_pavillons": {"francs": 40, "faveurs": 0, "flag": "bg_pavillons", "spec": "sang_froid"}
	}
	for aid_var in arch_checks.keys():
		var aid: String = str(aid_var)
		var exp_d: Dictionary = arch_checks[aid_var] as Dictionary
		gs.call("reset_new_slice", {
			"name": "Sam",
			"archetype_id": aid,
			"portrait_id": "player_03"
		})
		_assert(int(gs.call("get_resource", "francs", 0)) == int(exp_d["francs"]), "%s francs == %d" % [aid, int(exp_d["francs"])])
		_assert(int(gs.call("get_resource", "faveurs", 0)) == int(exp_d["faveurs"]), "%s faveurs == %d" % [aid, int(exp_d["faveurs"])])
		_assert(bool(gs.call("has_flag", str(exp_d["flag"]))), "%s flag %s set" % [aid, str(exp_d["flag"])])
		var ldef: Dictionary = dl.call("get_character", "leader") as Dictionary
		_assert(int(gs.call("get_gauge_max", "leader", "esprit")) >= 2 and int(gs.call("get_gauge_max", "leader", "corps")) >= 2, "%s C2 gauges initialized" % aid)
		_assert(int(gs.call("get_total_group_body")) >= 6, "%s get_total_group_body >= 6" % aid)
		_assert(str(ldef.get("name", "")) == "Sam", "%s leader name == Sam" % aid)
		_assert(str(ldef.get("specialty_id", "")) == str(exp_d["spec"]), "%s specialty == %s" % [aid, str(exp_d["spec"])])
		var lp_d: Dictionary = gs.get("leader_profile") as Dictionary
		_assert(str(lp_d.get("portrait_id", "")) == "player_03", "%s leader_profile portrait_id preserved" % aid)
		_assert(str(ldef.get("portrait", "")).ends_with("portraits/player_03.png"), "%s exact portrait player_03 active" % aid)
		var mod_tex: Texture2D = gs.call("get_character_pawn_texture", "leader") as Texture2D
		_assert(mod_tex != null and int(mod_tex.get_width()) == 256 and int(mod_tex.get_height()) == 526, "%s modular pawn texture assembled (256x526)" % aid)
		_assert(FileAccess.file_exists(ProjectSettings.globalize_path(str(dl.call("resolve_scenario_path", str(ldef.get("portrait", "")))))), "%s active portrait file exists on disk" % aid)

	# Test TensionTimeline sang_froid interruption
	var tl_script: GDScript = load("res://scripts/systems/tension_timeline.gd") as GDScript
	var tl: Node = tl_script.new()
	root.add_child(tl)
	gs.call("reset_new_slice", {
		"name": "Camille",
		"archetype_id": "echappe_pavillons",
		"portrait_id": "player_05"
	})
	tl.call("start_encounter", "encounter_gare_y")
	var allies_var: Variant = tl.get("allies")
	_assert(allies_var is Array and (allies_var as Array).size() >= 3, "Encounter initialized with squad")
	var cq: Array = tl.get("crisis_queue") as Array
	cq.append({"char_id": "karim", "ticks_left": 2, "label": "Test Crisis"})
	tl.set("crisis_queue", cq)
	gs.call("modify_charac_gauge", "karim", "esprit", -2)
	var pv_int_before: Dictionary = tl.call("preview_interruption", "karim") as Dictionary
	_assert(bool(pv_int_before.get("valid", false)) and bool(pv_int_before.get("counter_warning", false)), "preview_interruption surfaces counter_warning while ready")
	# Vérification Option A Frise-Cartes Unifiée : zéro doublon "crisis" et 3 jauges C2 sur chaque fiche
	var rail_cr_var: Variant = tl.call("get_ordered_rail_entries")
	var saw_karim_crisis: bool = false
	var saw_dup_crisis_kind: bool = false
	var saw_enemy_resolve: bool = false
	if rail_cr_var is Array:
		for rv in (rail_cr_var as Array):
			if rv is Dictionary:
				var rd: Dictionary = rv as Dictionary
				var rk: String = str(rd.get("kind", ""))
				if rk == "crisis":
					saw_dup_crisis_kind = true
				elif rk == "ally" and str(rd.get("id", "")) == "karim":
					var k_gs: Variant = rd.get("gauges_summary", [])
					saw_karim_crisis = bool(rd.get("in_crisis", false)) and (k_gs is Array and (k_gs as Array).size() == 3)
				elif rk == "enemy":
					var e_gs: Variant = rd.get("gauges_summary", [])
					saw_enemy_resolve = saw_enemy_resolve or (e_gs is Array and (e_gs as Array).size() == 3)
	_assert(not saw_dup_crisis_kind, "Unified rail removes separate duplicate crisis cards")
	_assert(saw_karim_crisis, "Unified rail folds crisis and 3 C2 gauges into Karim card")
	_assert(saw_enemy_resolve, "Unified rail carries 3 C2 gauges on enemy cards")
	var karim_before: int = int(gs.call("get_gauge_value", "karim", "esprit"))
	tl.call("trigger_interruption", "leader")
	var karim_after: int = int(gs.call("get_gauge_value", "karim", "esprit"))
	_assert((tl.get("crisis_queue") as Array).is_empty(), "sang_froid cleared crisis_queue")
	_assert(karim_after > karim_before, "sang_froid boosted karim esprit (%d -> %d)" % [karim_before, karim_after])

	# Test v0.4.0 : ciblage libre (2A), prévisualisation non destructive et pas-à-pas strict (3B)
	tl.call("select_target", "cousin_so")
	_assert(str(tl.get("selected_target_id")) == "cousin_so", "select_target picks cousin_so")
	tl.call("cycle_target")
	_assert(str(tl.get("selected_target_id")) == "so_veteran", "cycle_target advances to so_veteran")
	tl.call("select_target", "cousin_so")
	var pv_tchatche: Dictionary = tl.call("preview_player_action", "act_tchatche") as Dictionary
	_assert(bool(pv_tchatche.get("valid", false)) and str(pv_tchatche.get("target_id", "")) == "cousin_so", "preview_player_action valid on cousin_so")
	var pv_int: Dictionary = tl.call("preview_interruption", "karim") as Dictionary
	_assert(bool(pv_int.get("valid", false)) and not bool(pv_int.get("counter_warning", false)), "preview_interruption clears counter_warning once spent")
	var enemies_before: Array = tl.get("enemies") as Array
	var cousin_res_before: int = 0
	for eb in enemies_before:
		if str((eb as Dictionary).get("id", "")) == "cousin_so":
			cousin_res_before = int((eb as Dictionary).get("resolve", 0))
	_assert(cousin_res_before > 0, "preview did not mutate cousin_so resolve")
	gs.call("enqueue_forced_roll", 4, 4)
	tl.call("execute_player_action", "act_tchatche")
	var cousin_res_after: int = cousin_res_before
	for ea in (tl.get("enemies") as Array):
		if str((ea as Dictionary).get("id", "")) == "cousin_so":
			cousin_res_after = int((ea as Dictionary).get("resolve", 0))
	_assert(cousin_res_after < cousin_res_before, "act_tchatche damaged selected target cousin_so (%d -> %d)" % [cousin_res_before, cousin_res_after])
	_assert(bool(tl.get("awaiting_step")), "execute_player_action enters awaiting_step (strict 3B)")
	var steps_guard: int = 0
	while bool(tl.get("active")) and bool(tl.get("awaiting_step")) and steps_guard < 16:
		tl.call("step_next_beat")
		steps_guard += 1
	_assert(steps_guard > 0 and steps_guard < 16, "step_next_beat resolved pending beats (%d steps)" % steps_guard)
	tl.queue_free()

	# Test v0.5.1 : Jets de rue (2d6 + Carac + Comp), Failles & Actions d'équipement actives (Dialogues + Frise)
	_assert(int(gs.call("compute_street_roll_chance", 4, 11)) == 58, "compute_street_roll_chance(4, 11) == 58%")
	_assert(int(gs.call("compute_street_roll_chance", 20, 5)) == 97, "compute_street_roll_chance caps at 97% (double 1 crit fail)")
	_assert(int(gs.call("compute_street_roll_chance", -10, 20)) == 3, "compute_street_roll_chance floors at 3% (double 6 crit win)")

	var dr_script: Script = load("res://scripts/systems/dialogue_runner.gd") as Script
	var dr: Node = dr_script.new() as Node
	root.add_child(dr)
	var dr_cap: Dictionary = {"choices": [], "node": {}}
	dr.node_updated.connect(func(_did: String, nd: Dictionary, chs: Array) -> void:
		dr_cap["node"] = nd
		dr_cap["choices"] = chs
	)

	gs.call("reset_new_slice", {"name": "Alex", "archetype_id": "echappe_pavillons", "portrait_id": "player_05"})
	dr.call("start_dialogue", "box_garage_radio")
	var lc1: Array = dr_cap.get("choices", []) as Array
	_assert(not lc1.is_empty() and not bool((lc1[0] as Dictionary).get("_enabled", true)), "require_action locks cassettes_tdk option while in stash")
	_assert(bool(gs.call("equip_item", "leader", "cassettes_tdk")), "Equipping cassettes_tdk to leader succeeds")
	dr.call("start_dialogue", "box_garage_radio")
	var lc2: Array = dr_cap.get("choices", []) as Array
	_assert(not lc2.is_empty() and bool((lc2[0] as Dictionary).get("_enabled", false)), "require_action unlocks box_garage_radio option after equipping")

	dr.call("start_dialogue", "tour_b_concierge")
	var lc3: Array = dr_cap.get("choices", []) as Array
	_assert(lc3.size() >= 4 and (lc3[3] as Dictionary).has("_roll_preview"), "Dialogue choice carries _roll_preview metadata")
	gs.call("enqueue_forced_roll", 5, 5)
	dr.call("pick_choice", 3)
	_assert(str(dr.get("current_dialogue_id")) == "tour_b_bluff_ok", "Skill check success transitions to tour_b_bluff_ok")
	var nd_ok: Dictionary = dr_cap.get("node", {}) as Dictionary
	_assert(nd_ok.has("_last_roll") and bool((nd_ok.get("_last_roll", {}) as Dictionary).get("success", false)), "Next node receives _last_roll verdict")
	_assert(bool(gs.call("has_flag", "tour_b_done")) and bool(gs.call("has_item_in_active_group_or_stash", "cle_chaufferies")), "tour_b bluff success grants cle_chaufferies")

	gs.call("reset_new_slice", {"name": "Alex", "archetype_id": "mains_noires", "portrait_id": "player_01"})
	var not_before_bluff: int = int(gs.call("get_resource", "notoriete", 0))
	var leader_mor_before: int = int(gs.call("get_gauge_value", "leader", "esprit"))
	dr.call("start_dialogue", "tour_b_concierge")
	gs.call("enqueue_forced_roll", 1, 2)
	dr.call("pick_choice", 3)
	_assert(str(dr.get("current_dialogue_id")) == "tour_b_bluff_fail", "Skill check failure transitions to tour_b_bluff_fail")
	_assert(int(gs.call("get_resource", "notoriete", 0)) > not_before_bluff, "Failed bluff increases notoriete")
	_assert(int(gs.call("get_gauge_value", "leader", "esprit")) < leader_mor_before, "Flaw fail on mains_noires tchatche penalizes leader esprit")
	dr.queue_free()

	gs.call("reset_new_slice", {"name": "Val", "archetype_id": "echappe_pavillons", "portrait_id": "player_05"})
	var tl2: Node = tl_script.new() as Node
	root.add_child(tl2)
	tl2.call("start_encounter", "encounter_gare_y")
	var avail_acts: Variant = tl2.call("get_available_actions_for_actor")
	var has_pass_mjc: bool = false
	if avail_acts is Array:
		for aa in (avail_acts as Array):
			if aa is Dictionary and str((aa as Dictionary).get("id", "")) == "act_equip_pass_mjc":
				has_pass_mjc = true
	_assert(has_pass_mjc, "echappe_pavillons exposes act_equip_pass_mjc on actor turn")
	tl2.call("select_target", "so_veteran")
	var pv_tchatche_vet: Dictionary = tl2.call("preview_player_action", "act_tchatche") as Dictionary
	_assert(int(pv_tchatche_vet.get("chance_pct", 0)) > 0 and str(pv_tchatche_vet.get("roll_formula", "")) != "" and int(pv_tchatche_vet.get("dc", 0)) == 12, "preview_player_action returns chance_pct, roll_formula and dc 12")
	gs.call("enqueue_forced_roll", 5, 5)
	tl2.call("execute_player_action", "act_equip_pass_mjc")
	var vet_counter_after: bool = true
	var vet_res_after_mjc: int = 99
	var vet_res_max_mjc: int = 99
	for e_v in (tl2.get("enemies") as Array):
		if str((e_v as Dictionary).get("id", "")) == "so_veteran":
			vet_counter_after = bool((e_v as Dictionary).get("counter_ready", true))
			vet_res_after_mjc = int((e_v as Dictionary).get("resolve", 99))
			vet_res_max_mjc = int((e_v as Dictionary).get("resolve_max", 99))
	_assert(not vet_counter_after and vet_res_after_mjc < vet_res_max_mjc, "act_equip_pass_mjc neutralized so_veteran counter_ready and damaged gauges")
	var used_map: Dictionary = tl2.get("_used_equip_actions") as Dictionary
	_assert(bool(used_map.get("leader:act_equip_pass_mjc", false)), "act_equip_pass_mjc marked as used for leader")

	var turn_guard: int = 0
	while bool(tl2.get("active")) and turn_guard < 28:
		if bool(tl2.call("is_charge_window_active")):
			tl2.call("resolve_pending_enemy_charge")
		elif bool(tl2.get("awaiting_step")):
			tl2.call("step_next_beat")
		else:
			var act_d: Dictionary = tl2.call("get_acting_ally") as Dictionary
			if str(act_d.get("char_id", "")) == "nadia":
				break
			gs.call("enqueue_forced_roll", 4, 4)
			tl2.call("execute_player_action", "act_repli")
		turn_guard += 1
	var act_nadia: Dictionary = tl2.call("get_acting_ally") as Dictionary
	_assert(str(act_nadia.get("char_id", "")) == "nadia", "Advanced timeline cleanly to Nadia's turn (%d steps)" % turn_guard)
	tl2.call("select_target", "so_veteran")
	var pv_nadia_press: Dictionary = tl2.call("preview_player_action", "act_pression") as Dictionary
	_assert(bool(pv_nadia_press.get("is_flaw", false)), "Nadia preview on act_pression surfaces is_flaw warning (-2 baston_pression)")
	_assert(not bool(pv_nadia_press.get("valid", true)) and bool(pv_nadia_press.get("out_of_range", false)), "Nadia act_pression blocked by distance before closing to melee range")
	var vet_pos_n: Vector2i = tl2.call("get_entity_grid_pos", "enemy", "so_veteran") as Vector2i
	var adj_nadia: Vector2i = tl2.call("find_closest_adjacent_cell", int((act_nadia as Dictionary).get("grid_x", 1)), int((act_nadia as Dictionary).get("grid_y", 6)), vet_pos_n.x, vet_pos_n.y, "ally", "nadia") as Vector2i
	var allies_tl2: Array = tl2.get("allies") as Array
	for ai_n in range(allies_tl2.size()):
		if str((allies_tl2[ai_n] as Dictionary).get("char_id", "")) == "nadia":
			var nd_copy: Dictionary = allies_tl2[ai_n] as Dictionary
			nd_copy["grid_x"] = adj_nadia.x
			nd_copy["grid_y"] = adj_nadia.y
			allies_tl2[ai_n] = nd_copy
	var vet_res_pre_fail: int = 0
	for e_v2 in (tl2.get("enemies") as Array):
		if str((e_v2 as Dictionary).get("id", "")) == "so_veteran":
			vet_res_pre_fail = int((e_v2 as Dictionary).get("resolve", 0))
	var nadia_mor_pre: int = int(gs.call("get_gauge_value", "nadia", "esprit"))
	gs.call("enqueue_forced_roll", 1, 2)
	tl2.call("execute_player_action", "act_pression")
	var vet_res_post_fail: int = 0
	for e_v3 in (tl2.get("enemies") as Array):
		if str((e_v3 as Dictionary).get("id", "")) == "so_veteran":
			vet_res_post_fail = int((e_v3 as Dictionary).get("resolve", 0))
	var nadia_mor_post: int = int(gs.call("get_gauge_value", "nadia", "esprit"))
	_assert(vet_res_post_fail == vet_res_pre_fail and nadia_mor_post < nadia_mor_pre, "Nadia flaw blunder dealt 0 damage and penalized esprit (%d -> %d)" % [nadia_mor_pre, nadia_mor_post])

	gs.call("clear_forced_rolls")
	tl2.queue_free()

	# Test v0.8.0 : Déplacement grille, Portées (1c / 2-4c / 2-6c sur outil), Charge symétrique Assommé (-2 rangs) & Fenêtre 10s
	gs.call("reset_new_slice", {"name": "Alex", "archetype_id": "enfant_dalle", "portrait_id": "player_01"})
	var tl3: Node = tl_script.new() as Node
	root.add_child(tl3)
	tl3.call("start_encounter", "encounter_gare_y")
	var reach_init: Dictionary = tl3.call("get_reachable_cells_for_active_ally") as Dictionary
	_assert(reach_init.has("5,4") and not reach_init.has("3,6") and not reach_init.has("2,4"), "BFS reachable cells includes (5,4) and excludes occupied (3,6) and blocking cover (2,4)")
	var ext_far: Dictionary = tl3.call("trigger_combat_interactable", "prop_extincteur_quai") as Dictionary
	_assert(not bool(ext_far.get("executed", true)), "prop_extincteur_quai blocked while out of range (dist > 2)")
	_assert(bool(tl3.call("move_active_ally_to", 5, 4)), "move_active_ally_to moves leader from (5,6) to (5,4)")
	var cov_lead: Dictionary = tl3.call("get_entity_cover_info", "ally", "leader") as Dictionary
	_assert(bool(cov_lead.get("in_cover", false)) and str(cov_lead.get("label", "")) == "Banquette quai", "Banquette quai on (5,4) grants cover to leader")
	var mor_cov_pre: int = int(gs.call("get_gauge_value", "leader", "esprit"))
	tl3.call("apply_ally_stat_hit", "leader", "esprit", -2, true)
	var mor_cov_post: int = int(gs.call("get_gauge_value", "leader", "esprit"))
	_assert(mor_cov_post == mor_cov_pre - 1, "Cover Banquette quai absorbs 1 C2 damage (-2 -> -1, %d -> %d)" % [mor_cov_pre, mor_cov_post])
	var dist_cousin_2: int = int(tl3.call("get_distance_between", "ally", "leader", "enemy", "cousin_so"))
	_assert(dist_cousin_2 == 2, "Distance leader(5,4) -> cousin_so(4,2) == 2 (got %d)" % dist_cousin_2)
	tl3.call("select_target", "cousin_so")
	var pv_cac_d2: Dictionary = tl3.call("preview_player_action", "act_pression") as Dictionary
	var pv_lancer_d2: Dictionary = tl3.call("preview_player_action", "act_lancer") as Dictionary
	var pv_tir_notool: Dictionary = tl3.call("preview_player_action", "act_tir") as Dictionary
	var pv_charge_d2: Dictionary = tl3.call("preview_player_action", "act_charge") as Dictionary
	_assert(not bool(pv_cac_d2.get("valid", true)) and bool(pv_lancer_d2.get("valid", false)), "At dist 2: CàC(1c) locked while Lancer(2-4c) valid")
	_assert(not bool(pv_tir_notool.get("valid", true)) and not bool(pv_tir_notool.get("has_ranged_tool", true)), "Option 2B: Tir(2-6c) locked for leader without ranged tool")
	_assert(bool(pv_charge_d2.get("valid", false)) and (pv_charge_d2.get("landing_cell", Vector2i(-1, -1)) as Vector2i) == Vector2i(5, 3), "Charge(2-5c) previews closest adjacent landing cell (5,3)")
	var prof_karim_rng: Dictionary = gs.call("get_ranged_combat_profile", "karim") as Dictionary
	_assert(bool(prof_karim_rng.get("has_ranged", false)) and str(prof_karim_rng.get("item_id", "")) == "lance_pierre", "Karim starts equipped with lance_pierre enabling Tir")
	_assert(bool(gs.call("equip_item", "leader", "petards_mammouth")), "Equipping petards_mammouth from box_stash succeeds")
	var pv_tir_equipped: Dictionary = tl3.call("preview_player_action", "act_tir") as Dictionary
	_assert(bool(pv_tir_equipped.get("valid", false)), "Option 2B: Equipping petards_mammouth unlocks Tir(2-6c) for leader")
	_assert(bool(tl3.call("move_active_ally_to", 5, 3)), "Leader uses remaining 1 PM to close to (5,3) adjacent to cousin_so(4,2)")
	var pv_cac_d1: Dictionary = tl3.call("preview_player_action", "act_pression") as Dictionary
	var pv_lancer_d1: Dictionary = tl3.call("preview_player_action", "act_lancer") as Dictionary
	_assert(bool(pv_cac_d1.get("valid", false)) and not bool(pv_lancer_d1.get("valid", true)), "At dist 1: CàC(1c) valid while Lancer(2-4c) out of min range")
	tl3.queue_free()

	# Test Interactif de décor en combat (Karim proche de prop_extincteur_quai (1,5) dès le tour 1)
	gs.call("reset_new_slice", {"name": "Alex", "archetype_id": "enfant_dalle", "portrait_id": "player_01"})
	var tl3_int: Node = tl_script.new() as Node
	root.add_child(tl3_int)
	tl3_int.call("start_encounter", "encounter_gare_y")
	tl3_int.call("execute_player_action", "act_wait")
	var k_guard: int = 0
	while bool(tl3_int.get("active")) and k_guard < 8:
		if bool(tl3_int.call("is_charge_window_active")):
			tl3_int.call("resolve_pending_enemy_charge")
		elif bool(tl3_int.get("awaiting_step")):
			tl3_int.call("step_next_beat")
		else:
			var ka_chk: Dictionary = tl3_int.call("get_acting_ally") as Dictionary
			if str(ka_chk.get("char_id", "")) == "karim":
				break
			tl3_int.call("execute_player_action", "act_wait")
		k_guard += 1
	var karim_act: Dictionary = tl3_int.call("get_acting_ally") as Dictionary
	_assert(str(karim_act.get("char_id", "")) == "karim", "Karim takes turn next to prop_extincteur_quai (1,5)")
	var crs_pre_int: int = int(tl3_int.get("clock_ticks"))
	gs.call("enqueue_forced_roll", 5, 5)
	var ext_res: Dictionary = tl3_int.call("trigger_combat_interactable", "prop_extincteur_quai") as Dictionary
	_assert(bool(ext_res.get("executed", false)) and bool(ext_res.get("success", false)), "prop_extincteur_quai triggered cleanly by Karim")
	_assert(int(tl3_int.get("clock_ticks")) == crs_pre_int + 1, "prop_extincteur_quai boosted clock (+1 cran)")
	var ext_again: Dictionary = tl3_int.call("get_combat_interactable_at", 1, 5) as Dictionary
	_assert(ext_again.is_empty(), "one_shot prop_extincteur_quai marked as used")
	gs.call("clear_forced_rolls")
	tl3_int.queue_free()

	# Test Charge PJ interceptee par PNJ -> Assomme + perte de 2 rangs (+4 crans total)
	gs.call("reset_new_slice", {"name": "Alex", "archetype_id": "mains_noires", "portrait_id": "player_01"})
	var tl4: Node = tl_script.new() as Node
	root.add_child(tl4)
	tl4.call("start_encounter", "encounter_gare_y")
	tl4.call("select_target", "so_veteran")
	var pv_ch_vet: Dictionary = tl4.call("preview_player_action", "act_charge") as Dictionary
	_assert(bool(pv_ch_vet.get("counter_warning", false)), "Previewing Charge onto so_veteran surfaces interception warning")
	gs.call("enqueue_forced_roll", 6, 5)
	tl4.call("execute_player_action", "act_charge")
	var lead_sheet_stun: Dictionary = tl4.call("get_entity_sheet_data", "ally", "leader") as Dictionary
	var vet_sheet_after_int: Dictionary = tl4.call("get_entity_sheet_data", "enemy", "so_veteran") as Dictionary
	_assert(bool(lead_sheet_stun.get("stunned", false)) and int(lead_sheet_stun.get("next_tick", 0)) == 5, "Intercepted PJ Charge (+3c) leaves leader stunned and pushed back +2 ranks (next_tick=5)")
	_assert(int(lead_sheet_stun.get("grid_y", 0)) == 6 and int(vet_sheet_after_int.get("resolve", 0)) == int(vet_sheet_after_int.get("resolve_max", -1)), "Intercepted PJ stops short and deals 0 damage")
	tl4.queue_free()

	# Test Charge PJ reussie + Charge PNJ 10s interceptee par PJ + expiration 10s
	gs.call("reset_new_slice", {"name": "Alex", "archetype_id": "mains_noires", "portrait_id": "player_01"})
	var tl5: Node = tl_script.new() as Node
	root.add_child(tl5)
	tl5.call("start_encounter", "encounter_gare_y")
	tl5.call("select_target", "cousin_so")
	gs.call("enqueue_forced_roll", 5, 5)
	tl5.call("execute_player_action", "act_charge")
	var lead_sheet_landed: Dictionary = tl5.call("get_entity_sheet_data", "ally", "leader") as Dictionary
	var cousin_after_ch: Dictionary = tl5.call("get_entity_sheet_data", "enemy", "cousin_so") as Dictionary
	_assert(not bool(lead_sheet_landed.get("stunned", true)) and int(lead_sheet_landed.get("grid_y", 0)) == 3 and int(cousin_after_ch.get("resolve", 99)) < int(cousin_after_ch.get("resolve_max", 0)), "Unintercepted PJ Charge jumps to (5,3) and hits cousin_so")

	var guard_cw: int = 0
	while bool(tl5.get("active")) and not bool(tl5.call("is_charge_window_active")) and guard_cw < 16:
		if bool(tl5.get("awaiting_step")):
			tl5.call("step_next_beat")
		else:
			break
		guard_cw += 1
	_assert(bool(tl5.call("is_charge_window_active")), "Enemy turn triggers 10s PNJ Charge interception window (%d beats)" % guard_cw)
	var cw_before_t: float = float((tl5.get("pending_enemy_charge") as Dictionary).get("time_left", 0.0))
	tl5.call("_process", 1.5)
	var cw_after_t: float = float((tl5.get("pending_enemy_charge") as Dictionary).get("time_left", 0.0))
	_assert(cw_after_t < cw_before_t and cw_after_t > 8.0, "10s Charge countdown ticks down cleanly (%.2f -> %.2f)" % [cw_before_t, cw_after_t])
	var cands_cw: Array = tl5.call("get_charge_interceptor_candidates") as Array
	_assert(cands_cw.size() >= 2, "Multiple PJ interceptors ready during 10s Charge window (count=%d)" % cands_cw.size())
	gs.call("enqueue_forced_roll", 6, 5)
	var int_res: Dictionary = tl5.call("trigger_charge_interception", "karim") as Dictionary
	var skin_after_int: Dictionary = tl5.call("get_entity_sheet_data", "enemy", "skin_nerveux") as Dictionary
	_assert(bool(int_res.get("success", false)) and not bool(tl5.call("is_charge_window_active")), "PJ Charge Interception closes window cleanly")
	_assert(bool(skin_after_int.get("stunned", false)) and int(skin_after_int.get("next_tick", 0)) == 4 and int(skin_after_int.get("grid_y", 0)) == 2, "Intercepted PNJ is stunned, halted at gy=2, and loses 2 ranks (next_tick=4)")

	# Expiration 10s sur seconde charge PNJ (cousin_so)
	var guard_cw2: int = 0
	while bool(tl5.get("active")) and not bool(tl5.call("is_charge_window_active")) and guard_cw2 < 24:
		if bool(tl5.get("awaiting_step")):
			tl5.call("step_next_beat")
		else:
			gs.call("enqueue_forced_roll", 4, 4)
			tl5.call("execute_player_action", "act_repli")
		guard_cw2 += 1
	_assert(bool(tl5.call("is_charge_window_active")), "Second PNJ Charge window opened (%d beats)" % guard_cw2)
	var cw2_d: Dictionary = (tl5.get("pending_enemy_charge") as Dictionary).duplicate(true)
	var cw2_eid: String = str(cw2_d.get("enemy_id", ""))
	var cw2_tgt: String = str(cw2_d.get("target_ally_id", "leader"))
	var cw2_to_x: int = int(cw2_d.get("to_x", 5))
	var cw2_to_y: int = int(cw2_d.get("to_y", 5))
	var mor_pre_exp: int = int(gs.call("get_gauge_value", cw2_tgt, "corps"))
	tl5.call("_process", 10.5)
	_assert(not bool(tl5.call("is_charge_window_active")), "10s countdown expiry automatically resolves PNJ Charge")
	var cw2_en_post: Dictionary = tl5.call("get_entity_sheet_data", "enemy", cw2_eid) as Dictionary
	var mor_post_exp: int = int(gs.call("get_gauge_value", cw2_tgt, "corps"))
	_assert(int(cw2_en_post.get("grid_x", 0)) == cw2_to_x and int(cw2_en_post.get("grid_y", 0)) == cw2_to_y and mor_post_exp < mor_pre_exp, "Expired PNJ Charge moves %s to landing (%d,%d) and hits %s corps (%d -> %d)" % [cw2_eid, int(cw2_en_post.get("grid_x", 0)), int(cw2_en_post.get("grid_y", 0)), cw2_tgt, mor_pre_exp, mor_post_exp])
	gs.call("clear_forced_rolls")
	tl5.queue_free()

	# Test SettingsManager persistence
	sm.call("set_grain_level", "light")
	sm.call("set_dialogue_font_scale", "large")
	sm.call("set_muted", true)
	sm.call("set_radio_ambience", false)
	sm.call("load_settings")
	_assert(str(sm.get("grain_level")) == "light", "Settings grain_level persisted")
	_assert(int(sm.call("get_dialogue_font_size")) == 17, "Settings dialogue_font_scale persisted")
	_assert(bool(sm.get("muted")) == true, "Settings muted persisted")
	_assert(bool(sm.get("radio_ambience")) == false, "Settings radio_ambience persisted")
	sm.call("reset_defaults")

	# Test SaveManager save / meta / mutate / load / delete (3 manual slots, 0 auto-save)
	for s_i in range(1, 4):
		if bool(svm.call("slot_exists", s_i)):
			svm.call("delete_slot", s_i)
	_assert(not bool(svm.call("has_any_save")), "Clean save directory starts empty")

	gs.call("reset_new_slice", {
		"name": "Noa",
		"archetype_id": "grande_gueule",
		"portrait_id": "player_02"
	})
	gs.call("set_resource", "francs", 77)
	gs.call("set_flag", "smoke_flag", true)
	gs.call("set_phase", "night")
	gs.set("has_active_session", true)
	_assert(bool(svm.call("save_slot", 1)), "SaveManager saved slot 1")
	_assert(bool(svm.call("slot_exists", 1)), "Slot 1 file exists")
	var meta: Dictionary = svm.call("read_slot_meta", 1) as Dictionary
	_assert(str(meta.get("leader_name", "")) == "Noa", "Slot 1 meta leader_name == Noa")
	_assert(str(meta.get("archetype_title", "")) == "La Grande Gueule du Bourg", "Slot 1 meta archetype_title matches")
	_assert(str(meta.get("phase", "")) == "night", "Slot 1 meta phase == night")
	_assert(str(meta.get("primary_resource_summary", "")) == "77 F", "Slot 1 meta primary_resource_summary == 77 F")

	gs.call("reset_new_slice", {
		"name": "Autre",
		"archetype_id": "enfant_dalle",
		"portrait_id": "player_06"
	})
	_assert(int(gs.call("get_resource", "francs", 0)) == 35, "Mutated state has different francs")

	_assert(bool(svm.call("load_slot", 1)), "SaveManager loaded slot 1")
	_assert(int(gs.call("get_resource", "francs", 0)) == 77, "Loaded state restored francs == 77")
	_assert(str(gs.get("phase")) == "night", "Loaded state restored phase == night")
	_assert(bool(gs.call("has_flag", "smoke_flag")), "Loaded state restored smoke_flag")
	_assert(str((dl.call("get_character", "leader") as Dictionary).get("name", "")) == "Noa", "Loaded state restored leader name Noa")
	_assert(str((gs.get("leader_profile") as Dictionary).get("portrait_id", "")) == "player_02", "Loaded state restored portrait_id player_02")
	_assert(FileAccess.file_exists(ProjectSettings.globalize_path(str(dl.call("resolve_scenario_path", str((dl.call("get_character", "leader") as Dictionary).get("portrait", "")))))), "Loaded state active portrait exists on disk")

	# Test Option D + Option B (11 chars incl. Manu, Zoé, Cousin S.O. & Skin du Bourg ; 11 intérieurs + Aulnay jouable)
	var chars_dict: Dictionary = dl.get("characters") as Dictionary
	_assert(chars_dict.size() == 11, "11 characters loaded including Cousin SO & Skin du Bourg (got %d)" % chars_dict.size())
	for extra_cid in ["manu", "zoe", "concierge", "so_agent", "cousin_so", "skin_nerveux"]:
		var ec: Dictionary = dl.call("get_character", extra_cid) as Dictionary
		_assert(not ec.is_empty(), "Character %s present" % extra_cid)
		_assert(FileAccess.file_exists(ProjectSettings.globalize_path(str(dl.call("resolve_scenario_path", str(ec.get("portrait", "")))))), "%s portrait exists on disk" % extra_cid)
		var ec_tex: Texture2D = gs.call("get_character_pawn_texture", extra_cid) as Texture2D
		_assert(ec_tex != null and int(ec_tex.get_width()) == 256 and int(ec_tex.get_height()) == 526, "%s modular 3-part texture assembled (256x526)" % extra_cid)

	var tour_b_def: Dictionary = dl.call("get_location", "tour_b") as Dictionary
	var tb_npcs: Variant = tour_b_def.get("npcs", [])
	_assert(tb_npcs is Array and not (tb_npcs as Array).is_empty(), "tour_b declares concierge NPC on grid")

	gs.call("recruit_member", "ludo")
	gs.call("recruit_member", "manu")
	gs.call("recruit_member", "zoe")
	var sq_members: Array = gs.get("squad_members") as Array
	_assert(sq_members.size() == 6, "Squad expands to 6 members seamlessly (got %d)" % sq_members.size())

	for occ_lid in ["box_garage", "galaxian", "ruelle_relais", "tour_b", "chez_bebert", "gare_rer_y", "garage_bananes", "squat_kepons", "lisiere_poudrerie", "casemate_poudrerie"]:
		var ldef: Dictionary = dl.call("get_location", occ_lid) as Dictionary
		var occ_arr: Variant = ldef.get("occluders", [])
		_assert(occ_arr is Array and not (occ_arr as Array).is_empty(), "%s has calibrated occluders" % occ_lid)
		_assert(str(ldef.get("render_mode", "")) == "backdrop", "%s is in backdrop mode" % occ_lid)

	var locs_dict: Dictionary = dl.get("locations") as Dictionary
	_assert(locs_dict.size() == 11, "11 interiors loaded in DataLoader (10 Cradon + 1 Aulnay, got %d)" % locs_dict.size())
	var cradon: Dictionary = dl.call("get_city", "cradon_les_gonesse") as Dictionary
	var cradon_sectors: Variant = cradon.get("sectors", [])
	var cradon_children: Variant = cradon.get("children", [])
	_assert(cradon_sectors is Array and (cradon_sectors as Array).size() == 5, "Cradon has 5 sectors")
	_assert(cradon_children is Array and (cradon_children as Array).size() == 10, "Cradon has 10 clickable locations")
	var aulnay_city_d: Dictionary = dl.call("get_city", "aulnay") as Dictionary
	_assert(not aulnay_city_d.is_empty() and str(aulnay_city_d.get("backdrop", "")).ends_with("maps/map_aulnay.png"), "Neighboring 93 commune Aulnay-sous-Bois loaded with map_aulnay.png")
	_assert(FileAccess.file_exists(ProjectSettings.globalize_path(str(dl.call("resolve_scenario_path", str(aulnay_city_d.get("backdrop", "")))))), "map_aulnay.png exists on disk")
	var piquet_def: Dictionary = dl.call("get_location", "piquet_aulnay") as Dictionary
	_assert(not piquet_def.is_empty() and str(piquet_def.get("render_mode", "")) == "modular", "piquet_aulnay modular N4 interior loaded")

	# Test v0.5.0 + Option B : Fiches PJ, 49 équipements modulaires & combat_action inline (imper_vigile -> act_equip_bluff_ronde)
	var sk_cat_var: Variant = dl.get("skills_catalog")
	var eq_cat_var: Variant = dl.get("equipment_catalog")
	_assert(sk_cat_var is Array and (sk_cat_var as Array).size() == 10, "10 skills loaded from equipment.json")
	_assert(eq_cat_var is Dictionary and (eq_cat_var as Dictionary).size() >= 49, "Expanded Option B equipment catalog loaded (got %d)" % (eq_cat_var as Dictionary).size())
	var all_cacts: Dictionary = dl.get("combat_actions_by_id") as Dictionary
	var inline_act_def: Dictionary = all_cacts.get("act_equip_bluff_ronde", {}) as Dictionary
	_assert(not inline_act_def.is_empty() and str(inline_act_def.get("short_label", "")) == "Bluff de Ronde", "Inline equipment combat_action act_equip_bluff_ronde registered from equipment.json")
	gs.call("reset_new_slice", {"name": "Alex", "archetype_id": "enfant_dalle", "portrait_id": "player_01"})
	_assert(int(gs.call("get_effective_characteristic", "leader", "energie")) == 4, "enfant_dalle leader Energie == 4")
	_assert(int(gs.call("get_base_skill", "karim", "sang_froid_nerfs")) == -2, "Karim starts with negative faille -2 in sang_froid_nerfs")
	_assert(int(gs.call("get_effective_skill", "nadia", "ondes_radio")) == 5, "Nadia base 4 + walkman +2 clamped to +5 in ondes_radio")
	var tex_before_eq: Texture2D = gs.call("get_character_pawn_texture", "leader") as Texture2D
	var body_before_eq: int = int(gs.call("get_total_group_body"))
	_assert(bool(gs.call("equip_item", "leader", "perfecto_cloute")), "Equip perfecto_cloute (look_top) from box_stash succeeds")
	var tex_after_top: Texture2D = gs.call("get_character_pawn_texture", "leader") as Texture2D
	_assert(tex_after_top != null and tex_after_top != tex_before_eq, "Equipping look_top dynamically swaps leader pawn texture")
	_assert(bool(gs.call("equip_item", "leader", "treillis_rangers")), "Equip treillis_rangers (look_bottom) from box_stash succeeds")
	var tex_after_bot: Texture2D = gs.call("get_character_pawn_texture", "leader") as Texture2D
	_assert(tex_after_bot != null and tex_after_bot != tex_after_top, "Equipping look_bottom dynamically swaps leader pawn texture")
	var body_after_eq: int = int(gs.call("get_total_group_body"))
	_assert(body_after_eq > body_before_eq, "Equipping perfecto_cloute + treillis_rangers boosts group Corps (%d -> %d)" % [body_before_eq, body_after_eq])
	var unlocked_acts: Variant = gs.call("get_unlocked_equipment_actions", "leader")
	var has_look_action: bool = false
	if unlocked_acts is Array:
		for uav in (unlocked_acts as Array):
			if uav is Dictionary and str((uav as Dictionary).get("id", "")) == "act_equip_intimidation_look":
				has_look_action = true
	_assert(has_look_action, "perfecto_cloute unlocks act_equip_intimidation_look")
	gs.call("add_xp", "leader", 100)
	var baston_before: int = int(gs.call("get_base_skill", "leader", "baston_pression"))
	_assert(bool(gs.call("upgrade_member_skill", "leader", "baston_pression")), "upgrade_member_skill upgrades leader baston_pression from negative")
	_assert(int(gs.call("get_base_skill", "leader", "baston_pression")) == baston_before + 1, "baston_pression incremented by +1")
	_assert(bool(gs.call("unequip_slot", "leader", "look_top")), "unequip_slot look_top returns item to box_stash")
	_assert(bool(gs.call("unequip_slot", "leader", "look_bottom")), "unequip_slot look_bottom returns item to box_stash")
	var tex_unequipped: Texture2D = gs.call("get_character_pawn_texture", "leader") as Texture2D
	_assert(tex_unequipped != null and int(tex_unequipped.get_width()) == 256 and int(tex_unequipped.get_height()) == 526, "Unequipped leader falls back to valid 256x526 appearance")
	_assert(bool(gs.call("equip_item", "leader", "parka_dalle")) and bool(gs.call("equip_item", "leader", "jean_revers_baskets")), "Re-equipping starting archetype top+bottom from box_stash succeeds")
	_assert((gs.call("get_character_pawn_texture", "leader") as Texture2D) == tex_before_eq, "Re-equipping parka_dalle + jean_revers_baskets restores exact initial texture")
	_assert(bool(svm.call("save_slot", 2)), "SaveManager saved slot 2 with progression")
	gs.call("reset_new_slice", {"name": "Reset", "archetype_id": "mains_noires", "portrait_id": "player_03"})
	_assert(bool(svm.call("load_slot", 2)), "SaveManager loaded slot 2")
	_assert(int(gs.call("get_base_skill", "leader", "baston_pression")) == baston_before + 1, "Loaded slot 2 preserved upgraded skill")
	svm.call("delete_slot", 2)

	_assert(bool(svm.call("delete_slot", 1)), "Slot 1 deleted cleanly")
	_assert(not bool(svm.call("has_any_save")), "Save slots left clean after test")

	# Test v0.9.0 : Packs de scénarios 100% isolés (Option 1B), Hook custom_script (Option 2A) & Import de Cassette (Option 3A)
	var scen_cat_var: Variant = dl.get("scenarios_catalog")
	var scen_cat: Array = scen_cat_var as Array if scen_cat_var is Array else []
	_assert(scen_cat.size() >= 3, "At least 3 isolated scenario packs discovered (got %d)" % scen_cat.size())
	var scen_by_id: Dictionary = dl.get("scenarios_by_id") as Dictionary
	_assert(scen_by_id.has("couvre_feu_galaxian") and scen_by_id.has("ronde_du_canal") and scen_by_id.has("greve_citroen_aulnay") and scen_by_id.has("arene_tactique_quai"), "All 4 active scenario packs registered (incl. arene_tactique_quai)")
	_assert(not scen_by_id.has("_template_scenario"), "Underscore-prefixed _template_scenario hidden from in-game scenario selector")

	# Préparer une Cassette C (slot 3) dans couvre_feu_galaxian avec progression, compagnon recruté et équipement
	gs.call("start_scenario_session", {"name": "Momo", "archetype_id": "grande_gueule", "portrait_id": "player_04"}, "couvre_feu_galaxian", 0)
	gs.call("set_resource", "francs", 95)
	gs.call("set_resource", "notoriete", 4)
	gs.call("add_xp", "leader", 200)
	var sysd_before_imp: int = int(gs.call("get_base_skill", "leader", "systeme_d"))
	_assert(bool(gs.call("upgrade_member_skill", "leader", "systeme_d")), "Upgraded leader systeme_d before cassette export")
	_assert(bool(gs.call("equip_item", "leader", "perfecto_cloute")), "Equipped perfecto_cloute before cassette export")
	gs.call("recruit_member", "ludo")
	gs.set("scenario_completed", true)
	gs.set("has_active_session", true)
	_assert(bool(svm.call("save_slot", 3)), "Saved completed couvre_feu_galaxian Cassette C (slot 3)")
	var meta_s3: Dictionary = svm.call("read_slot_meta", 3) as Dictionary
	_assert(str(meta_s3.get("scenario_id", "")) == "couvre_feu_galaxian" and bool(meta_s3.get("scenario_completed", false)), "Slot 3 meta records scenario_id and scenario_completed")

	# Démarrer le second scénario isolé ronde_du_canal en Bande Neuve (import_slot = 0)
	gs.call("start_scenario_session", {"name": "Zed", "archetype_id": "enfant_dalle", "portrait_id": "player_02"}, "ronde_du_canal", 0)
	_assert(str(dl.get("active_scenario_id")) == "ronde_du_canal" and str(gs.get("current_scenario_id")) == "ronde_du_canal", "Switched active pack to ronde_du_canal")
	_assert(str(gs.get("current_city_id")) == "berges_ourcq" and str(gs.call("get_active_location_id")) == "squat_kepons", "ronde_du_canal starts in berges_ourcq / squat_kepons")
	var canal_locs: Dictionary = dl.get("locations") as Dictionary
	_assert(canal_locs.size() == 4 and canal_locs.has("ecluse_ponton") and not canal_locs.has("gare_rer_y"), "ronde_du_canal isolates its 4 interiors including ecluse_ponton without gare_rer_y")
	var ourcq_city_d: Dictionary = dl.call("get_city", "berges_ourcq") as Dictionary
	_assert(str(ourcq_city_d.get("backdrop", "")).ends_with("maps/map_ourcq.png"), "ronde_du_canal uses dedicated map_ourcq.png")
	var canal_sq: Array = gs.get("squad_members") as Array
	_assert(canal_sq.size() == 3 and canal_sq.has("zoe") and canal_sq.has("manu") and not canal_sq.has("karim"), "ronde_du_canal starts with isolated squad [leader, zoe, manu]")

	# Vérifier la rencontre de ronde_du_canal + horloge personnalisée Fourgon + exécution du hook custom_script
	var tl_canal: Node = tl_script.new() as Node
	root.add_child(tl_canal)
	tl_canal.call("start_encounter", "encounter_ponton_canal")
	_assert(bool(tl_canal.get("active")) and str(tl_canal.call("get_escalation_short_label")) == "Fourgon" and int(tl_canal.get("clock_ticks")) == 5, "encounter_ponton_canal loads custom Fourgon clock (5 ticks)")
	_assert(bool(gs.call("has_flag", "ponton_hook_fired")), "Option 2A custom_script hook (scripts/ponton_hook.gd) executed on encounter start")
	tl_canal.call("select_target", "vigile_ponton")
	gs.call("enqueue_forced_roll", 5, 5)
	tl_canal.call("execute_player_action", "act_tchatche")
	var vig_sheet: Dictionary = tl_canal.call("get_entity_sheet_data", "enemy", "vigile_ponton") as Dictionary
	_assert(int(vig_sheet.get("resolve", 18)) < int(vig_sheet.get("resolve_max", 18)), "Declarative JSON action damages vigile_ponton in second scenario (shared extends_rules)")
	gs.call("clear_forced_rolls")
	tl_canal.queue_free()

	# Démarrer ronde_du_canal avec Import de la Cassette C (Option 3A : import_slot_idx = 3)
	gs.call("start_scenario_session", {"use_saved_identity": "true"}, "ronde_du_canal", 3)
	var imp_leader: Dictionary = dl.call("get_character", "leader") as Dictionary
	_assert(str(imp_leader.get("name", "")) == "Momo", "Cassette import carries over Leader name Momo into ronde_du_canal")
	_assert(int(gs.call("get_resource", "francs", 0)) >= 95 and int(gs.call("get_resource", "notoriete", 0)) >= 4, "Cassette import carries over Francs (95) and Notoriete (4)")
	_assert(int(gs.call("get_base_skill", "leader", "systeme_d")) == sysd_before_imp + 1, "Cassette import preserves upgraded systeme_d skill")
	_assert(bool(gs.call("has_equipped_action", "leader", "act_equip_intimidation_look")), "Cassette import preserves equipped perfecto_cloute")
	var imp_sq: Array = gs.get("squad_members") as Array
	_assert(imp_sq.has("ludo") and imp_sq.has("zoe") and imp_sq.has("manu"), "Cassette import brings compatible recruited companion ludo into ronde_du_canal")

	# Tester le 3e scénario isolé greve_citroen_aulnay (Ondes Libres à Citroën Aulnay)
	gs.call("start_scenario_session", {"name": "Nora", "archetype_id": "mains_noires", "portrait_id": "player_03"}, "greve_citroen_aulnay", 0)
	_assert(str(dl.get("active_scenario_id")) == "greve_citroen_aulnay" and str(gs.get("current_scenario_id")) == "greve_citroen_aulnay", "Switched active pack to greve_citroen_aulnay")
	_assert(str(gs.get("current_city_id")) == "aulnay" and str(gs.call("get_active_location_id")) == "piquet_porte_nord", "greve_citroen_aulnay starts in aulnay / piquet_porte_nord")
	var aulnay_locs: Dictionary = dl.get("locations") as Dictionary
	_assert(aulnay_locs.size() == 4 and aulnay_locs.has("parking_emboutissage") and not aulnay_locs.has("gare_rer_y"), "greve_citroen_aulnay isolates its 4 Aulnay interiors without gare_rer_y")
	var aulnay_c_d: Dictionary = dl.call("get_city", "aulnay") as Dictionary
	_assert(str(aulnay_c_d.get("backdrop", "")).ends_with("maps/map_aulnay.png"), "greve_citroen_aulnay uses map_aulnay.png")
	var aulnay_sq: Array = gs.get("squad_members") as Array
	_assert(aulnay_sq.size() == 3 and aulnay_sq.has("franck") and aulnay_sq.has("karim") and not aulnay_sq.has("nadia"), "greve_citroen_aulnay starts with trio [leader, franck, karim]")
	var aulnay_cacts: Dictionary = dl.get("combat_actions_by_id") as Dictionary
	_assert(aulnay_cacts.has("act_equip_appel_antenne"), "greve_citroen_aulnay registers inline action act_equip_appel_antenne from emetteur_pirate_fm")
	var tl_aulnay: Node = tl_script.new() as Node
	root.add_child(tl_aulnay)
	tl_aulnay.call("start_encounter", "encounter_piquet_aulnay")
	_assert(bool(tl_aulnay.get("active")) and str(tl_aulnay.call("get_escalation_short_label")) == "Sécu" and int(tl_aulnay.get("clock_ticks")) == 5, "encounter_piquet_aulnay loads custom Sécu clock (5 ticks)")
	_assert(bool(gs.call("has_flag", "aulnay_hook_fired")), "scripts/aulnay_hook.gd executed on encounter start")
	tl_aulnay.queue_free()

	# Tester le 4e scénario pur combat (Arène Tactique sans décor dessiné)
	gs.call("start_scenario_session", {"name": "Kai", "archetype_id": "enfant_dalle", "portrait_id": "player_01"}, "arene_tactique_quai", 0)
	_assert(str(dl.get("active_scenario_id")) == "arene_tactique_quai", "Switched active pack to arene_tactique_quai")
	var arene_loc_d: Dictionary = dl.call("get_location", "arene_quai") as Dictionary
	_assert(str(arene_loc_d.get("render_mode", "")) == "modular" and str(arene_loc_d.get("backdrop", "")) == "", "arene_quai renders in pure isometric modular mode without drawn backdrop")
	var arene_sq: Array = gs.get("squad_members") as Array
	_assert(arene_sq.size() == 4 and arene_sq.has("karim") and arene_sq.has("nadia") and arene_sq.has("manu"), "arene_tactique_quai deploys full 4-member squad [leader, karim, nadia, manu]")
	var tl_arene: Node = tl_script.new() as Node
	root.add_child(tl_arene)
	tl_arene.call("start_encounter", "encounter_arene_tactique")
	_assert(bool(tl_arene.get("active")) and bool(gs.call("has_flag", "arene_hook_fired")), "encounter_arene_tactique starts cleanly and fires arene_hook.gd")
	_assert((tl_arene.get("cover_tiles") as Array).size() == 3 and (tl_arene.get("combat_interactables") as Array).size() == 3, "encounter_arene_tactique loads all 3 covers and 3 interactables")
	var vig_cov: Dictionary = tl_arene.call("get_entity_cover_info", "enemy", "vigile_couvert") as Dictionary
	_assert(bool(vig_cov.get("in_cover", false)) and int(vig_cov.get("defense_bonus", 0)) == 2, "vigile_couvert starts behind Palettes lourdes (+2 DD dist)")
	tl_arene.queue_free()

	# Tester Jalon U1 : theme.json & strings.json helpers + fallbacks
	var def_border: Color = dl.call("get_theme_color", "border_primary", Color(0.85, 0.17, 0.17)) as Color
	_assert(def_border.is_equal_approx(Color(0.85, 0.17, 0.17)), "get_theme_color returns exact fallback when no theme override")
	_assert(bool(dl.call("get_theme_flag", "show_radio_widget", true)), "get_theme_flag show_radio_widget defaults true")
	_assert(str(dl.call("get_ui_string", "game_title", "BANLIEUE")) == "BANLIEUE", "get_ui_string defaults cleanly when key missing")
	_assert(str(svm.call("get_slot_label", 1)) == "Cassette A", "SaveManager slot 1 defaults to Cassette A")
	dl.set("ui_theme", {"colors": {"border_primary": "#38bdf8"}, "features": {"show_radio_widget": false}})
	dl.set("ui_strings", {"game_title": "ORBITAL 9", "save_slot_prefix": "Cristal"})
	var ov_border: Color = dl.call("get_theme_color", "border_primary", Color(0.85, 0.17, 0.17)) as Color
	_assert(ov_border.is_equal_approx(Color.from_string("#38bdf8", Color.WHITE)), "get_theme_color parses hex override #38bdf8")
	_assert(not bool(dl.call("get_theme_flag", "show_radio_widget", true)), "get_theme_flag honors show_radio_widget=false override")
	_assert(str(dl.call("get_ui_string", "game_title", "BANLIEUE")) == "ORBITAL 9", "get_ui_string returns override ORBITAL 9")
	_assert(str(svm.call("get_slot_label", 2)) == "Cristal B", "SaveManager slot 2 uses save_slot_prefix override -> Cristal B")
	dl.call("load_all", "couvre_feu_galaxian")

	# Tester Jalon U2 : ressources génériques, slots, ruleset & fenêtre de charge dynamique
	gs.call("reset_new_slice", {})
	var cur_credits: int = int(gs.call("modify_resource", "credits", 42))
	_assert(cur_credits == 42 and int(gs.call("get_resource", "credits", 0)) == 42, "GameState modify_resource/get_resource handles arbitrary resource credits")
	gs.call("modify_resource", "francs", 15)
	_assert(int(gs.call("get_resource", "francs", 0)) >= 15, "GameState modify_resource updates francs generically")
	var dr_u2: Node = dr_script.new() as Node
	root.add_child(dr_u2)
	var cond_ok: Dictionary = dr_u2.call("_check_conditions", {"min_resources": {"credits": 40}}) as Dictionary
	var cond_no: Dictionary = dr_u2.call("_check_conditions", {"min_resources": {"credits": 60}}) as Dictionary
	_assert(bool(cond_ok.get("ok", false)) and not bool(cond_no.get("ok", true)), "DialogueRunner _check_conditions evaluates min_resources dynamically")
	dr_u2.call("_apply_effects", {"resources": {"credits": 18, "francs": -5}})
	_assert(int(gs.call("get_resource", "credits", 0)) == 60, "DialogueRunner _apply_effects modifies arbitrary resources")
	dr_u2.queue_free()

	dl.call("_ingest_rules_dict", {
		"equipment_slots": [
			{"id": "armor", "label": "Armure"},
			{"id": "implant", "label": "Implant"}
		],
		"ruleset": {
			"characteristics": [
				{"id": "sagesse", "label": "Sagesse"},
				{"id": "tech", "label": "Ingénierie"}
			],
			"charge_window": {
				"mode": "energy_diff",
				"base_seconds": 5.0,
				"min_seconds": 5.0,
				"stat_id": "energie"
			}
		}
	})
	_assert(str(dl.call("get_characteristic_label", "sagesse")) == "Sagesse" and str(dl.call("get_characteristic_label", "tech")) == "Ingénierie", "DataLoader get_characteristic_label resolves custom ruleset characteristics")
	_assert((dl.call("get_equipment_slot_ids") as Array).has("implant"), "DataLoader get_equipment_slot_ids exposes custom slots from ruleset")
	var tl_u2: Node = tl_script.new() as Node
	root.add_child(tl_u2)
	_assert(absf(float(tl_u2.call("compute_charge_window_seconds", 6, 4)) - 7.0) < 0.01, "energy_diff charge window: def=4, att=6 -> 7.0s")
	_assert(absf(float(tl_u2.call("compute_charge_window_seconds", 3, 4)) - 10.0) < 0.01, "energy_diff charge window: def=4, att=3 -> 10.0s")
	_assert(absf(float(tl_u2.call("compute_charge_window_seconds", 9, 2)) - 5.0) < 0.01, "energy_diff charge window floors at min_seconds (5.0s)")
	tl_u2.queue_free()
	dl.call("load_all", "couvre_feu_galaxian")
	var tl_def_cw: Node = tl_script.new() as Node
	root.add_child(tl_def_cw)
	_assert(absf(float(tl_def_cw.call("compute_charge_window_seconds", 3, 4)) - 10.0) < 0.01, "Default Banlieue charge window remains fixed 10.0s")
	tl_def_cw.queue_free()

	# Tester Jalon U3 : pack médiéval complet chroniques_citadelle (zéro code spécifique)
	gs.call("start_scenario_session", {"name": "Aldwin", "archetype_id": "chevalier_errant", "portrait_id": "knight_01"}, "chroniques_citadelle", 0)
	_assert(str(dl.get("active_scenario_id")) == "chroniques_citadelle", "Switched active pack to non-Banlieue chroniques_citadelle")
	_assert(str(dl.call("get_ui_string", "game_title", "")) == "CHRONIQUES DE LA CITADELLE", "chroniques_citadelle loads custom game_title from strings.json")
	_assert(str(svm.call("get_slot_label", 1)) == "Chronique A", "chroniques_citadelle save slot prefix -> Chronique A")
	_assert(not bool(dl.call("get_theme_flag", "show_radio_widget", true)) and (dl.get("radio_stations") as Array).is_empty(), "chroniques_citadelle disables radio widget cleanly without radio_fm.json")
	_assert(int(gs.call("get_resource", "or", 0)) == 50, "chroniques_citadelle gold = 40 base + 10 chevalier_errant bonus (got %d)" % int(gs.call("get_resource", "or", 0)))
	_assert((dl.call("get_equipment_slot_ids") as Array).has("arme"), "chroniques_citadelle registers custom arme slot")
	_assert(str(dl.call("get_characteristic_label", "agilite")) == "Agilité", "chroniques_citadelle resolves custom characteristic Agilité")
	var tl_med: Node = tl_script.new() as Node
	root.add_child(tl_med)
	tl_med.call("start_encounter", "encounter_bastion_cendres")
	_assert(bool(tl_med.get("active")), "encounter_bastion_cendres starts cleanly on medieval ruleset")
	_assert(absf(float(tl_med.call("compute_charge_window_seconds", 5, 4)) - 8.0) < 0.01, "chroniques_citadelle energy_diff charge window: def=4, att=5 -> 8.0s")
	_assert(int(tl_med.call("compute_ally_move_points", "leader")) == 3, "chroniques_citadelle movement ruleset grants 3 PM via agilite=4")
	var med_sheet: Dictionary = tl_med.call("get_entity_sheet_data", "ally", "leader") as Dictionary
	var med_ch: Dictionary = med_sheet.get("characteristics", {}) as Dictionary
	_assert(int(med_ch.get("sagesse", 0)) == 3 and int(med_ch.get("force", 0)) == 4 and int(med_ch.get("agilite", 0)) == 4, "chroniques_citadelle sheet exports dynamic characteristics dictionary")
	var sp_tex: Texture2D = dl.call("get_appearance_pawn_texture", {"sprite": "res://assets/engine_defaults/default_pawn.png"}) as Texture2D
	_assert(sp_tex != null, "get_appearance_pawn_texture supports single full-body sprite without modular split")
	tl_med.queue_free()

	# Tester Jalon U5 : découverte res://worlds/station_omega/, map_levels=[4], audio.json & clamping zoom
	var sc_by_id: Dictionary = dl.get("scenarios_by_id") as Dictionary
	_assert(sc_by_id.has("station_omega"), "DataLoader auto-discovers world pack station_omega under res://worlds/")
	gs.call("start_scenario_session", {"name": "Nova", "archetype_id": "officier_reseau", "portrait_id": "cmd_01"}, "station_omega", 0)
	_assert(str(dl.get("active_scenario_id")) == "station_omega", "Switched active pack to SF world station_omega")
	var omega_lvls: Array = dl.call("get_map_levels") as Array
	_assert(omega_lvls.size() == 1 and int(omega_lvls[0]) == 4 and int(dl.call("get_min_map_level")) == 4, "station_omega exposes single map_levels=[4]")
	gs.call("set_zoom_view", 1)
	_assert(int(gs.get("current_zoom_level")) == 4, "set_zoom_view(1) clamps cleanly to level 4 when map_levels=[4]")
	_assert(str(dl.call("get_ui_string", "interior_crumb_label", "")) == "Pont", "station_omega loads custom interior_crumb_label Pont")
	_assert(str(svm.call("get_slot_label", 1)) == "Log A", "station_omega save slot prefix -> Log A")
	_assert(int(gs.call("get_resource", "oxygene", 0)) == 80, "station_omega loads SF resource oxygene=80")
	_assert(dl.get("audio_config") is Dictionary and (dl.get("audio_config") as Dictionary).has("music"), "station_omega loads audio.json configuration")

	# Vérification pack générique labo_combat_systeme
	dl.call("load_all", "labo_combat_systeme")
	_assert(str(dl.get("active_scenario_id")) == "labo_combat_systeme", "DataLoader loads labo_combat_systeme sandbox pack")
	gs.call("reset_new_slice", {"scenario_id": "labo_combat_systeme", "name": "Unité 01", "archetype_id": "profil_equilibre"})
	var rs_labo: Dictionary = dl.get("ruleset") as Dictionary
	_assert(not rs_labo.has("vital_gauge"), "C2: labo_combat_systeme ruleset no longer defines legacy vital_gauge")
	_assert((gs.get("squad_members") as Array).size() == 4, "labo_combat_systeme deploys 4 generic test units")
	tl.call("start_encounter", "enc_labo_complet")
	_assert(bool(tl.get("active")) and (tl.get("enemies") as Array).size() == 3, "enc_labo_complet initializes 3 generic enemy archetypes")
	# Vérification FIFO pur (First In, First Out) + Q3 (coûts +1c/+2c/+3c)
	var avail_labo: Array = tl.call("get_available_actions_for_actor") as Array
	var cost_map_labo: Dictionary = {}
	for act_l in avail_labo:
		if act_l is Dictionary:
			cost_map_labo[str((act_l as Dictionary).get("id", ""))] = int((act_l as Dictionary).get("cost_tick", 0))
	_assert(int(cost_map_labo.get("act_lancer", 0)) == 1 and int(cost_map_labo.get("act_controle", 0)) == 1, "Q3: Projectile et Brise-Garde coutent +1c")
	_assert(int(cost_map_labo.get("act_melee", 0)) == 2 and int(cost_map_labo.get("act_tir", 0)) == 2, "Q3: Melee et Tir coutent +2c")
	_assert(int(cost_map_labo.get("act_charge", 0)) == 3, "Q3: Charge coute +3c")
	var sorted_ok_labo: bool = true
	var prev_cost_labo: int = 0
	for act_s in avail_labo:
		if act_s is Dictionary and str((act_s as Dictionary).get("id", "")) != "act_escape_now":
			var c_s: int = int((act_s as Dictionary).get("cost_tick", 2))
			if c_s < prev_cost_labo:
				sorted_ok_labo = false
			prev_cost_labo = c_s
	_assert(sorted_ok_labo and avail_labo.size() >= 6, "Actions triees par niveau de cout (+1c -> +2c -> +3c)")

	var rail_t0: Array = tl.call("get_ordered_rail_entries") as Array
	var u02_ord: int = 0
	var ca_ord: int = 0
	var u03_ord: int = 0
	var cb_ord: int = 0
	for re_t0 in rail_t0:
		if re_t0 is Dictionary:
			var red: Dictionary = re_t0 as Dictionary
			var rid: String = str(red.get("id", ""))
			if rid == "unite_choc":
				u02_ord = int(red.get("slot_order", 0))
			elif rid == "cible_chargeur":
				ca_ord = int(red.get("slot_order", 0))
			elif rid == "unite_distance":
				u03_ord = int(red.get("slot_order", 0))
			elif rid == "cible_couvert":
				cb_ord = int(red.get("slot_order", 0))
	_assert(ca_ord == 1 and u02_ord == 2, "FIFO cran +1 : cible_chargeur (1er) devant unite_choc (2e)")
	_assert(cb_ord == 1 and u03_ord == 2, "FIFO pur cran +2 : cible_couvert (1er) reste devant unite_distance (2e) malgre Vitesse 4")
	tl.call("end_active_ally_turn_wait")
	var rail_t1: Array = tl.call("get_ordered_rail_entries") as Array
	var u01_ord: int = 0
	var ca_ord_b: int = 0
	var u02_ord_b: int = 0
	for re_t1 in rail_t1:
		if re_t1 is Dictionary:
			var red1: Dictionary = re_t1 as Dictionary
			var rid1: String = str(red1.get("id", ""))
			if rid1 == "leader":
				u01_ord = int(red1.get("slot_order", 0))
			elif rid1 == "cible_chargeur":
				ca_ord_b = int(red1.get("slot_order", 0))
			elif rid1 == "unite_choc":
				u02_ord_b = int(red1.get("slot_order", 0))
	_assert(ca_ord_b == 1 and u02_ord_b == 2 and u01_ord == 3, "FIFO pur : leader (+1c) se place derriere cible_chargeur (1er) et unite_choc (2e) sur cran +1")
	tl.call("step_next_beat")
	var act_after_tick: Dictionary = tl.call("get_active_turn_entity") as Dictionary
	_assert(str(act_after_tick.get("id", "")) == "cible_chargeur" and str(act_after_tick.get("kind", "")) == "enemy", "Au passage au cran 0, cible_chargeur (1er arrive) agit en premier")
	tl.call("step_next_beat")
	if bool(tl.call("is_charge_window_active")):
		tl.call("resolve_pending_enemy_charge")
	var act_second: Dictionary = tl.call("get_active_turn_entity") as Dictionary
	_assert(str(act_second.get("id", "")) == "unite_choc" and str(act_second.get("kind", "")) == "ally", "Puis unite_choc (2e arrive) agit avant leader (3e arrive)")
	tl.call("end_active_ally_turn_wait")
	var act_third: Dictionary = tl.call("get_active_turn_entity") as Dictionary
	_assert(str(act_third.get("id", "")) == "leader" and str(act_third.get("kind", "")) == "ally", "Puis leader (3e arrive) agit a son tour")
	var pv_tempo_on: Dictionary = tl.call("preview_interruption", "unite_soutien") as Dictionary
	_assert(bool(pv_tempo_on.get("valid", false)) and int(pv_tempo_on.get("crs_delta", 0)) == 2 and int(pv_tempo_on.get("escape_delta", 0)) == 1, "spec_tempo selects has_escalation_clock mode (+2 Crans, +1 Sortie) when clock enabled")
	tl.set("active", false)

	# Vérification Option A : glissement automatique quand CRAN 0 est vide + sécurité à Horloge == 1 si Réaction prête
	tl.call("start_encounter", "enc_labo_complet")
	tl.call("end_active_ally_turn_wait")
	_assert(bool(tl.get("auto_sliding_tick")) and bool(tl.get("awaiting_step")), "Option A: glissement auto arme quand CRAN 0 devient vide (Horloge > 1)")
	var tc_pre_auto: int = int(tl.get("turn_count"))
	tl.call("_process", 0.50)
	var tc_post_auto: int = int(tl.get("turn_count"))
	var act_auto: Dictionary = tl.call("get_active_turn_entity") as Dictionary
	_assert(tc_post_auto == tc_pre_auto + 1 and str(act_auto.get("id", "")) == "cible_chargeur" and not bool(tl.get("auto_sliding_tick")), "Option A: _process(0.50) glisse automatiquement vers le cran suivant et active cible_chargeur (1er FIFO)")
	tl.set("clock_ticks", 1)
	tl.call("end_active_ally_turn_wait")
	_assert(not bool(tl.get("auto_sliding_tick")) and bool(tl.get("awaiting_step")), "Option A: securite a Horloge == 1 + Reaction prete met le glissement auto en pause")
	tl.call("_process", 1.0)
	_assert(int(tl.get("clock_ticks")) == 1 and bool(tl.get("active")), "Option A: pause dernier cran protege contre l'expiration automatique sans action joueur")
	tl.set("active", false)

	tl.call("start_encounter", "enc_labo_duel")
	_assert(bool(tl.get("active")) and (tl.get("enemies") as Array).size() == 1, "enc_labo_duel initializes isolated 1v1 duel without clock")
	var pv_tempo_off: Dictionary = tl.call("preview_interruption", "unite_soutien") as Dictionary
	_assert(bool(pv_tempo_off.get("valid", false)) and int(pv_tempo_off.get("crs_delta", 0)) == 0 and int(pv_tempo_off.get("moral_delta", 0)) == 1, "spec_tempo falls back to always mode (+1 C2 gauge) when clock disabled")
	tl.set("active", false)

	# Recharger directement la Cassette C (slot 3) bascule automatiquement DataLoader vers couvre_feu_galaxian
	_assert(bool(svm.call("load_slot", 3)), "Loading slot 3 from arene_tactique_quai succeeds")
	_assert(str(dl.get("active_scenario_id")) == "couvre_feu_galaxian" and (dl.get("locations") as Dictionary).size() == 11, "load_slot(3) automatically switches pack back to couvre_feu_galaxian (11 interiors)")
	_assert(bool(svm.call("delete_slot", 3)) and not bool(svm.call("has_any_save")), "Slot 3 deleted cleanly leaving 0 saves")
	gs.call("reset_new_slice", {})
	gs.set("has_active_session", false)

	# Vérifications durcissement architectural (Options A, B, C)
	for act_name in ["camera_left", "camera_right", "camera_up", "camera_down", "camera_rotate_left", "camera_rotate_right", "toggle_character_sheet", "toggle_map", "zoom_out", "combat_step", "squad_group_1", "combat_action_1"]:
		_assert(InputMap.has_action(StringName(act_name)), "InputMap defines action %s" % act_name)

	var stage_3d_ps: PackedScene = load("res://scenes/world/iso_stage_3d.tscn") as PackedScene
	_assert(stage_3d_ps != null, "IsoStage3D scene loads cleanly")
	if stage_3d_ps != null:
		var s3d: Node = stage_3d_ps.instantiate()
		_assert(s3d is Node3D and s3d.get_node_or_null("%StageCamera") is Camera3D and (s3d.get_node("%StageCamera") as Camera3D).projection == Camera3D.PROJECTION_ORTHOGONAL, "IsoStage3D exposes orthogonal Camera3D")
		_assert(s3d.get_node_or_null("%SunLight") is DirectionalLight3D and s3d.get_node_or_null("%WorldEnvironment") is WorldEnvironment, "IsoStage3D exposes DirectionalLight3D and WorldEnvironment")
		if s3d != null:
			s3d.free()
	var toon_prop_mat: ShaderMaterial = load("res://shaders/toon_prop_3d_material.tres") as ShaderMaterial
	_assert(toon_prop_mat != null and toon_prop_mat.next_pass != null, "toon_prop_3d_material has 2-pass chain (toon -> ink_outline)")
	for sh_p in ["res://shaders/backdrop_projected_3d.gdshader", "res://shaders/pawn_sprite_3d.gdshader", "res://shaders/pawn_xray_sprite_3d.gdshader", "res://shaders/pawn_shadow_3d.gdshader"]:
		_assert(load(sh_p) is Shader, "Projection/BD sprite shader loads cleanly: %s" % sh_p)

	var sr_script: GDScript = load("res://scripts/systems/street_roll_engine.gd") as GDScript
	var gm_script: GDScript = load("res://scripts/systems/combat_grid_math.gd") as GDScript
	var vm_script: GDScript = load("res://scripts/systems/combat_effect_vm.gd") as GDScript
	_assert(sr_script != null and int(sr_script.call("compute_chance", 4, 11)) == 58, "StreetRollEngine.compute_chance(4, 11) == 58")
	_assert(gm_script != null and int(gm_script.call("grid_distance", 1, 2, 4, 6)) == 4, "CombatGridMath.grid_distance(1,2 -> 4,6) == 4")
	var sim_d: Dictionary = vm_script.call("simulate_effects", [{"op": "damage_resolve", "amount": 2, "scope": "target"}], 0, false) as Dictionary
	_assert(int(sim_d.get("resolve_delta", 0)) == -2, "CombatEffectVM.simulate_effects computes resolve_delta=-2")

	# Vérifications C2, Q4-C (Anti-projection) & Factorisation extends_rules
	_assert(not FileAccess.file_exists(ProjectSettings.globalize_path("res://worlds/banlieue_1982/scenarios/couvre_feu_galaxian/rules/combat_actions.json")), "Factorized pack couvre_feu_galaxian has no duplicated rules/combat_actions.json")
	_assert(FileAccess.file_exists(ProjectSettings.globalize_path("res://worlds/banlieue_1982/shared_rules/combat_actions.json")), "Shared worlds/banlieue_1982/shared_rules/combat_actions.json exists")
	_assert(str(dl.call("get_active_world_id", "couvre_feu_galaxian")) == "banlieue_1982", "M2: couvre_feu_galaxian resolves parent world_id banlieue_1982")
	var mig_v2: Dictionary = svm.call("migrate_save_payload", {"schema_version": 2, "game_state": {"francs": 42, "notoriete": 3}, "meta": {"francs": 42}}) as Dictionary
	_assert(int(mig_v2.get("schema_version", 0)) == 3 and int((mig_v2.get("game_state", {}).get("resources", {}) as Dictionary).get("francs", 0)) == 42 and str((mig_v2.get("meta", {}) as Dictionary).get("primary_resource_summary", "")) == "42 F", "M2: SaveManager migrates v2 payload to v3 generic resources")
	_assert(bool(svm.call("save_auto")) and bool(svm.call("slot_exists", 0)) and bool(svm.call("delete_slot", 0)), "M2: SaveManager auto-save slot_0 creates and cleans up cleanly")
	var tl_q4c: Node = tl_script.new() as Node
	root.add_child(tl_q4c)
	var dummy_en: Dictionary = {"id": "t_en", "name": "Test", "next_tick": 2, "stunned": false, "defeated": false, "pushed_since_turn": false, "gauges": {"esprit": 4, "corps": 8, "energie": 6}, "gauges_max": {"esprit": 4, "corps": 8, "energie": 6}}
	var push_res1: Dictionary = tl_q4c.call("apply_push_to_enemy", dummy_en, 4, false) as Dictionary
	_assert(int(push_res1.get("applied", 0)) == 2 and bool(push_res1.get("capped", false)) and bool(dummy_en.get("pushed_since_turn", false)), "Q4-C: Corps >= 4 reduces push and CRAN +4 caps push + sets pushed_since_turn")
	var push_res2: Dictionary = tl_q4c.call("apply_push_to_enemy", dummy_en, 2, true) as Dictionary
	_assert(bool(push_res2.get("blocked_by_anchor", false)) and int(push_res2.get("applied", -1)) == 0, "Q4-C: En appui blocks second push until PNJ next turn")
	tl_q4c.queue_free()

	gs.call("reset_new_slice", {"name": "TestKO", "archetype_id": "enfant_dalle", "portrait_id": "player_01"})
	gs.call("modify_charac_gauge", "karim", "esprit", -99)
	_assert(bool(gs.call("is_member_ko", "karim")), "Q2-B: is_member_ko true when any C2 gauge reaches 0")
	gs.call("recover_after_encounter", false)
	_assert(not bool(gs.call("is_member_ko", "karim")) and int(gs.call("get_gauge_value", "karim", "esprit")) == 2, "Q2-B: recover_after_encounter restores 0 gauge to 2")

	# Vérifications Jalon M1 : Moteur de dés paramétrable (1d20, d100_under, pool), single_pool, ai_profiles & merge-by-id
	var d20_cfg: Dictionary = {"mode": "sum", "count": 1, "sides": 20}
	_assert(int(sr_script.call("compute_chance", 5, 16, d20_cfg)) == 50, "M1 Dice 1d20: compute_chance(5, 16) == 50%")
	var d20_pv: Dictionary = sr_script.call("build_preview", "leader", "Sam", "esprit", "Esprit", 3, "tchatche", "Tchatche", 2, 16, 0, "", d20_cfg) as Dictionary
	var d20_q: Array = [[20]]
	var d20_res: Dictionary = sr_script.call("resolve_roll", d20_pv, d20_q, d20_cfg) as Dictionary
	_assert(bool(d20_res.get("is_crit_success", false)) and "1d20" in str(d20_pv.get("formula", "")), "M1 Dice 1d20: natural 20 triggers crit success and 1d20 formula")

	var d100_cfg: Dictionary = {"mode": "d100_under", "direct_target": true}
	_assert(int(sr_script.call("compute_chance", 15, 50, d100_cfg)) == 65, "M1 Dice d100_under: compute_chance(15, 50) == 65%")
	var pool_cfg: Dictionary = {"mode": "pool", "count": 2, "sides": 6, "hit_threshold": 5}
	var pool_pv: Dictionary = sr_script.call("build_preview", "leader", "Sam", "esprit", "Esprit", 1, "tchatche", "Tchatche", 0, 2, 0, "", pool_cfg) as Dictionary
	var pool_q: Array = [[5, 6, 2]]
	var pool_res: Dictionary = sr_script.call("resolve_roll", pool_pv, pool_q, pool_cfg) as Dictionary
	_assert(bool(pool_res.get("success", false)) and int(pool_res.get("dice_sum", 0)) == 2, "M1 Dice pool: 2 hits >= 5 succeeds against needed=2")

	var aip_script: GDScript = load("res://scripts/systems/combat_ai_planner.gd") as GDScript
	_assert(aip_script != null, "M1 CombatAIPlanner script loads cleanly")
	var ai_tac_choice: Dictionary = aip_script.call("choose_enemy_action", {"ai_profile": "tactician", "has_counter_interrupt": true, "counter_ready": false}, 3, 2, true, 4, 4, 3) as Dictionary
	_assert(str(ai_tac_choice.get("action", "")) == "tactical_ranged", "M1 CombatAIPlanner: tactician profile disables charge and selects tactical_ranged")

	var sk_cnt_before: int = (dl.get("skills_catalog") as Array).size()
	dl.call("_ingest_rules_dict", {
		"skills_catalog": [{"id": "tchatche", "name": "Rhétorique", "charac": "esprit"}],
		"gauges": {"mode": "single_pool", "single_pool_id": "pv", "single_pool_label": "PV", "single_pool_max": 14},
		"squad_orders": ["Patrouiller", "Camper"]
	})
	_assert((dl.get("skills_catalog") as Array).size() == sk_cnt_before and str((dl.call("get_skill_def", "tchatche") as Dictionary).get("name", "")) == "Rhétorique", "M1 DataLoader: _ingest_rules_dict overrides existing skill in-place without duplicate")
	_assert((dl.call("get_squad_orders_catalog") as Array).size() == 2, "M1 DataLoader: custom squad_orders ingested")
	gs.call("reset_new_slice", {"name": "PoolHero", "archetype_id": "enfant_dalle", "portrait_id": "player_01"})
	var sp_sum: Array = gs.call("get_member_gauges_summary", "leader") as Array
	_assert(sp_sum.size() == 1 and int((sp_sum[0] as Dictionary).get("max", 0)) == 14, "M1 Gauges: single_pool mode exposes single PV gauge (max=14)")
	gs.call("modify_charac_gauge", "leader", "esprit", -4)
	_assert(int(gs.call("get_gauge_value", "leader", "pv")) == 10, "M1 Gauges: single_pool redirects stat damage to pv (14 -> 10)")
	dl.call("load_all", "couvre_feu_galaxian")
	gs.call("reset_new_slice", {"name": "Sam", "archetype_id": "enfant_dalle", "portrait_id": "player_01"})

	var tf_script: GDScript = load("res://scripts/ui/ui_theme_factory.gd") as GDScript
	var th1: Theme = tf_script.call("get_active_theme") as Theme
	var th2: Theme = tf_script.call("get_active_theme") as Theme
	_assert(th1 != null and th1 == th2 and th1.get_type_variation_base(&"PanelPrimary") == &"PanelContainer", "UiThemeFactory caches Theme with PanelPrimary variation")
	dl.set("ui_theme", {"colors": {"border_primary": "#38bdf8"}})
	var th3: Theme = tf_script.call("get_active_theme") as Theme
	_assert(th3 != null and th3 != th1, "UiThemeFactory invalidates cache when ui_theme changes")
	dl.call("load_all", "couvre_feu_galaxian")

	var ui_scenes: Array[String] = [
		"res://scenes/ui/hud_overlay.tscn",
		"res://scenes/ui/title_menu_panel.tscn",
		"res://scenes/ui/new_game_panel.tscn",
		"res://scenes/ui/save_load_panel.tscn",
		"res://scenes/ui/options_panel.tscn",
		"res://scenes/ui/dialogue_panel.tscn",
		"res://scenes/ui/timeline_panel.tscn",
		"res://scenes/ui/character_sheet_panel.tscn"
	]
	for sc_p in ui_scenes:
		var ps: PackedScene = load(sc_p) as PackedScene
		_assert(ps != null, "UI scene loads cleanly: %s" % sc_p)
		if ps != null:
			var inst: Node = ps.instantiate()
			_assert(inst != null, "UI scene instantiates cleanly: %s" % sc_p)
			if inst != null:
				inst.free()

func _run_ui_pre_new_game_checks() -> void:
	if _main_node == null:
		return
	var ar: Node = root.get_node_or_null("AudioEngine")
	var tm: Control = _main_node.get("_title_menu") as Control
	var hud: Control = _main_node.get("_hud") as Control
	_assert(tm != null and tm.visible, "Main boots directly into TitleMenuPanel")
	_assert(hud != null and not hud.visible, "HUD hidden on Title screen")
	_assert(ar != null and bool(ar.get("title_mode")), "AudioEngine in title_mode on boot")
	_main_node.call("_open_new_game_setup")

func _run_ui_checks() -> void:
	if _main_node == null:
		return
	var tm: Control = _main_node.get("_title_menu") as Control
	var hud: Control = _main_node.get("_hud") as Control
	var ng: Control = _main_node.get("_new_game_panel") as Control
	var slp: Control = _main_node.get("_save_load_panel") as Control
	var opt: Control = _main_node.get("_options_panel") as Control
	_assert(ng != null and ng.visible, "NewGamePanel opens")
	var ng_main: Control = ng.get("_main_panel") as Control if ng != null else null
	var design_sz: Vector2 = Vector2(1280.0, 720.0)
	var ng_min: Vector2 = ng_main.get_combined_minimum_size() if ng_main != null else Vector2(9999, 9999)
	_assert(ng_main != null and ng_min.x <= design_sz.x and ng_min.y <= design_sz.y, "NewGamePanel min size fits inside 1280x720 (%s <= %s)" % [str(ng_min), str(design_sz)])
	var ng_vp: Vector2 = ng.get_viewport_rect().size if ng != null else design_sz
	_assert(ng_main != null and ng_main.size.x <= ng_vp.x and ng_main.size.y <= ng_vp.y, "NewGamePanel actual size fits inside viewport (%s <= %s)" % [str(ng_main.size) if ng_main != null else "null", str(ng_vp)])
	_main_node.call("_start_new_game", {"name": "Sacha", "archetype_id": "enfant_dalle", "portrait_id": "player_04"})
	_assert(not ng.visible and not tm.visible and hud.visible, "In-game HUD visible after starting new game")
	var dlg_r: Node = _main_node.get("_dialogue_runner") as Node
	var dlg_p: Control = _main_node.get("_dlg_panel") as Control
	var iso_v: Node = _main_node.get("_iso_view") as Node
	_assert(dlg_r != null and dlg_p != null and iso_v != null, "Main exposes dialogue_runner, dlg_panel and iso_view")
	if dlg_r != null and dlg_p != null and dlg_p.visible:
		dlg_r.call("close_dialogue")
	_assert(dlg_p != null and not dlg_p.visible, "Intro dialogue closed before testing CharacterSheetPanel")
	var csp: Control = _main_node.get("_char_sheet_panel") as Control
	_assert(csp != null and not csp.visible, "CharacterSheetPanel instantiated and hidden initially")
	_main_node.call("_toggle_character_sheet")
	_assert(csp.visible and bool(iso_v.get("input_blocked")), "CharacterSheetPanel opens via _toggle_character_sheet and locks iso input")
	_main_node.call("_toggle_character_sheet")
	_assert(not csp.visible and not bool(iso_v.get("input_blocked")), "CharacterSheetPanel closes cleanly and unlocks iso input")
	var tl_node: Node = _main_node.get("_timeline") as Node
	var tlp: Control = _main_node.get("_tl_panel") as Control
	_assert(tl_node != null and tlp != null and dlg_r != null and iso_v != null, "Main exposes timeline, panel, dialogue_runner and iso_view")
	dlg_r.call("start_dialogue", "tour_b_concierge")
	var dlg_choices_box: Node = dlg_p.get("_choices_box") as Node
	var has_dice_btn: bool = false
	if dlg_choices_box != null:
		for c_btn in dlg_choices_box.get_children():
			if c_btn is Button and "🎲" in (c_btn as Button).text:
				has_dice_btn = true
	_assert(dlg_p.visible and has_dice_btn, "DialoguePanel renders dice probability badges on skill_check choices")
	var gs_ui: Node = root.get_node_or_null("GameState")
	gs_ui.call("enqueue_forced_roll", 5, 5)
	dlg_r.call("pick_choice", 3)
	var roll_ban: Control = dlg_p.get("_roll_banner") as Control
	_assert(roll_ban != null and roll_ban.visible, "DialoguePanel displays _roll_banner verdict after skill_check")
	dlg_r.call("close_dialogue")

	dlg_r.emit_signal("encounter_requested", "encounter_gare_y")
	_assert(bool(tl_node.get("active")) and tlp.visible, "TimelinePanel opens on encounter_requested")
	var top_frise: Control = tlp.get("_top_panel") as Control
	var rail_box: Node = tlp.get("_rail_hbox") as Node
	var active_sh: Control = tlp.get("_active_sheet_panel") as Control
	var minutes_p: Control = tlp.get("_minutes_panel") as Control
	var hover_p: Control = tlp.get("_hover_panel") as Control
	_assert(top_frise != null and top_frise.position.y < 20.0, "Frise chronologique positionnee en haut de l'ecran")
	var vertical_card_ok: bool = false
	if rail_box != null and rail_box.get_child_count() > 0:
		var c0: Control = rail_box.get_child(0) as Control
		vertical_card_ok = c0 != null and c0.custom_minimum_size.y > c0.custom_minimum_size.x
	_assert(vertical_card_ok, "Cartes de la frise rectangulaires verticales (hauteur > largeur)")
	_assert(active_sh != null and active_sh.visible and active_sh.position.x < 50.0 and active_sh.position.y > 460.0, "Fiche personnage actif affichee en bas a gauche")
	_assert(minutes_p != null and minutes_p.visible and minutes_p.position.x > 400.0 and minutes_p.position.x < 500.0, "Minutes du combat affichees entre les fiches bas-gauche et bas-droite")
	_assert(hover_p != null and not hover_p.visible, "Fiche survol bas-droite masquee sans survol")

	var tlp_acts_box: Node = tlp.get("_actions_box") as Node
	var has_pct_act: bool = false
	var has_star_act: bool = false
	var has_locked_tir_btn: bool = false
	var has_lvl_style: bool = false
	var no_cost_suffix: bool = true
	if tlp_acts_box != null:
		for ab in tlp_acts_box.get_children():
			if ab is Button:
				var b_ab: Button = ab as Button
				var bt: String = b_ab.text
				if "%" in bt:
					has_pct_act = true
				if "★" in bt:
					has_star_act = true
				if "Tir" in bt and b_ab.disabled and "Outil" in bt:
					has_locked_tir_btn = true
				if b_ab.has_theme_stylebox_override("normal"):
					has_lvl_style = true
				if "+1c" in bt or "+2c" in bt or "+3c" in bt:
					no_cost_suffix = false
	_assert(has_pct_act and has_star_act and has_locked_tir_btn, "Fiche active affiche %, equipements ★ et verrouillage Tir sans outil")
	_assert(has_lvl_style and no_cost_suffix, "Boutons d'action colores par niveau sans suffixe +Nc sur le libelle")

	tlp.call("on_stage_cell_clicked", 5, 5)
	var moved_pos_ok: bool = false
	var pos_after_click_v: Variant = iso_v.call("get_combat_stage_positions")
	if pos_after_click_v is Array:
		for sp_m in (pos_after_click_v as Array):
			if sp_m is Dictionary and str((sp_m as Dictionary).get("id", "")) == "leader":
				moved_pos_ok = abs(float((sp_m as Dictionary).get("gy", 0.0)) - 5.5) < 0.2
	_assert(moved_pos_ok, "Clic case bleue (5,5) deplace immediatement le pion leader sur la grille")

	var stage_pos_var: Variant = iso_v.call("get_combat_stage_positions")
	var hero_ok_pos: bool = false
	var enemy_ok_pos: bool = false
	if stage_pos_var is Array:
		for sp_v in (stage_pos_var as Array):
			if sp_v is Dictionary:
				var sp_d: Dictionary = sp_v as Dictionary
				if str(sp_d.get("kind", "")) == "ally" and float(sp_d.get("gy", 0.0)) > 5.0:
					hero_ok_pos = true
				elif str(sp_d.get("kind", "")) == "enemy" and float(sp_d.get("gy", 9.0)) < 3.0:
					enemy_ok_pos = true
	_assert(hero_ok_pos and enemy_ok_pos, "Heros alignes bas-gauche (gy>5) et PNJ haut-droite (gy<3) sur la grille iso")

	tlp.call("select_action", "act_tchatche")
	_assert(bool(tlp.call("has_pending_targeting")), "Selectionner act_tchatche active le ciblage sur pion")

	# Test zoom molette & pan clic droit en fenêtre combat
	var cam_3d: Camera3D = iso_v.get_node_or_null("%StageCamera") as Camera3D
	var zoom_init: float = float(iso_v.get("_combat_cam_zoom"))
	var cam_size_init: float = cam_3d.size if cam_3d != null else 0.0
	var ev_wu: InputEventMouseButton = InputEventMouseButton.new()
	ev_wu.button_index = MOUSE_BUTTON_WHEEL_UP
	ev_wu.pressed = true
	ev_wu.position = Vector2(640.0, 300.0)
	iso_v.call("_unhandled_input", ev_wu)
	var zoom_up: float = float(iso_v.get("_combat_cam_zoom"))
	_assert(zoom_up > zoom_init and (cam_3d == null or cam_3d.size < cam_size_init), "Molette haut sur le plateau zoome la camera combat (%.2f -> %.2f)" % [zoom_init, zoom_up])
	var ev_wd: InputEventMouseButton = InputEventMouseButton.new()
	ev_wd.button_index = MOUSE_BUTTON_WHEEL_DOWN
	ev_wd.pressed = true
	ev_wd.position = Vector2(640.0, 300.0)
	iso_v.call("_unhandled_input", ev_wd)
	_assert(absf(float(iso_v.get("_combat_cam_zoom")) - zoom_init) < 0.001, "Molette bas sur le plateau dezoome la camera combat")
	var ev_wu_hud: InputEventMouseButton = InputEventMouseButton.new()
	ev_wu_hud.button_index = MOUSE_BUTTON_WHEEL_UP
	ev_wu_hud.pressed = true
	ev_wu_hud.position = Vector2(640.0, 600.0)
	iso_v.call("_unhandled_input", ev_wu_hud)
	_assert(absf(float(iso_v.get("_combat_cam_zoom")) - zoom_init) < 0.001, "Molette dans la zone Minutes (y>478) ne modifie pas le zoom combat")

	var ev_rp: InputEventMouseButton = InputEventMouseButton.new()
	ev_rp.button_index = MOUSE_BUTTON_RIGHT
	ev_rp.pressed = true
	ev_rp.position = Vector2(640.0, 300.0)
	iso_v.call("_unhandled_input", ev_rp)
	var ev_rm: InputEventMouseMotion = InputEventMouseMotion.new()
	ev_rm.position = Vector2(700.0, 340.0)
	iso_v.call("_input", ev_rm)
	var ev_rr: InputEventMouseButton = InputEventMouseButton.new()
	ev_rr.button_index = MOUSE_BUTTON_RIGHT
	ev_rr.pressed = false
	ev_rr.position = Vector2(700.0, 340.0)
	iso_v.call("_input", ev_rr)
	var focus_after_drag: Vector3 = iso_v.get("_focus_world") as Vector3
	_assert(focus_after_drag.length() > 0.05 and bool(tlp.call("has_pending_targeting")), "Clic droit glisse deplace la carte combat sans annuler le ciblage")

	var ev_rc_p: InputEventMouseButton = InputEventMouseButton.new()
	ev_rc_p.button_index = MOUSE_BUTTON_RIGHT
	ev_rc_p.pressed = true
	ev_rc_p.position = Vector2(640.0, 300.0)
	iso_v.call("_unhandled_input", ev_rc_p)
	var ev_rc_r: InputEventMouseButton = InputEventMouseButton.new()
	ev_rc_r.button_index = MOUSE_BUTTON_RIGHT
	ev_rc_r.pressed = false
	ev_rc_r.position = Vector2(641.0, 300.0)
	iso_v.call("_input", ev_rc_r)
	_assert(not bool(tlp.call("has_pending_targeting")), "Clic droit court annule toujours le ciblage en cours")
	tlp.call("select_action", "act_tchatche")
	_assert(bool(tlp.call("has_pending_targeting")), "Re-selection act_tchatche apres test clic droit")

	tlp.call("on_stage_actor_hovered", "enemy", "cousin_so")
	_assert(hover_p.visible, "Survol d'un PNJ affiche la fiche equivalente en bas a droite")
	var cousin_pre: int = 4
	for ea_pre in (tl_node.get("enemies") as Array):
		if str((ea_pre as Dictionary).get("id", "")) == "cousin_so":
			cousin_pre = int((ea_pre as Dictionary).get("resolve", 4))
	gs_ui.call("enqueue_forced_roll", 4, 4)
	tlp.call("on_stage_actor_clicked", "enemy", "cousin_so")
	var cousin_post: int = cousin_pre
	for ea_post in (tl_node.get("enemies") as Array):
		if str((ea_post as Dictionary).get("id", "")) == "cousin_so":
			cousin_post = int((ea_post as Dictionary).get("resolve", cousin_pre))
	_assert(not bool(tlp.call("has_pending_targeting")) and cousin_post < cousin_pre, "Clic sur le pion PNJ cible execute l'action et quitte le ciblage (%d -> %d)" % [cousin_pre, cousin_post])

	var guard_en: int = 0
	var saw_enemy_sheet: bool = false
	while bool(tl_node.get("active")) and guard_en < 14:
		var aent: Dictionary = tl_node.call("get_active_turn_entity") as Dictionary
		if str(aent.get("kind", "")) == "enemy" and not bool(aent.get("is_waiting_tick", false)):
			saw_enemy_sheet = true
			break
		if bool(tl_node.get("awaiting_step")):
			tl_node.call("step_next_beat")
		else:
			tl_node.call("execute_player_action", "act_wait")
		guard_en += 1
	_assert(saw_enemy_sheet, "Quand vient le tour d'un PNJ, la fiche active bas-gauche bascule sur ce PNJ")
	tl_node.call("step_next_beat")
	var ch_alert_p: Control = tlp.get("_charge_alert_panel") as Control
	var lbl_cw_timer: Label = tlp.get("_lbl_charge_timer") as Label
	_assert(bool(tl_node.call("is_charge_window_active")) and ch_alert_p != null and ch_alert_p.visible, "Bandeau alerte Charge 10s s'affiche sur charge PNJ")
	tl_node.call("_process", 1.2)
	_assert(lbl_cw_timer != null and ("8.8" in lbl_cw_timer.text or "8.7" in lbl_cw_timer.text or "8." in lbl_cw_timer.text), "Compteur HUD 10s se met a jour en direct (%s)" % (lbl_cw_timer.text if lbl_cw_timer != null else ""))
	gs_ui.call("enqueue_forced_roll", 6, 5)
	tlp.call("on_stage_actor_clicked", "enemy", "skin_nerveux")
	_assert(not bool(tl_node.call("is_charge_window_active")) and not ch_alert_p.visible, "Clic sur le PNJ en charge déclenche l'interception PJ et ferme l'alerte")
	gs_ui.call("clear_forced_rolls")
	_assert(not hud.visible, "Exploration HUD hidden in combat cinemascope mode (1A)")
	_assert(bool(iso_v.get("_combat_stage_mode")), "IsoStage3D enters combat stage mode")
	var combat_enemies_dict: Variant = iso_v.get("_combat_enemy_actors")
	var all_enemies_3d: bool = false
	if combat_enemies_dict is Dictionary and (combat_enemies_dict as Dictionary).size() >= 3:
		all_enemies_3d = true
		for ek_v in (combat_enemies_dict as Dictionary).keys():
			var ea_v: Variant = (combat_enemies_dict as Dictionary).get(ek_v, null)
			if ea_v == null or not (ea_v is Node3D) or not bool((ea_v as Node3D).get("_is_3d_pawn")) or bool((ea_v as Node3D).get("_is_standee")):
				all_enemies_3d = false
	_assert(all_enemies_3d, "All 3 combat enemies render as 3D Ligne Claire actors instead of standees")
	tl_node.call("_finish", "social_win", "Test victory")
	_assert(not tlp.visible and hud.visible and not bool(iso_v.get("_combat_stage_mode")), "Encounter finish restores exploration HUD and iso stage")
	_main_node.call("_open_pause_menu")
	_assert(tm.visible, "Pause menu opens")
	slp.call("open_panel", "save")
	_assert(slp.visible, "SaveLoadPanel opens in save mode")
	slp.call("close_panel")
	opt.call("open_panel")
	_assert(opt.visible, "OptionsPanel opens")
	opt.call("close_panel")
	_main_node.call("_enter_title_menu")
	_assert(tm.visible and not hud.visible, "Return to title screen restores TitleMenuPanel")

	# Jalon M3 : tr_ui, get_phase_visual_config, map_stack et helpers de thème
	var dl_m3: Node = root.get_node_or_null("DataLoader")
	dl_m3.set("ui_locales", {"m3_greeting": "Salut {name}!"})
	_assert(str(dl_m3.call("tr_ui", "m3_greeting", "Fallback", {"name": "Alex"})) == "Salut Alex!", "M3 tr_ui resolves locale key with parameter substitution")
	_assert(str(dl_m3.call("tr_ui", "m3_missing_key", "Fallback {v}", {"v": 42})) == "Fallback 42", "M3 tr_ui falls back cleanly with parameter substitution")
	var pcfg_night: Dictionary = dl_m3.call("get_phase_visual_config", "night") as Dictionary
	_assert(is_equal_approx(float(pcfg_night.get("night_mix", 0.0)), 1.0) and bool(pcfg_night.get("room_night", false)), "M3 get_phase_visual_config('night') returns night_mix=1.0 and room_night=true")
	var ms_arr: Array = gs_ui.get("map_stack") as Array
	ms_arr.clear()
	gs_ui.call("push_map_node", "idf")
	gs_ui.call("push_map_node", "seine_saint_denis")
	gs_ui.call("push_map_node", "cradon")
	var ms_chk: Array = gs_ui.get("map_stack") as Array
	_assert(ms_chk.size() == 3 and str(ms_chk[2]) == "cradon", "M3 map_stack pushes hierarchical map nodes")
	var popped_node: String = str(gs_ui.call("pop_map_node"))
	_assert(popped_node == "seine_saint_denis", "M3 pop_map_node returns parent node ('%s')" % popped_node)
	var uith_scr: GDScript = load("res://scripts/ui/ui_theme_factory.gd") as GDScript
	var gc_res: Color = uith_scr.call("get_gauge_color", "esprit", Color(0.2, 0.7, 0.4)) as Color
	_assert(gc_res.a > 0.0, "M3 UiThemeFactory.get_gauge_color returns valid Color")

	# Jalon M4 : EffectRegistry + scripts extraits de combat/UI
	for m4_path in [
		"res://scripts/systems/effect_registry.gd",
		"res://scripts/systems/combat_cover_system.gd",
		"res://scripts/systems/combat_snapshot_builder.gd",
		"res://scripts/systems/combat_event_scheduler.gd",
		"res://scripts/ui/timeline_rail_view.gd",
		"res://scripts/ui/combat_sheet_view.gd"
	]:
		var m4_scr: GDScript = load(m4_path) as GDScript
		_assert(m4_scr != null, "M4 helper script loads cleanly: %s" % m4_path)
	var eff_reg: GDScript = load("res://scripts/systems/effect_registry.gd") as GDScript
	eff_reg.call("clear_custom_handlers")
	eff_reg.call("register_condition", "m4_min_val", func(v: Variant, _ctx: Dictionary) -> Variant:
		if int(v) >= 5:
			return true
		return {"ok": false, "reason": "Trop petit"}
	)
	var cond_ok: Dictionary = eff_reg.call("evaluate_condition", {"m4_min_val": 7}, {}) as Dictionary
	var cond_ko: Dictionary = eff_reg.call("evaluate_condition", {"m4_min_val": 2}, {}) as Dictionary
	_assert(bool(cond_ok.get("ok", false)) and not bool(cond_ko.get("ok", true)) and str(cond_ko.get("reason", "")) == "Trop petit", "M4 EffectRegistry evaluates custom conditions cleanly")
	var eff_flag: Array = [false]
	eff_reg.call("register_effect", "m4_ping", func(v: Variant, ctx: Dictionary) -> void:
		eff_flag[0] = (str(ctx.get("source", "")) == "test" and int(v.get("amt", 0)) == 3)
	)
	var eff_ran: bool = bool(eff_reg.call("execute_effect", {"op": "m4_ping", "amt": 3}, {"source": "test"}))
	_assert(eff_ran and bool(eff_flag[0]), "M4 EffectRegistry executes custom effect opcodes cleanly")
	eff_reg.call("clear_custom_handlers")
	_assert(not bool(eff_reg.call("has_condition", "m4_min_val")) and not bool(eff_reg.call("has_effect", "m4_ping")), "M4 EffectRegistry.clear_custom_handlers resets all handlers")

	# Sélection d'équipe générique (roster_pick) sur ryker_ss3_reveil (4 PJ parmi 7)
	var def_scen_restore: String = str(dl_m3.call("get_default_scenario_id"))
	dl_m3.call("ensure_scenario_loaded", "ryker_ss3_reveil")
	var roster_ids: Array = dl_m3.call("get_selectable_roster_ids") as Array
	_assert(roster_ids.size() == 7, "Roster pick exposes 7 selectable PJ in ryker_ss3_reveil (got %d)" % roster_ids.size())
	gs_ui.call("start_scenario_session", {"scenario_id": "ryker_ss3_reveil", "selected_squad_ids": ["kyra", "kevin", "mistophe", "tromus"]})
	var picked_sq: Array = gs_ui.get("squad_members") as Array
	_assert(picked_sq == ["kyra", "kevin", "mistophe", "tromus"], "Roster pick sets exact chosen 4-member squad order")
	_assert(str(dl_m3.call("get_leader_char_id")) == "kyra", "Roster pick promotes 1st chosen member ('kyra') to runtime leader")
	dl_m3.call("ensure_scenario_loaded", def_scen_restore)
	gs_ui.call("reset_new_slice", {"scenario_id": def_scen_restore})
