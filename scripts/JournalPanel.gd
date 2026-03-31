extends ScrollContainer
## JournalPanel - campaign goals, reputation, and world intel summary.

const UIControlScaler = preload("res://scripts/core/UIControlScaler.gd")
const UICardBuilder = preload("res://scripts/core/UICardBuilder.gd")
const UIModeTheme = preload("res://scripts/core/UIModeTheme.gd")

var _world_goal: Dictionary = {}
var _reputation: Dictionary = {}
var _world_intel: Dictionary = {}
var _ui_scale: float = 1.0

var _root_box: VBoxContainer
var _story_stage_label: Label
var _world_heart_label: Label
var _claimed_boons_label: Label
var _sigils_container: VBoxContainer
var _global_reputation_label: Label
var _faction_reputation_container: VBoxContainer
var _intel_summary_label: Label
var _rumor_container: VBoxContainer
var _hazard_container: VBoxContainer
var _extra_dungeon_container: VBoxContainer

func _ready() -> void:
	_build_ui()
	set_ui_scale(GameData.get_ui_scale())
	update_display()

func setup(world_goal: Dictionary, reputation: Dictionary, world_intel: Dictionary) -> void:
	_world_goal = world_goal.duplicate(true)
	_reputation = reputation.duplicate(true)
	_world_intel = world_intel.duplicate(true)
	update_display()

func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	UIControlScaler.apply_scale_recursive(self, _ui_scale)
	custom_minimum_size = Vector2.ZERO

func update_display() -> void:
	_refresh_campaign_section()
	_refresh_reputation_section()
	_refresh_intel_section()
	UIControlScaler.apply_scale_recursive(self, _ui_scale)

func _build_ui() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var root_margin = MarginContainer.new()
	root_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root_margin)

	_root_box = VBoxContainer.new()
	_root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_root_box.add_theme_constant_override("separation", 10)
	root_margin.add_child(_root_box)

	var header = Label.new()
	header.text = "Journal"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.modulate = UIModeTheme.COLOR_TITLE
	UIControlScaler.set_base_font_size(header, UIModeTheme.FONT_SIZE_SECTION)
	_root_box.add_child(header)

	var campaign_card = UICardBuilder.create_card("Campaign")
	_root_box.add_child(campaign_card.get("panel"))
	var campaign_content = campaign_card.get("content") as VBoxContainer

	_story_stage_label = _make_label("Story Stage: Intro", UIModeTheme.COLOR_SUBTITLE)
	campaign_content.add_child(_story_stage_label)
	_world_heart_label = _make_label("World Heart: Sealed", UIModeTheme.COLOR_ACTION)
	campaign_content.add_child(_world_heart_label)
	_claimed_boons_label = _make_label("Claimed Boons: None", UIModeTheme.COLOR_INFO)
	_claimed_boons_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	campaign_content.add_child(_claimed_boons_label)
	_sigils_container = VBoxContainer.new()
	_sigils_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sigils_container.add_theme_constant_override("separation", 6)
	campaign_content.add_child(_sigils_container)

	var reputation_card = UICardBuilder.create_card("Reputation")
	_root_box.add_child(reputation_card.get("panel"))
	var reputation_content = reputation_card.get("content") as VBoxContainer

	_global_reputation_label = _make_label("Global: 0 (neutral)", Color.WHITE)
	reputation_content.add_child(_global_reputation_label)
	_faction_reputation_container = VBoxContainer.new()
	_faction_reputation_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faction_reputation_container.add_theme_constant_override("separation", 4)
	reputation_content.add_child(_faction_reputation_container)

	var intel_card = UICardBuilder.create_card("World Intel")
	_root_box.add_child(intel_card.get("panel"))
	var intel_content = intel_card.get("content") as VBoxContainer

	_intel_summary_label = _make_label("No rumors or hazard reports yet.", UIModeTheme.COLOR_INFO)
	_intel_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intel_content.add_child(_intel_summary_label)

	var rumors_title = _make_section_label("Rumors")
	intel_content.add_child(rumors_title)
	_rumor_container = VBoxContainer.new()
	_rumor_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rumor_container.add_theme_constant_override("separation", 3)
	intel_content.add_child(_rumor_container)

	var hazards_title = _make_section_label("Hazards")
	intel_content.add_child(hazards_title)
	_hazard_container = VBoxContainer.new()
	_hazard_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hazard_container.add_theme_constant_override("separation", 3)
	intel_content.add_child(_hazard_container)

	var dungeons_title = _make_section_label("Extra Dungeons")
	intel_content.add_child(dungeons_title)
	_extra_dungeon_container = VBoxContainer.new()
	_extra_dungeon_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_extra_dungeon_container.add_theme_constant_override("separation", 3)
	intel_content.add_child(_extra_dungeon_container)

