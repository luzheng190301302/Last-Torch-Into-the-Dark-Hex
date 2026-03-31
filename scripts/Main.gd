extends Node2D
## Main - root scene controller.

const CharacterRules = preload("res://scripts/core/CharacterRules.gd")
const CombatRules = preload("res://scripts/core/CombatRulesV2.gd")
const CombatStateService = preload("res://scripts/core/CombatStateService.gd")
const CityRules = preload("res://scripts/core/CityRules.gd")
const TravelEventRules = preload("res://scripts/core/TravelEventRules.gd")
const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")
const DialogFactory = preload("res://scripts/core/DialogFactory.gd")
const DungeonStateService = preload("res://scripts/core/DungeonStateService.gd")
const DungeonRules = preload("res://scripts/core/DungeonRules.gd")
const ItemRules = preload("res://scripts/core/ItemRules.gd")
const NPCService = preload("res://scripts/core/NPCService.gd")
const DialogueRules = preload("res://scripts/core/DialogueRules.gd")
const WorldGoalRules = preload("res://scripts/core/WorldGoalRules.gd")
const WorldIntelRules = preload("res://scripts/core/WorldIntelRules.gd")
const SigilTrailRules = preload("res://scripts/core/SigilTrailRules.gd")
const ModeController = preload("res://scripts/core/ModeController.gd")
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")

const UI_SCALE_OPTIONS := [
	{"label": "50%", "value": 1.5},
	{"label": "75%", "value": 2.25},
	{"label": "100%", "value": 3.0},
	{"label": "150%", "value": 4.5},
	{"label": "200%", "value": 6.0}
]

const BASE_VIEWPORT_SIZE := Vector2(1920, 1080)

var _hex_map: Node2D
var _left_tabs: TabContainer
var _character_panel: ScrollContainer
var _journal_panel: ScrollContainer
var _cell_detail_panel: PanelContainer
var _event_dialog: AcceptDialog
var _npc_dialog: Window
var _new_char_dialog: Window
var _climate_btn: OptionButton
var _ui_scale_btn: OptionButton
var _status_label: Label
var _ui_root: Control
var _top_bar: PanelContainer
var _main_split: HSplitContainer
var _content_split: HSplitContainer
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _center_mode_host: PanelContainer
var _dungeon_view: PanelContainer
var _combat_view: PanelContainer

var _character: Dictionary = {}
var _climate: String = "hot"
var _ui_scale_setting: float = 3.0
var _ui_scale: float = 3.0
var _pending_grave_dungeon_id := ""
var _pending_grave_entry_status := ""
var _pending_rift_portal_result: Dictionary = {}
var _pending_rift_portal_coord: Vector2i = Vector2i(-999, -999)

func _ready() -> void:
	_build_scene_tree()
	_connect_signals()
	_apply_ui_scale(3.0)
	_apply_mode_ui(SessionStore.get_mode())
	_check_startup()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED:
		_refresh_ui_scale()
		_update_sidebar_split_offsets()

func _build_scene_tree() -> void:
	var bg = ColorRect.new()
	bg.color = Color("#0D0D1A")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.z_index = -10
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var HexMapScript = load("res://scripts/HexMap.gd")
	_hex_map = Node2D.new()
	_hex_map.set_script(HexMapScript)
	_hex_map.name = "HexMap"
	add_child(_hex_map)

	var ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(_ui_root)

	_build_top_bar(_ui_root)
	_build_sidebars(_ui_root)
	_build_dialogs(_ui_root)

func _build_top_bar(parent: Control) -> void:
	_top_bar = PanelContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	UIControlScaler.set_base_min_size(_top_bar, Vector2(0, UIModeTheme.TOP_BAR_HEIGHT))
	parent.add_child(_top_bar)

	var top_vbox = VBoxContainer.new()
	top_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_bar.add_child(top_vbox)

	var top_row = HBoxContainer.new()
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_vbox.add_child(top_row)

	var title = Label.new()
	title.text = "NoteQuest Hex Map"
	UIControlScaler.set_base_font_size(title, 15)
	title.modulate = Color("#FFD700")
	top_row.add_child(title)

	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	var climate_label = Label.new()
	climate_label.text = "Climate:"
	UIControlScaler.set_base_font_size(climate_label, 12)
	top_row.add_child(climate_label)

	_climate_btn = OptionButton.new()
	_climate_btn.add_item("Hot")
	_climate_btn.add_item("Cold")
	UIControlScaler.set_base_font_size(_climate_btn, 12)
	UIControlScaler.set_base_min_size(_climate_btn, Vector2(78, 30))
	_climate_btn.item_selected.connect(_on_climate_changed)
	top_row.add_child(_climate_btn)

	var scale_label = Label.new()
	scale_label.text = "UI Scale:"
	UIControlScaler.set_base_font_size(scale_label, 12)
	top_row.add_child(scale_label)

	_ui_scale_btn = OptionButton.new()
	for option in UI_SCALE_OPTIONS:
		_ui_scale_btn.add_item(option["label"])
	UIControlScaler.set_base_font_size(_ui_scale_btn, 12)
	UIControlScaler.set_base_min_size(_ui_scale_btn, Vector2(88, 30))
	_ui_scale_btn.item_selected.connect(_on_ui_scale_changed)
	top_row.add_child(_ui_scale_btn)

	_add_top_btn(top_row, "Home", _on_go_home)
	_add_top_btn(top_row, "New Game", _on_new_game)
	_add_top_btn(top_row, "Save", _on_save)
	_add_top_btn(top_row, "Load", _on_load)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.modulate = Color("#AAAAFF")
	UIControlScaler.set_base_font_size(_status_label, 11)
	top_vbox.add_child(_status_label)

func _add_top_btn(parent: Control, text: String, callback: Callable) -> void:
	var button = Button.new()
	button.text = text
	UIControlScaler.set_base_min_size(button, Vector2(88, 30))
	UIControlScaler.set_base_font_size(button, 11)
	button.pressed.connect(callback)
	parent.add_child(button)

func _build_sidebars(parent: Control) -> void:
	_main_split = HSplitContainer.new()
	_main_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_split.offset_top = UIModeTheme.TOP_BAR_HEIGHT
	_main_split.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(_main_split)

	_left_panel = _make_sidebar_panel(UIModeTheme.WORLD_LEFT_PANEL_WIDTH)
	_main_split.add_child(_left_panel)

	_left_tabs = TabContainer.new()
	_left_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_tabs.mouse_filter = Control.MOUSE_FILTER_STOP
	_left_tabs.custom_minimum_size = Vector2.ZERO

	var CharacterPanelScript = load("res://scripts/CharacterPanel.gd")
	_character_panel = ScrollContainer.new()
	_character_panel.set_script(CharacterPanelScript)
	_character_panel.name = "CharacterPanel"
	_character_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_character_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_character_panel.custom_minimum_size = Vector2.ZERO
	_left_tabs.add_child(_character_panel)
	_left_tabs.set_tab_title(_left_tabs.get_tab_count() - 1, "Character")

	var JournalPanelScript = load("res://scripts/JournalPanel.gd")
	_journal_panel = ScrollContainer.new()
	_journal_panel.set_script(JournalPanelScript)
	_journal_panel.name = "JournalPanel"
	_journal_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_journal_panel.custom_minimum_size = Vector2.ZERO
	_left_tabs.add_child(_journal_panel)
	_left_tabs.set_tab_title(_left_tabs.get_tab_count() - 1, "Journal")

	_wrap_sidebar_content(_left_panel, _left_tabs)

	_content_split = HSplitContainer.new()
	_content_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_split.mouse_filter = Control.MOUSE_FILTER_PASS
	_main_split.add_child(_content_split)

	var center_filler = Control.new()
	center_filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_split.add_child(center_filler)

	_build_mode_views(center_filler)

	_right_panel = _make_sidebar_panel(UIModeTheme.WORLD_RIGHT_PANEL_WIDTH)
	_content_split.add_child(_right_panel)

	var CellDetailScript = load("res://scripts/CellDetailPanel.gd")
	_cell_detail_panel = PanelContainer.new()
	_cell_detail_panel.set_script(CellDetailScript)
	_cell_detail_panel.name = "CellDetailPanel"
	_cell_detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cell_detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wrap_sidebar_content(_right_panel, _cell_detail_panel)

func _make_sidebar_panel(base_width: int) -> PanelContainer:
	var panel = PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_min_size(panel, Vector2(base_width, 0))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel

func _wrap_sidebar_content(panel: PanelContainer, content: Control) -> void:
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(margin)

	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(content)

func _build_mode_views(parent: Control) -> void:
	_center_mode_host = PanelContainer.new()
	_center_mode_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_mode_host.mouse_filter = Control.MOUSE_FILTER_STOP
	_center_mode_host.visible = false
	parent.add_child(_center_mode_host)

	var host_margin = MarginContainer.new()
	host_margin.add_theme_constant_override("margin_left", UIModeTheme.CENTER_HOST_MARGIN)
	host_margin.add_theme_constant_override("margin_right", UIModeTheme.CENTER_HOST_MARGIN)
	host_margin.add_theme_constant_override("margin_top", UIModeTheme.CENTER_HOST_MARGIN)
	host_margin.add_theme_constant_override("margin_bottom", UIModeTheme.CENTER_HOST_MARGIN)
	host_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_mode_host.add_child(host_margin)

	var stack = Control.new()
	stack.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host_margin.add_child(stack)

	var DungeonViewScript = load("res://scripts/DungeonView.gd")
	_dungeon_view = PanelContainer.new()
	_dungeon_view.set_script(DungeonViewScript)
	_dungeon_view.name = "DungeonView"
	_dungeon_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dungeon_view.visible = false
	stack.add_child(_dungeon_view)

	var CombatViewScript = load("res://scripts/CombatView.gd")
	_combat_view = PanelContainer.new()
	_combat_view.set_script(CombatViewScript)
	_combat_view.name = "CombatView"
	_combat_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_combat_view.visible = false
	stack.add_child(_combat_view)

func _build_dialogs(parent: Control) -> void:
	var EventDialogScript = load("res://scripts/EventDialog.gd")
	_event_dialog = AcceptDialog.new()
	_event_dialog.set_script(EventDialogScript)
	_event_dialog.name = "EventDialog"
	parent.add_child(_event_dialog)

	var NPCDialogScript = load("res://scripts/NPCDialog.gd")
	_npc_dialog = Window.new()
	_npc_dialog.set_script(NPCDialogScript)
	_npc_dialog.name = "NPCDialog"
	parent.add_child(_npc_dialog)

	var NewCharScript = load("res://scripts/NewCharacterDialog.gd")
	_new_char_dialog = Window.new()
	_new_char_dialog.set_script(NewCharScript)
	_new_char_dialog.name = "NewCharacterDialog"
	parent.add_child(_new_char_dialog)

func _connect_signals() -> void:
	_hex_map.hex_selected.connect(_on_hex_selected)
	_hex_map.hex_revealed.connect(_on_hex_revealed)
	_hex_map.character_moved.connect(_on_character_moved)

	_cell_detail_panel.move_requested.connect(_on_move_requested)
	_cell_detail_panel.hex_metadata_changed.connect(_on_hex_metadata_changed)
	_cell_detail_panel.enter_dungeon_requested.connect(_on_enter_dungeon_requested)
	_cell_detail_panel.dungeon_query_requested.connect(_on_dungeon_query_requested)
	_cell_detail_panel.city_action_requested.connect(_on_city_action_requested)
	_character_panel.character_updated.connect(_on_character_updated)
	_new_char_dialog.character_created.connect(_on_character_created)
	_dungeon_view.leave_requested.connect(_on_leave_dungeon_requested)
	_dungeon_view.exit_requested.connect(_on_dungeon_exit_requested)
	_dungeon_view.segment_action_requested.connect(_on_dungeon_segment_action_requested)
	_dungeon_view.rift_link_requested.connect(_on_dungeon_rift_link_requested)
	_combat_view.attack_requested.connect(_on_combat_attack_requested)
	_combat_view.spell_requested.connect(_on_combat_spell_requested)
	_combat_view.item_requested.connect(_on_combat_item_requested)
	_combat_view.escape_requested.connect(_on_combat_escape_requested)
	_npc_dialog.topic_selected.connect(_on_npc_dialog_topic_selected)
	SessionStore.mode_changed.connect(_on_session_mode_changed)
	SessionStore.world_goal_changed.connect(_on_world_goal_changed)
	SessionStore.reputation_changed.connect(_on_reputation_changed)
	SessionStore.world_changed.connect(_on_world_state_changed)

func _apply_ui_scale(scale: float) -> void:
	_ui_scale_setting = scale
	_refresh_ui_scale()

