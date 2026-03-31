extends RefCounted
## CombatRules - combat helpers for weapons, armor, spells, and consumables.

const CharacterRules = preload("res://scripts/core/CharacterRules.gd")
const GameData = preload("res://scripts/autoload/GameData.gd")
const ItemRules = preload("res://scripts/core/ItemRules.gd")

const IRON_SIGIL_REMOVABLE_TRAITS = [
	"Horde",
	"Regeneration",
	"Sorcery",
	"Poison",
	"Paralyze",
	"Weakness",
	"Firebreath",
	"Necromancy",
	"Explosive",
]

static func build_world_event_monsters(event_dict: Dictionary) -> Array:
	if event_dict.is_empty() or not event_dict.has("hp"):
		return []

	var parsed = _parse_event_name(str(event_dict.get("event", "Monster")))
	var count = parsed.get("count", 1)
	var base_name = parsed.get("name", "Monster")
	var monsters: Array = []
	for i in range(count):
		monsters.append({
			"id": "%s_%d" % [base_name.to_lower().replace(" ", "_"), i + 1],
			"name": base_name,
			"hp": int(event_dict.get("hp", 1)),
			"hp_max": int(event_dict.get("hp", 1)),
			"damage": int(event_dict.get("dmg", 0)),
			"traits": event_dict.get("traits", []).duplicate(true),
			"statuses": [],
		})
	return monsters

static func player_attack(combat_state: Dictionary, character: Dictionary, target_id: String) -> Dictionary:
	var updated = combat_state.duplicate(true)
	var player_side = updated.get("player_side", {}).duplicate(true)
	var snapshot = ItemRules.normalize_character_state(character)
	var temporary_effects: Array = player_side.get("temporary_effects", []).duplicate(true)
	var monsters: Array = updated.get("enemy_side", {}).get("monsters", []).duplicate(true)
	var resolved_target_id = _resolve_target_id(monsters, target_id)
	if resolved_target_id == "":
		return _append_log(updated, {"type": "player_attack", "text": "There is no living target to attack."})

	var target_index = _find_monster_index(monsters, resolved_target_id)
	if target_index == -1:
		return _append_log(updated, {"type": "player_attack", "text": "There is no living target to attack."})

	var weapon = ItemRules.get_attack_weapon(snapshot, combat_requires_torch_hand(updated), temporary_effects)
	var roll_result = roll_player_weapon_damage(snapshot, weapon, temporary_effects)
	var target = monsters[target_index].duplicate(true)
	var damage = int(roll_result.get("damage", 0)) + ItemRules.calculate_damage_bonus(snapshot, target, weapon, temporary_effects)
	var ally_damage = _sum_ally_damage(player_side.get("allies", []))
	damage += ally_damage

	if ItemRules.should_double_damage_against_name(snapshot, weapon, str(target.get("name", "")), temporary_effects):
		damage *= 2

	if int(roll_result.get("roll_total", 0)) == ItemRules.get_instant_kill_roll(snapshot, weapon, temporary_effects):
		damage = int(target.get("hp", 0))

	damage = _apply_monster_defenses(snapshot, weapon, target, damage, temporary_effects)
	var double_strike = _consume_player_opening_double_strike(temporary_effects)
	var final_damage_multiplier = 1
	if double_strike and damage > 0:
		final_damage_multiplier = 2
	var damage_result = _apply_damage_to_monster(
		monsters,
		target_index,
		damage,
		false,
		final_damage_multiplier
	)
	var final_damage_dealt = int(damage_result.get("final_damage", damage))
	monsters = damage_result.get("monsters", monsters)
	target = monsters[target_index].duplicate(true)

	var enemy_side = updated.get("enemy_side", {}).duplicate(true)
	enemy_side["monsters"] = monsters
	updated["enemy_side"] = enemy_side

	var heal_from_hit = ItemRules.get_lifesteal_amount(snapshot, weapon, temporary_effects)
	if heal_from_hit > 0 and final_damage_dealt > 0:
		snapshot["hp"] = mini(int(snapshot.get("hp_max", 0)), int(snapshot.get("hp", 0)) + heal_from_hit)
	if int(monsters[target_index].get("hp", 0)) <= 0:
		var heal_from_kill = ItemRules.get_heal_on_kill_amount(snapshot, target, weapon, temporary_effects)
		if heal_from_kill > 0:
			snapshot["hp"] = mini(int(snapshot.get("hp_max", 0)), int(snapshot.get("hp", 0)) + heal_from_kill)
	player_side["temporary_effects"] = temporary_effects
	player_side["character_snapshot"] = snapshot
	updated["player_side"] = player_side

	var hit_text = "You hit %s for %d damage with %s." % [str(target.get("name", "Monster")), final_damage_dealt, str(roll_result.get("weapon_name", "your weapon"))]
	if ally_damage > 0:
		hit_text += " Allies add %d damage." % ally_damage
	if double_strike:
		hit_text += " Iron Sigil turns the opening blow into a crippling strike."
	updated = _append_log(updated, {"type": "player_attack", "text": hit_text})
	for line in damage_result.get("log_lines", []):
		updated = _append_log(updated, {"type": "trait", "text": str(line)})
	return updated

