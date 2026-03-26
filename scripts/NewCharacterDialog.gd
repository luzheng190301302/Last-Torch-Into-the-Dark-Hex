extends Window
## NewCharacterDialog — character creation screen shown on new game.

signal character_created(character: Dictionary)

var _name_edit: LineEdit
var _race_option: OptionButton
var _class_option: OptionButton
var _race_info: Label
var _class_info: Label
var _races: Array = []
var _classes: Array = []

func _ready() -> void:
	title = "创建新角色"
	size = Vector2(480, 520)
	unresizable = false
	exclusive = true
	_build_ui()
	_load_options()

func _build_ui() -> void:
	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	add_child(vbox)

	# Title
	var title_lbl = Label.new()
	title_lbl.text = "创建你的冒险者"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title_lbl)

	vbox.add_child(HSeparator.new())

	# Name
	var name_row = HBoxContainer.new()
	vbox.add_child(name_row)
	var name_lbl = Label.new()
	name_lbl.text = "角色名："
	name_lbl.custom_minimum_size = Vector2(80, 0)
	name_row.add_child(name_lbl)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "输入角色名称"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text = "勇者"
	name_row.add_child(_name_edit)

	vbox.add_child(HSeparator.new())

	# Race selection
	var race_header = HBoxContainer.new()
	vbox.add_child(race_header)
	var race_lbl = Label.new()
	race_lbl.text = "种族："
	race_lbl.custom_minimum_size = Vector2(80, 0)
	race_header.add_child(race_lbl)
	_race_option = OptionButton.new()
	_race_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_race_option.item_selected.connect(_on_race_selected)
	race_header.add_child(_race_option)
	var roll_race_btn = Button.new()
	roll_race_btn.text = "随机 (2d6)"
	roll_race_btn.pressed.connect(_roll_race)
	race_header.add_child(roll_race_btn)

	_race_info = Label.new()
	_race_info.text = ""
	_race_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_race_info.add_theme_font_size_override("font_size", 12)
	_race_info.modulate = Color("#AAAAFF")
	vbox.add_child(_race_info)

	vbox.add_child(HSeparator.new())

	# Class selection
	var class_header = HBoxContainer.new()
	vbox.add_child(class_header)
	var class_lbl = Label.new()
	class_lbl.text = "职业："
	class_lbl.custom_minimum_size = Vector2(80, 0)
	class_header.add_child(class_lbl)
	_class_option = OptionButton.new()
	_class_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_option.item_selected.connect(_on_class_selected)
	class_header.add_child(_class_option)
	var roll_class_btn = Button.new()
	roll_class_btn.text = "随机 (2d6)"
	roll_class_btn.pressed.connect(_roll_class)
	class_header.add_child(roll_class_btn)

	_class_info = Label.new()
	_class_info.text = ""
	_class_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_class_info.add_theme_font_size_override("font_size", 12)
	_class_info.modulate = Color("#AAFFAA")
	vbox.add_child(_class_info)

	vbox.add_child(HSeparator.new())

	# Info summary
	var summary = Label.new()
	summary.text = "起始资源：10支火把 / 20份口粮 / 0金币"
	summary.add_theme_font_size_override("font_size", 12)
	summary.modulate = Color(0.8, 0.8, 0.8)
	vbox.add_child(summary)

	# Spacer
	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# Confirm button
	var confirm_btn = Button.new()
	confirm_btn.text = "开始冒险！"
	confirm_btn.add_theme_font_size_override("font_size", 16)
	confirm_btn.custom_minimum_size = Vector2(0, 40)
	confirm_btn.pressed.connect(_on_confirm)
	vbox.add_child(confirm_btn)

func _load_options() -> void:
	_races = GameData.get_races()
	_classes = GameData.get_classes()

	for race in _races:
		var zh = GameData.race_zh(race["name"])
		_race_option.add_item("%s (HP %d)" % [zh, race["hp"]])

	for cls in _classes:
		var zh = GameData.class_zh(cls["name"])
		_class_option.add_item("%s (+%d HP)" % [zh, cls["hp_bonus"]])

	# Default to Human (index 4 in races, roll 6 = index 4)
	var human_idx = 4  # Human is index 4 (roll 6 in 0-based)
	_race_option.select(human_idx)
	_on_race_selected(human_idx)

	# Default to Guard (index 5 in classes, roll 7 = index 5)
	var guard_idx = 5
	_class_option.select(guard_idx)
	_on_class_selected(guard_idx)

func _on_race_selected(idx: int) -> void:
	if idx < 0 or idx >= _races.size():
		return
	var race = _races[idx]
	var zh = GameData.race_zh(race["name"])
	_race_info.text = "HP：%d  能力：%s" % [race["hp"], race["ability"]]

func _on_class_selected(idx: int) -> void:
	if idx < 0 or idx >= _classes.size():
		return
	var cls = _classes[idx]
	_class_info.text = "HP加成：+%d  初始武器：%s\n能力：%s" % [
		cls["hp_bonus"], cls.get("starting_weapon", "—"), cls["ability"]
	]

func _roll_race() -> void:
	var idx = GameData.roll_2d6_index()
	idx = clampi(idx, 0, _races.size() - 1)
	_race_option.select(idx)
	_on_race_selected(idx)

func _roll_class() -> void:
	var idx = GameData.roll_2d6_index()
	idx = clampi(idx, 0, _classes.size() - 1)
	_class_option.select(idx)
	_on_class_selected(idx)

func _on_confirm() -> void:
	var race_idx = _race_option.get_selected_id()
	var class_idx = _class_option.get_selected_id()

	if race_idx < 0 or class_idx < 0:
		return

	var race_data = _races[race_idx]
	var class_data = _classes[class_idx]

	var hp_max = race_data["hp"] + class_data["hp_bonus"]

	# Build starting spells based on race/class abilities
	var spells = _build_starting_spells(race_data["name"], class_data["name"])

	# Build starting armor
	var armor = {}
	for piece in GameData.get_armor_pieces():
		armor[piece["name"]] = piece["hp"]

	var character = {
		"name": _name_edit.text.strip_edges() if _name_edit.text.strip_edges() != "" else "勇者",
		"race": race_data["name"],
		"class": class_data["name"],
		"hp": hp_max,
		"hp_max": hp_max,
		"torches": 10,
		"coins": 0,
		"provisions": 20,
		"has_boat": false,
		"position": Vector2i.ZERO,
		"inventory": [class_data.get("starting_weapon", "短剑")],
		"spells": spells,
		"armor": armor
	}

	character_created.emit(character)
	hide()

func _build_starting_spells(race: String, char_class: String) -> Array:
	var spells = []
	var spell_count = 0

	# Race-based spells
	match race:
		"Pixie":        spell_count = 5
		"Gnome":        spell_count = 3
		"Elf":          spell_count = 1
		"Dragonkin":
			spells.append({"name": "火球", "uses_left": 3})
		"Lightbugster":
			spells.append({"name": "光明", "uses_left": 3})

	# Class-based spells
	match char_class:
		"Noble":        spell_count = max(spell_count, 1)
		"Schoolar":     spell_count = max(spell_count, 3)

	# Roll random spells
	var all_spells = GameData.get_basic_spells()
	if spell_count > 0 and not all_spells.is_empty():
		for i in spell_count:
			var spell = all_spells[randi() % all_spells.size()]
			var found = false
			for s in spells:
				if s["name"] == spell["name"]:
					s["uses_left"] += 1
					found = true
					break
			if not found:
				spells.append({"name": spell["name"], "uses_left": 1})

	return spells
