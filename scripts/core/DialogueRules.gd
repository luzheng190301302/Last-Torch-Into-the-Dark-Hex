extends RefCounted
## DialogueRules - lightweight lookup layer for NPC dialogue and interaction topics.

const ReputationRules = preload("res://scripts/core/ReputationRules.gd")
const WorldGoalRules = preload("res://scripts/core/WorldGoalRules.gd")
const WorldIntelRules = preload("res://scripts/core/WorldIntelRules.gd")
const SigilTrailRules = preload("res://scripts/core/SigilTrailRules.gd")

static func get_topics_for_npc(npc: Dictionary, context: Dictionary = {}) -> Array:
	var tables = GameData.get_dialogue_tables()
	var topics: Array = []
	var pool: Array = npc.get("dialogue_pool", []).duplicate(true)
	var reputation = context.get("reputation", {})
	var faction_id = str(npc.get("faction_id", ""))
	var reaction_band = ReputationRules.get_reaction_band(reputation, faction_id)

	for topic_id in pool:
		var topic = tables.get("topics", {}).get(str(topic_id), {})
		if topic.is_empty():
			continue
		var allowed_bands: Array = topic.get("allowed_reaction_bands", [])
		if not allowed_bands.is_empty() and not allowed_bands.has(reaction_band):
			continue
		topics.append(topic.duplicate(true))
	return topics

static func build_dialogue_payload(npc: Dictionary, context: Dictionary = {}) -> Dictionary:
	return {
		"npc": npc.duplicate(true),
		"topics": get_topics_for_npc(npc, context),
		"reaction_band": ReputationRules.get_reaction_band(context.get("reputation", {}), str(npc.get("faction_id", ""))),
		"body_text": _opening_line(npc, context),
	}

static func resolve_topic(npc: Dictionary, topic_id: String, context: Dictionary = {}) -> Dictionary:
	var result = {
		"body_text": "The conversation goes nowhere.",
		"world_goal": context.get("world_goal", {}).duplicate(true),
		"world_intel": context.get("world_intel", {}).duplicate(true),
		"reputation": context.get("reputation", {}).duplicate(true),
		"status_text": "",
	}

	match topic_id:
		"ask_old_seals":
			result = _resolve_old_seals_topic(npc, context)
		"ask_rumors":
			result = _resolve_rumors_topic(npc, context)
		"ask_hazards":
			result = _resolve_hazards_topic(npc, context)
		"ask_extra_dungeons":
			result = _resolve_extra_dungeons_topic(npc, context)
		"trade_supplies":
			result = _resolve_trade_supplies_topic(npc, context)
		_:
			result["body_text"] = "They have nothing useful to add right now."
	return result

