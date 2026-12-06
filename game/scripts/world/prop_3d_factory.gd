## Fabrique d'environnements et de mobilier 3D Ligne Claire pour les intérieurs N4.
class_name Prop3DFactory
extends RefCounted

const CELL_SIZE: float = 1.6
const ToonPropMaterial: ShaderMaterial = preload("res://shaders/toon_prop_3d_material.tres")
const BackdropProjectedShader: Shader = preload("res://shaders/backdrop_projected_3d.gdshader")

static func grid_to_world(gx: float, gy: float, grid_w: int, grid_h: int) -> Vector3:
	var wx: float = (gx - float(grid_w) * 0.5) * CELL_SIZE
	var wz: float = (gy - float(grid_h) * 0.5) * CELL_SIZE
	return Vector3(wx, 0.0, wz)

static func world_to_grid(wpos: Vector3, grid_w: int, grid_h: int) -> Vector2:
	var gx: float = wpos.x / CELL_SIZE + float(grid_w) * 0.5
	var gy: float = wpos.z / CELL_SIZE + float(grid_h) * 0.5
	return Vector2(gx, gy)

static func _add_part(
	parent: Node3D,
	mesh: Mesh,
	pos: Vector3,
	rot_deg: Vector3,
	col: Color,
	surface_params: Vector4 = Vector4(0.0, 1.0, 0.25, 0.85),
	emission_col: Color = Color.BLACK,
	emission_str: float = 0.0,
	outline_scale: float = 1.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = ToonPropMaterial
	mi.cast_shadow = cast_shadow
	mi.set_instance_shader_parameter(&"albedo_color", col)
	mi.set_instance_shader_parameter(&"emission_tint", emission_col)
	mi.set_instance_shader_parameter(&"emission_strength", emission_str)
	mi.set_instance_shader_parameter(&"surface_params", surface_params)
	mi.set_instance_shader_parameter(&"outline_color", Color(0.05, 0.05, 0.07, 1.0))
	mi.set_instance_shader_parameter(&"outline_scale", outline_scale)
	parent.add_child(mi)
	return mi

static func _make_box(size: Vector3) -> BoxMesh:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	return m

static func _make_cyl(top_r: float, bot_r: float, h: float, segs: int = 14) -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	return m

static func _make_sphere(r: float, segs: int = 12) -> SphereMesh:
	var m: SphereMesh = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = 8
	return m

static func build_camera_projected_backdrop(
	root: Node3D,
	loc: Dictionary,
	grid_w: int,
	grid_h: int,
	tile_w: float,
	tile_h: float,
	is_night: bool
) -> Dictionary:
	var render_mode: String = str(loc.get("render_mode", "backdrop"))
	var backdrop_path: String = str(loc.get("backdrop", ""))
	if render_mode != "backdrop" or backdrop_path == "":
		return {}
	var backdrop_tex: Texture2D = DataLoader.load_texture_safe(backdrop_path)
	if backdrop_tex == null:
		return {}

	for child in root.get_children():
		child.queue_free()

	var iso_origin: Vector2 = Vector2(455.0, 210.0)
	if not (grid_w == 8 and grid_h == 8):
		var mid_rx: float = float(grid_w - grid_h) * tile_w * 0.25
		var mid_ry: float = float(grid_w + grid_h) * tile_h * 0.25
		iso_origin = Vector2(455.0 - mid_rx, 387.0 - mid_ry)

	var draw_rect: Rect2 = _compute_backdrop_rect(backdrop_tex, grid_w, grid_h, tile_w, tile_h, iso_origin)
	var tex_size: Vector2 = backdrop_tex.get_size()
	var scale_xy: Vector2 = Vector2(draw_rect.size.x / maxf(tex_size.x, 1.0), draw_rect.size.y / maxf(tex_size.y, 1.0))
	var grid_center_2d: Vector2 = iso_origin + Vector2(float(grid_w - grid_h) * tile_w * 0.25, float(grid_w + grid_h) * tile_h * 0.25)

	var px_per_meter: float = (tile_w * 0.5) / (CELL_SIZE * 0.7071067811865476)
	var cam_basis: Basis = Basis.from_euler(Vector3(deg_to_rad(-30.0), deg_to_rad(45.0), 0.0), EULER_ORDER_YXZ)
	var vec_r: Vector3 = cam_basis.x
	var vec_u: Vector3 = cam_basis.y
	var vec_b: Vector3 = cam_basis.z

	var bmat: ShaderMaterial = ShaderMaterial.new()
	bmat.shader = BackdropProjectedShader
	bmat.set_shader_parameter(&"backdrop_tex", backdrop_tex)
	bmat.set_shader_parameter(&"tint_color", Color(0.68, 0.72, 0.84, 1.0) if is_night else Color.WHITE)

	# 1. Plan de fond projeté (t = -22.0 derrière tout le plateau)
	var bg_st: SurfaceTool = SurfaceTool.new()
	bg_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bg_corners: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(tex_size.x, 0.0),
		Vector2(tex_size.x, tex_size.y),
		Vector2(0.0, tex_size.y)
	]
	var bg_uvs: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0)
	]
	var bg_pts: Array[Vector3] = []
	for ci in range(4):
		bg_pts.append(_px_to_cam_ray_point(bg_corners[ci], draw_rect, scale_xy, grid_center_2d, px_per_meter, vec_r, vec_u, vec_b, -22.0))
	for tri_idx in [0, 1, 2, 0, 2, 3]:
		bg_st.set_uv(bg_uvs[tri_idx])
		bg_st.add_vertex(bg_pts[tri_idx])
	var bg_mi: MeshInstance3D = MeshInstance3D.new()
	bg_mi.mesh = bg_st.commit()
	bg_mi.material_override = bmat
	bg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bg_mi)

	# 2. Occluders 3D projetés (écrivent dans le DEPTH_TEXTURE pour tri diagonal exact + X-Ray GPU)
	var occ_nodes: Array[MeshInstance3D] = []
	var occ_list_var: Variant = loc.get("occluders", [])
	if occ_list_var is Array:
		for ov in (occ_list_var as Array):
			if not (ov is Dictionary):
				continue
			var od: Dictionary = ov as Dictionary
			var poly_px_var: Variant = od.get("polygon_px", [])
			if not (poly_px_var is Array) or (poly_px_var as Array).size() < 3:
				continue
			var poly_2d: PackedVector2Array = PackedVector2Array()
			for pt_var in (poly_px_var as Array):
				if pt_var is Array and (pt_var as Array).size() >= 2:
					var pa: Array = pt_var as Array
					poly_2d.append(Vector2(float(pa[0]), float(pa[1])))
			if poly_2d.size() < 3:
				continue
			var tri_indices: PackedInt32Array = Geometry2D.triangulate_polygon(poly_2d)
			if tri_indices.is_empty():
				continue

			var is_front: bool = bool(od.get("always_front", false))
			var plane_a: Vector3 = Vector3.ZERO
			var plane_n: Vector3 = vec_b
			var fallback_t: float = 18.0
			if not is_front:
				var base_pair: Array[Vector2] = _resolve_occluder_baseline_px(od, poly_2d)
				var w_a: Vector3 = _px_to_floor_world(base_pair[0], draw_rect, scale_xy, iso_origin, tile_w, tile_h, grid_w, grid_h)
				var w_b: Vector3 = _px_to_floor_world(base_pair[1], draw_rect, scale_xy, iso_origin, tile_w, tile_h, grid_w, grid_h)
				var dir_xz: Vector3 = Vector3(w_b.x - w_a.x, 0.0, w_b.z - w_a.z)
				if dir_xz.length() > 0.05:
					plane_a = w_a
					plane_n = Vector3(-dir_xz.z, 0.0, dir_xz.x).normalized()
					fallback_t = ((w_a + w_b) * 0.5).dot(vec_b)
				else:
					fallback_t = w_a.dot(vec_b)

			var occ_st: SurfaceTool = SurfaceTool.new()
			occ_st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for idx_v in tri_indices:
				var px_pt: Vector2 = poly_2d[idx_v]
				var wx: float = draw_rect.position.x + px_pt.x * scale_xy.x
				var wy: float = draw_rect.position.y + px_pt.y * scale_xy.y
				var u_m: float = (wx - grid_center_2d.x) / px_per_meter
				var v_m: float = -(wy - grid_center_2d.y) / px_per_meter
				var ray_base: Vector3 = vec_r * u_m + vec_u * v_m
				var t_val: float = fallback_t
				if not is_front:
					var denom: float = vec_b.dot(plane_n)
					if absf(denom) > 0.08:
						t_val = clampf((plane_a - ray_base).dot(plane_n) / denom, -18.0, 16.0)
				occ_st.set_uv(Vector2(px_pt.x / maxf(tex_size.x, 1.0), px_pt.y / maxf(tex_size.y, 1.0)))
				occ_st.add_vertex(ray_base + vec_b * t_val)

			var occ_mi: MeshInstance3D = MeshInstance3D.new()
			occ_mi.mesh = occ_st.commit()
			occ_mi.material_override = bmat
			occ_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(occ_mi)
			occ_nodes.append(occ_mi)

	var lights: Array[OmniLight3D] = []
	_spawn_location_lights(root, loc, grid_w, grid_h, is_night, lights)
	return {
		"is_backdrop": true,
		"backdrop_mat": bmat,
		"px_per_meter": px_per_meter,
		"grid_center_2d": grid_center_2d,
		"iso_origin": iso_origin,
		"draw_rect": draw_rect,
		"occluder_nodes": occ_nodes,
		"lights": lights
	}

