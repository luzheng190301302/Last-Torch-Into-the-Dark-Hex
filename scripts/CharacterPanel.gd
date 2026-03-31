extends ScrollContainer
## CharacterPanel - displays and edits character stats.

signal character_updated(character: Dictionary)

const CharacterRules = preload("res://scripts/core/CharacterRules.gd")
const ItemRules = preload("res://scripts/core/ItemRules.gd")
const ReputationRules = preload("res://scripts/core/ReputationRules.gd")
const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")
const UICardBuilder = preload("res://scripts/core/UICardBuilder.gd")
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")

var _character: Dictionary = {}
var _ui_scale: float = 1.0

var _name_label: Label
var _race_label: Label
var _class_label: Label
var _ability_label: Label
var _hp_label: Label
var _provisions_label: Label
var _torches_label: Label
var _coins_label: Label
var _reputation_label: Label
var _inventory_list: ItemList
var _spells_container: VBoxContainer
var _armor_container: VBoxContainer
var _weapon_container: VBoxContainer
var _accessory_container: VBoxContainer
var _add_item_edit: LineEdit
var _add_spell_edit: LineEdit
var _item_picker: OptionButton
var _spell_picker: OptionButton
var _item_feedback_label: Label
var _root_box: VBoxContainer
var _content_margin: MarginContainer

func _ready() -> void:
	_build_ui()
	set_ui_scale(GameData.get_ui_scale())
	if SessionStore != null:
		SessionStore.reputation_changed.connect(_on_reputation_changed)

func setup(character: Dictionary) -> void:
	_character = ItemRules.normalize_character_state(character)
	update_display()

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	UIControlScaler.apply_scale_recursive(self, _ui_scale)
	custom_minimum_size = Vector2.ZERO

func update_display() -> void:
	if _character.is_empty():
		return
	_character = ItemRules.normalize_character_state(_character)

	var resources = GameData.get_starting_resources()
	var torch_cap = int(resources.get("max_torches", 10))

	_name_label.text = _character.get("name", "Unnamed")
	_race_label.text = "Race: %s" % GameData.race_zh(_character.get("race", ""))
	_class_label.text = "Class: %s" % GameData.class_zh(_character.get("class", ""))
	_ability_label.visible = _ability_label.text.strip_edges() != ""

	var hp = _character.get("hp", 0)
	var hp_max = _character.get("hp_max", 1)
	_hp_label.text = "HP: %d / %d" % [hp, hp_max]
	_hp_label.modulate = Color.RED if hp <= hp_max / 4 else Color.WHITE

	_provisions_label.text = "Provisions: %d" % _character.get("provisions", 0)
	_torches_label.text = "Torches: %d / %d" % [_character.get("torches", 0), torch_cap]
	_coins_label.text = "Coins: %d" % _character.get("coins", 0)
	var reputation_score = int(SessionStore.get_reputation_state().get("global", 0))
	_reputation_label.text = "Reputation: %d (%s)" % [reputation_score, ReputationRules.get_reaction_band(SessionStore.get_reputation_state())]

	_refresh_inventory()
	_refresh_weapon()
	_refresh_accessories()
	_refresh_spells()
	_refresh_armor()

