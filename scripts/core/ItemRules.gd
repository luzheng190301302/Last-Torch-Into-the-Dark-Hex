extends RefCounted
## ItemRules - shared item, equipment, and consumable helpers.

const ARMOR_SLOT_ORDER := ["Ring", "Bracelets", "Boots", "Shoulderpads", "Helmet", "Breastplate"]

static func normalize_character_state(character: Dictionary) -> Dictionary:
	var updated = character.duplicate(true)
	var equipment = updated.get("equipment", {}).duplicate(true)
	if equipment.is_empty():
		equipment = _build_empty_equipment()
	else:
		equipment = _normalize_equipment(equipment)

	var inventory: Array = []
	for entry in updated.get("inventory", []):
		if entry is Dictionary and not str(entry.get("definition_id", "")).is_empty():
			inventory.append(_normalize_item_instance(entry))
			continue
		var parsed = _parse_legacy_item(entry)
		if parsed.is_empty():
			continue
		if str(parsed.get("kind", "")) == "weapon" and equipment.get("weapon", {}).is_empty():
			equipment["weapon"] = parsed
		else:
			inventory.append(parsed)

	if equipment.get("weapon", {}).is_empty():
		var race_definition = GameData.find_race_definition(str(updated.get("race", "")))
		if not race_definition.get("natural_weapon", {}).is_empty():
			equipment["weapon"] = create_item_instance_from_definition({
				"id": "natural_weapon_%s" % str(updated.get("race", "race")).to_lower().replace(" ", "_"),
				"name": race_definition.get("natural_weapon", {}).get("name", "Natural Weapon"),
				"kind": "weapon",
				"damage": race_definition.get("natural_weapon", {}).get("damage", "1d6-2"),
				"hands": int(race_definition.get("natural_weapon", {}).get("hands", 0)),
				"tags": ["natural_weapon"]
			})

	var legacy_armor = updated.get("armor", {})
	if legacy_armor is Dictionary:
		for slot_name in ARMOR_SLOT_ORDER:
			if not equipment.get("armor", {}).get(slot_name, {}).is_empty():
				continue
			var current_hp = int(legacy_armor.get(slot_name, 0))
			if current_hp <= 0:
				continue
			var definition = _find_base_armor_definition(slot_name)
			if definition.is_empty():
				continue
			equipment["armor"][slot_name] = create_item_instance_from_definition(definition, {
				"current_hp": current_hp
			})

	updated["equipment"] = equipment
	updated["inventory"] = inventory
	updated["active_effects"] = updated.get("active_effects", []).duplicate(true)
	updated["armor"] = _build_legacy_armor_summary_from_equipment(equipment)
	updated["spells"] = _normalize_spells(updated.get("spells", []))
	return updated

static func create_item_instance(definition_id: String, overrides: Dictionary = {}) -> Dictionary:
	var definition = GameData.get_item_definition(definition_id)
	if definition.is_empty():
		return {}
	return create_item_instance_from_definition(definition, overrides)

static func create_item_instance_from_definition(definition: Dictionary, overrides: Dictionary = {}) -> Dictionary:
	var item = definition.duplicate(true)
	item["definition_id"] = str(definition.get("id", ""))
	item["current_hp"] = int(overrides.get("current_hp", int(definition.get("max_hp", 0))))
	item["effects"] = definition.get("effects", []).duplicate(true)
	item["tags"] = definition.get("tags", []).duplicate(true)
	for key in overrides.keys():
		item[key] = overrides[key]
	return item

static func add_definition_to_inventory(character: Dictionary, definition_id: String, max_items: int = -1) -> Dictionary:
	var item = create_item_instance(definition_id)
	if item.is_empty():
		return normalize_character_state(character)
	return add_item_to_inventory(character, item, max_items)

static func can_add_item_to_inventory(character: Dictionary, max_items: int = -1) -> bool:
	var updated = normalize_character_state(character)
	var cap = int(GameData.get_starting_resources().get("max_items_in_backpack", 10))
	if max_items >= 0:
		cap = max_items
	return updated.get("inventory", []).size() < cap

static func add_item_to_inventory(character: Dictionary, item: Dictionary, max_items: int = -1) -> Dictionary:
	var updated = normalize_character_state(character)
	var backpack: Array = updated.get("inventory", []).duplicate(true)
	var cap = int(GameData.get_starting_resources().get("max_items_in_backpack", 10))
	if max_items >= 0:
		cap = max_items
	if backpack.size() >= cap:
		return updated
	backpack.append(_normalize_item_instance(item))
	updated["inventory"] = backpack
	return normalize_character_state(updated)

