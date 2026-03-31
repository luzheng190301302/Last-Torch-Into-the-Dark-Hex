extends RefCounted
## CityRules - world-facing city and fortress actions.

const CharacterRules = preload("res://scripts/core/CharacterRules.gd")
const ItemRules = preload("res://scripts/core/ItemRules.gd")
const ReputationRules = preload("res://scripts/core/ReputationRules.gd")

const ACTION_REST := "rest"
const ACTION_REPAIR_ARMOR := "repair_armor"
const ACTION_BUY_TORCH := "buy_torch"
const ACTION_BUY_PROVISION := "buy_provision"
const ACTION_SELL_ITEMS := "sell_items"
const ACTION_RENT_BOAT := "rent_boat"
const ACTION_LIFT_CURSE := "lift_curse"
const ACTION_BUY_MINER_LAMP := "buy_miner_lamp"
const ACTION_BUY_ELVEN_BOOTS := "buy_elven_boots"
const ACTION_STUDY_BASIC_MAGIC := "study_basic_magic"
const ACTION_BUY_GREEN_POTION := "buy_green_potion"
const ACTION_BUY_ORC_SWORD := "buy_orc_sword"
const ACTION_TALK_LOREMASTER := "talk_loremaster"

static func get_location_actions(location: String, hex_data: Dictionary = {}, context: Dictionary = {}) -> Array:
	if not _is_city_or_fortress(location):
		return []

	var rest_cost = _get_action_cost(ACTION_REST, context)
	var repair_cost = _get_action_cost(ACTION_REPAIR_ARMOR, context)
	var torch_cost = _get_action_cost(ACTION_BUY_TORCH, context)
	var provision_cost = _get_action_cost(ACTION_BUY_PROVISION, context)
	var boat_cost = _get_action_cost(ACTION_RENT_BOAT, context)
	var faction_id = _get_city_faction_id(str(location))
	var price_multiplier = ReputationRules.get_price_multiplier(context.get("reputation", {}), faction_id)
	var sale_multiplier = ReputationRules.get_sale_multiplier(context.get("reputation", {}), faction_id)
	var market_note = "Market terms: buy x%.2f / sell x%.2f." % [price_multiplier, sale_multiplier]

	var actions: Array = [
		{
			"id": ACTION_TALK_LOREMASTER,
			"label": "Talk To Loremaster",
			"effect": "Discuss old seals, local rumors, and travel hazards.",
			"button": true
		},
		{
			"id": ACTION_REST,
			"label": "Rest (%d coin%s)" % [rest_cost, "" if rest_cost == 1 else "s"],
			"effect": "Recover all HP and refresh all spent spells.",
			"button": true
		},
		{
			"id": ACTION_REPAIR_ARMOR,
			"label": "Repair Armor (%d coin%s)" % [repair_cost, "" if repair_cost == 1 else "s"],
			"effect": "Restore one equipped armor piece to full HP.",
			"button": true
		},
		{
			"id": ACTION_BUY_TORCH,
			"label": "Buy Torch (%d coin%s)" % [torch_cost, "" if torch_cost == 1 else "s"],
			"effect": "Gain 1 torch.",
			"button": true
		},
		{
			"id": ACTION_BUY_PROVISION,
			"label": "Buy Provision (%d coin%s)" % [provision_cost, "" if provision_cost == 1 else "s"],
			"effect": "Gain 1 provision.",
			"button": true
		},
		{
			"id": ACTION_SELL_ITEMS,
			"label": "Sell Items",
			"effect": "Sell backpack items in town. Normal items sell for 1 coin, magic items for 1d6-1 coins. %s" % market_note,
			"button": true
		}
	]

	if bool(hex_data.get("borders_water", false)):
		actions.append({
			"id": ACTION_RENT_BOAT,
			"label": "Rent Boat (%d coin%s)" % [boat_cost, "" if boat_cost == 1 else "s"],
			"effect": "Travel on water until you step back onto land.",
			"button": true
		})

	match GameData.get_city_location_race(location):
		"Human":
			var curse_cost = _get_action_cost(ACTION_LIFT_CURSE, context)
			actions.append({
				"id": ACTION_LIFT_CURSE,
				"label": "Lift Curse (%d coin%s)" % [curse_cost, "" if curse_cost == 1 else "s"],
				"effect": "Remove one curse or cursed item.",
				"button": true
			})
		"Dwarf":
			var lamp_cost = _get_action_cost(ACTION_BUY_MINER_LAMP, context)
			actions.append({
				"id": ACTION_BUY_MINER_LAMP,
				"label": "Buy Miner Lamp (%d coin%s)" % [lamp_cost, "" if lamp_cost == 1 else "s"],
				"effect": "Lets you wield two-handed weapons without dedicating a hand to torchlight.",
				"button": true
			})
		"Elf":
			var boots_cost = _get_action_cost(ACTION_BUY_ELVEN_BOOTS, context)
			actions.append({
				"id": ACTION_BUY_ELVEN_BOOTS,
				"label": "Buy Elven Boots (%d coin%s)" % [boots_cost, "" if boots_cost == 1 else "s"],
				"effect": "2 HP boots. Forest travel costs only 1 provision.",
				"button": true
			})
		"Gnome":
			var study_cost = _get_action_cost(ACTION_STUDY_BASIC_MAGIC, context)
			actions.append({
				"id": ACTION_STUDY_BASIC_MAGIC,
				"label": "Study Basic Magic (%d coin%s)" % [study_cost, "" if study_cost == 1 else "s"],
				"effect": "Learn one random Basic spell.",
				"button": true
			})
		"Goblin":
			var potion_cost = _get_action_cost(ACTION_BUY_GREEN_POTION, context)
			actions.append({
				"id": ACTION_BUY_GREEN_POTION,
				"label": "Buy Verdosa Potion (%d coin%s)" % [potion_cost, "" if potion_cost == 1 else "s"],
				"effect": "Roll 1d6 when used. On 3+, recover all HP.",
				"button": true
			})
		"Orc":
			var sword_cost = _get_action_cost(ACTION_BUY_ORC_SWORD, context)
			actions.append({
				"id": ACTION_BUY_ORC_SWORD,
				"label": "Buy Orc Sword (%d coin%s)" % [sword_cost, "" if sword_cost == 1 else "s"],
				"effect": "Adds an Orc Sword (1d6+1 damage) to your backpack.",
				"button": true
			})

	return actions