static func apply_iron_sigil_opening(combat_state: Dictionary) -> Dictionary:
	var updated = combat_state.duplicate(true)
	var enemy_side = updated.get("enemy_side", {}).duplicate(true)
	var monsters: Array = enemy_side.get("monsters", []).duplicate(true)
	var removed_lines: Array = []
	var hp_lines: Array = []
	var any_effect = false

	for i in range(monsters.size()):
		if int(monsters[i].get("hp", 0)) <= 0:
			continue
		var trait_result = _remove_random_iron_sigil_trait(monsters[i])
		monsters[i] = trait_result.get("monster", monsters[i]).duplicate(true)
		var removed_trait = str(trait_result.get("removed_trait", "")).strip_edges()
		if removed_trait != "":
			removed_lines.append("%s loses %s." % [str(monsters[i].get("name", "Monster")), removed_trait])
			any_effect = true
		monsters[i]["hp"] = max(0, int(monsters[i].get("hp", 0)) - 1)
		hp_lines.append("%s is marked for judgement and loses 1 HP." % str(monsters[i].get("name", "Monster")))
		any_effect = true

	enemy_side["monsters"] = monsters
	updated["enemy_side"] = enemy_side
	var player_side = updated.get("player_side", {}).duplicate(true)
	var temporary_effects: Array = player_side.get("temporary_effects", []).duplicate(true)
	if not _has_temporary_effect(temporary_effects, "iron_sigil_double_strike_pending"):
		temporary_effects.append({
			"type": "iron_sigil_double_strike_pending",
			"source": "Iron Sigil",
		})
		any_effect = true
	player_side["temporary_effects"] = temporary_effects
	updated["player_side"] = player_side

	if any_effect:
		updated = _append_log(updated, {"type": "sigil", "text": "The Iron Sigil lays judgement on the encounter."})
	for line in removed_lines:
		updated = _append_log(updated, {"type": "sigil", "text": line})
	for line in hp_lines:
		updated = _append_log(updated, {"type": "sigil", "text": line})
	if any_effect:
		updated = _append_log(updated, {"type": "sigil", "text": "Your first attack this battle will deal double final damage."})

	return {
		"combat_state": updated,
		"removed_lines": removed_lines,
		"hp_lines": hp_lines,
		"applied": any_effect,
	}