func _refresh_ui_scale() -> void:
	_ui_scale = _ui_scale_setting * _get_window_scale_factor()
	GameData.set_ui_scale(_ui_scale)
	_update_scale_option_selection()

	if _top_bar:
		_top_bar.custom_minimum_size = Vector2(0, roundi(UIModeTheme.TOP_BAR_HEIGHT * _ui_scale))
	if _main_split:
		_main_split.offset_top = roundi(UIModeTheme.TOP_BAR_HEIGHT * _ui_scale)
	if _left_panel:
		_left_panel.custom_minimum_size = Vector2(roundi(UIModeTheme.WORLD_LEFT_PANEL_WIDTH * _ui_scale), 0)
	if _right_panel:
		_right_panel.custom_minimum_size = Vector2(roundi(UIModeTheme.WORLD_RIGHT_PANEL_WIDTH * _ui_scale), 0)

	UIControlScaler.apply_scale_recursive(_ui_root, _ui_scale)
	_update_sidebar_split_offsets()
	if _left_tabs:
		var tab_font_size = UIControlScaler.scale_font_size(UIModeTheme.FONT_SIZE_SECTION, _ui_scale)
		_left_tabs.add_theme_font_size_override("font_size", tab_font_size)
		if _left_tabs.has_method("get_tab_bar"):
			var tab_bar = _left_tabs.call("get_tab_bar")
			if tab_bar is Control:
				(tab_bar as Control).add_theme_font_size_override("font_size", tab_font_size)

	if _character_panel and _character_panel.has_method("set_ui_scale"):
		_character_panel.set_ui_scale(_ui_scale)
	if _journal_panel and _journal_panel.has_method("set_ui_scale"):
		_journal_panel.set_ui_scale(_ui_scale)
	if _cell_detail_panel and _cell_detail_panel.has_method("set_ui_scale"):
		_cell_detail_panel.set_ui_scale(_ui_scale)
	if _new_char_dialog and _new_char_dialog.has_method("set_ui_scale"):
		_new_char_dialog.set_ui_scale(_ui_scale)
	if _event_dialog and _event_dialog.has_method("set_ui_scale"):
		_event_dialog.set_ui_scale(_ui_scale)
	if _npc_dialog and _npc_dialog.has_method("set_ui_scale"):
		_npc_dialog.set_ui_scale(_ui_scale)
	if _dungeon_view and _dungeon_view.has_method("set_ui_scale"):
		_dungeon_view.set_ui_scale(_ui_scale)
	if _combat_view and _combat_view.has_method("set_ui_scale"):
		_combat_view.set_ui_scale(_ui_scale)

func _get_window_scale_factor() -> float:
	var viewport_size = get_viewport_rect().size
	if BASE_VIEWPORT_SIZE.x <= 0.0 or BASE_VIEWPORT_SIZE.y <= 0.0:
		return 1.0
	var width_ratio = viewport_size.x / BASE_VIEWPORT_SIZE.x
	var height_ratio = viewport_size.y / BASE_VIEWPORT_SIZE.y
	return clamp(min(width_ratio, height_ratio), 0.5, 1.0)

func _update_sidebar_split_offsets() -> void:
	var viewport_width = int(get_viewport_rect().size.x)
	var left_width = roundi(UIModeTheme.WORLD_LEFT_PANEL_WIDTH * _ui_scale)
	var right_width = roundi(UIModeTheme.WORLD_RIGHT_PANEL_WIDTH * _ui_scale)
	if _main_split:
		_main_split.split_offset = left_width
	if _content_split:
		_content_split.split_offset = max(220, viewport_width - left_width - right_width)

func _update_scale_option_selection() -> void:
	if _ui_scale_btn == null:
		return
	for i in range(UI_SCALE_OPTIONS.size()):
		if is_equal_approx(UI_SCALE_OPTIONS[i]["value"], _ui_scale_setting):
			_ui_scale_btn.select(i)
			return

func _check_startup() -> void:
	if SaveSystem.has_save():
		var dialog = DialogFactory.create_confirmation(
			get_tree().root,
			"Welcome Back",
			"A save file was found. Load your last adventure?",
			"Load Save",
			"New Game",
			_ui_scale,
			Vector2(520, 220)
		)
		dialog.confirmed.connect(_on_load)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(_show_new_char_dialog)
		dialog.canceled.connect(dialog.queue_free)
		UIControlScaler.popup_center_scaled(dialog, Vector2(520, 220), _ui_scale)
	else:
		_show_new_char_dialog()

func _show_new_char_dialog() -> void:
	if _new_char_dialog.has_method("set_ui_scale"):
		_new_char_dialog.set_ui_scale(_ui_scale)
	UIControlScaler.popup_center_scaled(_new_char_dialog, Vector2(560, 620), _ui_scale)

func _apply_mode_ui(mode: String) -> void:
	var normalized_mode = ModeController.normalize_mode(mode)
	var in_world = normalized_mode == ModeController.MODE_WORLD
	var in_dungeon = normalized_mode == ModeController.MODE_DUNGEON
	var in_combat = normalized_mode == ModeController.MODE_COMBAT

	if _hex_map:
		_hex_map.visible = in_world
	if _left_panel:
		_left_panel.visible = in_world
	if _right_panel:
		_right_panel.visible = in_world
	if _center_mode_host:
		_center_mode_host.visible = not in_world
	if _dungeon_view:
		_dungeon_view.visible = in_dungeon
	if _combat_view:
		_combat_view.visible = in_combat

	if in_dungeon:
		_sync_dungeon_view()
	elif in_combat:
		_sync_combat_view()

func _sync_dungeon_view() -> void:
	if _dungeon_view == null:
		return
	var dungeon_id = SessionStore.get_active_dungeon_id()
	if dungeon_id == "":
		return
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		return
	var display_state = dungeon_state.duplicate(true)
	var rift_link_choices = _get_rift_link_choices_for_active_dungeon(display_state)
	display_state["rift_link_available"] = not rift_link_choices.is_empty()
	if not rift_link_choices.is_empty():
		display_state["rift_link_hint"] = "The Rift Sigil can still fold one path here.\n\nKnown branches you may bridge: %d." % rift_link_choices.size()
	if _dungeon_view.has_method("show_dungeon"):
		_dungeon_view.show_dungeon(_character, display_state)

func _sync_combat_view() -> void:
	if _combat_view == null:
		return
	var combat_state = SessionStore.get_combat_state()
	if combat_state.is_empty():
		return
	var preview_character = CombatRules.get_combat_character(combat_state)
	if not preview_character.is_empty():
		_apply_character_state(preview_character)
	if _combat_view.has_method("show_combat"):
		_combat_view.show_combat(combat_state)

func _get_rift_link_choices_for_active_dungeon(dungeon_state: Dictionary) -> Array:
	if dungeon_state.is_empty():
		return []
	var dungeon_id = str(dungeon_state.get("id", ""))
	if dungeon_id == "":
		return []
	var world_goal = SessionStore.get_world_goal()
	if not WorldGoalRules.can_use_rift_dungeon_link(world_goal, dungeon_id):
		return []
	return DungeonStateService.get_rift_link_target_choices(dungeon_state)

func _apply_character_state(character: Dictionary, update_race: bool = false) -> void:
	_character = ItemRules.normalize_character_state(character)
	if _hex_map and _hex_map.has_method("set_water_travel_enabled"):
		_hex_map.set_water_travel_enabled(ItemRules.character_can_travel_water(_character))
	_character_panel.setup(_character)
	_character_panel.set_ability_text(_build_character_ability_text())
	_sync_journal_panel()
	_cell_detail_panel.set_character_position(_character.get("position", Vector2i.ZERO))
	_cell_detail_panel.set_character_state(_character)
	_cell_detail_panel.set_reputation(SessionStore.get_reputation_state())
	if update_race:
		_cell_detail_panel.set_player_race(_character.get("race", "Human"))
	if SessionStore.is_session_initialized():
		SessionStore.update_character(_character)

func _sync_session_world_state(start_new_session: bool = false) -> void:
	if _hex_map == null:
		return
	var hex_data = _hex_map.get_all_hex_data() if _hex_map.has_method("get_all_hex_data") else {}
	var character_hex = _character.get("position", Vector2i.ZERO)
	if start_new_session or not SessionStore.is_session_initialized():
		SessionStore.start_new_world_session(_character, _climate, hex_data, character_hex)
	else:
		SessionStore.sync_world_state(_character, _climate, hex_data, character_hex)

func _on_character_created(character: Dictionary) -> void:
	_apply_character_state(character, true)
	_climate = "hot"
	_climate_btn.select(0)
	_hex_map.init_map(_climate)
	_sync_session_world_state(true)
	_set_status("A new adventure begins.")

func _start_game_from_save(save_data: Dictionary) -> void:
	var session_state = save_data.get("session_state", {})
	if session_state is Dictionary and not session_state.is_empty():
		SessionStore.import_session_state(session_state)
	else:
		SessionStore.import_legacy_world_save(save_data)

	_apply_character_state(SessionStore.get_character(), true)
	_climate = SessionStore.get_world_climate()
	_climate_btn.select(0 if _climate == "hot" else 1)
	var char_pos = _character.get("position", Vector2i.ZERO)
	_hex_map.load_map(SessionStore.get_world_hex_data(), char_pos, _climate)
	_sync_session_world_state()
	_set_status("Save loaded successfully.")

func _on_hex_selected(coord: Vector2i, data: Dictionary) -> void:
	_release_non_text_focus()
	_cell_detail_panel.show_hex(coord, data)

func _on_hex_revealed(_coord: Vector2i, data: Dictionary) -> void:
	var location = data.get("location", "")
	var terrain_text = GameData.terrain_zh(data.get("terrain", ""))
	if location != "":
		_set_status("Discovered: %s (%s)" % [terrain_text, GameData.location_zh(location)])
	else:
		_set_status("Revealed: %s" % terrain_text)
	_resolve_world_clue_progress(_coord, data, "reveal")

func _on_character_moved(coord: Vector2i, result: Dictionary) -> void:
	if not result.get("moved", false):
		if result.get("reason", "") == "water":
			_event_dialog.show_warning("You cannot move into water without a boat or another water-travel ability.")
		return

	var base_cost = result.get("cost", 0)
	var terrain = _hex_map.get_hex_data(coord).get("terrain", "plain")
	var previous_coord = _character.get("position", Vector2i.ZERO)
	var cost = ItemRules.get_travel_cost_override(_character, terrain, base_cost)
	var travel_resolution = CharacterRules.apply_travel_cost(_character, int(cost))
	var updated_character = travel_resolution["character"].duplicate(true)
	var deficit = int(travel_resolution.get("deficit", 0))
	var previous_terrain = str(_hex_map.get_hex_data(previous_coord).get("terrain", "plain"))

	if deficit > 0:
		_event_dialog.show_warning(
			"Not enough provisions.\nCost: %d provisions\nAvailable: %d provisions\nLost HP: %d\nRemaining HP: %d" % [
				cost, cost - deficit, deficit, updated_character["hp"]
			]
		)
		if updated_character["hp"] <= 0:
			_on_player_death()

	updated_character["position"] = coord
	if previous_terrain == "water" and terrain != "water":
		updated_character["has_boat"] = false
	_apply_character_state(updated_character)
	_sync_session_world_state()

	var location = _hex_map.get_hex_data(coord).get("location", "")
	var travel_event = _bias_travel_event_near_sigils(result.get("event", null), coord, terrain)
	if location != "":
		_handle_location_arrival(location, coord, terrain, previous_coord)
	elif travel_event != null:
		if travel_event.has("hp"):
			_start_world_event_combat(travel_event, terrain, coord)
		else:
			if _try_consume_rift_hazard_immunity(str(travel_event.get("event", travel_event.get("effect", "travel hazard"))), coord):
				return
			var event_resolution = TravelEventRules.resolve_travel_event(travel_event, terrain, _character)
			if bool(event_resolution.get("handled", false)):
				_apply_world_hazard_resolution(travel_event, coord, previous_coord, event_resolution)
			else:
				_event_dialog.show_travel_event(travel_event, terrain)
	else:
		_set_status("Moved to %s (-%d provisions)" % [GameData.terrain_zh(terrain), cost])

func _handle_location_arrival(location: String, coord: Vector2i, terrain: String, previous_coord: Vector2i) -> void:
	match location:
		"Thin Ice":
			if _try_consume_rift_hazard_immunity("thin ice", coord):
				_sync_session_world_state()
				return
			var thin_ice_roll = randi() % 6 + 1
			var thin_ice_resolution = TravelEventRules.resolve_special_location(location, thin_ice_roll, _character)
			if bool(thin_ice_resolution.get("handled", false)):
				_apply_world_hazard_resolution({
					"event": "Thin Ice",
					"effect": "Ice gives way underfoot."
				}, coord, previous_coord, thin_ice_resolution)
		"Oasis":
			var oasis_roll = randi() % 6 + 1
			_event_dialog.show_special_location(location, oasis_roll)
			if oasis_roll >= 5:
				_apply_character_state(CharacterRules.restore_hp_to_max(_character))
		"Reef":
			var reef_roll = randi() % 6 + 1
			_event_dialog.show_special_location(location, reef_roll)
			if reef_roll == 1:
				_apply_character_state(CharacterRules.change_numeric_value(_character, "provisions", -1, 0))
		"Portal":
			if _try_prompt_rift_portal_preview(coord):
				_sync_session_world_state()
				return
			var portal = GameData.roll_portal()
			_event_dialog.show_portal_result(portal["roll"], portal["effect"])
			_set_status("You step through the portal without the Rift Sigil's guiding glimpse.")
		"Rocks":
			_event_dialog.show_warning("These rocks are impassable.")
			_hex_map.teleport_character(_character.get("position", Vector2i.ZERO))
		"Ruins":
			_event_dialog.show_message("Ruins", "You have reached the ruins.\nUse Explore Ruins to identify what lies below, then click Enter Dungeon when ready.\nNo torch is spent until you actually enter.")
		"Volcano":
			_event_dialog.show_message("Volcano", "You have reached the volcano.\nA volcanic cave lies inside.\nUse the details panel to enter the dungeon when ready.\nNo torch is spent until you actually enter.")
		_:
			if location.ends_with("City") or location.ends_with("Fortress"):
				var location_text = GameData.location_zh(location)
				var allowed = GameData.check_race_affinity(_character.get("race", "Human"), location)
				if not allowed:
					_event_dialog.show_warning("Your race (%s) is refused entry to %s." % [_character.get("race", ""), location_text])
				else:
					var sigil_refresh_status = _refresh_sigils_in_city(location)
					var arrival_status = "Arrived at %s. City actions are available in the details panel." % location_text
					if sigil_refresh_status != "":
						arrival_status = "%s %s" % [arrival_status, sigil_refresh_status]
					_set_status(arrival_status)
			else:
				_set_status("Arrived at %s in %s." % [GameData.location_zh(location), GameData.terrain_zh(terrain)])
	_sync_session_world_state()

