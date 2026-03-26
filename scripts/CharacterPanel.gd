extends ScrollContainer
## CharacterPanel — displays and edits all character stats in the right panel.

signal character_updated(character: Dictionary)

var _character: Dictionary = {}

# UI references
var _name_label: Label
var _race_label: Label
var _class_label: Label
var _ability_label: Label
var _hp_label: Label
var _provisions_label: Label
var _torches_label: Label
var _coins_label: Label
var _inventory_list: ItemList
var _spells_container: VBoxContainer
var _armor_container: VBoxContainer
var _add_item_edit: LineEdit
var _add_spell_edit: LineEdit

func _ready() -> void:
	_build_ui()

func setup(character: Dictionary) -> void:
	_character = character
	update_display()

func update_display() -> void:
	if _character.is_empty():
		return
	_name_label.text = _character.get("name", "未命名")
	var race_zh = GameData.race_zh(_character.get("race", ""))
	var class_zh = GameData.class_zh(_character.get("class", ""))
	_race_label.text = "种族：%s" % race_zh
	_class_label.text = "职业：%s" % class_zh

	# HP
	var hp = _character.get("hp", 0)
	var hp_max = _character.get("hp_max", 1)
	_hp_label.text = "HP：%d / %d" % [hp, hp_max]
	_hp_label.modulate = Color.RED if hp <= hp_max / 4 else Color.WHITE

	_provisions_label.text = "口粮：%d / 20" % _character.get("provisions", 0)
	_torches_label.text = "火把：%d / 10" % _character.get("torches", 0)
	_coins_label.text = "金币：%d" % _character.get("coins", 0)

	_refresh_inventory()
	_refresh_spells()
	_refresh_armor()

# ---------------------------------------------------------------------------
# UI building
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	custom_minimum_size = Vector2(300, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(vbox)

	_add_section_header(vbox, "角色信息")

	# Name
	_name_label = Label.new()
	_name_label.text = "未命名"
	_name_label.add_theme_font_size_override("font_size", 18)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_name_label)

	# Race & class row
	var rc_row = HBoxContainer.new()
	vbox.add_child(rc_row)
	_race_label = Label.new()
	_race_label.text = "种族：—"
	_race_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rc_row.add_child(_race_label)
	_class_label = Label.new()
	_class_label.text = "职业：—"
	_class_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rc_row.add_child(_class_label)

	_ability_label = Label.new()
	_ability_label.text = ""
	_ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability_label.add_theme_font_size_override("font_size", 11)
	_ability_label.modulate = Color("#AAAAFF")
	vbox.add_child(_ability_label)

	vbox.add_child(HSeparator.new())

	# --- Stats ---
	_add_section_header(vbox, "状态")

	# HP row
	var hp_row = HBoxContainer.new()
	vbox.add_child(hp_row)
	_hp_label = Label.new()
	_hp_label.text = "HP：— / —"
	_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(_hp_label)
	hp_row.add_child(_make_adj_button("-", _on_hp_minus))
	hp_row.add_child(_make_adj_button("+", _on_hp_plus))

	# Provisions row
	var prov_row = HBoxContainer.new()
	vbox.add_child(prov_row)
	_provisions_label = Label.new()
	_provisions_label.text = "口粮：—"
	_provisions_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prov_row.add_child(_provisions_label)
	prov_row.add_child(_make_adj_button("-", _on_provisions_minus))
	prov_row.add_child(_make_adj_button("+", _on_provisions_plus))

	# Torches row
	var torch_row = HBoxContainer.new()
	vbox.add_child(torch_row)
	_torches_label = Label.new()
	_torches_label.text = "火把：—"
	_torches_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	torch_row.add_child(_torches_label)
	torch_row.add_child(_make_adj_button("-", _on_torches_minus))
	torch_row.add_child(_make_adj_button("+", _on_torches_plus))

	# Coins row
	var coin_row = HBoxContainer.new()
	vbox.add_child(coin_row)
	_coins_label = Label.new()
	_coins_label.text = "金币：—"
	_coins_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coin_row.add_child(_coins_label)
	coin_row.add_child(_make_adj_button("-", _on_coins_minus))
	coin_row.add_child(_make_adj_button("+", _on_coins_plus))

	vbox.add_child(HSeparator.new())

	# --- Inventory ---
	_add_section_header(vbox, "背包（上限10件）")
	_inventory_list = ItemList.new()
	_inventory_list.custom_minimum_size = Vector2(0, 100)
	_inventory_list.select_mode = ItemList.SELECT_SINGLE
	vbox.add_child(_inventory_list)

	var inv_row = HBoxContainer.new()
	vbox.add_child(inv_row)
	_add_item_edit = LineEdit.new()
	_add_item_edit.placeholder_text = "物品名称"
	_add_item_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_row.add_child(_add_item_edit)
	var add_inv_btn = Button.new()
	add_inv_btn.text = "添加"
	add_inv_btn.pressed.connect(_on_add_item)
	inv_row.add_child(add_inv_btn)
	var del_inv_btn = Button.new()
	del_inv_btn.text = "删除"
	del_inv_btn.pressed.connect(_on_remove_item)
	inv_row.add_child(del_inv_btn)

	vbox.add_child(HSeparator.new())

	# --- Spells ---
	_add_section_header(vbox, "法术")
	_spells_container = VBoxContainer.new()
	vbox.add_child(_spells_container)

	var spell_row = HBoxContainer.new()
	vbox.add_child(spell_row)
	_add_spell_edit = LineEdit.new()
	_add_spell_edit.placeholder_text = "法术名称"
	_add_spell_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spell_row.add_child(_add_spell_edit)
	var add_spell_btn = Button.new()
	add_spell_btn.text = "添加"
	add_spell_btn.pressed.connect(_on_add_spell)
	spell_row.add_child(add_spell_btn)

	vbox.add_child(HSeparator.new())

	# --- Armor ---
	_add_section_header(vbox, "护甲")
	_armor_container = VBoxContainer.new()
	vbox.add_child(_armor_container)

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	vbox.add_child(spacer)

