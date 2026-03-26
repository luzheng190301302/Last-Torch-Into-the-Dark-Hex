extends PanelContainer
## CellDetailPanel — shows information about the selected hex and available actions.

signal move_requested(coord: Vector2i)

var _current_coord: Vector2i = Vector2i(-999, -999)
var _current_data: Dictionary = {}
var _player_race: String = "Human"

# UI refs
var _title_label: Label
var _terrain_label: Label
var _cost_label: Label
var _location_label: Label
var _special_rule_label: Label
var _affinity_label: Label
var _actions_container: VBoxContainer
var _move_btn: Button
var _dungeon_btn: Button
var _ruins_btn: Button
var _no_selection_label: Label
var _content_vbox: VBoxContainer

func _ready() -> void:
	_build_ui()
	_show_empty()

func set_player_race(race: String) -> void:
	_player_race = race

## Show details for a hex.
func show_hex(coord: Vector2i, data: Dictionary) -> void:
	_current_coord = coord
	_current_data = data

	if data.is_empty() or data.get("state", "unknown") == "unknown":
		_show_empty()
		return

	_no_selection_label.hide()
	_content_vbox.show()

	var terrain = data.get("terrain", "unknown")
	var location = data.get("location", "")
	var cost = GameData.get_travel_cost(terrain)

	_terrain_label.text = "地形：%s" % GameData.terrain_zh(terrain)

	if cost == null:
		_cost_label.text = "移动消耗：不可通行"
		_cost_label.modulate = Color.RED
	else:
		_cost_label.text = "移动消耗：%d 份口粮" % cost
		_cost_label.modulate = Color.WHITE

	# Location
	if location != "" and location != null:
		_location_label.text = "地点：%s" % GameData.location_zh(location)
		_location_label.show()
	else:
		_location_label.text = "地点：无"
		_location_label.show()

	# Special rule
	var special = GameData.get_special_location_rule(location) if location != "" else ""
	if special != "":
		_special_rule_label.text = "⚠ " + special
		_special_rule_label.show()
	else:
		_special_rule_label.hide()

	# Race affinity
	if location != "" and location != null:
		var allowed = GameData.check_race_affinity(_player_race, location)
		if not allowed:
			_affinity_label.text = "⛔ 你的种族被此地点拒绝入内"
			_affinity_label.show()
		else:
			_affinity_label.hide()
	else:
		_affinity_label.hide()

	# City actions
	_refresh_actions(location)

	# Move button
	if cost != null:
		_move_btn.show()
		_move_btn.text = "→ 移动到此 (-%d口粮)" % cost
	else:
		_move_btn.hide()

	# Dungeon query button (for any city/fortress)
	var is_city = (location != "" and (location.ends_with("City") or location.ends_with("Fortress") or location == "Volcano"))
	_dungeon_btn.visible = is_city

	# Ruins exploration button
	_ruins_btn.visible = (location == "Ruins")

func _show_empty() -> void:
	_no_selection_label.show()
	_content_vbox.hide()

# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

func _refresh_actions(location: String) -> void:
	for child in _actions_container.get_children():
		child.queue_free()

	if location == "" or location == null:
		return

	var actions = GameData.get_city_actions(location, _player_race)
	if actions.is_empty():
		return

	var header = Label.new()
	header.text = "城市行动："
	header.add_theme_font_size_override("font_size", 12)
	header.modulate = Color("#FFCC44")
	_actions_container.add_child(header)

	for action in actions:
		var row = HBoxContainer.new()
		_actions_container.add_child(row)

		var name_lbl = Label.new()
		var cost_str = ""
		if action.get("cost") != null and action["cost"] != "":
			cost_str = " [%s]" % action["cost"]
		name_lbl.text = "• %s%s" % [action.get("action", "?"), cost_str]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(name_lbl)

		var effect_lbl = Label.new()
		effect_lbl.text = action.get("effect", "")
		effect_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect_lbl.add_theme_font_size_override("font_size", 11)
		effect_lbl.modulate = Color(0.8, 0.8, 0.8)
		_actions_container.add_child(effect_lbl)