static func _resolve_old_seals_topic(npc: Dictionary, context: Dictionary) -> Dictionary:
	var world_goal = context.get("world_goal", {}).duplicate(true)
	var sigil_id = _current_old_seal_target(world_goal)
	var sigil = WorldGoalRules.get_sigil_state(world_goal, sigil_id)
	var npc_id = str(npc.get("id", "unknown_npc"))
	var clue_id = "%s_clue_%s" % [sigil_id, npc_id]
	var has_knowledge_clue = WorldGoalRules.has_sigil_clue_type(world_goal, sigil_id, "knowledge")
	var sigil_status = str(sigil.get("status", WorldGoalRules.STATUS_HIDDEN))
	var known_clues: Array = sigil.get("clues", []).duplicate(true)
	var clue_already_known = false
	for clue in known_clues:
		if clue is Dictionary and str(clue.get("id", "")) == clue_id:
			clue_already_known = true
			break

	world_goal = WorldGoalRules.reveal_sigil_rumor(world_goal, sigil_id, npc_id)
	var body_text = ""
	var loremaster_title = _loremaster_title(npc)
	var city_flavor = _city_flavor(npc)
	var seal_intro = _persona_line(npc, "seal_intro")
	var seal_repeat = _persona_line(npc, "seal_repeat")
	var seal_close = _persona_line(npc, "seal_close")
	var sigil_label = _sigil_label(sigil_id)
	if bool(sigil.get("claimed", false)):
		body_text = _join_dialogue_lines([
			"%s lowers their voice and gives you a tired nod." % loremaster_title,
			"\"Then the oldest warning in these records has finally been answered.",
			"The %s is no longer a rumor for archivists and cowards." % sigil_label.to_lower(),
			"It is something you carry.\"",
		])
	elif str(sigil.get("anchor_dungeon_id", "")).strip_edges() != "" or sigil_status == WorldGoalRules.STATUS_ACCESS_OPEN:
		var anchor_name = str(sigil.get("anchor_dungeon_name", "")).strip_edges()
		if anchor_name == "":
			anchor_name = "the sealed stronghold"
		body_text = _join_dialogue_lines([
			"%s %s" % [loremaster_title, seal_repeat],
			"\"%s" % city_flavor,
			"I have no newer clue for you now.",
			"The trail already points to %s." % anchor_name,
			"%s\"" % seal_close,
		])
	elif has_knowledge_clue or clue_already_known:
		var region_hint = str(sigil.get("trail_plan", {}).get("region_hint_summary", "")).strip_edges()
		if region_hint == "":
			region_hint = "Follow the land itself now, not the archive shelves."
		body_text = _join_dialogue_lines([
			"%s %s" % [loremaster_title, seal_repeat],
			"\"%s" % city_flavor,
			_sigil_repeat_line(sigil_id),
			"I have already given you the shape of the warning.",
			region_hint,
			"%s\"" % seal_close,
		])
	else:
		world_goal = WorldGoalRules.grant_sigil_clue(world_goal, sigil_id, {
			"id": clue_id,
			"source": npc_id,
			"summary": _sigil_knowledge_summary(sigil_id),
			"clue_type": "knowledge",
		})
		body_text = _join_dialogue_lines([
			"%s %s" % [loremaster_title, seal_intro],
			"\"%s" % city_flavor,
			_sigil_intro_line_a(sigil_id),
			_sigil_intro_line_b(sigil_id),
			_sigil_intro_line_c(sigil_id),
			"%s\"" % seal_close,
		])

	return {
		"body_text": body_text,
		"world_goal": world_goal,
		"world_intel": context.get("world_intel", {}).duplicate(true),
		"reputation": context.get("reputation", {}).duplicate(true),
		"status_text": "The %s is now part of your active investigation." % sigil_label,
		"sigil_id": sigil_id,
	}

static func _current_old_seal_target(world_goal: Dictionary) -> String:
	for sigil_id in ["iron", "grave", "rift"]:
		var sigil = WorldGoalRules.get_sigil_state(world_goal, sigil_id)
		if not bool(sigil.get("claimed", false)):
			return sigil_id
	return "rift"

static func _sigil_label(sigil_id: String) -> String:
	match sigil_id:
		"grave":
			return "Grave Sigil"
		"rift":
			return "Rift Sigil"
		_:
			return "Iron Sigil"

static func _sigil_knowledge_summary(sigil_id: String) -> String:
	match sigil_id:
		"grave":
			return "A drowned seal was hidden in a swamp that refused to bury its dead."
		"rift":
			return "A broken seal was hidden near a portal where the land was forced open."
		_:
			return "An old seal was hidden beneath a fortress of iron and law."

static func _sigil_repeat_line(sigil_id: String) -> String:
	match sigil_id:
		"grave":
			return "One of the old seals lies where the swamp remembers the dead better than any cemetery."
		"rift":
			return "One of the old seals lies where a gate still gnaws at the shape of the world."
		_:
			return "One of the old seals lies beneath the works of kings, wardens, and lockmakers."

static func _sigil_intro_line_a(sigil_id: String) -> String:
	match sigil_id:
		"grave":
			return "Another of the oldest seals was hidden where the ground itself had gone soft with the memory of the dead:"
		"rift":
			return "Another of the oldest seals was hidden where a gate tore the land and never fully closed:"
		_:
			return "One of the oldest seals was hidden where rulers feared revolt the most:"

static func _sigil_intro_line_b(sigil_id: String) -> String:
	match sigil_id:
		"grave":
			return "under black reeds, drowned markers, stagnant water, and old funeral stone."
		"rift":
			return "near a lone portal, warped survey lines, and the hollow left by things that crossed through."
		_:
			return "under iron, oaths, barred halls, and the memory of punishment."

static func _sigil_intro_line_c(sigil_id: String) -> String:
	match sigil_id:
		"grave":
			return "If you want that trail, stop looking for noble tombs and start looking for the mire that does not let bones rest."
		"rift":
			return "If you want that trail, stop looking for grand towers and find the gate everyone sensible chose to abandon."
		_:
			return "If you want that trail, stop asking about glorious keeps."