static func apply_action(character: Dictionary, action_id: String, context: Dictionary = {}) -> Dictionary:
	var updated = ItemRules.normalize_character_state(character)
	match action_id:
		ACTION_TALK_LOREMASTER:
			return {
				"success": true,
				"character": updated,
				"message": "You start a conversation with the local loremaster.",
				"open_dialogue": true
			}
		ACTION_REST:
			var rest_cost = _get_action_cost(ACTION_REST, context)
			if int(updated.get("coins", 0)) < rest_cost:
				return _failure(updated, "You need %d coin%s to rest." % [rest_cost, "" if rest_cost == 1 else "s"])
			updated = CharacterRules.change_numeric_value(updated, "coins", -rest_cost, 0)
			updated = CharacterRules.restore_hp_to_max(updated)
			updated = ItemRules.restore_all_spell_uses(updated)
			return _success(updated, "You rest in town and recover all HP and spells.")
		ACTION_REPAIR_ARMOR:
			var repair_cost = _get_action_cost(ACTION_REPAIR_ARMOR, context)
			if int(updated.get("coins", 0)) < repair_cost:
				return _failure(updated, "You need %d coin%s to repair armor." % [repair_cost, "" if repair_cost == 1 else "s"])
			var repair_result = _repair_best_armor_piece(updated)
			if not bool(repair_result.get("success", false)):
				return _failure(updated, "You have no damaged armor to repair.")
			updated = CharacterRules.change_numeric_value(repair_result.get("character", updated), "coins", -repair_cost, 0)
			return _success(updated, str(repair_result.get("message", "An armor piece was repaired.")))
		ACTION_BUY_TORCH:
			var torch_cost = _get_action_cost(ACTION_BUY_TORCH, context)
			if int(updated.get("coins", 0)) < torch_cost:
				return _failure(updated, "You need %d coin%s to buy a torch." % [torch_cost, "" if torch_cost == 1 else "s"])
			updated = CharacterRules.change_numeric_value(updated, "coins", -torch_cost, 0)
			updated = CharacterRules.change_numeric_value(updated, "torches", 1, 0)
			return _success(updated, "You buy 1 torch.")
		ACTION_BUY_PROVISION:
			var provision_cost = _get_action_cost(ACTION_BUY_PROVISION, context)
			if int(updated.get("coins", 0)) < provision_cost:
				return _failure(updated, "You need %d coin%s to buy a provision." % [provision_cost, "" if provision_cost == 1 else "s"])
			updated = CharacterRules.change_numeric_value(updated, "coins", -provision_cost, 0)
			updated = CharacterRules.change_numeric_value(updated, "provisions", 1, 0)
			return _success(updated, "You buy 1 provision.")
		ACTION_SELL_ITEMS:
			return _sell_inventory_items(updated, context)
		ACTION_RENT_BOAT:
			var boat_cost = _get_action_cost(ACTION_RENT_BOAT, context)
			if int(updated.get("coins", 0)) < boat_cost:
				return _failure(updated, "You need %d coin%s to rent a boat." % [boat_cost, "" if boat_cost == 1 else "s"])
			if not bool(context.get("borders_water", false)):
				return _failure(updated, "You can only rent a boat in a city or fortress beside water.")
			updated = CharacterRules.change_numeric_value(updated, "coins", -boat_cost, 0)
			updated["has_boat"] = true
			return _success(updated, "You rent a boat. You can now move onto water until you step back onto land.")
		ACTION_LIFT_CURSE:
			var curse_cost = _get_action_cost(ACTION_LIFT_CURSE, context)
			if int(updated.get("coins", 0)) < curse_cost:
				return _failure(updated, "You need %d coin%s to remove a curse." % [curse_cost, "" if curse_cost == 1 else "s"])
			if not ItemRules.has_cursed_item(updated):
				return _failure(updated, "You do not have a cursed item to remove.")
			updated = CharacterRules.change_numeric_value(updated, "coins", -curse_cost, 0)
			updated = ItemRules.remove_one_curse(updated)
			return _success(updated, "A curse is lifted from your equipment.")
		ACTION_BUY_MINER_LAMP:
			return _buy_item(updated, "miner_lamp", _get_action_cost(ACTION_BUY_MINER_LAMP, context), "You buy a Miner Lamp.")
		ACTION_BUY_ELVEN_BOOTS:
			return _buy_item(updated, "elven_boots", _get_action_cost(ACTION_BUY_ELVEN_BOOTS, context), "You buy Elven Boots.")
		ACTION_STUDY_BASIC_MAGIC:
			var study_cost = _get_action_cost(ACTION_STUDY_BASIC_MAGIC, context)
			if int(updated.get("coins", 0)) < study_cost:
				return _failure(updated, "You need %d coin%s to study Basic Magic." % [study_cost, "" if study_cost == 1 else "s"])
			var spell = GameData.roll_random_spell_from_table("basic")
			if spell.is_empty():
				return _failure(updated, "No Basic spell could be learned right now.")
			updated = CharacterRules.change_numeric_value(updated, "coins", -study_cost, 0)
			updated = CharacterRules.add_spell(updated, str(spell.get("name", "")), 1)
			return _success(updated, "You learn %s." % str(spell.get("name", "a Basic spell")))
		ACTION_BUY_GREEN_POTION:
			return _buy_item(updated, "green_potion", _get_action_cost(ACTION_BUY_GREEN_POTION, context), "You buy a Verdosa Potion.")
		ACTION_BUY_ORC_SWORD:
			return _buy_item(updated, "orc_sword", _get_action_cost(ACTION_BUY_ORC_SWORD, context), "You buy an Orc Sword.")
	return _failure(updated, "That city action is not implemented.")