static func remove_inventory_index(character: Dictionary, index: int) -> Dictionary:
	var updated = normalize_character_state(character)
	var backpack: Array = updated.get("inventory", []).duplicate(true)
	if index >= 0 and index < backpack.size():
		backpack.remove_at(index)
	updated["inventory"] = backpack
	return normalize_character_state(updated)

static func get_inventory_item(character: Dictionary, index: int) -> Dictionary:
	var backpack: Array = normalize_character_state(character).get("inventory", [])
	if index < 0 or index >= backpack.size():
		return {}
	return backpack[index].duplicate(true)

static func equip_inventory_index(character: Dictionary, index: int) -> Dictionary:
	var updated = normalize_character_state(character)
	var backpack: Array = updated.get("inventory", []).duplicate(true)
	if index < 0 or index >= backpack.size():
		return updated
	var item = backpack[index].duplicate(true)
	var equipment = updated.get("equipment", {}).duplicate(true)
	match str(item.get("kind", "")):
		"weapon":
			var previous_weapon = equipment.get("weapon", {}).duplicate(true)
			equipment["weapon"] = item
			backpack.remove_at(index)
			if not previous_weapon.is_empty():
				backpack.append(previous_weapon)
		"armor":
			var armor_slots = equipment.get("armor", {}).duplicate(true)
			var slot_name = str(item.get("slot", ""))
			if slot_name == "":
				return updated
			var previous_armor = armor_slots.get(slot_name, {}).duplicate(true)
			armor_slots[slot_name] = item
			equipment["armor"] = armor_slots
			backpack.remove_at(index)
			if not previous_armor.is_empty():
				backpack.append(previous_armor)
		"utility":
			var accessories: Array = equipment.get("accessories", []).duplicate(true)
			accessories.append(item)
			equipment["accessories"] = accessories
			backpack.remove_at(index)
		_:
			return updated
	updated["equipment"] = equipment
	updated["inventory"] = backpack
	return normalize_character_state(updated)

static func unequip_weapon(character: Dictionary) -> Dictionary:
	var updated = normalize_character_state(character)
	var equipment = updated.get("equipment", {}).duplicate(true)
	var weapon = equipment.get("weapon", {}).duplicate(true)
	if weapon.is_empty():
		return updated
	if not can_add_item_to_inventory(updated):
		return updated
	equipment["weapon"] = {}
	updated["equipment"] = equipment
	return add_item_to_inventory(updated, weapon)

static func unequip_armor_slot(character: Dictionary, slot_name: String) -> Dictionary:
	var updated = normalize_character_state(character)
	var equipment = updated.get("equipment", {}).duplicate(true)
	var armor_slots = equipment.get("armor", {}).duplicate(true)
	var armor_item = armor_slots.get(slot_name, {}).duplicate(true)
	if armor_item.is_empty():
		return updated
	if not can_add_item_to_inventory(updated):
		return updated
	armor_slots[slot_name] = {}
	equipment["armor"] = armor_slots
	updated["equipment"] = equipment
	return add_item_to_inventory(updated, armor_item)

static func unequip_accessory_index(character: Dictionary, index: int) -> Dictionary:
	var updated = normalize_character_state(character)
	var equipment = updated.get("equipment", {}).duplicate(true)
	var accessories: Array = equipment.get("accessories", []).duplicate(true)
	if index < 0 or index >= accessories.size():
		return updated
	var item = accessories[index].duplicate(true)
	if not can_add_item_to_inventory(updated):
		return updated
	accessories.remove_at(index)
	equipment["accessories"] = accessories
	updated["equipment"] = equipment
	return add_item_to_inventory(updated, item)

static func get_equipped_weapon(character: Dictionary) -> Dictionary:
	return normalize_character_state(character).get("equipment", {}).get("weapon", {}).duplicate(true)

static func get_equipped_accessories(character: Dictionary) -> Array:
	return normalize_character_state(character).get("equipment", {}).get("accessories", []).duplicate(true)

static func get_equipped_armor(character: Dictionary) -> Dictionary:
	return normalize_character_state(character).get("equipment", {}).get("armor", {}).duplicate(true)

static func get_attack_weapon(character: Dictionary, requires_torch_hand: bool = false, temporary_effects: Array = []) -> Dictionary:
	var updated = normalize_character_state(character)
	var equipped_weapon = updated.get("equipment", {}).get("weapon", {}).duplicate(true)
	if equipped_weapon.is_empty():
		return _build_fallback_weapon(updated)
	if int(equipped_weapon.get("hands", 1)) <= 1:
		return equipped_weapon
	if not requires_torch_hand or has_free_hands_light_source(updated, temporary_effects):
		return equipped_weapon
	return _build_fallback_weapon(updated)

