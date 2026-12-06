## Registre unifié d'opcodes personnalisés (conditions et effets) partagé entre CombatEffectVM et DialogueRunner.
## Permet à un monde externe d'enregistrer ses propres briques via world_bootstrap.gd sans modifier le cœur du moteur.
class_name EffectRegistry
extends RefCounted

static var _custom_conditions: Dictionary = {}
static var _custom_effects: Dictionary = {}

## Enregistre une condition personnalisée : fn(val_or_cond: Variant, ctx: Dictionary) -> Variant (bool ou {"ok": bool, "reason": String}).
static func register_condition(op_name: String, fn: Callable) -> void:
	var key: String = op_name.strip_edges()
	if key != "" and fn.is_valid():
		_custom_conditions[key] = fn

## Enregistre un effet personnalisé : fn(eff_or_val: Variant, ctx: Dictionary) -> void (ou Dictionary de triggers).
static func register_effect(op_name: String, fn: Callable) -> void:
	var key: String = op_name.strip_edges()
	if key != "" and fn.is_valid():
		_custom_effects[key] = fn

static func has_condition(op_name: String) -> bool:
	return _custom_conditions.has(op_name)

static func has_effect(op_name: String) -> bool:
	return _custom_effects.has(op_name)

## Réinitialise tous les handlers enregistrés par un monde (appelé lors du changement de pack dans DataLoader).
static func clear_custom_handlers() -> void:
	_custom_conditions.clear()
	_custom_effects.clear()

## Évalue les conditions personnalisées présentes dans un dictionnaire `cond`.
## Retourne `{"ok": true, "reason": ""}` si tout passe, ou `{"ok": false, "reason": ...}` au premier échec.
static func evaluate_condition(cond: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	if _custom_conditions.is_empty() or cond.is_empty():
		return {"ok": true, "reason": ""}
	for k in cond.keys():
		var ks: String = str(k)
		if _custom_conditions.has(ks):
			var fn: Callable = _custom_conditions[ks] as Callable
			if fn.is_valid():
				var res: Variant = fn.call(cond.get(k), ctx)
				if res is Dictionary:
					var rd: Dictionary = res as Dictionary
					if not bool(rd.get("ok", true)):
						return {"ok": false, "reason": str(rd.get("reason", "Condition non remplie"))}
				elif res is bool and not bool(res):
					return {"ok": false, "reason": "Condition non remplie"}
	return {"ok": true, "reason": ""}

## Exécute un effet personnalisé (format { "op": "...", ... } ou dictionnaire de clés { "<op>": val }).
## Retourne true si au moins un handler personnalisé a été déclenché.
static func execute_effect(eff: Dictionary, ctx: Dictionary = {}) -> bool:
	if _custom_effects.is_empty() or eff.is_empty():
		return false
	var handled: bool = false
	var op: String = str(eff.get("op", "")).strip_edges()
	if op != "" and _custom_effects.has(op):
		var fn_op: Callable = _custom_effects[op] as Callable
		if fn_op.is_valid():
			fn_op.call(eff, ctx)
			handled = true
	for k in eff.keys():
		var ks: String = str(k)
		if ks != "op" and _custom_effects.has(ks):
			var fn_k: Callable = _custom_effects[ks] as Callable
			if fn_k.is_valid():
				fn_k.call(eff.get(k), ctx)
				handled = true
	return handled
