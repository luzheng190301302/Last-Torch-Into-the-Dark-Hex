extends RefCounted
## UICardBuilder - lightweight factory for reusable titled UI cards.

const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")

static func create_card(title: String, options: Dictionary = {}) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = options.get("size_flags_horizontal", Control.SIZE_EXPAND_FILL)
	panel.size_flags_vertical = options.get("size_flags_vertical", Control.SIZE_EXPAND_FILL)
	panel.size_flags_stretch_ratio = float(options.get("stretch_ratio", 1.0))

	if options.has("min_size"):
		UIControlScaler.set_base_min_size(panel, options.get("min_size", Vector2.ZERO))

	var card_margin = int(options.get("margin", UIModeTheme.CARD_MARGIN))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", card_margin)
	margin.add_theme_constant_override("margin_right", card_margin)
	margin.add_theme_constant_override("margin_top", card_margin)
	margin.add_theme_constant_override("margin_bottom", card_margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(margin)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(root)

	var header_row := HBoxContainer.new()
	header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(header_row)

	var title_label := Label.new()
	title_label.text = title
	title_label.modulate = options.get("title_color", UIModeTheme.COLOR_TITLE)
	UIControlScaler.set_base_font_size(title_label, int(options.get("title_font_size", UIModeTheme.FONT_SIZE_SECTION)))
	header_row.add_child(title_label)

	var result := {
		"panel": panel,
		"margin": margin,
		"root": root,
		"header_row": header_row,
		"title_label": title_label,
	}

	if not bool(options.get("with_body", true)):
		return result

	if bool(options.get("add_separator", false)):
		root.add_child(HSeparator.new())

	var body_holder := VBoxContainer.new()
	body_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body_holder)
	result["body_holder"] = body_holder

	var scroll_content = bool(options.get("scroll_content", false))
	if scroll_content:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body_holder.add_child(scroll)

		var body := VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)

		result["scroll"] = scroll
		result["content"] = body
	else:
		var body := VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body_holder.add_child(body)
		result["content"] = body

	var collapsible = bool(options.get("collapsible", false))
	if collapsible:
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header_row.add_child(spacer)

		var toggle_button := Button.new()
		toggle_button.focus_mode = Control.FOCUS_NONE
		UIControlScaler.set_base_min_size(toggle_button, Vector2(70, UIModeTheme.BUTTON_HEIGHT_COMPACT))
		UIControlScaler.set_base_font_size(toggle_button, UIModeTheme.FONT_SIZE_HINT)
		header_row.add_child(toggle_button)

		result["collapsible"] = true
		result["toggle_button"] = toggle_button
		var card_info := result
		toggle_button.pressed.connect(func() -> void:
			set_collapsed(card_info, not bool(card_info.get("collapsed", false)))
		)
		set_collapsed(result, bool(options.get("collapsed", false)))

	return result

static func set_collapsed(card_info: Dictionary, collapsed: bool) -> void:
	if not bool(card_info.get("collapsible", false)):
		return
	card_info["collapsed"] = collapsed
	var body_holder = card_info.get("body_holder", null)
	if body_holder is Control:
		(body_holder as Control).visible = not collapsed
	var toggle_button = card_info.get("toggle_button", null)
	if toggle_button is Button:
		(toggle_button as Button).text = "Show" if collapsed else "Hide"