# ---------------------------------------------------------------------------
# Refresh helpers
# ---------------------------------------------------------------------------

func _refresh_inventory() -> void:
	_inventory_list.clear()
	var inv = _character.get("inventory", [])
	for item in inv:
		_inventory_list.add_item(item)

func _refresh_spells() -> void:
	for child in _spells_container.get_children():
		child.queue_free()
	var spells = _character.get("spells", [])
	if spells.is_empty():
		var lbl = Label.new()
		lbl.text = "无法术"
		lbl.modulate = Color(0.6, 0.6, 0.6)
		_spells_container.add_child(lbl)
		return
	for spell in spells:
		var row = HBoxContainer.new()
		_spells_container.add_child(row)
		var name_lbl = Label.new()
		name_lbl.text = spell.get("name", "?")
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)
		var uses_lbl = Label.new()
		uses_lbl.text = "×%d" % spell.get("uses_left", 0)
		row.add_child(uses_lbl)
		var use_btn = Button.new()
		use_btn.text = "用"
		use_btn.custom_minimum_size = Vector2(30, 0)
		var spell_name = spell.get("name", "")
		use_btn.pressed.connect(_on_use_spell.bind(spell_name))
		row.add_child(use_btn)

func _refresh_armor() -> void:
	for child in _armor_container.get_children():
		child.queue_free()
	var armor = _character.get("armor", {})
	var pieces = GameData.get_armor_pieces()
	for piece in pieces:
		var name_key = piece["name"]
		var name_zh = piece.get("name_zh", name_key)
		var max_hp = piece.get("hp", 0)
		var current_hp = armor.get(name_key, max_hp)

		var row = HBoxContainer.new()
		_armor_container.add_child(row)

		var lbl = Label.new()
		lbl.text = "%s：%d/%d" % [name_zh, current_hp, max_hp]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if max_hp > 0:
			lbl.modulate = Color.RED if current_hp <= 0 else Color.WHITE
		row.add_child(lbl)

		if max_hp > 0:
			var minus_btn = _make_adj_button("-", func(): _on_armor_minus(name_key))
			var plus_btn = _make_adj_button("+", func(): _on_armor_plus(name_key, max_hp))
			row.add_child(minus_btn)
			row.add_child(plus_btn)

