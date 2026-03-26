extends Node2D
## Main — root scene controller.
## Builds the entire UI in code, wires all signals, manages game flow.

var _hex_map: Node2D
var _character_panel: ScrollContainer
var _cell_detail_panel: PanelContainer
var _event_dialog: AcceptDialog
var _new_char_dialog: Window
var _climate_btn: OptionButton
var _status_label: Label

var _character: Dictionary = {}
var _climate: String = "hot"

func _ready() -> void:
	_build_scene_tree()
	_connect_signals()
	_check_startup()

# ---------------------------------------------------------------------------
# Scene tree construction
# ---------------------------------------------------------------------------

func _build_scene_tree() -> void:
	# Dark background
	var bg = ColorRect.new()
	bg.color = Color("#0D0D1A")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.z_index = -10
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# --- HexMap (full screen background layer) ---
	var HexMapScript = load("res://scripts/HexMap.gd")
	_hex_map = Node2D.new()
	_hex_map.set_script(HexMapScript)
	_hex_map.name = "HexMap"
	add_child(_hex_map)

	# --- UI CanvasLayer (overlaid on top of map) ---
	var ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)

	# Top bar
	_build_top_bar(ui_root)

	# Right panel
	_build_right_panel(ui_root)

	# Dialogs
	_build_dialogs(ui_root)

func _build_top_bar(parent: Control) -> void:
	var top_bar = PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.custom_minimum_size = Vector2(0, 44)
	parent.add_child(top_bar)

	var hbox = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(hbox)

	var title = Label.new()
	title.text = "⬡ NoteQuest 地图"
	title.add_theme_font_size_override("font_size", 15)
	title.modulate = Color("#FFD700")
	hbox.add_child(title)

	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	# Climate toggle
	var climate_label = Label.new()
	climate_label.text = "气候："
	hbox.add_child(climate_label)
	_climate_btn = OptionButton.new()
	_climate_btn.add_item("热带")
	_climate_btn.add_item("寒冷")
	_climate_btn.item_selected.connect(_on_climate_changed)
	hbox.add_child(_climate_btn)

	_add_top_btn(hbox, "⌂ 回起点", _on_go_home)
	_add_top_btn(hbox, "＋ 新游戏", _on_new_game)
	_add_top_btn(hbox, "💾 存档", _on_save)
	_add_top_btn(hbox, "📂 读档", _on_load)

	# Status bar (bottom of top bar — via separate label)
	_status_label = Label.new()
	_status_label.text = ""
	_status_label.modulate = Color("#AAAAFF")
	_status_label.add_theme_font_size_override("font_size", 11)
	hbox.add_child(_status_label)

func _add_top_btn(parent: Control, text: String, callback: Callable) -> void:
	var btn = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(80, 0)
	btn.pressed.connect(callback)
	parent.add_child(btn)

func _build_right_panel(parent: Control) -> void:
	var right_panel = PanelContainer.new()
	right_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right_panel.custom_minimum_size = Vector2(310, 0)
	# Offset from top to leave room for top bar
	right_panel.offset_top = 44
	right_panel.offset_left = -310
	parent.add_child(right_panel)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(vbox)

	# Character panel
	var CharPanelScript = load("res://scripts/CharacterPanel.gd")
	_character_panel = ScrollContainer.new()
	_character_panel.set_script(CharPanelScript)
	_character_panel.name = "CharacterPanel"
	_character_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_character_panel)

	vbox.add_child(HSeparator.new())

	# Cell detail panel
	var CellDetailScript = load("res://scripts/CellDetailPanel.gd")
	_cell_detail_panel = PanelContainer.new()
	_cell_detail_panel.set_script(CellDetailScript)
	_cell_detail_panel.name = "CellDetailPanel"
	_cell_detail_panel.custom_minimum_size = Vector2(0, 260)
	vbox.add_child(_cell_detail_panel)

func _build_dialogs(parent: Control) -> void:
	# Event dialog
	var EventDialogScript = load("res://scripts/EventDialog.gd")
	_event_dialog = AcceptDialog.new()
	_event_dialog.set_script(EventDialogScript)
	_event_dialog.name = "EventDialog"
	parent.add_child(_event_dialog)

	# New character dialog
	var NewCharScript = load("res://scripts/NewCharacterDialog.gd")
	_new_char_dialog = Window.new()
	_new_char_dialog.set_script(NewCharScript)
	_new_char_dialog.name = "NewCharacterDialog"
	parent.add_child(_new_char_dialog)

