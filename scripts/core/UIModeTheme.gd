extends RefCounted
## UIModeTheme - shared visual tokens for world, dungeon, and combat mode panels.

const COLOR_BG_ROOT := Color("#14181D")
const COLOR_BG_PANEL := Color("#1C232B")
const COLOR_BG_PANEL_SOFT := Color("#232C36")
const COLOR_BG_PANEL_ELEVATED := Color("#2B3642")
const COLOR_BG_PAPER := Color("#D8D0C2")
const COLOR_BG_PAPER_SHADE := Color("#C8BDAA")

const COLOR_LINE_BASE := Color("#415062")
const COLOR_LINE_STRONG := Color("#71829A")
const COLOR_LINE_GOLD := Color("#8E7344")
const COLOR_LINE_COPPER := Color("#81533E")

const COLOR_TEXT_PRIMARY := Color("#E7E2D8")
const COLOR_TEXT_SECONDARY := Color("#B8C2CF")
const COLOR_TEXT_MUTED := Color("#8694A6")
const COLOR_TEXT_ON_PAPER := Color("#2F2A24")

const COLOR_TITLE := Color("#F7D774")
const COLOR_SUBTITLE := Color("#C8D2E8")
const COLOR_HINT := Color("#94A2C1")
const COLOR_INFO := Color("#A9B8CF")
const COLOR_ACTION := Color("#F7D774")
const COLOR_ACTION_TINT := Color("#FFF2BF")
const COLOR_WARNING := Color("#F3C55A")
const COLOR_DANGER := Color("#F06A7F")
const COLOR_SUCCESS := Color("#76D08C")
const COLOR_ENCOUNTER := Color("#F3B98A")
const COLOR_COMBAT := Color("#F26D6D")
const COLOR_COMBAT_SUBTITLE := Color("#D9DFEC")
const COLOR_DIALOGUE := Color("#D7B56D")
const COLOR_DIALOGUE_SOFT := Color("#F0D89A")
const COLOR_DIALOGUE_ACCENT := Color("#8B7FA8")

const OUTER_MARGIN := 16
const CARD_MARGIN := 10
const CENTER_HOST_MARGIN := 12

const SPACE_XS := 4
const SPACE_SM := 8
const SPACE_MD := 12
const SPACE_LG := 16
const SPACE_XL := 24
const SPACE_XXL := 32

const RADIUS_SM := 6
const RADIUS_MD := 8
const RADIUS_LG := 10

const TOP_BAR_HEIGHT := 76
const WORLD_LEFT_PANEL_WIDTH := 300
const WORLD_RIGHT_PANEL_WIDTH := 255
const MODE_RIGHT_COLUMN_WIDTH := 288

const DUNGEON_MAP_MIN_HEIGHT := 248
const DUNGEON_SEGMENT_MIN_HEIGHT := 220
const DUNGEON_EXIT_MIN_HEIGHT := 84
const DUNGEON_RULES_MIN_HEIGHT := 140
const DUNGEON_LOG_MIN_HEIGHT := 240

const COMBAT_PLAYER_MIN_WIDTH := 192
const COMBAT_ACTION_MIN_WIDTH := 104
const COMBAT_LOG_MIN_WIDTH := 228
const COMBAT_SPELL_BUTTON_MIN_WIDTH := 88
const WORLD_NOTE_MIN_HEIGHT := 84
const WORLD_INVENTORY_MIN_HEIGHT := 108

const FONT_SIZE_TITLE := 18
const FONT_SIZE_SUBTITLE := 12
const FONT_SIZE_SECTION := 13
const FONT_SIZE_SMALL := 11
const FONT_SIZE_BODY := 11
const FONT_SIZE_HINT := 10

const BUTTON_HEIGHT := 32
const BUTTON_HEIGHT_COMPACT := 30