func _build_ui() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	_content_margin = MarginContainer.new()
	_content_margin.add_theme_constant_override("margin_left", 0)
	_content_margin.add_theme_constant_override("margin_right", 0)
	_content_margin.add_theme_constant_override("margin_top", 0)
	_content_margin.add_theme_constant_override("margin_bottom", 0)
	_content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_content_margin)

	_root_box = VBoxContainer.new()
	_root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_root_box.add_theme_constant_override("separation", 10)
	_content_margin.add_child(_root_box)

	var header = Label.new()
	header.text = "Character"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.modulate = UIModeTheme.COLOR_TITLE
	UIControlScaler.set_base_font_size(header, UIModeTheme.FONT_SIZE_SECTION)
	_root_box.add_child(header)

	var summary_card = UICardBuilder.create_card("Profile")
	var summary_panel = summary_card.get("panel") as PanelContainer
	_root_box.add_child(summary_panel)
	var summary_content = summary_card.get("content") as VBoxContainer

	_name_label = Label.new()
	_name_label.text = "Unnamed"
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.modulate = Color.WHITE
	UIControlScaler.set_base_font_size(_name_label, UIModeTheme.FONT_SIZE_TITLE)
	summary_content.add_child(_name_label)

	_race_label = _make_value_label("Race: -")
	summary_content.add_child(_race_label)
	_class_label = _make_value_label("Class: -")
	summary_content.add_child(_class_label)

	_ability_label = _make_value_label("")
	_ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability_label.modulate = Color("#AAAAFF")
	summary_content.add_child(_ability_label)

	var stats_card = UICardBuilder.create_card("Resources")
	var stats_panel = stats_card.get("panel") as PanelContainer
	_root_box.add_child(stats_panel)
	var stats_content = stats_card.get("content") as VBoxContainer

	var hp_row = _make_adjustable_stat_row("HP: - / -", _on_hp_minus_one, _on_hp_plus_one, _on_hp_minus_five, _on_hp_plus_five)
	_hp_label = hp_row.get_child(0) as Label
	stats_content.add_child(hp_row)

	var provisions_row = _make_adjustable_stat_row("Provisions: -", _on_provisions_minus_one, _on_provisions_plus_one, _on_provisions_minus_five, _on_provisions_plus_five)
	_provisions_label = provisions_row.get_child(0) as Label
	stats_content.add_child(provisions_row)

	var torches_row = _make_adjustable_stat_row("Torches: -", _on_torches_minus_one, _on_torches_plus_one, _on_torches_minus_five, _on_torches_plus_five)
	_torches_label = torches_row.get_child(0) as Label
	stats_content.add_child(torches_row)

	var coins_row = _make_adjustable_stat_row("Coins: -", _on_coins_minus_one, _on_coins_plus_one, _on_coins_minus_five, _on_coins_plus_five)
	_coins_label = coins_row.get_child(0) as Label
	stats_content.add_child(coins_row)

	var reputation_row = _make_adjustable_stat_row("Reputation: -", _on_reputation_minus_one, _on_reputation_plus_one, _on_reputation_minus_five, _on_reputation_plus_five)
	_reputation_label = reputation_row.get_child(0) as Label
	stats_content.add_child(reputation_row)

	var weapon_card = UICardBuilder.create_card("Equipped Weapon")
	var weapon_panel = weapon_card.get("panel") as PanelContainer
	_root_box.add_child(weapon_panel)
	var weapon_content = weapon_card.get("content") as VBoxContainer
	_weapon_container = VBoxContainer.new()
	_weapon_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_content.add_child(_weapon_container)

	var accessory_card = UICardBuilder.create_card("Accessories")
	var accessory_panel = accessory_card.get("panel") as PanelContainer
	_root_box.add_child(accessory_panel)
	var accessory_content = accessory_card.get("content") as VBoxContainer
	_accessory_container = VBoxContainer.new()
	_accessory_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accessory_content.add_child(_accessory_container)

	var backpack_card = UICardBuilder.create_card("Backpack (Max 10)")
	var backpack_panel = backpack_card.get("panel") as PanelContainer
	_root_box.add_child(backpack_panel)
	var backpack_content = backpack_card.get("content") as VBoxContainer

	_inventory_list = ItemList.new()
	UIControlScaler.set_base_min_size(_inventory_list, Vector2(0, UIModeTheme.WORLD_INVENTORY_MIN_HEIGHT))
	_inventory_list.select_mode = ItemList.SELECT_SINGLE
	_inventory_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_font_size(_inventory_list, 11)
	backpack_content.add_child(_inventory_list)

	var quick_add_row = HBoxContainer.new()
	quick_add_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	backpack_content.add_child(quick_add_row)
	_item_picker = OptionButton.new()
	_item_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_font_size(_item_picker, 11)
	for definition in GameData.get_all_item_definitions():
		_item_picker.add_item(str(definition.get("name", "Item")))
	quick_add_row.add_child(_item_picker)
	quick_add_row.add_child(_make_action_button("Add Picked", _on_add_picked_item))

	var inv_row = HBoxContainer.new()
	inv_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	backpack_content.add_child(inv_row)
	_add_item_edit = LineEdit.new()
	_add_item_edit.placeholder_text = "Item name"
	_add_item_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_font_size(_add_item_edit, 11)
	inv_row.add_child(_add_item_edit)
	inv_row.add_child(_make_action_button("Add", _on_add_item))
	inv_row.add_child(_make_action_button("Equip", _on_equip_item))
	inv_row.add_child(_make_action_button("Use", _on_use_item))
	inv_row.add_child(_make_action_button("Remove", _on_remove_item))

	_item_feedback_label = _make_value_label("")
	_item_feedback_label.modulate = UIModeTheme.COLOR_INFO
	backpack_content.add_child(_item_feedback_label)

	var spells_card = UICardBuilder.create_card("Spells")
	var spells_panel = spells_card.get("panel") as PanelContainer
	_root_box.add_child(spells_panel)
	var spells_content = spells_card.get("content") as VBoxContainer

	_spells_container = VBoxContainer.new()
	_spells_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spells_content.add_child(_spells_container)

	var spell_row = HBoxContainer.new()
	spell_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spells_content.add_child(spell_row)
	_spell_picker = OptionButton.new()
	_spell_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_font_size(_spell_picker, 11)
	for spell_definition in GameData.get_all_spell_definitions():
		_spell_picker.add_item(str(spell_definition.get("name", "Spell")))
	spell_row.add_child(_spell_picker)
	spell_row.add_child(_make_action_button("Add Picked", _on_add_picked_spell))

	var spell_manual_row = HBoxContainer.new()
	spell_manual_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spells_content.add_child(spell_manual_row)
	_add_spell_edit = LineEdit.new()
	_add_spell_edit.placeholder_text = "Spell name"
	_add_spell_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_font_size(_add_spell_edit, 11)
	spell_manual_row.add_child(_add_spell_edit)
	spell_manual_row.add_child(_make_action_button("Add", _on_add_spell))

	var armor_card = UICardBuilder.create_card("Armor")
	var armor_panel = armor_card.get("panel") as PanelContainer
	_root_box.add_child(armor_panel)
	var armor_content = armor_card.get("content") as VBoxContainer

	_armor_container = VBoxContainer.new()
	_armor_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	armor_content.add_child(_armor_container)

	var spacer = Control.new()
	UIControlScaler.set_base_min_size(spacer, Vector2(0, 12))
	_root_box.add_child(spacer)

