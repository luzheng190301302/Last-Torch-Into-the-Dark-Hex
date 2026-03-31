extends PanelContainer
## CellDetailPanel - shows details about the selected hex and available actions.

signal move_requested(coord: Vector2i)
signal hex_metadata_changed(coord: Vector2i, updates: Dictionary)
signal enter_dungeon_requested(coord: Vector2i, data: Dictionary)
signal dungeon_query_requested(coord: Vector2i, data: Dictionary)
signal city_action_requested(action_id: String, coord: Vector2i, data: Dictionary)

const CityRules = preload("res://scripts/core/CityRules.gd")
const DungeonRules = preload("res://scripts/core/DungeonRules.gd")
const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")
const DialogFactory = preload("res://scripts/core/DialogFactory.gd")
const UICardBuilder = preload("res://scripts/core/UICardBuilder.gd")
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")

const STATUS_OPTIONS := [
	{"label": "None", "value": ""},
	{"label": "TODO", "value": "todo"},
	{"label": "Cleared", "value": "cleared"},
	{"label": "Danger", "value": "danger"},
	{"label": "Loot", "value": "loot"},
	{"label": "Revisit", "value": "revisit"},
]

var _current_coord: Vector2i = Vector2i(-999, -999)
var _current_data: Dictionary = {}
var _character_state: Dictionary = {}
var _reputation_state: Dictionary = {}
var _player_race: String = "Human"
var _player_position: Vector2i = Vector2i(-999, -999)
var _ui_scale: float = 1.0

var _details_title_label: Label
var _selection_state_label: Label
var _terrain_label: Label
var _cost_label: Label
var _location_label: Label
var _dungeon_info_label: Label
var _special_rule_label: Label
var _affinity_label: Label
var _travel_event_label: Label
var _status_option: OptionButton
var _note_edit: TextEdit
var _actions_container: VBoxContainer
var _move_btn: Button
var _dungeon_btn: Button
var _ruins_btn: Button
var _enter_dungeon_btn: Button
var _save_hex_btn: Button
var _no_selection_label: Label
var _scroll_content: VBoxContainer
var _details_box: VBoxContainer
var _detail_scroll: ScrollContainer
var _empty_state_card: PanelContainer
var _details_card: PanelContainer
var _notes_card: PanelContainer
var _actions_card: PanelContainer
var _footer_card: PanelContainer

func _ready() -> void:
	_build_ui()
	_show_empty()
	set_ui_scale(GameData.get_ui_scale())

func set_player_race(race: String) -> void:
	_player_race = race

func set_character_position(coord: Vector2i) -> void:
	_player_position = coord
	if _current_coord != Vector2i(-999, -999) and not _current_data.is_empty():
		show_hex(_current_coord, _current_data.duplicate(true))

func set_character_state(character: Dictionary) -> void:
	_character_state = character.duplicate(true)
	if _current_coord != Vector2i(-999, -999) and not _current_data.is_empty():
		show_hex(_current_coord, _current_data.duplicate(true))

func set_reputation(reputation: Dictionary) -> void:
	_reputation_state = reputation.duplicate(true)
	if _current_coord != Vector2i(-999, -999) and not _current_data.is_empty():
		show_hex(_current_coord, _current_data.duplicate(true))

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	UIControlScaler.apply_scale_recursive(self, _ui_scale)

