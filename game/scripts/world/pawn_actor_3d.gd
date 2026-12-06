## Pion personnage BD 3D avec vrai sprite illustré, ombre 4h au sol, contour 2px et X-Ray GPU sans auto-occlusion.
extends Node3D

const PawnSpriteShader: Shader = preload("res://shaders/pawn_sprite_3d.gdshader")
const PawnXrayShader: Shader = preload("res://shaders/pawn_xray_sprite_3d.gdshader")
const PawnShadowShader: Shader = preload("res://shaders/pawn_shadow_3d.gdshader")
const CombatTileMaterial: ShaderMaterial = preload("res://shaders/combat_tile_3d_material.tres")

var _is_3d_pawn: bool = true
var _is_standee: bool = false

var short_name: String = ""
var char_color: Color = Color(0.95, 0.55, 0.16)
var role_kind: String = "ally"
var head_height: float = 1.92

var _sprite_pivot: Node3D = null
var _body_mesh: MeshInstance3D = null
var _xray_mesh: MeshInstance3D = null
var _shadow_mesh: MeshInstance3D = null
var _ground_ring: MeshInstance3D = null

var _body_mat: ShaderMaterial = null
var _xray_mat: ShaderMaterial = null
var _shadow_mat: ShaderMaterial = null

var _active_tex: Texture2D = null
var _custom_model_node: Node3D = null
var _custom_model_path: String = ""
var _target_h_px: float = 81.0
var _px_per_meter: float = 40.0
var _size_m: Vector2 = Vector2(1.0, 2.0)

var _action_state: String = "idle"
var _is_night: bool = false
var _low_moral: bool = false
var _dimmed: bool = false
var _combat_active: bool = false
var _combat_hovered: bool = false
var _combat_targetable: bool = false
var _combat_target_kind: String = ""
var _combat_stunned: bool = false
var _combat_charging: bool = false

var _anim_time: float = 0.0
var _flip_h: bool = false
var _last_world_pos: Vector3 = Vector3.ZERO
var _has_last_pos: bool = false

func _ready() -> void:
	_ensure_rig_containers()

func _ensure_rig_containers() -> void:
	if _sprite_pivot != null:
		return

	_ground_ring = MeshInstance3D.new()
	var q_ring: QuadMesh = QuadMesh.new()
	q_ring.size = Vector2(1.36, 1.36)
	_ground_ring.mesh = q_ring
	_ground_ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_ground_ring.position = Vector3(0.0, 0.028, 0.0)
	_ground_ring.material_override = CombatTileMaterial
	_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_ring.visible = false
	add_child(_ground_ring)

	_shadow_mat = ShaderMaterial.new()
	_shadow_mat.shader = PawnShadowShader
	_shadow_mat.render_priority = 0

	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.mesh = QuadMesh.new()
	_shadow_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_shadow_mesh.material_override = _shadow_mat
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)

	_sprite_pivot = Node3D.new()
	add_child(_sprite_pivot)

	_xray_mat = ShaderMaterial.new()
	_xray_mat.shader = PawnXrayShader
	_xray_mat.render_priority = 1

	_xray_mesh = MeshInstance3D.new()
	_xray_mesh.mesh = QuadMesh.new()
	_xray_mesh.material_override = _xray_mat
	_xray_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite_pivot.add_child(_xray_mesh)

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = PawnSpriteShader
	_body_mat.render_priority = 2

	_body_mesh = MeshInstance3D.new()
	_body_mesh.mesh = QuadMesh.new()
	_body_mesh.material_override = _body_mat
	_body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite_pivot.add_child(_body_mesh)

