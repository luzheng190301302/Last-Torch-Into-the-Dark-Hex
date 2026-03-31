extends PanelContainer
## DungeonView - dungeon mode shell with clearer separation between room info, exploration, and movement.

signal leave_requested()
signal exit_requested(exit_id: String, approach: String)
signal segment_action_requested(action_id: String)
signal rift_link_requested()

const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")
const DungeonStateService = preload("res://scripts/core/DungeonStateService.gd")
const UICardBuilder = preload("res://scripts/core/UICardBuilder.gd")
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")

var _ui_scale: float = 1.0

var _title_label: Label
var _subtitle_label: Label
var _sigil_notice_panel: PanelContainer
var _sigil_notice_label: RichTextLabel
var _map_scroll: ScrollContainer
var _map_view: Control
var _map_zoom_label: Label
var _segment_title_label: Label
var _segment_meta_label: Label
var _description_label: RichTextLabel
var _encounter_label: Label
var _content_label: Label
var _segment_action_list: VBoxContainer
var _retreat_list: VBoxContainer
var _advance_list: VBoxContainer
var _rules_label: RichTextLabel
var _log_list: RichTextLabel
var _expedition_summary: RichTextLabel
var _leave_button: Button
var _rift_link_button: Button
var _rift_link_hint_label: Label
var _rift_link_separator: HSeparator

func _ready() -> void:
	_build_ui()
	set_ui_scale(GameData.get_ui_scale())

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	UIControlScaler.apply_scale_recursive(self, _ui_scale)
	if _map_view and _map_view.has_method("set_ui_scale"):
		_map_view.set_ui_scale(_ui_scale)
	_update_map_zoom_label()

func show_dungeon(character: Dictionary, dungeon_state: Dictionary) -> void:
	var segment_id = str(dungeon_state.get("current_segment_id", "seg_0"))
	var segments = dungeon_state.get("segments", {})
	var segment = segments.get(segment_id, {})
	var template = dungeon_state.get("template", {})
	var exits: Array = segment.get("exits", []).duplicate(true)
	var encounter = segment.get("encounter", {})

	_title_label.text = str(dungeon_state.get("name", "Unknown Dungeon"))
	_subtitle_label.text = "%s  |  Depth %d  |  HP %d/%d  |  Torches %d" % [
		str(dungeon_state.get("type", "Dungeon")),
		int(segment.get("depth", dungeon_state.get("current_depth", 1))),
		int(character.get("hp", 0)),
		int(character.get("hp_max", character.get("hp", 0))),
		int(character.get("torches", 0))
	]
	var ui_notice: Dictionary = dungeon_state.get("ui_notice", {}).duplicate(true)
	if _sigil_notice_panel and _sigil_notice_label:
		var notice_text = str(ui_notice.get("text", "")).strip_edges()
		var notice_title = str(ui_notice.get("title", "Seal Notice")).strip_edges()
		_sigil_notice_panel.visible = notice_text != ""
		_sigil_notice_label.text = "%s\n\n%s" % [notice_title, notice_text] if notice_text != "" else ""
	if _rift_link_button and _rift_link_hint_label:
		var rift_available = bool(dungeon_state.get("rift_link_available", false))
		_rift_link_button.visible = rift_available
		_rift_link_hint_label.visible = rift_available
		if _rift_link_separator:
			_rift_link_separator.visible = rift_available
		if rift_available:
			_rift_link_hint_label.text = str(dungeon_state.get("rift_link_hint", "The Rift Sigil can still fold one path in this dungeon."))

	if _map_view and _map_view.has_method("set_dungeon_state"):
		_map_view.set_dungeon_state(dungeon_state)

	_segment_title_label.text = str(segment.get("title", "Unknown Segment"))
	var meta_parts: Array[String] = []
	meta_parts.append("Segment %s" % segment_id)
	meta_parts.append("Kind: %s" % str(segment.get("kind", "room")).capitalize().replace("_", " "))
	if bool(segment.get("flags", {}).get("is_entrance", false)):
		meta_parts.append("Entrance")
	if bool(segment.get("flags", {}).get("is_final_room", false)):
		meta_parts.append("Final Room")
	_segment_meta_label.text = "  |  ".join(meta_parts)

	var description_lines: Array[String] = []
	description_lines.append(str(segment.get("description", "Darkness stretches ahead.")))
	if str(segment.get("shape", "")) != "":
		description_lines.append("")
		description_lines.append("Structure: %s" % str(segment.get("shape", "")).replace("_", " ").capitalize())
	_description_label.text = "\n".join(description_lines)

	if bool(encounter.get("cleared", true)):
		if str(encounter.get("summary", "")) == "The Final Room awaits its dungeon boss.":
			_encounter_label.text = "Encounter: The Final Room awaits its boss."
		else:
			_encounter_label.text = "Encounter: Clear."
	else:
		_encounter_label.text = "Encounter: %s" % str(encounter.get("summary", "Unknown threat"))

	_content_label.text = "Content: %s" % DungeonStateService.get_current_segment_content_summary(dungeon_state)
	_rebuild_segment_action_buttons(DungeonStateService.get_current_segment_actions(dungeon_state, character), not bool(encounter.get("cleared", true)))
	_rebuild_exit_buttons(DungeonStateService.get_current_exit_action_groups(dungeon_state, character))
	_rebuild_rules_panel(template)
	_rebuild_log(dungeon_state.get("log", []))
	_rebuild_expedition_summary(dungeon_state, segment)

	var can_leave = bool(dungeon_state.get("completed", false)) or DungeonStateService.can_leave_current_segment(dungeon_state)
	_leave_button.disabled = not can_leave
	if not can_leave:
		_leave_button.text = "Leave Dungeon (clear the route first)"
	elif bool(dungeon_state.get("completed", false)):
		_leave_button.text = "Exit Cleared Dungeon"
	elif bool(segment.get("flags", {}).get("is_entrance", false)):
		_leave_button.text = "Return To World"
	else:
		_leave_button.text = "Leave Dungeon"

