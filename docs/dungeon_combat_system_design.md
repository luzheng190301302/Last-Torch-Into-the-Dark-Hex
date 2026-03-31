# Dungeon And Combat System Design

## Purpose

This document defines a full dungeon exploration and combat system for the NoteQuest helper app, aligned with current project goals:

- Keep NoteQuest rules as the source of truth.
- Separate logic layer and presentation layer cleanly.
- Allow world map play, dungeon play, and combat play to share the same save file and UI shell.
- Make interaction clear, low-friction, and visually readable on desktop.

The design assumes the current project already has:

- world hex map generation
- character panel and hex detail panel
- rules extracted into structured JSON
- modular helpers such as `CharacterRules`, `DungeonRules`, `HexPathfinder`, and `UIControlScaler`

This document does not prescribe every single monster table entry yet. It defines the system architecture, state model, flow, UI, and rule execution model needed to implement them safely.

## Design Principles

1. The world map, dungeon exploration, and combat are three modes of one game session, not three separate mini-games.
2. All game rules should execute through pure rule services and state reducers, not directly inside UI scripts.
3. UI should render current state and dispatch intents; it should not decide rules.
4. Dungeon generation must be reproducible and persistable.
5. Combat must be log-driven and auditable so players can understand exactly why damage, loot, and effects happened.
6. Any rule that is ambiguous in NoteQuest should be represented as a configurable rule flag or explicit implementation note.

## High-Level Play Modes

The app should have a root mode controller with these primary modes:

- `WORLD`
- `DUNGEON`
- `COMBAT`
- `DIALOG`

`DIALOG` is not a gameplay mode by itself. It is an overlay mode used for travel events, room reveals, loot summaries, confirmation prompts, and special location messages.

### Mode Relationships

- `WORLD` can enter `DUNGEON`
- `WORLD` can open `DIALOG`
- `DUNGEON` can enter `COMBAT`
- `DUNGEON` can open `DIALOG`
- `COMBAT` can open `DIALOG` for result summaries
- `DUNGEON` can return to `WORLD`

## User-Facing Flow

### 1. World Map Flow

The current world map flow remains the outer shell:

- reveal hexes
- move across hexes
- resolve one-time world travel events
- inspect cities, ruins, volcano, portal, oasis, reef, and other world features
- discover a dungeon lead from cities, fortresses, ruins, or special sites

When the player chooses to enter a dungeon:

1. The system validates entry requirements.
2. One torch is spent.
3. The dungeon state is created or resumed.
4. UI transitions from world view to dungeon view.

### 2. Dungeon Exploration Flow

Dungeon exploration is turn-structured but still feels spatial:

1. Show current dungeon segment.
2. Reveal its exits and local properties.
3. Player chooses an action:
   - move to adjacent segment
   - open lock
   - break door
   - move silently
   - disarm trap
   - find secret passage
   - open chest
   - use spell
   - leave dungeon
4. The chosen action consumes resources if required.
5. The system resolves segment content:
   - room content
   - trap
   - monsters
   - chest
   - boss
   - stairs
6. If monsters are present and hostile, enter combat mode.
7. On returning from combat, exploration resumes in the same dungeon segment.

### 3. Combat Flow

Combat is encounter-based and modal:

1. Enter combat with a generated encounter and initiative context.
2. Player acts or monsters act first based on rules.
3. Resolve round-by-round until one side is defeated, escaped, or combat is otherwise ended.
4. Apply post-combat effects:
   - loot
   - trait triggers
   - corpse effects
   - spell aftermath
   - kill-based class and spell rewards
5. Return to dungeon exploration with updated room state.

## Required New State Models

## AppSessionState

This is the top-level runtime state.

Suggested fields:

```json
{
  "mode": "WORLD",
  "character": {},
  "world": {},
  "dungeons": {},
  "active_dungeon_id": "",
  "combat": null,
  "session_log": []
}
```

## WorldState

Suggested fields:

```json
{
  "climate": "hot",
  "hex_data": {},
  "character_hex": [0, 0],
  "known_dungeons": [],
  "world_flags": {}
}
```

`known_dungeons` should be explicit objects, not only notes in hex data.

Suggested dungeon lead structure:

```json
{
  "id": "dg_001",
  "source_hex": [0, 0],
  "entrance_hex": [1, 0],
  "name": "The Lost Crypt of Silence",
  "type": "Crypt",
  "status": "discovered",
  "origin": "city_lead",
  "linked_location": "Human City"
}
```

## DungeonState

Every discovered dungeon should have its own persistent state.

Suggested fields:

