## Vue dédiée au rail supérieur de la Frise Chronologique (crans 0, +1, +2… et clés/transitions FLIP).
class_name TimelineRailView
extends RefCounted

static func make_box(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb

static func frise_key(ed: Dictionary) -> String:
	var k: String = str(ed.get("kind", ""))
	if k == "reinforcement":
		k = "ally"
	return "%s:%s" % [k, str(ed.get("id", ""))]

static func collect_prev_positions(cards: Array[Control]) -> Dictionary:
	var prev_x: Dictionary = {}
	var prev_index: Dictionary = {}
	var prev_tick: Dictionary = {}
	var prev_acting: Dictionary = {}
	for i in range(cards.size()):
		var old_card: Control = cards[i]
		if not is_instance_valid(old_card):
			continue
		var ok_key: String = str(old_card.get_meta("frise_key", ""))
		if ok_key == "":
			continue
		prev_x[ok_key] = float(old_card.get_meta("frise_slot_x", 0.0)) + old_card.position.x
		prev_index[ok_key] = int(old_card.get_meta("frise_index", i))
		prev_tick[ok_key] = int(old_card.get_meta("frise_tick", 0))
		prev_acting[ok_key] = bool(old_card.get_meta("frise_acting", false))
	return {
		"prev_x": prev_x,
		"prev_index": prev_index,
		"prev_tick": prev_tick,
		"prev_acting": prev_acting
	}

static func group_entries_by_tick(entries: Array) -> Dictionary:
	var by_tick: Dictionary = {}
	var max_tick: int = 4
	for ed_var in entries:
		if not (ed_var is Dictionary):
			continue
		var ed: Dictionary = ed_var as Dictionary
		var tk: int = maxi(0, int(ed.get("tick", 0)))
		max_tick = maxi(max_tick, tk)
		if not by_tick.has(tk):
			var arr: Array[Dictionary] = []
			by_tick[tk] = arr
		(by_tick[tk] as Array[Dictionary]).append(ed)
	return {"by_tick": by_tick, "max_tick": clampi(max_tick, 4, 14)}