func _rebuild_segment_action_buttons(actions: Array, encounter_active: bool) -> void:
	for child in _segment_action_list.get_children():
		child.queue_free()
	if encounter_active:
		var blocked_label = Label.new()
		blocked_label.text = "Clear the current encounter before you search, scavenge, or inspect the room."
		blocked_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIControlScaler.set_base_font_size(blocked_label, 11)
		_segment_action_list.add_child(blocked_label)
		UIControlScaler.apply_scale_recursive(_segment_action_list, _ui_scale)
		return
	if actions.is_empty():
		var idle_label = Label.new()
		idle_label.text = "No room actions are available here."
		idle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIControlScaler.set_base_font_size(idle_label, 11)
		_segment_action_list.add_child(idle_label)
		UIControlScaler.apply_scale_recursive(_segment_action_list, _ui_scale)
		return
	for action_data in actions:
		var button = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.text = str(action_data.get("label", "Action"))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UIControlScaler.set_base_min_size(button, Vector2(0, 34))
		UIControlScaler.set_base_font_size(button, 11)
		button.pressed.connect(_emit_segment_action_requested.bind(str(action_data.get("id", ""))))
		_segment_action_list.add_child(button)

		var description = Label.new()
		description.text = str(action_data.get("effect", ""))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.modulate = UIModeTheme.COLOR_HINT
		UIControlScaler.set_base_font_size(description, 10)
		_segment_action_list.add_child(description)
	UIControlScaler.apply_scale_recursive(_segment_action_list, _ui_scale)