func show_hex(coord: Vector2i, data: Dictionary) -> void:
	_current_coord = coord
	_current_data = data.duplicate(true)

	if data.is_empty() or data.get("state", "unknown") == "unknown":
		_show_empty()
		return

	_empty_state_card.hide()
	_details_card.show()
	_actions_card.show()
	_footer_card.show()
	_notes_card.show()

	var terrain = data.get("terrain", "unknown")
	var location = data.get("location", "")
	var dungeon_type = str(data.get("dungeon_type", ""))
	var on_current_hex = coord == _player_position
	var has_dungeon_marker = str(data.get("dungeon_id", "")) != "" or str(data.get("dungeon_type", "")) != "" or str(data.get("dungeon_name", "")) != ""
	var has_player_marker = str(data.get("status_tag", "")) != "" or str(data.get("player_note", "")).strip_edges() != ""
	var cost = GameData.get_travel_cost(terrain)
	var move_cost = data.get("path_cost", cost)

	_details_title_label.text = "Hex %d,%d" % [coord.x, coord.y]
	_selection_state_label.text = _build_selection_state_text(on_current_hex, has_player_marker, has_dungeon_marker)
	_selection_state_label.modulate = _selection_state_color(on_current_hex, has_player_marker, has_dungeon_marker)

	_terrain_label.text = "Terrain: %s" % GameData.terrain_zh(terrain)
	if move_cost == null:
		_cost_label.text = "Travel Cost: Impassable"
		_cost_label.modulate = UIModeTheme.COLOR_DANGER
	else:
		_cost_label.text = "Travel Cost: %d provisions" % move_cost
		_cost_label.modulate = UIModeTheme.COLOR_WARNING

	_location_label.text = "Location: %s" % (GameData.location_zh(location) if location != "" and location != null else "None")
	var dungeon_name = str(data.get("dungeon_name", ""))
	if dungeon_name != "" or dungeon_type != "":
		var type_suffix = " (%s)" % dungeon_type if dungeon_type != "" else ""
		_dungeon_info_label.text = "Dungeon Entrance: %s%s" % [dungeon_name if dungeon_name != "" else "Unknown Dungeon", type_suffix]
		_dungeon_info_label.modulate = UIModeTheme.COLOR_ACTION
		_dungeon_info_label.show()
	elif location == "Ruins" or location == "Volcano" or location.ends_with("City") or location.ends_with("Fortress"):
		_dungeon_info_label.text = "Dungeon Lead: None known on this hex."
		_dungeon_info_label.modulate = UIModeTheme.COLOR_INFO
		_dungeon_info_label.show()
	else:
		_dungeon_info_label.hide()

	var special = GameData.get_special_location_rule(location) if location != "" else ""
	if special != "":
		_special_rule_label.text = "Special Rule: " + special
		_special_rule_label.modulate = UIModeTheme.COLOR_WARNING
	else:
		_special_rule_label.text = "Special Rule: None."
		_special_rule_label.modulate = UIModeTheme.COLOR_INFO
	_special_rule_label.show()

	if location != "" and location != null:
		var allowed = GameData.check_race_affinity(_player_race, location)
		if not allowed:
			_affinity_label.text = "Access Denied: your race cannot enter this settlement."
			_affinity_label.modulate = UIModeTheme.COLOR_DANGER
		else:
			_affinity_label.text = ""
	else:
		_affinity_label.text = ""
	_affinity_label.visible = _affinity_label.text != ""

	_travel_event_label.text = _build_travel_event_text(data)
	_travel_event_label.modulate = UIModeTheme.COLOR_INFO
	_set_status_selection(data.get("status_tag", ""))
	_note_edit.text = data.get("player_note", "")

	_refresh_actions()

	if move_cost != null:
		_move_btn.show()
		_move_btn.text = "Travel Here (-%d provisions)" % move_cost
	else:
		_move_btn.hide()

	var is_city = location != "" and (location.ends_with("City") or location.ends_with("Fortress"))
	_dungeon_btn.visible = is_city and on_current_hex
	_ruins_btn.visible = (location == "Ruins" and on_current_hex)
	_enter_dungeon_btn.visible = on_current_hex and (location == "Volcano" or dungeon_type != "" or str(data.get("dungeon_id", "")) != "")
	_save_hex_btn.show()
	_sync_primary_action_visibility()

func _show_empty() -> void:
	_empty_state_card.show()
	_details_card.hide()
	_actions_card.hide()
	_footer_card.hide()
	_notes_card.hide()
	_move_btn.hide()
	_dungeon_btn.hide()
	_ruins_btn.hide()
	_enter_dungeon_btn.hide()
	_save_hex_btn.hide()