static func get_attack_weapon_label(character: Dictionary, requires_torch_hand: bool = false, temporary_effects: Array = []) -> String:
	var weapon = get_attack_weapon(character, requires_torch_hand, temporary_effects)
	return get_item_display_name(weapon)

static func has_free_hands_light_source(character: Dictionary, temporary_effects: Array = []) -> bool:
	var updated = normalize_character_state(character)
	for item in get_equipped_accessories(updated):
		if _item_has_effect_type(item, "free_hands_light_source"):
			return true
		if _item_has_effect_type(item, "alternative_light"):
			return true
	for effect in updated.get("active_effects", []):
		var effect_type = str(effect.get("type", ""))
		if effect_type == "free_hands_light_source" or effect_type == "alternative_light":
			return true
	for effect in temporary_effects:
		var temporary_type = str(effect.get("type", ""))
		if temporary_type == "free_hands_light_source" or temporary_type == "alternative_light":
			return true
	return false

static func character_can_travel_water(character: Dictionary) -> bool:
	var updated = normalize_character_state(character)
	if bool(updated.get("has_boat", false)):
		return true
	for item in get_equipped_accessories(updated):
		if _item_has_effect_type(item, "water_travel"):
			return true
	return false

static func get_travel_cost_override(character: Dictionary, terrain: String, base_cost: Variant) -> Variant:
	var updated = normalize_character_state(character)
	var current_cost = base_cost
	for item in _get_passive_items(updated):
		for effect in item.get("effects", []):
			if str(effect.get("type", "")) != "travel_cost_override":
				continue
			if str(effect.get("terrain", "")) != terrain:
				continue
			current_cost = int(effect.get("cost", current_cost))
	return current_cost

static func build_legacy_armor_summary(character: Dictionary) -> Dictionary:
	return _build_legacy_armor_summary_from_equipment(normalize_character_state(character).get("equipment", {}))

static func restore_all_spell_uses(character: Dictionary) -> Dictionary:
	var updated = normalize_character_state(character)
	var spells: Array = updated.get("spells", []).duplicate(true)
	for i in range(spells.size()):
		if not GameData.spell_can_refresh_in_city(str(spells[i].get("name", ""))):
			continue
		spells[i]["uses_left"] = int(spells[i].get("max_uses", spells[i].get("uses_left", 0)))
	updated["spells"] = spells
	return updated

static func has_cursed_item(character: Dictionary) -> bool:
	var updated = normalize_character_state(character)
	var equipment = updated.get("equipment", {})
	if _item_has_effect_type(equipment.get("weapon", {}), "cursed"):
		return true
	for accessory in equipment.get("accessories", []):
		if _item_has_effect_type(accessory, "cursed"):
			return true
	for slot_name in ARMOR_SLOT_ORDER:
		if _item_has_effect_type(equipment.get("armor", {}).get(slot_name, {}), "cursed"):
			return true
	for item in updated.get("inventory", []):
		if _item_has_effect_type(item, "cursed"):
			return true
	return false

static func remove_one_curse(character: Dictionary) -> Dictionary:
	return _remove_first_cursed_item(character)

static func use_inventory_item_out_of_combat(character: Dictionary, index: int) -> Dictionary:
	var updated = normalize_character_state(character)
	var backpack: Array = updated.get("inventory", []).duplicate(true)
	if index < 0 or index >= backpack.size():
		return {"character": updated, "consumed": false, "message": ""}
	var item = backpack[index].duplicate(true)
	var result = {
		"character": updated,
		"consumed": false,
		"message": ""
	}

	match str(item.get("kind", "")):
		"consumable":
			result = _apply_consumable_effects(updated, item)
		"upgrade":
			result = _apply_upgrade_effects(updated, item)
		"utility":
			if bool(item.get("equippable", false)):
				return {"character": equip_inventory_index(updated, index), "consumed": false, "message": "Equipped %s." % item.get("name", "item")}
			if _item_has_effect_type(item, "master_key"):
				result["message"] = "The Master Key is ready to use inside dungeons."
		_:
			return result

	if bool(result.get("consumed", false)):
		var final_character = remove_inventory_index(result.get("character", updated), index)
		result["character"] = final_character
	return result

