## Scène N4 Full 3D « Ligne Claire » : diorama isométrique 3D, acteurs 3D avec X-Ray, combat tactique et overlay 2D projeté.
extends Node3D

signal hotspot_activated(dialogue_id: String, hotspot_data: Dictionary)
signal exit_activated(exit_data: Dictionary)
signal squad_member_clicked(group_id: int, char_id: String)
signal combat_actor_hovered(kind: String, entity_id: String)
signal combat_actor_clicked(kind: String, entity_id: String)
signal combat_cell_clicked(gx: int, gy: int)
signal combat_cancel_requested

const Prop3DFactoryScript: GDScript = preload("res://scripts/world/prop_3d_factory.gd")
const PawnActor3DScript: GDScript = preload("res://scripts/world/pawn_actor_3d.gd")
const IsoCombatStage3DScript: GDScript = preload("res://scripts/world/iso_combat_stage_3d.gd")
const ToonPropMaterial: ShaderMaterial = preload("res://shaders/toon_prop_3d_material.tres")

const REF_TILE_H: float = 42.0
const PAWN_TO_TILE_H_RATIO_BACKDROP: float = 81.0 / 42.0
const PAWN_TO_TILE_H_RATIO_MODULAR: float = 56.0 / 42.0
const REF_MODULAR_ORTHO_SIZE: float = 14.8

@onready var _world_env: WorldEnvironment = %WorldEnvironment
@onready var _sun_light: DirectionalLight3D = %SunLight
@onready var _camera_rig: Node3D = %CameraRig
@onready var _camera_pitch: Node3D = %CameraPitch
@onready var _camera: Camera3D = %StageCamera
@onready var _room_root: Node3D = %RoomRoot
@onready var _combat_tiles_root: Node3D = %CombatTilesRoot
@onready var _combat_arrow_root: Node3D = %CombatArrowRoot
@onready var _pawn_container: Node3D = %PawnContainer
@onready var _fx_root: Node3D = %FxRoot
@onready var _overlay_layer: CanvasLayer = %OverlayLayer
@onready var _overlay_control: Control = %OverlayControl

var current_loc_id: String = ""
var grid_w: int = 8
var grid_h: int = 8
var _tile_w: float = 86.0
var _tile_h: float = 43.0
var _px_per_meter: float = 37.904
var _is_backdrop_mode: bool = false

var pawn_grid_pos: Vector2 = Vector2(3.0, 4.0)
var pawn_target_pos: Vector2 = Vector2(3.0, 4.0)
var pending_hotspot: Dictionary = {}
var pending_exit: Dictionary = {}
var input_blocked: bool = false
var combat_input_blocked: bool = false

var active_stage_fx: Dictionary = {}
var train_x_progress: float = -2.0
var _train_node: Node3D = null
var _pulse_time: float = 0.0

var _pawn_actors: Dictionary = {}
var _npc_actors: Dictionary = {}
var _combat_enemy_actors: Dictionary = {}
var _blocked_cells: Dictionary = {}
var _room_refs: Dictionary = {}
var _room_night_cached: bool = false

var _cam_zoom: float = 1.0
var _cam_min_zoom: float = 0.75
var _cam_max_zoom: float = 1.60
var _cam_follow_squad: bool = false
var _focus_world: Vector3 = Vector3.ZERO
var _manual_pan_offset: Vector3 = Vector3.ZERO
var _pan_dragging: bool = false
var _pan_last_screen: Vector2 = Vector2.ZERO
var _cam_yaw_rad: float = deg_to_rad(45.0)
var _cam_target_yaw_rad: float = deg_to_rad(45.0)

var _title_backdrop_mode: bool = false
var _title_cam_drift: Vector2 = Vector2.ZERO
var _combat_stage_mode: bool = false
var _combat_cam_zoom: float = 0.82
var _combat_min_zoom: float = 0.55
var _combat_max_zoom: float = 1.85
var _combat_pan_dragging: bool = false
var _combat_pan_start_screen: Vector2 = Vector2.ZERO
var _combat_pan_last_screen: Vector2 = Vector2.ZERO
var _combat_pan_moved: bool = false
var _combat_timeline: Node = null
var _combat_hovered_kind: String = ""
var _combat_hovered_id: String = ""
var _combat_ext_hovered_kind: String = ""
var _combat_ext_hovered_id: String = ""
var _combat_target_kind: String = ""
var _combat_valid_targets: Array[String] = []
var _combat_hit_entries: Array[Dictionary] = []
var _combat_action_id: String = ""
var _combat_hovered_cell: Vector2i = Vector2i(-1, -1)
var _combat_visual_grid: Dictionary = {}
var _combat_tile_pool: Array[MeshInstance3D] = []

func _ready() -> void:
	if _overlay_control != null and not _overlay_control.draw.is_connected(_draw_overlay_2d):
		_overlay_control.draw.connect(_draw_overlay_2d)
	var init_loc: String = DataLoader.get_start_location_id()
	if init_loc != "":
		set_location(init_loc)
	set_view_active(true)
	if not GameState.state_changed.is_connected(_on_game_state_changed):
		GameState.state_changed.connect(_on_game_state_changed)

func _exit_tree() -> void:
	if GameState != null and GameState.state_changed.is_connected(_on_game_state_changed):
		GameState.state_changed.disconnect(_on_game_state_changed)
	if _combat_timeline != null and is_instance_valid(_combat_timeline) and _combat_timeline.has_signal("timeline_updated"):
		if _combat_timeline.timeline_updated.is_connected(refresh_combat_stage):
			_combat_timeline.timeline_updated.disconnect(refresh_combat_stage)

func _on_game_state_changed() -> void:
	if is_inside_tree() and visible:
		_sync_atmosphere_and_lighting()
		_sync_pawn_actors()
		queue_redraw()

func set_view_active(active: bool) -> void:
	visible = active
	_pan_dragging = false
	_combat_pan_dragging = false
	_combat_pan_moved = false
	set_process(active)
	set_process_input(active)
	set_process_unhandled_input(active)
	if _overlay_layer != null:
		_overlay_layer.visible = active
	if _camera != null:
		_camera.current = active
		if active:
			_apply_camera_transform()

func set_title_backdrop_mode(enabled: bool, drift: Vector2 = Vector2.ZERO) -> void:
	_title_backdrop_mode = enabled
	_title_cam_drift = drift
	_apply_camera_transform()
	queue_redraw()

