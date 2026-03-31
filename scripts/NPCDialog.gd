extends Window
## NPCDialog - visual novel style dialogue window with portrait placeholder.

signal topic_selected(npc_id: String, topic_id: String)

const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")
const OrnamentLayer = preload("res://scripts/ui/OrnamentLayer.gd")

var _ui_scale: float = 1.0
var _payload: Dictionary = {}

var _npc_name_label: Label
var _npc_role_label: Label
var _portrait_panel: PanelContainer
var _surface_panel: PanelContainer
var _nameplate_panel: PanelContainer
var _body_panel: PanelContainer
var _topics_panel: PanelContainer
var _reaction_tag_panel: PanelContainer
var _topics_title_label: Label
var _body_label: RichTextLabel
var _choices_container: VBoxContainer
var _reaction_label: Label
var _close_button: Button
var _surface_shell: Control
var _nameplate_shell: Control
var _body_shell: Control
var _topics_shell: Control
var _show_tween: Tween

func _ready() -> void:
	title = "Dialogue"
	unresizable = true
	close_requested.connect(_on_close_requested)
	_build_ui()
	set_ui_scale(GameData.get_ui_scale())

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	UIControlScaler.apply_dialog_scale(self, _ui_scale, 12, 16)
	UIControlScaler.apply_scale_recursive(self, _ui_scale)

func show_dialogue(payload: Dictionary) -> void:
	_payload = payload.duplicate(true)
	var npc = _payload.get("npc", {})
	_npc_name_label.text = str(npc.get("name", "Unknown NPC"))
	_npc_role_label.text = _build_role_text(npc)
	var reaction_band = str(_payload.get("reaction_band", "neutral"))
	_reaction_label.text = "Reaction: %s" % reaction_band.capitalize()
	_reaction_label.modulate = UIModeTheme.get_reaction_color(reaction_band)
	_body_label.text = str(_payload.get("body_text", "The stranger waits for your question."))
	_refresh_topics(_payload.get("topics", []))
	_apply_visual_language()
	UIControlScaler.apply_scale_recursive(self, _ui_scale)
	UIControlScaler.popup_center_scaled(self, Vector2(1220, 620), GameData.get_ui_scale())
	_play_show_animation()

func _refresh_topics(topics: Array) -> void:
	for child in _choices_container.get_children():
		_choices_container.remove_child(child)
		child.queue_free()

	if topics.is_empty():
		var empty_label = Label.new()
		empty_label.text = "No topics available."
		empty_label.modulate = UIModeTheme.COLOR_HINT
		UIControlScaler.set_base_font_size(empty_label, 11)
		_choices_container.add_child(empty_label)
		return

	for topic in topics:
		var topic_id = str(topic.get("id", ""))
		var button = Button.new()
		button.text = str(topic.get("label", "Continue"))
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.focus_mode = Control.FOCUS_NONE
		UIControlScaler.set_base_min_size(button, Vector2(280, 34))
		UIControlScaler.set_base_font_size(button, 11)
		UIModeTheme.apply_button_variant(button, "choice")
		button.pressed.connect(_on_topic_button_pressed.bind(topic_id))
		_choices_container.add_child(button)