func _refresh_sigils_in_city(location: String) -> String:
	var world_goal = SessionStore.get_world_goal()
	var updated_world_goal = WorldGoalRules.refresh_boons_in_city(world_goal, location)
	if updated_world_goal != world_goal:
		SessionStore.update_world_goal(updated_world_goal)
		return _build_city_sigil_refresh_text(updated_world_goal, location)
	return ""

func _set_dungeon_ui_notice(dungeon_state: Dictionary, title: String, text: String) -> Dictionary:
	var updated = dungeon_state.duplicate(true)
	var existing: Dictionary = updated.get("ui_notice", {}).duplicate(true)
	var existing_title = str(existing.get("title", "")).strip_edges()
	var existing_text = str(existing.get("text", "")).strip_edges()
	var new_title = title.strip_edges()
	var new_text = text.strip_edges()
	if existing_text == "":
		updated["ui_notice"] = {
			"title": new_title,
			"text": new_text,
		}
		return updated
	var blocks: Array[String] = []
	if existing_title != "" and existing_title != "Seal Notice":
		blocks.append("[%s]\n%s" % [existing_title, existing_text])
	else:
		blocks.append(existing_text)
	if new_title != "" and new_title != "Seal Notice":
		blocks.append("[%s]\n%s" % [new_title, new_text])
	else:
		blocks.append(new_text)
	updated["ui_notice"] = {
		"title": "Seal Notice",
		"text": "\n\n".join(blocks),
	}
	return updated

func _build_city_sigil_refresh_text(world_goal: Dictionary, location: String) -> String:
	var lines: Array[String] = []
	var iron = WorldGoalRules.get_sigil_state(world_goal, "iron")
	if not iron.is_empty() and bool(iron.get("claimed", false)) and bool(iron.get("boon_enabled", false)):
		lines.append("Iron rekindles: 3 dungeons may now be marked for judgement.")
	var grave = WorldGoalRules.get_sigil_state(world_goal, "grave")
	if not grave.is_empty() and bool(grave.get("claimed", false)) and bool(grave.get("boon_enabled", false)):
		lines.append("Grave stirs: at the next dungeon threshold, the dead will answer one question.")
	var rift = WorldGoalRules.get_sigil_state(world_goal, "rift")
	if not rift.is_empty() and bool(rift.get("claimed", false)) and bool(rift.get("boon_enabled", false)):
		lines.append("Rift renews: 3 danger wards return, the portal-glimpse clears, and folded paths may be cast anew.")
	if lines.is_empty():
		return ""
	return "Within %s, the seals wake again. %s" % [GameData.location_zh(location), " ".join(lines)]

func _bias_travel_event_near_sigils(base_event, coord: Vector2i, _terrain: String):
	var world_goal = SessionStore.get_world_goal()
	var chosen_sigil := ""
	var chosen_distance := 999
	for sigil_id in ["iron", "grave", "rift"]:
		var sigil = WorldGoalRules.get_sigil_state(world_goal, sigil_id)
		if sigil.is_empty() or bool(sigil.get("claimed", false)):
			continue
		var trail_plan: Dictionary = sigil.get("trail_plan", {}).duplicate(true)
		if trail_plan.is_empty():
			continue
		var center = SigilTrailRules.get_proximity_center(trail_plan)
		if not (center is Vector2i):
			continue
		var distance = _hex_distance_between(coord, center)
		var radius = SigilTrailRules.get_proximity_radius(sigil_id, trail_plan)
		if distance > radius:
			continue
		if distance < chosen_distance:
			chosen_distance = distance
			chosen_sigil = sigil_id
	if chosen_sigil == "":
		return base_event

	var replace_roll = randf()
	var replace_threshold = 0.0
	if base_event == null:
		replace_threshold = 0.20 if chosen_distance > 1 else 0.35
	elif base_event is Dictionary and bool((base_event as Dictionary).has("hp")):
		replace_threshold = 0.35 if chosen_distance > 1 else 0.55
	else:
		replace_threshold = 0.45 if chosen_distance > 1 else 0.65
	if replace_roll >= replace_threshold:
		return base_event
	return SigilTrailRules.build_proximity_event(chosen_sigil)

func _hex_distance_between(a: Vector2i, b: Vector2i) -> int:
	return int((abs(a.x - b.x) + abs(a.x + a.y - b.x - b.y) + abs(a.y - b.y)) / 2)

func _apply_world_hazard_resolution(event_dict: Dictionary, current_coord: Vector2i, previous_coord: Vector2i, resolution: Dictionary) -> void:
	var updated_character = resolution.get("character", _character).duplicate(true)
	var final_coord = current_coord
	var relocation = resolution.get("relocation", {})
	var relocation_type = str(relocation.get("type", ""))

	match relocation_type:
		TravelEventRules.RELOCATION_PREVIOUS_HEX:
			if previous_coord != current_coord and not _hex_map.get_hex_data(previous_coord).is_empty():
				final_coord = previous_coord
			else:
				final_coord = _resolve_fallback_relocation(current_coord, relocation)
		TravelEventRules.RELOCATION_SAFE_LAND:
			final_coord = _resolve_safe_land_relocation(current_coord, relocation)

	if final_coord == Vector2i(-999, -999):
		final_coord = current_coord

	if final_coord != current_coord:
		_hex_map.teleport_character(final_coord)
		updated_character["position"] = final_coord
		if str(_hex_map.get_hex_data(final_coord).get("terrain", "plain")) != "water":
			updated_character["has_boat"] = false
	else:
		updated_character["position"] = current_coord

	_hex_map.update_hex_metadata(current_coord, {
		"travel_event_resolution": str(resolution.get("status_text", event_dict.get("effect", event_dict.get("event", ""))))
	})
	_apply_character_state(updated_character)
	_sync_session_world_state()
	_event_dialog.show_message(str(resolution.get("title", "Travel Event")), str(resolution.get("message", "")))
	_set_status(str(resolution.get("status_text", "Travel hazard resolved.")))
	if final_coord != current_coord:
		_cell_detail_panel.show_hex(final_coord, _hex_map.get_hex_data(final_coord))

func _try_consume_rift_hazard_immunity(source_label: String, coord: Vector2i) -> bool:
	var world_goal = SessionStore.get_world_goal()
	var rift = WorldGoalRules.get_sigil_state(world_goal, "rift")
	if rift.is_empty() or not bool(rift.get("claimed", false)) or not bool(rift.get("boon_enabled", false)):
		return false
	var runtime: Dictionary = rift.get("boon_runtime", {}).duplicate(true)
	var remaining = int(runtime.get("hazard_immunities_remaining", 0))
	if remaining <= 0:
		return false
	var updated_world_goal = WorldGoalRules.consume_rift_hazard_immunity(world_goal, source_label)
	SessionStore.update_world_goal(updated_world_goal)
	var updated_runtime = WorldGoalRules.get_sigil_runtime(updated_world_goal, "rift")
	var left = int(updated_runtime.get("hazard_immunities_remaining", 0))
	_hex_map.update_hex_metadata(coord, {
		"travel_event_resolution": "The Rift Sigil parts %s before it can touch you." % source_label.to_lower()
	})
	_sync_session_world_state()
	var status = "The Rift Sigil parts %s. %d danger ward%s remain." % [
		source_label.to_lower(),
		left,
		"" if left == 1 else "s"
	]
	if left <= 0:
		status += " The last ward gutters out until you next reach a city."
	_set_status(status)
	return true

func _try_prompt_rift_portal_preview(coord: Vector2i) -> bool:
	var world_goal = SessionStore.get_world_goal()
	var rift = WorldGoalRules.get_sigil_state(world_goal, "rift")
	if rift.is_empty() or not bool(rift.get("claimed", false)) or not bool(rift.get("boon_enabled", false)):
		return false
	var runtime: Dictionary = rift.get("boon_runtime", {}).duplicate(true)
	if not bool(runtime.get("portal_preview_available", false)):
		return false
	var portal_result = GameData.roll_portal()
	var preview_text = _build_rift_portal_preview_text(portal_result)
	var message = "The Rift Sigil takes the gate's first scream and lets only part of it through.\n\n%s\n\nYou may step in, or leave the mouth of the portal unopened." % preview_text
	var dialog = DialogFactory.create_choice_dialog(
		get_tree().root,
		"Rift Sigil",
		message,
		[
			{"id": "enter_portal", "label": "Enter The Portal"},
			{"id": "step_away", "label": "Step Away"},
		],
		_ui_scale,
		Vector2(760, 420)
	)
	_pending_rift_portal_result = portal_result.duplicate(true)
	_pending_rift_portal_coord = coord
	dialog.custom_action.connect(_on_rift_portal_choice.bind(dialog))
	dialog.close_requested.connect(_on_rift_portal_dismissed.bind(dialog))
	UIControlScaler.popup_center_scaled(dialog, Vector2(760, 420), _ui_scale)
	return true

func _build_rift_portal_preview_text(portal_result: Dictionary) -> String:
	var roll = int(portal_result.get("roll", 0))
	match roll:
		3, 4:
			return "Beyond it, you glimpse a place that looks like another dungeon threshold.\n\nStone, confinement, and no easy way back."
		5, 6:
			return "The veil flashes with hunger and pursuit.\n\nWhatever waits beyond is alive, hostile, and close."
		7, 8:
			return "The gate shows a sealed interior and a second opening deeper in.\n\nIf you go, it will not be a short errand."
		9, 10:
			return "You glimpse distance and weather, not walls.\n\nThe other side is survivable, but not gentle."
		11, 12:
			return "A strange calm leaks through the breach.\n\nThe far side smells safer than most portals deserve."
		13, 14:
			return "High air and impossible horizons flash in the seam.\n\nThere may be people beyond, though not your own."
		15, 16, 17, 18:
			return "Gold light and dangerous silence spill through the crack.\n\nThe portal promises reward, but not comfort."
		_:
			return "The gate refuses a clean reading.\n\nYou sense only that the far side is not ordinary land."

func _consume_rift_portal_preview_runtime() -> void:
	var updated_world_goal = WorldGoalRules.consume_rift_portal_preview(SessionStore.get_world_goal(), "Portal")
	SessionStore.update_world_goal(updated_world_goal)

func _on_rift_portal_choice(action_id: StringName, dialog: AcceptDialog) -> void:
	if is_instance_valid(dialog):
		dialog.queue_free()
	var portal_result = _pending_rift_portal_result.duplicate(true)
	_pending_rift_portal_result = {}
	_pending_rift_portal_coord = Vector2i(-999, -999)
	_consume_rift_portal_preview_runtime()
	if str(action_id) == "enter_portal":
		_event_dialog.show_portal_result(int(portal_result.get("roll", 0)), str(portal_result.get("effect", "Unknown effect")))
		_set_status("The Rift Sigil gave you one true glimpse before you chose to enter.")
	else:
		_set_status("The Rift Sigil lets you refuse the gate. The glimpse is spent until your next city rest.")

func _on_rift_portal_dismissed(dialog: AcceptDialog) -> void:
	if is_instance_valid(dialog):
		dialog.queue_free()
	if _pending_rift_portal_result.is_empty():
		return
	_pending_rift_portal_result = {}
	_pending_rift_portal_coord = Vector2i(-999, -999)
	_consume_rift_portal_preview_runtime()
	_set_status("You let the Rift Sigil's glimpse fade and leave the portal unopened.")

func _resolve_fallback_relocation(current_coord: Vector2i, relocation: Dictionary) -> Vector2i:
	var fallback_type = str(relocation.get("fallback_type", ""))
	if fallback_type == TravelEventRules.RELOCATION_SAFE_LAND:
		return _resolve_safe_land_relocation(current_coord, relocation)
	return current_coord