static func _resolve_rumors_topic(npc: Dictionary, context: Dictionary) -> Dictionary:
	var reaction_band = ReputationRules.get_reaction_band(context.get("reputation", {}), str(npc.get("faction_id", "")))
	var rumor_summary = "Travelers say a dangerous site lies somewhere beyond the nearest settled roads."
	var body_text = _join_dialogue_lines([
		"%s %s" % [_loremaster_title(npc), _persona_line(npc, "rumor_intro")],
		"After sorting rumor from fear, they give you the version they believe.",
		"Somewhere beyond the nearest settled roads lies a site people only describe as",
		"\"worth the risk if you can make it back alive.\"",
		"It is still vague, but not empty.",
	])
	if reaction_band == "trusted" or reaction_band == "revered":
		rumor_summary = "A reliable local rumor points toward a dangerous site beyond the nearest settled roads."
		body_text = _join_dialogue_lines([
			"%s %s" % [_loremaster_title(npc), _persona_line(npc, "rumor_trusted_intro")],
			"\"A real place, not tavern smoke.",
			"Worked stone.",
			"Old seals on the lintels.",
			"Doors built to keep something in as much as keep thieves out.",
			"%s\"" % _persona_line(npc, "rumor_close"),
		])
	var world_intel = WorldIntelRules.append_entry(context.get("world_intel", {}), WorldIntelRules.BUCKET_RUMORS, {
		"id": _next_intel_id("rumor"),
		"summary": rumor_summary,
		"source": str(npc.get("id", "")),
	})
	return {
		"body_text": body_text,
		"world_goal": context.get("world_goal", {}).duplicate(true),
		"world_intel": world_intel,
		"reputation": context.get("reputation", {}).duplicate(true),
		"status_text": "A new rumor has been added to your journal.",
	}

static func _resolve_hazards_topic(npc: Dictionary, context: Dictionary) -> Dictionary:
	var coord_text = _format_hex_label(npc.get("current_hex", null))
	var world_intel = WorldIntelRules.upsert_entry(context.get("world_intel", {}), WorldIntelRules.BUCKET_HAZARDS, {
		"id": "nearby_hazard_warning",
		"summary": "Locals warn that unstable weather and dangerous terrain have been reported on routes near %s." % coord_text,
		"source": str(npc.get("id", "")),
	})
	return {
		"body_text": _join_dialogue_lines([
			"%s %s" % [_loremaster_title(npc), _persona_line(npc, "hazard_intro")],
			"\"%s" % _persona_line(npc, "hazard_open"),
			"Routes near %s have already chewed through pack trains, scouts, and fools in equal measure." % coord_text,
			"Weather breaks fast there.",
			"Crossings turn on you.",
			"%s\"" % _persona_line(npc, "hazard_close"),
		]),
		"world_goal": context.get("world_goal", {}).duplicate(true),
		"world_intel": world_intel,
		"reputation": context.get("reputation", {}).duplicate(true),
		"status_text": "A hazard warning has been recorded in your journal.",
	}

static func _resolve_extra_dungeons_topic(npc: Dictionary, context: Dictionary) -> Dictionary:
	var location_label = _format_hex_label(npc.get("current_hex", null))
	var lead_id = "extra_dungeon_%s" % str(npc.get("id", "traveler"))
	var world_intel = WorldIntelRules.upsert_entry(context.get("world_intel", {}), WorldIntelRules.BUCKET_EXTRA_DUNGEONS, {
		"id": lead_id,
		"summary": "A traveler reports an unexplored dungeon lead near %s." % location_label,
		"source": str(npc.get("id", "")),
		"anchor_hex": npc.get("current_hex", null),
	})
	return {
		"body_text": "The traveler sketches a rough route in the dust and marks a place they refused to enter alone. It may be a side dungeon, not part of the oldest seals, but it sounds profitable enough to investigate.",
		"world_goal": context.get("world_goal", {}).duplicate(true),
		"world_intel": world_intel,
		"reputation": context.get("reputation", {}).duplicate(true),
		"status_text": "A possible dungeon lead has been added to your journal.",
	}