func bind_combat_timeline(tl: Node) -> void:
	_combat_timeline = tl
	if _combat_timeline != null and _combat_timeline.has_signal("timeline_updated"):
		if not _combat_timeline.timeline_updated.is_connected(refresh_combat_stage):
			_combat_timeline.timeline_updated.connect(refresh_combat_stage)

func set_combat_targeting(target_kind: String, valid_ids: Array, action_id: String = "") -> void:
	_combat_target_kind = target_kind
	_combat_action_id = action_id
	_combat_valid_targets.clear()
	for vid in valid_ids:
		_combat_valid_targets.append(str(vid))
	refresh_combat_stage()

func set_combat_external_hover(kind: String, entity_id: String) -> void:
	_combat_ext_hovered_kind = kind
	_combat_ext_hovered_id = entity_id
	if _combat_stage_mode:
		refresh_combat_stage()

func refresh_combat_stage() -> void:
	if not _combat_stage_mode:
		return
	_sync_pawn_actors()
	IsoCombatStage3DScript.sync_combat_grid_3d(self, _combat_tiles_root, _combat_tile_pool, _combat_arrow_root)
	queue_redraw()

func adjust_combat_zoom(delta_zoom: float) -> void:
	if not _combat_stage_mode:
		return
	_combat_cam_zoom = clampf(_combat_cam_zoom + delta_zoom, _combat_min_zoom, _combat_max_zoom)
	_apply_camera_transform()
	refresh_combat_stage()

func pan_combat_by_screen_delta(d_screen: Vector2) -> void:
	if not _combat_stage_mode or _camera == null or _camera_rig == null:
		return
	var right_xz: Vector3 = Vector3(_camera_rig.global_transform.basis.x.x, 0.0, _camera_rig.global_transform.basis.x.z).normalized()
	var fwd_xz: Vector3 = Vector3(_camera_rig.global_transform.basis.z.x, 0.0, _camera_rig.global_transform.basis.z.z).normalized()
	var vp_h: float = maxf(get_viewport().get_visible_rect().size.y, 1.0) if get_viewport() != null else 720.0
	var scale_p: float = _camera.size / vp_h
	var d_world: Vector3 = (-right_xz * d_screen.x - fwd_xz * (d_screen.y * 2.0)) * scale_p
	_focus_world += d_world
	_clamp_camera_focus()
	_apply_camera_transform()
	refresh_combat_stage()

func get_combat_stage_positions() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for he in _combat_hit_entries:
		var gv: Vector2 = he.get("grid", Vector2.ZERO) as Vector2
		res.append({
			"kind": str(he.get("kind", "")),
			"id": str(he.get("id", "")),
			"gx": gv.x,
			"gy": gv.y
		})
	return res

func set_combat_stage_mode(enabled: bool) -> void:
	_combat_stage_mode = enabled
	_combat_pan_dragging = false
	_combat_pan_moved = false
	_combat_hovered_kind = ""
	_combat_hovered_id = ""
	_combat_ext_hovered_kind = ""
	_combat_ext_hovered_id = ""
	_combat_target_kind = ""
	_combat_action_id = ""
	_combat_hovered_cell = Vector2i(-1, -1)
	_combat_visual_grid.clear()
	_combat_valid_targets.clear()
	if _combat_tiles_root != null:
		_combat_tiles_root.visible = enabled
	if _combat_arrow_root != null:
		_combat_arrow_root.visible = enabled
	if enabled:
		_manual_pan_offset = Vector3.ZERO
		_focus_world = Vector3.ZERO
		_combat_cam_zoom = 0.82 if _is_backdrop_mode else 0.89
	else:
		_combat_hit_entries.clear()
		for ek_var in _combat_enemy_actors.keys():
			var enode_var: Variant = _combat_enemy_actors.get(ek_var, null)
			if enode_var is Node3D:
				(enode_var as Node3D).visible = false
		for ak_var in _pawn_actors.keys():
			var anode_var: Variant = _pawn_actors.get(ak_var, null)
			if anode_var is Node3D:
				(anode_var as Node3D).call("set_combat_highlight", false, false, false, false, "", 0.0)
		for tile in _combat_tile_pool:
			if is_instance_valid(tile):
				tile.visible = false
		var loc: Dictionary = DataLoader.get_location(current_loc_id)
		_rebuild_combat_focus_restore(loc)
	_apply_camera_transform()
	_sync_pawn_actors()
	if enabled:
		IsoCombatStage3DScript.sync_combat_grid_3d(self, _combat_tiles_root, _combat_tile_pool, _combat_arrow_root)
	queue_redraw()

func _rebuild_combat_focus_restore(loc: Dictionary) -> void:
	var cam_var: Variant = loc.get("camera", {})
	if cam_var is Dictionary and bool((cam_var as Dictionary).get("follow_squad", false)):
		_focus_world = Prop3DFactoryScript.grid_to_world(pawn_grid_pos.x, pawn_grid_pos.y, grid_w, grid_h)
	else:
		_focus_world = Vector3.ZERO