static func _sell_inventory_items(character: Dictionary, context: Dictionary) -> Dictionary:
	var updated = ItemRules.normalize_character_state(character)
	var backpack: Array = updated.get("inventory", []).duplicate(true)
	if backpack.is_empty():
		return _failure(updated, "Your backpack is empty.")
	var faction_id = _get_city_faction_id(str(context.get("location", "")))
	var sale_multiplier = ReputationRules.get_sale_multiplier(context.get("reputation", {}), faction_id)
	var sold_lines: Array[String] = []
	var total_coins = 0
	for item in backpack:
		var sale_value = _get_inventory_sale_value(updated, item, sale_multiplier)
		total_coins += sale_value
		sold_lines.append("%s -> %d coin%s" % [str(item.get("name", "Item")), sale_value, "" if sale_value == 1 else "s"])
	updated["inventory"] = []
	updated = CharacterRules.change_numeric_value(updated, "coins", total_coins, 0)
	return {
		"success": true,
		"character": ItemRules.normalize_character_state(updated),
		"message": "You sell %d item%s for %d coin%s." % [backpack.size(), "" if backpack.size() == 1 else "s", total_coins, "" if total_coins == 1 else "s"],
		"dialog_text": "\n".join(sold_lines),
	}

static func _buy_item(character: Dictionary, definition_id: String, cost: int, success_message: String) -> Dictionary:
	var updated = ItemRules.normalize_character_state(character)
	if int(updated.get("coins", 0)) < cost:
		return _failure(updated, "You need %d coins." % cost)
	if not ItemRules.can_add_item_to_inventory(updated):
		return _failure(updated, "Your backpack is full.")
	updated = CharacterRules.change_numeric_value(updated, "coins", -cost, 0)
	updated = ItemRules.add_definition_to_inventory(updated, definition_id)
	return _success(updated, success_message)