static func cast_spell(combat_state: Dictionary, character: Dictionary, spell_name: String, target_id: String = "") -> Dictionary:
	var updated = combat_state.duplicate(true)
	var normalized_name = GameData.canonical_spell_name(spell_name)
	if not GameData.spell_supports_timing(normalized_name, "combat"):
		return _append_log(updated, {"type": "spell", "text": "%s cannot be cast during combat." % normalized_name})
	var spell_definition = GameData.get_spell_definition(normalized_name)
	if spell_definition.is_empty():
		return _append_log(updated, {"type": "spell", "text": "%s was used." % normalized_name})

	var player_side = updated.get("player_side", {}).duplicate(true)
	var snapshot = ItemRules.normalize_character_state(player_side.get("character_snapshot", character))
	var enemy_side = updated.get("enemy_side", {}).duplicate(true)
	var monsters: Array = enemy_side.get("monsters", []).duplicate(true)
	var temporary_effects: Array = player_side.get("temporary_effects", []).duplicate(true)
	var log_lines: Array = []

	for effect in spell_definition.get("effects", []):
		var effect_type = str(effect.get("type", ""))
		if effect_type == "heal_self":
			snapshot["hp"] = mini(int(snapshot.get("hp_max", 0)), int(snapshot.get("hp", 0)) + int(effect.get("amount", 0)))
			log_lines.append("%s restores %d HP." % [normalized_name, int(effect.get("amount", 0))])
		elif effect_type == "damage_single":
			var resolved_target_id = _resolve_target_id(monsters, target_id)
			var target_index = _find_monster_index(monsters, resolved_target_id)
			if target_index != -1:
				var single_result = _apply_damage_to_monster(monsters, target_index, int(effect.get("amount", 0)))
				monsters = single_result.get("monsters", monsters)
				log_lines.append("%s hits %s for %d damage." % [normalized_name, monsters[target_index].get("name", "Monster"), int(effect.get("amount", 0))])
				for line in single_result.get("log_lines", []):
					log_lines.append(str(line))
		elif effect_type == "damage_all_enemies":
			for i in range(monsters.size()):
				var area_result = _apply_damage_to_monster(monsters, i, int(effect.get("amount", 0)))
				monsters = area_result.get("monsters", monsters)
				for line in area_result.get("log_lines", []):
					log_lines.append(str(line))
			log_lines.append("%s hits all enemies for %d damage." % [normalized_name, int(effect.get("amount", 0))])
		elif effect_type == "skip_target_next_attack" or effect_type == "skip_target_attacks":
			var resolved_target_id_for_status = _resolve_target_id(monsters, target_id)
			var target_index_for_status = _find_monster_index(monsters, resolved_target_id_for_status)
			var turns = int(effect.get("turns", 0))
			if turns <= 0 and str(effect.get("duration_roll", "")) == "1d6":
				turns = randi() % 6 + 1
			if target_index_for_status != -1 and turns > 0:
				_add_monster_status(monsters[target_index_for_status], "skip_attacks", turns)
				log_lines.append("%s disables %s for %d turns." % [normalized_name, monsters[target_index_for_status].get("name", "Monster"), turns])
		elif effect_type == "skip_all_enemy_attacks":
			temporary_effects.append({"type": "skip_all_enemy_attacks", "turns": int(effect.get("turns", 0))})
			log_lines.append("%s stops enemy attacks for %d turns." % [normalized_name, int(effect.get("turns", 0))])
		elif effect_type == "reduce_incoming_damage":
			temporary_effects.append({"type": "reduce_incoming_damage", "amount": int(effect.get("amount", 0))})
			log_lines.append("%s reduces incoming damage by %d." % [normalized_name, int(effect.get("amount", 0))])
		elif effect_type == "create_stackable_damage_shield":
			temporary_effects.append({"type": "magic_shield", "amount": int(effect.get("amount", 0))})
			log_lines.append("%s creates a %d-point shield." % [normalized_name, int(effect.get("amount", 0))])
		elif effect_type == "create_temporary_armor":
			var armor_amount = int(effect.get("hp", 0))
			if str(effect.get("duration", "")) == "until_leave_dungeon":
				snapshot = _upsert_active_effect(snapshot, {
					"type": "magic_shield",
					"amount": armor_amount,
					"duration": "until_leave_dungeon",
					"source": normalized_name,
				}, true)
			else:
				temporary_effects.append({"type": "magic_shield", "amount": armor_amount})
			log_lines.append("%s creates temporary armor with %d HP." % [normalized_name, armor_amount])
		elif effect_type == "create_light_source":
			temporary_effects.append({"type": "free_hands_light_source", "source": normalized_name})
			log_lines.append("%s creates hands-free light." % normalized_name)
		elif effect_type == "restore_spell_use":
			snapshot["spells"] = _restore_one_other_spell_use(snapshot.get("spells", []), normalized_name)
			log_lines.append("%s restores one spell use." % normalized_name)
		elif effect_type == "escape_combat" or effect_type == "teleport_to_empty_room":
			temporary_effects.append({"type": "escape_after_spell"})
			log_lines.append("%s lets you escape the fight." % normalized_name)
		elif effect_type == "gain_provisions":
			var amount = _roll_optional_formula(effect, "amount_roll", "amount")
			snapshot["provisions"] = max(0, int(snapshot.get("provisions", 0)) + amount)
			log_lines.append("%s creates %d provisions." % [normalized_name, amount])
		elif effect_type == "post_fight_heal_per_kill":
			temporary_effects.append({"type": "post_fight_heal_per_kill", "amount": int(effect.get("amount", 0)), "source": normalized_name})
			log_lines.append("%s will heal you after the fight for each kill." % normalized_name)
		elif effect_type == "post_fight_torches_per_kill":
			temporary_effects.append({"type": "post_fight_torches_per_kill", "amount": int(effect.get("amount", 0)), "source": normalized_name})
			log_lines.append("%s will recover torches after the fight for each kill." % normalized_name)
		elif effect_type == "destroy_trait_targets":
			for i in range(monsters.size()):
				if str(effect.get("trait", "")) in monsters[i].get("traits", []):
					var destroy_result = _apply_damage_to_monster(monsters, i, int(monsters[i].get("hp", 0)), true)
					monsters = destroy_result.get("monsters", monsters)
					for line in destroy_result.get("log_lines", []):
						log_lines.append(str(line))
			log_lines.append("%s destroys all %s foes in the room." % [normalized_name, str(effect.get("trait", ""))])
		elif effect_type == "summon_ally":
			var allies: Array = player_side.get("allies", []).duplicate(true)
			var ally = effect.get("ally", {}).duplicate(true)
			allies.append(ally)
			player_side["allies"] = allies
			if str(effect.get("duration", "")) == "until_exit_dungeon":
				snapshot = _append_persistent_summoned_ally(snapshot, ally, "until_exit_dungeon", normalized_name)
			log_lines.append("%s summons %s." % [normalized_name, effect.get("ally", {}).get("name", "an ally")])
		elif effect_type == "summon_multiple_allies":
			var ally_count = _roll_optional_formula(effect, "count_roll", "count")
			var multi_allies: Array = player_side.get("allies", []).duplicate(true)
			for _i in range(ally_count):
				var multi_ally = effect.get("ally", {}).duplicate(true)
				multi_allies.append(multi_ally)
				if str(effect.get("duration", "")) == "until_exit_dungeon":
					snapshot = _append_persistent_summoned_ally(snapshot, multi_ally, "until_exit_dungeon", normalized_name)
			player_side["allies"] = multi_allies
			log_lines.append("%s summons %d allies." % [normalized_name, ally_count])

	enemy_side["monsters"] = monsters
	updated["enemy_side"] = enemy_side
	player_side["temporary_effects"] = temporary_effects
	player_side["character_snapshot"] = CharacterRules.consume_spell_use(snapshot, normalized_name)
	updated["player_side"] = player_side
	for line in log_lines:
		updated = _append_log(updated, {"type": "spell", "text": line})
	return updated

