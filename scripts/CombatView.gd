extends PanelContainer
## CombatView - focused combat layout with target details and a unified action deck.

signal attack_requested(target_id: String)
signal spell_requested(spell_name: String, target_id: String)
signal item_requested(item_index: int)
signal escape_requested()

const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")
const UICardBuilder = preload("res://scripts/core/UICardBuilder.gd")
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")
const ItemRules = preload("res://scripts/core/ItemRules.gd")
const CombatRules = preload("res://scripts/core/CombatRulesV2.gd")

const ACTION_MODE_ATTACK := "attack"
const ACTION_MODE_SPELLS := "spells"
const ACTION_MODE_ITEMS := "items"
const LOG_PREVIEW_COUNT := 8

var _ui_scale: float = 1.0
var _selected_target_id: String = ""
var _action_mode: String = ACTION_MODE_ATTACK
var _current_enemies: Array = []

var _title_label: Label
var _subtitle_label: Label
var _sigil_notice_panel: PanelContainer
var _sigil_notice_label: RichTextLabel
var _player_summary: RichTextLabel
var _enemy_list: VBoxContainer
var _target_summary: RichTextLabel
var _spell_row: VBoxContainer
var _item_row: VBoxContainer
var _log_view: RichTextLabel
var _attack_btn: Button
var _escape_btn: Button
var _spell_panel: PanelContainer
var _item_panel: PanelContainer
var _attack_panel: PanelContainer
var _attack_mode_btn: Button
var _spells_mode_btn: Button
var _items_mode_btn: Button
var _action_hint_label: Label

func _ready() -> void:
	_build_ui()
	set_ui_scale(GameData.get_ui_scale())

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	UIControlScaler.apply_scale_recursive(self, _ui_scale)

func show_combat(combat_state: Dictionary) -> void:
	var player = combat_state.get("player_side", {}).get("character_snapshot", {})
	var enemies = combat_state.get("enemy_side", {}).get("monsters", [])
	var context = combat_state.get("context", {})
	var can_escape = bool(combat_state.get("combat_flags", {}).get("can_escape", true))
	var temporary_effects: Array = combat_state.get("player_side", {}).get("temporary_effects", [])

	_current_enemies = enemies.duplicate(true)
	_title_label.text = str(context.get("event_name", "Combat"))
	_subtitle_label.text = "%s  |  Round %d  |  Initiative: %s" % [
		str(context.get("terrain", "Encounter")).capitalize(),
		int(combat_state.get("round", 1)),
		str(combat_state.get("initiative", "enemy")).capitalize()
	]
	if _sigil_notice_panel and _sigil_notice_label:
		var sigil_notice = str(context.get("sigil_notice", "")).strip_edges()
		var sigil_notice_title = str(context.get("sigil_notice_title", "Sigil")).strip_edges()
		_sigil_notice_panel.visible = sigil_notice != ""
		_sigil_notice_label.text = "%s\n\n%s" % [sigil_notice_title, sigil_notice] if sigil_notice != "" else ""

	_player_summary.text = _build_player_summary(player, CombatRules.combat_requires_torch_hand(combat_state), temporary_effects)
	_rebuild_enemy_list(_current_enemies)
	_rebuild_spell_buttons(player)
	_rebuild_item_buttons(player)
	_rebuild_target_details()
	_rebuild_log(combat_state.get("log", []))
	_attack_btn.disabled = (_selected_target_id == "")
	_escape_btn.disabled = not can_escape
	_ensure_valid_action_mode()
	_refresh_action_mode_ui()

func _build_player_summary(player: Dictionary, requires_torch_hand: bool, temporary_effects: Array = []) -> String:
	var lines: Array[String] = []
	lines.append("Adventurer")
	lines.append("")
	lines.append("HP: %d / %d" % [int(player.get("hp", 0)), int(player.get("hp_max", 0))])
	lines.append("Torches: %d" % int(player.get("torches", 0)))
	lines.append("Provisions: %d" % int(player.get("provisions", 0)))
	lines.append("Coins: %d" % int(player.get("coins", 0)))
	lines.append("Reputation: %d" % int(SessionStore.get_reputation_state().get("global", 0)))
	lines.append("")
	lines.append("Weapon: %s" % _get_weapon_name(player, requires_torch_hand, temporary_effects))
	return "\n".join(lines)