func _resolve_safe_land_relocation(current_coord: Vector2i, relocation: Dictionary) -> Vector2i:
	var candidate = _hex_map.find_random_revealed_hex(
		current_coord,
		int(relocation.get("max_radius", 2)),
		relocation.get("excluded_terrains", [])
	)
	if candidate == null:
		return current_coord
	return candidate

func _on_dungeon_query_requested(coord: Vector2i, data: Dictionary) -> void:
	if _character.get("position", Vector2i.ZERO) != coord:
		_event_dialog.show_warning("You must stand in the city before asking about nearby dungeons.")
		return
	var location = str(data.get("location", ""))
	if location == "" or (not location.ends_with("City") and not location.ends_with("Fortress")):
		_event_dialog.show_warning("You can only ask about dungeons while standing inside a city or fortress.")
		return
	var existing_entrance = _hex_map.find_adjacent_dungeon_entrance(coord)
	if existing_entrance != null:
		var existing_coord: Vector2i = existing_entrance
		_hex_map.focus_hex(existing_coord, true, true)
		_event_dialog.show_message(
			"Dungeon Lead",
			"This settlement already points to a nearby dungeon entrance.\n\nThe marked entrance is still the nearest known one."
		)
		_set_status("Nearest dungeon entrance already marked at %d,%d." % [existing_coord.x, existing_coord.y])
		return
	var terrain = str(data.get("terrain", "plain"))
	var result = DungeonRules.roll_city_dungeon_lead(terrain)
	var placement = _hex_map.discover_dungeon_entrance(
		coord,
		str(result.get("name", result.get("type", "Unknown Dungeon"))),
		str(result.get("type", "Cave"))
	)
	if placement.is_empty():
		_event_dialog.show_warning("No suitable nearby dungeon entrance could be placed on the map.")
		return

	var entrance_coord = placement.get("coord", Vector2i.ZERO)
	var lead = DungeonStateService.create_dungeon_lead(
		entrance_coord,
		coord,
		str(result.get("type", "Cave")),
		"city_lead",
		str(data.get("location", ""))
	)
	lead["name"] = str(result.get("name", lead.get("name", "Unknown Dungeon")))
	SessionStore.add_known_dungeon(lead)

	var updated_hex = _hex_map.update_hex_metadata(entrance_coord, {
		"dungeon_id": lead.get("id", ""),
		"dungeon_name": lead.get("name", ""),
		"dungeon_type": lead.get("type", ""),
	})
	_sync_session_world_state()
	_hex_map.focus_hex(entrance_coord, true, true)

	_event_dialog.show_message(
		"Dungeon Lead",
		"Nearby dungeon discovered:\n\n%s\n\n%s\n\nThe entrance has been marked on your map." % [
			lead.get("name", lead.get("type", "Unknown Dungeon")),
			DungeonRules.build_dungeon_summary(str(lead.get("type", "")))
		]
	)
	_set_status("Dungeon entrance marked at %d,%d." % [entrance_coord.x, entrance_coord.y])
	_cell_detail_panel.show_hex(entrance_coord, updated_hex)

func _on_enter_dungeon_requested(coord: Vector2i, data: Dictionary) -> void:
	if _character.get("position", Vector2i.ZERO) != coord:
		_event_dialog.show_warning("You must stand on that hex before entering its dungeon.")
		return
	if int(_character.get("torches", 0)) <= 0:
		_event_dialog.show_warning("You need at least 1 torch to enter a dungeon.")
		return

	var live_hex_data = _hex_map.get_hex_data(coord)
	var current_data = live_hex_data.duplicate(true)
	for key in data.keys():
		if not current_data.has(key):
			current_data[key] = data[key]

	var location = str(current_data.get("location", ""))
	if location == "Ruins" and str(current_data.get("dungeon_type", "")) == "":
		_event_dialog.show_warning("Explore the ruins first to determine what dungeon lies below.")
		return
	if location != "Volcano" and str(current_data.get("dungeon_type", "")) == "" and str(current_data.get("dungeon_id", "")) == "":
		_event_dialog.show_warning("There is no dungeon entrance on this hex yet.")
		return

	var dungeon_id = str(current_data.get("dungeon_id", ""))
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)

	if dungeon_state.is_empty():
		var lead = _build_dungeon_lead_for_hex(coord, current_data)
		dungeon_state = DungeonStateService.create_dungeon_state(lead)
		dungeon_id = str(dungeon_state.get("id", ""))
		SessionStore.add_known_dungeon(lead)
		SessionStore.upsert_dungeon_state(dungeon_state)
		var updated_hex = _hex_map.update_hex_metadata(coord, {
			"dungeon_id": dungeon_id,
			"dungeon_name": dungeon_state.get("name", ""),
			"dungeon_type": dungeon_state.get("type", "")
		})
		_cell_detail_panel.show_hex(coord, updated_hex)
	else:
		SessionStore.upsert_dungeon_state(dungeon_state)

	if not _transition_to_dungeon_mode(dungeon_id):
		_event_dialog.show_warning("Could not enter the dungeon. Your torch was not consumed.")
		return

	var iron_bind = WorldGoalRules.try_bind_iron_sigil_dungeon(SessionStore.get_world_goal(), dungeon_id)
	if iron_bind.get("world_goal", {}) != SessionStore.get_world_goal():
		SessionStore.update_world_goal(iron_bind.get("world_goal", {}))
	if bool(iron_bind.get("newly_bound", false)):
		var remaining_runs = int(iron_bind.get("remaining", 0))
		var iron_message = "The Iron Sigil seals its judgement into this dungeon.\n\nEvery monster encounter within will begin under its decree."
		if remaining_runs > 0:
			iron_message += "\n\nEmpowered dungeons remaining before your next city rest: %d" % remaining_runs
		else:
			iron_message += "\n\nThis is the last dungeon it will judge before the sigil falls quiet again."
		dungeon_state = _set_dungeon_ui_notice(dungeon_state, "Iron Sigil", iron_message)
		SessionStore.upsert_dungeon_state(dungeon_state)
		_set_status("The Iron Sigil now judges this dungeon. %d empowered dungeon%s remain before your next city refresh." % [remaining_runs, "" if remaining_runs == 1 else "s"])
	elif not bool(iron_bind.get("active", false)) and int(iron_bind.get("remaining", 0)) <= 0:
		_set_status("The Iron Sigil has spent its decrees for this cycle.")

	_apply_character_state(CharacterRules.spend_torches(_character, 1))
	_sync_session_world_state()
	var entered_status = "Entered %s." % str(dungeon_state.get("name", "the dungeon"))
	if _try_prompt_grave_sigil_at_entrance(dungeon_id, entered_status):
		return
	if _start_dungeon_segment_combat(dungeon_state, DungeonStateService.get_current_segment(dungeon_state), "Entered %s." % str(dungeon_state.get("name", "the dungeon"))):
		return
	_sync_dungeon_view()
	_set_status(entered_status)

func _build_dungeon_lead_for_hex(coord: Vector2i, data: Dictionary) -> Dictionary:
	var location = str(data.get("location", ""))
	var terrain = str(data.get("terrain", "plain"))
	var existing_type = str(data.get("dungeon_type", ""))
	if existing_type != "":
		var default_lead = DungeonStateService.create_dungeon_lead(coord, coord, existing_type, location.to_lower().replace(" ", "_"), location)
		var lead = {
			"id": str(data.get("dungeon_id", default_lead.get("id", ""))),
			"source_hex": coord,
			"entrance_hex": coord,
			"name": str(data.get("dungeon_name", default_lead.get("name", existing_type))),
			"type": existing_type,
			"status": "discovered",
			"origin": location.to_lower().replace(" ", "_"),
			"linked_location": location,
		}
		lead["goal_role"] = str(data.get("goal_role", default_lead.get("goal_role", "")))
		lead["sigil_type"] = str(data.get("sigil_type", default_lead.get("sigil_type", "")))
		lead["guardian_id"] = str(data.get("guardian_id", default_lead.get("guardian_id", "")))
		lead["guardian_name"] = str(data.get("guardian_name", default_lead.get("guardian_name", "")))
		lead["boon_id"] = str(data.get("boon_id", default_lead.get("boon_id", "")))
		return lead

	var dungeon_type = ""
	if location == "Ruins":
		dungeon_type = GameData.roll_ruins_dungeon(terrain)
	elif location == "Volcano":
		dungeon_type = "Volcanic Cave"
	else:
		dungeon_type = GameData.roll_dungeon_type(terrain)
	return DungeonStateService.create_dungeon_lead(coord, coord, dungeon_type, location.to_lower().replace(" ", "_"), location)

func _on_leave_dungeon_requested() -> void:
	var dungeon_id = SessionStore.get_active_dungeon_id()
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		return
	var dungeon_completed = bool(dungeon_state.get("completed", false))
	if not dungeon_completed and not DungeonStateService.can_leave_current_segment(dungeon_state):
		_event_dialog.show_warning("You can only leave when the path from your current segment back to the entrance is clear of monsters.")
		return
	dungeon_state = DungeonStateService.prepare_leave_dungeon(dungeon_state)
	SessionStore.upsert_dungeon_state(dungeon_state)
	_apply_character_state(CharacterRules.remove_active_effects_by_duration(_character, ["until_exit_dungeon", "until_leave_dungeon"]))
	_sync_session_world_state()
	SessionStore.set_active_dungeon("")
	SessionStore.set_mode(ModeController.MODE_WORLD)
	_apply_mode_ui(ModeController.MODE_WORLD)
	_set_status("You leave the dungeon." if dungeon_completed else "Returned to the world map.")

func _on_dungeon_exit_requested(exit_id: String, approach: String) -> void:
	var dungeon_id = SessionStore.get_active_dungeon_id()
	if dungeon_id == "":
		return
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		return
	var current_segment = DungeonStateService.get_current_segment(dungeon_state)
	var selected_exit = _find_dungeon_exit(current_segment, exit_id)
	if int(_character.get("torches", 0)) <= 0:
		if not _character_has_tag("can_leave_dungeon_without_torches"):
			_on_player_death(
				"Consumed By Darkness",
				"You are trapped in the dungeon without a torch.\n\nThe darkness devours you."
			)
			return
		if not bool(selected_exit.get("is_back", false)):
			_event_dialog.show_warning("You are out of torches. As a Miner, you may still retreat and leave the dungeon, but you cannot advance deeper.")
			return
	var travel_result = DungeonStateService.resolve_exit_action(dungeon_state, _character, exit_id, approach)
	dungeon_state = travel_result.get("dungeon_state", dungeon_state)
	var updated_character = travel_result.get("character", _character)
	if not bool(travel_result.get("success", false)):
		_apply_character_state(updated_character)
		_sync_session_world_state()
		_event_dialog.show_warning(str(travel_result.get("message", "That path cannot be used right now.")))
		_sync_dungeon_view()
		return
	SessionStore.upsert_dungeon_state(dungeon_state)

	var entered_segment = travel_result.get("entered_segment", {})
	if not entered_segment.is_empty():
		if not _transition_to_dungeon_mode(dungeon_id):
			_event_dialog.show_warning("Could not complete the dungeon move.")
			return
		_apply_character_state(updated_character)
		_sync_session_world_state()
	if _start_dungeon_segment_combat(
		dungeon_state,
		entered_segment,
		str(travel_result.get("status_text", "You move deeper into the dungeon.")),
		travel_result.get("combat_context", {})
	):
		return

	if not _transition_to_dungeon_mode(dungeon_id):
		_event_dialog.show_warning("Could not refresh dungeon mode after moving.")
		return
	_sync_dungeon_view()
	_set_status(str(travel_result.get("status_text", "You move deeper into the dungeon.")))

func _on_dungeon_segment_action_requested(action_id: String) -> void:
	var dungeon_id = SessionStore.get_active_dungeon_id()
	if dungeon_id == "":
		return
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		return
	var resolution = DungeonStateService.resolve_current_segment_action(dungeon_state, _character, action_id)
	SessionStore.upsert_dungeon_state(resolution.get("dungeon_state", dungeon_state))
	_apply_character_state(resolution.get("character", _character))
	_sync_session_world_state()
	var reputation_delta = int(resolution.get("reputation_delta", 0))
	if reputation_delta != 0:
		SessionStore.adjust_global_reputation(reputation_delta, "dungeon_segment_action")
	if not bool(resolution.get("success", false)):
		_event_dialog.show_warning(str(resolution.get("message", "That action failed.")))
		_sync_dungeon_view()
		return
	if int(_character.get("hp", 0)) <= 0:
		_on_player_death(
			"Dungeon Trap",
			"%s\n\nYour expedition ends in the dungeon." % str(resolution.get("message", "A dungeon hazard kills you."))
		)
		return
	_sync_dungeon_view()
	_set_status(str(resolution.get("message", "Dungeon action resolved.")))

func _on_session_mode_changed(_previous_mode: String, new_mode: String) -> void:
	_apply_mode_ui(new_mode)

func _on_world_goal_changed(_world_goal_state: Dictionary) -> void:
	_sync_journal_panel()

func _on_reputation_changed(_reputation_state: Dictionary) -> void:
	_sync_journal_panel()
	_cell_detail_panel.set_reputation(SessionStore.get_reputation_state())

func _on_world_state_changed(_world_state: Dictionary) -> void:
	_sync_journal_panel()