func _build_ui() -> void:
	var root = MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", UIModeTheme.SPACE_MD)
	root.add_theme_constant_override("margin_right", UIModeTheme.SPACE_MD)
	root.add_theme_constant_override("margin_top", UIModeTheme.SPACE_MD)
	root.add_theme_constant_override("margin_bottom", UIModeTheme.SPACE_MD)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root)

	_surface_panel = PanelContainer.new()
	_surface_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_surface_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_surface_panel)

	_surface_shell = Control.new()
	_surface_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_surface_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface_panel.add_child(_surface_shell)

	var surface_ornament := OrnamentLayer.new()
	surface_ornament.setup("frame_soft", UIModeTheme.COLOR_DIALOGUE, Color("#5DA8A3"), 0.9, true)
	_surface_shell.add_child(surface_ornament)

	var surface_margin = MarginContainer.new()
	surface_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	surface_margin.add_theme_constant_override("margin_left", UIModeTheme.SPACE_LG)
	surface_margin.add_theme_constant_override("margin_right", UIModeTheme.SPACE_LG)
	surface_margin.add_theme_constant_override("margin_top", UIModeTheme.SPACE_LG)
	surface_margin.add_theme_constant_override("margin_bottom", UIModeTheme.SPACE_LG)
	surface_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_surface_shell.add_child(surface_margin)

	var outer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", UIModeTheme.SPACE_MD)
	surface_margin.add_child(outer)

	var top_rule := OrnamentLayer.new()
	top_rule.custom_minimum_size = Vector2(0, 14)
	top_rule.setup("sigil", UIModeTheme.COLOR_DIALOGUE, UIModeTheme.COLOR_LINE_STRONG, 0.85, false)
	outer.add_child(top_rule)

	var top_row = HBoxContainer.new()
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_row.add_theme_constant_override("separation", UIModeTheme.SPACE_LG)
	outer.add_child(top_row)

	_portrait_panel = PanelContainer.new()
	_portrait_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_portrait_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_min_size(_portrait_panel, Vector2(216, 384))
	top_row.add_child(_portrait_panel)

	var portrait_margin = MarginContainer.new()
	portrait_margin.add_theme_constant_override("margin_left", UIModeTheme.SPACE_MD)
	portrait_margin.add_theme_constant_override("margin_right", UIModeTheme.SPACE_MD)
	portrait_margin.add_theme_constant_override("margin_top", UIModeTheme.SPACE_MD)
	portrait_margin.add_theme_constant_override("margin_bottom", UIModeTheme.SPACE_MD)
	_portrait_panel.add_child(portrait_margin)

	var portrait_box = VBoxContainer.new()
	portrait_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_box.add_theme_constant_override("separation", UIModeTheme.SPACE_SM)
	portrait_margin.add_child(portrait_box)

	var portrait_top_rule := OrnamentLayer.new()
	portrait_top_rule.custom_minimum_size = Vector2(0, 12)
	portrait_top_rule.setup("sigil", UIModeTheme.COLOR_DIALOGUE_SOFT, UIModeTheme.COLOR_LINE_STRONG, 0.65, false)
	portrait_box.add_child(portrait_top_rule)

	var portrait_title = Label.new()
	portrait_title.text = "Portrait"
	portrait_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_title.modulate = UIModeTheme.COLOR_SUBTITLE
	UIControlScaler.set_base_font_size(portrait_title, UIModeTheme.FONT_SIZE_SMALL)
	portrait_box.add_child(portrait_title)

	var portrait_fill = PanelContainer.new()
	portrait_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_fill.add_theme_stylebox_override("panel", UIModeTheme.make_panel_style("inset"))
	portrait_box.add_child(portrait_fill)

	var portrait_fill_margin = MarginContainer.new()
	portrait_fill_margin.add_theme_constant_override("margin_left", UIModeTheme.SPACE_SM)
	portrait_fill_margin.add_theme_constant_override("margin_right", UIModeTheme.SPACE_SM)
	portrait_fill_margin.add_theme_constant_override("margin_top", UIModeTheme.SPACE_SM)
	portrait_fill_margin.add_theme_constant_override("margin_bottom", UIModeTheme.SPACE_SM)
	portrait_fill.add_child(portrait_fill_margin)

	var portrait_fill_box = VBoxContainer.new()
	portrait_fill_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_fill_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_fill_margin.add_child(portrait_fill_box)

	var portrait_hint = Label.new()
	portrait_hint.text = "Empty Frame\n(Add NPC art later)"
	portrait_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	portrait_hint.modulate = UIModeTheme.COLOR_HINT
	UIControlScaler.set_base_font_size(portrait_hint, 11)
	portrait_fill_box.add_child(Control.new())
	portrait_fill_box.add_child(portrait_hint)
	portrait_fill_box.add_child(Control.new())

	var portrait_bottom_rule := OrnamentLayer.new()
	portrait_bottom_rule.custom_minimum_size = Vector2(0, 10)
	portrait_bottom_rule.setup("sigil", UIModeTheme.COLOR_DIALOGUE_SOFT, UIModeTheme.COLOR_LINE_STRONG, 0.55, false)
	portrait_box.add_child(portrait_bottom_rule)

	var right_box = VBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_box.size_flags_stretch_ratio = 1.8
	right_box.add_theme_constant_override("separation", UIModeTheme.SPACE_MD)
	top_row.add_child(right_box)

	_nameplate_panel = PanelContainer.new()
	_nameplate_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_child(_nameplate_panel)

	_nameplate_shell = Control.new()
	_nameplate_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nameplate_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nameplate_panel.add_child(_nameplate_shell)

	var nameplate_ornament := OrnamentLayer.new()
	nameplate_ornament.setup("frame_soft", UIModeTheme.COLOR_DIALOGUE, UIModeTheme.COLOR_DIALOGUE_SOFT, 0.95, true)
	_nameplate_shell.add_child(nameplate_ornament)

	var nameplate_margin = MarginContainer.new()
	nameplate_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	nameplate_margin.add_theme_constant_override("margin_left", UIModeTheme.SPACE_LG)
	nameplate_margin.add_theme_constant_override("margin_right", UIModeTheme.SPACE_LG)
	nameplate_margin.add_theme_constant_override("margin_top", UIModeTheme.SPACE_MD)
	nameplate_margin.add_theme_constant_override("margin_bottom", UIModeTheme.SPACE_MD)
	_nameplate_shell.add_child(nameplate_margin)

	var nameplate_box = VBoxContainer.new()
	nameplate_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nameplate_box.add_theme_constant_override("separation", UIModeTheme.SPACE_XS)
	nameplate_margin.add_child(nameplate_box)

	var nameplate_rule := OrnamentLayer.new()
	nameplate_rule.custom_minimum_size = Vector2(0, 10)
	nameplate_rule.setup("sigil", UIModeTheme.COLOR_DIALOGUE, UIModeTheme.COLOR_DIALOGUE_SOFT, 0.8, false)
	nameplate_box.add_child(nameplate_rule)

	_npc_name_label = Label.new()
	_npc_name_label.text = "Unknown NPC"
	_npc_name_label.modulate = UIModeTheme.COLOR_TITLE
	UIControlScaler.set_base_font_size(_npc_name_label, UIModeTheme.FONT_SIZE_TITLE)
	nameplate_box.add_child(_npc_name_label)

	_npc_role_label = Label.new()
	_npc_role_label.text = ""
	_npc_role_label.modulate = UIModeTheme.COLOR_SUBTITLE
	UIControlScaler.set_base_font_size(_npc_role_label, UIModeTheme.FONT_SIZE_BODY)
	nameplate_box.add_child(_npc_role_label)

	_reaction_tag_panel = PanelContainer.new()
	_reaction_tag_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right_box.add_child(_reaction_tag_panel)

	var reaction_margin = MarginContainer.new()
	reaction_margin.add_theme_constant_override("margin_left", UIModeTheme.SPACE_MD)
	reaction_margin.add_theme_constant_override("margin_right", UIModeTheme.SPACE_MD)
	reaction_margin.add_theme_constant_override("margin_top", UIModeTheme.SPACE_SM)
	reaction_margin.add_theme_constant_override("margin_bottom", UIModeTheme.SPACE_SM)
	_reaction_tag_panel.add_child(reaction_margin)

	_reaction_label = Label.new()
	_reaction_label.text = "Reaction: Neutral"
	UIControlScaler.set_base_font_size(_reaction_label, UIModeTheme.FONT_SIZE_SMALL)
	reaction_margin.add_child(_reaction_label)

	_body_panel = PanelContainer.new()
	_body_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_box.add_child(_body_panel)

	_body_shell = Control.new()
	_body_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_body_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_panel.add_child(_body_shell)

	var body_ornament := OrnamentLayer.new()
	body_ornament.setup("paper", UIModeTheme.COLOR_LINE_GOLD, UIModeTheme.COLOR_BG_PAPER_SHADE, 0.95, true)
	_body_shell.add_child(body_ornament)

	var body_margin = MarginContainer.new()
	body_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_margin.add_theme_constant_override("margin_left", UIModeTheme.SPACE_LG)
	body_margin.add_theme_constant_override("margin_right", UIModeTheme.SPACE_LG)
	body_margin.add_theme_constant_override("margin_top", UIModeTheme.SPACE_MD)
	body_margin.add_theme_constant_override("margin_bottom", UIModeTheme.SPACE_MD)
	body_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_shell.add_child(body_margin)

	var body_box = VBoxContainer.new()
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_box.add_theme_constant_override("separation", UIModeTheme.SPACE_SM)
	body_margin.add_child(body_box)

	var body_top_rule := OrnamentLayer.new()
	body_top_rule.custom_minimum_size = Vector2(0, 10)
	body_top_rule.setup("sigil", UIModeTheme.COLOR_LINE_GOLD, UIModeTheme.COLOR_BG_PAPER_SHADE, 0.75, false)
	body_box.add_child(body_top_rule)

	var body_title = Label.new()
	body_title.text = "Conversation"
	body_title.modulate = UIModeTheme.COLOR_TEXT_ON_PAPER
	UIControlScaler.set_base_font_size(body_title, UIModeTheme.FONT_SIZE_SMALL)
	body_box.add_child(body_title)

	_body_label = RichTextLabel.new()
	_body_label.fit_content = false
	_body_label.scroll_active = true
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_min_size(_body_label, Vector2(0, 212))
	UIControlScaler.set_base_font_size(_body_label, UIModeTheme.FONT_SIZE_BODY)
	body_box.add_child(_body_label)

	var body_bottom_rule := OrnamentLayer.new()
	body_bottom_rule.custom_minimum_size = Vector2(0, 10)
	body_bottom_rule.setup("sigil", UIModeTheme.COLOR_LINE_GOLD, UIModeTheme.COLOR_BG_PAPER_SHADE, 0.55, false)
	body_box.add_child(body_bottom_rule)

	_topics_panel = PanelContainer.new()
	_topics_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_topics_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_box.add_child(_topics_panel)

	_topics_shell = Control.new()
	_topics_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_topics_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_topics_panel.add_child(_topics_shell)

	var topics_ornament := OrnamentLayer.new()
	topics_ornament.setup("frame_soft", UIModeTheme.COLOR_DIALOGUE_ACCENT, UIModeTheme.COLOR_LINE_STRONG, 0.92, true)
	_topics_shell.add_child(topics_ornament)

	var topics_margin = MarginContainer.new()
	topics_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	topics_margin.add_theme_constant_override("margin_left", UIModeTheme.SPACE_MD)
	topics_margin.add_theme_constant_override("margin_right", UIModeTheme.SPACE_MD)
	topics_margin.add_theme_constant_override("margin_top", UIModeTheme.SPACE_MD)
	topics_margin.add_theme_constant_override("margin_bottom", UIModeTheme.SPACE_MD)
	topics_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topics_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_topics_shell.add_child(topics_margin)

	var topics_box = VBoxContainer.new()
	topics_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topics_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	topics_box.add_theme_constant_override("separation", UIModeTheme.SPACE_SM)
	topics_margin.add_child(topics_box)

	_topics_title_label = Label.new()
	_topics_title_label.text = "Topics"
	_topics_title_label.modulate = UIModeTheme.COLOR_SUBTITLE
	UIControlScaler.set_base_font_size(_topics_title_label, UIModeTheme.FONT_SIZE_SECTION)
	topics_box.add_child(_topics_title_label)

	var topics_rule := OrnamentLayer.new()
	topics_rule.custom_minimum_size = Vector2(0, 14)
	topics_rule.setup("sigil", UIModeTheme.COLOR_DIALOGUE_ACCENT, UIModeTheme.COLOR_LINE_STRONG, 0.8, false)
	topics_box.add_child(topics_rule)

	var choices_scroll = ScrollContainer.new()
	choices_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	choices_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_min_size(choices_scroll, Vector2(0, 132))
	topics_box.add_child(choices_scroll)

	_choices_container = VBoxContainer.new()
	_choices_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_container.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_choices_container.add_theme_constant_override("separation", UIModeTheme.SPACE_SM)
	choices_scroll.add_child(_choices_container)

	var footer = HBoxContainer.new()
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.add_child(footer)

	var footer_spacer = Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_spacer)

	_close_button = Button.new()
	_close_button.text = "Close"
	UIControlScaler.set_base_min_size(_close_button, Vector2(110, 34))
	UIControlScaler.set_base_font_size(_close_button, UIModeTheme.FONT_SIZE_BODY)
	_close_button.pressed.connect(_on_close_requested)
	footer.add_child(_close_button)

	_apply_visual_language()