func _rebuild_exit_buttons(action_groups: Array) -> void:
	for child in _retreat_list.get_children():
		child.queue_free()
	for child in _advance_list.get_children():
		child.queue_free()

	if action_groups.is_empty():
		var label = Label.new()
		label.text = "No exits from this segment."
		UIControlScaler.set_base_font_size(label, 11)
		_advance_list.add_child(label)
		UIControlScaler.apply_scale_recursive(_advance_list, _ui_scale)
		return

	for group in action_groups:
		var target_list = _retreat_list if bool(group.get("is_back", false)) else _advance_list

		var heading = Label.new()
		heading.text = str(group.get("heading", "Passage"))
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heading.modulate = UIModeTheme.COLOR_SUBTITLE
		UIControlScaler.set_base_font_size(heading, 11)
		target_list.add_child(heading)

		var hint_text = str(group.get("hint", ""))
		if hint_text != "":
			var hint_label = Label.new()
			hint_label.text = hint_text
			hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint_label.modulate = UIModeTheme.COLOR_HINT
			UIControlScaler.set_base_font_size(hint_label, 10)
			target_list.add_child(hint_label)

		for action_data in group.get("actions", []):
			var button = Button.new()
			button.focus_mode = Control.FOCUS_NONE
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.text = str(action_data.get("label", "Use Path"))
			button.disabled = bool(action_data.get("disabled", false))
			UIControlScaler.set_base_min_size(button, Vector2(0, 34))
			UIControlScaler.set_base_font_size(button, 11)
			button.pressed.connect(_emit_exit_requested.bind(
				str(action_data.get("exit_id", "")),
				str(action_data.get("approach", "normal"))
			))
			target_list.add_child(button)

			var disabled_reason = str(action_data.get("disabled_reason", ""))
			if disabled_reason != "":
				var reason_label = Label.new()
				reason_label.text = disabled_reason
				reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				reason_label.modulate = UIModeTheme.COLOR_HINT
				UIControlScaler.set_base_font_size(reason_label, 10)
				target_list.add_child(reason_label)

		target_list.add_child(HSeparator.new())

	if _retreat_list.get_child_count() == 0:
		var retreat_hint = Label.new()
		retreat_hint.text = "No safe retreat path."
		UIControlScaler.set_base_font_size(retreat_hint, 10)
		_retreat_list.add_child(retreat_hint)
	if _advance_list.get_child_count() == 0:
		var advance_hint = Label.new()
		advance_hint.text = "No forward paths."
		UIControlScaler.set_base_font_size(advance_hint, 10)
		_advance_list.add_child(advance_hint)

	UIControlScaler.apply_scale_recursive(_retreat_list, _ui_scale)
	UIControlScaler.apply_scale_recursive(_advance_list, _ui_scale)

func _rebuild_expedition_summary(dungeon_state: Dictionary, segment: Dictionary) -> void:
	var lines: Array[String] = []
	lines.append("Current depth: %d" % int(dungeon_state.get("current_depth", 1)))
	lines.append("Dungeon status: %s" % str(dungeon_state.get("status", "active")).capitalize())
	lines.append("Keys carried: %d" % int(dungeon_state.get("keys", 0)))
	lines.append("Visited segments: %d" % int(dungeon_state.get("visited_order", []).size()))
	lines.append("")
	if bool(segment.get("flags", {}).get("is_final_room", false)) and not bool(dungeon_state.get("boss_defeated", false)):
		lines.append("Objective: defeat the boss in this final room.")
	elif bool(dungeon_state.get("boss_defeated", false)):
		lines.append("Objective: return safely to the world.")
	else:
		lines.append("Objective: explore deeper and secure a safe retreat route.")
	var route_clear = DungeonStateService.can_leave_current_segment(dungeon_state)
	lines.append("Safe retreat route: %s" % ("Yes" if route_clear else "No"))
	_expedition_summary.text = "\n".join(lines)

func _rebuild_rules_panel(template: Dictionary) -> void:
	var lines: Array[String] = []
	var special_rules = template.get("special_rules", [])
	if not special_rules.is_empty():
		for rule_text in special_rules:
			lines.append("- %s" % str(rule_text))
	else:
		lines.append("No special dungeon rules.")
	_rules_label.text = "\n".join(lines)

func _rebuild_log(entries: Array) -> void:
	var lines: Array[String] = []
	var start_index = maxi(0, entries.size() - 10)
	for i in range(start_index, entries.size()):
		lines.append("- %s" % str(entries[i].get("text", "")))
	if lines.is_empty():
		lines.append("- You stand at the entrance.")
	elif entries.size() > 10:
		lines.insert(0, "... earlier exploration omitted ...")
	_log_list.text = "\n".join(lines)