func set_location(loc_id: String) -> void:
	current_loc_id = loc_id
	active_stage_fx.clear()
	var loc: Dictionary = DataLoader.get_location(loc_id)
	_tile_w = float(loc.get("tile_w", 86.0))
	_tile_h = float(loc.get("tile_h", 43.0))
	grid_w = maxi(4, int(loc.get("grid_w", 8)))
	grid_h = maxi(4, int(loc.get("grid_h", 8)))

	_blocked_cells.clear()
	var raw_blocked: Variant = loc.get("blocked_cells", [])
	if raw_blocked is Array:
		for cv in (raw_blocked as Array):
			if cv is Array and (cv as Array).size() >= 2:
				var ca: Array = cv as Array
				_blocked_cells["%d,%d" % [int(ca[0]), int(ca[1])]] = true

	var gp: Vector2 = GameState.get_active_group_grid_pos()
	pawn_grid_pos = Vector2(clampf(gp.x, 0.5, float(grid_w) - 0.5), clampf(gp.y, 1.2, float(grid_h) - 0.5))
	pawn_target_pos = pawn_grid_pos
	GameState.set_group_grid_pos(GameState.active_group_id, pawn_grid_pos)
	pending_hotspot = {}
	pending_exit = {}

	var is_large_room: bool = (grid_w > 12 or grid_h > 10)
	var cam_var: Variant = loc.get("camera", {})
	if cam_var is Dictionary:
		var cd: Dictionary = cam_var as Dictionary
		_cam_zoom = float(cd.get("default_zoom", 1.0))
		_cam_min_zoom = float(cd.get("min_zoom", 0.70))
		_cam_max_zoom = float(cd.get("max_zoom", 1.60))
		_cam_follow_squad = bool(cd.get("follow_squad", is_large_room))
	else:
		_cam_zoom = 1.0
		_cam_min_zoom = 0.75
		_cam_max_zoom = 1.50
		_cam_follow_squad = is_large_room
	if is_large_room:
		_cam_min_zoom = minf(_cam_min_zoom, clampf(10.0 / float(maxi(grid_w, grid_h)), 0.35, 0.70))

	_manual_pan_offset = Vector3.ZERO
	_pan_dragging = false
	_combat_pan_dragging = false
	_combat_pan_moved = false
	_focus_world = Prop3DFactoryScript.grid_to_world(pawn_grid_pos.x, pawn_grid_pos.y, grid_w, grid_h) if _cam_follow_squad else Vector3.ZERO
	var is_night: bool = (GameState.phase == "night")
	_room_night_cached = is_night
	var bd_refs: Dictionary = Prop3DFactoryScript.build_camera_projected_backdrop(_room_root, loc, grid_w, grid_h, _tile_w, _tile_h, is_night)
	if bool(bd_refs.get("is_backdrop", false)):
		_room_refs = bd_refs
		_is_backdrop_mode = true
		_px_per_meter = float(bd_refs.get("px_per_meter", 37.904))
		_cam_yaw_rad = deg_to_rad(45.0)
		_cam_target_yaw_rad = deg_to_rad(45.0)
	else:
		_is_backdrop_mode = false
		_px_per_meter = (_tile_w * 0.5) / (Prop3DFactoryScript.CELL_SIZE * 0.7071067811865476)
		_room_refs = Prop3DFactoryScript.build_room_diorama(_room_root, loc, grid_w, grid_h, is_night, _blocked_cells)
	_sync_atmosphere_and_lighting()
	_apply_camera_transform()
	_sync_pawn_actors()
	queue_redraw()

func sync_active_group_from_state() -> void:
	var gp: Vector2 = GameState.get_active_group_grid_pos()
	pawn_grid_pos = Vector2(clampf(gp.x, 0.5, float(grid_w) - 0.5), clampf(gp.y, 1.2, float(grid_h) - 0.5))
	pawn_target_pos = pawn_grid_pos
	pending_hotspot = {}
	pending_exit = {}
	_manual_pan_offset = Vector3.ZERO
	if _cam_follow_squad:
		_focus_world = Prop3DFactoryScript.grid_to_world(pawn_grid_pos.x, pawn_grid_pos.y, grid_w, grid_h)
		_apply_camera_transform()
	_sync_pawn_actors()
	queue_redraw()

func clear_stage_fx() -> void:
	active_stage_fx.clear()
	queue_redraw()

func trigger_stage_fx(fx_id: String) -> void:
	if fx_id != "":
		active_stage_fx[fx_id] = true
		if fx_id == "passing_train":
			train_x_progress = -3.0
	queue_redraw()

func queue_redraw() -> void:
	if _overlay_control != null and is_instance_valid(_overlay_control):
		_overlay_control.queue_redraw()

func screen_to_grid_3d(screen_pos: Vector2) -> Variant:
	if _camera == null:
		return null
	var ray_origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = _camera.project_ray_normal(screen_pos)
	var hit_v: Variant = Plane(Vector3.UP, 0.0).intersects_ray(ray_origin, ray_dir)
	if hit_v is Vector3:
		return Prop3DFactoryScript.world_to_grid(hit_v as Vector3, grid_w, grid_h)
	return null

func _is_cell_blocked(gx: float, gy: float) -> bool:
	var cx: int = int(floor(gx))
	var cy: int = int(floor(gy))
	if cx < 0 or cx >= grid_w or cy < 1 or cy >= grid_h:
		return true
	return _blocked_cells.has("%d,%d" % [cx, cy])

func _apply_camera_transform() -> void:
	if _camera == null or _camera_rig == null:
		return
	if _is_backdrop_mode:
		_camera_rig.rotation.y = deg_to_rad(45.0)
		var ppm: float = maxf(_px_per_meter, 1.0)
		if _title_backdrop_mode:
			var tz: float = 1.08
			_camera_rig.position = Vector3.ZERO
			_camera.size = 720.0 / (ppm * tz)
			_camera.h_offset = (-170.0 + _title_cam_drift.x) / (ppm * tz)
			_camera.v_offset = -_title_cam_drift.y / (ppm * tz)
			return
		if _combat_stage_mode:
			var cz: float = clampf(_combat_cam_zoom, _combat_min_zoom, _combat_max_zoom)
			_camera_rig.position = _focus_world
			_camera.size = 720.0 / (ppm * cz)
			_camera.h_offset = 0.0
			_camera.v_offset = -42.0 / (ppm * cz)
			return
		var z_bd: float = clampf(_cam_zoom, _cam_min_zoom, _cam_max_zoom)
		_camera_rig.position = _focus_world
		_camera.size = 720.0 / (ppm * z_bd)
		_camera.h_offset = 185.0 / (ppm * z_bd)
		_camera.v_offset = 27.0 / (ppm * z_bd)
		return

	var base_ortho: float = REF_MODULAR_ORTHO_SIZE
	if _title_backdrop_mode:
		_camera_rig.position = Vector3.ZERO
		_camera_rig.rotation.y = _cam_yaw_rad
		_camera.size = base_ortho * 0.90
		_camera.h_offset = -base_ortho * 0.14 + _title_cam_drift.x * 0.025
		_camera.v_offset = _title_cam_drift.y * 0.025
		return
	if _combat_stage_mode:
		var cz_m: float = clampf(_combat_cam_zoom, _combat_min_zoom, _combat_max_zoom)
		_camera_rig.position = _focus_world
		_camera_rig.rotation.y = _cam_yaw_rad
		_camera.size = base_ortho / cz_m
		_camera.h_offset = 0.0
		_camera.v_offset = _camera.size * (38.0 / 720.0)
		return
	var z: float = clampf(_cam_zoom, _cam_min_zoom, _cam_max_zoom)
	_camera_rig.position = _focus_world
	_camera_rig.rotation.y = _cam_yaw_rad
	_camera.size = base_ortho / z
	_camera.h_offset = _camera.size * (185.0 / 720.0)
	_camera.v_offset = -_camera.size * (27.0 / 720.0)

