## Géométrie, pathfinding BFS et couverts tactiques purs sur la grille isométrique 8x8.
class_name CombatGridMath
extends RefCounted

## Distance de grille en cases (norme de Chebyshev : diagonale = 1 case).
static func grid_distance(ax: int, ay: int, bx: int, by: int) -> int:
	return maxi(absi(ax - bx), absi(ay - by))

## Indique si une case entière de la grille est libre et praticable.
static func is_cell_walkable(
	gx: int,
	gy: int,
	grid_w: int,
	grid_h: int,
	blocked_cells: Dictionary,
	allies: Array[Dictionary],
	enemies: Array[Dictionary],
	ignore_kind: String = "",
	ignore_id: String = ""
) -> bool:
	if gx < 0 or gx >= grid_w or gy < 1 or gy >= grid_h:
		return false
	if blocked_cells.has("%d,%d" % [gx, gy]):
		return false
	for a in allies:
		if not bool(a.get("present", false)):
			continue
		if ignore_kind == "ally" and str(a.get("char_id", "")) == ignore_id:
			continue
		if int(a.get("grid_x", -1)) == gx and int(a.get("grid_y", -1)) == gy:
			return false
	for e in enemies:
		if bool(e.get("defeated", false)):
			continue
		if ignore_kind == "enemy" and str(e.get("id", "")) == ignore_id:
			continue
		if int(e.get("grid_x", -1)) == gx and int(e.get("grid_y", -1)) == gy:
			return false
	return true

## Retourne les cases atteignables ("x,y" -> coût PM) par BFS 4 directions.
static func compute_reachable_cells(
	sx: int,
	sy: int,
	mp_left: int,
	grid_w: int,
	grid_h: int,
	blocked_cells: Dictionary,
	allies: Array[Dictionary],
	enemies: Array[Dictionary],
	actor_cid: String
) -> Dictionary:
	if mp_left <= 0 or sx < 0 or sy < 1:
		return {}
	var out: Dictionary = {}
	var visited: Dictionary = {"%d,%d" % [sx, sy]: 0}
	var queue: Array[Vector3i] = [Vector3i(sx, sy, 0)]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not queue.is_empty():
		var cur: Vector3i = queue[0]
		queue.remove_at(0)
		if cur.z >= mp_left:
			continue
		for dv in dirs:
			var nx: int = cur.x + dv.x
			var ny: int = cur.y + dv.y
			var nk: String = "%d,%d" % [nx, ny]
			var nc: int = cur.z + 1
			if visited.has(nk) and int(visited.get(nk, 999)) <= nc:
				continue
			if not is_cell_walkable(nx, ny, grid_w, grid_h, blocked_cells, allies, enemies, "ally", actor_cid):
				continue
			visited[nk] = nc
			out[nk] = nc
			queue.append(Vector3i(nx, ny, nc))
	return out

## Retourne la case libre adjacente à (target_x, target_y) la plus proche de (from_x, from_y).
static func find_closest_adjacent_cell(
	from_x: int,
	from_y: int,
	target_x: int,
	target_y: int,
	grid_w: int,
	grid_h: int,
	blocked_cells: Dictionary,
	allies: Array[Dictionary],
	enemies: Array[Dictionary],
	ignore_kind: String = "",
	ignore_id: String = ""
) -> Vector2i:
	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_score: int = 999999
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var cx: int = target_x + dx
			var cy: int = target_y + dy
			if not is_cell_walkable(cx, cy, grid_w, grid_h, blocked_cells, allies, enemies, ignore_kind, ignore_id):
				continue
			var md: int = absi(cx - from_x) + absi(cy - from_y)
			var sq: int = (cx - from_x) * (cx - from_x) + (cy - from_y) * (cy - from_y)
			var score: int = md * 100 + sq
			if score < best_score:
				best_score = score
				best_cell = Vector2i(cx, cy)
	return best_cell

## Trouve le premier emplacement libre par défaut pour un allié sur les rangées arrière.
static func find_first_free_ally_spawn_cell(
	grid_w: int,
	grid_h: int,
	blocked_cells: Dictionary,
	allies: Array[Dictionary],
	enemies: Array[Dictionary]
) -> Vector2i:
	for row_y in [6, 7, 5]:
		for col_x in [5, 3, 1, 6, 2, 4, 0, 7]:
			if is_cell_walkable(col_x, row_y, grid_w, grid_h, blocked_cells, allies, enemies):
				return Vector2i(col_x, row_y)
	return Vector2i(3, 6)

## Retourne le meilleur couvert tactique actif sur une case donnée.
static func get_cover_at_cell(gx: int, gy: int, cover_tiles: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {"in_cover": false, "label": "", "defense_bonus": 0, "moral_absorb": 0}
	if gx < 0 or gy < 1:
		return best
	var best_score: int = 0
	for cov in cover_tiles:
		var cx_c: int = int(cov.get("x", -1))
		var cy_c: int = int(cov.get("y", -1))
		var blocks_mv: bool = bool(cov.get("blocks_movement", false))
		var applies: bool = (cx_c == gx and cy_c == gy and not blocks_mv) or (blocks_mv and grid_distance(gx, gy, cx_c, cy_c) == 1)
		if not applies:
			continue
		var def_b: int = maxi(0, int(cov.get("defense_bonus", 1)))
		var mor_a: int = maxi(0, int(cov.get("moral_absorb", 2)))
		var sc: int = def_b * 10 + mor_a
		if sc > best_score:
			best_score = sc
			best = {
				"in_cover": true,
				"label": str(cov.get("label", "Couvert")),
				"defense_bonus": def_b,
				"moral_absorb": mor_a
			}
	return best

## Calcule la nouvelle case d'une entité avançant vers une cible (jusqu'à max_steps).
static func compute_move_toward(
	from_x: int,
	from_y: int,
	target_x: int,
	target_y: int,
	max_steps: int,
	grid_w: int,
	grid_h: int,
	blocked_cells: Dictionary,
	allies: Array[Dictionary],
	enemies: Array[Dictionary],
	ignore_kind: String,
	ignore_id: String
) -> Vector2i:
	var cur_x: int = from_x
	var cur_y: int = from_y
	for _s in range(max_steps):
		if grid_distance(cur_x, cur_y, target_x, target_y) <= 1:
			break
		var best_x: int = cur_x
		var best_y: int = cur_y
		var best_md: int = absi(cur_x - target_x) + absi(cur_y - target_y)
		for dv in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			var nx: int = cur_x + dv.x
			var ny: int = cur_y + dv.y
			if not is_cell_walkable(nx, ny, grid_w, grid_h, blocked_cells, allies, enemies, ignore_kind, ignore_id):
				continue
			var md: int = absi(nx - target_x) + absi(ny - target_y)
			if md < best_md:
				best_md = md
				best_x = nx
				best_y = ny
		if best_x == cur_x and best_y == cur_y:
			break
		cur_x = best_x
		cur_y = best_y
	return Vector2i(cur_x, cur_y)