func _emit_exit_requested(exit_id: String, approach: String) -> void:
	exit_requested.emit(exit_id, approach)

func _emit_segment_action_requested(action_id: String) -> void:
	segment_action_requested.emit(action_id)

func _build_ui() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var outer = MarginContainer.new()
	outer.add_theme_constant_override("margin_left", UIModeTheme.OUTER_MARGIN)
	outer.add_theme_constant_override("margin_right", UIModeTheme.OUTER_MARGIN)
	outer.add_theme_constant_override("margin_top", UIModeTheme.OUTER_MARGIN)
	outer.add_theme_constant_override("margin_bottom", UIModeTheme.OUTER_MARGIN)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(outer)

	var root = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	outer.add_child(root)

	_title_label = Label.new()
	_title_label.modulate = UIModeTheme.COLOR_TITLE
	UIControlScaler.set_base_font_size(_title_label, UIModeTheme.FONT_SIZE_TITLE)
	root.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.modulate = UIModeTheme.COLOR_SUBTITLE
	UIControlScaler.set_base_font_size(_subtitle_label, UIModeTheme.FONT_SIZE_SUBTITLE)
	root.add_child(_subtitle_label)

	var sigil_card = UICardBuilder.create_card("Seal Notice", {
		"min_size": Vector2(0, 104),
		"stretch_ratio": 0.0
	})
	_sigil_notice_panel = sigil_card.get("panel") as PanelContainer
	_sigil_notice_panel.visible = false
	root.add_child(_sigil_notice_panel)

	_sigil_notice_label = RichTextLabel.new()
	_sigil_notice_label.fit_content = true
	_sigil_notice_label.scroll_active = false
	_sigil_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_sigil_notice_label, 11)
	(sigil_card.get("content") as VBoxContainer).add_child(_sigil_notice_label)

	root.add_child(HSeparator.new())

	var body = HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)

	var left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)

	var map_card = UICardBuilder.create_card("Dungeon Map", {
		"with_body": false,
		"min_size": Vector2(0, UIModeTheme.DUNGEON_MAP_MIN_HEIGHT),
		"stretch_ratio": 1.0
	})
	left.add_child(map_card.get("panel") as PanelContainer)
	var map_root = map_card.get("root") as VBoxContainer
	var map_toolbar = map_card.get("header_row") as HBoxContainer

	var map_toolbar_spacer = Control.new()
	map_toolbar_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_toolbar.add_child(map_toolbar_spacer)

	var zoom_out_btn = Button.new()
	zoom_out_btn.text = "-"
	zoom_out_btn.focus_mode = Control.FOCUS_NONE
	UIControlScaler.set_base_min_size(zoom_out_btn, Vector2(34, 28))
	UIControlScaler.set_base_font_size(zoom_out_btn, 12)
	zoom_out_btn.pressed.connect(func() -> void:
		if _map_view and _map_view.has_method("zoom_out"):
			_map_view.zoom_out()
			_update_map_zoom_label()
	)
	map_toolbar.add_child(zoom_out_btn)

	_map_zoom_label = Label.new()
	_map_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIControlScaler.set_base_min_size(_map_zoom_label, Vector2(68, 0))
	UIControlScaler.set_base_font_size(_map_zoom_label, 11)
	map_toolbar.add_child(_map_zoom_label)

	var zoom_in_btn = Button.new()
	zoom_in_btn.text = "+"
	zoom_in_btn.focus_mode = Control.FOCUS_NONE
	UIControlScaler.set_base_min_size(zoom_in_btn, Vector2(34, 28))
	UIControlScaler.set_base_font_size(zoom_in_btn, 12)
	zoom_in_btn.pressed.connect(func() -> void:
		if _map_view and _map_view.has_method("zoom_in"):
			_map_view.zoom_in()
			_update_map_zoom_label()
	)
	map_toolbar.add_child(zoom_in_btn)

	var zoom_reset_btn = Button.new()
	zoom_reset_btn.text = "Reset"
	zoom_reset_btn.focus_mode = Control.FOCUS_NONE
	UIControlScaler.set_base_min_size(zoom_reset_btn, Vector2(64, 28))
	UIControlScaler.set_base_font_size(zoom_reset_btn, 11)
	zoom_reset_btn.pressed.connect(func() -> void:
		if _map_view and _map_view.has_method("reset_zoom"):
			_map_view.reset_zoom()
			_update_map_zoom_label()
	)
	map_toolbar.add_child(zoom_reset_btn)

	var map_hint = Label.new()
	map_hint.text = "Wheel: zoom  |  Middle drag: pan"
	map_hint.modulate = UIModeTheme.COLOR_HINT
	UIControlScaler.set_base_font_size(map_hint, UIModeTheme.FONT_SIZE_HINT)
	map_root.add_child(map_hint)

	_map_scroll = ScrollContainer.new()
	_map_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_map_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	map_root.add_child(_map_scroll)

	var dungeon_map_view_script = load("res://scripts/DungeonMapView.gd")
	_map_view = dungeon_map_view_script.new()
	_map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_scroll.add_child(_map_view)

	var segment_card = UICardBuilder.create_card("Current Segment", {
		"min_size": Vector2(0, 220),
		"stretch_ratio": 0.85
	})
	left.add_child(segment_card.get("panel") as PanelContainer)
	var segment_content = segment_card.get("content") as VBoxContainer

	_segment_title_label = Label.new()
	_segment_title_label.modulate = UIModeTheme.COLOR_TITLE
	UIControlScaler.set_base_font_size(_segment_title_label, 15)
	segment_content.add_child(_segment_title_label)

	_segment_meta_label = Label.new()
	_segment_meta_label.modulate = UIModeTheme.COLOR_SUBTITLE
	UIControlScaler.set_base_font_size(_segment_meta_label, 11)
	segment_content.add_child(_segment_meta_label)

	_description_label = RichTextLabel.new()
	_description_label.fit_content = true
	_description_label.scroll_active = false
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_min_size(_description_label, Vector2(0, 76))
	UIControlScaler.set_base_font_size(_description_label, 12)
	segment_content.add_child(_description_label)

	_encounter_label = Label.new()
	_encounter_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_encounter_label.modulate = UIModeTheme.COLOR_ENCOUNTER
	UIControlScaler.set_base_font_size(_encounter_label, 12)
	segment_content.add_child(_encounter_label)

	_content_label = Label.new()
	_content_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_label.modulate = UIModeTheme.COLOR_HINT
	UIControlScaler.set_base_font_size(_content_label, 11)
	segment_content.add_child(_content_label)

	var middle = VBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.size_flags_stretch_ratio = 0.95
	middle.add_theme_constant_override("separation", 10)
	UIControlScaler.set_base_min_size(middle, Vector2(300, 0))
	body.add_child(middle)

	var explore_card = UICardBuilder.create_card("Explore Here", {
		"scroll_content": true,
		"min_size": Vector2(300, 156),
		"stretch_ratio": 0.62
	})
	middle.add_child(explore_card.get("panel") as PanelContainer)
	_segment_action_list = explore_card.get("content") as VBoxContainer
	_segment_action_list.add_theme_constant_override("separation", 6)

	var move_card = UICardBuilder.create_card("Move On", {
		"scroll_content": true,
		"min_size": Vector2(300, 360),
		"stretch_ratio": 1.38
	})
	middle.add_child(move_card.get("panel") as PanelContainer)
	var move_content = move_card.get("content") as VBoxContainer
	move_content.add_theme_constant_override("separation", 8)

	_rift_link_button = Button.new()
	_rift_link_button.text = "Fold A Path"
	_rift_link_button.focus_mode = Control.FOCUS_NONE
	_rift_link_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rift_link_button.visible = false
	UIControlScaler.set_base_min_size(_rift_link_button, Vector2(0, 34))
	UIControlScaler.set_base_font_size(_rift_link_button, 11)
	_rift_link_button.pressed.connect(func() -> void:
		rift_link_requested.emit()
	)
	move_content.add_child(_rift_link_button)

	_rift_link_hint_label = Label.new()
	_rift_link_hint_label.visible = false
	_rift_link_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rift_link_hint_label.modulate = UIModeTheme.COLOR_HINT
	UIControlScaler.set_base_font_size(_rift_link_hint_label, 10)
	move_content.add_child(_rift_link_hint_label)
	_rift_link_separator = HSeparator.new()
	_rift_link_separator.visible = false
	move_content.add_child(_rift_link_separator)

	var retreat_header = Label.new()
	retreat_header.text = "Retreat"
	retreat_header.modulate = UIModeTheme.COLOR_SUBTITLE
	UIControlScaler.set_base_font_size(retreat_header, 11)
	move_content.add_child(retreat_header)

	_retreat_list = VBoxContainer.new()
	_retreat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_retreat_list.add_theme_constant_override("separation", 6)
	move_content.add_child(_retreat_list)

	move_content.add_child(HSeparator.new())

	var advance_header = Label.new()
	advance_header.text = "Advance"
	advance_header.modulate = UIModeTheme.COLOR_SUBTITLE
	UIControlScaler.set_base_font_size(advance_header, 11)
	move_content.add_child(advance_header)

	_advance_list = VBoxContainer.new()
	_advance_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_advance_list.add_theme_constant_override("separation", 6)
	move_content.add_child(_advance_list)

	move_content.add_child(HSeparator.new())

	_leave_button = Button.new()
	_leave_button.focus_mode = Control.FOCUS_NONE
	_leave_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_min_size(_leave_button, Vector2(0, UIModeTheme.BUTTON_HEIGHT))
	UIControlScaler.set_base_font_size(_leave_button, 12)
	_leave_button.pressed.connect(func() -> void:
		leave_requested.emit()
	)
	move_content.add_child(_leave_button)

	var right = VBoxContainer.new()
	UIControlScaler.set_base_min_size(right, Vector2(UIModeTheme.MODE_RIGHT_COLUMN_WIDTH, 0))
	right.add_theme_constant_override("separation", 10)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.9
	body.add_child(right)

	var expedition_card = UICardBuilder.create_card("Expedition", {
		"min_size": Vector2(UIModeTheme.MODE_RIGHT_COLUMN_WIDTH - 8, 140),
		"stretch_ratio": 0.7
	})
	right.add_child(expedition_card.get("panel") as PanelContainer)
	_expedition_summary = RichTextLabel.new()
	_expedition_summary.fit_content = true
	_expedition_summary.scroll_active = false
	_expedition_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_expedition_summary, UIModeTheme.FONT_SIZE_BODY)
	(expedition_card.get("content") as VBoxContainer).add_child(_expedition_summary)

	var log_card = UICardBuilder.create_card("Dungeon Log", {
		"scroll_content": true,
		"min_size": Vector2(UIModeTheme.MODE_RIGHT_COLUMN_WIDTH - 8, 220),
		"stretch_ratio": 1.0
	})
	right.add_child(log_card.get("panel") as PanelContainer)

	_log_list = RichTextLabel.new()
	_log_list.fit_content = true
	_log_list.scroll_active = false
	_log_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_log_list, UIModeTheme.FONT_SIZE_BODY)
	(log_card.get("content") as VBoxContainer).add_child(_log_list)

	var rules_card = UICardBuilder.create_card("Dungeon Rules", {
		"scroll_content": true,
		"collapsible": true,
		"collapsed": true,
		"min_size": Vector2(UIModeTheme.MODE_RIGHT_COLUMN_WIDTH - 8, 140),
		"stretch_ratio": 0.6
	})
	right.add_child(rules_card.get("panel") as PanelContainer)

	_rules_label = RichTextLabel.new()
	_rules_label.fit_content = true
	_rules_label.scroll_active = false
	_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_rules_label, UIModeTheme.FONT_SIZE_BODY)
	(rules_card.get("content") as VBoxContainer).add_child(_rules_label)

	_update_map_zoom_label()

func _update_map_zoom_label() -> void:
	if _map_zoom_label == null:
		return
	if _map_view and _map_view.has_method("get_zoom_percent_text"):
		_map_zoom_label.text = _map_view.get_zoom_percent_text()
	else:
		_map_zoom_label.text = "100%"