static func use_inventory_item_in_combat(combat_state: Dictionary, index: int) -> Dictionary:
	var updated = combat_state.duplicate(true)
	var player_side = updated.get("player_side", {}).duplicate(true)
	var snapshot = normalize_character_state(player_side.get("character_snapshot", {}))
	var backpack: Array = snapshot.get("inventory", []).duplicate(true)
	if index < 0 or index >= backpack.size():
		return {"combat_state": updated, "consumed": false, "ended": false}
	var item = backpack[index].duplicate(true)
	if "combat" not in item.get("usable_in", []):
		return {"combat_state": updated, "consumed": false, "ended": false}

	var consumed = false
	var escaped = false
	var log_text = ""
	for effect in item.get("effects", []):
		match str(effect.get("type", "")):
			"restore_hp_to_max":
				snapshot["hp"] = int(snapshot.get("hp_max", snapshot.get("hp", 0)))
				log_text = "%s restores all HP." % item.get("name", "Item")
				consumed = true
			"restore_all_spells":
				snapshot = restore_all_spell_uses(snapshot)
				log_text = "%s restores all spells." % item.get("name", "Item")
				consumed = true
			"heal_self":
				snapshot["hp"] = mini(int(snapshot.get("hp_max", snapshot.get("hp", 0))), int(snapshot.get("hp", 0)) + int(effect.get("amount", 0)))
				log_text = "%s restores %d HP." % [item.get("name", "Item"), int(effect.get("amount", 0))]
				consumed = true
			"combat_bonus_damage":
				var temporary_effects: Array = player_side.get("temporary_effects", []).duplicate(true)
				temporary_effects.append({"type": "bonus_damage", "amount": int(effect.get("amount", 0)), "source": item.get("name", "")})
				player_side["temporary_effects"] = temporary_effects
				log_text = "%s grants +%d damage until combat ends." % [item.get("name", "Item"), int(effect.get("amount", 0))]
				consumed = true
			"alternative_light":
				var temporary_light_effects: Array = player_side.get("temporary_effects", []).duplicate(true)
				temporary_light_effects.append({"type": "alternative_light", "source": item.get("name", "")})
				player_side["temporary_effects"] = temporary_light_effects
				log_text = "%s creates hands-free light." % item.get("name", "Item")
				consumed = true
			"gain_torches":
				snapshot["torches"] = max(0, int(snapshot.get("torches", 0)) + int(effect.get("amount", 0)))
				log_text = "%s adds %d torches." % [item.get("name", "Item"), int(effect.get("amount", 0))]
				consumed = true
			"escape_combat":
				log_text = "%s lets you escape." % item.get("name", "Item")
				escaped = true
				consumed = true
			"cast_random_basic_spell":
				var spell = GameData.roll_random_spell()
				if not spell.is_empty():
					snapshot = _apply_random_scroll_spell(snapshot, spell)
					if str(spell.get("name", "")) == "Light":
						var scroll_light_effects: Array = player_side.get("temporary_effects", []).duplicate(true)
						scroll_light_effects.append({"type": "free_hands_light_source", "source": item.get("name", "")})
						player_side["temporary_effects"] = scroll_light_effects
					log_text = "%s releases %s." % [item.get("name", "Scroll"), spell.get("name", "magic")]
					consumed = true

	if consumed:
		backpack.remove_at(index)
		snapshot["inventory"] = backpack
	player_side["character_snapshot"] = normalize_character_state(snapshot)
	updated["player_side"] = player_side
	if log_text != "":
		updated = _append_combat_log(updated, {"type": "item", "text": log_text})
	return {"combat_state": updated, "consumed": consumed, "ended": escaped}

static func calculate_damage_bonus(character: Dictionary, target: Dictionary, weapon: Dictionary, temporary_effects: Array = []) -> int:
	var updated = normalize_character_state(character)
	var total_bonus = 0
	var target_name = str(target.get("name", "")).to_lower()
	var target_traits: Array = target.get("traits", [])
	for effect in _collect_passive_effects(updated, weapon, temporary_effects):
		match str(effect.get("type", "")):
			"bonus_damage":
				total_bonus += int(effect.get("amount", 0))
			"bonus_damage_vs_trait":
				if str(effect.get("trait", "")) in target_traits:
					total_bonus += int(effect.get("amount", 0))
			"bonus_damage_vs_name":
				if target_name.find(str(effect.get("name_contains", "")).to_lower()) != -1:
					total_bonus += int(effect.get("amount", 0))
			"bonus_damage_if_hp_equals":
				if int(updated.get("hp", 0)) == int(effect.get("hp", -999)):
					total_bonus += int(effect.get("amount", 0))
	return total_bonus

static func weapon_has_trait_override(character: Dictionary, weapon: Dictionary, effect_type: String, value_key: String, target_value: String, temporary_effects: Array = []) -> bool:
	var updated = normalize_character_state(character)
	for effect in _collect_passive_effects(updated, weapon, temporary_effects):
		if str(effect.get("type", "")) != effect_type:
			continue
		if str(effect.get(value_key, "")) == target_value:
			return true
	return false