func _rebuild_enemy_list(enemies: Array) -> void:
	for child in _enemy_list.get_children():
		child.queue_free()

	var previous_target = _selected_target_id
	_selected_target_id = ""
	var first_alive_button: Button = null
	var first_alive_target_id := ""
	for enemy in enemies:
		var alive = int(enemy.get("hp", 0)) > 0
		var target_id = str(enemy.get("id", ""))
		var traits_text = _format_enemy_traits(enemy)
		var button = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.disabled = not alive
		button.text = "%s  |  HP %d/%d  |  DMG %s%s" % [
			str(enemy.get("name", "Monster")),
			int(enemy.get("hp", 0)),
			int(enemy.get("hp_max", 0)),
			str(enemy.get("damage", 0)),
			"" if traits_text == "" else "  |  %s" % traits_text
		]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.set_meta("target_id", target_id)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIControlScaler.set_base_min_size(button, Vector2(0, 40))
		UIControlScaler.set_base_font_size(button, 11)
		button.pressed.connect(_on_enemy_selected.bind(target_id))
		_enemy_list.add_child(button)
		if alive and first_alive_button == null:
			first_alive_button = button
			first_alive_target_id = target_id
		if alive and target_id == previous_target:
			_selected_target_id = target_id
			button.button_pressed = true
	if _selected_target_id == "" and first_alive_button != null:
		_selected_target_id = first_alive_target_id
		first_alive_button.button_pressed = true
	if _selected_target_id == "":
		var empty_label = Label.new()
		empty_label.text = "No living enemies remain."
		empty_label.modulate = UIModeTheme.COLOR_INFO
		UIControlScaler.set_base_font_size(empty_label, 11)
		_enemy_list.add_child(empty_label)
	UIControlScaler.apply_scale_recursive(_enemy_list, _ui_scale)

func _rebuild_target_details() -> void:
	var enemy = _get_selected_enemy()
	if enemy.is_empty():
		_target_summary.text = "Select a living enemy to inspect it.\n\nTraits, statuses, and current danger will appear here."
		return
	var lines: Array[String] = []
	lines.append(str(enemy.get("name", "Monster")))
	lines.append("")
	lines.append("HP: %d / %d" % [int(enemy.get("hp", 0)), int(enemy.get("hp_max", 0))])
	lines.append("Damage: %s" % str(enemy.get("damage", 0)))
	var traits_text = _format_enemy_traits(enemy)
	lines.append("Traits: %s" % ("None" if traits_text == "" else traits_text))
	var status_text = _format_enemy_statuses(enemy)
	lines.append("Statuses: %s" % ("None" if status_text == "" else status_text))
	lines.append("")
	lines.append(_build_enemy_danger_hint(enemy))
	_target_summary.text = "\n".join(lines)

func _rebuild_spell_buttons(player: Dictionary) -> void:
	for child in _spell_row.get_children():
		child.queue_free()

	var has_spells = false
	for spell in player.get("spells", []):
		if int(spell.get("uses_left", 0)) <= 0:
			continue
		if not GameData.spell_supports_timing(str(spell.get("name", "")), "combat"):
			continue
		has_spells = true
		var button = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.text = "%s  |  %d use%s" % [
			str(spell.get("name", "")),
			int(spell.get("uses_left", 0)),
			"" if int(spell.get("uses_left", 0)) == 1 else "s"
		]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UIControlScaler.set_base_min_size(button, Vector2(0, 34))
		UIControlScaler.set_base_font_size(button, 10)
		var spell_name = str(spell.get("name", ""))
		button.pressed.connect(_on_spell_button_pressed.bind(spell_name))
		_spell_row.add_child(button)
	UIControlScaler.apply_scale_recursive(_spell_row, _ui_scale)
	if _spell_panel:
		_spell_panel.visible = has_spells
	if _spells_mode_btn:
		_spells_mode_btn.disabled = not has_spells