func _build_travel_event_text(data: Dictionary) -> String:
	if str(data.get("dungeon_id", "")) != "":
		return "Travel Event: Not used on dungeon entrance hexes."
	if data.get("location", "") != "":
		return "Travel Event: Not used on location hexes."
	if not data.get("travel_event_checked", false):
		return "Travel Event: Not checked yet."
	var resolved_text = str(data.get("travel_event_resolution", "")).strip_edges()
	if resolved_text != "":
		return "Travel Event: %s" % resolved_text
	var result = data.get("travel_event_result", null)
	if result == null:
		return "Travel Event: Checked, no event."
	if result is Dictionary:
		var event_name = result.get("event", "")
		if event_name != "":
			return "Travel Event: %s" % event_name
		var effect_name = result.get("effect", "")
		if effect_name != "":
			return "Travel Event: %s" % effect_name
	return "Travel Event: Resolved."

func _set_status_selection(value: String) -> void:
	for i in range(STATUS_OPTIONS.size()):
		if STATUS_OPTIONS[i]["value"] == value:
			_status_option.select(i)
			return
	_status_option.select(0)

func _refresh_actions() -> void:
	for child in _actions_container.get_children():
		child.queue_free()

	var location = str(_current_data.get("location", ""))
	if location == "" or location == null:
		_actions_card.hide()
		return
	var is_city = location.ends_with("City") or location.ends_with("Fortress")
	if is_city and _current_coord != _player_position:
		_actions_card.show()
		var move_here_label = _make_label("Move onto this settlement hex to use city actions.", 11, UIModeTheme.COLOR_INFO)
		_actions_container.add_child(move_here_label)
		UIControlScaler.apply_scale_recursive(_actions_container, _ui_scale)
		return

	if not GameData.check_race_affinity(_player_race, location):
		_actions_card.show()
		var denied_label = _make_label("You cannot trade or perform city actions here.", 11, UIModeTheme.COLOR_DANGER)
		_actions_container.add_child(denied_label)
		UIControlScaler.apply_scale_recursive(_actions_container, _ui_scale)
		return

	var actions = CityRules.get_location_actions(location, _current_data, {
		"character": _character_state,
		"reputation": _reputation_state,
		"location": location,
	})
	_actions_card.show()
	if actions.is_empty():
		var empty_label = _make_label("No city actions available here.", 11, UIModeTheme.COLOR_INFO)
		_actions_container.add_child(empty_label)
		UIControlScaler.apply_scale_recursive(_actions_container, _ui_scale)
		return
	for action in actions:
		if bool(action.get("button", false)):
			var button = _make_button(str(action.get("label", "Action")), _on_city_action_pressed.bind(str(action.get("id", ""))))
			_actions_container.add_child(button)
		else:
			var name_label = _make_label(str(action.get("label", "Action")), 12, Color.WHITE)
			_actions_container.add_child(name_label)

	UIControlScaler.apply_scale_recursive(_actions_container, _ui_scale)

func _sync_primary_action_visibility() -> void:
	var has_primary_action = _move_btn.visible or _dungeon_btn.visible or _ruins_btn.visible or _enter_dungeon_btn.visible
	_footer_card.visible = has_primary_action

func _build_selection_state_text(on_current_hex: bool, has_player_marker: bool, has_dungeon_marker: bool) -> String:
	var parts: Array[String] = []
	parts.append("You are here" if on_current_hex else "Selected target")
	if has_player_marker:
		parts.append("Player marked")
	if has_dungeon_marker:
		parts.append("Dungeon marked")
	if not has_player_marker and not has_dungeon_marker:
		parts.append("Unmarked")
	return "  |  ".join(parts)

func _selection_state_color(on_current_hex: bool, has_player_marker: bool, has_dungeon_marker: bool) -> Color:
	if on_current_hex:
		return UIModeTheme.COLOR_ACTION
	if has_player_marker or has_dungeon_marker:
		return UIModeTheme.COLOR_WARNING
	return UIModeTheme.COLOR_INFO

func _on_move_pressed() -> void:
	if can_trigger_selected_move():
		move_requested.emit(_current_coord)

func trigger_selected_move() -> void:
	if can_trigger_selected_move():
		move_requested.emit(_current_coord)

func can_trigger_selected_move() -> bool:
	if _current_coord == Vector2i(-999, -999):
		return false
	if _current_coord == _player_position:
		return false
	if _current_data.is_empty():
		return false
	if _current_data.get("state", "unknown") == "unknown":
		return false
	var terrain = _current_data.get("terrain", "unknown")
	var move_cost = _current_data.get("path_cost", GameData.get_travel_cost(terrain))
	return move_cost != null