# ---------------------------------------------------------------------------
# Signal connections
# ---------------------------------------------------------------------------

func _connect_signals() -> void:
	_hex_map.hex_selected.connect(_on_hex_selected)
	_hex_map.hex_revealed.connect(_on_hex_revealed)
	_hex_map.character_moved.connect(_on_character_moved)

	_cell_detail_panel.move_requested.connect(_on_move_requested)
	_character_panel.character_updated.connect(_on_character_updated)
	_new_char_dialog.character_created.connect(_on_character_created)

# ---------------------------------------------------------------------------
# Startup
# ---------------------------------------------------------------------------

func _check_startup() -> void:
	if SaveSystem.has_save():
		var dialog = ConfirmationDialog.new()
		dialog.title = "欢迎回来"
		dialog.dialog_text = "检测到存档，是否读取上次游戏？"
		dialog.ok_button_text = "读取存档"
		dialog.cancel_button_text = "新游戏"
		get_tree().root.add_child(dialog)
		dialog.confirmed.connect(_on_load)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(_show_new_char_dialog)
		dialog.canceled.connect(dialog.queue_free)
		dialog.popup_centered(Vector2(320, 160))
	else:
		_show_new_char_dialog()

func _show_new_char_dialog() -> void:
	_new_char_dialog.popup_centered(Vector2(480, 520))

# ---------------------------------------------------------------------------
# Game flow
# ---------------------------------------------------------------------------

func _on_character_created(character: Dictionary) -> void:
	_character = character
	_climate = "hot"
	_climate_btn.select(0)
	_character_panel.setup(_character)
	_cell_detail_panel.set_player_race(_character.get("race", "Human"))
	_hex_map.init_map(_climate)
	_set_status("新游戏开始！探索起始格周围的未知领域。")

func _start_game_from_save(save_data: Dictionary) -> void:
	_character = save_data["character"]
	_climate = save_data.get("climate", "hot")
	_climate_btn.select(0 if _climate == "hot" else 1)
	_character_panel.setup(_character)
	_cell_detail_panel.set_player_race(_character.get("race", "Human"))
	var char_pos = _character.get("position", Vector2i.ZERO)
	_hex_map.load_map(save_data["hex_data"], char_pos, _climate)
	_set_status("存档读取成功！继续你的冒险。")

# ---------------------------------------------------------------------------
# HexMap signals
# ---------------------------------------------------------------------------

func _on_hex_selected(coord: Vector2i, data: Dictionary) -> void:
	_cell_detail_panel.show_hex(coord, data)

func _on_hex_revealed(coord: Vector2i, data: Dictionary) -> void:
	var location = data.get("location", "")
	var loc_zh = GameData.location_zh(location) if location != "" else ""
	if loc_zh != "":
		_set_status("发现：%s（%s）" % [GameData.terrain_zh(data.get("terrain", "")), loc_zh])
	else:
		_set_status("揭开：%s" % GameData.terrain_zh(data.get("terrain", "")))

func _on_character_moved(coord: Vector2i, result: Dictionary) -> void:
	if not result.get("moved", false):
		var reason = result.get("reason", "")
		if reason == "water":
			_event_dialog.show_warning("无法移动到水域格子！\n（需要拥有船只才能在水域移动）")
		return

	var cost = result.get("cost", 0)
	var terrain = _hex_map.get_hex_data(coord).get("terrain", "plain")

	# Deduct provisions
	var current_provisions = _character.get("provisions", 0)
	var deficit = max(0, cost - current_provisions)
	_character["provisions"] = max(0, current_provisions - cost)

	if deficit > 0:
		var current_hp = _character.get("hp", 0)
		_character["hp"] = max(0, current_hp - deficit)
		_event_dialog.show_warning("口粮不足！\n消耗 %d 份口粮，但只有 %d 份。\n损失 %d HP！\n\n剩余HP：%d" % [
			cost, current_provisions, deficit, _character["hp"]
		])
		if _character["hp"] <= 0:
			_on_player_death()

	_character["position"] = coord
	_character_panel.setup(_character)

	# Handle special locations
	var location = _hex_map.get_hex_data(coord).get("location", "")
	if location != "":
		_handle_location_arrival(location, coord, terrain)
	elif result.get("event") != null:
		_event_dialog.show_travel_event(result["event"], terrain)
	else:
		_set_status("移动到 %s（消耗%d口粮）" % [GameData.terrain_zh(terrain), cost])