func _sync_atmosphere_and_lighting() -> void:
	var pcfg: Dictionary = DataLoader.get_phase_visual_config(GameState.phase)
	var is_night: bool = bool(pcfg.get("room_night", false))
	var night_val: float = float(pcfg.get("night_mix", 0.0))
	ToonPropMaterial.set_shader_parameter(&"night_mix", night_val)
	if _room_night_cached != is_night and not _room_refs.is_empty():
		_room_night_cached = is_night
		Prop3DFactoryScript.update_room_night_state(_room_refs, is_night)

	if _sun_light != null:
		_sun_light.light_color = pcfg.get("sun_color", Color(1.0, 0.96, 0.88)) as Color
		_sun_light.light_energy = float(pcfg.get("sun_energy", 1.35))

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		if _is_backdrop_mode:
			env.background_color = pcfg.get("backdrop_bg_color", Color(0.078, 0.078, 0.094)) as Color
		else:
			env.background_color = pcfg.get("bg_color", Color(0.10, 0.11, 0.14)) as Color
		env.ambient_light_color = pcfg.get("ambient_color", Color(0.76, 0.78, 0.84)) as Color
		env.ambient_light_energy = float(pcfg.get("ambient_energy", 0.62))

func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta

	if not _is_backdrop_mode and absf(angle_difference(_cam_yaw_rad, _cam_target_yaw_rad)) > 0.002:
		_cam_yaw_rad = lerp_angle(_cam_yaw_rad, _cam_target_yaw_rad, minf(1.0, delta * 9.0))
		_apply_camera_transform()
		var cam_b_rot: Basis = _get_cam_basis()
		for pv_r in _pawn_actors.values():
			if pv_r is Node3D:
				(pv_r as Node3D).call("update_cam_basis", cam_b_rot)
		for nv_r in _npc_actors.values():
			if nv_r is Node3D:
				(nv_r as Node3D).call("update_cam_basis", cam_b_rot)
		for ev_r in _combat_enemy_actors.values():
			if ev_r is Node3D:
				(ev_r as Node3D).call("update_cam_basis", cam_b_rot)
		queue_redraw()

	if _combat_stage_mode:
		_step_ghost_train_3d(delta)
		IsoCombatStage3DScript.step_visual_interpolation(_combat_timeline, _combat_visual_grid, delta)
		_sync_pawn_actors()
		IsoCombatStage3DScript.sync_combat_grid_3d(self, _combat_tiles_root, _combat_tile_pool, _combat_arrow_root)
		queue_redraw()
		return

	var moved: bool = false
	if pawn_grid_pos.distance_to(pawn_target_pos) > 0.05:
		pawn_grid_pos = pawn_grid_pos.move_toward(pawn_target_pos, delta * 5.2)
		GameState.set_group_grid_pos(GameState.active_group_id, pawn_grid_pos)
		moved = true
	elif not pending_hotspot.is_empty():
		var hs: Dictionary = pending_hotspot
		pending_hotspot = {}
		var dlg_id: String = str(hs.get("dialogue_id", ""))
		if dlg_id != "":
			hotspot_activated.emit(dlg_id, hs)
	elif not pending_exit.is_empty():
		var ex: Dictionary = pending_exit
		pending_exit = {}
		exit_activated.emit(ex)

	_step_ghost_train_3d(delta)

	var did_key_pan: bool = false
	if not input_blocked:
		var pan_vec: Vector2 = Input.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
		if pan_vec != Vector2.ZERO:
			var right_xz: Vector3 = Vector3(_camera_rig.global_transform.basis.x.x, 0.0, _camera_rig.global_transform.basis.x.z).normalized()
			var fwd_xz: Vector3 = Vector3(_camera_rig.global_transform.basis.z.x, 0.0, _camera_rig.global_transform.basis.z.z).normalized()
			var step_w: Vector3 = (right_xz * pan_vec.x + fwd_xz * pan_vec.y) * delta * 6.5 / maxf(_cam_zoom, 0.35)
			_focus_world += step_w
			if _cam_follow_squad:
				_manual_pan_offset += step_w
			_clamp_camera_focus()
			_apply_camera_transform()
			did_key_pan = true

	if _cam_follow_squad and not _pan_dragging and not did_key_pan:
		var target_focus: Vector3 = Prop3DFactoryScript.grid_to_world(pawn_grid_pos.x, pawn_grid_pos.y, grid_w, grid_h) + _manual_pan_offset
		if _focus_world.distance_to(target_focus) > 0.04:
			_focus_world = _focus_world.lerp(target_focus, minf(1.0, delta * 7.0))
			_apply_camera_transform()

	_sync_pawn_actors()
	if moved or did_key_pan or GameState.phase == "night":
		queue_redraw()

func _step_ghost_train_3d(delta: float) -> void:
	var loc: Dictionary = DataLoader.get_location(current_loc_id)
	var is_night: bool = (GameState.phase == "night")
	var persist_train_flag: String = ""
	var fx_list_var: Variant = loc.get("ambient_fx", [])
	if fx_list_var is Array:
		for fxv in (fx_list_var as Array):
			if fxv is Dictionary and str((fxv as Dictionary).get("type", "")) == "passing_train":
				persist_train_flag = str((fxv as Dictionary).get("persist_if_night_flag", ""))

	var show_train: bool = bool(active_stage_fx.get("passing_train", false)) or (is_night and persist_train_flag != "" and GameState.has_flag(persist_train_flag))
	if show_train:
		train_x_progress += delta * 2.1
		if train_x_progress > float(grid_w) + 2.5:
			train_x_progress = -3.2
		if _train_node == null:
			_train_node = _build_ghost_train_3d()
			_fx_root.add_child(_train_node)
		_train_node.visible = true
		_train_node.position = Prop3DFactoryScript.grid_to_world(train_x_progress + 1.9, 1.5, grid_w, grid_h) + Vector3(0.0, 0.72, 0.0)
	elif _train_node != null:
		_train_node.visible = false