static func get_heal_on_kill_amount(character: Dictionary, target: Dictionary, weapon: Dictionary, temporary_effects: Array = []) -> int:
	var updated = normalize_character_state(character)
	var target_traits: Array = target.get("traits", [])
	var total = 0
	for effect in _collect_passive_effects(updated, weapon, temporary_effects):
		if str(effect.get("type", "")) != "heal_on_kill_vs_trait":
			continue
		if str(effect.get("trait", "")) in target_traits:
			total += int(effect.get("amount", 0))
	return total

static func get_lifesteal_amount(character: Dictionary, weapon: Dictionary, temporary_effects: Array = []) -> int:
	var updated = normalize_character_state(character)
	var total = 0
	for effect in _collect_passive_effects(updated, weapon, temporary_effects):
		if str(effect.get("type", "")) == "lifesteal_on_hit":
			total += int(effect.get("amount", 0))
	return total

static func get_instant_kill_roll(character: Dictionary, weapon: Dictionary, temporary_effects: Array = []) -> int:
	var updated = normalize_character_state(character)
	for effect in _collect_passive_effects(updated, weapon, temporary_effects):
		if str(effect.get("type", "")) == "instant_kill_on_roll":
			return int(effect.get("roll", 0))
	return 0

static func should_double_damage_against_name(character: Dictionary, weapon: Dictionary, target_name: String, temporary_effects: Array = []) -> bool:
	var updated = normalize_character_state(character)
	var normalized_target = target_name.to_lower()
	for effect in _collect_passive_effects(updated, weapon, temporary_effects):
		if str(effect.get("type", "")) != "double_damage_vs_name":
			continue
		if normalized_target.find(str(effect.get("name_contains", "")).to_lower()) != -1:
			return true
	return false

static func get_enemy_damage_penalty(character: Dictionary, enemy: Dictionary) -> int:
	var updated = normalize_character_state(character)
	var total = 0
	var enemy_name = str(enemy.get("name", "")).to_lower()
	for item in _get_passive_items(updated):
		for effect in item.get("effects", []):
			if str(effect.get("type", "")) != "enemy_name_damage_penalty":
				continue
			if enemy_name.find(str(effect.get("name_contains", "")).to_lower()) != -1:
				total += int(effect.get("amount", 0))
	return total

static func get_player_damage_reduction(character: Dictionary, temporary_effects: Array = []) -> int:
	var updated = normalize_character_state(character)
	var total = 0
	for effect in updated.get("active_effects", []):
		if str(effect.get("type", "")) == "reduce_incoming_damage":
			total += int(effect.get("amount", 0))
	for effect in temporary_effects:
		if str(effect.get("type", "")) == "reduce_incoming_damage":
			total += int(effect.get("amount", 0))
	return total

static func armor_absorbs_poison(character: Dictionary) -> bool:
	var updated = normalize_character_state(character)
	for item in _get_passive_items(updated):
		if _item_has_effect_type(item, "armor_absorbs_poison"):
			return true
	return false

static func get_item_display_name(item: Dictionary) -> String:
	if item.is_empty():
		return "Empty"
	var name = str(item.get("name", item.get("definition_id", "Item")))
	if str(item.get("kind", "")) == "armor":
		return "%s (%d/%d HP)" % [name, int(item.get("current_hp", 0)), int(item.get("max_hp", 0))]
	if str(item.get("kind", "")) == "weapon":
		return "%s (%s damage)" % [name, str(item.get("damage", "1d6-2"))]
	return name