func _refresh_campaign_section() -> void:
	var stage = str(_world_goal.get("main_story_stage", "intro")).replace("_", " ").capitalize()
	_story_stage_label.text = "Story Stage: %s" % stage

	var world_heart_status = str(_world_goal.get("world_heart_status", "sealed")).replace("_", " ")
	var world_heart_hex = _world_goal.get("world_heart_hex", null)
	var world_heart_text = "World Heart: %s" % world_heart_status.capitalize()
	if world_heart_hex != null:
		world_heart_text += " at %s" % _format_hex(world_heart_hex)
	_world_heart_label.text = world_heart_text
	_world_heart_label.modulate = _color_for_story_status(str(_world_goal.get("world_heart_status", "sealed")))

	var boons: Array = _world_goal.get("claimed_boons", []).duplicate(true)
	_claimed_boons_label.text = "Claimed Boons: %s" % ("None" if boons.is_empty() else ", ".join(boons))

	_clear_container(_sigils_container)
	var sigils = _world_goal.get("sigils", {})
	if sigils.is_empty():
		_sigils_container.add_child(_make_label("No sigil progress tracked yet.", UIModeTheme.COLOR_HINT))
		return

	for sigil_id in ["iron", "grave", "rift"]:
		var sigil = sigils.get(sigil_id, {})
		if sigil.is_empty():
			continue
		_sigils_container.add_child(_build_sigil_card(sigil_id, sigil))

func _refresh_reputation_section() -> void:
	var global_score = int(_reputation.get("global", 0))
	var global_band = _reaction_band(global_score)
	_global_reputation_label.text = "Global: %d (%s)" % [global_score, global_band]
	_global_reputation_label.modulate = _color_for_reputation(global_score)

	_clear_container(_faction_reputation_container)
	var factions = _reputation.get("factions", {})
	if factions.is_empty():
		_faction_reputation_container.add_child(_make_label("No faction reputation tracked yet.", UIModeTheme.COLOR_HINT))
		return

	for faction_id in factions.keys():
		var value = int(factions.get(faction_id, 0))
		var label = _make_label("%s: %d (%s)" % [_prettify_id(faction_id), value, _reaction_band(value)], _color_for_reputation(value))
		_faction_reputation_container.add_child(label)

func _refresh_intel_section() -> void:
	var rumors: Array = _world_intel.get("rumors", []).duplicate(true)
	var hazards: Array = _world_intel.get("hazards", []).duplicate(true)
	var extra_dungeons: Array = _world_intel.get("known_extra_dungeons", []).duplicate(true)
	_intel_summary_label.text = "Rumors: %d   Hazards: %d   Extra Dungeons: %d" % [rumors.size(), hazards.size(), extra_dungeons.size()]

	_refresh_intel_bucket(_rumor_container, rumors, "No rumors recorded.")
	_refresh_intel_bucket(_hazard_container, hazards, "No hazard warnings recorded.")
	_refresh_intel_bucket(_extra_dungeon_container, extra_dungeons, "No extra dungeon leads recorded.")

func _refresh_intel_bucket(container: VBoxContainer, entries: Array, empty_text: String) -> void:
	_clear_container(container)
	if entries.is_empty():
		container.add_child(_make_label(empty_text, UIModeTheme.COLOR_HINT))
		return

	var max_entries = mini(entries.size(), 5)
	for i in range(max_entries):
		var entry = entries[i]
		container.add_child(_make_label(_summarize_intel_entry(entry), Color.WHITE))