func _rebuild_item_buttons(player: Dictionary) -> void:
	for child in _item_row.get_children():
		child.queue_free()

	var backpack: Array = ItemRules.normalize_character_state(player).get("inventory", [])
	var has_items = false
	for i in range(backpack.size()):
		var item = backpack[i]
		if "combat" not in item.get("usable_in", []):
			continue
		has_items = true
		var button = Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.text = str(item.get("name", "Item"))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UIControlScaler.set_base_min_size(button, Vector2(0, 34))
		UIControlScaler.set_base_font_size(button, 10)
		button.pressed.connect(_on_item_button_pressed.bind(i))
		_item_row.add_child(button)
	UIControlScaler.apply_scale_recursive(_item_row, _ui_scale)
	if _item_panel:
		_item_panel.visible = has_items
	if _items_mode_btn:
		_items_mode_btn.disabled = not has_items

func _rebuild_log(entries: Array) -> void:
	var lines: Array[String] = []
	var start_index = maxi(0, entries.size() - LOG_PREVIEW_COUNT)
	for i in range(start_index, entries.size()):
		lines.append("- %s" % str(entries[i].get("text", "")))
	if lines.is_empty():
		lines.append("- Combat begins.")
	elif entries.size() > LOG_PREVIEW_COUNT:
		lines.insert(0, "... earlier actions omitted ...")
	_log_view.text = "\n".join(lines)

func _on_enemy_selected(target_id: String) -> void:
	_selected_target_id = target_id
	for child in _enemy_list.get_children():
		if child is Button:
			child.button_pressed = (str(child.get_meta("target_id", "")) == target_id)
	_attack_btn.disabled = (_selected_target_id == "")
	_rebuild_target_details()
	_refresh_attack_hint()

func _on_spell_button_pressed(spell_name: String) -> void:
	spell_requested.emit(spell_name, _selected_target_id)

func _on_item_button_pressed(item_index: int) -> void:
	item_requested.emit(item_index)

func _set_action_mode(mode: String) -> void:
	_action_mode = mode
	_refresh_action_mode_ui()

func _ensure_valid_action_mode() -> void:
	if _action_mode == ACTION_MODE_SPELLS and _spell_panel and not _spell_panel.visible:
		_action_mode = ACTION_MODE_ATTACK
	if _action_mode == ACTION_MODE_ITEMS and _item_panel and not _item_panel.visible:
		_action_mode = ACTION_MODE_ATTACK

func _refresh_action_mode_ui() -> void:
	if _attack_panel:
		_attack_panel.visible = _action_mode == ACTION_MODE_ATTACK
	if _spell_panel:
		_spell_panel.visible = _action_mode == ACTION_MODE_SPELLS and not _spells_mode_btn.disabled
	if _item_panel:
		_item_panel.visible = _action_mode == ACTION_MODE_ITEMS and not _items_mode_btn.disabled
	if _attack_mode_btn:
		_style_mode_button(_attack_mode_btn, _action_mode == ACTION_MODE_ATTACK)
	if _spells_mode_btn:
		_style_mode_button(_spells_mode_btn, _action_mode == ACTION_MODE_SPELLS)
	if _items_mode_btn:
		_style_mode_button(_items_mode_btn, _action_mode == ACTION_MODE_ITEMS)
	_refresh_attack_hint()

func _refresh_attack_hint() -> void:
	if _action_hint_label == null:
		return
	var enemy = _get_selected_enemy()
	if enemy.is_empty():
		_action_hint_label.text = "Choose a target to act."
		return
	match _action_mode:
		ACTION_MODE_ATTACK:
			_action_hint_label.text = "Attack %s with your equipped weapon." % str(enemy.get("name", "the target"))
		ACTION_MODE_SPELLS:
			_action_hint_label.text = "Cast a combat spell against %s." % str(enemy.get("name", "the target"))
		ACTION_MODE_ITEMS:
			_action_hint_label.text = "Use a combat item while %s is selected." % str(enemy.get("name", "the target"))

func _style_mode_button(button: Button, active: bool) -> void:
	button.add_theme_color_override("font_color", UIModeTheme.COLOR_ACTION if active else Color.WHITE)
	button.add_theme_color_override("font_hover_color", UIModeTheme.COLOR_ACTION_TINT)
	button.modulate = Color(1, 1, 1, 1.0 if active else 0.82)

func _get_selected_enemy() -> Dictionary:
	for enemy in _current_enemies:
		if str(enemy.get("id", "")) == _selected_target_id and int(enemy.get("hp", 0)) > 0:
			return enemy.duplicate(true)
	return {}

func _format_enemy_traits(enemy: Dictionary) -> String:
	var traits: Array = enemy.get("traits", []).duplicate(true)
	return ", ".join(traits)