static func enemy_attack(combat_state: Dictionary) -> Dictionary:
	var updated = combat_state.duplicate(true)
	var player_side = updated.get("player_side", {}).duplicate(true)
	var snapshot = ItemRules.normalize_character_state(player_side.get("character_snapshot", {}))
	var temporary_effects: Array = player_side.get("temporary_effects", []).duplicate(true)
	var alive_enemies = get_alive_monsters(updated)
	if alive_enemies.is_empty():
		return updated

	if _consume_skip_all_enemy_attacks(temporary_effects):
		player_side["temporary_effects"] = temporary_effects
		player_side["character_snapshot"] = snapshot
		updated["player_side"] = player_side
		return _append_log(updated, {"type": "enemy_attack", "text": "Enemy attacks are prevented this round."})

	var enemy_side = updated.get("enemy_side", {}).duplicate(true)
	var monsters: Array = enemy_side.get("monsters", []).duplicate(true)
	var normal_damage = 0
	var poison_damage = 0
	var deathtouch_triggered = false
	var paralyze_turns = 0
	var names: Array = []
	var trait_lines: Array = []
	var spawned_monsters: Array = []
	for i in range(monsters.size()):
		if int(monsters[i].get("hp", 0)) <= 0:
			continue
		if _consume_monster_skip_status(monsters[i]):
			continue
		var attack_state = _consume_attack_charge_statuses(monsters[i])
		monsters[i] = attack_state.get("monster", monsters[i])
		var trait_roll = randi() % 6 + 1
		var trigger_result = _apply_enemy_roll_triggers(monsters, i, snapshot, trait_roll)
		monsters = trigger_result.get("monsters", monsters)
		spawned_monsters.append_array(trigger_result.get("spawned_monsters", []))
		for line in trigger_result.get("log_lines", []):
			trait_lines.append(str(line))
		if bool(trigger_result.get("skip_attack", false)):
			normal_damage += int(trigger_result.get("bonus_damage", 0))
			if int(trigger_result.get("bonus_damage", 0)) > 0:
				names.append(str(monsters[i].get("name", "Monster")))
			continue
		var adjusted_damage = max(0, int(monsters[i].get("damage", 0)) - ItemRules.get_enemy_damage_penalty(snapshot, monsters[i]))
		adjusted_damage += int(attack_state.get("bonus_damage", 0))
		if bool(attack_state.get("poison_like", false)) or ("Poison" in monsters[i].get("traits", []) and not ItemRules.armor_absorbs_poison(snapshot)):
			poison_damage += adjusted_damage
		else:
			normal_damage += adjusted_damage
		if bool(attack_state.get("deathtouch", false)) and adjusted_damage > 0:
			deathtouch_triggered = true
		paralyze_turns = maxi(paralyze_turns, int(attack_state.get("paralyze_turns", 0)))
		names.append(str(monsters[i].get("name", "Monster")))
	if not spawned_monsters.is_empty():
		for monster in spawned_monsters:
			monsters.append(monster.duplicate(true))

	enemy_side["monsters"] = monsters
	updated["enemy_side"] = enemy_side
	if normal_damage + poison_damage <= 0:
		player_side["temporary_effects"] = temporary_effects
		player_side["character_snapshot"] = snapshot
		updated["player_side"] = player_side
		updated = _append_log(updated, {"type": "enemy_attack", "text": "The enemies fail to damage you."})
		for line in trait_lines:
			updated = _append_log(updated, {"type": "trait", "text": line})
		return updated

	var reduced_normal_damage = max(0, normal_damage - ItemRules.get_player_damage_reduction(snapshot, temporary_effects))
	var active_shield_result = _absorb_active_shield_damage(snapshot, reduced_normal_damage)
	snapshot = active_shield_result.get("character", snapshot)
	reduced_normal_damage = int(active_shield_result.get("remaining_damage", reduced_normal_damage))
	var shield_result = _absorb_magic_shield_damage(temporary_effects, reduced_normal_damage)
	reduced_normal_damage = int(shield_result.get("remaining_damage", reduced_normal_damage))
	temporary_effects = shield_result.get("temporary_effects", temporary_effects)
	var armor_result = _absorb_armor_damage(snapshot, reduced_normal_damage)
	snapshot = armor_result.get("character", snapshot)
	var hp_damage = int(armor_result.get("remaining_damage", 0)) + poison_damage
	snapshot["hp"] = max(0, int(snapshot.get("hp", 0)) - hp_damage)
	if deathtouch_triggered:
		snapshot["hp"] = 0
		trait_lines.append("A death-marked strike lands. You die instantly.")
	if paralyze_turns > 0 and int(snapshot.get("hp", 0)) > 0:
		temporary_effects = _append_or_extend_temporary_effect(temporary_effects, {
			"type": "skip_player_turns",
			"turns": paralyze_turns,
		}, "type")
		var turn_suffix = "s"
		if paralyze_turns == 1:
			turn_suffix = ""
		trait_lines.append("You are paralyzed and will lose %d turn%s." % [paralyze_turns, turn_suffix])

	player_side["temporary_effects"] = temporary_effects
	player_side["character_snapshot"] = snapshot
	updated["player_side"] = player_side
	var text = "%s deal %d total damage." % [", ".join(names), normal_damage + poison_damage]
	if poison_damage > 0:
		text += " %d bypasses armor." % poison_damage
	updated = _append_log(updated, {"type": "enemy_attack", "text": text})
	for line in trait_lines:
		updated = _append_log(updated, {"type": "trait", "text": line})
	return updated

static func get_alive_monsters(combat_state: Dictionary) -> Array:
	var alive: Array = []
	for monster in combat_state.get("enemy_side", {}).get("monsters", []):
		if int(monster.get("hp", 0)) > 0:
			alive.append(monster)
	return alive

static func choose_default_target_id(combat_state: Dictionary) -> String:
	var alive = get_alive_monsters(combat_state)
	if alive.is_empty():
		return ""
	return str(alive[0].get("id", ""))

static func is_victory(combat_state: Dictionary) -> bool:
	return get_alive_monsters(combat_state).is_empty()