func _build_sigil_card(sigil_id: String, sigil: Dictionary) -> PanelContainer:
	var card = UICardBuilder.create_card(_prettify_id(sigil.get("label", sigil_id)), {
		"title_font_size": UIModeTheme.FONT_SIZE_BODY,
		"margin": 8,
	})
	var content = card.get("content") as VBoxContainer
	content.add_child(_make_label("Status: %s" % _prettify_id(str(sigil.get("status", "hidden"))), _color_for_story_status(str(sigil.get("status", "hidden")))))
	content.add_child(_make_label("Clues: %d / %d" % [int(sigil.get("clues_found", 0)), int(sigil.get("required_clues", 2))], Color.WHITE))
	var clue_types_found: Array = sigil.get("clue_types_found", []).duplicate(true)
	var evidence_labels: Array[String] = []
	for clue_type in sigil.get("required_clue_types", []):
		var label = _prettify_id(str(clue_type))
		evidence_labels.append("%s%s" % [label, " [x]" if clue_types_found.has(clue_type) else " [ ]"])
	if not evidence_labels.is_empty():
		content.add_child(_make_label("Evidence: %s" % ", ".join(evidence_labels), UIModeTheme.COLOR_INFO))
	var trail_plan: Dictionary = sigil.get("trail_plan", {}).duplicate(true)
	var region_hint = str(trail_plan.get("region_hint_summary", "")).strip_edges()
	if region_hint != "":
		content.add_child(_make_label("Trail: %s" % region_hint, UIModeTheme.COLOR_HINT))
	var anchor_name = str(sigil.get("anchor_dungeon_name", "")).strip_edges()
	if anchor_name == "":
		anchor_name = "Unknown"
	content.add_child(_make_label("Anchor Dungeon: %s" % anchor_name, UIModeTheme.COLOR_INFO))
	content.add_child(_make_label("Guardian Defeated: %s" % ("Yes" if bool(sigil.get("guardian_defeated", false)) else "No"), UIModeTheme.COLOR_INFO))
	return card.get("panel") as PanelContainer

func _summarize_intel_entry(entry) -> String:
	if entry is Dictionary:
		if str(entry.get("summary", "")).strip_edges() != "":
			return "- %s" % str(entry.get("summary", ""))
		if str(entry.get("name", "")).strip_edges() != "":
			var result = "- %s" % str(entry.get("name", ""))
			if entry.has("coord"):
				result += " at %s" % _format_hex(entry.get("coord", null))
			return result
		if str(entry.get("id", "")).strip_edges() != "":
			return "- %s" % _prettify_id(str(entry.get("id", "")))
	return "- %s" % str(entry)

func _make_label(text: String, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.modulate = color
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIControlScaler.set_base_font_size(label, UIModeTheme.FONT_SIZE_BODY)
	return label

func _make_section_label(text: String) -> Label:
	var label = Label.new()
	label.text = text
	label.modulate = UIModeTheme.COLOR_SUBTITLE
	UIControlScaler.set_base_font_size(label, UIModeTheme.FONT_SIZE_SECTION)
	return label

func _clear_container(container: VBoxContainer) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func _reaction_band(score: int) -> String:
	if score >= 60:
		return "revered"
	if score >= 25:
		return "trusted"
	if score <= -60:
		return "hunted"
	if score <= -25:
		return "distrusted"
	return "neutral"

func _color_for_reputation(score: int) -> Color:
	if score >= 25:
		return UIModeTheme.COLOR_SUCCESS
	if score <= -25:
		return UIModeTheme.COLOR_DANGER
	return Color.WHITE

func _color_for_story_status(status: String) -> Color:
	match status:
		"claimed", "completed", "revealed":
			return UIModeTheme.COLOR_SUCCESS
		"ready_to_reveal", "access_open", "lead_discovered":
			return UIModeTheme.COLOR_ACTION
		"rumored":
			return UIModeTheme.COLOR_WARNING
		_:
			return UIModeTheme.COLOR_INFO

func _prettify_id(value) -> String:
	return str(value).replace("_", " ").capitalize()

func _format_hex(value) -> String:
	if value == null:
		return "unknown"
	if value is Vector2i:
		return "%d,%d" % [value.x, value.y]
	if value is Array and value.size() >= 2:
		return "%s,%s" % [str(value[0]), str(value[1])]
	if value is Dictionary and value.has("x") and value.has("y"):
		return "%s,%s" % [str(value.get("x", 0)), str(value.get("y", 0))]
	return str(value)