static func _resolve_trade_supplies_topic(npc: Dictionary, context: Dictionary) -> Dictionary:
	var faction_id = str(npc.get("faction_id", ""))
	var multiplier = ReputationRules.get_price_multiplier(context.get("reputation", {}), faction_id)
	var price_note = "standard terms"
	if multiplier < 1.0:
		price_note = "friendly terms"
	elif multiplier > 1.0:
		price_note = "guarded, expensive terms"
	return {
		"body_text": "The trader opens their packs and quotes %s. The actual buy/sell interface is not connected yet, but the conversation layer is ready for it." % price_note,
		"world_goal": context.get("world_goal", {}).duplicate(true),
		"world_intel": context.get("world_intel", {}).duplicate(true),
		"reputation": context.get("reputation", {}).duplicate(true),
		"status_text": "Trade reputation modifier: x%.2f." % multiplier,
	}

static func _opening_line(npc: Dictionary, context: Dictionary) -> String:
	var reaction_band = ReputationRules.get_reaction_band(context.get("reputation", {}), str(npc.get("faction_id", "")))
	var title = _loremaster_title(npc)
	if str(npc.get("role", "")) == "loremaster":
		match reaction_band:
			"revered":
				return _join_dialogue_lines([
					"%s %s" % [title, _persona_line(npc, "opening_revered_intro")],
					"\"%s" % _persona_line(npc, "opening_revered_line_1"),
					"%s\"" % _persona_line(npc, "opening_revered_line_2"),
				])
			"trusted":
				return _join_dialogue_lines([
					"%s %s" % [title, _persona_line(npc, "opening_trusted_intro")],
					"\"%s" % _persona_line(npc, "opening_trusted_line_1"),
					"%s\"" % _persona_line(npc, "opening_trusted_line_2"),
				])
			"distrusted":
				return _join_dialogue_lines([
					"%s %s" % [title, _persona_line(npc, "opening_distrusted_intro")],
					"\"%s" % _persona_line(npc, "opening_distrusted_line_1"),
					"%s" % _persona_line(npc, "opening_distrusted_line_2"),
					"%s\"" % _persona_line(npc, "opening_distrusted_line_3"),
				])
			"hunted":
				return _join_dialogue_lines([
					"%s %s" % [title, _persona_line(npc, "opening_hunted_intro")],
					"\"%s" % _persona_line(npc, "opening_hunted_line_1"),
					"%s\"" % _persona_line(npc, "opening_hunted_line_2"),
				])
			_:
				return _join_dialogue_lines([
					"%s %s" % [title, _persona_line(npc, "opening_neutral_intro")],
					"%s" % _persona_line(npc, "opening_neutral_line_1"),
					"%s" % _persona_line(npc, "opening_neutral_line_2"),
				])
	match reaction_band:
		"revered":
			return "The %s recognizes you immediately and offers their best information without hesitation." % str(npc.get("role", "npc"))
		"trusted":
			return "The %s seems glad to see you and gestures for you to ask what you need." % str(npc.get("role", "npc"))
		"distrusted":
			return "The %s eyes you carefully before agreeing to talk." % str(npc.get("role", "npc"))
		"hunted":
			return "The %s looks ready to call the guards, but lets you speak for a moment." % str(npc.get("role", "npc"))
		_:
			return "The %s waits quietly, ready to answer a few questions." % str(npc.get("role", "npc"))

static func _next_intel_id(prefix: String) -> String:
	return "%s_%d" % [prefix, Time.get_ticks_msec()]

static func _format_hex_label(coord) -> String:
	if coord is Vector2i:
		return "(%d, %d)" % [coord.x, coord.y]
	if coord is Array and coord.size() >= 2:
		return "(%s, %s)" % [str(coord[0]), str(coord[1])]
	return "the nearby wilds"

static func _loremaster_title(npc: Dictionary) -> String:
	var name = str(npc.get("name", "The loremaster"))
	if name == "":
		return "The loremaster"
	return name

static func _city_flavor(npc: Dictionary) -> String:
	match str(npc.get("faction_id", "")):
		"dwarven":
			return "Stone keeps old grudges better than paper, and the oldest vaults are never where the surface folk expect."
		"elven":
			return "The oldest warnings survive in songs, not orders, and songs tend to remember shame longer than kings do."
		"gnome":
			return "Every locked thing leaves a pattern behind if you know where to look, and this one was built by people afraid of clever hands."
		"goblin":
			return "People hide their real history under the ugly parts of a city, because they assume no one respectable will go looking there."
		"orc":
			return "Strong walls are built by fear before they are built by stone. Find what the old rulers feared, and you will find where they buried their seal."
		_:
			return "Cities remember their pride in statues and their fear in their foundations."