func _on_save_hex_pressed() -> void:
	if _current_coord == Vector2i(-999, -999):
		return
	var updates = {
		"status_tag": STATUS_OPTIONS[_status_option.selected]["value"],
		"player_note": _note_edit.text.strip_edges(),
	}
	_current_data["status_tag"] = updates["status_tag"]
	_current_data["player_note"] = updates["player_note"]
	hex_metadata_changed.emit(_current_coord, updates)

func _on_enter_dungeon_pressed() -> void:
	if _current_coord == Vector2i(-999, -999):
		return
	enter_dungeon_requested.emit(_current_coord, _current_data.duplicate(true))

func _on_dungeon_query() -> void:
	if _current_coord == Vector2i(-999, -999):
		return
	dungeon_query_requested.emit(_current_coord, _current_data.duplicate(true))

func _on_city_action_pressed(action_id: String) -> void:
	if _current_coord == Vector2i(-999, -999) or action_id == "":
		return
	city_action_requested.emit(action_id, _current_coord, _current_data.duplicate(true))

func _on_ruins_explore() -> void:
	if _current_coord == Vector2i(-999, -999):
		return
	if _current_coord != _player_position:
		_show_popup("Ruins Exploration", "You must stand on the ruins hex before exploring what lies below.")
		return
	var result: Dictionary = {}
	if str(_current_data.get("dungeon_type", "")) != "":
		result = {
			"name": str(_current_data.get("dungeon_name", _current_data.get("dungeon_type", "Unknown Dungeon"))),
			"type": str(_current_data.get("dungeon_type", "")),
		}
	else:
		var terrain = _current_data.get("terrain", "plain")
		result = DungeonRules.roll_ruins_dungeon_lead(terrain)
	var updates = {
		"dungeon_name": str(result.get("name", result.get("type", "Unknown Dungeon"))),
		"dungeon_type": str(result.get("type", "")),
	}
	_current_data["dungeon_name"] = updates["dungeon_name"]
	_current_data["dungeon_type"] = updates["dungeon_type"]
	hex_metadata_changed.emit(_current_coord, updates)
	show_hex(_current_coord, _current_data)
	_show_popup("Ruins Exploration", "Ruins conceal:\n\n%s\n\n%s\n\nYou can now click Enter Dungeon to go inside." % [
		result.get("name", result.get("type", "Unknown Dungeon")),
		DungeonRules.build_dungeon_summary(result.get("type", ""))
	])

func _show_popup(title: String, message: String) -> void:
	DialogFactory.show_message(get_tree().root, title, message, GameData.get_ui_scale(), Vector2(520, 260))

