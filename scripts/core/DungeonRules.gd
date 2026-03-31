extends RefCounted
## DungeonRules - shared helpers for dungeon discovery and standardized dungeon metadata.

static func roll_city_dungeon_lead(terrain: String) -> Dictionary:
	var dungeon_type = GameData.roll_dungeon_type(terrain)
	return _build_dungeon_result(dungeon_type, "city_lead")

static func roll_ruins_dungeon_lead(terrain: String) -> Dictionary:
	var dungeon_type = GameData.roll_ruins_dungeon(terrain)
	return _build_dungeon_result(dungeon_type, "ruins")

static func build_dungeon_summary(dungeon_type: String) -> String:
	var template = resolve_dungeon_template(dungeon_type)
	if template.is_empty():
		return dungeon_type

	var lines: Array[String] = []
	lines.append(dungeon_type)
	var entrance = template.get("entrance", "")
	if entrance != "":
		lines.append("")
		lines.append(entrance)
	var special_rules = template.get("special_rules", [])
	if not special_rules.is_empty():
		lines.append("")
		lines.append("Special Rules:")
		for rule_text in special_rules:
			lines.append("- %s" % rule_text)
	return "\n".join(lines)

static func build_dungeon_name(dungeon_type: String) -> String:
	var rules = GameData.get_dungeon_generation_rules()
	var generator = rules.get("world_discovery", {}).get("name_generator", {})
	if generator.is_empty():
		return dungeon_type

	var part_1 = generator.get("part_1", {}).get(_roll_3d6_key(), "")
	var part_3 = generator.get("part_3", {}).get(_roll_3d6_key(), "")
	var part_4 = generator.get("part_4", {}).get(_roll_3d6_key(), "")
	var parts: Array[String] = []
	if part_1 != "":
		parts.append(part_1)
	parts.append(dungeon_type)
	if part_3 != "":
		parts.append(part_3)
	if part_4 != "":
		parts.append(part_4)
	return " ".join(parts)

static func _build_dungeon_result(dungeon_type: String, source: String) -> Dictionary:
	return {
		"type": dungeon_type,
		"name": build_dungeon_name(dungeon_type),
		"source": source,
		"template": resolve_dungeon_template(dungeon_type)
	}

static func _roll_3d6_key() -> String:
	return str((randi() % 6 + 1) + (randi() % 6 + 1) + (randi() % 6 + 1))

static func resolve_dungeon_template(dungeon_type: String) -> Dictionary:
	var template = GameData.get_dungeon_template(dungeon_type).duplicate(true)
	if template.is_empty():
		return {}

	var base_template_name = template.get("base_template", "")
	if base_template_name == "":
		return template

	var base_template = resolve_dungeon_template(base_template_name)
	if base_template.is_empty():
		return template

	for key in template.keys():
		if key == "special_rules" and base_template.has(key):
			var merged_rules: Array = base_template[key].duplicate(true)
			merged_rules.append_array(template[key])
			base_template[key] = merged_rules
		else:
			base_template[key] = template[key]
	return base_template