static func _apply_consumable_effects(character: Dictionary, item: Dictionary) -> Dictionary:
	var updated = normalize_character_state(character)
	var message = "%s has no effect right now." % item.get("name", "Item")
	var consumed = false
	for effect in item.get("effects", []):
		match str(effect.get("type", "")):
			"restore_hp_to_max":
				updated["hp"] = int(updated.get("hp_max", updated.get("hp", 0)))
				message = "%s restores all HP." % item.get("name", "Item")
				consumed = true
			"restore_all_spells":
				updated = restore_all_spell_uses(updated)
				message = "%s restores all spells." % item.get("name", "Item")
				consumed = true
			"heal_self":
				updated["hp"] = mini(int(updated.get("hp_max", 0)), int(updated.get("hp", 0)) + int(effect.get("amount", 0)))
				message = "%s restores %d HP." % [item.get("name", "Item"), int(effect.get("amount", 0))]
				consumed = true
			"gain_provisions":
				updated["provisions"] = max(0, int(updated.get("provisions", 0)) + int(effect.get("amount", 0)))
				message = "%s adds %d provisions." % [item.get("name", "Item"), int(effect.get("amount", 0))]
				consumed = true
			"gain_torches":
				updated["torches"] = max(0, int(updated.get("torches", 0)) + int(effect.get("amount", 0)))
				message = "%s adds %d torches." % [item.get("name", "Item"), int(effect.get("amount", 0))]
				consumed = true
			"learn_random_basic_spells":
				var spells: Array = updated.get("spells", []).duplicate(true)
				for _i in range(int(effect.get("amount", 1))):
					var spell = GameData.roll_random_spell()
					if not spell.is_empty():
						_add_or_expand_spell(spells, str(spell.get("name", "")), 1)
				updated["spells"] = spells
				message = "%s teaches random basic spells." % item.get("name", "Item")
				consumed = true
			"restore_one_spell_use":
				updated["spells"] = _restore_one_spell_use(updated.get("spells", []))
				message = "%s restores one spell use." % item.get("name", "Item")
				consumed = true
			"remove_curse":
				updated = _remove_first_cursed_item(updated)
				message = "%s removes a curse." % item.get("name", "Item")
				consumed = true
			"goblin_potion_roll":
				if randi() % 6 + 1 >= 3:
					updated["hp"] = int(updated.get("hp_max", updated.get("hp", 0)))
					message = "%s restores all HP." % item.get("name", "Item")
				else:
					message = "%s had no healing effect." % item.get("name", "Item")
				consumed = true
	return {"character": updated, "consumed": consumed, "message": message}

static func _apply_upgrade_effects(character: Dictionary, item: Dictionary) -> Dictionary:
	var updated = normalize_character_state(character)
	var target_kind = str(item.get("target_kind", ""))
	var equipment = updated.get("equipment", {}).duplicate(true)
	var message = "No valid target for %s." % item.get("name", "upgrade")
	var consumed = false
	if target_kind == "weapon":
		var weapon = equipment.get("weapon", {}).duplicate(true)
		if weapon.is_empty():
			return {"character": updated, "consumed": false, "message": message}
		equipment["weapon"] = _merge_upgrade_into_item(weapon, item)
		updated = _apply_granted_spell_effects(updated, item)
		message = "%s enhances %s." % [item.get("name", "Upgrade"), weapon.get("name", "your weapon")]
		consumed = true
	elif target_kind == "armor":
		var armor_slots = equipment.get("armor", {}).duplicate(true)
		for slot_name in ARMOR_SLOT_ORDER:
			var armor_item = armor_slots.get(slot_name, {}).duplicate(true)
			if armor_item.is_empty():
				continue
			armor_slots[slot_name] = _merge_upgrade_into_item(armor_item, item)
			equipment["armor"] = armor_slots
			updated = _apply_granted_spell_effects(updated, item)
			message = "%s enhances %s." % [item.get("name", "Upgrade"), armor_item.get("name", slot_name)]
			consumed = true
			break
	updated["equipment"] = equipment
	return {"character": normalize_character_state(updated), "consumed": consumed, "message": message}

static func _merge_upgrade_into_item(target_item: Dictionary, upgrade_item: Dictionary) -> Dictionary:
	var updated = _normalize_item_instance(target_item)
	var existing_effects: Array = updated.get("effects", []).duplicate(true)
	for effect in upgrade_item.get("effects", []):
		var copied = effect.duplicate(true)
		match str(copied.get("type", "")):
			"bonus_hp":
				var delta = int(copied.get("amount", 0))
				updated["max_hp"] = maxi(0, int(updated.get("max_hp", 0)) + delta)
				updated["current_hp"] = maxi(0, int(updated.get("current_hp", 0)) + delta)
			_:
				existing_effects.append(copied)
	updated["effects"] = existing_effects
	return updated

static func _append_combat_log(combat_state: Dictionary, entry: Dictionary) -> Dictionary:
	var updated = combat_state.duplicate(true)
	var entries: Array = updated.get("log", []).duplicate(true)
	entries.append(entry.duplicate(true))
	updated["log"] = entries
	return updated

static func _apply_random_scroll_spell(snapshot: Dictionary, spell: Dictionary) -> Dictionary:
	var updated_snapshot = snapshot.duplicate(true)
	match str(spell.get("name", "")):
		"Heal":
			updated_snapshot["hp"] = mini(int(updated_snapshot.get("hp_max", 0)), int(updated_snapshot.get("hp", 0)) + 5)
		"Light":
			updated_snapshot["torches"] = max(0, int(updated_snapshot.get("torches", 0)) + 1)
		_:
			var spells: Array = updated_snapshot.get("spells", []).duplicate(true)
			_add_or_expand_spell(spells, str(spell.get("name", "")), 1)
			updated_snapshot["spells"] = spells
	return updated_snapshot