static func is_defeat(combat_state: Dictionary) -> bool:
	return int(combat_state.get("player_side", {}).get("character_snapshot", {}).get("hp", 0)) <= 0

static func get_combat_character(combat_state: Dictionary) -> Dictionary:
	return ItemRules.normalize_character_state(combat_state.get("player_side", {}).get("character_snapshot", {}))

static func combat_requires_torch_hand(combat_state: Dictionary) -> bool:
	return not str(combat_state.get("dungeon_id", "")).is_empty()

static func resolve_opening_enemy_turn(combat_state: Dictionary) -> Dictionary:
	var updated = combat_state.duplicate(true)
	if str(updated.get("phase", "")) != "enemy_turn":
		return updated
	updated = enemy_attack(updated)
	if is_victory(updated) or is_defeat(updated):
		return updated
	return _advance_to_player_turn(updated, true)

static func resolve_end_of_player_turn(combat_state: Dictionary) -> Dictionary:
	var updated = combat_state.duplicate(true)
	if is_victory(updated) or is_defeat(updated):
		return updated
	updated["phase"] = "enemy_turn"
	updated = enemy_attack(updated)
	if is_victory(updated) or is_defeat(updated):
		return updated
	updated["round"] = int(updated.get("round", 1)) + 1
	return _advance_to_player_turn(updated, false)

static func get_persistent_allies(character: Dictionary, include_dungeon_effects: bool) -> Array:
	var allies: Array = []
	var updated = ItemRules.normalize_character_state(character)
	for effect in updated.get("active_effects", []):
		if str(effect.get("type", "")) != "summoned_ally":
			continue
		var duration = str(effect.get("duration", ""))
		if duration == "until_exit_dungeon" and not include_dungeon_effects:
			continue
		allies.append(effect.get("ally", {}).duplicate(true))
	return allies

static func roll_player_weapon_damage(character: Dictionary, weapon: Dictionary = {}, temporary_effects: Array = []) -> Dictionary:
	var active_weapon = weapon.duplicate(true)
	if active_weapon.is_empty():
		active_weapon = ItemRules.get_attack_weapon(character, true, temporary_effects)
	var formula = str(active_weapon.get("damage", "1d6-2"))
	var rolled_damage = _roll_damage_formula(formula)
	return {
		"weapon_name": str(active_weapon.get("name", "Fists")),
		"formula": formula,
		"roll_total": rolled_damage,
		"damage": rolled_damage
	}

static func _append_log(combat_state: Dictionary, entry: Dictionary) -> Dictionary:
	var updated = combat_state.duplicate(true)
	var entries: Array = updated.get("log", []).duplicate(true)
	entries.append(entry.duplicate(true))
	updated["log"] = entries
	return updated

static func _resolve_target_id(monsters: Array, requested_target_id: String) -> String:
	for monster in monsters:
		if str(monster.get("id", "")) == requested_target_id and int(monster.get("hp", 0)) > 0:
			return requested_target_id
	for monster in monsters:
		if int(monster.get("hp", 0)) > 0:
			return str(monster.get("id", ""))
	return ""

static func _find_monster_index(monsters: Array, target_id: String) -> int:
	for i in range(monsters.size()):
		if str(monsters[i].get("id", "")) == target_id:
			return i
	return -1

static func _apply_monster_defenses(character: Dictionary, weapon: Dictionary, target: Dictionary, damage: int, temporary_effects: Array) -> int:
	var adjusted_damage = max(0, damage)
	var traits: Array = target.get("traits", [])
	if "Stoneskin" in traits and adjusted_damage <= 3:
		adjusted_damage = 0
	if "Intangible" in traits and adjusted_damage % 2 == 0 and not ItemRules.weapon_has_trait_override(character, weapon, "ignore_trait", "trait", "Intangible", temporary_effects):
		adjusted_damage = 0
	return adjusted_damage

static func _apply_damage_to_monster(monsters: Array, target_index: int, damage: int, prevent_undead_revive: bool = false, final_damage_multiplier: int = 1) -> Dictionary:
	var updated_monsters: Array = monsters.duplicate(true)
	if target_index < 0 or target_index >= updated_monsters.size():
		return {"monsters": updated_monsters, "log_lines": []}
	var target = updated_monsters[target_index].duplicate(true)
	var log_lines: Array = []
	var final_damage = max(0, damage)
	if _monster_has_status(target, "weakness_exposed"):
		final_damage *= 2
		target["statuses"] = _remove_monster_status(target.get("statuses", []), "weakness_exposed")
		log_lines.append("%s is exposed and takes double damage." % str(target.get("name", "Monster")))
	if final_damage > 0 and final_damage_multiplier > 1:
		final_damage *= final_damage_multiplier
	target["hp"] = max(0, int(target.get("hp", 0)) - final_damage)
	if int(target.get("hp", 0)) <= 0 and not prevent_undead_revive and "Undead" in target.get("traits", []):
		var undead_trait = GameData.get_monster_trait("Undead")
		var revive_on = int(undead_trait.get("revive_on", 1))
		var revive_roll = randi() % 6 + 1
		if revive_roll == revive_on:
			target["hp"] = int(undead_trait.get("revive_hp", 1))
			target["statuses"] = _remove_monster_status(target.get("statuses", []), "weakness_exposed")
			log_lines.append("%s rises again with %d HP." % [str(target.get("name", "Monster")), int(target.get("hp", 1))])
	updated_monsters[target_index] = target
	return {
		"monsters": updated_monsters,
		"log_lines": log_lines,
		"final_damage": final_damage,
	}