func _build_ghost_train_3d() -> Node3D:
	var root: Node3D = Node3D.new()
	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(5.6, 1.35, 1.35)
	body.mesh = bm
	body.material_override = ToonPropMaterial
	body.set_instance_shader_parameter(&"albedo_color", Color(0.16, 0.22, 0.34))
	body.set_instance_shader_parameter(&"outline_color", Color(0.45, 0.85, 0.96))
	root.add_child(body)
	for i in range(4):
		var win: MeshInstance3D = MeshInstance3D.new()
		var wm: BoxMesh = BoxMesh.new()
		wm.size = Vector3(0.76, 0.44, 1.40)
		win.mesh = wm
		win.position = Vector3(-1.8 + float(i) * 1.2, 0.16, 0.0)
		win.material_override = ToonPropMaterial
		win.set_instance_shader_parameter(&"albedo_color", Color(0.65, 0.92, 0.98))
		win.set_instance_shader_parameter(&"emission_tint", Color(0.55, 0.90, 1.0))
		win.set_instance_shader_parameter(&"emission_strength", 1.5)
		root.add_child(win)
	return root

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _combat_stage_mode and _combat_pan_dragging and not combat_input_blocked:
		if event is InputEventMouseMotion:
			IsoCombatStage3DScript.handle_combat_input(self, event)
			return
		if event is InputEventMouseButton:
			var mb_c: InputEventMouseButton = event as InputEventMouseButton
			if mb_c.button_index == MOUSE_BUTTON_RIGHT and not mb_c.pressed:
				IsoCombatStage3DScript.handle_combat_input(self, event)
				return
	elif not _combat_stage_mode and _pan_dragging and event is InputEventMouseButton:
		var mb_e: InputEventMouseButton = event as InputEventMouseButton
		if mb_e.button_index == MOUSE_BUTTON_RIGHT and not mb_e.pressed:
			_pan_dragging = false

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _combat_stage_mode:
		if not combat_input_blocked:
			if not _is_backdrop_mode and event.is_action_pressed(&"camera_rotate_left"):
				_cam_target_yaw_rad -= PI * 0.25
				get_viewport().set_input_as_handled()
				return
			if not _is_backdrop_mode and event.is_action_pressed(&"camera_rotate_right"):
				_cam_target_yaw_rad += PI * 0.25
				get_viewport().set_input_as_handled()
				return
			IsoCombatStage3DScript.handle_combat_input(self, event)
		return
	if input_blocked:
		return

	if not _is_backdrop_mode and event.is_action_pressed(&"camera_rotate_left"):
		_cam_target_yaw_rad -= PI * 0.25
		get_viewport().set_input_as_handled()
		return
	if not _is_backdrop_mode and event.is_action_pressed(&"camera_rotate_right"):
		_cam_target_yaw_rad += PI * 0.25
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _pan_dragging:
			var d_screen: Vector2 = mm.position - _pan_last_screen
			_pan_last_screen = mm.position
			var right_xz: Vector3 = Vector3(_camera_rig.global_transform.basis.x.x, 0.0, _camera_rig.global_transform.basis.x.z).normalized()
			var fwd_xz: Vector3 = Vector3(_camera_rig.global_transform.basis.z.x, 0.0, _camera_rig.global_transform.basis.z.z).normalized()
			var scale_p: float = _camera.size / 720.0
			var d_world: Vector3 = (-right_xz * d_screen.x - fwd_xz * d_screen.y) * scale_p
			_focus_world += d_world
			if _cam_follow_squad:
				_manual_pan_offset += d_world
			_clamp_camera_focus()
			_apply_camera_transform()
			queue_redraw()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_pan_dragging = mb.pressed
			_pan_last_screen = mb.position
			get_viewport().set_input_as_handled()
			return

		if mb.position.x > 910.0 or mb.position.y < 54.0:
			return

		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_zoom = clampf(_cam_zoom + 0.10, _cam_min_zoom, _cam_max_zoom)
			_apply_camera_transform()
			queue_redraw()
			get_viewport().set_input_as_handled()
			return

		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_zoom = clampf(_cam_zoom - 0.10, _cam_min_zoom, _cam_max_zoom)
			_apply_camera_transform()
			queue_redraw()
			get_viewport().set_input_as_handled()
			return

		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_handle_exploration_click(mb.position)

