## Vue dédiée aux fiches de combattant (actif bas-gauche, survol bas-droite) et styles par palier d'action.
class_name CombatSheetView
extends RefCounted

const UiThemeFactoryScript: GDScript = preload("res://scripts/ui/ui_theme_factory.gd")

static func make_box(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb

static func apply_action_level_style(btn: Button, cost_tick: int, is_disabled: bool, is_flaw: bool) -> void:
	var accent: Color = UiThemeFactoryScript.get_action_tier_color("fast", Color(0.22, 0.90, 0.76))
	var bg_norm: Color = Color(0.06, 0.19, 0.19, 0.96)
	var bg_hov: Color = Color(0.10, 0.27, 0.27, 0.98)
	var bg_dis: Color = Color(0.05, 0.11, 0.12, 0.78)
	var bd_dis: Color = Color(0.16, 0.50, 0.44, 0.65)
	var fg_norm: Color = Color(0.84, 1.0, 0.96)
	var fg_dis: Color = Color(0.52, 0.74, 0.70, 0.80)
	if cost_tick == 2:
		accent = UiThemeFactoryScript.get_action_tier_color("standard", Color(0.38, 0.66, 0.98))
		bg_norm = Color(0.08, 0.13, 0.22, 0.96)
		bg_hov = Color(0.13, 0.20, 0.32, 0.98)
		bg_dis = Color(0.06, 0.09, 0.14, 0.78)
		bd_dis = Color(0.24, 0.38, 0.58, 0.65)
		fg_norm = Color(0.88, 0.94, 1.0)
		fg_dis = Color(0.56, 0.65, 0.78, 0.80)
	elif cost_tick >= 3:
		accent = UiThemeFactoryScript.get_action_tier_color("heavy", Color(0.98, 0.54, 0.16))
		bg_norm = Color(0.22, 0.12, 0.05, 0.96)
		bg_hov = Color(0.31, 0.17, 0.07, 0.98)
		bg_dis = Color(0.13, 0.08, 0.05, 0.78)
		bd_dis = Color(0.56, 0.33, 0.14, 0.65)
		fg_norm = Color(1.0, 0.90, 0.78)
		fg_dis = Color(0.76, 0.62, 0.50, 0.80)

	var make_lvl_sb: Callable = func(bg: Color, bd: Color) -> StyleBoxFlat:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = bd
		sb.border_width_left = 4
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.content_margin_left = 6
		sb.content_margin_right = 4
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		return sb

	if is_flaw and not is_disabled:
		btn.add_theme_stylebox_override("normal", make_lvl_sb.call(Color(0.20, 0.09, 0.10, 0.96), accent) as StyleBoxFlat)
		btn.add_theme_stylebox_override("hover", make_lvl_sb.call(Color(0.28, 0.12, 0.13, 0.98), Color(0.96, 0.42, 0.40)) as StyleBoxFlat)
		btn.add_theme_stylebox_override("pressed", make_lvl_sb.call(Color(0.34, 0.14, 0.15, 0.98), accent) as StyleBoxFlat)
		btn.add_theme_color_override("font_color", Color(1.0, 0.62, 0.58))
	else:
		btn.add_theme_stylebox_override("normal", make_lvl_sb.call(bg_norm, accent) as StyleBoxFlat)
		btn.add_theme_stylebox_override("hover", make_lvl_sb.call(bg_hov, accent.lightened(0.15)) as StyleBoxFlat)
		btn.add_theme_stylebox_override("pressed", make_lvl_sb.call(bg_hov.lightened(0.08), Color.WHITE) as StyleBoxFlat)
		btn.add_theme_color_override("font_color", fg_norm)
	btn.add_theme_stylebox_override("disabled", make_lvl_sb.call(bg_dis, bd_dis) as StyleBoxFlat)
	btn.add_theme_color_override("font_disabled_color", fg_dis)
