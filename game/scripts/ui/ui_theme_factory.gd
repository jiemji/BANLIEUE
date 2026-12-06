## Fabrique centralisée de ressources Theme par scénario (variations & palette partagées, zéro churn StyleBoxFlat).
class_name UiThemeFactory
extends RefCounted

static var _theme_cache: Dictionary = {}

## Vide le cache de ressources Theme (à appeler dans DataLoader._exit_tree pour éviter toute fuite ObjectDB).
static func clear_cache() -> void:
	_theme_cache.clear()

static func _make_box(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb

## Retourne la ressource Theme mise en cache pour le pack scénario actif (et ses surcharges theme.json).
static func get_active_theme() -> Theme:
	var key: String = "%s|%s" % [DataLoader.active_scenario_id, JSON.stringify(DataLoader.ui_theme)]
	if _theme_cache.has(key):
		var cached_v: Variant = _theme_cache.get(key, null)
		if cached_v is Theme:
			return cached_v as Theme

	var col_bg_panel: Color = DataLoader.get_theme_color("bg_panel", Color(0.08, 0.08, 0.10, 0.96))
	var col_bg_side: Color = DataLoader.get_theme_color("bg_side", Color(0.09, 0.09, 0.11, 0.93))
	var col_bg_card: Color = DataLoader.get_theme_color("bg_card", Color(0.11, 0.11, 0.14, 0.98))
	var col_border_primary: Color = DataLoader.get_theme_color("border_primary", Color(0.85, 0.17, 0.17))
	var col_border_secondary: Color = DataLoader.get_theme_color("border_secondary", Color(0.28, 0.30, 0.36))
	var col_accent_primary: Color = DataLoader.get_theme_color("accent_primary", Color(0.95, 0.55, 0.16))
	var col_accent_secondary: Color = DataLoader.get_theme_color("accent_secondary", Color(0.32, 0.68, 0.95))
	var col_text_primary: Color = DataLoader.get_theme_color("text_primary", Color(0.96, 0.94, 0.88))
	var col_text_muted: Color = DataLoader.get_theme_color("text_muted", Color(0.76, 0.78, 0.82))

	var t: Theme = Theme.new()

	var fonts_v: Variant = DataLoader.ui_theme.get("fonts", {})
	if fonts_v is Dictionary:
		var main_font_raw: String = str((fonts_v as Dictionary).get("main", "")).strip_edges()
		if main_font_raw != "":
			var main_font_path: String = DataLoader.resolve_scenario_path(main_font_raw)
			if main_font_path != "" and ResourceLoader.exists(main_font_path):
				var loaded_font: Font = load(main_font_path) as Font
				if loaded_font != null:
					t.default_font = loaded_font
		var base_sz: int = int((fonts_v as Dictionary).get("base_size", 0))
		if base_sz > 0:
			t.default_font_size = base_sz

	# Palette centralisée
	t.set_color(&"bg_panel", &"Palette", col_bg_panel)
	t.set_color(&"bg_side", &"Palette", col_bg_side)
	t.set_color(&"bg_card", &"Palette", col_bg_card)
	t.set_color(&"border_primary", &"Palette", col_border_primary)
	t.set_color(&"border_secondary", &"Palette", col_border_secondary)
	t.set_color(&"accent_primary", &"Palette", col_accent_primary)
	t.set_color(&"accent_secondary", &"Palette", col_accent_secondary)
	t.set_color(&"text_primary", &"Palette", col_text_primary)
	t.set_color(&"text_muted", &"Palette", col_text_muted)

	# PanelContainer base + variations sémantiques
	t.set_stylebox(&"panel", &"PanelContainer", _make_box(col_bg_panel, col_border_secondary, 2, 10))
	t.set_type_variation(&"PanelPrimary", &"PanelContainer")
	t.set_stylebox(&"panel", &"PanelPrimary", _make_box(col_bg_panel, col_border_primary, 3, 16))

	t.set_type_variation(&"PanelTopBar", &"PanelContainer")
	t.set_stylebox(&"panel", &"PanelTopBar", _make_box(col_bg_panel, col_border_primary, 2, 8))

	t.set_type_variation(&"PanelSide", &"PanelContainer")
	t.set_stylebox(&"panel", &"PanelSide", _make_box(col_bg_side, col_border_secondary, 2, 8))

	t.set_type_variation(&"PanelCard", &"PanelContainer")
	t.set_stylebox(&"panel", &"PanelCard", _make_box(col_bg_card, col_border_secondary, 1, 8))

	t.set_type_variation(&"PanelCardAccent", &"PanelContainer")
	t.set_stylebox(&"panel", &"PanelCardAccent", _make_box(col_bg_card, col_accent_primary, 2, 10))

	t.set_type_variation(&"PanelConfirm", &"PanelContainer")
	t.set_stylebox(&"panel", &"PanelConfirm", _make_box(col_bg_panel, col_accent_primary, 3, 20))

	# Button variations
	t.set_type_variation(&"ButtonAccent", &"Button")
	t.set_stylebox(&"normal", &"ButtonAccent", _make_box(Color(0.28, 0.14, 0.08), col_accent_primary, 2, 5))
	t.set_stylebox(&"hover", &"ButtonAccent", _make_box(Color(0.36, 0.18, 0.10), col_accent_primary, 2, 5))

	t.set_type_variation(&"ButtonPositive", &"Button")
	t.set_stylebox(&"normal", &"ButtonPositive", _make_box(Color(0.10, 0.24, 0.14), Color(0.46, 0.90, 0.56), 2, 5))
	t.set_stylebox(&"hover", &"ButtonPositive", _make_box(Color(0.14, 0.32, 0.19), Color(0.56, 0.96, 0.66), 2, 5))

	# Label variations
	t.set_type_variation(&"LabelAccent", &"Label")
	t.set_color(&"font_color", &"LabelAccent", col_accent_primary)

	t.set_type_variation(&"LabelSecondary", &"Label")
	t.set_color(&"font_color", &"LabelSecondary", col_accent_secondary)

	t.set_type_variation(&"LabelMuted", &"Label")
	t.set_color(&"font_color", &"LabelMuted", col_text_muted)

	_theme_cache[key] = t
	return t

## Applique le Theme actif sur un nœud Control racine pour cascade automatique sur ses enfants.
static func apply_to_control(ctrl: Control) -> Theme:
	var t: Theme = get_active_theme()
	if ctrl != null:
		ctrl.theme = t
	return t

## Retourne la couleur configurée pour une jauge (theme.json["gauge_colors"]) avec fallback.
static func get_gauge_color(gauge_id: String, fallback: Color) -> Color:
	var gc_v: Variant = DataLoader.ui_theme.get("gauge_colors", {})
	if gc_v is Dictionary and (gc_v as Dictionary).has(gauge_id):
		return DataLoader.parse_theme_color_value((gc_v as Dictionary).get(gauge_id), fallback)
	return fallback

## Retourne la couleur configurée pour un palier d'action (theme.json["action_tier_colors"]) avec fallback.
static func get_action_tier_color(tier_id: String, fallback: Color) -> Color:
	var tc_v: Variant = DataLoader.ui_theme.get("action_tier_colors", {})
	if tc_v is Dictionary and (tc_v as Dictionary).has(tier_id):
		return DataLoader.parse_theme_color_value((tc_v as Dictionary).get(tier_id), fallback)
	return fallback