func _handle_exploration_click(screen_pos: Vector2) -> void:
	var loc: Dictionary = DataLoader.get_location(current_loc_id)

	# 0. Sélection d'un autre sous-groupe présent
	var hit_candidates: Array[Dictionary] = []
	for gid in GameState.get_groups_in_location(current_loc_id):
		if gid == GameState.active_group_id:
			continue
		for cid in GameState.get_group_members(gid):
			if _pawn_actors.has(cid):
				var act_var: Variant = _pawn_actors.get(cid, null)
				if act_var is Node3D and (act_var as Node3D).visible:
					var act_n: Node3D = act_var as Node3D
					var depth: float = _camera.global_position.distance_to(act_n.global_position)
					hit_candidates.append({"gid": gid, "cid": cid, "actor": act_n, "depth": depth})
	hit_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("depth", 0.0)) < float(b.get("depth", 0.0))
	)
	for cand in hit_candidates:
		var actor_c: Node3D = cand.get("actor", null) as Node3D
		var crect: Rect2 = actor_c.call("get_screen_bounds", _camera) as Rect2
		if crect.has_point(screen_pos):
			squad_member_clicked.emit(int(cand.get("gid", 0)), str(cand.get("cid", "")))
			AudioEngine.play_cassette_click()
			get_viewport().set_input_as_handled()
			return

	# 1. Clic sur PNJ visible
	for npc in _get_visible_npcs(loc):
		var nid: String = str(npc.get("id", ""))
		var nx: float = float(npc.get("grid_x", 3.0))
		var ny: float = float(npc.get("grid_y", 4.0))
		var hit_ok: bool = false
		if _npc_actors.has(nid) and (_npc_actors.get(nid) is Node3D):
			var nrect: Rect2 = (_npc_actors.get(nid) as Node3D).call("get_screen_bounds", _camera) as Rect2
			hit_ok = nrect.has_point(screen_pos)
		if hit_ok:
			var stand_gx: float = clampf(nx + 0.15, 0.5, float(grid_w) - 0.5)
			var stand_gy: float = clampf(ny + 0.65, 1.2, float(grid_h) - 0.5)
			pawn_target_pos = Vector2(stand_gx, stand_gy)
			pending_exit = {}
			pending_hotspot = {
				"id": nid,
				"label": str(npc.get("label", "")),
				"grid_x": stand_gx,
				"grid_y": stand_gy,
				"dialogue_id": str(npc.get("dialogue_id", ""))
			}
			AudioEngine.play_cassette_click()
			get_viewport().set_input_as_handled()
			return

	# 2. Clic sur hotspot visible
	var hs_list_var: Variant = loc.get("hotspots", [])
	if hs_list_var is Array:
		for hs_var in (hs_list_var as Array):
			if hs_var is Dictionary:
				var hs: Dictionary = hs_var as Dictionary
				var req_phase: String = str(hs.get("phase", "any"))
				if req_phase != "any" and req_phase != GameState.phase and not (req_phase == "day" and GameState.phase == "twilight"):
					continue
				var hx: float = float(hs.get("grid_x", 0)) + 0.5
				var hy: float = float(hs.get("grid_y", 0)) + 0.5
				var hwp: Vector3 = Prop3DFactoryScript.grid_to_world(hx, hy, grid_w, grid_h)
				var hsp: Vector2 = _camera.unproject_position(hwp)
				if screen_pos.distance_to(hsp) <= 36.0:
					pawn_target_pos = Vector2(hx, hy)
					pending_hotspot = hs
					pending_exit = {}
					AudioEngine.play_cassette_click()
					get_viewport().set_input_as_handled()
					return

	# 3. Clic sur sortie
	var exits_var: Variant = loc.get("exits", [])
	if exits_var is Array:
		for ex_var in (exits_var as Array):
			if ex_var is Dictionary:
				var ex: Dictionary = ex_var as Dictionary
				var ex_gx: float = float(ex.get("grid_x", float(grid_w) - 1.5))
				var ex_gy: float = float(ex.get("grid_y", float(grid_h) - 1.5))
				var ewp: Vector3 = Prop3DFactoryScript.grid_to_world(ex_gx, ex_gy, grid_w, grid_h)
				var esp: Vector2 = _camera.unproject_position(ewp)
				if screen_pos.distance_to(esp) <= 42.0:
					pawn_target_pos = Vector2(clampf(ex_gx, 0.5, float(grid_w) - 0.5), clampf(ex_gy, 1.2, float(grid_h) - 0.5))
					pending_hotspot = {}
					pending_exit = ex
					AudioEngine.play_cassette_click()
					get_viewport().set_input_as_handled()
					return

	# 4. Déplacement sur dalle marchable
	var g_v: Variant = screen_to_grid_3d(screen_pos)
	if g_v is Vector2:
		var gpos: Vector2 = g_v as Vector2
		if gpos.x >= 0.0 and gpos.x < float(grid_w) and gpos.y >= 1.0 and gpos.y < float(grid_h):
			if not _is_cell_blocked(gpos.x, gpos.y):
				pawn_target_pos = Vector2(clampf(gpos.x, 0.5, float(grid_w) - 0.5), clampf(gpos.y, 1.2, float(grid_h) - 0.5))
				pending_hotspot = {}
				pending_exit = {}
				_manual_pan_offset = Vector3.ZERO
				get_viewport().set_input_as_handled()

func _clamp_camera_focus() -> void:
	var max_x: float = float(grid_w) * Prop3DFactoryScript.CELL_SIZE * 0.5
	var max_z: float = float(grid_h) * Prop3DFactoryScript.CELL_SIZE * 0.5
	_focus_world.x = clampf(_focus_world.x, -max_x, max_x)
	_focus_world.z = clampf(_focus_world.z, -max_z, max_z)

func _get_visible_npcs(loc: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw_npcs: Variant = loc.get("npcs", [])
	if not (raw_npcs is Array):
		return out
	for nv in (raw_npcs as Array):
		if not (nv is Dictionary):
			continue
		var nd: Dictionary = nv as Dictionary
		var req_phase: String = str(nd.get("phase", "any"))
		if req_phase != "any" and req_phase != GameState.phase and not (req_phase == "day" and GameState.phase == "twilight"):
			continue
		var cid: String = str(nd.get("char_id", ""))
		if bool(nd.get("hide_if_in_squad", false)) and GameState.squad_members.has(cid):
			continue
		var hide_flag: String = str(nd.get("hide_if_flag", ""))
		if hide_flag != "" and GameState.has_flag(hide_flag):
			continue
		var req_flag: String = str(nd.get("require_flag", ""))
		if req_flag != "" and not GameState.has_flag(req_flag):
			continue
		out.append(nd)
	return out

func _get_cam_basis() -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(-30.0), _cam_yaw_rad, 0.0), EULER_ORDER_YXZ)