static func _repair_best_armor_piece(character: Dictionary) -> Dictionary:
	var updated = ItemRules.normalize_character_state(character)
	var equipment = updated.get("equipment", {}).duplicate(true)
	var armor_slots = equipment.get("armor", {}).duplicate(true)
	var best_slot := ""
	var best_missing_hp := 0
	for slot_name in ItemRules.ARMOR_SLOT_ORDER:
		var armor_item = armor_slots.get(slot_name, {}).duplicate(true)
		if armor_item.is_empty():
			continue
		var max_hp = int(armor_item.get("max_hp", 0))
		var current_hp = int(armor_item.get("current_hp", 0))
		var missing_hp = max_hp - current_hp
		if missing_hp > best_missing_hp:
			best_missing_hp = missing_hp
			best_slot = slot_name
	if best_slot == "":
		return {"character": updated, "success": false}
	var repaired = armor_slots.get(best_slot, {}).duplicate(true)
	repaired["current_hp"] = int(repaired.get("max_hp", repaired.get("current_hp", 0)))
	armor_slots[best_slot] = repaired
	equipment["armor"] = armor_slots
	updated["equipment"] = equipment
	return {
		"character": ItemRules.normalize_character_state(updated),
		"success": true,
		"message": "%s is restored to full HP." % str(repaired.get("name", best_slot))
	}

static func _success(character: Dictionary, message: String) -> Dictionary:
	return {"success": true, "character": ItemRules.normalize_character_state(character), "message": message}

static func _failure(character: Dictionary, message: String) -> Dictionary:
	return {"success": false, "character": ItemRules.normalize_character_state(character), "message": message}

static func _is_city_or_fortress(location: String) -> bool:
	return location.ends_with("City") or location.ends_with("Fortress")

static func _get_action_cost(action_id: String, context: Dictionary) -> int:
	var base_costs := {
		ACTION_REST: 2,
		ACTION_REPAIR_ARMOR: 2,
		ACTION_BUY_TORCH: 1,
		ACTION_BUY_PROVISION: 1,
		ACTION_RENT_BOAT: 1,
		ACTION_LIFT_CURSE: 120,
		ACTION_BUY_MINER_LAMP: 30,
		ACTION_BUY_ELVEN_BOOTS: 45,
		ACTION_STUDY_BASIC_MAGIC: 50,
		ACTION_BUY_GREEN_POTION: 20,
		ACTION_BUY_ORC_SWORD: 50,
	}
	var base_cost = int(base_costs.get(action_id, 0))
	if base_cost <= 0:
		return 0
	var faction_id = _get_city_faction_id(str(context.get("location", "")))
	var multiplier = ReputationRules.get_price_multiplier(context.get("reputation", {}), faction_id)
	return max(1, int(round(base_cost * multiplier)))

static func _get_city_faction_id(location: String) -> String:
	match GameData.get_city_location_race(location):
		"Human":
			return "human"
		"Dwarf":
			return "dwarven"
		"Elf":
			return "elven"
		"Gnome":
			return "gnome"
		"Goblin":
			return "goblin"
		"Orc":
			return "orc"
		_:
			return ""

static func _get_inventory_sale_value(character: Dictionary, item: Dictionary, sale_multiplier: float) -> int:
	var base_value = 1
	if _is_magic_inventory_item(item):
		base_value = max(0, (randi() % 6 + 1) - 1)
	for effect in item.get("effects", []):
		if str(effect.get("type", "")) == "sell_value_bonus":
			base_value += int(effect.get("amount", 0))
	if _character_has_race_tag(character, "sell_equipment_double_price") and str(item.get("kind", "")) != "consumable":
		base_value *= 2
	return max(0, int(round(float(base_value) * sale_multiplier)))

static func _is_magic_inventory_item(item: Dictionary) -> bool:
	if str(item.get("kind", "")) == "upgrade":
		return true
	if not item.get("effects", []).is_empty():
		return true
	if not item.get("usable_in", []).is_empty():
		return true
	return false

static func _character_has_race_tag(character: Dictionary, tag_name: String) -> bool:
	var race_definition = GameData.find_race_definition(str(character.get("race", "")))
	for tag in race_definition.get("tags", []):
		if str(tag) == tag_name:
			return true
	return false