func _refresh_inventory() -> void:
	_inventory_list.clear()
	for item in _character.get("inventory", []):
		_inventory_list.add_item(ItemRules.get_item_display_name(item))

func _refresh_weapon() -> void:
	for child in _weapon_container.get_children():
		child.queue_free()
	var weapon = ItemRules.get_equipped_weapon(_character)
	var label = _make_value_label(ItemRules.get_item_display_name(weapon))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_container.add_child(label)
	if not weapon.is_empty():
		_weapon_container.add_child(_make_compact_button("Unequip", _on_unequip_weapon))
	UIControlScaler.apply_scale_recursive(_weapon_container, _ui_scale)

func _refresh_accessories() -> void:
	for child in _accessory_container.get_children():
		child.queue_free()
	var accessories = ItemRules.get_equipped_accessories(_character)
	if accessories.is_empty():
		var empty_label = _make_value_label("No accessories equipped.")
		empty_label.modulate = UIModeTheme.COLOR_INFO
		_accessory_container.add_child(empty_label)
		return
	for i in range(accessories.size()):
		var row = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_accessory_container.add_child(row)
		var label = _make_value_label(ItemRules.get_item_display_name(accessories[i]))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		row.add_child(_make_compact_button("Unequip", _on_unequip_accessory.bind(i)))
	UIControlScaler.apply_scale_recursive(_accessory_container, _ui_scale)

func _refresh_spells() -> void:
	for child in _spells_container.get_children():
		child.queue_free()

	var spells = _character.get("spells", [])
	if spells.is_empty():
		var label = _make_value_label("No spells prepared.")
		label.modulate = UIModeTheme.COLOR_INFO
		_spells_container.add_child(label)
		return

	for spell in spells:
		var row = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_spells_container.add_child(row)

		var name_label = _make_value_label(spell.get("name", "?"))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var uses_label = _make_value_label("x%d" % spell.get("uses_left", 0))
		UIControlScaler.set_base_min_size(uses_label, Vector2(28, 0))
		row.add_child(uses_label)

		var use_button = _make_compact_button("Use", _on_use_spell.bind(spell.get("name", "")))
		use_button.disabled = not GameData.spell_supports_timing(str(spell.get("name", "")), "non_combat")
		row.add_child(use_button)

	UIControlScaler.apply_scale_recursive(_spells_container, _ui_scale)