static func _apply_granted_spell_effects(character: Dictionary, item: Dictionary) -> Dictionary:
	var updated = normalize_character_state(character)
	for effect in item.get("effects", []):
		if str(effect.get("type", "")) != "grant_spell_table":
			continue
		var spell = GameData.roll_random_spell_from_table(str(effect.get("table", "")))
		if spell.is_empty():
			continue
		var spells: Array = updated.get("spells", []).duplicate(true)
		_add_or_expand_spell(spells, str(spell.get("name", "")), int(effect.get("uses", 1)))
		updated["spells"] = spells
	return updated

static func _restore_one_spell_use(spells: Array) -> Array:
	var updated: Array = spells.duplicate(true)
	for i in range(updated.size()):
		if int(updated[i].get("uses_left", 0)) < int(updated[i].get("max_uses", updated[i].get("uses_left", 0))):
			updated[i]["uses_left"] += 1
			break
	return updated

static func _remove_first_cursed_item(character: Dictionary) -> Dictionary:
	var updated = normalize_character_state(character)
	var equipment = updated.get("equipment", {}).duplicate(true)
	if _item_has_effect_type(equipment.get("weapon", {}), "cursed"):
		equipment["weapon"] = {}
		updated["equipment"] = equipment
		return normalize_character_state(updated)
	var accessories: Array = equipment.get("accessories", []).duplicate(true)
	for i in range(accessories.size()):
		if _item_has_effect_type(accessories[i], "cursed"):
			accessories.remove_at(i)
			equipment["accessories"] = accessories
			updated["equipment"] = equipment
			return normalize_character_state(updated)
	var armor_slots = equipment.get("armor", {}).duplicate(true)
	for slot_name in ARMOR_SLOT_ORDER:
		if _item_has_effect_type(armor_slots.get(slot_name, {}), "cursed"):
			armor_slots[slot_name] = {}
			equipment["armor"] = armor_slots
			updated["equipment"] = equipment
			return normalize_character_state(updated)
	var backpack: Array = updated.get("inventory", []).duplicate(true)
	for i in range(backpack.size()):
		if _item_has_effect_type(backpack[i], "cursed"):
			backpack.remove_at(i)
			updated["inventory"] = backpack
			return normalize_character_state(updated)
	return updated

static func _build_empty_equipment() -> Dictionary:
	var armor_slots := {}
	for slot_name in ARMOR_SLOT_ORDER:
		armor_slots[slot_name] = {}
	return {
		"weapon": {},
		"armor": armor_slots,
		"accessories": []
	}

static func _build_legacy_armor_summary_from_equipment(equipment: Dictionary) -> Dictionary:
	var armor_summary := {}
	var armor_slots = equipment.get("armor", {})
	for slot_name in ARMOR_SLOT_ORDER:
		armor_summary[slot_name] = int(armor_slots.get(slot_name, {}).get("current_hp", 0))
	return armor_summary

static func _normalize_equipment(equipment: Dictionary) -> Dictionary:
	var normalized = _build_empty_equipment()
	if equipment.get("weapon", null) is Dictionary:
		normalized["weapon"] = _normalize_item_instance(equipment.get("weapon", {}))
	var armor_slots = normalized.get("armor", {}).duplicate(true)
	for slot_name in ARMOR_SLOT_ORDER:
		var candidate = equipment.get("armor", {}).get(slot_name, {})
		if candidate is Dictionary:
			armor_slots[slot_name] = _normalize_item_instance(candidate)
	normalized["armor"] = armor_slots
	var accessories: Array = []
	for item in equipment.get("accessories", []):
		if item is Dictionary:
			accessories.append(_normalize_item_instance(item))
	normalized["accessories"] = accessories
	return normalized

static func _normalize_item_instance(item: Dictionary) -> Dictionary:
	if item.is_empty():
		return {}
	var updated = item.duplicate(true)
	updated["effects"] = updated.get("effects", []).duplicate(true)
	updated["tags"] = updated.get("tags", []).duplicate(true)
	if updated.has("max_hp"):
		updated["current_hp"] = clampi(int(updated.get("current_hp", updated.get("max_hp", 0))), 0, int(updated.get("max_hp", 0)))
	return updated