func _apply_visual_language() -> void:
	if _surface_panel:
		UIModeTheme.apply_panel_variant(_surface_panel, "accent")
	if _portrait_panel:
		UIModeTheme.apply_panel_variant(_portrait_panel, "elevated")
	if _nameplate_panel:
		UIModeTheme.apply_panel_variant(_nameplate_panel, "accent")
	if _reaction_tag_panel:
		UIModeTheme.apply_panel_variant(_reaction_tag_panel, "secondary")
	if _body_panel:
		UIModeTheme.apply_panel_variant(_body_panel, "paper")
	if _topics_panel:
		UIModeTheme.apply_panel_variant(_topics_panel, "secondary")
	if _close_button:
		UIModeTheme.apply_button_variant(_close_button, "primary")
	if _body_label:
		_body_label.add_theme_color_override("default_color", UIModeTheme.COLOR_TEXT_ON_PAPER)
	if _npc_name_label:
		_npc_name_label.modulate = UIModeTheme.COLOR_TITLE
	if _npc_role_label:
		_npc_role_label.modulate = UIModeTheme.COLOR_TEXT_SECONDARY
	if _topics_title_label:
		_topics_title_label.modulate = UIModeTheme.COLOR_DIALOGUE_SOFT

func _build_role_text(npc: Dictionary) -> String:
	var role = str(npc.get("display_role", npc.get("role", "traveler"))).replace("_", " ").capitalize()
	var faction = str(npc.get("faction_id", "")).replace("_", " ").capitalize()
	if faction == "":
		return role
	return "%s | %s" % [role, faction]