```json
{
  "id": "dg_001",
  "name": "The Lost Crypt of Silence",
  "type": "Crypt",
  "template": {},
  "entrance_hex": [1, 0],
  "source_hex": [0, 0],
  "status": "active",
  "current_segment_id": "seg_0",
  "current_depth": 1,
  "segments": {},
  "visited_order": [],
  "keys": 0,
  "master_key_used": false,
  "broken_doors": [],
  "boss_defeated": false,
  "completed": false,
  "faction_state": {},
  "temporary_effects": [],
  "log": []
}
```

## DungeonSegmentState

Each room, corridor, staircase, tunnel, well, ladder, or final room should be persisted.

Suggested fields:

```json
{
  "id": "seg_12",
  "depth": 2,
  "kind": "room",
  "shape": "wide_room",
  "connections": [
    { "dir": "N", "to": "seg_13", "door": { "state": "closed", "locked": false, "broken": false } }
  ],
  "generated_from": "open_from_corridor",
  "content": {
    "room_content": null,
    "trap": null,
    "chest": null,
    "stairs": null,
    "special": null
  },
  "encounter": {
    "generated": true,
    "monsters": [],
    "alerted": false,
    "cleared": false
  },
  "secret_passage": {
    "searched": false,
    "result": null,
    "revealed_connection": null
  },
  "flags": {
    "visited": true,
    "entered_before": true,
    "is_final_room": false,
    "is_boss_room": false
  }
}
```

## CombatState

Suggested fields:

```json
{
  "id": "cmb_014",
  "dungeon_id": "dg_001",
  "segment_id": "seg_12",
  "round": 1,
  "phase": "player_turn",
  "initiative": "player",
  "player_side": {
    "character_snapshot": {},
    "allies": [],
    "temporary_effects": []
  },
  "enemy_side": {
    "monsters": [],
    "temporary_effects": []
  },
  "combat_flags": {
    "door_broken": false,
    "silent_entry_succeeded": false,
    "trap_triggered_on_entry": false,
    "can_escape": true
  },
  "pending_choice": null,
  "log": []
}
```

## Architecture

The current codebase should evolve toward these modules.

### Autoloads

- `GameData.gd`
- `SaveSystem.gd`
- `SessionStore.gd`

`SessionStore` becomes the authoritative runtime state holder.

### Core Rule Modules

- `CharacterRules.gd`
- `DungeonRules.gd`
- `CombatRules.gd`
- `MonsterRules.gd`
- `SpellRules.gd`
- `DungeonGenerator.gd`
- `DungeonActionResolver.gd`
- `LootRules.gd`
- `EncounterRules.gd`
- `SessionLogRules.gd`

### State Reducers / Services

- `WorldStateService.gd`
- `DungeonStateService.gd`
- `CombatStateService.gd`
- `ModeController.gd`

These accept intents and return updated state plus UI events.

### UI Layers

- `WorldView.gd`
- `DungeonView.gd`
- `CombatView.gd`
- `OverlayView.gd`

### View Components

- `DungeonMapPanel.gd`
- `DungeonInfoPanel.gd`
- `CombatHeader.gd`
- `CombatEnemyList.gd`
- `CombatActionBar.gd`
- `CombatLogPanel.gd`
- `RewardsDialog.gd`
- `DungeonEntryDialog.gd`

## Standardized Rule Data To Add

The project already has a strong start in:

- `data/system_rules.json`
- `data/dungeon_generation_rules.json`

To implement dungeon and combat fully, add these rule files:

- `data/monster_tables.json`
- `data/dungeon_room_tables.json`
- `data/dungeon_trap_tables.json`
- `data/dungeon_boss_tables.json`
- `data/dungeon_loot_tables.json`
- `data/dungeon_secret_passage_tables.json`
- `data/world_to_dungeon_rules.json`

### monster_tables.json

Should include:

- dungeon-type-specific monster tables
- base monster definitions
- trait references
- summon definitions
- boss monster definitions

### dungeon_room_tables.json

Should include:

- room content tables per dungeon
- chest logic
- special furniture / altars / wells / ladders / labs
- tunnel-specific segment generation

### world_to_dungeon_rules.json

Should include:

- when a world location can spawn a dungeon
- whether it is one-time or persistent
- whether a discovered dungeon is already known
- whether dungeon entry is blocked by race, boat, or climate conditions

## World To Dungeon Transition Design

### Entry Points

The player can enter a dungeon from:

- a discovered dungeon lead adjacent to a city or fortress
- a fortress sewer
- ruins
- volcano
- underwater cave
- mine
- any other advanced site later defined