static func _normalize_spells(spells: Array) -> Array:
	var normalized: Array = []
	for spell in spells:
		if not (spell is Dictionary):
			continue
		var spell_name = GameData.canonical_spell_name(str(spell.get("name", "")))
		if spell_name == "":
			continue
		var uses_left = int(spell.get("uses_left", 0))
		var max_uses = int(spell.get("max_uses", uses_left))
		normalized.append({
			"name": spell_name,
			"uses_left": uses_left,
			"max_uses": maxi(uses_left, max_uses)
		})
	return normalized

static func _parse_legacy_item(entry) -> Dictionary:
	if entry is Dictionary and not str(entry.get("definition_id", "")).is_empty():
		return _normalize_item_instance(entry)
	var raw_text = str(entry).strip_edges()
	if raw_text == "":
		return {}
	var trimmed_name = raw_text
	var paren_index = raw_text.find("(")
	if paren_index != -1:
		trimmed_name = raw_text.substr(0, paren_index).strip_edges()
	var definition = GameData.find_item_definition_by_name(trimmed_name)
	if definition.is_empty():
		definition = GameData.find_item_definition_by_name(raw_text)
	if definition.is_empty():
		return {
			"definition_id": "custom_%s" % raw_text.to_lower().replace(" ", "_"),
			"name": raw_text,
			"kind": "utility",
			"effects": [],
			"tags": []
		}
	return create_item_instance_from_definition(definition)

static func _build_fallback_weapon(character: Dictionary) -> Dictionary:
	var race_definition = GameData.find_race_definition(str(character.get("race", "")))
	if not race_definition.get("natural_weapon", {}).is_empty():
		return create_item_instance_from_definition({
			"id": "natural_weapon_%s" % str(character.get("race", "race")).to_lower().replace(" ", "_"),
			"name": race_definition.get("natural_weapon", {}).get("name", "Natural Weapon"),
			"kind": "weapon",
			"damage": race_definition.get("natural_weapon", {}).get("damage", "1d6"),
			"hands": int(race_definition.get("natural_weapon", {}).get("hands", 0)),
			"tags": ["natural_weapon"]
		})
	return create_item_instance_from_definition({
		"id": "fists",
		"name": "Fists",
		"kind": "weapon",
		"damage": "1d6-2",
		"hands": 0,
		"tags": ["natural_weapon"]
	})

static func _find_base_armor_definition(slot_name: String) -> Dictionary:
	for definition in GameData.get_all_item_definitions():
		if str(definition.get("kind", "")) != "armor":
			continue
		if str(definition.get("slot", "")) != slot_name:
			continue
		if str(definition.get("id", "")) == slot_name.to_lower():
			return definition.duplicate(true)
	if slot_name == "Helmet":
		return GameData.get_item_definition("helmet")
	return GameData.get_item_definition(slot_name.to_lower())

static func _collect_passive_effects(character: Dictionary, weapon: Dictionary, temporary_effects: Array) -> Array:
	var effects: Array = []
	for item in _get_passive_items(character):
		for effect in item.get("effects", []):
			effects.append(effect.duplicate(true))
	for effect in weapon.get("effects", []):
		effects.append(effect.duplicate(true))
	for effect in temporary_effects:
		effects.append(effect.duplicate(true))
	var class_definition = GameData.find_class_definition(str(character.get("class", "")))
	for tag in class_definition.get("tags", []):
		if str(tag) == "damage_bonus_vs_undead":
			effects.append({ "type": "bonus_damage_vs_trait", "trait": "Undead", "amount": 2 })
	return effects

static func _get_passive_items(character: Dictionary) -> Array:
	var updated = normalize_character_state(character)
	var items: Array = []
	var equipment = updated.get("equipment", {})
	for accessory in equipment.get("accessories", []):
		items.append(accessory.duplicate(true))
	for slot_name in ARMOR_SLOT_ORDER:
		var armor_item = equipment.get("armor", {}).get(slot_name, {})
		if not armor_item.is_empty():
			items.append(armor_item.duplicate(true))
	return items

static func _item_has_effect_type(item: Dictionary, effect_type: String) -> bool:
	if item.is_empty():
		return false
	for effect in item.get("effects", []):
		if str(effect.get("type", "")) == effect_type:
			return true
	return false

static func _add_or_expand_spell(spells: Array, spell_name: String, uses: int) -> void:
	if spell_name == "" or uses <= 0:
		return
	for existing in spells:
		if str(existing.get("name", "")) == spell_name:
			existing["uses_left"] = int(existing.get("uses_left", 0)) + uses
			existing["max_uses"] = int(existing.get("max_uses", existing.get("uses_left", 0))) + uses
			return
	spells.append({
		"name": spell_name,
		"uses_left": uses,
		"max_uses": uses
	})
