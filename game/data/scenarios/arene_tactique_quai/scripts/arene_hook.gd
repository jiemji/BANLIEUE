## Hook scripté de démarrage de l'Arène Tactique Combat.
extends RefCounted

func on_encounter_start(_tl: Node, gs: Node, _dl: Node, _ctx: Dictionary) -> void:
	gs.call("set_flag", "arene_hook_fired", true)