func _sync_pawn_actors() -> void:
	if _pawn_container == null:
		return
	if _combat_stage_mode and _combat_timeline != null and bool(_combat_timeline.get("active")):
		IsoCombatStage3DScript.sync_combat_pawns(self)
		return

	var loc: Dictionary = DataLoader.get_location(current_loc_id)
	var is_night: bool = (GameState.phase == "night")
	var low_moral: bool = GameState.get_lowest_moral() <= 40
	var pawn_scale: float = float(loc.get("pawn_scale", DataLoader.get_ruleset_value("pawn_assembly.scale", 1.0)))
	var base_ratio: float = PAWN_TO_TILE_H_RATIO_BACKDROP if _is_backdrop_mode else PAWN_TO_TILE_H_RATIO_MODULAR
	var target_h_px: float = _tile_h * base_ratio * maxf(0.25, pawn_scale)
	var cam_basis: Basis = _get_cam_basis()

	var offsets: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(-0.58, 0.25),
		Vector2(0.58, 0.25),
		Vector2(0.0, 0.55),
		Vector2(-0.85, 0.55),
		Vector2(0.85, 0.55)
	]
	var is_moving: bool = pawn_grid_pos.distance_to(pawn_target_pos) > 0.05
	var groups_here: Array[int] = GameState.get_groups_in_location(current_loc_id)
	var is_split: bool = GameState.get_present_group_ids().size() > 1

	var visible_cids: Array[String] = []
	for gid in groups_here:
		for cid in GameState.get_group_members(gid):
			visible_cids.append(cid)

	for existing_id_var in _pawn_actors.keys():
		var existing_id: String = str(existing_id_var)
		var node_var: Variant = _pawn_actors.get(existing_id, null)
		if node_var is Node3D:
			(node_var as Node3D).visible = visible_cids.has(existing_id)

	for gid in groups_here:
		var is_active_grp: bool = (gid == GameState.active_group_id)
		var grp_members: Array[String] = GameState.get_group_members(gid)
		var base_grid: Vector2 = pawn_grid_pos if is_active_grp else GameState.get_group_grid_pos(gid)

		for i in range(grp_members.size()):
			var cid: String = grp_members[i]
			var cdef: Dictionary = DataLoader.get_character(cid)
			var st: Dictionary = GameState.get_member_state(cid)
			var col: Color = Color.html(str(cdef.get("color_hex", "#f28c28")))
			var off: Vector2 = offsets[i % offsets.size()]
			var wpos: Vector3 = Prop3DFactoryScript.grid_to_world(base_grid.x + off.x, base_grid.y + off.y, grid_w, grid_h)

			var actor: Node3D = null
			if _pawn_actors.has(cid):
				var a_var: Variant = _pawn_actors.get(cid, null)
				if a_var is Node3D:
					actor = a_var as Node3D
			if actor == null:
				actor = PawnActor3DScript.new()
				_pawn_container.add_child(actor)
				_pawn_actors[cid] = actor

			var pawn_tex: Texture2D = GameState.get_character_pawn_texture(cid)
			var port_fb: Texture2D = DataLoader.load_texture_safe(str(cdef.get("portrait", "")))
			var base_name: String = str(cdef.get("name", cid)).split(" ")[0]
			var label_txt: String = base_name
			if is_split:
				label_txt = ("► " + base_name) if is_active_grp else ("G%d · %s" % [gid + 1, base_name])
			actor.visible = true
			actor.position = wpos
			actor.call("setup_bd_sprite", pawn_tex, label_txt, col, "ally", target_h_px, _px_per_meter, cam_basis, port_fb)

			var action_state: String = "idle"
			if bool(st.get("stress_active", false)):
				action_state = "stress"
			elif is_active_grp:
				if not pending_hotspot.is_empty() or not pending_exit.is_empty() or input_blocked:
					action_state = "interacting"
				elif is_moving:
					action_state = "moving"
				elif str(st.get("order_label", "")) == "Guetter":
					action_state = "guarding"
			elif str(st.get("order_label", "")) == "Guetter":
				action_state = "guarding"

			actor.call("update_state", action_state, is_night, low_moral)

	for npc_key_var in _npc_actors.keys():
		var nnode_var: Variant = _npc_actors.get(npc_key_var, null)
		if nnode_var is Node3D:
			(nnode_var as Node3D).visible = false

	for npc in _get_visible_npcs(loc):
		var nid: String = str(npc.get("id", ""))
		var cid: String = str(npc.get("char_id", ""))
		if nid == "" or cid == "":
			continue
		var cdef: Dictionary = DataLoader.get_character(cid)
		var npc_tex: Texture2D = GameState.get_character_pawn_texture(cid)
		var npc_port: Texture2D = DataLoader.load_texture_safe(str(cdef.get("portrait", "")))
		if npc_tex == null and npc_port == null:
			continue
		var npc_actor: Node3D = null
		if _npc_actors.has(nid):
			var na_var: Variant = _npc_actors.get(nid, null)
			if na_var is Node3D:
				npc_actor = na_var as Node3D
		if npc_actor == null:
			npc_actor = PawnActor3DScript.new()
			_pawn_container.add_child(npc_actor)
			_npc_actors[nid] = npc_actor

		var col: Color = Color.html(str(cdef.get("color_hex", "#d9c252")))
		var short_name: String = str(npc.get("label", str(cdef.get("name", cid)).split(" ")[0]))
		var nwpos: Vector3 = Prop3DFactoryScript.grid_to_world(float(npc.get("grid_x", 3.0)), float(npc.get("grid_y", 4.0)), grid_w, grid_h)
		npc_actor.visible = true
		npc_actor.position = nwpos
		npc_actor.call("setup_bd_sprite", npc_tex, short_name, col, "npc", target_h_px, _px_per_meter, cam_basis, npc_port)
		npc_actor.call("update_state", str(npc.get("action_state", "interacting")), is_night, low_moral)

func _is_combat_targetable(kind: String, eid: String) -> bool:
	if _combat_target_kind == "":
		return false
	if _combat_target_kind == "enemy" and kind == "enemy":
		return _combat_valid_targets.has(eid)
	if (_combat_target_kind == "ally" or _combat_target_kind == "ally_crisis") and kind == "ally":
		return _combat_valid_targets.has(eid)
	return false