static func _px_to_cam_ray_point(
	px_pt: Vector2,
	draw_rect: Rect2,
	scale_xy: Vector2,
	grid_center_2d: Vector2,
	px_per_meter: float,
	vec_r: Vector3,
	vec_u: Vector3,
	vec_b: Vector3,
	t_val: float
) -> Vector3:
	var wx: float = draw_rect.position.x + px_pt.x * scale_xy.x
	var wy: float = draw_rect.position.y + px_pt.y * scale_xy.y
	var u_m: float = (wx - grid_center_2d.x) / px_per_meter
	var v_m: float = -(wy - grid_center_2d.y) / px_per_meter
	return vec_r * u_m + vec_u * v_m + vec_b * t_val

static func _px_to_floor_world(
	px_pt: Vector2,
	draw_rect: Rect2,
	scale_xy: Vector2,
	iso_origin: Vector2,
	tile_w: float,
	tile_h: float,
	grid_w: int,
	grid_h: int
) -> Vector3:
	var wx: float = draw_rect.position.x + px_pt.x * scale_xy.x
	var wy: float = draw_rect.position.y + px_pt.y * scale_xy.y
	var rel: Vector2 = Vector2(wx, wy) - iso_origin
	var hw: float = tile_w * 0.5
	var hh: float = tile_h * 0.5
	var gx: float = (rel.x / hw + rel.y / hh) * 0.5
	var gy: float = (rel.y / hh - rel.x / hw) * 0.5
	return grid_to_world(gx, gy, grid_w, grid_h)

static func _resolve_occluder_baseline_px(od: Dictionary, poly_2d: PackedVector2Array) -> Array[Vector2]:
	var base_v: Variant = od.get("baseline_px", [])
	if base_v is Array and (base_v as Array).size() >= 2:
		var ba: Array = base_v as Array
		if ba[0] is Array and ba[1] is Array:
			var p0a: Array = ba[0] as Array
			var p1a: Array = ba[1] as Array
			return [Vector2(float(p0a[0]), float(p0a[1])), Vector2(float(p1a[0]), float(p1a[1]))]
	var min_x: float = poly_2d[0].x
	var max_x: float = poly_2d[0].x
	for pt in poly_2d:
		min_x = minf(min_x, pt.x)
		max_x = maxf(max_x, pt.x)
	var span_x: float = maxf(max_x - min_x, 1.0)
	var bl: Vector2 = poly_2d[0]
	var br: Vector2 = poly_2d[0]
	var bl_y: float = -99999.0
	var br_y: float = -99999.0
	for pt2 in poly_2d:
		if pt2.x <= min_x + span_x * 0.38 and pt2.y > bl_y:
			bl_y = pt2.y
			bl = pt2
		if pt2.x >= max_x - span_x * 0.38 and pt2.y > br_y:
			br_y = pt2.y
			br = pt2
	return [bl, br]

static func _compute_backdrop_rect(backdrop_tex: Texture2D, grid_w: int, grid_h: int, tile_w: float, tile_h: float, iso_origin: Vector2) -> Rect2:
	if grid_w == 8 and grid_h == 8:
		var avail: Rect2 = Rect2(20.0, 56.0, 888.0, 650.0)
		var tex_size: Vector2 = backdrop_tex.get_size()
		var scale_fit: float = minf(avail.size.x / maxf(tex_size.x, 1.0), avail.size.y / maxf(tex_size.y, 1.0))
		var draw_size: Vector2 = tex_size * scale_fit
		var draw_pos: Vector2 = avail.position + (avail.size - draw_size) * 0.5
		return Rect2(draw_pos, draw_size)
	var hw: float = tile_w * 0.5
	var hh: float = tile_h * 0.5
	var c_left_x: float = iso_origin.x - float(grid_h) * hw
	var c_right_x: float = iso_origin.x + float(grid_w) * hw
	var c_top_y: float = iso_origin.y
	var c_bot_y: float = iso_origin.y + float(grid_w + grid_h) * hh
	var span_w: float = (c_right_x - c_left_x) * 1.25
	var tex_sz: Vector2 = backdrop_tex.get_size()
	var span_h: float = span_w * (tex_sz.y / maxf(tex_sz.x, 1.0))
	var cx: float = (c_left_x + c_right_x) * 0.5
	var cy: float = (c_top_y + c_bot_y) * 0.5 - 24.0
	return Rect2(Vector2(cx - span_w * 0.5, cy - span_h * 0.5), Vector2(span_w, span_h))