func _try_prompt_grave_sigil_at_entrance(dungeon_id: String, entered_status: String) -> bool:
	var world_goal = SessionStore.get_world_goal()
	var grave = WorldGoalRules.get_sigil_state(world_goal, "grave")
	if grave.is_empty() or not bool(grave.get("claimed", false)) or not bool(grave.get("boon_enabled", false)):
		return false
	var runtime: Dictionary = grave.get("boon_runtime", {}).duplicate(true)
	if not bool(runtime.get("dungeon_question_ready", false)) or int(runtime.get("questions_remaining", 0)) <= 0:
		return false
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		return false
	var current_segment = DungeonStateService.get_current_segment(dungeon_state)
	if current_segment.is_empty() or not bool(current_segment.get("flags", {}).get("is_entrance", false)):
		return false

	var choices = DungeonStateService.get_grave_guidance_questions(dungeon_state)
	choices.append({"id": "remain_silent", "label": "Remain Silent"})
	var message = "At the threshold, the Grave Sigil gathers the breath of the unquiet.\n\nYou may ask one question before the whisper sinks back into the stone."
	var dialog = DialogFactory.create_choice_dialog(get_tree().root, "Grave Sigil", message, choices, _ui_scale, Vector2(760, 420))
	_pending_grave_dungeon_id = dungeon_id
	_pending_grave_entry_status = entered_status
	dialog.custom_action.connect(_on_grave_guidance_action.bind(dialog))
	dialog.close_requested.connect(_on_grave_guidance_dismissed.bind(dialog))
	UIControlScaler.popup_center_scaled(dialog, Vector2(760, 420), _ui_scale)
	return true

func _on_grave_guidance_action(action_id: StringName, dialog: AcceptDialog) -> void:
	var action = str(action_id)
	if is_instance_valid(dialog):
		dialog.queue_free()
	if action == "remain_silent":
		_continue_pending_grave_entry("The dead recede without answering.")
		return
	var dungeon_id = _pending_grave_dungeon_id
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		_continue_pending_grave_entry()
		return
	var resolution = DungeonStateService.resolve_grave_guidance_question(dungeon_state, action)
	if not bool(resolution.get("success", false)):
		_event_dialog.show_warning(str(resolution.get("message", "The dead will not answer.")))
		_continue_pending_grave_entry()
		return
	var updated_dungeon_state = resolution.get("dungeon_state", dungeon_state).duplicate(true)
	var answer_text = "%s\n\nThe whisper thins and will not answer again until city stone lies beneath your feet." % str(resolution.get("message", "The dead answer in fragments."))
	updated_dungeon_state = _set_dungeon_ui_notice(updated_dungeon_state, "Grave Sigil", answer_text)
	SessionStore.upsert_dungeon_state(updated_dungeon_state)
	var updated_world_goal = WorldGoalRules.consume_grave_question(SessionStore.get_world_goal(), dungeon_id, action)
	SessionStore.update_world_goal(updated_world_goal)
	_continue_pending_grave_entry("The Grave Sigil murmurs of %s, then falls silent until your next city rest." % _grave_question_status_fragment(action))

func _on_grave_guidance_dismissed(dialog: AcceptDialog) -> void:
	if is_instance_valid(dialog):
		dialog.queue_free()
	_continue_pending_grave_entry("The dead fall back, waiting for a better question.")

func _continue_pending_grave_entry(status_append: String = "") -> void:
	var dungeon_id = _pending_grave_dungeon_id
	var entered_status = _pending_grave_entry_status
	_pending_grave_dungeon_id = ""
	_pending_grave_entry_status = ""
	if dungeon_id.strip_edges() == "":
		return
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		return
	if _start_dungeon_segment_combat(dungeon_state, DungeonStateService.get_current_segment(dungeon_state), entered_status):
		return
	_sync_dungeon_view()
	var final_status = entered_status
	if status_append.strip_edges() != "":
		final_status = "%s %s" % [entered_status, status_append] if entered_status.strip_edges() != "" else status_append
	_set_status(final_status)

func _grave_question_status_fragment(question_id: String) -> String:
	match question_id:
		"treasure":
			return "buried wealth"
		"final_room":
			return "the keeper below"
		"key_point":
			return "a hidden turning"
		_:
			return "what lies ahead"

func _on_dungeon_rift_link_requested() -> void:
	var dungeon_id = SessionStore.get_active_dungeon_id()
	if dungeon_id == "":
		return
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		return
	var choices = _get_rift_link_choices_for_active_dungeon(dungeon_state)
	if choices.is_empty():
		_set_status("The Rift Sigil finds no distant branch here that it can still fold to your hand.")
		_sync_dungeon_view()
		return
	var dialog_choices: Array = []
	for choice in choices:
		dialog_choices.append({
			"id": str(choice.get("id", "")),
			"label": "%s  |  %s" % [str(choice.get("label", "")), str(choice.get("summary", ""))],
		})
	dialog_choices.append({"id": "wait", "label": "Wait"})
	var message = "The Rift Sigil thrums against the map of the dungeon.\n\nChoose another known branch, and the seal will fold one path between your current room and that distant line."
	var dialog = DialogFactory.create_choice_dialog(get_tree().root, "Rift Sigil", message, dialog_choices, _ui_scale, Vector2(820, 440))
	dialog.custom_action.connect(_on_rift_link_choice.bind(dialog, dungeon_id))
	dialog.close_requested.connect(_on_rift_link_dismissed.bind(dialog))
	UIControlScaler.popup_center_scaled(dialog, Vector2(820, 440), _ui_scale)

func _on_rift_link_choice(action_id: StringName, dialog: AcceptDialog, dungeon_id: String) -> void:
	if is_instance_valid(dialog):
		dialog.queue_free()
	var action = str(action_id)
	if action == "wait":
		_set_status("You let the folded path remain uncast for now.")
		return
	var dungeon_state = SessionStore.get_dungeon_state(dungeon_id)
	if dungeon_state.is_empty():
		return
	var resolution = DungeonStateService.create_rift_link(dungeon_state, action)
	if not bool(resolution.get("success", false)):
		_event_dialog.show_warning(str(resolution.get("message", "The Rift Sigil refuses the fold.")))
		_sync_dungeon_view()
		return
	var updated_dungeon = resolution.get("dungeon_state", dungeon_state).duplicate(true)
	updated_dungeon = _set_dungeon_ui_notice(updated_dungeon, "Rift Sigil", str(resolution.get("message", "")))
	SessionStore.upsert_dungeon_state(updated_dungeon)
	var updated_world_goal = WorldGoalRules.consume_rift_dungeon_link(SessionStore.get_world_goal(), dungeon_id)
	SessionStore.update_world_goal(updated_world_goal)
	_sync_dungeon_view()
	_set_status("%s It will not bend another path in this dungeon until you next rest in a city." % str(resolution.get("status_text", "The Rift Sigil folds space between branches.")))

func _on_rift_link_dismissed(dialog: AcceptDialog) -> void:
	if is_instance_valid(dialog):
		dialog.queue_free()
	_set_status("The Rift Sigil hum fades before you choose a branch to fold.")

func _start_world_event_combat(event_dict: Dictionary, terrain: String, coord: Vector2i) -> void:
	var monsters = CombatRules.build_world_event_monsters(event_dict)
	if monsters.is_empty():
		_event_dialog.show_travel_event(event_dict, terrain)
		return
	var updated_session = CombatStateService.start_combat(
		SessionStore.export_session_state(),
		"",
		"world_%d_%d" % [coord.x, coord.y],
		monsters,
		{
			"allies": CombatRules.get_persistent_allies(_character, false),
			"can_escape": true,
			"terrain": terrain,
			"event_name": str(event_dict.get("event", "Encounter"))
		}
	)
	if not _import_session_if_mode(updated_session, ModeController.MODE_COMBAT, "Could not open combat mode for this encounter."):
		return
	if _apply_precombat_sigil_effects("Iron Sigil", str(event_dict.get("event", "Encounter"))):
		return
	if _resolve_opening_enemy_turn("Combat started: %s." % str(event_dict.get("event", "Encounter"))):
		return
	_sync_combat_view()
	_set_status("Combat started: %s." % str(event_dict.get("event", "Encounter")))

func _resolve_opening_enemy_turn(status_text: String) -> bool:
	var combat_state = SessionStore.get_combat_state()
	if combat_state.is_empty():
		return false
	combat_state = CombatRules.resolve_opening_enemy_turn(combat_state)
	SessionStore.set_combat_state(combat_state)
	if CombatRules.is_defeat(combat_state):
		_finish_combat("defeat", status_text)
		return true
	if CombatRules.is_victory(combat_state):
		_finish_combat("victory", status_text)
		return true
	return false

func _resolve_player_turn_end(combat_state: Dictionary, status_text: String) -> void:
	combat_state = CombatRules.resolve_end_of_player_turn(combat_state)
	if CombatRules.is_defeat(combat_state):
		SessionStore.set_combat_state(combat_state)
		_finish_combat("defeat", status_text)
		return
	if CombatRules.is_victory(combat_state):
		SessionStore.set_combat_state(combat_state)
		_finish_combat("victory", status_text)
		return
	SessionStore.set_combat_state(combat_state)
	_sync_combat_view()

func _on_combat_attack_requested(target_id: String) -> void:
	var combat_state = SessionStore.get_combat_state()
	if combat_state.is_empty():
		return
	var player_snapshot = CombatRules.get_combat_character(combat_state)
	combat_state = CombatRules.player_attack(combat_state, player_snapshot, target_id)
	if CombatRules.is_victory(combat_state):
		SessionStore.set_combat_state(combat_state)
		_finish_combat("victory", "You defeated the encounter.")
		return
	_resolve_player_turn_end(combat_state, "You were defeated in combat.")

func _on_combat_spell_requested(spell_name: String, target_id: String) -> void:
	var combat_state = SessionStore.get_combat_state()
	if combat_state.is_empty():
		return
	if not GameData.spell_supports_timing(spell_name, "combat"):
		_event_dialog.show_warning("%s cannot be cast during combat." % GameData.canonical_spell_name(spell_name))
		_sync_combat_view()
		return
	var player_snapshot = CombatRules.get_combat_character(combat_state)
	combat_state = CombatRules.cast_spell(combat_state, player_snapshot, spell_name, target_id)
	var temporary_effects = combat_state.get("player_side", {}).get("temporary_effects", [])
	for effect in temporary_effects:
		if str(effect.get("type", "")) == "escape_after_spell":
			SessionStore.set_combat_state(combat_state)
			_finish_combat("escaped", "You escaped from combat with magic.")
			return
	if CombatRules.is_victory(combat_state):
		SessionStore.set_combat_state(combat_state)
		_finish_combat("victory", "You defeated the encounter with magic.")
		return
	_resolve_player_turn_end(combat_state, "You were defeated in combat.")

func _on_combat_item_requested(item_index: int) -> void:
	var combat_state = SessionStore.get_combat_state()
	if combat_state.is_empty():
		return
	var item_result = ItemRules.use_inventory_item_in_combat(combat_state, item_index)
	combat_state = item_result.get("combat_state", combat_state)
	if not bool(item_result.get("consumed", false)):
		SessionStore.set_combat_state(combat_state)
		_sync_combat_view()
		return
	if bool(item_result.get("ended", false)):
		SessionStore.set_combat_state(combat_state)
		_finish_combat("escaped", "You escaped from combat.")
		return
	_resolve_player_turn_end(combat_state, "You were defeated in combat.")

func _on_combat_escape_requested() -> void:
	var combat_state = SessionStore.get_combat_state()
	if combat_state.is_empty():
		return
	if not bool(combat_state.get("combat_flags", {}).get("can_escape", true)):
		_event_dialog.show_warning("You cannot escape from this combat.")
		return
	_finish_combat("escaped", "You escaped from combat.")