func _build_ui() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var outer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 10)
	add_child(outer)

	var header = _make_label("Hex Details", UIModeTheme.FONT_SIZE_SECTION, UIModeTheme.COLOR_TITLE)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(header)

	_detail_scroll = ScrollContainer.new()
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_detail_scroll)

	_scroll_content = VBoxContainer.new()
	_scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_content.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_scroll_content.add_theme_constant_override("separation", 10)
	_detail_scroll.add_child(_scroll_content)

	var empty_card = UICardBuilder.create_card("Location Info")
	_empty_state_card = empty_card.get("panel") as PanelContainer
	_scroll_content.add_child(_empty_state_card)
	_no_selection_label = _make_label("Click a hex on the map to inspect it.", 12, UIModeTheme.COLOR_HINT)
	_no_selection_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_no_selection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(empty_card.get("content") as VBoxContainer).add_child(_no_selection_label)

	var details_card = UICardBuilder.create_card("Location Info")
	_details_card = details_card.get("panel") as PanelContainer
	_scroll_content.add_child(_details_card)
	_details_title_label = details_card.get("title_label") as Label
	_details_box = details_card.get("content") as VBoxContainer

	_selection_state_label = _make_label("Selected target  |  Unmarked", 11, UIModeTheme.COLOR_INFO)
	_details_box.add_child(_selection_state_label)

	_terrain_label = _make_label("Terrain: -", 12, Color.WHITE)
	_location_label = _make_label("Location: -", 12, Color.WHITE)
	_details_box.add_child(_location_label)
	_details_box.add_child(_terrain_label)
	_cost_label = _make_label("Travel Cost: -", 12, Color.WHITE)
	_details_box.add_child(_cost_label)
	_dungeon_info_label = _make_label("", 12, Color("#8FD7FF"))
	_dungeon_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dungeon_info_label.hide()
	_details_box.add_child(_dungeon_info_label)

	_special_rule_label = _make_label("", 12, Color("#FF8844"))
	_special_rule_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_special_rule_label.hide()
	_details_box.add_child(_special_rule_label)

	_affinity_label = _make_label("", 12, Color("#FF6666"))
	_affinity_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_affinity_label.hide()
	_details_box.add_child(_affinity_label)

	_travel_event_label = _make_label("Travel Event: -", 11, Color("#B7D1FF"))
	_travel_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details_box.add_child(_travel_event_label)

	var actions_card = UICardBuilder.create_card("Location Actions", {
		"collapsible": true,
		"collapsed": false
	})
	_actions_card = actions_card.get("panel") as PanelContainer
	_scroll_content.add_child(_actions_card)
	_actions_container = VBoxContainer.new()
	_actions_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(actions_card.get("content") as VBoxContainer).add_child(_actions_container)

	var footer_card = UICardBuilder.create_card("Available Actions")
	_footer_card = footer_card.get("panel") as PanelContainer
	_scroll_content.add_child(_footer_card)
	var footer = footer_card.get("content") as VBoxContainer

	_move_btn = _make_button("Travel Here", _on_move_pressed)
	_move_btn.hide()
	footer.add_child(_move_btn)

	_dungeon_btn = _make_button("Ask About Dungeons (1d6)", _on_dungeon_query)
	_dungeon_btn.hide()
	footer.add_child(_dungeon_btn)

	_ruins_btn = _make_button("Explore Ruins (2d6)", _on_ruins_explore)
	_ruins_btn.hide()
	footer.add_child(_ruins_btn)

	_enter_dungeon_btn = _make_button("Enter Dungeon (-1 Torch)", _on_enter_dungeon_pressed)
	_enter_dungeon_btn.hide()
	footer.add_child(_enter_dungeon_btn)

	var notes_card = UICardBuilder.create_card("Player Notes", {
		"collapsible": true,
		"collapsed": true
	})
	_notes_card = notes_card.get("panel") as PanelContainer
	_scroll_content.add_child(_notes_card)
	var notes_content = notes_card.get("content") as VBoxContainer

	var status_row = HBoxContainer.new()
	status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	notes_content.add_child(status_row)

	var status_label = _make_label("Status", 12, Color.WHITE)
	status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	UIControlScaler.set_base_min_size(status_label, Vector2(56, 0))
	status_row.add_child(status_label)

	_status_option = OptionButton.new()
	_status_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_option.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UIControlScaler.set_base_min_size(_status_option, Vector2(120, 28))
	UIControlScaler.set_base_font_size(_status_option, 11)
	for option in STATUS_OPTIONS:
		_status_option.add_item(option["label"])
	status_row.add_child(_status_option)

	_note_edit = TextEdit.new()
	UIControlScaler.set_base_min_size(_note_edit, Vector2(0, UIModeTheme.WORLD_NOTE_MIN_HEIGHT))
	_note_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_edit.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_note_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	UIControlScaler.set_base_font_size(_note_edit, 11)
	notes_content.add_child(_note_edit)

	_save_hex_btn = _make_button("Save Note / Status", _on_save_hex_pressed)
	_save_hex_btn.hide()
	notes_content.add_child(_save_hex_btn)

func _make_label(text: String, base_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.modulate = color
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(label, base_size)
	return label

func _make_button(text: String, callback: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	UIControlScaler.set_base_min_size(button, Vector2(0, UIModeTheme.BUTTON_HEIGHT_COMPACT))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_font_size(button, 12)
	button.add_theme_color_override("font_color", UIModeTheme.COLOR_ACTION)
	button.add_theme_color_override("font_focus_color", UIModeTheme.COLOR_ACTION)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.pressed.connect(callback)
	return button