# ---------------------------------------------------------------------------
# Button handlers
# ---------------------------------------------------------------------------

func _on_move_pressed() -> void:
	if _current_coord != Vector2i(-999, -999):
		move_requested.emit(_current_coord)

func _on_dungeon_query() -> void:
	var terrain = _current_data.get("terrain", "plain")
	var dungeon = GameData.roll_dungeon_type(terrain)
	_show_popup("地牢查询", "附近发现的地牢类型：\n\n%s" % dungeon)

func _on_ruins_explore() -> void:
	var terrain = _current_data.get("terrain", "plain")
	var dungeon = GameData.roll_ruins_dungeon(terrain)
	_show_popup("废墟探索", "掷骰结果 — 废墟地牢类型：\n\n%s" % dungeon)

func _show_popup(title: String, message: String) -> void:
	var dialog = AcceptDialog.new()
	dialog.title = title
	dialog.dialog_text = message
	get_tree().root.add_child(dialog)
	dialog.popup_centered(Vector2(300, 180))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)

# ---------------------------------------------------------------------------
# Build UI
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	custom_minimum_size = Vector2(300, 200)
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var outer = VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(outer)

	var header = Label.new()
	header.text = "格子信息"
	header.add_theme_font_size_override("font_size", 13)
	header.modulate = Color("#FFCC44")
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(header)

	outer.add_child(HSeparator.new())

	# No-selection message
	_no_selection_label = Label.new()
	_no_selection_label.text = "点击地图上的格子查看详情"
	_no_selection_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_no_selection_label.modulate = Color(0.6, 0.6, 0.6)
	_no_selection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(_no_selection_label)

	# Content (hidden when no selection)
	_content_vbox = VBoxContainer.new()
	_content_vbox.hide()
	outer.add_child(_content_vbox)

	_terrain_label = Label.new()
	_terrain_label.text = "地形：—"
	_content_vbox.add_child(_terrain_label)

	_cost_label = Label.new()
	_cost_label.text = "移动消耗：—"
	_content_vbox.add_child(_cost_label)

	_location_label = Label.new()
	_location_label.text = "地点：—"
	_content_vbox.add_child(_location_label)

	_special_rule_label = Label.new()
	_special_rule_label.text = ""
	_special_rule_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_special_rule_label.modulate = Color("#FF8844")
	_special_rule_label.add_theme_font_size_override("font_size", 11)
	_special_rule_label.hide()
	_content_vbox.add_child(_special_rule_label)

	_affinity_label = Label.new()
	_affinity_label.text = ""
	_affinity_label.modulate = Color("#FF4444")
	_affinity_label.add_theme_font_size_override("font_size", 11)
	_affinity_label.hide()
	_content_vbox.add_child(_affinity_label)

	_content_vbox.add_child(HSeparator.new())

	_actions_container = VBoxContainer.new()
	_content_vbox.add_child(_actions_container)

	# Buttons
	_move_btn = Button.new()
	_move_btn.text = "→ 移动到此"
	_move_btn.hide()
	_move_btn.pressed.connect(_on_move_pressed)
	_content_vbox.add_child(_move_btn)

	_dungeon_btn = Button.new()
	_dungeon_btn.text = "🗺 询问地牢位置（掷1d6）"
	_dungeon_btn.hide()
	_dungeon_btn.pressed.connect(_on_dungeon_query)
	_content_vbox.add_child(_dungeon_btn)

	_ruins_btn = Button.new()
	_ruins_btn.text = "🏚 探索废墟（掷2d6）"
	_ruins_btn.hide()
	_ruins_btn.pressed.connect(_on_ruins_explore)
	_content_vbox.add_child(_ruins_btn)