func _draw_overlay_2d() -> void:
	if _overlay_control == null or _camera == null or not visible:
		return
	if _combat_stage_mode:
		IsoCombatStage3DScript.draw_combat_overlay_2d(self, _overlay_control, _camera)
		_draw_pawn_nameplates_2d()
		return
	if _title_backdrop_mode:
		return

	var loc: Dictionary = DataLoader.get_location(current_loc_id)
	var is_night: bool = (GameState.phase == "night")
	var low_moral: bool = GameState.get_lowest_moral() <= 40

	# Sorties
	var exits_var: Variant = loc.get("exits", [])
	if exits_var is Array:
		for exv in (exits_var as Array):
			if exv is Dictionary:
				var ex: Dictionary = exv as Dictionary
				var ewp: Vector3 = Prop3DFactoryScript.grid_to_world(float(ex.get("grid_x", float(grid_w) - 1.5)), float(ex.get("grid_y", float(grid_h) - 1.5)), grid_w, grid_h)
				var center: Vector2 = _camera.unproject_position(ewp)
				var col: Color = Color.html(str(ex.get("color_hex", "#4aa3df")))
				var pulse: float = 13.0 + sin(_pulse_time * 3.0) * 2.5
				var pts: PackedVector2Array = PackedVector2Array([
					center + Vector2(0.0, -pulse * 0.55),
					center + Vector2(pulse, 0.0),
					center + Vector2(0.0, pulse * 0.55),
					center + Vector2(-pulse, 0.0)
				])
				_overlay_control.draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.24))
				_overlay_control.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), col, 2.0)
				var lbl: String = "← " + str(ex.get("label", "Sortir"))
				var bp: Vector2 = center + Vector2(-58.0, 12.0)
				var bg_b: Color = Color(0.08, 0.09, 0.12, 0.88) if is_night else Color(0.10, 0.09, 0.08, 0.84)
				_overlay_control.draw_rect(Rect2(bp, Vector2(126.0, 18.0)), bg_b, true)
				_overlay_control.draw_rect(Rect2(bp, Vector2(126.0, 18.0)), col, false, 1.4)
				_overlay_control.draw_string(ThemeDB.fallback_font, bp + Vector2(5.0, 13.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, 118, 10, Color(0.95, 0.96, 0.98))

	# Hotspots
	var hs_var: Variant = loc.get("hotspots", [])
	if hs_var is Array:
		for hsv in (hs_var as Array):
			if hsv is Dictionary:
				var hs: Dictionary = hsv as Dictionary
				var req_phase: String = str(hs.get("phase", "any"))
				if req_phase != "any" and req_phase != GameState.phase and not (req_phase == "day" and GameState.phase == "twilight"):
					continue
				var hwp: Vector3 = Prop3DFactoryScript.grid_to_world(float(hs.get("grid_x", 0)) + 0.5, float(hs.get("grid_y", 0)) + 0.5, grid_w, grid_h)
				var center_h: Vector2 = _camera.unproject_position(hwp)
				var col_h: Color = Color.html(str(hs.get("color_hex", "#f28c28")))
				var pulse_h: float = 16.0 + sin(_pulse_time * 4.0) * 3.5
				var pts_h: PackedVector2Array = PackedVector2Array([
					center_h + Vector2(0.0, -pulse_h * 0.55),
					center_h + Vector2(pulse_h, 0.0),
					center_h + Vector2(0.0, pulse_h * 0.55),
					center_h + Vector2(-pulse_h, 0.0)
				])
				_overlay_control.draw_colored_polygon(pts_h, Color(col_h.r, col_h.g, col_h.b, 0.28))
				_overlay_control.draw_polyline(PackedVector2Array([pts_h[0], pts_h[1], pts_h[2], pts_h[3], pts_h[0]]), col_h, 2.2)
				var lbl_h: String = str(hs.get("label", "Inspecter"))
				var badge_pos: Vector2 = center_h + Vector2(-56.0, -34.0)
				var bg_badge: Color = Color(0.08, 0.08, 0.10, 0.86) if is_night else Color(0.10, 0.09, 0.08, 0.82)
				_overlay_control.draw_rect(Rect2(badge_pos, Vector2(142.0, 20.0)), bg_badge, true)
				_overlay_control.draw_rect(Rect2(badge_pos, Vector2(142.0, 20.0)), col_h, false, 1.5)
				_overlay_control.draw_string(ThemeDB.fallback_font, badge_pos + Vector2(5.0, 14.0), lbl_h, HORIZONTAL_ALIGNMENT_LEFT, 134, 11, Color(0.97, 0.95, 0.90))

	# Panneaux diégétiques
	var signs_var: Variant = loc.get("diegetic_signs", [])
	if signs_var is Array:
		for sv in (signs_var as Array):
			if not (sv is Dictionary):
				continue
			var sd: Dictionary = sv as Dictionary
			if bool(sd.get("night_or_low_moral", false)) and not (is_night or low_moral):
				continue
			var swp: Vector3 = Prop3DFactoryScript.grid_to_world(float(sd.get("grid_x", 3.5)), float(sd.get("grid_y", 3.0)), grid_w, grid_h) + Vector3(0.0, 1.8, 0.0)
			var sign_pos: Vector2 = _camera.unproject_position(swp) + Vector2(-84.0, -12.0)
			var sz_px: Vector2 = Vector2(168.0, 22.0)
			var normal_t: String = str(sd.get("normal_text", ""))
			var glitch_t: String = str(sd.get("glitch_text", normal_t))
			var odd_txt: String = glitch_t if ((is_night or low_moral) and glitch_t != "" and int(_pulse_time * 0.7) % 3 == 0) else normal_t
			if odd_txt != "":
				_overlay_control.draw_rect(Rect2(sign_pos, sz_px), Color(0.08, 0.12, 0.28, 0.92), true)
				_overlay_control.draw_rect(Rect2(sign_pos, sz_px), Color(0.32, 0.68, 0.95), false, 1.5)
				_overlay_control.draw_string(ThemeDB.fallback_font, sign_pos + Vector2(6.0, 15.0), odd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.88, 0.95, 1.0))

	_draw_pawn_nameplates_2d()

func _draw_pawn_nameplates_2d() -> void:
	var all_actors: Array[Node3D] = []
	for pv in _pawn_actors.values():
		if pv is Node3D and (pv as Node3D).visible:
			all_actors.append(pv as Node3D)
	for nv in _npc_actors.values():
		if nv is Node3D and (nv as Node3D).visible:
			all_actors.append(nv as Node3D)
	for ev in _combat_enemy_actors.values():
		if ev is Node3D and (ev as Node3D).visible:
			all_actors.append(ev as Node3D)

	for act in all_actors:
		var sname: String = str(act.get("short_name"))
		if sname == "":
			continue
		var head_wp: Vector3 = act.call("get_head_world_pos") as Vector3
		var sp: Vector2 = _camera.unproject_position(head_wp)
		var pw: float = maxf(60.0, float(sname.length()) * 7.0 + 14.0)
		var rect: Rect2 = Rect2(sp.x - pw * 0.5, sp.y - 22.0, pw, 18.0)
		var bcol: Color = act.get("char_color") as Color
		if bool(act.get("_combat_charging")):
			bcol = Color(1.0, 0.24, 0.24)
		elif bool(act.get("_combat_hovered")):
			bcol = Color(1.0, 0.94, 0.56)
		elif bool(act.get("_combat_active")):
			bcol = Color(1.0, 0.84, 0.24)
		_overlay_control.draw_rect(rect, Color(0.08, 0.08, 0.10, 0.88), true)
		_overlay_control.draw_rect(rect, bcol, false, 1.4)
		_overlay_control.draw_string(ThemeDB.fallback_font, rect.position + Vector2(4.0, 13.0), sname, HORIZONTAL_ALIGNMENT_CENTER, int(pw - 8.0), 11, Color(0.98, 0.96, 0.92))
