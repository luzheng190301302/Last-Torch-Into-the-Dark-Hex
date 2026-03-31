extends RefCounted
## CharacterRules - shared helpers for character creation and state mutation.

const ItemRules = preload("res://scripts/core/ItemRules.gd")

static func create_character(name_text: String, race_data: Dictionary, class_data: Dictionary) -> Dictionary:
	var starting_resources = GameData.get_starting_resources()
	var hp_max = int(race_data.get("hp", 0)) + int(class_data.get("hp_bonus", 0))
	var stripped_name = name_text.strip_edges()
	var character_name = "Adventurer"
	if stripped_name != "":
		character_name = stripped_name
	var character = {
		"name": character_name,
		"race": race_data.get("name", ""),
		"class": class_data.get("name", ""),
		"hp": hp_max,
		"hp_max": hp_max,
		"torches": starting_resources.get("torches", 10),
		"coins": starting_resources.get("coins", 0),
		"treasures": 0,
		"provisions": starting_resources.get("provisions", 20),
		"has_boat": false,
		"position": Vector2i.ZERO,
		"inventory": [],
		"spells": build_starting_spells(race_data, class_data),
		"armor": build_default_armor(),
		"equipment": {
			"weapon": ItemRules.create_item_instance_from_definition(class_data.get("starting_weapon", {"id": "short_sword", "name": "Short Sword", "kind": "weapon", "damage": "1d6", "hands": 1})),
			"armor": {},
			"accessories": []
		},
		"active_effects": []
	}
	return ItemRules.normalize_character_state(character)

static func build_default_armor() -> Dictionary:
	var armor := {}
	for piece in GameData.get_armor_pieces():
		armor[piece["name"]] = 0
	return armor

static func build_starting_spells(race_data: Dictionary, class_data: Dictionary) -> Array:
	var spells: Array = []
	var spell_count = int(race_data.get("starting_random_basic_spells", 0))
	spell_count = max(spell_count, int(class_data.get("starting_random_basic_spells", 0)))

	for spell_entry in race_data.get("starting_spell_uses", []):
		add_spell_uses(spells, spell_entry.get("name", ""), int(spell_entry.get("uses", 0)))

	for spell_entry in class_data.get("starting_spell_uses", []):
		add_spell_uses(spells, spell_entry.get("name", ""), int(spell_entry.get("uses", 0)))

	var all_spells = GameData.get_basic_spells()
	if spell_count > 0 and not all_spells.is_empty():
		for i in range(spell_count):
			var spell = all_spells[randi() % all_spells.size()]
			add_spell_uses(spells, spell.get("name", ""), 1)

	return spells

static func add_spell_uses(spells: Array, spell_name: String, uses: int) -> void:
	spell_name = GameData.canonical_spell_name(spell_name)
	if spell_name == "" or uses <= 0:
		return
	for existing in spells:
		if existing["name"] == spell_name:
			existing["uses_left"] += uses
			existing["max_uses"] = int(existing.get("max_uses", existing.get("uses_left", 0))) + uses
			return
	spells.append({"name": spell_name, "uses_left": uses, "max_uses": uses})

static func format_weapon_text(weapon_data) -> String:
	if weapon_data is Dictionary:
		var weapon_name = weapon_data.get("name", "Unknown Weapon")
		var damage = weapon_data.get("damage", "")
		if damage == "":
			return weapon_name
		return "%s (%s damage)" % [weapon_name, damage]
	if weapon_data is String:
		return weapon_data
	return "Unknown Weapon"

static func clone_character(character: Dictionary) -> Dictionary:
	return ItemRules.normalize_character_state(character)

static func change_numeric_value(character: Dictionary, key: String, delta: int, min_value: int = 0, max_value: Variant = null) -> Dictionary:
	var updated = clone_character(character)
	var current_value = int(updated.get(key, 0))
	var next_value = current_value + delta
	if max_value != null:
		next_value = mini(next_value, int(max_value))
	updated[key] = maxi(min_value, next_value)
	return updated