func _handle_location_arrival(location: String, coord: Vector2i, terrain: String) -> void:
	var special_rule = GameData.get_special_location_rule(location)

	match location:
		"Thin Ice":
			var roll = randi() % 6 + 1
			var survived = _event_dialog.show_special_location(location, roll)
			if not survived:
				_on_player_death()
		"Oasis":
			var roll = randi() % 6 + 1
			_event_dialog.show_special_location(location, roll)
			if roll >= 5:
				_character["hp"] = _character.get("hp_max", 20)
				_character_panel.setup(_character)
		"Reef":
			var roll = randi() % 6 + 1
			_event_dialog.show_special_location(location, roll)
			if roll == 1:
				_character["provisions"] = max(0, _character.get("provisions", 0) - 1)
				_character_panel.setup(_character)
		"Portal":
			var portal = GameData.roll_portal()
			_event_dialog.show_portal_result(portal["roll"], portal["effect"])
		"Rocks":
			_event_dialog.show_warning("此处是礁石，无法通行！")
			# Move character back
			_hex_map.teleport_character(_character.get("position", Vector2i.ZERO))
		"Ruins":
			_event_dialog.show_message("废墟", "你到达了废墟。\n可以在格子详情面板中探索废墟地牢类型。\n\n进入地牢需消耗1支火把。")
			_consume_torch_for_dungeon()
		"Volcano":
			_event_dialog.show_message("火山", "你到达了火山！\n内有火山洞穴。进入地牢需消耗1支火把。")
			_consume_torch_for_dungeon()
		_:
			# City or fortress
			if location.ends_with("City") or location.ends_with("Fortress"):
				var loc_zh = GameData.location_zh(location)
				var allowed = GameData.check_race_affinity(_character.get("race", "Human"), location)
				if not allowed:
					_event_dialog.show_warning("你的种族（%s）被%s拒之门外！" % [
						GameData.race_zh(_character.get("race", "")), loc_zh
					])
				else:
					_set_status("到达 %s，可在右侧面板查看城市行动。" % loc_zh)

func _consume_torch_for_dungeon() -> void:
	var torches = _character.get("torches", 0)
	_event_dialog.show_dungeon_torch_warning(torches)
	if torches > 0:
		_character["torches"] = torches - 1
		_character_panel.setup(_character)

func _on_player_death() -> void:
	_event_dialog.show_message("☠ 角色死亡", "你的角色已经死亡！\n\n你可以开始新游戏或读取存档。")

# ---------------------------------------------------------------------------
# Panel signals
# ---------------------------------------------------------------------------

func _on_move_requested(coord: Vector2i) -> void:
	var result = _hex_map.move_character(coord)
	# character_moved signal will fire and handle the rest

func _on_character_updated(character: Dictionary) -> void:
	_character = character

# ---------------------------------------------------------------------------
# Top bar buttons
# ---------------------------------------------------------------------------

func _on_climate_changed(idx: int) -> void:
	_climate = "hot" if idx == 0 else "cold"
	_hex_map.set_climate(_climate)
	_set_status("气候切换为：%s（影响新揭开格子的地形生成）" % ("热带" if _climate == "hot" else "寒冷"))

func _on_go_home() -> void:
	_hex_map.go_to_start()

func _on_new_game() -> void:
	var dialog = ConfirmationDialog.new()
	dialog.title = "新游戏"
	dialog.dialog_text = "确定要开始新游戏吗？\n当前地图和角色数据将会丢失（未保存的话）。"
	dialog.ok_button_text = "确定"
	dialog.cancel_button_text = "取消"
	get_tree().root.add_child(dialog)
	dialog.confirmed.connect(_show_new_char_dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2(340, 160))

func _on_save() -> void:
	if _character.is_empty():
		_event_dialog.show_warning("没有进行中的游戏可以保存！")
		return
	SaveSystem.save(_hex_map.get_all_hex_data(), _character, _climate)
	_set_status("游戏已保存！")

func _on_load() -> void:
	var save_data = SaveSystem.load_game()
	if save_data == null:
		_event_dialog.show_warning("没有找到存档文件！")
		return
	_start_game_from_save(save_data)

# ---------------------------------------------------------------------------
# Utility
# ---------------------------------------------------------------------------

func _set_status(text: String) -> void:
	if _status_label:
		_status_label.text = "  " + text