func setup_bd_sprite(
	tex: Texture2D,
	short_name_in: String,
	char_col: Color,
	role_kind_in: String,
	target_h_px: float,
	px_per_meter: float,
	cam_basis: Basis,
	portrait_fallback: Texture2D = null
) -> void:
	_ensure_rig_containers()
	short_name = short_name_in
	char_color = char_col
	role_kind = role_kind_in
	_px_per_meter = maxf(px_per_meter, 1.0)
	_sprite_pivot.transform.basis = cam_basis

	var chosen_tex: Texture2D = tex if tex != null else portrait_fallback
	if chosen_tex == null:
		return
	if _custom_model_node != null and is_instance_valid(_custom_model_node):
		_custom_model_node.queue_free()
		_custom_model_node = null
		_custom_model_path = ""
	if _body_mesh != null:
		_body_mesh.visible = true
	if _xray_mesh != null:
		_xray_mesh.visible = true

	var need_resize: bool = (_active_tex != chosen_tex) or not is_equal_approx(_target_h_px, target_h_px)
	_active_tex = chosen_tex
	_target_h_px = target_h_px

	if need_resize:
		var tsz: Vector2 = chosen_tex.get_size()
		var char_px_h: float = maxf(tsz.y - 26.0, 1.0)
		var s: float = target_h_px / char_px_h
		var w_px: float = tsz.x * s
		var h_px: float = tsz.y * s
		var w_m: float = w_px / _px_per_meter
		var h_m: float = h_px / _px_per_meter
		_size_m = Vector2(w_m, h_m)

		var q_body: QuadMesh = _body_mesh.mesh as QuadMesh
		q_body.size = _size_m
		var q_xray: QuadMesh = _xray_mesh.mesh as QuadMesh
		q_xray.size = _size_m

		var foot_pad_m: float = (10.0 * s) / _px_per_meter
		var y_center: float = h_m * 0.5 - foot_pad_m
		_body_mesh.position = Vector3(0.0, y_center, 0.0)
		_xray_mesh.position = Vector3(0.0, y_center, 0.0)
		head_height = maxf(0.6, h_m - foot_pad_m)

		var q_sh: QuadMesh = _shadow_mesh.mesh as QuadMesh
		q_sh.size = Vector2(w_m * 0.85, h_m * 0.52)
		_shadow_mesh.position = Vector3(w_m * 0.24, 0.015, h_m * 0.14)

		_body_mat.set_shader_parameter(&"sprite_tex", chosen_tex)
		_body_mat.set_shader_parameter(&"render_size", Vector2(w_px, h_px))
		_xray_mat.set_shader_parameter(&"sprite_tex", chosen_tex)
		_xray_mat.set_shader_parameter(&"render_size", Vector2(w_px, h_px))
		_shadow_mat.set_shader_parameter(&"sprite_tex", chosen_tex)

	_apply_visual_params()

func update_cam_basis(cam_basis: Basis) -> void:
	if _sprite_pivot != null:
		_sprite_pivot.transform.basis = cam_basis

func set_facing_yaw(yaw_rad: float) -> void:
	_flip_h = (sin(yaw_rad) < -0.15)
	_apply_flip_param()

## Remplace le QuadMesh 2.5D par un modèle 3D personnalisé (.glb/.tscn) tout en conservant l'ombre au sol et l'anneau.
func set_custom_model_3d(model_path: String, scale_vec: Vector3 = Vector3.ONE) -> bool:
	var resolved: String = DataLoader.resolve_scenario_path(model_path)
	if resolved == "" or not ResourceLoader.exists(resolved):
		return false
	if _custom_model_path == resolved and _custom_model_node != null and is_instance_valid(_custom_model_node):
		_custom_model_node.scale = scale_vec
		return true
	var ps: PackedScene = load(resolved) as PackedScene
	if ps == null:
		return false
	var inst: Node = ps.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return false
	if _custom_model_node != null and is_instance_valid(_custom_model_node):
		_custom_model_node.queue_free()
	var n3: Node3D = inst as Node3D
	n3.scale = scale_vec
	add_child(n3)
	_custom_model_node = n3
	_custom_model_path = resolved
	if _body_mesh != null:
		_body_mesh.visible = false
	if _xray_mesh != null:
		_xray_mesh.visible = false
	return true

