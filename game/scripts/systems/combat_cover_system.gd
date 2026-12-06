## Système de gestion des couverts tactiques (lecture, absorption de dégâts, recherche de position d'abri IA).
class_name CombatCoverSystem
extends RefCounted

const CombatGridMathScript: GDScript = preload("res://scripts/systems/combat_grid_math.gd")

static func get_cover_at_cell(gx: int, gy: int, cover_tiles: Array[Dictionary]) -> Dictionary:
	return CombatGridMathScript.get_cover_at_cell(gx, gy, cover_tiles)

static func compute_cover_absorbed_delta(cov_info: Dictionary, delta: int) -> Dictionary:
	var final_delta: int = delta
	var absorbed: int = 0
	var lbl: String = ""
	if delta < 0 and bool(cov_info.get("in_cover", false)):
		var cov_abs: int = mini(1, int(cov_info.get("moral_absorb", 1)))
		if cov_abs > 0 and final_delta < -1:
			final_delta = mini(-1, final_delta + cov_abs)
			absorbed = cov_abs
			lbl = str(cov_info.get("label", "Abri"))
	return {"delta": final_delta, "absorbed": absorbed, "label": lbl}

static func find_tactical_cover_cell(
	ex: int,
	ey: int,
	tx: int,
	ty: int,
	max_steps: int,
	enemy_id: String,
	grid_w: int,
	grid_h: int,
	cover_tiles: Array[Dictionary],
	blocked_cells: Dictionary,
	allies: Array[Dictionary],
	enemies: Array[Dictionary]
) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_sc: int = -999
	for cov in cover_tiles:
		var cx: int = int(cov.get("x", 0))
		var cy: int = int(cov.get("y", 1))
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				if not bool(cov.get("blocks_movement", false)) and (dx != 0 or dy != 0):
					continue
				var nx: int = clampi(cx + dx, 0, grid_w - 1)
				var ny: int = clampi(cy + dy, 1, grid_h - 1)
				if not CombatGridMathScript.is_cell_walkable(nx, ny, grid_w, grid_h, blocked_cells, allies, enemies, "enemy", enemy_id):
					continue
				var step_d: int = abs(nx - ex) + abs(ny - ey)
				if step_d > max_steps:
					continue
				var tgt_d: int = CombatGridMathScript.grid_distance(nx, ny, tx, ty)
				if tgt_d < 2 or tgt_d > 5:
					continue
				var sc: int = 20 - step_d * 3 + (6 if tgt_d >= 3 else 0)
				if sc > best_sc:
					best_sc = sc
					best = Vector2i(nx, ny)
	return best