func _refresh_armor() -> void:
	for child in _armor_container.get_children():
		child.queue_free()

	var armor = ItemRules.get_equipped_armor(_character)
	for piece in GameData.get_armor_pieces():
		var name_key = piece["name"]
		var max_hp = piece.get("hp", 0)
		var armor_item = armor.get(name_key, {})
		var current_hp = int(armor_item.get("current_hp", 0))

		var row = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_armor_container.add_child(row)

		var item_name = str(armor_item.get("name", name_key if current_hp > 0 else "Empty"))
		var label = _make_value_label("%s: %s (%d/%d)" % [name_key, item_name, current_hp, max_hp])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if max_hp > 0:
			label.modulate = Color.RED if current_hp <= 0 else Color.WHITE
		row.add_child(label)

		if max_hp > 0:
			row.add_child(_make_adjust_button("-", _on_armor_minus.bind(name_key)))
			row.add_child(_make_adjust_button("+", _on_armor_plus.bind(name_key, max_hp)))
			if not armor_item.is_empty():
				row.add_child(_make_compact_button("Unequip", _on_unequip_armor.bind(name_key)))

	UIControlScaler.apply_scale_recursive(_armor_container, _ui_scale)

func _on_hp_minus_one() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "hp", -1, 0))

func _on_hp_minus_five() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "hp", -5, 0))

func _on_hp_plus_one() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "hp", 1, 0, _character.get("hp_max", 999)))

func _on_hp_plus_five() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "hp", 5, 0, _character.get("hp_max", 999)))

func _on_provisions_minus_one() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "provisions", -1, 0))

func _on_provisions_minus_five() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "provisions", -5, 0))

func _on_provisions_plus_one() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "provisions", 1, 0))

func _on_provisions_plus_five() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "provisions", 5, 0))

func _on_torches_minus_one() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "torches", -1, 0))

func _on_torches_minus_five() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "torches", -5, 0))

func _on_torches_plus_one() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "torches", 1, 0, GameData.get_starting_resources().get("max_torches", 10)))

func _on_torches_plus_five() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "torches", 5, 0, GameData.get_starting_resources().get("max_torches", 10)))

func _on_coins_minus_one() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "coins", -1, 0))

func _on_coins_minus_five() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "coins", -5, 0))

func _on_coins_plus_one() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "coins", 1, 0))

func _on_coins_plus_five() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_numeric_value(_character, "coins", 5, 0))

func _on_reputation_minus_one() -> void:
	if not _can_edit_character():
		return
	SessionStore.adjust_global_reputation(-1, "debug_character_panel")
	update_display()

func _on_reputation_minus_five() -> void:
	if not _can_edit_character():
		return
	SessionStore.adjust_global_reputation(-5, "debug_character_panel")
	update_display()

func _on_reputation_plus_one() -> void:
	if not _can_edit_character():
		return
	SessionStore.adjust_global_reputation(1, "debug_character_panel")
	update_display()

func _on_reputation_plus_five() -> void:
	if not _can_edit_character():
		return
	SessionStore.adjust_global_reputation(5, "debug_character_panel")
	update_display()

func _on_reputation_changed(_reputation: Dictionary) -> void:
	update_display()

func _on_add_item() -> void:
	if not _can_edit_character():
		return
	var text = _add_item_edit.text.strip_edges()
	if text == "":
		return
	_item_feedback_label.text = ""
	_apply_character_update(CharacterRules.add_inventory_item(_character, text, int(GameData.get_starting_resources().get("max_items_in_backpack", 10))))
	_add_item_edit.text = ""

func _on_add_picked_item() -> void:
	if not _can_edit_character():
		return
	var definitions = GameData.get_all_item_definitions()
	if _item_picker.selected < 0 or _item_picker.selected >= definitions.size():
		return
	_item_feedback_label.text = ""
	_apply_character_update(ItemRules.add_definition_to_inventory(_character, str(definitions[_item_picker.selected].get("id", ""))))

func _on_remove_item() -> void:
	if not _can_edit_character():
		return
	var selected = _inventory_list.get_selected_items()
	if selected.is_empty():
		return
	_item_feedback_label.text = ""
	_apply_character_update(CharacterRules.remove_inventory_index(_character, selected[0]))

func _on_equip_item() -> void:
	if not _can_edit_character():
		return
	var selected = _inventory_list.get_selected_items()
	if selected.is_empty():
		return
	_item_feedback_label.text = ""
	_apply_character_update(ItemRules.equip_inventory_index(_character, selected[0]))