static func _join_dialogue_lines(lines: Array) -> String:
	var cleaned: Array[String] = []
	for line in lines:
		var text = str(line).strip_edges()
		if text != "":
			cleaned.append(text)
	return "\n\n".join(cleaned)

static func _persona_line(npc: Dictionary, key: String) -> String:
	var persona = str(npc.get("persona", ""))
	match key:
		"opening_neutral_intro":
			match persona:
				"measured_archivist": return "waits behind neatly stacked ledgers, every paper already in its proper place."
				"kindly_chronicler": return "looks up from a worn register with tired kindness and room for one more traveler at the table."
				"dry_clerk": return "regards you over the rims of old spectacles, as if measuring whether the question will deserve the answer."
				"stone_ledgerkeeper": return "stands beside stone tablets and iron-bound ledgers, as immovable as the shelving."
				"engineer_scribe": return "is halfway through annotating a structural sketch and seems pleased to meet a practical question."
				"grudge_reader": return "watches you with the patience of someone who remembers insults by generation, not by week."
				"songkeeper": return "waits beneath maps and copied verses, poised with ceremonial stillness."
				"remembrancer": return "looks up from memorial records with the air of someone long accustomed to grief and accuracy."
				"leaf_reader": return "studies you as if comparing your arrival to an older pattern only they can see."
				"pattern_scribe": return "is already surrounded by route sketches, pinned scraps, and circles around suspiciously repeated numbers."
				"curio_auditor": return "looks up from an immaculate ledger and seems faintly disappointed that reality remains so untidy."
				"absent_professor": return "surfaces from three thoughts at once and only then remembers to greet you."
				"whisper_broker": return "waits in the stillness used by people who profit from hearing the room before anyone else does."
				"tally_keeper": return "looks at you the way a careful merchant looks at uncertain coin: interested, but not convinced."
				"gutter_annalist": return "leans back like the chair belongs to them and the room probably does too, unofficially."
				"war_chronicler": return "stands over campaign maps and broken oath markers, all straight lines and blunt truths."
				"scar_reader": return "watches you with the quiet patience of someone who has spent years reading truth from what pain leaves behind."
				"oath_recorder": return "sits very straight among oath tablets and banner records, duty hanging off every movement."
				_: return "waits beside shelves of cracked ledgers and copied maps."
		"opening_neutral_line_1":
			match persona:
				"kindly_chronicler": return "They make room for you before you even ask."
				"dry_clerk": return "Their patience appears professional rather than personal."
				"pattern_scribe": return "Their attention jumps fast."
				"whisper_broker": return "Their smile is small."
				"war_chronicler": return "You get the sense they dislike wasted motion."
				_: return "They look ready to listen, if not necessarily to indulge you."
		"opening_neutral_line_2":
			match persona:
				"kindly_chronicler": return "That, in itself, feels like a small blessing."
				"dry_clerk": return "Still, professional patience counts for something."
				"pattern_scribe": return "So does their mind."
				"whisper_broker": return "Their attention is not."
				"war_chronicler": return "They probably dislike wasted people too."
				_: return "You have the sense that words matter here."
		"opening_trusted_intro":
			match persona:
				"measured_archivist": return "recognizes you, seals the folio they were indexing, and motions you closer."
				"kindly_chronicler": return "greets you like a traveler who has come back from a road that often keeps what it takes."
				"dry_clerk": return "sets aside the ledger with a faint sigh that might almost be approval."
				"stone_ledgerkeeper": return "shuts a slate ledger with a sound like a tomb being sealed and inclines their head."
				"songkeeper": return "folds away a page of copied verse and gives you their full attention."
				"pattern_scribe": return "brightens at the sight of a question they might actually enjoy answering."
				"whisper_broker": return "tilts their head and gives you the sort of welcome that suggests information might become a favor."
				"war_chronicler": return "nods once, soldier-sharp and sufficient."
				_: return "recognizes you and gives your arrival more weight than most."
		"opening_trusted_line_1":
			match persona:
				"measured_archivist": return "Ask clearly, and I will answer clearly."
				"kindly_chronicler": return "Ask what you need, dear one."
				"dry_clerk": return "Very well."
				"pattern_scribe": return "Excellent."
				"whisper_broker": return "Ask, then."
				"war_chronicler": return "Ask."
				_: return "Ask what you need."
		"opening_trusted_line_2":
			match persona:
				"measured_archivist": return "That saves us both the cost of misunderstanding."
				"kindly_chronicler": return "If I can spare you needless danger, I will."
				"dry_clerk": return "Let us see whether your questions are better than most adventurers'."
				"pattern_scribe": return "Let us see whether your problem has a pattern."
				"whisper_broker": return "No sense making me curious and leaving empty-handed."
				"war_chronicler": return "I'll give you the useful answer."
				_: return "I would rather send you out informed than sorry."
		"opening_revered_intro":
			match persona:
				"dry_clerk": return "already has a small stack of relevant records ready, which from them counts as a warm welcome."
				"absent_professor": return "already has a nest of notes, diagrams, and questions prepared and seems delighted to inflict them on someone useful."
				"whisper_broker": return "already knows why you came, or at least wants you to believe they do."
				"war_chronicler": return "already has campaign routes, warning marks, and old siege notes ready to hand."
				_: return "already has maps, copied records, and marked notes waiting on the desk."
		"opening_revered_line_1":
			match persona:
				"dry_clerk": return "You have at least earned efficiency."
				"absent_professor": return "Wonderful."
				"whisper_broker": return "For you, I can skip the cheap rumors."
				"war_chronicler": return "For you, we skip ceremony."
				_: return "For you, I will skip the pleasantries."
		"opening_revered_line_2":
			match persona:
				"dry_clerk": return "Ask."
				"absent_professor": return "You are exactly the sort of person one wants for dangerous clarifications."
				"whisper_broker": return "Ask, and I will give you the expensive truth."
				"war_chronicler": return "Ask what matters."
				_: return "Ask, and I will tell you what this city still remembers."
		"opening_distrusted_intro":
			match persona:
				"kindly_chronicler": return "gives you a long, searching look, disappointed more than afraid."
				"oath_recorder": return "measures you as if deciding whether your questions deserve to be entered into the record at all."
				_: return "studies you in silence before agreeing to talk."
		"opening_distrusted_line_1":
			match persona:
				"kindly_chronicler": return "I will answer,"
				"oath_recorder": return "Speak carefully."
				_: return "Questions are cheaper than mistakes."
		"opening_distrusted_line_2":
			match persona:
				"kindly_chronicler": return "but I would prefer not to regret it."
				"oath_recorder": return "Carelessness stains more than the speaker."
				_: return "Answers are not."
		"opening_distrusted_line_3":
			match persona:
				"oath_recorder": return "It stains the witness as well."
				_: return "Choose yours carefully."
		"opening_hunted_intro":
			return "looks ready to call the guard, yet curiosity wins for a heartbeat."
		"opening_hunted_line_1":
			return "Speak quickly."
		"opening_hunted_line_2":
			return "If your troubles reach this hall, I would rather hear of them before the watch does."
		"seal_intro":
			match persona:
				"measured_archivist": return "takes a breath, then recites the clue as though reading from a sealed record."
				"kindly_chronicler": return "leans in as though passing along a prayer that ought never have been spoken aloud."
				"dry_clerk": return "lowers their voice with the resignation of someone once forced to file this under a false heading."
				"stone_ledgerkeeper": return "speaks like someone reading from a fault line rather than a book."
				"engineer_scribe": return "answers as if tracing load paths through a buried prison."
				"songkeeper": return "answers as though reciting a stanza forbidden to daylight."
				"pattern_scribe": return "answers with the excitement of someone spotting the same shape in three different ledgers at once."
				"whisper_broker": return "drops their voice until the walls themselves seem complicit."
				"war_chronicler": return "answers like briefing someone before a hard march."
				_: return "lowers their voice until the room itself seems to lean in."
		"seal_repeat":
			match persona:
				"measured_archivist": return "touches the edge of your journal as if checking whether you copied the last warning correctly."
				"kindly_chronicler": return "rests one finger on your journal and offers the old warning again, patient but not indulgent."
				"dry_clerk": return "taps the page you should have remembered the first time."
				"whisper_broker": return "drums two fingers on your notes, amused that you still need the reminder."
				"war_chronicler": return "reminds you of the warning with a veteran's intolerance for repeated carelessness."
				_: return "taps the margin of your journal with two fingers."
		"seal_close":
			match persona:
				"measured_archivist": return "Look to the foundations of authority, not its monuments. Dead prisons will tell you more than proud fortresses ever will."
				"kindly_chronicler": return "Do not follow glory. Follow what people were ashamed to build and desperate to hide."
				"dry_clerk": return "You want the truth? Stop chasing impressive ruins. Find the unpleasant ones."
				"engineer_scribe": return "Ignore the visible strength. Study the restraints, the lockwork, the old traffic patterns. Fear leaves engineering behind."
				"whisper_broker": return "Want the seal? Go where respectable people stopped looking on purpose."
				"war_chronicler": return "Do not chase glory. Chase the place old rulers fortified against their own fear."
				_: return "Ask instead about dead prisons, sealed barracks, and wardens no one praises anymore."
		"rumor_intro":
			match persona:
				"measured_archivist": return "pulls forward a stack of caravan reports and separates panic from pattern with practiced fingers."
				"kindly_chronicler": return "sifts through the stories the town has been trying not to tell itself."
				"dry_clerk": return "opens the drawer where they keep all the stories not worth believing and all the stories too useful to ignore."
				"pattern_scribe": return "sorts stories by repetition, not confidence, which is often smarter."
				"whisper_broker": return "sorts whispers by who was afraid while telling them."
				"war_chronicler": return "cuts rumor down until only the hard bone of it remains."
				_: return "opens a drawer full of scraps, caravan tallies, and burial notices."
		"rumor_trusted_intro":
			match persona:
				"measured_archivist": return "slides the least embellished reports toward you and lets the dramatic ones sit untouched."
				"dry_clerk": return "offers you the unvarnished version, presumably because you have finally earned it."
				"pattern_scribe": return "hands you the version that keeps recurring across independent reports."
				"whisper_broker": return "shares the version with the fewest liars attached to it."
				"war_chronicler": return "gives you the field version, stripped of tavern rot."
				_: return "leans closer and shares the version they do not waste on braggarts."
		"rumor_close":
			match persona:
				"measured_archivist": return "The few who returned described the sort of site bureaucracy fears more than brigands do."
				"kindly_chronicler": return "The ones who came back sounded frightened, but not disappointed."
				"dry_clerk": return "The few who returned were frightened, which is usually a better sign than confidence."
				"whisper_broker": return "The few who came back were frightened, and more importantly, richer."
				"war_chronicler": return "The survivors returned scared, loaded, and very clear that the place was real."
				_: return "The few who came back were frightened, but they were carrying salvage worth the fear."
		"hazard_intro":
			match persona:
				"measured_archivist": return "reviews the latest route reports before speaking, which is why you listen."
				"kindly_chronicler": return "speaks gently, which somehow makes the warning feel worse."
				"dry_clerk": return "speaks in the same tone used for tax errors and avoidable funerals."
				"engineer_scribe": return "lists the failure points first, which is exactly what you want."
				"whisper_broker": return "warns you in the tone used for profitable mistakes someone else has not made yet."
				"war_chronicler": return "warns you the way a captain warns before a march people may not return from."
				_: return "does not dramatize the dangers; that is how you know the warning is real."
		"hazard_open":
			match persona:
				"measured_archivist": return "Pack for the road you fear, not the road you hope for,"
				"kindly_chronicler": return "Take extra food, and leave room in your pack for caution,"
				"dry_clerk": return "Take more provisions than your ego believes necessary,"
				"engineer_scribe": return "Provision for failure margins,"
				"whisper_broker": return "Take more provisions than swagger,"
				"war_chronicler": return "Carry enough to finish the road after it turns hostile,"
				_: return "Take more provisions than pride,"
		"hazard_close":
			match persona:
				"measured_archivist": return "The map is forgiving only to people who prepare for its bad temper."
				"kindly_chronicler": return "That country has no patience for the underprepared."
				"dry_clerk": return "The wilderness is excellent at correcting overconfidence."
				"engineer_scribe": return "Terrain is just another machine, and neglected machines always bite."
				"whisper_broker": return "The wild does not care whether anyone thought you looked impressive leaving town."
				"war_chronicler": return "Terrain kills the unprepared just as efficiently as any blade."
				_: return "And the land punishes anyone who assumes the road will behave."
		_:
			return ""