### Entry Validation

Before entering:

- verify the player is in the correct world hex
- verify the dungeon exists or can be generated
- verify torch requirement
- verify unique dungeon availability rules

### Entry Resolution

On enter:

- spend 1 torch
- create or resume dungeon state
- set `active_dungeon_id`
- switch app mode to `DUNGEON`
- present the entrance segment

### Exit Resolution

On exit:

- preserve dungeon state
- clear combat state
- set app mode to `WORLD`
- restore world camera and world-side UI
- optionally show dungeon summary card

## Dungeon Generation Model

Dungeon generation should be incremental, not full-map upfront.

### Generation Strategy

Generate only when:

- a dungeon is first created
- the player opens a new door
- a secret passage is found
- a new staircase is entered

### Why Incremental

- closer to notebook play
- easier to persist
- supports branching and uncertain layouts
- makes logs and UI easier to reason about

### Segment Identity

Every generated segment gets:

- stable ID
- depth
- parent segment
- generating doorway reference
- generation table source

### Final Room Logic

Implementation rule:

- if the player enters level 3, the next eligible generated segment becomes Final Room
- if the dungeon exhausts available continuation before level 3, the last open segment becomes Final Room
- final room becomes boss room and skips normal content tables

## Dungeon Exploration Logic

Each dungeon turn should follow this pipeline:

1. `enter_segment`
2. `resolve_entry_effects`
3. `resolve_visibility_and_known_exits`
4. `present_available_actions`
5. `execute_player_action`
6. `resolve_action_costs`
7. `resolve_segment_content_or_reaction`
8. `update_state_and_log`

### Available Actions

Per segment, the UI should assemble actions dynamically:

- move through open exit
- open locked door
- break door
- move silently
- disarm traps
- find secret passage
- open chest
- cast spell
- use item
- rest if rules later permit
- leave dungeon

### Silent Movement

Need explicit encounter flags:

- `silent_attempted`
- `silent_success`
- `silent_failed`

If silent succeeds:

- monsters do not immediately engage
- player may move past or perform allowed silent actions

If silent fails:

- monsters attack first in upcoming combat

### Broken Doors

Broken doors should be modeled on connections, not only segments.

Suggested door object:

```json
{
  "state": "open",
  "locked": false,
  "broken": true,
  "alert_spread_group": "seg_9__seg_12"
}
```

This supports connected-alert logic later.

## Combat System Design

Combat should feel like a focused tactical ledger rather than a complicated CRPG panel.

### Combat UX Goals

- show all important information without crowding
- make order of resolution obvious
- keep the number of player actions small and meaningful
- log every rule trigger
- avoid hiding why damage changed

### Core Combat Loop

1. Determine initiative.
2. Resolve acting side turn.
3. Resolve triggered effects.
4. Check defeat conditions.
5. Swap phase.
6. Increment round after both sides act.

### Player Combat Actions

Initial action set:

- Attack
- Cast Spell
- Use Item
- Escape
- End Turn

`Attack` chooses one target unless a weapon or spell says otherwise.

### Monster Combat Resolution

Monster side should resolve automatically, but visibly.

The UI should show:

- each alive monster
- its HP
- its base damage
- trait icons with tooltips
- pending triggered effects

### Damage Resolution Order

Player damage intake should support NoteQuest’s “player chooses between HP and armor” rule.

That means enemy attacks cannot be fully automatic at the last step. The system should:

1. compute incoming packet
2. show absorb options
3. let player distribute absorbable damage
4. auto-apply unavoidable damage such as Poison

This implies a sub-phase:

- `await_player_damage_assignment`

### Trait Trigger Model

Trait triggers should be data-driven and event-based.

Suggested trigger events:

- `before_player_attack`
- `after_player_damage_roll`
- `before_monster_attack`
- `after_monster_damage_roll`
- `before_damage_applied`
- `after_monster_death`
- `after_combat`

Monster trait logic should subscribe to these events and produce standardized effects.

### Spell Resolution

Spells should not be hardcoded inside combat UI.

Use a spell effect executor:

- `heal_self`
- `damage_single`
- `damage_all_enemies`
- `summon_ally`
- `skip_target_next_attack`
- `escape_combat`
- `gain_provisions`
- `create_light_source`

Each effect should:

- validate timing
- generate state changes
- append combat log entries

### Allies

Allies should use the same combatant schema as monsters, with side = player.

This enables:

- wolves
- skeletons
- elementals
- future hirelings

## Combat UI Design

### Overall Layout