func _on_use_item() -> void:
	if not _can_edit_character():
		return
	var selected = _inventory_list.get_selected_items()
	if selected.is_empty():
		return
	var result = ItemRules.use_inventory_item_out_of_combat(_character, selected[0])
	_item_feedback_label.text = str(result.get("message", ""))
	_apply_character_update(result.get("character", _character))

func _on_add_spell() -> void:
	if not _can_edit_character():
		return
	var text = _add_spell_edit.text.strip_edges()
	if text == "":
		return
	_apply_character_update(CharacterRules.add_spell(_character, text, 1))
	_add_spell_edit.text = ""

func _on_add_picked_spell() -> void:
	if not _can_edit_character():
		return
	var spells = GameData.get_all_spell_definitions()
	if _spell_picker.selected < 0 or _spell_picker.selected >= spells.size():
		return
	_apply_character_update(CharacterRules.add_spell(_character, str(spells[_spell_picker.selected].get("name", "")), 1))

func _on_use_spell(spell_name: String) -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.use_spell_out_of_combat(_character, spell_name))

func _on_unequip_weapon() -> void:
	if not _can_edit_character():
		return
	_apply_character_update(ItemRules.unequip_weapon(_character))

func _on_unequip_accessory(index: int) -> void:
	if not _can_edit_character():
		return
	_apply_character_update(ItemRules.unequip_accessory_index(_character, index))

func _on_unequip_armor(piece_name: String) -> void:
	if not _can_edit_character():
		return
	_apply_character_update(ItemRules.unequip_armor_slot(_character, piece_name))

func _on_armor_minus(piece_name: String) -> void:
	if not _can_edit_character():
		return
	var max_hp = 0
	for piece in GameData.get_armor_pieces():
		if piece.get("name", "") == piece_name:
			max_hp = int(piece.get("hp", 0))
			break
	_apply_character_update(CharacterRules.change_armor_value(_character, piece_name, -1, max_hp))

func _on_armor_plus(piece_name: String, max_hp: int) -> void:
	if not _can_edit_character():
		return
	_apply_character_update(CharacterRules.change_armor_value(_character, piece_name, 1, max_hp))

func _emit_and_refresh() -> void:
	update_display()
	character_updated.emit(_character)

func _apply_character_update(updated_character: Dictionary) -> void:
	_character = ItemRules.normalize_character_state(updated_character)
	_emit_and_refresh()

func _make_value_label(text: String) -> Label:
	var label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(label, 12)
	return label

func _make_adjust_button(label_text: String, callback: Callable) -> Button:
	var button = Button.new()
	button.text = label_text
	button.focus_mode = Control.FOCUS_NONE
	var min_width = 28 if label_text.length() <= 1 else 40
	UIControlScaler.set_base_min_size(button, Vector2(min_width, 24))
	UIControlScaler.set_base_font_size(button, 12)
	button.pressed.connect(callback)
	return button

func _make_action_button(label_text: String, callback: Callable) -> Button:
	var button = Button.new()
	button.text = label_text
	button.focus_mode = Control.FOCUS_NONE
	UIControlScaler.set_base_min_size(button, Vector2(64, UIModeTheme.BUTTON_HEIGHT_COMPACT))
	UIControlScaler.set_base_font_size(button, 11)
	button.pressed.connect(callback)
	return button

func _make_compact_button(label_text: String, callback: Callable) -> Button:
	var button = Button.new()
	button.text = label_text
	button.focus_mode = Control.FOCUS_NONE
	UIControlScaler.set_base_min_size(button, Vector2(54, 22))
	UIControlScaler.set_base_font_size(button, 11)
	button.pressed.connect(callback)
	return button

func _make_simple_stat_row(text: String, minus_one: Callable, plus_one: Callable) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label = _make_value_label(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(_make_adjust_button("-1", minus_one))
	row.add_child(_make_adjust_button("+1", plus_one))
	return row

func _make_adjustable_stat_row(text: String, minus_one: Callable, plus_one: Callable, minus_five: Callable, plus_five: Callable) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label = _make_value_label(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(_make_adjust_button("-5", minus_five))
	row.add_child(_make_adjust_button("-1", minus_one))
	row.add_child(_make_adjust_button("+1", plus_one))
	row.add_child(_make_adjust_button("+5", plus_five))
	return row

func set_ability_text(text: String) -> void:
	if _ability_label:
		_ability_label.text = text
		_ability_label.visible = text.strip_edges() != ""

func _can_edit_character() -> bool:
	return SessionStore.get_mode() != "COMBAT"