static func _apply_enemy_roll_triggers(monsters: Array, monster_index: int, character: Dictionary, trait_roll: int) -> Dictionary:
	var updated_monsters: Array = monsters.duplicate(true)
	if monster_index < 0 or monster_index >= updated_monsters.size():
		return {"monsters": updated_monsters, "log_lines": [], "spawned_monsters": [], "skip_attack": false}
	var monster = updated_monsters[monster_index].duplicate(true)
	var traits: Array = monster.get("traits", []).duplicate(true)
	var log_lines: Array = []
	var spawned_monsters: Array = []
	var skip_attack = false
	if trait_roll == 6 and traits.has("Weakness"):
		monster["statuses"] = _upsert_monster_status(monster.get("statuses", []), {"type": "weakness_exposed"})
		log_lines.append("%s leaves an opening." % str(monster.get("name", "Monster")))
	if trait_roll == 1:
		if traits.has("Explosive"):
			var explosion_damage = int(monster.get("hp", 0))
			monster["hp"] = 0
			monster["statuses"] = _remove_monster_status(monster.get("statuses", []), "weakness_exposed")
			log_lines.append("%s explodes for %d damage." % [str(monster.get("name", "Monster")), explosion_damage])
			updated_monsters[monster_index] = monster
			return {
				"monsters": updated_monsters,
				"log_lines": log_lines,
				"spawned_monsters": spawned_monsters,
				"skip_attack": true,
				"bonus_damage": explosion_damage,
				"poison_like": false,
			}
		if traits.has("Firebreath"):
			monster["statuses"] = _upsert_monster_status(monster.get("statuses", []), {"type": "firebreath_charged", "amount": 10})
			log_lines.append("%s inhales and readies a fiery blast." % str(monster.get("name", "Monster")))
		if traits.has("Sorcery"):
			monster["statuses"] = _upsert_monster_status(monster.get("statuses", []), {"type": "sorcery_charged", "amount": randi() % 6 + 1})
			log_lines.append("%s weaves a volatile spell." % str(monster.get("name", "Monster")))
		if traits.has("Deathtouch"):
			monster["statuses"] = _upsert_monster_status(monster.get("statuses", []), {"type": "deathtouch_charged"})
			log_lines.append("%s's next hit becomes lethal." % str(monster.get("name", "Monster")))
		if traits.has("Paralyze"):
			monster["statuses"] = _upsert_monster_status(monster.get("statuses", []), {"type": "paralyze_charged", "turns": randi() % 6 + 1})
			log_lines.append("%s gathers numbing force." % str(monster.get("name", "Monster")))
		if traits.has("Regeneration"):
			var heal_amount = int(GameData.get_monster_trait("Regeneration").get("amount", 6))
			monster["hp"] = mini(int(monster.get("hp_max", monster.get("hp", 0))), int(monster.get("hp", 0)) + heal_amount)
			log_lines.append("%s regenerates %d HP." % [str(monster.get("name", "Monster")), heal_amount])
		if traits.has("Horde"):
			var orc = GameData.get_monster_trait("Horde").get("monster", {}).duplicate(true)
			if not orc.is_empty():
				spawned_monsters.append(_build_spawned_monster(orc, updated_monsters.size() + spawned_monsters.size()))
				log_lines.append("%s calls in an Orc." % str(monster.get("name", "Monster")))
		if traits.has("Necromancy"):
			var skeleton = GameData.get_monster_trait("Necromancy").get("monster", {}).duplicate(true)
			if not skeleton.is_empty():
				spawned_monsters.append(_build_spawned_monster(skeleton, updated_monsters.size() + spawned_monsters.size()))
				log_lines.append("%s raises a Skeleton." % str(monster.get("name", "Monster")))
	updated_monsters[monster_index] = monster
	return {
		"monsters": updated_monsters,
		"log_lines": log_lines,
		"spawned_monsters": spawned_monsters,
		"skip_attack": skip_attack,
	}

static func _consume_attack_charge_statuses(monster: Dictionary) -> Dictionary:
	var updated_monster = monster.duplicate(true)
	var statuses: Array = updated_monster.get("statuses", []).duplicate(true)
	var kept_statuses: Array = []
	var bonus_damage = 0
	var deathtouch = false
	var paralyze_turns = 0
	var poison_like = false
	for status in statuses:
		var status_type = str(status.get("type", ""))
		if status_type == "firebreath_charged":
			bonus_damage += int(status.get("amount", 10))
		elif status_type == "sorcery_charged":
			bonus_damage += int(status.get("amount", 0))
		elif status_type == "deathtouch_charged":
			deathtouch = true
		elif status_type == "paralyze_charged":
			paralyze_turns = maxi(paralyze_turns, int(status.get("turns", 0)))
		else:
			kept_statuses.append(status.duplicate(true))
	updated_monster["statuses"] = kept_statuses
	return {
		"monster": updated_monster,
		"bonus_damage": bonus_damage,
		"deathtouch": deathtouch,
		"paralyze_turns": paralyze_turns,
		"poison_like": poison_like,
	}

static func _sum_ally_damage(allies: Array) -> int:
	var total = 0
	for ally in allies:
		total += int(ally.get("damage", 0))
	return total