Use a three-column combat layout:

- left: player state
- center: battlefield
- right: combat log and contextual detail

### Left Column

Contains:

- HP
- armor pieces and current armor HP
- torches
- provisions
- active effects
- equipped weapon
- available spells
- allies

### Center Column

Contains:

- encounter title
- turn banner
- enemy cards in a row or stacked grid
- action bar at bottom

Enemy card contents:

- name
- current HP
- damage
- traits as chips
- status effects
- target highlight

### Right Column

Contains:

- round log
- damage breakdown
- pending choices
- monster trait explanations

### Action Bar

At the bottom center:

- `Attack`
- `Spell`
- `Item`
- `Escape`
- `Details`

Secondary action drawers open above it instead of replacing the whole screen.

### Visual Style

Recommended direction:

- dark parchment / obsidian UI shell
- warm brass or bone-colored section headers
- desaturated red for danger, cyan for magic, gold for treasure
- clear contrast-heavy icon chips
- restrained motion only for:
  - mode transitions
  - target selection
  - damage application
  - reward reveal

Fonts should stay readable and a little stylized, but not ornate enough to slow scanning.

## Dungeon UI Design

### Layout

When in dungeon mode, reuse the same top shell, but swap center content and repurpose the sidebars.

- left sidebar: character, resources, active dungeon info
- center: dungeon map and current segment
- right sidebar: current segment details and actions

### Center View

Use a graph-like map rather than a literal room floorplan.

Each segment node shows:

- room/corridor/tunnel/stairs icon
- visited state
- monsters present
- chest present
- trap known
- locked doors
- final room marker

The current segment is centered and highlighted.

Connections show door state:

- normal
- locked
- broken
- secret
- flooded gate

### Right Sidebar

Shows:

- current segment title
- room content summary
- monster presence
- alert status
- available actions
- chest / trap / secret passage controls

### Top Bar Changes In Dungeon Mode

Add:

- `Return to World`
- dungeon name
- depth indicator
- torch warning badge

### World/Dungeon Mode Transition

The transition should feel deliberate:

- fade world map slightly
- slide in dungeon center panel
- keep character sidebar stable so resources feel continuous
- status line changes from world messages to dungeon messages

## Save And Resume Design

The save system must support:

- active world state
- all discovered dungeons
- current dungeon position
- active combat
- session log

If the player closes the game in combat:

- reload directly into combat mode

If the player closes the game in a dungeon but not combat:

- reload into dungeon mode

## Logging

Dungeon and combat both need logs.

### Session Log

High-level history:

- entered dungeon
- reached level 2
- defeated boss
- found 2 treasures
- escaped with 4 HP

### Combat Log

Fine-grained:

- player attacked Goblin for 5
- Goblin trait Weakness doubled damage to 10
- Skeleton revived with 1 HP
- player assigned 3 damage to Breastplate

### Dungeon Log

Local exploration history:

- opened locked door using 1 torch
- trap disarmed
- secret staircase found
- chest yielded 4 coins and 1 treasure

## Implementation Phases

### Phase 1: Data And Architecture

- add state services and mode controller
- add new rule JSON files
- define dungeon state schema
- define combat state schema
- update save system

### Phase 2: Dungeon Core

- dungeon discovery objects
- dungeon creation and persistence
- dungeon mode switching
- incremental segment generation
- dungeon sidebar UI

### Phase 3: Combat Core

- encounter generation
- combat state machine
- player attack / monster attack
- spell resolution
- trait system
- combat UI

### Phase 4: Post-Combat And Rewards

- loot
- boss rewards
- kill-based class effects
- corpse and undead handling

### Phase 5: Polish

- log viewer
- hover explanations
- action preview panels
- animation and transition polish
- accessibility and layout tuning

## Immediate Next Technical Deliverables

The next implementation steps should be:

1. Create `SessionStore.gd` and `ModeController.gd`.
2. Add `DungeonStateService.gd` with dungeon creation, entry, exit, and persistence.
3. Add `DungeonGenerator.gd` with entrance segment generation and connection rules.
4. Add `CombatRules.gd` and `CombatStateService.gd`.
5. Build a first `DungeonView.gd` shell before adding all room tables.
6. Build a first `CombatView.gd` shell before full monster table coverage.

## Recommended UI Outcome

If implemented as above, the user experience should be:

- the world map remains the campaign layer
- dungeon mode feels like entering a contained expedition
- combat feels readable and rules-faithful rather than chaotic
- the player always knows:
  - where they are
  - what resources were spent
  - why an effect happened
  - how to return to the previous layer