# ---------------------------------------------------------------------------
# Button callbacks
# ---------------------------------------------------------------------------

func _on_hp_minus() -> void:
	_character["hp"] = max(0, _character.get("hp", 0) - 1)
	_emit_and_refresh()

func _on_hp_plus() -> void:
	_character["hp"] = min(_character.get("hp_max", 999), _character.get("hp", 0) + 1)
	_emit_and_refresh()

func _on_provisions_minus() -> void:
	_character["provisions"] = max(0, _character.get("provisions", 0) - 1)
	_emit_and_refresh()

func _on_provisions_plus() -> void:
	_character["provisions"] = min(20, _character.get("provisions", 0) + 1)
	_emit_and_refresh()

func _on_torches_minus() -> void:
	_character["torches"] = max(0, _character.get("torches", 0) - 1)
	_emit_and_refresh()

func _on_torches_plus() -> void:
	_character["torches"] = min(10, _character.get("torches", 0) + 1)
	_emit_and_refresh()

func _on_coins_minus() -> void:
	_character["coins"] = max(0, _character.get("coins", 0) - 1)
	_emit_and_refresh()

func _on_coins_plus() -> void:
	_character["coins"] = _character.get("coins", 0) + 1
	_emit_and_refresh()

func _on_add_item() -> void:
	var text = _add_item_edit.text.strip_edges()
	if text == "":
		return
	var inv = _character.get("inventory", [])
	if inv.size() >= 10:
		return
	inv.append(text)
	_character["inventory"] = inv
	_add_item_edit.text = ""
	_emit_and_refresh()

func _on_remove_item() -> void:
	var selected = _inventory_list.get_selected_items()
	if selected.is_empty():
		return
	var inv = _character.get("inventory", [])
	inv.remove_at(selected[0])
	_character["inventory"] = inv
	_emit_and_refresh()

func _on_add_spell() -> void:
	var text = _add_spell_edit.text.strip_edges()
	if text == "":
		return
	var spells = _character.get("spells", [])
	spells.append({"name": text, "uses_left": 1})
	_character["spells"] = spells
	_add_spell_edit.text = ""
	_emit_and_refresh()

func _on_use_spell(spell_name: String) -> void:
	var spells = _character.get("spells", [])
	for i in spells.size():
		if spells[i]["name"] == spell_name:
			spells[i]["uses_left"] = max(0, spells[i]["uses_left"] - 1)
			break
	_character["spells"] = spells
	_emit_and_refresh()

func _on_armor_minus(piece_name: String) -> void:
	var armor = _character.get("armor", {})
	armor[piece_name] = max(0, armor.get(piece_name, 0) - 1)
	_character["armor"] = armor
	_emit_and_refresh()

func _on_armor_plus(piece_name: String, max_hp: int) -> void:
	var armor = _character.get("armor", {})
	armor[piece_name] = min(max_hp, armor.get(piece_name, 0) + 1)
	_character["armor"] = armor
	_emit_and_refresh()

func _emit_and_refresh() -> void:
	update_display()
	character_updated.emit(_character)

# ---------------------------------------------------------------------------
# Utility
# ---------------------------------------------------------------------------

func _add_section_header(parent: Control, text: String) -> void:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.modulate = Color("#FFCC44")
	parent.add_child(lbl)

func _make_adj_button(label: String, callback: Callable) -> Button:
	var btn = Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(28, 24)
	btn.pressed.connect(callback)
	return btn

func set_ability_text(text: String) -> void:
	if _ability_label:
		_ability_label.text = text