static func _consume_skip_all_enemy_attacks(temporary_effects: Array) -> bool:
	for i in range(temporary_effects.size()):
		if str(temporary_effects[i].get("type", "")) != "skip_all_enemy_attacks":
			continue
		var turns = int(temporary_effects[i].get("turns", 0))
		if turns > 0:
			temporary_effects[i]["turns"] = turns - 1
			return true
	return false

static func _consume_player_opening_double_strike(temporary_effects: Array) -> bool:
	for i in range(temporary_effects.size()):
		if str(temporary_effects[i].get("type", "")) != "iron_sigil_double_strike_pending":
			continue
		temporary_effects.remove_at(i)
		return true
	return false

static func _has_temporary_effect(temporary_effects: Array, effect_type: String) -> bool:
	for effect in temporary_effects:
		if str(effect.get("type", "")) == effect_type:
			return true
	return false

static func _consume_player_skip_turn(temporary_effects: Array) -> bool:
	for i in range(temporary_effects.size()):
		if str(temporary_effects[i].get("type", "")) != "skip_player_turns":
			continue
		var turns = int(temporary_effects[i].get("turns", 0))
		if turns > 0:
			temporary_effects[i]["turns"] = turns - 1
			return true
	return false

static func _advance_to_player_turn(combat_state: Dictionary, increment_round_before_first_skip_attack: bool) -> Dictionary:
	var updated = combat_state.duplicate(true)
	updated["phase"] = "player_turn"
	var player_side = updated.get("player_side", {}).duplicate(true)
	var temporary_effects: Array = player_side.get("temporary_effects", []).duplicate(true)
	var increment_before_attack = increment_round_before_first_skip_attack
	while _consume_player_skip_turn(temporary_effects):
		player_side["temporary_effects"] = temporary_effects
		updated["player_side"] = player_side
		updated = _append_log(updated, {"type": "status", "text": "You are paralyzed and lose your turn."})
		if increment_before_attack:
			updated["round"] = int(updated.get("round", 1)) + 1
		updated["phase"] = "enemy_turn"
		updated = enemy_attack(updated)
		if is_victory(updated) or is_defeat(updated):
			return updated
		if not increment_before_attack:
			updated["round"] = int(updated.get("round", 1)) + 1
		updated["phase"] = "player_turn"
		player_side = updated.get("player_side", {}).duplicate(true)
		temporary_effects = player_side.get("temporary_effects", []).duplicate(true)
		increment_before_attack = false
	player_side["temporary_effects"] = temporary_effects
	updated["player_side"] = player_side
	return updated

static func _consume_monster_skip_status(monster: Dictionary) -> bool:
	var statuses: Array = monster.get("statuses", []).duplicate(true)
	var skipped = false
	for i in range(statuses.size()):
		if str(statuses[i].get("type", "")) != "skip_attacks":
			continue
		var turns = int(statuses[i].get("turns", 0))
		if turns > 0:
			statuses[i]["turns"] = turns - 1
			skipped = true
			break
	monster["statuses"] = statuses
	return skipped

static func _add_monster_status(monster: Dictionary, status_type: String, turns: int) -> void:
	var statuses: Array = monster.get("statuses", []).duplicate(true)
	statuses.append({"type": status_type, "turns": turns})
	monster["statuses"] = statuses

static func _remove_random_iron_sigil_trait(monster: Dictionary) -> Dictionary:
	var updated_monster = monster.duplicate(true)
	var traits: Array = updated_monster.get("traits", []).duplicate(true)
	var removable: Array = []
	for trait in traits:
		var trait_name = str(trait)
		if IRON_SIGIL_REMOVABLE_TRAITS.has(trait_name):
			removable.append(trait_name)
	if removable.is_empty():
		return {
			"monster": updated_monster,
			"removed_trait": "",
		}
	var removed_trait = removable[randi() % removable.size()]
	var kept_traits: Array = []
	var removed = false
	for trait in traits:
		var trait_name = str(trait)
		if not removed and trait_name == removed_trait:
			removed = true
			continue
		kept_traits.append(trait)
	updated_monster["traits"] = kept_traits
	return {
		"monster": updated_monster,
		"removed_trait": removed_trait,
	}

static func _monster_has_status(monster: Dictionary, status_type: String) -> bool:
	for status in monster.get("statuses", []):
		if str(status.get("type", "")) == status_type:
			return true
	return false

static func _remove_monster_status(statuses: Array, status_type: String) -> Array:
	var kept: Array = []
	for status in statuses:
		if str(status.get("type", "")) == status_type:
			continue
		kept.append(status.duplicate(true))
	return kept

static func _upsert_monster_status(statuses: Array, new_status: Dictionary) -> Array:
	var updated_statuses: Array = statuses.duplicate(true)
	var target_type = str(new_status.get("type", ""))
	for i in range(updated_statuses.size()):
		if str(updated_statuses[i].get("type", "")) != target_type:
			continue
		updated_statuses[i] = new_status.duplicate(true)
		return updated_statuses
	updated_statuses.append(new_status.duplicate(true))
	return updated_statuses

static func _append_or_extend_temporary_effect(temporary_effects: Array, effect: Dictionary, merge_key: String) -> Array:
	var updated_effects: Array = temporary_effects.duplicate(true)
	var merge_value = str(effect.get(merge_key, ""))
	for i in range(updated_effects.size()):
		if str(updated_effects[i].get(merge_key, "")) != merge_value:
			continue
		updated_effects[i]["turns"] = maxi(int(updated_effects[i].get("turns", 0)), int(effect.get("turns", 0)))
		return updated_effects
	updated_effects.append(effect.duplicate(true))
	return updated_effects