static func change_armor_value(character: Dictionary, piece_name: String, delta: int, max_hp: int) -> Dictionary:
	var updated = clone_character(character)
	var equipment = updated.get("equipment", {}).duplicate(true)
	var armor_slots = equipment.get("armor", {}).duplicate(true)
	var armor_item = armor_slots.get(piece_name, {}).duplicate(true)
	if armor_item.is_empty():
		var definition = GameData.find_item_definition_by_name(piece_name)
		if definition.is_empty():
			definition = {
				"id": piece_name.to_lower(),
				"name": piece_name,
				"kind": "armor",
				"slot": piece_name,
				"max_hp": max_hp
			}
		armor_item = ItemRules.create_item_instance_from_definition(definition)
	var current_hp = int(armor_item.get("current_hp", max_hp))
	armor_item["current_hp"] = clampi(current_hp + delta, 0, int(armor_item.get("max_hp", max_hp)))
	armor_slots[piece_name] = armor_item
	equipment["armor"] = armor_slots
	updated["equipment"] = equipment
	return ItemRules.normalize_character_state(updated)

static func add_inventory_item(character: Dictionary, item_name: String, max_items: int) -> Dictionary:
	var normalized_name = item_name.strip_edges()
	if normalized_name == "":
		return clone_character(character)
	var definition = GameData.find_item_definition_by_name(normalized_name)
	if not definition.is_empty():
		return ItemRules.add_definition_to_inventory(character, str(definition.get("id", "")), max_items)
	return ItemRules.add_item_to_inventory(character, {
		"definition_id": "custom_%s" % normalized_name.to_lower().replace(" ", "_"),
		"name": normalized_name,
		"kind": "utility",
		"effects": [],
		"tags": []
	}, max_items)

static func remove_inventory_index(character: Dictionary, index: int) -> Dictionary:
	return ItemRules.remove_inventory_index(character, index)

static func add_spell(character: Dictionary, spell_name: String, uses: int = 1) -> Dictionary:
	var updated = clone_character(character)
	var spells: Array = updated.get("spells", []).duplicate(true)
	add_spell_uses(spells, spell_name.strip_edges(), uses)
	updated["spells"] = spells
	return updated

static func consume_spell_use(character: Dictionary, spell_name: String) -> Dictionary:
	var updated = clone_character(character)
	var spells: Array = updated.get("spells", []).duplicate(true)
	spell_name = GameData.canonical_spell_name(spell_name)
	for i in range(spells.size()):
		if spells[i]["name"] == spell_name:
			spells[i]["uses_left"] = max(0, int(spells[i].get("uses_left", 0)) - 1)
			break
	updated["spells"] = spells
	return ItemRules.normalize_character_state(updated)

static func use_spell_out_of_combat(character: Dictionary, spell_name: String) -> Dictionary:
	var updated = clone_character(character)
	var normalized_name = GameData.canonical_spell_name(spell_name)
	if not GameData.spell_supports_timing(normalized_name, "non_combat"):
		return updated
	var spell_definition = GameData.get_spell_definition(normalized_name)
	if spell_definition.is_empty():
		return updated
	var used = false
	for effect in spell_definition.get("effects", []):
		match str(effect.get("type", "")):
			"heal_self":
				updated["hp"] = mini(int(updated.get("hp_max", 0)), int(updated.get("hp", 0)) + int(effect.get("amount", 0)))
				used = true
			"gain_provisions":
				var amount = int(effect.get("amount", 0))
				if str(effect.get("amount_roll", "")) == "2d6":
					amount = (randi() % 6 + 1) + (randi() % 6 + 1)
				updated["provisions"] = max(0, int(updated.get("provisions", 0)) + amount)
				used = true
			"restore_spell_use":
				updated["spells"] = _restore_one_other_spell_use(updated.get("spells", []), normalized_name)
				used = true
			"create_light_source":
				updated["torches"] = max(0, int(updated.get("torches", 0)) + int(effect.get("torch_value", 1)))
				used = true
			"create_temporary_armor":
				updated = _upsert_active_effect(updated, {
					"type": "magic_shield",
					"amount": int(effect.get("hp", 0)),
					"duration": str(effect.get("duration", "")),
					"source": normalized_name,
				}, true)
				used = true
			"summon_ally":
				if str(effect.get("duration", "")) == "until_exit_dungeon":
					updated = _append_active_effect(updated, {
						"type": "summoned_ally",
						"ally": effect.get("ally", {}).duplicate(true),
						"duration": "until_exit_dungeon",
						"source": normalized_name,
					})
					used = true
	if used:
		return consume_spell_use(updated, normalized_name)
	return updated