## Découpe une frame d'une spritesheet (hframes x vframes) via AtlasTexture pour l'afficher sur le pion 2.5D.
func set_spritesheet_frame(sheet_tex: Texture2D, short_name_in: String, char_col: Color, role_kind_in: String, cam_basis: Basis, hframes: int, vframes: int, frame_idx: int, target_h_px: float = 81.0, px_per_meter: float = 40.0) -> void:
	if sheet_tex == null:
		return
	var hf: int = maxi(1, hframes)
	var vf: int = maxi(1, vframes)
	if hf == 1 and vf == 1:
		setup_bd_sprite(sheet_tex, short_name_in, char_col, role_kind_in, target_h_px, px_per_meter, cam_basis)
		return
	var total: int = hf * vf
	var idx: int = clampi(frame_idx, 0, total - 1)
	var col: int = idx % hf
	var row: int = int(idx / hf)
	var sz: Vector2 = sheet_tex.get_size()
	var fw: float = sz.x / float(hf)
	var fh: float = sz.y / float(vf)
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = sheet_tex
	atlas.region = Rect2(float(col) * fw, float(row) * fh, fw, fh)
	setup_bd_sprite(atlas, short_name_in, char_col, role_kind_in, target_h_px, px_per_meter, cam_basis)

func _apply_flip_param() -> void:
	var fv: float = 1.0 if _flip_h else 0.0
	if _body_mat != null:
		_body_mat.set_shader_parameter(&"flip_h", fv)
	if _xray_mat != null:
		_xray_mat.set_shader_parameter(&"flip_h", fv)
	if _shadow_mat != null:
		_shadow_mat.set_shader_parameter(&"flip_h", fv)

func update_state(action_state: String, is_night: bool, low_moral: bool) -> void:
	_action_state = action_state
	_is_night = is_night
	_low_moral = low_moral
	_apply_visual_params()

func set_combat_highlight(
	is_active: bool,
	is_targetable: bool,
	is_hovered: bool,
	is_dimmed: bool,
	target_kind: String = "",
	_pulse_t: float = 0.0,
	is_stunned: bool = false,
	is_charging: bool = false
) -> void:
	_combat_active = is_active
	_combat_targetable = is_targetable
	_combat_hovered = is_hovered
	_dimmed = is_dimmed
	_combat_target_kind = target_kind
	_combat_stunned = is_stunned
	_combat_charging = is_charging
	_apply_visual_params()

func _default_xray_color() -> Color:
	if role_kind == "enemy":
		return Color(1.0, 0.34, 0.28, 0.88)
	if role_kind == "npc":
		return Color(0.98, 0.78, 0.28, 0.84)
	return Color(0.24, 0.88, 1.0, 0.88)