func _format_enemy_statuses(enemy: Dictionary) -> String:
	var parts: Array[String] = []
	for status in enemy.get("statuses", []):
		var status_type = str(status.get("type", "")).replace("_", " ")
		var turns = int(status.get("turns", 0))
		if turns > 0:
			parts.append("%s (%d)" % [status_type.capitalize(), turns])
		elif status_type != "":
			parts.append(status_type.capitalize())
	return ", ".join(parts)

func _build_enemy_danger_hint(enemy: Dictionary) -> String:
	var traits: Array = enemy.get("traits", []).duplicate(true)
	if traits.has("Explosive"):
		return "Caution: this creature may explode if its attack roll turns against it."
	if traits.has("Deathtouch") or traits.has("Paralyze"):
		return "Caution: this enemy can create very punishing next-turn states."
	if traits.has("Horde") or traits.has("Necromancy"):
		return "Caution: this enemy can escalate the room by summoning reinforcements."
	if traits.has("Regeneration"):
		return "Caution: long fights favor this enemy."
	return "Watch its traits and statuses before committing to a long exchange."

func _build_ui() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", UIModeTheme.OUTER_MARGIN)
	margin.add_theme_constant_override("margin_right", UIModeTheme.OUTER_MARGIN)
	margin.add_theme_constant_override("margin_top", UIModeTheme.OUTER_MARGIN)
	margin.add_theme_constant_override("margin_bottom", UIModeTheme.OUTER_MARGIN)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(margin)

	var root = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	_title_label = Label.new()
	_title_label.modulate = UIModeTheme.COLOR_COMBAT
	UIControlScaler.set_base_font_size(_title_label, UIModeTheme.FONT_SIZE_TITLE)
	root.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.modulate = UIModeTheme.COLOR_COMBAT_SUBTITLE
	UIControlScaler.set_base_font_size(_subtitle_label, UIModeTheme.FONT_SIZE_SUBTITLE)
	root.add_child(_subtitle_label)

	var sigil_card = UICardBuilder.create_card("Sigil Notice", {
		"min_size": Vector2(0, 92),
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

	var content = HBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	root.add_child(content)

	var player_card = UICardBuilder.create_card("Adventurer", {
		"min_size": Vector2(220, 0),
		"stretch_ratio": 0.9
	})
	content.add_child(player_card.get("panel") as PanelContainer)

	_player_summary = RichTextLabel.new()
	_player_summary.fit_content = true
	_player_summary.scroll_active = false
	_player_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_player_summary, 12)
	(player_card.get("content") as VBoxContainer).add_child(_player_summary)

	var center_column = VBoxContainer.new()
	center_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_column.size_flags_stretch_ratio = 1.35
	center_column.add_theme_constant_override("separation", 10)
	content.add_child(center_column)

	var enemy_card = UICardBuilder.create_card("Enemies", {
		"scroll_content": true,
		"min_size": Vector2(0, 220),
		"stretch_ratio": 1.0
	})
	center_column.add_child(enemy_card.get("panel") as PanelContainer)
	_enemy_list = enemy_card.get("content") as VBoxContainer

	var action_card = UICardBuilder.create_card("Combat Actions", {
		"min_size": Vector2(0, 220),
		"stretch_ratio": 0.9
	})
	center_column.add_child(action_card.get("panel") as PanelContainer)
	var action_content = action_card.get("content") as VBoxContainer
	action_content.add_theme_constant_override("separation", 8)

	_action_hint_label = Label.new()
	_action_hint_label.modulate = UIModeTheme.COLOR_HINT
	_action_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_action_hint_label, 11)
	action_content.add_child(_action_hint_label)

	var mode_row = HBoxContainer.new()
	mode_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_theme_constant_override("separation", 8)
	action_content.add_child(mode_row)

	_attack_mode_btn = _build_mode_button("Attack", ACTION_MODE_ATTACK)
	mode_row.add_child(_attack_mode_btn)
	_spells_mode_btn = _build_mode_button("Spells", ACTION_MODE_SPELLS)
	mode_row.add_child(_spells_mode_btn)
	_items_mode_btn = _build_mode_button("Items", ACTION_MODE_ITEMS)
	mode_row.add_child(_items_mode_btn)

	var mode_spacer = Control.new()
	mode_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(mode_spacer)

	_escape_btn = Button.new()
	_escape_btn.text = "Escape"
	_escape_btn.focus_mode = Control.FOCUS_NONE
	UIControlScaler.set_base_min_size(_escape_btn, Vector2(110, 32))
	UIControlScaler.set_base_font_size(_escape_btn, 12)
	_escape_btn.pressed.connect(_on_escape_button_pressed)
	mode_row.add_child(_escape_btn)

	var attack_card = UICardBuilder.create_card("Strike", {
		"min_size": Vector2(0, 0)
	})
	_attack_panel = attack_card.get("panel") as PanelContainer
	action_content.add_child(_attack_panel)
	var attack_content = attack_card.get("content") as VBoxContainer
	var attack_hint = Label.new()
	attack_hint.text = "Attack the selected target with your current weapon."
	attack_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(attack_hint, 11)
	attack_content.add_child(attack_hint)
	_attack_btn = Button.new()
	_attack_btn.text = "Strike Selected Target"
	_attack_btn.focus_mode = Control.FOCUS_NONE
	_attack_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_min_size(_attack_btn, Vector2(0, 36))
	UIControlScaler.set_base_font_size(_attack_btn, 12)
	_attack_btn.pressed.connect(_on_attack_button_pressed)
	attack_content.add_child(_attack_btn)

	var spell_card = UICardBuilder.create_card("Spells", {
		"scroll_content": true,
		"min_size": Vector2(0, 140)
	})
	_spell_panel = spell_card.get("panel") as PanelContainer
	_spell_panel.visible = false
	action_content.add_child(_spell_panel)
	_spell_row = spell_card.get("content") as VBoxContainer
	_spell_row.add_theme_constant_override("separation", 6)

	var item_card = UICardBuilder.create_card("Items", {
		"scroll_content": true,
		"min_size": Vector2(0, 140)
	})
	_item_panel = item_card.get("panel") as PanelContainer
	_item_panel.visible = false
	action_content.add_child(_item_panel)
	_item_row = item_card.get("content") as VBoxContainer
	_item_row.add_theme_constant_override("separation", 6)

	var right_column = VBoxContainer.new()
	right_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_column.size_flags_stretch_ratio = 0.95
	right_column.add_theme_constant_override("separation", 10)
	UIControlScaler.set_base_min_size(right_column, Vector2(290, 0))
	content.add_child(right_column)

	var target_card = UICardBuilder.create_card("Target Details", {
		"min_size": Vector2(290, 200),
		"stretch_ratio": 0.9
	})
	right_column.add_child(target_card.get("panel") as PanelContainer)
	_target_summary = RichTextLabel.new()
	_target_summary.fit_content = true
	_target_summary.scroll_active = false
	_target_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_target_summary, 11)
	(target_card.get("content") as VBoxContainer).add_child(_target_summary)

	var log_card = UICardBuilder.create_card("Recent Log", {
		"scroll_content": true,
		"min_size": Vector2(290, 180),
		"stretch_ratio": 1.0
	})
	right_column.add_child(log_card.get("panel") as PanelContainer)
	_log_view = RichTextLabel.new()
	_log_view.fit_content = true
	_log_view.scroll_active = false
	_log_view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_log_view, 11)
	(log_card.get("content") as VBoxContainer).add_child(_log_view)

func _build_mode_button(label_text: String, mode: String) -> Button:
	var button = Button.new()
	button.text = label_text
	button.focus_mode = Control.FOCUS_NONE
	UIControlScaler.set_base_min_size(button, Vector2(92, 30))
	UIControlScaler.set_base_font_size(button, 11)
	button.pressed.connect(_set_action_mode.bind(mode))
	return button

func _get_weapon_name(player: Dictionary, requires_torch_hand: bool, temporary_effects: Array = []) -> String:
	return ItemRules.get_attack_weapon_label(player, requires_torch_hand, temporary_effects)

func _on_attack_button_pressed() -> void:
	var target_id = _selected_target_id
	if target_id == "":
		for enemy in _current_enemies:
			if int(enemy.get("hp", 0)) <= 0:
				continue
			target_id = str(enemy.get("id", ""))
			break
	if target_id == "":
		return
	if target_id != _selected_target_id:
		_on_enemy_selected(target_id)
	attack_requested.emit(target_id)

func _on_escape_button_pressed() -> void:
	escape_requested.emit()
