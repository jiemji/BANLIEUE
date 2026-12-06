## Ordonnanceur des événements chronologiques de combat (timed_events sur turn_count).
class_name CombatEventScheduler
extends RefCounted

static func process_timed_events(
	tl: Node,
	timed_events: Array[Dictionary],
	fired_events: Dictionary,
	turn_count: int
) -> bool:
	var unlocked_escape: bool = false
	for te in timed_events:
		var te_id: String = str(te.get("id", "timed_ev"))
		if fired_events.has(te_id):
			continue
		var req_t: int = int(te.get("trigger_turn_ticks", 6))
		if turn_count >= req_t:
			fired_events[te_id] = true
			if bool(te.get("unlocks_escape", false)):
				unlocked_escape = true
			var te_ctx: Dictionary = {
				"actor_id": "",
				"is_brilliant": false,
				"is_crit_success": false,
				"roll_bonus": 0,
				"scaled_active": false
			}
			tl.call("_execute_effect_bricks", te.get("effects", []), te_ctx)
			var te_log: String = str(te.get("log", ""))
			if te_log != "":
				tl.call("_push_log", te_log)
			tl.call("_emit_feedback", te_id, te_id, str(te.get("title", "Événement")), te_log, bool(te.get("shake", true)))
			var fx_id: String = str(te.get("stage_fx", ""))
			if fx_id != "":
				tl.stage_fx_triggered.emit(fx_id)
	return unlocked_escape