static func _build_spawned_monster(template: Dictionary, index_hint: int) -> Dictionary:
	var base_name = str(template.get("name", "Monster"))
	return {
		"id": "%s_spawn_%d" % [base_name.to_lower().replace(" ", "_"), index_hint],
		"name": base_name,
		"hp": int(template.get("hp", 1)),
		"hp_max": int(template.get("hp", 1)),
		"damage": int(template.get("damage", template.get("dmg", 0))),
		"traits": template.get("traits", []).duplicate(true),
		"statuses": [],
	}

static func _upsert_active_effect(character: Dictionary, effect: Dictionary, merge_by_source: bool = false) -> Dictionary:
	var updated = ItemRules.normalize_character_state(character)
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

static func _append_persistent_summoned_ally(character: Dictionary, ally: Dictionary, duration: String, source: String) -> Dictionary:
	return _upsert_active_effect(character, {
		"type": "summoned_ally",
		"ally": ally.duplicate(true),
		"duration": duration,
		"source": source,
	})

static func _absorb_magic_shield_damage(temporary_effects: Array, damage: int) -> Dictionary:
	var remaining = damage
	for i in range(temporary_effects.size()):
		if str(temporary_effects[i].get("type", "")) != "magic_shield":
			continue
		if remaining <= 0:
			break
		var shield_amount = int(temporary_effects[i].get("amount", 0))
		var absorbed = mini(shield_amount, remaining)
		temporary_effects[i]["amount"] = shield_amount - absorbed
		remaining -= absorbed
	return {
		"temporary_effects": temporary_effects,
		"remaining_damage": remaining
	}

static func _absorb_active_shield_damage(character: Dictionary, damage: int) -> Dictionary:
	var updated = ItemRules.normalize_character_state(character)
	var remaining = damage
	var active_effects: Array = updated.get("active_effects", []).duplicate(true)
	for i in range(active_effects.size()):
		if str(active_effects[i].get("type", "")) != "magic_shield":
			continue
		if remaining <= 0:
			break
		var shield_amount = int(active_effects[i].get("amount", 0))
		if shield_amount <= 0:
			continue
		var absorbed = mini(shield_amount, remaining)
		active_effects[i]["amount"] = shield_amount - absorbed
		remaining -= absorbed
	var kept_effects: Array = []
	for effect in active_effects:
		if str(effect.get("type", "")) == "magic_shield" and int(effect.get("amount", 0)) <= 0:
			continue
		kept_effects.append(effect.duplicate(true))
	updated["active_effects"] = kept_effects
	return {
		"character": ItemRules.normalize_character_state(updated),
		"remaining_damage": remaining
	}

static func _absorb_armor_damage(character: Dictionary, damage: int) -> Dictionary:
	var updated = ItemRules.normalize_character_state(character)
	var remaining = damage
	var equipment = updated.get("equipment", {}).duplicate(true)
	var armor_slots = equipment.get("armor", {}).duplicate(true)
	for slot_name in ItemRules.ARMOR_SLOT_ORDER:
		if remaining <= 0:
			break
		var armor_item = armor_slots.get(slot_name, {}).duplicate(true)
		if armor_item.is_empty():
			continue
		var current_hp = int(armor_item.get("current_hp", 0))
		if current_hp <= 0:
			continue
		var absorbed = mini(current_hp, remaining)
		armor_item["current_hp"] = current_hp - absorbed
		armor_slots[slot_name] = armor_item
		remaining -= absorbed
	equipment["armor"] = armor_slots
	updated["equipment"] = equipment
	return {
		"character": ItemRules.normalize_character_state(updated),
		"remaining_damage": remaining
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

static func _roll_optional_formula(effect: Dictionary, roll_key: String, flat_key: String) -> int:
	if str(effect.get(roll_key, "")) == "1d6":
		return randi() % 6 + 1
	if str(effect.get(roll_key, "")) == "2d6":
		return (randi() % 6 + 1) + (randi() % 6 + 1)
	return int(effect.get(flat_key, 0))

static func _roll_damage_formula(formula: String) -> int:
	var text = formula.strip_edges().to_lower()
	var die_count = 1
	var die_size = 6
	var modifier = 0
	var d_index = text.find("d")
	if d_index == -1:
		return max(0, int(text))
	var die_count_text = text.substr(0, d_index)
	if die_count_text != "":
		die_count = max(1, int(die_count_text))
	var rest = text.substr(d_index + 1)
	var modifier_index = -1
	for i in range(rest.length()):
		var ch = rest[i]
		if ch == "+" or ch == "-":
			modifier_index = i
			break
	if modifier_index == -1:
		die_size = max(1, int(rest))
	else:
		die_size = max(1, int(rest.substr(0, modifier_index)))
		modifier = int(rest.substr(modifier_index))
	var total = 0
	for _i in range(die_count):
		total += randi() % die_size + 1
	return max(0, total + modifier)

static func _parse_event_name(event_name: String) -> Dictionary:
	var text = event_name.strip_edges()
	if text.begins_with("1d6 "):
		return {"count": randi() % 6 + 1, "name": text.substr(4).strip_edges()}
	var parts = text.split(" ", false, 1)
	if parts.size() >= 2 and parts[0].is_valid_int():
		return {"count": max(1, int(parts[0])), "name": parts[1].strip_edges()}
	return {"count": 1, "name": text}