func _finish_combat(result_type: String, status_text: String) -> void:
	var combat_state = SessionStore.get_combat_state()
	var combat_dungeon_id = str(combat_state.get("dungeon_id", SessionStore.get_active_dungeon_id()))
	var combat_segment_id = str(combat_state.get("segment_id", ""))
	var dungeon_completed = false
	var sigil_claim_result := {}
	var reward_summary = ""
	var reward_dialog_text = ""
	var updated_character = CombatRules.get_combat_character(combat_state)
	var reward_result := {
		"character": updated_character,
		"dungeon_state": {},
		"summary": "",
		"dialog_text": "",
		"reputation_delta": 0,
	}
	if combat_dungeon_id != "" and combat_segment_id != "":
		var dungeon_state = SessionStore.get_dungeon_state(combat_dungeon_id)
		if not dungeon_state.is_empty():
			dungeon_state = DungeonStateService.resolve_segment_combat(dungeon_state, combat_segment_id, result_type)
			reward_result = _apply_post_combat_rewards(
				updated_character,
				combat_state,
				dungeon_state,
				combat_segment_id,
				result_type
			)
			updated_character = reward_result.get("character", updated_character)
			reward_summary = str(reward_result.get("summary", ""))
			reward_dialog_text = str(reward_result.get("dialog_text", ""))
			dungeon_state = reward_result.get("dungeon_state", dungeon_state)
			if result_type == "victory" and bool(dungeon_state.get("completed", false)):
				sigil_claim_result = _resolve_completed_sigil_anchor(dungeon_state)
				dungeon_state = sigil_claim_result.get("dungeon_state", dungeon_state)
			SessionStore.upsert_dungeon_state(dungeon_state)
			dungeon_completed = bool(dungeon_state.get("completed", false))
	elif result_type == "victory":
		reward_result = _apply_post_combat_rewards(updated_character, combat_state, {}, "", result_type)
		updated_character = reward_result.get("character", updated_character)
		reward_summary = str(reward_result.get("summary", ""))
		reward_dialog_text = str(reward_result.get("dialog_text", ""))

	var reputation_delta = int(reward_result.get("reputation_delta", 0))
	if reputation_delta > 0:
		SessionStore.adjust_global_reputation(reputation_delta, "combat_victory")
	if sigil_claim_result.has("world_goal"):
		SessionStore.update_world_goal(sigil_claim_result.get("world_goal", {}))

	_apply_character_state(updated_character)
	_sync_session_world_state()
	var updated_session = CombatStateService.finish_combat(SessionStore.export_session_state(), {
		"result": result_type
	})
	var target_mode = ModeController.MODE_DUNGEON if SessionStore.get_active_dungeon_id() != "" else ModeController.MODE_WORLD
	if not _import_session_if_mode(updated_session, target_mode, "Could not leave combat because the mode transition was rejected."):
		return
	if result_type == "defeat":
		_on_player_death()
	else:
		if result_type == "victory" and dungeon_completed:
			var clear_title = "Dungeon Cleared"
			var clear_message = "The dungeon boss has been defeated.\nYou can now leave the dungeon from the current room."
			if not sigil_claim_result.is_empty():
				clear_title = str(sigil_claim_result.get("title", clear_title))
				clear_message = str(sigil_claim_result.get("message", clear_message))
			if reward_dialog_text != "":
				clear_message += "\n\nRewards:\n%s" % reward_dialog_text
			_event_dialog.show_message(
				clear_title,
				clear_message
			)
			var clear_status = "The dungeon boss is defeated. You can now leave the dungeon."
			if not sigil_claim_result.is_empty():
				clear_status = str(sigil_claim_result.get("status_text", clear_status))
			if reward_summary != "":
				clear_status += " %s" % reward_summary
			_set_status(clear_status)
		else:
			if reward_dialog_text != "":
				_event_dialog.show_message("Loot Recovered", reward_dialog_text)
			_set_status(status_text if reward_summary == "" else "%s %s" % [status_text, reward_summary])
	_sync_combat_view()

func _resolve_completed_sigil_anchor(dungeon_state: Dictionary) -> Dictionary:
	if str(dungeon_state.get("goal_role", "")) != "sigil_anchor":
		return {}
	var sigil_id = str(dungeon_state.get("sigil_type", "")).strip_edges()
	if sigil_id == "":
		return {}
	if bool(dungeon_state.get("sigil_claimed", false)):
		return {}

	var world_goal = SessionStore.get_world_goal()
	var sigil_state = WorldGoalRules.get_sigil_state(world_goal, sigil_id)
	if sigil_state.is_empty() or bool(sigil_state.get("claimed", false)):
		return {}

	world_goal = WorldGoalRules.mark_guardian_defeated(world_goal, sigil_id)
	world_goal = WorldGoalRules.claim_sigil(world_goal, sigil_id, {
		"boon_id": str(dungeon_state.get("boon_id", sigil_state.get("boon_id", "")))
	})

	var updated_dungeon = dungeon_state.duplicate(true)
	updated_dungeon["sigil_claimed"] = true
	var sigil_label = str(sigil_state.get("label", sigil_id.capitalize()))
	var guardian_name = str(dungeon_state.get("guardian_name", "")).strip_edges()
	if guardian_name == "":
		guardian_name = "the guardian"
	var boon_label = _prettify_progress_token(str(updated_dungeon.get("boon_id", sigil_state.get("boon_id", ""))))
	return {
		"dungeon_state": updated_dungeon,
		"world_goal": world_goal,
		"title": "%s Claimed" % sigil_label,
		"message": "At the heart of %s, %s falls.\n\nYou claim the %s.\nPermanent boon unlocked: %s." % [
			str(updated_dungeon.get("name", "the dungeon")),
			guardian_name,
			sigil_label,
			boon_label,
		],
		"status_text": "You claimed the %s." % sigil_label,
	}

func _prettify_progress_token(token: String) -> String:
	var cleaned = token.strip_edges().replace("_", " ")
	if cleaned == "":
		return "Unknown Boon"
	return cleaned.capitalize()

func _apply_post_combat_rewards(character: Dictionary, combat_state: Dictionary, dungeon_state: Dictionary, segment_id: String, result_type: String) -> Dictionary:
	var updated_character = ItemRules.normalize_character_state(character)
	var updated_dungeon = dungeon_state.duplicate(true)
	if result_type != "victory":
		return {
			"character": updated_character,
			"dungeon_state": updated_dungeon,
			"summary": "",
			"dialog_text": "",
		}

	var rewards := {
		"coins": 0,
		"reputation": 0,
		"keys": 0,
		"torches": 0,
		"healing": 0,
	}
	var reward_lines: Array[String] = []
	var defeated_monsters: Array = combat_state.get("enemy_side", {}).get("monsters", []).duplicate(true)
	var killed_count = 0
	var in_dungeon = not updated_dungeon.is_empty() and segment_id != ""
	for monster in defeated_monsters:
		if int(monster.get("hp", 0)) > 0:
			continue
		killed_count += 1
		var monster_name = str(monster.get("name", "Monster"))
		var traits: Array = monster.get("traits", []).duplicate(true)
		var base_coin_reward = _get_monster_coin_reward(monster)
		if base_coin_reward > 0:
			rewards["coins"] += base_coin_reward
			reward_lines.append("Defeating %s yields %d coin%s." % [monster_name, base_coin_reward, "" if base_coin_reward == 1 else "s"])
		if traits.has("Loot"):
			var loot_roll = randi() % 6 + 1
			if loot_roll == 6:
				rewards["reputation"] += 1
				reward_lines.append("%s also carried proof of your victory. Gain 1 reputation." % monster_name)
			elif loot_roll == 5:
				if in_dungeon:
					rewards["keys"] += 1
					reward_lines.append("%s also dropped 1 key." % monster_name)
				else:
					rewards["coins"] += 1
					reward_lines.append("%s also dropped salvage worth 1 coin." % monster_name)
			else:
				rewards["coins"] += 1
				reward_lines.append("%s also dropped 1 extra coin." % monster_name)
		if _character_has_tag("coin_on_kill_except_undead") and not traits.has("Undead"):
			rewards["coins"] += 1
			reward_lines.append("%s yielded 1 bonus coin from your class ability." % monster_name)

	var post_fight_effects: Array = combat_state.get("player_side", {}).get("temporary_effects", []).duplicate(true)
	for effect in post_fight_effects:
		match str(effect.get("type", "")):
			"post_fight_heal_per_kill":
				rewards["healing"] += int(effect.get("amount", 0)) * killed_count
			"post_fight_torches_per_kill":
				rewards["torches"] += int(effect.get("amount", 0)) * killed_count

	var segment = updated_dungeon.get("segments", {}).get(segment_id, {})
	var boss_reputation_reward = int(segment.get("boss_reputation_reward", segment.get("boss_treasure_count", 0)))
	if boss_reputation_reward > 0:
		rewards["reputation"] += boss_reputation_reward
		reward_lines.append("Defeating the boss spreads your name. Gain %d reputation." % boss_reputation_reward)

	if int(rewards.get("coins", 0)) > 0:
		updated_character = CharacterRules.change_numeric_value(updated_character, "coins", int(rewards.get("coins", 0)), 0)
	if int(rewards.get("keys", 0)) > 0:
		updated_dungeon["keys"] = int(updated_dungeon.get("keys", 0)) + int(rewards.get("keys", 0))
	if int(rewards.get("torches", 0)) > 0:
		updated_character = CharacterRules.change_numeric_value(updated_character, "torches", int(rewards.get("torches", 0)), 0)
		reward_lines.append("Your post-fight magic restores %d torch%s." % [int(rewards.get("torches", 0)), "" if int(rewards.get("torches", 0)) == 1 else "es"])
	if int(rewards.get("healing", 0)) > 0:
		var hp_before = int(updated_character.get("hp", 0))
		updated_character["hp"] = mini(int(updated_character.get("hp_max", 0)), hp_before + int(rewards.get("healing", 0)))
		var healed_amount = int(updated_character.get("hp", 0)) - hp_before
		if healed_amount > 0:
			reward_lines.append("Your post-fight magic restores %d HP." % healed_amount)

	var summary_parts: Array[String] = []
	if int(rewards.get("coins", 0)) > 0:
		summary_parts.append("+%d coin%s" % [int(rewards.get("coins", 0)), "" if int(rewards.get("coins", 0)) == 1 else "s"])
	if int(rewards.get("reputation", 0)) > 0:
		summary_parts.append("+%d reputation" % int(rewards.get("reputation", 0)))
	if int(rewards.get("keys", 0)) > 0:
		summary_parts.append("+%d key%s" % [int(rewards.get("keys", 0)), "" if int(rewards.get("keys", 0)) == 1 else "s"])
	if int(rewards.get("torches", 0)) > 0:
		summary_parts.append("+%d torch%s" % [int(rewards.get("torches", 0)), "" if int(rewards.get("torches", 0)) == 1 else "es"])
	if not summary_parts.is_empty():
		if in_dungeon:
			updated_dungeon = DungeonStateService.append_dungeon_log(updated_dungeon, {
				"type": "reward",
				"text": "You recover %s from the encounter." % ", ".join(summary_parts)
			})

	return {
		"character": updated_character,
		"dungeon_state": updated_dungeon,
		"summary": "" if summary_parts.is_empty() else "Rewards: %s." % ", ".join(summary_parts),
		"dialog_text": "\n".join(reward_lines),
		"reputation_delta": int(rewards.get("reputation", 0)),
	}

func _get_monster_coin_reward(monster: Dictionary) -> int:
	var hp_max = int(monster.get("hp_max", monster.get("hp", 0)))
	var damage = int(monster.get("damage", 0))
	var reward = 1
	if hp_max >= 10 or damage >= 4:
		reward += 1
	if hp_max >= 20 or damage >= 6:
		reward += 1
	return reward

func _start_dungeon_segment_combat(dungeon_state: Dictionary, segment: Dictionary, fallback_status: String, encounter_context: Dictionary = {}) -> bool:
	if dungeon_state.is_empty() or segment.is_empty():
		return false

	var encounter = segment.get("encounter", {})
	if bool(encounter.get("cleared", true)):
		return false

	var monsters: Array = encounter.get("monsters", []).duplicate(true)
	if monsters.is_empty():
		return false

	var updated_session = CombatStateService.start_combat(
		SessionStore.export_session_state(),
		str(dungeon_state.get("id", "")),
		str(segment.get("id", "")),
		monsters,
		{
			"allies": CombatRules.get_persistent_allies(_character, true),
			"can_escape": true,
			"terrain": str(dungeon_state.get("type", "Dungeon")),
			"event_name": "%s - %s" % [str(dungeon_state.get("name", "Dungeon")), str(segment.get("title", "Encounter"))],
			"door_broken": bool(encounter_context.get("door_broken", false)),
			"silent_entry_succeeded": bool(encounter_context.get("silent_entry_succeeded", false)),
			"trap_triggered_on_entry": bool(encounter_context.get("trap_triggered_on_entry", false)),
		}
	)
	if not _import_session_if_mode(updated_session, ModeController.MODE_COMBAT, "Could not open combat mode for this dungeon encounter."):
		return false
	if _apply_precombat_sigil_effects("Iron Sigil", str(encounter.get("summary", fallback_status))):
		return true
	if _resolve_opening_enemy_turn("Encounter: %s." % str(encounter.get("summary", fallback_status))):
		return true
	_sync_combat_view()
	_set_status("Encounter: %s." % str(encounter.get("summary", fallback_status)))
	return true

func _apply_precombat_sigil_effects(_source_label: String, encounter_label: String) -> bool:
	var world_goal = SessionStore.get_world_goal()
	var iron_sigil = WorldGoalRules.get_sigil_state(world_goal, "iron")
	if iron_sigil.is_empty() or not bool(iron_sigil.get("claimed", false)) or not bool(iron_sigil.get("boon_enabled", false)):
		return false
	var combat_state = SessionStore.get_combat_state()
	if combat_state.is_empty():
		return false
	var dungeon_id = str(combat_state.get("dungeon_id", ""))
	if dungeon_id == "":
		return false
	if not WorldGoalRules.iron_sigil_applies_to_dungeon(world_goal, dungeon_id):
		return false
	var iron_result = CombatRules.apply_iron_sigil_opening(combat_state)
	combat_state = iron_result.get("combat_state", combat_state)
	var context: Dictionary = combat_state.get("context", {}).duplicate(true)
	var lines: Array[String] = []
	lines.append("The Iron Sigil flares over the field.")
	for line in iron_result.get("removed_lines", []):
		lines.append(str(line))
	lines.append("Every foe suffers 1 opening wound.")
	lines.append("Your first attack this battle will deal double final damage.")
	context["sigil_notice_title"] = "Iron Sigil"
	context["sigil_notice"] = "\n".join(lines)
	combat_state["context"] = context
	SessionStore.set_combat_state(combat_state)

	if bool(iron_result.get("applied", false)):
		_set_status("The Iron Sigil passes judgement over %s." % encounter_label)

	if CombatRules.is_victory(combat_state):
		_finish_combat("victory", "The Iron Sigil annihilated the encounter before it could properly begin.")
		return true
	return false

