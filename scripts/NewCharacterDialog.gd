extends Window
## NewCharacterDialog - character creation screen.

signal character_created(character: Dictionary)

const CharacterRules = preload("res://scripts/core/CharacterRules.gd")
const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")

var _name_edit: LineEdit
var _race_option: OptionButton
var _class_option: OptionButton
var _race_info: Label
var _class_info: Label
var _resource_summary: Label
var _races: Array = []
var _classes: Array = []
var _ui_scale: float = 1.0

func _ready() -> void:
	title = "Create Character"
	size = Vector2(560, 620)
	unresizable = false
	exclusive = true
	_build_ui()
	_load_options()
	set_ui_scale(GameData.get_ui_scale())

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	size = Vector2(560, 620) * scale
	UIControlScaler.apply_dialog_scale(self, _ui_scale, 12, 16)
	UIControlScaler.apply_scale_recursive(self, _ui_scale)

func _build_ui() -> void:
	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	add_child(vbox)

	var title_label = Label.new()
	title_label.text = "Create Your Adventurer"
	_set_font(title_label, 20)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title_label)
	vbox.add_child(HSeparator.new())

	var name_row = HBoxContainer.new()
	vbox.add_child(name_row)
	var name_label = Label.new()
	name_label.text = "Name:"
	UIControlScaler.set_base_min_size(name_label, Vector2(80, 0))
	_set_font(name_label, 12)
	name_row.add_child(name_label)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Enter a character name"
	_name_edit.text = "Adventurer"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_font(_name_edit, 12)
	name_row.add_child(_name_edit)

	vbox.add_child(HSeparator.new())

	var race_row = HBoxContainer.new()
	vbox.add_child(race_row)
	var race_label = Label.new()
	race_label.text = "Race:"
	UIControlScaler.set_base_min_size(race_label, Vector2(80, 0))
	_set_font(race_label, 12)
	race_row.add_child(race_label)
	_race_option = OptionButton.new()
	_race_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_race_option.item_selected.connect(_on_race_selected)
	_set_font(_race_option, 12)
	race_row.add_child(_race_option)
	race_row.add_child(_make_button("Roll (2d6)", _roll_race, Vector2(88, 28), 11))

	_race_info = Label.new()
	_race_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_race_info.modulate = Color("#AAAAFF")
	_set_font(_race_info, 12)
	vbox.add_child(_race_info)

	vbox.add_child(HSeparator.new())

	var class_row = HBoxContainer.new()
	vbox.add_child(class_row)
	var class_label = Label.new()
	class_label.text = "Class:"
	UIControlScaler.set_base_min_size(class_label, Vector2(80, 0))
	_set_font(class_label, 12)
	class_row.add_child(class_label)
	_class_option = OptionButton.new()
	_class_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_option.item_selected.connect(_on_class_selected)
	_set_font(_class_option, 12)
	class_row.add_child(_class_option)
	class_row.add_child(_make_button("Roll (2d6)", _roll_class, Vector2(88, 28), 11))

	_class_info = Label.new()
	_class_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_class_info.modulate = Color("#AAFFAA")
	_set_font(_class_info, 12)
	vbox.add_child(_class_info)

	vbox.add_child(HSeparator.new())

	_resource_summary = Label.new()
	_resource_summary.modulate = Color(0.82, 0.82, 0.82)
	_resource_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_font(_resource_summary, 12)
	vbox.add_child(_resource_summary)

	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	vbox.add_child(_make_button("Begin Adventure", _on_confirm, Vector2(0, 40), 15))

func _load_options() -> void:
	_races = GameData.get_races()
	_classes = GameData.get_classes()

	for race in _races:
		_race_option.add_item("%s (HP %d)" % [race["name"], race["hp"]])

	for char_class in _classes:
		_class_option.add_item("%s (+%d HP)" % [char_class["name"], char_class["hp_bonus"]])

	var human_idx = _find_definition_index_by_name(_races, "Human")
	_race_option.select(human_idx)
	_on_race_selected(human_idx)

	var guard_idx = _find_definition_index_by_name(_classes, "Guard")
	_class_option.select(guard_idx)
	_on_class_selected(guard_idx)
	_update_resource_summary()

func _on_race_selected(idx: int) -> void:
	if idx < 0 or idx >= _races.size():
		return
	var race = _races[idx]
	_race_info.text = "HP: %d   Ability: %s" % [race["hp"], race["ability"]]

func _on_class_selected(idx: int) -> void:
	if idx < 0 or idx >= _classes.size():
		return
	var char_class = _classes[idx]
	_class_info.text = "HP Bonus: +%d   Starting Weapon: %s\nAbility: %s" % [
		char_class["hp_bonus"],
		_format_starting_weapon(char_class.get("starting_weapon", {})),
		char_class["ability"]
	]

func _roll_race() -> void:
	var idx = clampi(GameData.roll_2d6_index(), 0, _races.size() - 1)
	_race_option.select(idx)
	_on_race_selected(idx)

func _roll_class() -> void:
	var idx = clampi(GameData.roll_2d6_index(), 0, _classes.size() - 1)
	_class_option.select(idx)
	_on_class_selected(idx)

func _on_confirm() -> void:
	var race_idx = _race_option.get_selected_id()
	var class_idx = _class_option.get_selected_id()
	if race_idx < 0 or class_idx < 0:
		return

	var race_data = _races[race_idx]
	var class_data = _classes[class_idx]
	var character = CharacterRules.create_character(_name_edit.text, race_data, class_data)

	character_created.emit(character)
	hide()

func _format_starting_weapon(weapon_data) -> String:
	return CharacterRules.format_weapon_text(weapon_data)

func _update_resource_summary() -> void:
	var resources = GameData.get_starting_resources()
	_resource_summary.text = "Starting resources: %d torches / %d provisions / %d coins" % [
		resources.get("torches", 10),
		resources.get("provisions", 20),
		resources.get("coins", 0)
	]

func _make_button(text: String, callback: Callable, min_size: Vector2, base_font_size: int) -> Button:
	var button = Button.new()
	button.text = text
	UIControlScaler.set_base_min_size(button, min_size)
	_set_font(button, base_font_size)
	button.pressed.connect(callback)
	return button

func _set_font(control: Control, size_value: int) -> void:
	UIControlScaler.set_base_font_size(control, size_value)

func _find_definition_index_by_name(definitions: Array, target_name: String) -> int:
	for i in range(definitions.size()):
		if str(definitions[i].get("name", "")) == target_name:
			return i
	return 0