func _apply_visual_params() -> void:
	if _body_mat == null or _xray_mat == null:
		return
	var outline_col: Color = Color(0.06, 0.06, 0.08, 1.0)
	var outline_px: float = 2.0
	var tint_col: Color = Color(0.84, 0.87, 0.94, 1.0) if _is_night else Color.WHITE

	if _combat_charging:
		outline_col = Color(1.0, 0.22, 0.22, 1.0)
		outline_px = 4.0
	elif _combat_hovered:
		outline_col = Color(1.0, 0.94, 0.56, 1.0)
		outline_px = 3.6
	elif _combat_active:
		outline_col = Color(1.0, 0.84, 0.24, 1.0)
		outline_px = 3.4
	elif _combat_targetable:
		outline_col = Color(0.98, 0.28, 0.28, 1.0) if _combat_target_kind == "enemy" else Color(0.32, 0.88, 0.96, 1.0)
		outline_px = 3.0
	elif _combat_stunned:
		outline_col = Color(0.76, 0.52, 0.98, 1.0)
		outline_px = 2.8
		tint_col = Color(0.84, 0.78, 0.96, 0.96)
	elif _action_state == "moving":
		outline_col = Color(0.32, 0.82, 0.96, 1.0)
	elif _action_state == "stress":
		outline_col = Color(0.96, 0.26, 0.24, 1.0)
	elif _action_state == "guarding":
		outline_col = Color(0.95, 0.65, 0.20, 1.0)
	elif _action_state == "interacting":
		outline_col = Color(0.98, 0.85, 0.35, 1.0)

	if _dimmed and not _combat_hovered and not _combat_active:
		tint_col = Color(0.56, 0.58, 0.66, 0.90)

	var xray_col: Color = _default_xray_color()
	if _combat_charging:
		xray_col = Color(1.0, 0.24, 0.20, 0.94)
	elif _combat_active:
		xray_col = Color(1.0, 0.86, 0.28, 0.92)

	_body_mat.set_shader_parameter(&"outline_color", outline_col)
	_body_mat.set_shader_parameter(&"outline_px", outline_px)
	_body_mat.set_shader_parameter(&"tint_color", tint_col)
	_xray_mat.set_shader_parameter(&"xray_color", xray_col)
	_apply_flip_param()

	if _shadow_mat != null:
		_shadow_mat.set_shader_parameter(&"shadow_alpha", 0.54 if _is_night else 0.42)

	if _ground_ring != null:
		var show_ring: bool = _combat_active or _combat_hovered or _combat_targetable or _combat_stunned or _combat_charging
		_ground_ring.visible = show_ring
		if show_ring:
			var rcol: Color = char_color
			if _combat_charging:
				rcol = Color(1.0, 0.22, 0.22)
			elif _combat_hovered:
				rcol = Color(1.0, 0.94, 0.56)
			elif _combat_active:
				rcol = Color(1.0, 0.84, 0.24)
			elif _combat_targetable:
				rcol = Color(0.98, 0.28, 0.28) if _combat_target_kind == "enemy" else Color(0.32, 0.90, 0.98)
			elif _combat_stunned:
				rcol = Color(0.76, 0.52, 0.98)
			_ground_ring.set_instance_shader_parameter(&"fill_color", Color(rcol.r, rcol.g, rcol.b, 0.26))
			_ground_ring.set_instance_shader_parameter(&"border_color", Color(rcol.r, rcol.g, rcol.b, 0.95))
			_ground_ring.set_instance_shader_parameter(&"border_width", 0.08)

func _process(delta: float) -> void:
	if not visible or _sprite_pivot == null:
		return
	_anim_time += delta

	if _has_last_pos:
		var vel: Vector3 = position - _last_world_pos
		if vel.length() > 0.008:
			var dx_screen: float = vel.dot(_sprite_pivot.transform.basis.x)
			if absf(dx_screen) > 0.004:
				var new_flip: bool = (dx_screen < 0.0)
				if new_flip != _flip_h:
					_flip_h = new_flip
					_apply_flip_param()
	_last_world_pos = position
	_has_last_pos = true

	var bob_y: float = 0.0
	var tilt_z: float = 0.0
	if _combat_stunned:
		tilt_z = sin(_anim_time * 5.0) * 0.06
	elif _action_state == "moving":
		bob_y = absf(sin(_anim_time * 11.0)) * 0.08
		tilt_z = sin(_anim_time * 11.0) * 0.03
	elif _combat_charging:
		bob_y = sin(_anim_time * 12.0) * 0.04
	else:
		bob_y = sin(_anim_time * 2.4) * 0.014

	_sprite_pivot.position.y = bob_y
	if _body_mesh != null:
		_body_mesh.rotation.z = tilt_z
	if _xray_mesh != null:
		_xray_mesh.rotation.z = tilt_z

func get_head_world_pos() -> Vector3:
	return global_position + Vector3(0.0, head_height, 0.0)

func get_screen_bounds(cam: Camera3D) -> Rect2:
	if cam == null:
		return Rect2()
	var feet_2d: Vector2 = cam.unproject_position(global_position)
	var head_2d: Vector2 = cam.unproject_position(get_head_world_pos())
	var h_px: float = maxf(68.0, feet_2d.y - head_2d.y)
	var w_px: float = maxf(48.0, h_px * 0.44)
	return Rect2(feet_2d.x - w_px * 0.5, head_2d.y - 6.0, w_px, h_px + 12.0)
