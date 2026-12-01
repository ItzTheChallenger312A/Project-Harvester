class_name WinterUITheme
extends RefCounted

# Winter Scrap-Workshop palette (high-contrast arctic steel + warm brass + festive accents)
const BG_PANEL := Color(0.067, 0.106, 0.165, 0.94)
const BG_CARD := Color(0.098, 0.153, 0.231, 0.95)
const BG_CARD_ALT := Color(0.125, 0.192, 0.286, 0.96)
const BORDER_STEEL := Color(0.28, 0.47, 0.64, 0.9)
const BORDER_ICE := Color(0.38, 0.78, 0.98, 1.0)
const BORDER_GOLD := Color(0.95, 0.73, 0.24, 1.0)
const BORDER_MATCH := Color(0.28, 0.88, 0.56, 1.0)

const TEXT_PRIMARY := Color(0.92, 0.96, 1.0, 1.0)
const TEXT_MUTED := Color(0.62, 0.74, 0.86, 1.0)
const ACCENT_CYAN := Color(0.36, 0.80, 0.98, 1.0)
const ACCENT_AMBER := Color(0.94, 0.67, 0.24, 1.0)
const ACCENT_GREEN := Color(0.26, 0.78, 0.49, 1.0)
const ACCENT_RED := Color(0.88, 0.31, 0.31, 1.0)
const ACCENT_RELIC := Color(0.98, 0.45, 0.78, 1.0)

const TIER_COLORS: Array[Color] = [
	Color(0.65, 0.72, 0.8, 1.0),
	Color(0.68, 0.76, 0.84, 1.0), # *1 Scrap
	Color(0.55, 0.84, 0.62, 1.0), # *2 Tarnished
	Color(0.36, 0.78, 0.98, 1.0), # *3 Pure
	Color(0.64, 0.90, 0.34, 1.0), # *4 Toxic
	Color(0.45, 0.90, 1.00, 1.0), # *5 Frozen
	Color(0.95, 0.68, 0.26, 1.0), # *6 Geared
	Color(0.98, 0.38, 0.32, 1.0), # *7 Magmatic
	Color(1.00, 0.84, 0.22, 1.0), # *8 Gilded
]

const SLOT_SYMBOL_COLORS: Dictionary = {
	"DRONE": Color(0.22, 0.76, 0.92, 1.0),
	"CANDY": Color(0.92, 0.36, 0.38, 1.0),
	"SNOW": Color(0.52, 0.78, 0.98, 1.0),
	"STAR": Color(0.96, 0.75, 0.24, 1.0),
	"TECH": Color(0.36, 0.88, 0.58, 1.0),
	"IMPRINT": Color(0.72, 0.52, 0.96, 1.0),
	"JOKER": Color(1.00, 0.86, 0.32, 1.0),
}


static func make_box(
	bg: Color,
	border: Color = BORDER_STEEL,
	border_w: int = 1,
	radius: int = 5,
	pad_x: int = 10,
	pad_y: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func style_button(
	btn: Button,
	base_bg: Color = Color(0.14, 0.22, 0.33, 1.0),
	border: Color = BORDER_STEEL,
	text_col: Color = TEXT_PRIMARY
) -> void:
	btn.add_theme_stylebox_override("normal", make_box(base_bg, border, 1, 4, 10, 6))
	btn.add_theme_stylebox_override("hover", make_box(base_bg.lightened(0.12), BORDER_ICE, 1, 4, 10, 6))
	btn.add_theme_stylebox_override("focus", make_box(base_bg.lightened(0.16), BORDER_GOLD, 2, 4, 10, 6))
	btn.add_theme_stylebox_override("pressed", make_box(base_bg.darkened(0.15), BORDER_GOLD, 1, 4, 10, 6))
	btn.add_theme_stylebox_override("disabled", make_box(Color(0.08, 0.11, 0.16, 0.7), Color(0.2, 0.26, 0.34, 0.5), 1, 4, 10, 6))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.52, 0.62, 0.8))


static func tier_color(tier: int) -> Color:
	if tier >= 99:
		return ACCENT_RELIC
	return TIER_COLORS[clampi(tier, 1, TIER_COLORS.size() - 1)]