static func remove_active_effects_by_duration(character: Dictionary, durations: Array) -> Dictionary:
	var updated = clone_character(character)
	var kept_effects: Array = []
	for effect in updated.get("active_effects", []):
		if durations.has(str(effect.get("duration", ""))):
			continue
		kept_effects.append(effect.duplicate(true))
	updated["active_effects"] = kept_effects
	return ItemRules.normalize_character_state(updated)

static func _append_active_effect(character: Dictionary, effect: Dictionary) -> Dictionary:
	var updated = clone_character(character)
	var active_effects: Array = updated.get("active_effects", []).duplicate(true)
	active_effects.append(effect.duplicate(true))
	updated["active_effects"] = active_effects
	return ItemRules.normalize_character_state(updated)

static func _upsert_active_effect(character: Dictionary, effect: Dictionary, merge_by_source: bool = false) -> Dictionary:
	var updated = clone_character(character)
	var active_effects: Array = updated.get("active_effects", []).duplicate(true)
	var replaced = false
	if merge_by_source:
		for i in range(active_effects.size()):
			if str(active_effects[i].get("type", "")) != str(effect.get("type", "")):
				continue
			if str(active_effects[i].get("source", "")) != str(effect.get("source", "")):
				continue
			active_effects[i] = effect.duplicate(true)
			replaced = true
			break
	if not replaced:
		active_effects.append(effect.duplicate(true))
	updated["active_effects"] = active_effects
	return ItemRules.normalize_character_state(updated)

static func restore_hp_to_max(character: Dictionary) -> Dictionary:
	var updated = clone_character(character)
	updated["hp"] = int(updated.get("hp_max", updated.get("hp", 0)))
	return updated

static func build_ability_text(character: Dictionary) -> String:
	if character.is_empty():
		return ""

	var race_ability = GameData.find_race_definition(character.get("race", "")).get("ability", "")
	var class_ability = GameData.find_class_definition(character.get("class", "")).get("ability", "")
	var parts: Array = []
	if race_ability != "":
		parts.append("Race Ability: %s" % race_ability)
	if class_ability != "":
		parts.append("Class Ability: %s" % class_ability)
	return "\n".join(parts)

static func spend_torches(character: Dictionary, amount: int) -> Dictionary:
	return change_numeric_value(character, "torches", -amount, 0, GameData.get_starting_resources().get("max_torches", 10))

static func apply_travel_cost(character: Dictionary, cost: int) -> Dictionary:
	var updated = clone_character(character)
	var current_provisions = int(updated.get("provisions", 0))
	var deficit = max(0, cost - current_provisions)
	updated["provisions"] = max(0, current_provisions - cost)
	if deficit > 0:
		updated["hp"] = max(0, int(updated.get("hp", 0)) - deficit)
	return {
		"character": updated,
		"cost": cost,
		"deficit": deficit,
		"hp_after": int(updated.get("hp", 0))
	}

static func _restore_one_other_spell_use(spells: Array, ignored_spell_name: String) -> Array:
	var updated: Array = spells.duplicate(true)
	for i in range(updated.size()):
		if str(updated[i].get("name", "")) == ignored_spell_name:
			continue
		if not GameData.spell_can_be_restored(str(updated[i].get("name", ""))):
			continue
		if int(updated[i].get("uses_left", 0)) < int(updated[i].get("max_uses", updated[i].get("uses_left", 0))):
			updated[i]["uses_left"] += 1
			break
	return updated
