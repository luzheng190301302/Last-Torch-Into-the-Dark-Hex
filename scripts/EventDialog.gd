extends AcceptDialog
## EventDialog - shared popup for events, warnings, and location results.

const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")

signal special_action_confirmed(action_type: String, data: Dictionary)

var _body_label: RichTextLabel
var _ui_scale: float = 1.0

func _ready() -> void:
	title = "Event"
	ok_button_text = "OK"
	_build_custom_body()
	set_ui_scale(GameData.get_ui_scale())

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	UIControlScaler.apply_dialog_scale(self, _ui_scale, 12, 16)
	if _body_label:
		_body_label.add_theme_font_size_override("normal_font_size", UIControlScaler.scale_font_size(12, scale))
		_body_label.custom_minimum_size = Vector2(360, 120) * scale

func show_travel_event(event_dict: Dictionary, terrain: String) -> void:
	if event_dict == null or event_dict.is_empty():
		return

	title = "Travel Event"
	var combat_rules = GameData.get_combat_rules()
	var text = "[%s]\n\n" % GameData.terrain_zh(terrain)
	text += "Encounter: %s\n" % event_dict.get("event", "Unknown event")

	if event_dict.has("hp"):
		text += "HP: %d   Damage: %d\n" % [event_dict["hp"], event_dict.get("dmg", 0)]
		var traits = event_dict.get("traits", [])
		if not traits.is_empty():
			text += "Traits: %s\n" % ", ".join(traits)
			text += "%s" % _format_trait_rules(traits)
		text += "\nCombat Rules Summary:\n"
		text += "- Initiative: %s\n" % ("You attack first only if you opened the door quietly." if combat_rules.get("initiative", {}).get("player_attacks_first_if", "") != "" else "Use standard initiative.")
		text += "- Monster Attack: all living monster damage is added together.\n"
		text += "- Spell Casting: casting a spell uses your attack turn.\n"
		text += "- Combat system implementation is in progress."
	elif event_dict.has("effect"):
		text += "\nEffect: %s" % event_dict["effect"]

	_show_text(text, Vector2(560, 320))

func show_warning(message: String) -> void:
	title = "Warning"
	_show_text(message, Vector2(520, 220))

func show_safe_travel(terrain: String) -> void:
	title = "Safe Travel"
	_show_text("You travel through %s without incident." % GameData.terrain_zh(terrain), Vector2(480, 180))

func show_special_location(location: String, roll: int) -> bool:
	title = "Special Location"
	var survived = true
	var text = ""

	match location:
		"Thin Ice":
			if roll == 1:
				text = "Thin Ice! Roll: %d\n\nThe ice breaks beneath you.\n\nYou die in freezing water." % roll
				survived = false
			else:
				text = "Thin Ice! Roll: %d\n\nYou cross the weak ice safely." % roll
		"Oasis":
			if roll <= 4:
				text = "Oasis? Roll: %d\n\nIt was only a mirage." % roll
			else:
				text = "Oasis! Roll: %d\n\nYou find real water and recover all HP." % roll
		"Reef":
			if roll == 1:
				text = "Reef! Roll: %d\n\nYour vessel runs aground. Lose 1 provision." % roll
			elif roll >= 3:
				text = "Reef! Roll: %d\n\nYou discover an underwater cave." % roll
			else:
				text = "Reef! Roll: %d\n\nYou steer around the rocks safely." % roll
		_:
			text = "%s\nRoll: %d" % [location, roll]

	_show_text(text, Vector2(560, 280))
	return survived

func show_portal_result(roll: int, effect: String) -> void:
	title = "Portal Activated"
	_show_text("3d6 roll: %d\n\n%s" % [roll, effect], Vector2(600, 300))

func show_dungeon_torch_warning(torches_left: int) -> void:
	title = "Enter Dungeon"
	if torches_left <= 0:
		_show_text("You have no torches left.\n\nDungeon exploration in the dark is extremely dangerous.\n(Full dungeon logic is not implemented yet.)", Vector2(560, 260))
	else:
		_show_text("Entering the dungeon costs 1 torch.\nTorches remaining: %d\n\n(Full dungeon logic is not implemented yet.)" % torches_left, Vector2(560, 260))

func show_message(title_text: String, message: String) -> void:
	title = title_text
	_show_text(message, Vector2(560, 280))

func _build_custom_body() -> void:
	dialog_text = ""
	var content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(content)

	_body_label = RichTextLabel.new()
	_body_label.bbcode_enabled = false
	_body_label.fit_content = false
	_body_label.scroll_active = true
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIControlScaler.set_base_min_size(_body_label, Vector2(360, 120))
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(_body_label, 12)
	content.add_child(_body_label)

func _show_text(text: String, base_size: Vector2) -> void:
	if _body_label:
		_body_label.text = text
	set_ui_scale(GameData.get_ui_scale())
	UIControlScaler.popup_center_scaled(self, base_size, GameData.get_ui_scale())

func _format_trait_rules(traits: Array) -> String:
	var lines: Array[String] = []
	for trait_name in traits:
		var trait_data = GameData.get_monster_trait(str(trait_name))
		var rules_text = trait_data.get("rules_text", "")
		if rules_text != "":
			lines.append("- %s: %s" % [trait_name, rules_text])
	if lines.is_empty():
		return ""
	return "\nTrait Rules:\n%s\n" % "\n".join(lines)