func _on_player_death(title_text: String = "Character Death", message: String = "Your character has died.\n\nYou can start a new game or load a save.") -> void:
	_event_dialog.show_message(title_text, message)

func _on_move_requested(coord: Vector2i) -> void:
	_hex_map.move_character(coord)

func _on_city_action_requested(action_id: String, coord: Vector2i, data: Dictionary) -> void:
	if _character.get("position", Vector2i.ZERO) != coord:
		_event_dialog.show_warning("You must stand on that city hex to perform city actions.")
		return
	var live_hex_data = _hex_map.get_hex_data(coord)
	var location = str(live_hex_data.get("location", data.get("location", "")))
	if location == "" or not GameData.check_race_affinity(str(_character.get("race", "")), location):
		_event_dialog.show_warning("You cannot trade or perform city actions here.")
		return
	var action_result = CityRules.apply_action(_character, action_id, {
		"location": location,
		"borders_water": bool(data.get("borders_water", live_hex_data.get("borders_water", false))),
		"coord": coord,
		"world_goal": SessionStore.get_world_goal(),
		"reputation": SessionStore.get_reputation_state(),
		"world_intel": SessionStore.get_world_intel()
	})
	if not bool(action_result.get("success", false)):
		_event_dialog.show_warning(str(action_result.get("message", "That action failed.")))
		return
	if bool(action_result.get("open_dialogue", false)):
		_open_city_loremaster_dialog(location, coord)
		return
	_apply_character_state(action_result.get("character", _character))
	_sync_session_world_state()
	if str(action_result.get("dialog_text", "")).strip_edges() != "":
		_event_dialog.show_message("Trade Completed", str(action_result.get("dialog_text", "")))
	_set_status(str(action_result.get("message", "City action completed.")))

func _on_hex_metadata_changed(coord: Vector2i, updates: Dictionary) -> void:
	var updated = _hex_map.update_hex_metadata(coord, updates)
	_cell_detail_panel.show_hex(coord, updated)
	var progressed_story = _resolve_world_clue_progress(coord, updated, "metadata")
	_sync_session_world_state()
	if not progressed_story:
		_set_status("Saved notes for hex %s,%s." % [coord.x, coord.y])

func _on_character_updated(character: Dictionary) -> void:
	if SessionStore.get_mode() == ModeController.MODE_COMBAT:
		var combat_state = SessionStore.get_combat_state()
		if not combat_state.is_empty():
			var updated_combat_state = combat_state.duplicate(true)
			var player_side = updated_combat_state.get("player_side", {}).duplicate(true)
			player_side["character_snapshot"] = character.duplicate(true)
			updated_combat_state["player_side"] = player_side
			SessionStore.set_combat_state(updated_combat_state)
			_apply_character_state(character)
			_sync_combat_view()
			return
	_apply_character_state(character)
	_sync_session_world_state()

func _sync_journal_panel() -> void:
	if _journal_panel == null or not _journal_panel.has_method("setup"):
		return
	_journal_panel.setup(
		SessionStore.get_world_goal(),
		SessionStore.get_reputation_state(),
		SessionStore.get_world_intel()
	)

func _open_city_loremaster_dialog(location: String, coord: Vector2i) -> void:
	var npc = NPCService.build_city_loremaster(location, coord)
	SessionStore.upsert_npc_state(npc)
	SessionStore.mark_npc_met(str(npc.get("id", "")))
	var payload = DialogueRules.build_dialogue_payload(npc, {
		"world_goal": SessionStore.get_world_goal(),
		"reputation": SessionStore.get_reputation_state(),
		"world_intel": SessionStore.get_world_intel()
	})
	if _npc_dialog and _npc_dialog.has_method("show_dialogue"):
		_npc_dialog.show_dialogue(payload)
	_set_status("Talking to %s." % str(npc.get("name", "the local loremaster")))

func _apply_seeded_world_hexes(seed_hexes: Array) -> void:
	for entry in seed_hexes:
		if not (entry is Dictionary):
			continue
		var coord = entry.get("coord", null)
		if not (coord is Vector2i):
			continue
		_hex_map.seed_planned_hex(coord, entry.get("data", {}))

func _resolve_world_goal_follow_up_for_dialog(npc: Dictionary, proposed_world_goal: Dictionary, proposed_world_intel: Dictionary, sigil_id: String) -> Dictionary:
	if str(npc.get("role", "")) != "loremaster":
		return {}

	var sigil_state = WorldGoalRules.get_sigil_state(proposed_world_goal, sigil_id)
	if sigil_state.is_empty():
		return {}
	if str(sigil_state.get("anchor_dungeon_id", "")).strip_edges() != "":
		return {}
	if not WorldGoalRules.has_sigil_clue_type(proposed_world_goal, sigil_id, "knowledge"):
		return {}
	if not sigil_state.get("trail_plan", {}).is_empty():
		return {}

	var source_hex = npc.get("current_hex", null)
	if not (source_hex is Vector2i):
		return {}
	var coord := source_hex as Vector2i
	var planning = SigilTrailRules.ensure_trail(
		proposed_world_goal,
		_hex_map.get_all_hex_data(),
		coord,
		_climate,
		sigil_id
	)
	var updated_world_goal = planning.get("world_goal", proposed_world_goal).duplicate(true)
	var plan: Dictionary = planning.get("trail_plan", {}).duplicate(true)
	_apply_seeded_world_hexes(planning.get("seed_hexes", []))
	_sync_session_world_state()
	var updated_world_intel = WorldIntelRules.upsert_entry(
		proposed_world_intel,
		WorldIntelRules.BUCKET_RUMORS,
		SigilTrailRules.build_region_intel(sigil_id, plan)
	)
	var follow_up = SigilTrailRules.build_knowledge_follow_up(sigil_id, plan)
	var immediate_progress = _resolve_existing_trail_progress(updated_world_goal, updated_world_intel, sigil_id, plan)
	updated_world_goal = immediate_progress.get("world_goal", updated_world_goal).duplicate(true)
	updated_world_intel = immediate_progress.get("world_intel", updated_world_intel).duplicate(true)
	return {
		"world_goal": updated_world_goal,
		"world_intel": updated_world_intel,
		"body_append": _append_optional_text(
			str(follow_up.get("body_append", "")),
			str(immediate_progress.get("body_append", ""))
		),
		"status_append": _append_optional_status(
			str(follow_up.get("status_append", "")),
			str(immediate_progress.get("status_append", ""))
		),
	}

func _resolve_existing_trail_progress(world_goal: Dictionary, world_intel: Dictionary, sigil_id: String, trail_plan: Dictionary) -> Dictionary:
	var updated_world_goal = world_goal.duplicate(true)
	var updated_world_intel = world_intel.duplicate(true)
	var body_append := ""
	var status_append := ""

	var geography_hex = trail_plan.get("geography_hex", null)
	if geography_hex is Vector2i and not WorldGoalRules.has_sigil_clue_type(updated_world_goal, sigil_id, "geography"):
		var geography_data = _hex_map.get_hex_data(geography_hex)
		if str(geography_data.get("state", "unknown")) == "revealed":
			updated_world_goal = WorldGoalRules.grant_sigil_clue(updated_world_goal, sigil_id, {
				"id": "%s_geography_%d_%d" % [sigil_id, geography_hex.x, geography_hex.y],
				"clue_type": "geography",
				"source": "world_pattern",
				"summary": str(trail_plan.get("region_hint_summary", "")),
			})
			var geography_discovery = SigilTrailRules.build_geography_discovery(sigil_id, trail_plan)
			body_append = _append_optional_text(body_append, str(geography_discovery.get("message", "")))
			status_append = _append_optional_status(status_append, str(geography_discovery.get("status_text", "")))

	var artifact_hex = trail_plan.get("artifact_hex", null)
	if artifact_hex is Vector2i and not WorldGoalRules.has_sigil_clue_type(updated_world_goal, sigil_id, "artifact"):
		var artifact_data = _hex_map.get_hex_data(artifact_hex)
		if str(artifact_data.get("location", "")) == "Ruins" and str(artifact_data.get("dungeon_type", "")).strip_edges() != "":
			updated_world_goal = WorldGoalRules.grant_sigil_clue(updated_world_goal, sigil_id, {
				"id": "%s_artifact_%d_%d" % [sigil_id, artifact_hex.x, artifact_hex.y],
				"clue_type": "artifact",
				"source": "ruins_relic",
				"summary": "A relic recovered from the marked ruin names the sealed gate.",
			})
			var artifact_discovery = SigilTrailRules.build_artifact_discovery(sigil_id, trail_plan)
			body_append = _append_optional_text(body_append, str(artifact_discovery.get("message", "")))
			status_append = _append_optional_status(status_append, str(artifact_discovery.get("status_text", "")))

	var sigil_after = WorldGoalRules.get_sigil_state(updated_world_goal, sigil_id)
	var found_types: Array = sigil_after.get("clue_types_found", []).duplicate(true)
	var required_types: Array = sigil_after.get("required_clue_types", []).duplicate(true)
	var has_all_required = true
	for required_type in required_types:
		if not found_types.has(required_type):
			has_all_required = false
			break
	if has_all_required and str(sigil_after.get("anchor_dungeon_id", "")).strip_edges() == "":
		var anchor_resolution = _unlock_sigil_anchor_from_trail(updated_world_goal, updated_world_intel, sigil_id)
		updated_world_goal = anchor_resolution.get("world_goal", updated_world_goal).duplicate(true)
		updated_world_intel = anchor_resolution.get("world_intel", updated_world_intel).duplicate(true)
		body_append = _append_optional_text(body_append, str(anchor_resolution.get("message", "")))
		status_append = _append_optional_status(status_append, str(anchor_resolution.get("status_text", "")))

	return {
		"world_goal": updated_world_goal,
		"world_intel": updated_world_intel,
		"body_append": body_append,
		"status_append": status_append,
	}

func _build_sigil_anchor_lead(sigil_id: String, coord: Vector2i, hex_data: Dictionary, sigil_state: Dictionary) -> Dictionary:
	var trail_plan: Dictionary = sigil_state.get("trail_plan", {}).duplicate(true)
	var terrain = str(hex_data.get("terrain", "plain"))
	var location = str(hex_data.get("location", ""))
	var dungeon_type = str(trail_plan.get("anchor_dungeon_type", ""))
	if dungeon_type == "":
		dungeon_type = "Citadel" if location.ends_with("Fortress") or terrain == "mountain" else "Prison"
	var lead = DungeonStateService.create_dungeon_lead(coord, coord, dungeon_type, "sigil_anchor", location)
	lead["name"] = str(trail_plan.get("anchor_name", "")).strip_edges()
	if lead["name"] == "":
		match sigil_id:
			"grave":
				lead["name"] = "The Drowned Necropolis"
			"rift":
				lead["name"] = "The Rift Anchor Laboratory"
			_:
				lead["name"] = "The Iron Warden Citadel" if dungeon_type == "Citadel" else "The Iron Warden Gaol"
	lead["goal_role"] = "sigil_anchor"
	lead["sigil_type"] = sigil_id
	lead["guardian_id"] = str(sigil_state.get("guardian_id", ""))
	lead["guardian_name"] = _prettify_progress_token(str(sigil_state.get("guardian_id", "guardian")))
	lead["boon_id"] = str(sigil_state.get("boon_id", "supply_discipline"))
	return lead

func _resolve_world_clue_progress(coord: Vector2i, data: Dictionary, trigger: String) -> bool:
	for sigil_id in ["iron", "grave", "rift"]:
		if _resolve_single_sigil_world_clue_progress(sigil_id, coord, data, trigger):
			return true
	return false