func _on_topic_button_pressed(topic_id: String) -> void:
	var npc_id = str(_payload.get("npc", {}).get("id", ""))
	topic_selected.emit(npc_id, topic_id)

func _play_show_animation() -> void:
	if _show_tween and _show_tween.is_running():
		_show_tween.kill()
	var anim_nodes: Array[CanvasItem] = []
	for candidate in [_surface_panel, _portrait_panel, _nameplate_panel, _reaction_tag_panel, _body_panel, _topics_panel]:
		if candidate is CanvasItem:
			anim_nodes.append(candidate as CanvasItem)
	for node in anim_nodes:
		node.modulate.a = 0.0
	_show_tween = create_tween()
	_show_tween.set_ease(Tween.EASE_OUT)
	_show_tween.set_trans(Tween.TRANS_SINE)
	var delay := 0.0
	for node in anim_nodes:
		_show_tween.tween_property(node, "modulate:a", 1.0, 0.18).set_delay(delay)
		delay += 0.03
	for child in _choices_container.get_children():
		if child is CanvasItem:
			(child as CanvasItem).modulate.a = 0.0
			_show_tween.parallel().tween_property(child, "modulate:a", 1.0, 0.16).set_delay(delay)
			delay += 0.02

func _on_close_requested() -> void:
	hide()