static func make_panel_style(variant: String = "primary") -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = RADIUS_MD
	style.corner_radius_top_right = RADIUS_MD
	style.corner_radius_bottom_right = RADIUS_MD
	style.corner_radius_bottom_left = RADIUS_MD
	style.content_margin_left = SPACE_MD
	style.content_margin_right = SPACE_MD
	style.content_margin_top = SPACE_MD
	style.content_margin_bottom = SPACE_MD
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.14)
	style.shadow_size = 1

	match variant:
		"secondary":
			style.bg_color = COLOR_BG_PANEL_SOFT
			style.border_color = COLOR_LINE_BASE
			style.corner_radius_top_left = RADIUS_SM
			style.corner_radius_top_right = RADIUS_SM
			style.corner_radius_bottom_right = RADIUS_SM
			style.corner_radius_bottom_left = RADIUS_SM
		"elevated":
			style.bg_color = COLOR_BG_PANEL_ELEVATED
			style.border_color = COLOR_LINE_STRONG
			style.border_width_left = 2
			style.border_width_top = 2
			style.border_width_right = 2
			style.border_width_bottom = 2
			style.corner_radius_top_left = RADIUS_LG
			style.corner_radius_top_right = RADIUS_LG
			style.corner_radius_bottom_right = RADIUS_LG
			style.corner_radius_bottom_left = RADIUS_LG
			style.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
			style.shadow_size = 2
		"paper":
			style.bg_color = COLOR_BG_PAPER
			style.border_color = COLOR_LINE_GOLD
			style.border_width_left = 2
			style.border_width_top = 2
			style.border_width_right = 2
			style.border_width_bottom = 2
			style.shadow_color = Color(0.0, 0.0, 0.0, 0.08)
			style.shadow_size = 1
		"inset":
			style.bg_color = COLOR_BG_ROOT
			style.border_color = COLOR_LINE_BASE
			style.shadow_color = Color(0.0, 0.0, 0.0, 0.0)
			style.shadow_size = 0
		"accent":
			style.bg_color = COLOR_BG_PANEL_ELEVATED
			style.border_color = COLOR_DIALOGUE
			style.border_width_left = 2
			style.border_width_top = 2
			style.border_width_right = 2
			style.border_width_bottom = 2
			style.corner_radius_top_left = RADIUS_LG
			style.corner_radius_top_right = RADIUS_LG
			style.corner_radius_bottom_right = RADIUS_LG
			style.corner_radius_bottom_left = RADIUS_LG
			style.shadow_color = Color(0.0, 0.0, 0.0, 0.24)
			style.shadow_size = 2
		_:
			style.bg_color = COLOR_BG_PANEL
			style.border_color = COLOR_LINE_BASE

	return style

static func make_button_style(kind: String = "secondary", state: String = "normal") -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = RADIUS_SM
	style.corner_radius_top_right = RADIUS_SM
	style.corner_radius_bottom_right = RADIUS_SM
	style.corner_radius_bottom_left = RADIUS_SM
	style.content_margin_left = SPACE_MD
	style.content_margin_right = SPACE_MD
	style.content_margin_top = SPACE_SM
	style.content_margin_bottom = SPACE_SM
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1

	var bg := COLOR_BG_PANEL_SOFT
	var border := COLOR_LINE_BASE

	match kind:
		"primary":
			bg = COLOR_BG_PANEL_ELEVATED
			border = COLOR_LINE_GOLD
		"danger":
			bg = Color("#34262A")
			border = COLOR_DANGER
		"mode_tab":
			bg = COLOR_BG_PANEL_SOFT
			border = COLOR_LINE_BASE
		"choice":
			bg = Color("#26202A")
			border = COLOR_DIALOGUE_ACCENT
		_:
			bg = COLOR_BG_PANEL_SOFT
			border = COLOR_LINE_BASE

	match state:
		"hover":
			bg = bg.lerp(Color.WHITE, 0.06)
			border = border.lerp(Color.WHITE, 0.18)
		"pressed":
			bg = bg.darkened(0.08)
			border = border.lerp(Color.BLACK, 0.12)
		"disabled":
			bg = bg.lerp(COLOR_BG_ROOT, 0.35)
			border = border.lerp(COLOR_BG_ROOT, 0.35)
		"selected":
			bg = bg.lerp(COLOR_DIALOGUE_SOFT, 0.12)
			border = COLOR_DIALOGUE

	style.bg_color = bg
	style.border_color = border
	return style

static func apply_button_variant(button: Button, kind: String = "secondary") -> void:
	button.add_theme_stylebox_override("normal", make_button_style(kind, "normal"))
	button.add_theme_stylebox_override("hover", make_button_style(kind, "hover"))
	button.add_theme_stylebox_override("pressed", make_button_style(kind, "pressed"))
	button.add_theme_stylebox_override("focus", make_button_style(kind, "selected"))
	button.add_theme_stylebox_override("disabled", make_button_style(kind, "disabled"))
	button.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_hover_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", COLOR_TEXT_PRIMARY)
	button.add_theme_color_override("font_disabled_color", COLOR_TEXT_MUTED)

static func apply_panel_variant(panel: PanelContainer, variant: String = "primary") -> void:
	panel.add_theme_stylebox_override("panel", make_panel_style(variant))

static func get_reaction_color(reaction_band: String) -> Color:
	match reaction_band.to_lower():
		"revered":
			return COLOR_TITLE
		"trusted":
			return COLOR_SUCCESS
		"distrusted":
			return COLOR_WARNING
		"hunted":
			return COLOR_DANGER
		_:
			return COLOR_INFO