func _resolve_single_sigil_world_clue_progress(sigil_id: String, coord: Vector2i, data: Dictionary, trigger: String) -> bool:
	var world_goal = SessionStore.get_world_goal()
	var sigil = WorldGoalRules.get_sigil_state(world_goal, sigil_id)
	if sigil.is_empty() or bool(sigil.get("claimed", false)):
		return false
	var trail_plan: Dictionary = sigil.get("trail_plan", {}).duplicate(true)
	if trail_plan.is_empty():
		return false

	var updated_world_goal = world_goal.duplicate(true)
	var updated_world_intel = SessionStore.get_world_intel()
	var popup_title := ""
	var popup_message := ""
	var status_text := ""
	var clue_granted = false

	if not WorldGoalRules.has_sigil_clue_type(updated_world_goal, sigil_id, "geography") and trigger == "reveal" and SigilTrailRules.is_geography_hex(sigil_id, trail_plan, coord):
		updated_world_goal = WorldGoalRules.grant_sigil_clue(updated_world_goal, sigil_id, {
			"id": "%s_geography_%d_%d" % [sigil_id, coord.x, coord.y],
			"clue_type": "geography",
			"source": "world_pattern",
			"summary": str(trail_plan.get("region_hint_summary", "")),
		})
		var discovery = SigilTrailRules.build_geography_discovery(sigil_id, trail_plan)
		popup_title = str(discovery.get("title", "Clue Found"))
		popup_message = str(discovery.get("message", ""))
		status_text = str(discovery.get("status_text", ""))
		clue_granted = true
	elif not WorldGoalRules.has_sigil_clue_type(updated_world_goal, sigil_id, "artifact") and trigger == "metadata" and SigilTrailRules.is_artifact_hex(sigil_id, trail_plan, coord):
		if str(data.get("location", "")) == "Ruins" and str(data.get("dungeon_type", "")).strip_edges() != "":
			updated_world_goal = WorldGoalRules.grant_sigil_clue(updated_world_goal, sigil_id, {
				"id": "%s_artifact_%d_%d" % [sigil_id, coord.x, coord.y],
				"clue_type": "artifact",
				"source": "ruins_relic",
				"summary": "A relic recovered from the marked ruin names the sealed gate.",
			})
			var discovery = SigilTrailRules.build_artifact_discovery(sigil_id, trail_plan)
			popup_title = str(discovery.get("title", "Clue Found"))
			popup_message = str(discovery.get("message", ""))
			status_text = str(discovery.get("status_text", ""))
			clue_granted = true

	if not clue_granted:
		return false

	var sigil_after = WorldGoalRules.get_sigil_state(updated_world_goal, sigil_id)
	var found_types: Array = sigil_after.get("clue_types_found", []).duplicate(true)
	var required_types: Array = sigil_after.get("required_clue_types", []).duplicate(true)
	var has_all_required = true
	for required_type in required_types:
		if not found_types.has(required_type):
			has_all_required = false
			break
	if has_all_required and str(sigil_after.get("anchor_dungeon_id", "")).strip_edges() == "":
		var anchor_resolution = _unlock_sigil_anchor_from_trail(updated_world_goal, updated_world_intel, sigil_id)
		updated_world_goal = anchor_resolution.get("world_goal", updated_world_goal).duplicate(true)
		updated_world_intel = anchor_resolution.get("world_intel", updated_world_intel).duplicate(true)
		popup_message = _append_optional_text(popup_message, str(anchor_resolution.get("message", "")))
		status_text = _append_optional_status(status_text, str(anchor_resolution.get("status_text", "")))

	SessionStore.update_world_goal(updated_world_goal)
	SessionStore.update_world_intel(updated_world_intel)
	_sync_session_world_state()
	if popup_title.strip_edges() != "" and popup_message.strip_edges() != "":
		_event_dialog.show_message(popup_title, popup_message)
	if status_text.strip_edges() != "":
		_set_status(status_text)
	return true

func _unlock_sigil_anchor_from_trail(world_goal: Dictionary, world_intel: Dictionary, sigil_id: String) -> Dictionary:
	var sigil_state = WorldGoalRules.get_sigil_state(world_goal, sigil_id)
	var trail_plan: Dictionary = sigil_state.get("trail_plan", {}).duplicate(true)
	var anchor_hex = SigilTrailRules.get_anchor_hex(trail_plan)
	if not (anchor_hex is Vector2i):
		return {
			"world_goal": world_goal,
			"world_intel": world_intel,
			"message": "",
			"status_text": "",
		}

	var planned_anchor_data = _find_seeded_hex_data_for_coord(trail_plan, anchor_hex)
	if not planned_anchor_data.is_empty():
		_hex_map.seed_planned_hex(anchor_hex, planned_anchor_data)
	var revealed_anchor = _hex_map.reveal_hex(anchor_hex)
	var lead = _build_sigil_anchor_lead(sigil_id, anchor_hex, revealed_anchor, sigil_state)
	var dungeon_state = SessionStore.get_dungeon_state(str(lead.get("id", "")))
	if dungeon_state.is_empty():
		dungeon_state = DungeonStateService.create_dungeon_state(lead)
	SessionStore.add_known_dungeon(lead)
	SessionStore.upsert_dungeon_state(dungeon_state)
	var updated_hex = _hex_map.update_hex_metadata(anchor_hex, {
		"dungeon_id": lead.get("id", ""),
		"dungeon_name": lead.get("name", ""),
		"dungeon_type": lead.get("type", ""),
		"goal_role": lead.get("goal_role", ""),
		"sigil_type": lead.get("sigil_type", ""),
		"guardian_id": lead.get("guardian_id", ""),
		"guardian_name": lead.get("guardian_name", ""),
		"boon_id": lead.get("boon_id", ""),
		"status_tag": "goal",
	})
	if _character.get("position", Vector2i.ZERO) == anchor_hex:
		_cell_detail_panel.show_hex(anchor_hex, updated_hex)

	var updated_world_goal = WorldGoalRules.unlock_anchor_dungeon(world_goal, sigil_id, lead)
	var updated_world_intel = WorldIntelRules.upsert_entry(
		world_intel,
		WorldIntelRules.BUCKET_POI_MARKERS,
		SigilTrailRules.build_anchor_intel(sigil_id, trail_plan, anchor_hex)
	)
	return {
		"world_goal": updated_world_goal,
		"world_intel": updated_world_intel,
		"message": "The final evidence fixes the last approach.\n\nThe exact entrance to %s has been marked on your map." % str(lead.get("name", "the hidden anchor")),
		"status_text": "The %s anchor dungeon has been revealed in the distance." % _prettify_progress_token("%s sigil" % sigil_id),
	}

func _find_seeded_hex_data_for_coord(trail_plan: Dictionary, coord: Vector2i) -> Dictionary:
	for entry in trail_plan.get("seed_hexes", []):
		if not (entry is Dictionary):
			continue
		var entry_coord = entry.get("coord", null)
		if entry_coord is Vector2i and entry_coord == coord:
			return entry.get("data", {}).duplicate(true)
	return {}

func _append_optional_text(base_text: String, extra_text: String) -> String:
	var base = base_text.strip_edges()
	var extra = extra_text.strip_edges()
	if base == "":
		return extra
	if extra == "":
		return base
	return "%s\n\n%s" % [base, extra]

func _append_optional_status(base_text: String, extra_text: String) -> String:
	var base = base_text.strip_edges()
	var extra = extra_text.strip_edges()
	if base == "":
		return extra
	if extra == "":
		return base
	return "%s %s" % [base, extra]

func _on_npc_dialog_topic_selected(npc_id: String, topic_id: String) -> void:
	var npc = SessionStore.get_npc_by_id(npc_id)
	if npc.is_empty():
		return
	var previous_world_goal = SessionStore.get_world_goal()
	var resolution = DialogueRules.resolve_topic(npc, topic_id, {
		"world_goal": previous_world_goal,
		"reputation": SessionStore.get_reputation_state(),
		"world_intel": SessionStore.get_world_intel()
	})
	if resolution.has("world_goal"):
		var follow_up = _resolve_world_goal_follow_up_for_dialog(
			npc,
			resolution.get("world_goal", {}),
			resolution.get("world_intel", {}),
			str(resolution.get("sigil_id", "iron"))
		)
		if not follow_up.is_empty():
			resolution["world_goal"] = follow_up.get("world_goal", resolution.get("world_goal", {}))
			resolution["world_intel"] = follow_up.get("world_intel", resolution.get("world_intel", {}))
			resolution["body_text"] = _append_optional_text(
				str(resolution.get("body_text", "")),
				str(follow_up.get("body_append", ""))
			)
			resolution["status_text"] = _append_optional_status(
				str(resolution.get("status_text", "")),
				str(follow_up.get("status_append", ""))
			)
	if resolution.has("world_goal"):
		SessionStore.update_world_goal(resolution.get("world_goal", {}))
	if resolution.has("reputation"):
		SessionStore.update_reputation(resolution.get("reputation", {}))
	if resolution.has("world_intel"):
		SessionStore.update_world_intel(resolution.get("world_intel", {}))
	if _npc_dialog and _npc_dialog.has_method("show_dialogue"):
		var payload = DialogueRules.build_dialogue_payload(npc, {
			"world_goal": SessionStore.get_world_goal(),
			"reputation": SessionStore.get_reputation_state(),
			"world_intel": SessionStore.get_world_intel()
		})
		payload["body_text"] = str(resolution.get("body_text", payload.get("body_text", "")))
		_npc_dialog.show_dialogue(payload)
	_set_status(str(resolution.get("status_text", "Conversation updated.")))

func _release_non_text_focus() -> void:
	var focus_owner = get_viewport().gui_get_focus_owner()
	if focus_owner == null:
		return
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return
	if get_viewport().has_method("gui_release_focus"):
		get_viewport().gui_release_focus()
	if focus_owner.has_method("release_focus"):
		focus_owner.release_focus()

func _on_climate_changed(idx: int) -> void:
	_climate = "hot" if idx == 0 else "cold"
	_hex_map.set_climate(_climate)
	_sync_session_world_state()
	_set_status("Climate changed to %s. Newly revealed hexes will use that terrain table." % ("Hot" if _climate == "hot" else "Cold"))

func _on_ui_scale_changed(idx: int) -> void:
	_apply_ui_scale(UI_SCALE_OPTIONS[idx]["value"])

func _on_go_home() -> void:
	_hex_map.go_to_start()

func _on_new_game() -> void:
	var dialog = DialogFactory.create_confirmation(
		get_tree().root,
		"New Game",
		"Start a new game? Unsaved map and character progress will be lost.",
		"Start New Game",
		"Cancel",
		_ui_scale,
		Vector2(560, 220)
	)
	dialog.confirmed.connect(_show_new_char_dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	UIControlScaler.popup_center_scaled(dialog, Vector2(560, 220), _ui_scale)

func _on_save() -> void:
	if _character.is_empty():
		_event_dialog.show_warning("There is no active game to save.")
		return
	_sync_session_world_state()
	SaveSystem.save(_hex_map.get_all_hex_data(), _character, _climate, SessionStore.export_session_state())
	_set_status("Game saved.")

func _on_load() -> void:
	var save_data = SaveSystem.load_game()
	if save_data == null:
		_event_dialog.show_warning("No save file was found.")
		return
	_start_game_from_save(save_data)

func _set_status(text: String) -> void:
	if _status_label:
		_status_label.text = text

func _build_character_ability_text() -> String:
	return CharacterRules.build_ability_text(_character)

func _find_dungeon_exit(segment: Dictionary, exit_id: String) -> Dictionary:
	for exit_data in segment.get("exits", []):
		if str(exit_data.get("id", "")) == exit_id:
			return exit_data.duplicate(true)
	return {}

func _character_has_tag(tag_name: String) -> bool:
	var tag_sources = [
		GameData.find_race_definition(str(_character.get("race", ""))),
		GameData.find_class_definition(str(_character.get("class", "")))
	]
	for source in tag_sources:
		for tag in source.get("tags", []):
			if str(tag) == tag_name:
				return true
	return false

func _handle_dungeon_darkness_after_move(character_state: Dictionary, entered_segment: Dictionary) -> bool:
	if int(character_state.get("torches", 0)) > 0:
		return false
	if bool(entered_segment.get("flags", {}).get("is_entrance", false)):
		_set_status("Your last torch burns out at the entrance.")
		return false
	if _character_has_tag("can_leave_dungeon_without_torches"):
		_event_dialog.show_warning("Your last torch goes out.\n\nAs a Miner, you may still retreat and leave the dungeon, but you should not advance deeper.")
		_set_status("Out of torches. Retreat to the entrance.")
		return false
	_on_player_death(
		"Consumed By Darkness",
		"Your last torch dies out in the depths of the dungeon.\n\nThe darkness devours you."
	)
	return true

func _transition_to_dungeon_mode(dungeon_id: String) -> bool:
	var previous_active_dungeon = SessionStore.get_active_dungeon_id()
	var previous_mode = SessionStore.get_mode()
	SessionStore.set_active_dungeon(dungeon_id)
	SessionStore.set_mode(ModeController.MODE_DUNGEON, {"active_dungeon_id": dungeon_id})
	if SessionStore.get_mode() == ModeController.MODE_DUNGEON and SessionStore.get_active_dungeon_id() == dungeon_id:
		return true
	SessionStore.set_active_dungeon(previous_active_dungeon)
	if SessionStore.get_mode() != previous_mode:
		SessionStore.set_mode(previous_mode, {"active_dungeon_id": previous_active_dungeon})
	return false

func _import_session_if_mode(session_state: Dictionary, expected_mode: String, failure_message: String) -> bool:
	var normalized_expected = ModeController.normalize_mode(expected_mode)
	var actual_mode = ModeController.normalize_mode(str(session_state.get("mode", ModeController.MODE_WORLD)))
	if actual_mode != normalized_expected:
		if failure_message != "":
			_event_dialog.show_warning(failure_message)
		return false
	SessionStore.import_session_state(session_state)
	return true