static func build_room_diorama(
	root: Node3D,
	loc: Dictionary,
	grid_w: int,
	grid_h: int,
	is_night: bool,
	blocked_cells: Dictionary
) -> Dictionary:
	for child in root.get_children():
		child.queue_free()

	var prop_entries: Array[Dictionary] = []
	var lights: Array[OmniLight3D] = []

	var scene_3d_path: String = str(loc.get("scene_3d", ""))
	if scene_3d_path != "" and ResourceLoader.exists(scene_3d_path):
		var ps: PackedScene = load(scene_3d_path) as PackedScene
		if ps != null:
			var inst: Node = ps.instantiate()
			if inst is Node3D:
				_apply_toon_recursive(inst as Node3D)
				root.add_child(inst)
				_spawn_location_lights(root, loc, grid_w, grid_h, is_night, lights)
				return {"prop_entries": prop_entries, "lights": lights}

	var total_w: float = float(grid_w) * CELL_SIZE
	var total_d: float = float(grid_h) * CELL_SIZE
	var day_bg: Color = Color.html(str(loc.get("day_tint", "#cfc6b4")))
	var night_bg: Color = Color.html(str(loc.get("night_tint", "#1f222c")))
	var bg_col: Color = night_bg if is_night else day_bg

	# 1. Socle béton maquette BD épais sous le plateau
	var plinth_d: Color = day_bg.darkened(0.42)
	var plinth_n: Color = night_bg.darkened(0.50)
	var plinth: MeshInstance3D = _add_part(
		root,
		_make_box(Vector3(total_w + 0.72, 0.56, total_d + 0.72)),
		Vector3(0.0, -0.30, 0.0),
		Vector3.ZERO,
		plinth_n if is_night else plinth_d,
		Vector4(0.0, 0.8, 0.35, 0.90),
		Color.BLACK,
		0.0,
		1.05,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	prop_entries.append({"node": plinth, "day": plinth_d, "night": plinth_n})

	# 2. Dalles de sol béton/pierre texturées BD (fusionnées en 1 seul ArrayMesh pour 1 seul draw call)
	var rail_rows: Array[int] = []
	var rail_day_col: Color = Color(0.38, 0.40, 0.44)
	var rail_night_col: Color = Color(0.20, 0.22, 0.26)
	var fx_list_var: Variant = loc.get("ambient_fx", [])
	if fx_list_var is Array:
		for fxv in (fx_list_var as Array):
			if fxv is Dictionary and str((fxv as Dictionary).get("type", "")) == "rail_tint":
				var fxd: Dictionary = fxv as Dictionary
				var rows_v: Variant = fxd.get("rows", [])
				if rows_v is Array:
					for rv in (rows_v as Array):
						rail_rows.append(int(rv))
				if str(fxd.get("day_color", "")) != "":
					rail_day_col = Color.html(str(fxd.get("day_color", "")))
				if str(fxd.get("night_color", "")) != "":
					rail_night_col = Color.html(str(fxd.get("night_color", "")))

	var zones_var: Variant = loc.get("zones", [])
	var floor_mesh_day: ArrayMesh = _build_floor_grid_mesh(grid_w, grid_h, zones_var, rail_rows, rail_day_col, day_bg, false)
	var floor_mesh_night: ArrayMesh = _build_floor_grid_mesh(grid_w, grid_h, zones_var, rail_rows, rail_night_col, night_bg, true)
	var floor_mi: MeshInstance3D = _add_part(
		root,
		floor_mesh_night if is_night else floor_mesh_day,
		Vector3.ZERO,
		Vector3.ZERO,
		Color.WHITE,
		Vector4(0.0, 1.1, 0.45, 0.38),
		Color.BLACK,
		0.0,
		0.0,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	prop_entries.append({"node": floor_mi, "day": Color.WHITE, "night": Color.WHITE, "mesh_day": floor_mesh_day, "mesh_night": floor_mesh_night})

	# 3. Cutaway architectural en L + habillage mural si wall_back présent
	var props_var: Variant = loc.get("props", [])
	var has_wall_back: bool = false
	var has_workshop_props: bool = false
	var wall_day: Color = Color(0.68, 0.65, 0.60)
	var wall_night: Color = Color(0.28, 0.30, 0.36)
	if props_var is Array:
		for pv0 in (props_var as Array):
			if pv0 is Dictionary:
				var pd0: Dictionary = pv0 as Dictionary
				var pt0: String = str(pd0.get("type", ""))
				if pt0 == "wall_back":
					has_wall_back = true
					var pdef0: Dictionary = DataLoader.get_prop_def(pt0)
					var dh0: String = str(pd0.get("day_color", str(pdef0.get("day_color", "#aba59a"))))
					var nh0: String = str(pd0.get("night_color", str(pdef0.get("night_color", "#363844"))))
					if dh0 != "":
						wall_day = Color.html(dh0).lightened(0.14)
					if nh0 != "":
						wall_night = Color.html(nh0)
				elif pt0 == "workbench" or pt0 == "mob":
					has_workshop_props = true

	if has_wall_back:
		_build_cutaway_walls(root, total_w, total_d, wall_day, wall_night, is_night, has_workshop_props, prop_entries, lights)
	else:
		# Bordures basses propres pour scènes ouvertes (quai RER, etc.)
		var rim_h: float = 0.14
		var rim_d: Color = day_bg.darkened(0.28)
		var rim_n: Color = night_bg.darkened(0.32)
		var rim_front: MeshInstance3D = _add_part(root, _make_box(Vector3(total_w + 0.16, rim_h, 0.10)), Vector3(0.0, rim_h * 0.5, total_d * 0.5 + 0.05), Vector3.ZERO, rim_n if is_night else rim_d, Vector4(0.0, 1.0, 0.3, 0.85))
		prop_entries.append({"node": rim_front, "day": rim_d, "night": rim_n})

	# 4. Props 3D depuis loc.props
	if props_var is Array:
		for pv in (props_var as Array):
			if pv is Dictionary:
				var pd: Dictionary = pv as Dictionary
				if str(pd.get("type", "")) == "wall_back":
					continue
				build_prop_3d(root, pd, grid_w, grid_h, is_night, prop_entries, lights)

	# 5. Lumières du lieu
	_spawn_location_lights(root, loc, grid_w, grid_h, is_night, lights)
	return {"prop_entries": prop_entries, "lights": lights}

static func _build_cutaway_walls(
	root: Node3D,
	total_w: float,
	total_d: float,
	wall_day: Color,
	wall_night: Color,
	is_night: bool,
	has_workshop_props: bool,
	prop_entries: Array[Dictionary],
	lights: Array[OmniLight3D]
) -> void:
	var wh: float = 2.68
	var wt: float = 0.38
	var wcol: Color = wall_night if is_night else wall_day
	var cap_d: Color = wall_day.lightened(0.18)
	var cap_n: Color = wall_night.lightened(0.16)
	var cap_col: Color = cap_n if is_night else cap_d

	# Mur Nord (-Z)
	var wn: MeshInstance3D = _add_part(root, _make_box(Vector3(total_w + wt * 2.0, wh, wt)), Vector3(0.0, wh * 0.5, -total_d * 0.5 - wt * 0.5), Vector3.ZERO, wcol, Vector4(0.0, 0.75, 0.40, 0.90))
	var wn_cap: MeshInstance3D = _add_part(root, _make_box(Vector3(total_w + wt * 2.02, 0.08, wt + 0.02)), Vector3(0.0, wh + 0.04, -total_d * 0.5 - wt * 0.5), Vector3.ZERO, cap_col, Vector4(0.0, 1.0, 0.15, 0.95))
	prop_entries.append({"node": wn, "day": wall_day, "night": wall_night})
	prop_entries.append({"node": wn_cap, "day": cap_d, "night": cap_n})

	# Mur Ouest (-X)
	var ww: MeshInstance3D = _add_part(root, _make_box(Vector3(wt, wh, total_d)), Vector3(-total_w * 0.5 - wt * 0.5, wh * 0.5, 0.0), Vector3.ZERO, wcol, Vector4(0.0, 0.75, 0.40, 0.90))
	var ww_cap: MeshInstance3D = _add_part(root, _make_box(Vector3(wt + 0.02, 0.08, total_d + 0.02)), Vector3(-total_w * 0.5 - wt * 0.5, wh + 0.04, 0.0), Vector3.ZERO, cap_col, Vector4(0.0, 1.0, 0.15, 0.95))
	prop_entries.append({"node": ww, "day": wall_day, "night": wall_night})
	prop_entries.append({"node": ww_cap, "day": cap_d, "night": cap_n})

	# Amorces de murs cutaway avant (gauche + droite avec passage) façon maquette BD
	var stub_front_l: MeshInstance3D = _add_part(root, _make_box(Vector3(wt, wh * 0.82, 0.86)), Vector3(-total_w * 0.5 - wt * 0.5, wh * 0.41, total_d * 0.5 - 0.12), Vector3.ZERO, wcol, Vector4(0.0, 0.75, 0.35, 0.90))
	var stub_front_r: MeshInstance3D = _add_part(root, _make_box(Vector3(wt, wh * 0.88, 2.2)), Vector3(total_w * 0.5 + wt * 0.5, wh * 0.44, -total_d * 0.5 + 1.1), Vector3.ZERO, wcol, Vector4(0.0, 0.75, 0.35, 0.90))
	var pillar_cut: MeshInstance3D = _add_part(root, _make_box(Vector3(0.52, 0.78, 0.52)), Vector3(-0.3, 0.39, total_d * 0.5 + 0.18), Vector3.ZERO, cap_col, Vector4(0.0, 0.9, 0.30, 0.92))
	prop_entries.append({"node": stub_front_l, "day": wall_day, "night": wall_night})
	prop_entries.append({"node": stub_front_r, "day": wall_day, "night": wall_night})
	prop_entries.append({"node": pillar_cut, "day": cap_d, "night": cap_n})

	# Habillage mural générique BD (affiches, étagère, néon, panneau outils si atelier)
	var wall_z: float = -total_d * 0.5 + 0.04
	var poster1_d: Color = Color(0.84, 0.42, 0.24)
	var poster1_n: Color = Color(0.48, 0.24, 0.16)
	var p1: MeshInstance3D = _add_part(root, _make_box(Vector3(0.85, 1.08, 0.04)), Vector3(-total_w * 0.24, 1.62, wall_z), Vector3.ZERO, poster1_n if is_night else poster1_d, Vector4(4.0, 1.0, 0.2, 0.95))
	var poster2_d: Color = Color(0.28, 0.54, 0.78)
	var poster2_n: Color = Color(0.18, 0.32, 0.48)
	var p2: MeshInstance3D = _add_part(root, _make_box(Vector3(0.76, 0.96, 0.04)), Vector3(total_w * 0.28, 1.56, wall_z), Vector3.ZERO, poster2_n if is_night else poster2_d, Vector4(4.0, 1.0, 0.2, 0.95))
	prop_entries.append({"node": p1, "day": poster1_d, "night": poster1_n})
	prop_entries.append({"node": p2, "day": poster2_d, "night": poster2_n})

	if has_workshop_props:
		# Panneau d'outils bois + clés métalliques sur le mur du fond
		var peg_d: Color = Color(0.74, 0.56, 0.36)
		var peg_n: Color = Color(0.42, 0.32, 0.22)
		var peg: MeshInstance3D = _add_part(root, _make_box(Vector3(2.2, 1.05, 0.06)), Vector3(0.2, 1.68, wall_z), Vector3.ZERO, peg_n if is_night else peg_d, Vector4(2.0, 1.2, 0.3, 0.95))
		prop_entries.append({"node": peg, "day": peg_d, "night": peg_n})
		for ti in range(5):
			var tx: float = -0.65 + float(ti) * 0.42
			var tool_c: Color = Color(0.76, 0.78, 0.82)
			var tool_mi: MeshInstance3D = _add_part(root, _make_box(Vector3(0.10, 0.52, 0.05)), Vector3(tx, 1.70, wall_z + 0.04), Vector3.ZERO, tool_c, Vector4(4.0, 1.0, 0.1, 0.85))
			prop_entries.append({"node": tool_mi, "day": tool_c, "night": tool_c.darkened(0.3)})

		# Néon mural gauche (-X) au-dessus de l'établi
		var neon_x: float = -total_w * 0.5 + 0.10
		var neon_fix: MeshInstance3D = _add_part(root, _make_box(Vector3(0.14, 0.10, 1.8)), Vector3(neon_x, 2.15, -1.2), Vector3.ZERO, Color(0.88, 0.94, 0.96), Vector4(4.0, 1.0, 0.0, 0.8), Color(0.95, 0.98, 1.0), 1.3)
		prop_entries.append({"node": neon_fix, "day": Color(0.88, 0.94, 0.96), "night": Color(0.95, 0.90, 0.72), "day_em": 1.1, "night_em": 1.7})
		var nl: OmniLight3D = OmniLight3D.new()
		nl.position = Vector3(neon_x + 0.65, 2.0, -1.2)
		nl.light_color = Color(0.95, 0.96, 1.0) if not is_night else Color(1.0, 0.74, 0.42)
		nl.omni_range = 6.5
		nl.set_meta("base_energy", 1.1)
		nl.light_energy = 1.4 if is_night else 0.9
		root.add_child(nl)
		lights.append(nl)

static func update_room_night_state(room_refs: Dictionary, is_night: bool) -> void:
	if bool(room_refs.get("is_backdrop", false)):
		var bmat_v: Variant = room_refs.get("backdrop_mat", null)
		if bmat_v is ShaderMaterial:
			var tint_c: Color = Color(0.68, 0.72, 0.84, 1.0) if is_night else Color.WHITE
			(bmat_v as ShaderMaterial).set_shader_parameter(&"tint_color", tint_c)
		var lights_bd: Variant = room_refs.get("lights", [])
		if lights_bd is Array:
			for lv0 in (lights_bd as Array):
				if lv0 is OmniLight3D and is_instance_valid(lv0 as Node):
					var omni0: OmniLight3D = lv0 as OmniLight3D
					var base_e0: float = float(omni0.get_meta("base_energy", 1.1))
					omni0.light_energy = base_e0 * (1.55 if is_night else 0.72)
		return
	var entries_v: Variant = room_refs.get("prop_entries", [])
	if entries_v is Array:
		for ev in (entries_v as Array):
			if not (ev is Dictionary):
				continue
			var ed: Dictionary = ev as Dictionary
			var mi_v: Variant = ed.get("node", null)
			if mi_v is MeshInstance3D and is_instance_valid(mi_v as Node):
				var mi: MeshInstance3D = mi_v as MeshInstance3D
				if ed.has("mesh_day") and ed.has("mesh_night"):
					mi.mesh = (ed.get("mesh_night") as Mesh) if is_night else (ed.get("mesh_day") as Mesh)
				var col: Color = (ed.get("night", Color.WHITE) as Color) if is_night else (ed.get("day", Color.WHITE) as Color)
				mi.set_instance_shader_parameter(&"albedo_color", col)
				if ed.has("night_em") or ed.has("day_em"):
					var em_str: float = float(ed.get("night_em", 0.0)) if is_night else float(ed.get("day_em", 0.0))
					mi.set_instance_shader_parameter(&"emission_strength", em_str)
	var lights_v: Variant = room_refs.get("lights", [])
	if lights_v is Array:
		for lv in (lights_v as Array):
			if lv is OmniLight3D and is_instance_valid(lv as Node):
				var omni: OmniLight3D = lv as OmniLight3D
				var base_e: float = float(omni.get_meta("base_energy", 1.1))
				omni.light_energy = base_e * (1.55 if is_night else 0.72)

static func _spawn_location_lights(root: Node3D, loc: Dictionary, grid_w: int, grid_h: int, is_night: bool, out_lights: Array[OmniLight3D]) -> void:
	var raw_lights: Variant = loc.get("lights", [])
	if raw_lights is Array:
		for lv in (raw_lights as Array):
			if not (lv is Dictionary):
				continue
			var ld: Dictionary = lv as Dictionary
			var lpos: Vector3 = grid_to_world(float(ld.get("grid_x", 4.0)), float(ld.get("grid_y", 4.0)), grid_w, grid_h)
			var omni: OmniLight3D = OmniLight3D.new()
			omni.position = lpos + Vector3(0.0, 2.35, 0.0)
			var strength: float = float(ld.get("strength", 1.0))
			var col_hex: String = str(ld.get("color_hex", "#ffbe73"))
			omni.light_color = Color.html(col_hex) if col_hex != "" else Color(1.0, 0.78, 0.48)
			omni.omni_range = clampf(float(ld.get("radius", 300.0)) / 36.0, 4.5, 14.0)
			var base_e: float = clampf(strength * 1.35, 0.4, 2.8)
			omni.set_meta("base_energy", base_e)
			omni.light_energy = base_e * (1.55 if is_night else 0.72)
			omni.shadow_enabled = false
			root.add_child(omni)
			out_lights.append(omni)

static func _build_floor_grid_mesh(
	grid_w: int,
	grid_h: int,
	zones_var: Variant,
	rail_rows: Array[int],
	rail_col: Color,
	fallback_col: Color,
	is_night: bool
) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gy in range(grid_h):
		for gx in range(grid_w):
			var c: Color = _zone_tint_at(gx, gy, zones_var, is_night, fallback_col)
			if (gx + gy) % 2 == 0:
				c = c.lightened(0.03)
			else:
				c = c.darkened(0.03)
			if rail_rows.has(gy):
				c = rail_col
			var x0: float = (float(gx) - float(grid_w) * 0.5) * CELL_SIZE
			var x1: float = x0 + CELL_SIZE
			var z0: float = (float(gy) - float(grid_h) * 0.5) * CELL_SIZE
			var z1: float = z0 + CELL_SIZE
			var p0: Vector3 = Vector3(x0, 0.0, z0)
			var p1: Vector3 = Vector3(x1, 0.0, z0)
			var p2: Vector3 = Vector3(x1, 0.0, z1)
			var p3: Vector3 = Vector3(x0, 0.0, z1)

			st.set_normal(Vector3.UP)
			st.set_color(c)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(p0)
			st.set_uv(Vector2(1.0, 0.0))
			st.add_vertex(p1)
			st.set_uv(Vector2(1.0, 1.0))
			st.add_vertex(p2)

			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(p0)
			st.set_uv(Vector2(1.0, 1.0))
			st.add_vertex(p2)
			st.set_uv(Vector2(0.0, 1.0))
			st.add_vertex(p3)
	return st.commit()

static func _zone_tint_at(gx: int, gy: int, zones_var: Variant, is_night: bool, fallback_col: Color) -> Color:
	if zones_var is Array:
		for zv in (zones_var as Array):
			if not (zv is Dictionary):
				continue
			var zd: Dictionary = zv as Dictionary
			var zx: int = int(zd.get("x", 0))
			var zy: int = int(zd.get("y", 0))
			var zw: int = int(zd.get("w", 0))
			var zh: int = int(zd.get("h", 0))
			if gx >= zx and gx < zx + zw and gy >= zy and gy < zy + zh:
				var hex_str: String = str(zd.get("night_tint", "")) if is_night else str(zd.get("day_tint", ""))
				if hex_str != "":
					return Color.html(hex_str)
	return fallback_col

static func _apply_toon_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.material_override = ToonPropMaterial
		mi.set_instance_shader_parameter(&"albedo_color", Color(0.76, 0.72, 0.66))
		mi.set_instance_shader_parameter(&"surface_params", Vector4(0.0, 1.0, 0.25, 0.65))
		mi.set_instance_shader_parameter(&"outline_color", Color(0.05, 0.05, 0.07, 1.0))
		mi.set_instance_shader_parameter(&"outline_scale", 1.0)
	for child in node.get_children():
		_apply_toon_recursive(child)

static func build_prop_3d(
	root: Node3D,
	prop: Dictionary,
	grid_w: int,
	grid_h: int,
	is_night: bool,
	prop_entries: Array[Dictionary],
	lights: Array[OmniLight3D]
) -> void:
	var ptype: String = str(prop.get("type", "box"))
	var pdef: Dictionary = DataLoader.get_prop_def(ptype)
	var shape: String = str(prop.get("shape", str(pdef.get("shape", "box"))))
	var gx: float = float(prop.get("x", 0.0))
	var gy: float = float(prop.get("y", 0.0))
	var w: float = maxf(0.4, float(prop.get("w", 1.0)))
	var h: float = maxf(0.4, float(prop.get("h", 1.0)))

	var day_hex: String = str(prop.get("day_color", str(pdef.get("day_color", "#a69480"))))
	var night_hex: String = str(prop.get("night_color", str(pdef.get("night_color", day_hex))))
	var day_col: Color = Color.html(day_hex) if day_hex != "" else Color(0.65, 0.58, 0.50)
	var night_col: Color = Color.html(night_hex) if night_hex != "" else day_col.darkened(0.35)
	var col: Color = night_col if is_night else day_col

	var center: Vector3 = grid_to_world(gx + w * 0.5, gy + h * 0.5, grid_w, grid_h)
	var size_x: float = w * CELL_SIZE - 0.14
	var size_z: float = h * CELL_SIZE - 0.14

	var raw_model_path: String = str(prop.get("model_3d", str(pdef.get("model_3d", "")))).strip_edges()
	var model_path: String = DataLoader.resolve_scenario_path(raw_model_path) if raw_model_path != "" else ""
	if model_path != "" and ResourceLoader.exists(model_path):
		var m_ps: PackedScene = load(model_path) as PackedScene
		if m_ps != null:
			var inst: Node = m_ps.instantiate()
			if inst is Node3D:
				var n3: Node3D = inst as Node3D
				var off_v: Variant = prop.get("model_offset", pdef.get("model_offset", [0.0, 0.0, 0.0]))
				var off_vec: Vector3 = Vector3.ZERO
				if off_v is Array and (off_v as Array).size() >= 3:
					var oa: Array = off_v as Array
					off_vec = Vector3(float(oa[0]), float(oa[1]), float(oa[2]))
				n3.position = center + off_vec
				var sc_v: Variant = prop.get("model_scale", pdef.get("model_scale", 1.0))
				if sc_v is Array and (sc_v as Array).size() >= 3:
					var sa: Array = sc_v as Array
					n3.scale = Vector3(float(sa[0]), float(sa[1]), float(sa[2]))
				elif sc_v is float or sc_v is int:
					var sf: float = float(sc_v)
					n3.scale = Vector3(sf, sf, sf)
				var rot_y_deg: float = float(prop.get("rotation_y_deg", pdef.get("rotation_y_deg", 0.0)))
				if not is_zero_approx(rot_y_deg):
					n3.rotation_degrees.y = rot_y_deg
				if bool(prop.get("apply_toon", pdef.get("apply_toon", true))):
					_apply_toon_recursive(n3)
				root.add_child(n3)
				return

	var holder: Node3D = Node3D.new()
	holder.position = center
	root.add_child(holder)

	if shape == "rails" or ptype == "rails":
		var tie_d: Color = Color(0.34, 0.27, 0.21)
		var tie_n: Color = Color(0.18, 0.15, 0.13)
		var tie_cnt: int = maxi(4, int(round(w * 2.2)))
		for ti in range(tie_cnt):
			var tx: float = lerpf(-size_x * 0.46, size_x * 0.46, float(ti) / float(maxi(1, tie_cnt - 1)))
			var tie: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.18, 0.06, size_z * 0.85)), Vector3(tx, 0.03, 0.0), Vector3.ZERO, tie_n if is_night else tie_d, Vector4(2.0, 1.0, 0.2, 0.85), Color.BLACK, 0.0, 0.6)
			prop_entries.append({"node": tie, "day": tie_d, "night": tie_n})
		for rz in [-0.42, 0.42]:
			var rail: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x + 0.12, 0.09, 0.10)), Vector3(0.0, 0.08, rz * size_z * 0.5), Vector3.ZERO, col, Vector4(4.0, 1.0, 0.1, 0.85), Color.BLACK, 0.0, 0.7)
			prop_entries.append({"node": rail, "day": day_col, "night": night_col})
		return

	if shape == "platform" or ptype == "platform":
		var plat: MeshInstance3D = _add_part(holder, _make_box(Vector3(w * CELL_SIZE, 0.22, h * CELL_SIZE)), Vector3(0.0, 0.11, 0.0), Vector3.ZERO, col, Vector4(0.0, 1.0, 0.3, 0.85), Color.BLACK, 0.0, 0.8)
		prop_entries.append({"node": plat, "day": day_col, "night": night_col})
		var stripe_d: Color = Color(0.92, 0.74, 0.22)
		var stripe_n: Color = Color(0.65, 0.52, 0.18)
		var stripe: MeshInstance3D = _add_part(holder, _make_box(Vector3(w * CELL_SIZE, 0.03, 0.12)), Vector3(0.0, 0.22, -h * CELL_SIZE * 0.46), Vector3.ZERO, stripe_n if is_night else stripe_d, Vector4(4.0, 1.0, 0.0, 0.7), Color.BLACK, 0.0, 0.5)
		prop_entries.append({"node": stripe, "day": stripe_d, "night": stripe_n})
		return

	match ptype:
		"shutter":
			var sh_h: float = 2.38
			var sh_l: float = maxf(size_x, size_z)
			var rot_sh: Vector3 = Vector3(0.0, 90.0, 0.0) if size_z > size_x else Vector3.ZERO
			var sheet: MeshInstance3D = _add_part(holder, _make_box(Vector3(sh_l, sh_h, 0.11)), Vector3(0.0, sh_h * 0.5, 0.0), rot_sh, col, Vector4(1.0, 1.1, 0.2, 0.90), Color.BLACK, 0.0, 1.0)
			var rail_col_d: Color = Color(0.32, 0.34, 0.38)
			var rail_col_n: Color = Color(0.18, 0.20, 0.24)
			var rail_c: Color = rail_col_n if is_night else rail_col_d
			var top_bar: MeshInstance3D = _add_part(holder, _make_box(Vector3(sh_l + 0.14, 0.14, 0.20)), Vector3(0.0, sh_h + 0.04, 0.0), rot_sh, rail_c, Vector4(4.0, 1.0, 0.1, 0.90))
			prop_entries.append({"node": sheet, "day": day_col, "night": night_col})
			prop_entries.append({"node": top_bar, "day": rail_col_d, "night": rail_col_n})
		"sofa":
			var seat_h: float = 0.40
			var base: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x, seat_h, size_z * 0.72)), Vector3(0.0, seat_h * 0.5 + 0.08, 0.08), Vector3.ZERO, col, Vector4(3.0, 1.0, 0.25, 0.90))
			var back: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x, 0.72, 0.24)), Vector3(0.0, 0.56, -size_z * 0.24), Vector3.ZERO, col.darkened(0.10), Vector4(3.0, 1.0, 0.25, 0.90))
			prop_entries.append({"node": base, "day": day_col, "night": night_col})
			prop_entries.append({"node": back, "day": day_col.darkened(0.10), "night": night_col.darkened(0.10)})
			for ci in range(3):
				var cx: float = lerpf(-size_x * 0.30, size_x * 0.30, float(ci) / 2.0)
				var cush: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x * 0.28, 0.14, size_z * 0.52)), Vector3(cx, seat_h + 0.14, 0.12), Vector3.ZERO, col.lightened(0.10), Vector4(3.0, 1.2, 0.2, 0.90))
				prop_entries.append({"node": cush, "day": day_col.lightened(0.10), "night": night_col.lightened(0.10)})
			for sx in [-size_x * 0.44, size_x * 0.44]:
				var arm: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.24, 0.62, size_z * 0.74)), Vector3(sx, 0.36, 0.08), Vector3.ZERO, col.darkened(0.14), Vector4(3.0, 1.0, 0.2, 0.90))
				prop_entries.append({"node": arm, "day": day_col.darkened(0.14), "night": night_col.darkened(0.14)})
		"workbench":
			var bench_w: float = size_x
			var bench_d: float = size_z * 0.78
			var top_d: Color = day_col.lightened(0.12)
			var top_n: Color = night_col.lightened(0.12)
			var top_mi: MeshInstance3D = _add_part(holder, _make_box(Vector3(bench_w, 0.10, bench_d)), Vector3(0.0, 0.88, 0.0), Vector3.ZERO, top_n if is_night else top_d, Vector4(2.0, 1.2, 0.3, 0.92))
			var shelf_mi: MeshInstance3D = _add_part(holder, _make_box(Vector3(bench_w * 0.90, 0.06, bench_d * 0.84)), Vector3(0.0, 0.26, 0.0), Vector3.ZERO, col.darkened(0.15), Vector4(2.0, 1.2, 0.3, 0.88))
			var toolbox: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.42, 0.24, 0.26)), Vector3(-bench_w * 0.22, 1.05, 0.0), Vector3(0.0, 12.0, 0.0), Color(0.84, 0.24, 0.22), Vector4(4.0, 1.0, 0.1, 0.92))
			prop_entries.append({"node": top_mi, "day": top_d, "night": top_n})
			prop_entries.append({"node": shelf_mi, "day": day_col.darkened(0.15), "night": night_col.darkened(0.15)})
			prop_entries.append({"node": toolbox, "day": Color(0.84, 0.24, 0.22), "night": Color(0.54, 0.16, 0.16)})
			for lx in [-bench_w * 0.42, bench_w * 0.42]:
				for lz in [-bench_d * 0.36, bench_d * 0.36]:
					var leg: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.10, 0.84, 0.10)), Vector3(lx, 0.42, lz), Vector3.ZERO, col.darkened(0.26), Vector4(2.0, 1.0, 0.2, 0.90))
					prop_entries.append({"node": leg, "day": day_col.darkened(0.26), "night": night_col.darkened(0.26)})
		"mob":
			var tire_c: Color = Color(0.16, 0.17, 0.20)
			var rim_c: Color = Color(0.80, 0.82, 0.86)
			for wx in [-0.44, 0.44]:
				var wheel: MeshInstance3D = _add_part(holder, _make_cyl(0.28, 0.28, 0.11, 14), Vector3(wx, 0.28, 0.0), Vector3(90.0, 0.0, 0.0), tire_c, Vector4(4.0, 1.0, 0.0, 0.0))
				var rim: MeshInstance3D = _add_part(holder, _make_cyl(0.18, 0.18, 0.12, 12), Vector3(wx, 0.28, 0.0), Vector3(90.0, 0.0, 0.0), rim_c, Vector4(4.0, 1.0, 0.0, 0.0))
				prop_entries.append({"node": wheel, "day": tire_c, "night": tire_c})
				prop_entries.append({"node": rim, "day": rim_c, "night": rim_c.darkened(0.25)})
			var frame: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.92, 0.16, 0.16)), Vector3(0.0, 0.46, 0.0), Vector3(0.0, 0.0, 12.0), col, Vector4(4.0, 1.0, 0.1, 0.85))
			var tank: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.38, 0.20, 0.22)), Vector3(0.18, 0.64, 0.0), Vector3.ZERO, col.lightened(0.14), Vector4(4.0, 1.0, 0.1, 0.85))
			var seat: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.36, 0.12, 0.22)), Vector3(-0.24, 0.64, 0.0), Vector3.ZERO, tire_c, Vector4(3.0, 1.0, 0.1, 0.85))
			var fork: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.10, 0.66, 0.12)), Vector3(0.38, 0.64, 0.0), Vector3(0.0, 0.0, -18.0), rim_c, Vector4(4.0, 1.0, 0.0, 0.80))
			var bar: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.10, 0.08, 0.58)), Vector3(0.30, 0.94, 0.0), Vector3.ZERO, rim_c, Vector4(4.0, 1.0, 0.0, 0.80))
			var lamp: MeshInstance3D = _add_part(holder, _make_cyl(0.08, 0.08, 0.10, 10), Vector3(0.46, 0.78, 0.0), Vector3(0.0, 0.0, 90.0), Color(0.98, 0.92, 0.62), Vector4(4.0, 1.0, 0.0, 0.0), Color(0.98, 0.92, 0.62), 0.4)
			prop_entries.append({"node": frame, "day": day_col, "night": night_col})
			prop_entries.append({"node": tank, "day": day_col.lightened(0.14), "night": night_col.lightened(0.14)})
			prop_entries.append({"node": seat, "day": tire_c, "night": tire_c})
			prop_entries.append({"node": fork, "day": rim_c, "night": rim_c.darkened(0.25)})
			prop_entries.append({"node": bar, "day": rim_c, "night": rim_c.darkened(0.25)})
			prop_entries.append({"node": lamp, "day": Color(0.98, 0.92, 0.62), "night": Color(0.98, 0.92, 0.62)})
		"radio":
			var crate: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.68, 0.44, 0.56)), Vector3(0.0, 0.22, 0.0), Vector3.ZERO, Color(0.56, 0.42, 0.28), Vector4(2.0, 1.2, 0.3, 0.92))
			var boom: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.62, 0.34, 0.24)), Vector3(0.0, 0.61, 0.0), Vector3(0.0, 18.0, 0.0), col, Vector4(4.0, 1.0, 0.1, 0.92))
			var dial: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.30, 0.08, 0.04)), Vector3(0.0, 0.66, 0.12), Vector3(0.0, 18.0, 0.0), Color(0.95, 0.68, 0.22), Vector4(4.0, 1.0, 0.0, 0.6), Color(0.95, 0.68, 0.22), 1.0 if is_night else 0.35)
			prop_entries.append({"node": crate, "day": Color(0.56, 0.42, 0.28), "night": Color(0.32, 0.24, 0.18)})
			prop_entries.append({"node": boom, "day": day_col, "night": night_col})
			prop_entries.append({"node": dial, "day": Color(0.95, 0.68, 0.22), "night": Color(0.95, 0.68, 0.22), "day_em": 0.35, "night_em": 1.1})
		"arcade":
			var cab: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.84, 1.72, 0.82)), Vector3(0.0, 0.86, 0.0), Vector3.ZERO, col, Vector4(4.0, 1.0, 0.1, 0.92))
			var scr: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.62, 0.48, 0.08)), Vector3(0.0, 1.18, 0.39), Vector3(-16.0, 0.0, 0.0), Color(0.28, 0.84, 1.0), Vector4(4.0, 1.0, 0.0, 0.7), Color(0.28, 0.84, 1.0), 1.4 if is_night else 0.7)
			var marq: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.72, 0.22, 0.14)), Vector3(0.0, 1.62, 0.38), Vector3.ZERO, Color(0.96, 0.56, 0.18), Vector4(4.0, 1.0, 0.0, 0.8), Color(0.96, 0.56, 0.18), 1.1 if is_night else 0.5)
			prop_entries.append({"node": cab, "day": day_col, "night": night_col})
			prop_entries.append({"node": scr, "day": Color(0.28, 0.84, 1.0), "night": Color(0.28, 0.84, 1.0), "day_em": 0.7, "night_em": 1.4})
			prop_entries.append({"node": marq, "day": Color(0.96, 0.56, 0.18), "night": Color(0.96, 0.56, 0.18), "day_em": 0.5, "night_em": 1.1})
		"jukebox":
			var jb: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.86, 1.56, 0.74)), Vector3(0.0, 0.78, 0.0), Vector3.ZERO, col, Vector4(4.0, 1.0, 0.1, 0.92))
			var arch: MeshInstance3D = _add_part(holder, _make_cyl(0.42, 0.42, 0.72, 14), Vector3(0.0, 1.52, 0.0), Vector3(90.0, 0.0, 0.0), Color(0.98, 0.62, 0.24), Vector4(4.0, 1.0, 0.0, 0.0), Color(0.98, 0.55, 0.20), 1.2 if is_night else 0.5)
			prop_entries.append({"node": jb, "day": day_col, "night": night_col})
			prop_entries.append({"node": arch, "day": Color(0.98, 0.62, 0.24), "night": Color(0.98, 0.62, 0.24), "day_em": 0.5, "night_em": 1.2})
		"babyfoot":
			var body: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x * 0.92, 0.34, size_z * 0.76)), Vector3(0.0, 0.76, 0.0), Vector3.ZERO, col, Vector4(2.0, 1.2, 0.2, 0.92))
			var field: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x * 0.80, 0.04, size_z * 0.64)), Vector3(0.0, 0.94, 0.0), Vector3.ZERO, Color(0.24, 0.62, 0.34), Vector4(4.0, 1.0, 0.0, 0.85))
			prop_entries.append({"node": body, "day": day_col, "night": night_col})
			prop_entries.append({"node": field, "day": Color(0.24, 0.62, 0.34), "night": Color(0.14, 0.36, 0.20)})
			for lx in [-size_x * 0.36, size_x * 0.36]:
				for lz in [-size_z * 0.28, size_z * 0.28]:
					var leg: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.11, 0.60, 0.11)), Vector3(lx, 0.30, lz), Vector3.ZERO, col.darkened(0.25), Vector4(2.0, 1.0, 0.2, 0.90))
					prop_entries.append({"node": leg, "day": day_col.darkened(0.25), "night": night_col.darkened(0.25)})
		"counter":
			var cnt: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x, 1.02, size_z * 0.74)), Vector3(0.0, 0.51, 0.0), Vector3.ZERO, col, Vector4(2.0, 1.0, 0.25, 0.92))
			var top_c: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x + 0.10, 0.10, size_z * 0.84)), Vector3(0.0, 1.04, 0.0), Vector3.ZERO, col.lightened(0.18), Vector4(2.0, 1.0, 0.15, 0.92))
			prop_entries.append({"node": cnt, "day": day_col, "night": night_col})
			prop_entries.append({"node": top_c, "day": day_col.lightened(0.18), "night": night_col.lightened(0.18)})
		"table":
			var top_t: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x * 0.86, 0.10, size_z * 0.86)), Vector3(0.0, 0.78, 0.0), Vector3.ZERO, col, Vector4(2.0, 1.2, 0.25, 0.92))
			prop_entries.append({"node": top_t, "day": day_col, "night": night_col})
			for lx in [-size_x * 0.34, size_x * 0.34]:
				for lz in [-size_z * 0.34, size_z * 0.34]:
					var leg_t: MeshInstance3D = _add_part(holder, _make_box(Vector3(0.10, 0.74, 0.10)), Vector3(lx, 0.37, lz), Vector3.ZERO, col.darkened(0.24), Vector4(2.0, 1.0, 0.2, 0.90))
					prop_entries.append({"node": leg_t, "day": day_col.darkened(0.24), "night": night_col.darkened(0.24)})
		"brazier":
			var bowl: MeshInstance3D = _add_part(holder, _make_cyl(0.46, 0.24, 0.42, 10), Vector3(0.0, 0.62, 0.0), Vector3.ZERO, Color(0.26, 0.26, 0.30), Vector4(4.0, 1.0, 0.2, 0.0))
			var fire: MeshInstance3D = _add_part(holder, _make_sphere(0.30, 10), Vector3(0.0, 0.86, 0.0), Vector3.ZERO, Color(0.98, 0.48, 0.16), Vector4(5.0, 1.0, 0.0, 0.0), Color(0.98, 0.45, 0.14), 1.6)
			prop_entries.append({"node": bowl, "day": Color(0.26, 0.26, 0.30), "night": Color(0.16, 0.16, 0.20)})
			prop_entries.append({"node": fire, "day": Color(0.98, 0.48, 0.16), "night": Color(0.98, 0.48, 0.16), "day_em": 1.3, "night_em": 1.9})
			var bl: OmniLight3D = OmniLight3D.new()
			bl.position = center + Vector3(0.0, 1.3, 0.0)
			bl.light_color = Color(1.0, 0.56, 0.22)
			bl.omni_range = 6.5
			bl.set_meta("base_energy", 1.3)
			bl.light_energy = 1.9 if is_night else 1.0
			root.add_child(bl)
			lights.append(bl)
		"console":
			var base_k: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x * 0.92, 0.98, size_z * 0.78)), Vector3(0.0, 0.49, 0.0), Vector3.ZERO, col, Vector4(4.0, 1.0, 0.1, 0.92))
			var holo: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x * 0.76, 0.56, 0.06)), Vector3(0.0, 1.32, -0.08), Vector3(-12.0, 0.0, 0.0), Color(0.22, 0.84, 0.98), Vector4(4.0, 1.0, 0.0, 0.6), Color(0.22, 0.84, 0.98), 1.4)
			prop_entries.append({"node": base_k, "day": day_col, "night": night_col})
			prop_entries.append({"node": holo, "day": Color(0.22, 0.84, 0.98), "night": Color(0.22, 0.84, 0.98), "day_em": 1.2, "night_em": 1.7})
		"oil_drum":
			var drum: MeshInstance3D = _add_part(holder, _make_cyl(0.38, 0.38, 1.04, 12), Vector3(0.0, 0.52, 0.0), Vector3.ZERO, col, Vector4(4.0, 1.0, 0.2, 0.0))
			prop_entries.append({"node": drum, "day": day_col, "night": night_col})
		"sign_rer":
			var post: MeshInstance3D = _add_part(holder, _make_cyl(0.08, 0.08, 2.25, 8), Vector3(0.0, 1.12, 0.0), Vector3.ZERO, Color(0.34, 0.38, 0.44), Vector4(4.0, 1.0, 0.1, 0.0))
			var board: MeshInstance3D = _add_part(holder, _make_box(Vector3(1.18, 0.42, 0.14)), Vector3(0.0, 2.02, 0.0), Vector3.ZERO, col, Vector4(4.0, 1.0, 0.0, 0.90), col, 0.65 if is_night else 0.25)
			prop_entries.append({"node": post, "day": Color(0.34, 0.38, 0.44), "night": Color(0.20, 0.22, 0.28)})
			prop_entries.append({"node": board, "day": day_col, "night": night_col, "day_em": 0.25, "night_em": 0.75})
		"subway", "stair_down":
			var rim: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x, 0.36, size_z)), Vector3(0.0, 0.18, 0.0), Vector3.ZERO, col, Vector4(0.0, 1.0, 0.3, 0.92))
			var hole: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x * 0.78, 0.08, size_z * 0.72)), Vector3(0.0, 0.34, 0.0), Vector3.ZERO, Color(0.08, 0.09, 0.12), Vector4(0.0, 1.0, 0.1, 0.90))
			prop_entries.append({"node": rim, "day": day_col, "night": night_col})
			prop_entries.append({"node": hole, "day": Color(0.08, 0.09, 0.12), "night": Color(0.04, 0.04, 0.06)})
		"van":
			var van_b: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x, 1.24, size_z * 0.84)), Vector3(0.0, 0.74, 0.0), Vector3.ZERO, col, Vector4(4.0, 1.0, 0.15, 0.92))
			var cab_w: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x * 0.32, 0.42, size_z * 0.78)), Vector3(size_x * 0.28, 1.06, 0.0), Vector3.ZERO, Color(0.68, 0.82, 0.92), Vector4(4.0, 1.0, 0.0, 0.90))
			prop_entries.append({"node": van_b, "day": day_col, "night": night_col})
			prop_entries.append({"node": cab_w, "day": Color(0.68, 0.82, 0.92), "night": Color(0.42, 0.56, 0.72)})
		_:
			var height_px: float = float(prop.get("height_px", float(pdef.get("height_px", 24.0))))
			var box_h: float = clampf(height_px / 22.0, 0.42, 2.2)
			var box_mi: MeshInstance3D = _add_part(holder, _make_box(Vector3(size_x, box_h, size_z)), Vector3(0.0, box_h * 0.5, 0.0), Vector3.ZERO, col, Vector4(2.0, 1.0, 0.25, 0.92))
			prop_entries.append({"node": box_mi, "day": day_col, "night": night_col})
