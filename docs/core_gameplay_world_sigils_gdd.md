# Core Gameplay And World Sigils GDD

## Purpose

This document defines the recommended core gameplay structure for the current hex-world exploration project and formalizes the `3 World Sigils + Final Mega Dungeon` progression framework.

The design goal is to give the game a strong long-term player motivation without breaking the existing strengths already present in the prototype:

- hex exploration
- uncertain world generation
- route planning under provision pressure
- city and ruins interaction
- dungeon discovery and dungeon persistence
- high-risk combat and extraction

This document is intentionally written to fit the current project direction: a single-session world adventure with layered goals, not a separate town builder or pure combat crawler.

## Design Thesis

The game's core gameplay is:

`Plan a route, explore unknown hexes, discover valuable places, risk a dungeon expedition, and return alive with progress that pushes you closer to a world-defining final objective.`

The game should not be driven only by map completion or only by combat victory.  
It should be driven by a combination of:

- `Discovery`: what is in the next hex, the next ruin, the next portal, the next dungeon chamber
- `Challenge`: how much risk the player can survive before retreating
- `Mastery`: learning better route planning, better resource use, and better timing for retreat
- `Commitment`: visible progress toward a final objective that is large enough to matter

In practical terms, the player fantasy is:

`I am a desperate but increasingly capable world-rover who can survive impossible journeys, uncover hidden powers, and eventually decide the fate of the world.`

## Player Motivation Goals

The design should support four motivation pillars:

1. `Autonomy`
   The player chooses routes, targets, risk tolerance, and which sigil line to pursue first.
2. `Competence`
   The player becomes better at reading terrain costs, preparing supplies, recognizing good retreat timing, and building toward deeper targets.
3. `Discovery`
   The player expects every expedition to reveal something unknown, not only more numbers.
4. `Meaningful Progress`
   Even before the final dungeon, the player should feel that each successful expedition permanently matters.

## Product Pillars

1. `Every journey should ask a meaningful question.`
   Can the player afford to go farther?
2. `Retreat is a strategic choice, not a failure screen.`
   Safe extraction is part of winning.
3. `The world should feel mysterious, but progress should be legible.`
   The player may not know what is ahead, but they should know why the next objective matters.
4. `The long-term goal should be concrete and cumulative.`
   The player must always know how many major objectives remain.

## Core Gameplay Statement

The formal core gameplay loop is:

1. Reveal world hexes and gather information.
2. Identify a target worth the supplies and risk.
3. Travel while managing provisions, HP, and random events.
4. Enter a location or dungeon that offers advancement.
5. Decide how deep to push versus when to retreat.
6. Return alive and convert gains into stronger future attempts.
7. Advance one of the three world sigil lines.
8. Unlock and complete the final mega dungeon.

This means the game's true verb set is not only `move`, `fight`, and `loot`.  
The real verb set is:

- `scout`
- `choose`
- `commit`
- `endure`
- `extract`
- `advance`

## Core Loop Structure

### 1. World Loop

The world loop should operate as the outer shell for the whole game:

1. Start from a safe node or a recently stabilized route.
2. Choose one visible objective:
   - reveal nearby unknown terrain
   - reach a city or fortress
   - investigate ruins
   - pursue a dungeon lead
   - seek a portal or anomaly
3. Travel across hexes while paying terrain cost and resolving travel events.
4. Reassess based on current resources and new information.
5. Either push farther or return to safety.

The world loop creates the tension of commitment.  
Once the player spends provisions and HP, every new hex matters more.

### 2. Expedition Loop

The expedition loop is the run-sized loop that should create the "one more expedition" feeling:

1. Prepare in a city, fortress, or other safe location.
2. Buy supplies or repair gear if possible.
3. Pick an expedition target with a specific reason:
   - get a clue
   - clear a sigil dungeon branch
   - retrieve a relic
   - confirm a rumor
4. Travel to the target.
5. Resolve the target site.
6. Decide whether to cash out immediately or chain one more objective.
7. Return and bank the result.

Each expedition should produce at least one of the following:

- map knowledge
- a clue
- coins or gear
- a dungeon unlock
- a world sigil advancement step
- a permanent world-state change

### 3. Dungeon Loop

The dungeon loop is the high-risk compression chamber where the game's tension spikes:

1. Spend entry resources.
2. Reveal chamber state and exits.
3. Choose a tactical action.
4. Suffer or avoid consequences.
5. Gain loot, clues, keys, or positioning.
6. Re-evaluate whether to continue.
7. Retreat before disaster or press on for larger rewards.

The key emotional promise of the dungeon loop is:

`If I go one room deeper, I might get what I came for. I also might lose the entire expedition.`

### 4. Meta-Progress Loop Inside One World

This project does not require a separate roguelite metagame to create retention.  
Instead, it should use `world-state progress`:

- discovered routes
- known dungeon leads
- claimed sigils
- unlocked final destination
- stabilized cities or factions
- remembered danger zones

That keeps the focus on the current world as the meaningful campaign.

## Goal Structure

The game should use three layers of goals at all times.

### Short-Term Goals

These goals drive moment-to-moment play:

- survive the next trip
- reach a specific hex
- escape the dungeon alive
- bring back one important item
- earn enough coin for the next supply purchase

Short-term goals should usually be solvable in one outing.

### Mid-Term Goals

These goals give shape to several expeditions:

- complete one sigil's rumor chain
- unlock a sigil-bearing dungeon
- gather keys or fragments for a sigil chamber
- stabilize access to an important region
- obtain the right gear or spell coverage for a dangerous biome

Mid-term goals should take multiple expeditions and should feel chapter-like.

### Long-Term Goal

The long-term goal for the recommended design is:

`Claim all 3 World Sigils, reveal the World Heart, and survive the Final Mega Dungeon to decide the world's fate.`

This structure solves three problems at once:

- it prevents "open the map forever" drift
- it gives the player a visible end state
- it preserves the sandbox feel because the order of pursuit is flexible

## Recommended Win Structure

The recommended primary campaign win condition is:

1. Claim the `Iron Sigil`
2. Claim the `Grave Sigil`
3. Claim the `Rift Sigil`
4. Discover the `World Heart Entrance`
5. Complete the `Final Mega Dungeon`
6. Choose one ending outcome

Optional secondary victories may be tracked but should not replace the main line:

- full atlas completion
- total dungeon completion
- allied city count
- relic collection count

These are excellent achievement layers, but they are weaker as the main driver.

## Why This Structure Fits The Current Project

This framework matches current systems already visible in the project:

- cities and fortresses can act as rumor and preparation hubs
- ruins already imply special dungeon generation
- portals already imply strange world travel and anomaly logic
- dungeon persistence allows major target sites to matter across repeated visits
- travel costs make route planning meaningful

The design therefore strengthens the prototype instead of replacing it.

## World Sigils System Overview

The world contains three ancient powers. Each is locked behind a different style of play so the campaign naturally uses several parts of the game instead of repeating one activity.

The three sigils are:

1. `Iron Sigil`
   Civilization, power, war, authority
2. `Grave Sigil`
   Ruins, memory, death, buried truth
3. `Rift Sigil`
   Portals, anomalies, otherworldly rules, unstable reality

Each sigil line has:

- one discovery path
- one rumor track
- one key or clue gate
- one major dungeon
- one guardian encounter
- one permanent reward

Each sigil should feel different in both fiction and mechanics.

## Sigil Progression States

Every sigil uses the same state machine:

1. `hidden`
2. `rumored`
3. `lead_discovered`
4. `access_blocked`
5. `access_open`
6. `guardian_alive`
7. `claimed`
8. `socketed`

This keeps UI, save data, and event scripting consistent.

## Shared Sigil Rules

These rules apply to all three sigils.

### Discovery Rules

- The player does not start with the exact location of any sigil.
- The player starts with only a broad legend that the world was sealed by three missing powers.
- The first concrete hints are obtained through normal play.

### Clue Rules

- Each sigil requires `2 major clues` before its anchor dungeon can be fully accessed.
- A major clue can come from:
  - asking around in a relevant settlement
  - clearing a relevant dungeon room or miniboss
  - investigating a special world location
  - finding a sigil map fragment or inscription

### Dungeon Rules

- Each sigil ultimately resolves in one `anchor dungeon`.
- The anchor dungeon is persistent once discovered.
- The anchor dungeon may be revisited if the player retreats.
- The final sigil chamber stays locked until the clue gate is satisfied.

### Claim Rules

- Claiming a sigil requires defeating or bypassing a guardian encounter.
- Claiming a sigil immediately updates world state and UI journal entries.
- Claiming a sigil grants a permanent boon for the rest of the campaign.

### Failure Rules

- Failing to claim a sigil in one expedition should not reset the sigil line.
- The player should lose immediate resources, not the entire campaign objective.
- Anchor dungeons remain known after discovery.

This is critical. The long-term goal must feel hard, not fragile.

## Iron Sigil

### Purpose

The Iron Sigil teaches the player to work through the world's civilized power network: cities, fortresses, and military dungeons.

### Fantasy

`I am tracing the chain of kings, warlords, and wardens who hid one of the world's seals behind power and discipline.`

### Main Source Category

- cities
- fortresses
- military leads discovered by asking around

### Valid Anchor Dungeon Families

- `Citadel`
- `Palace`
- `Prison`
- `Mine`

### Discovery Flow

1. The player visits any non-hostile city or fortress.
2. A new advanced city action becomes available after the first normal dungeon lead is learned:
   `Ask About The Old Seal`
3. The first successful inquiry marks the sigil as `rumored`.
4. The player must gather `2 Iron clues` from civilized sources.
5. After both clues are gathered, a named stronghold dungeon is revealed.

### Iron Clue Sources

- special dialogue in a major city
- victory in a fortress-linked dungeon
- a warden's orders found in a prison or citadel
- a dwarven or human archive room

### Anchor Dungeon Example

`The Bastion Below The Crown`

### Signature Mechanics

- more locked doors
- more patrol or guard-type encounters
- more explicit risk-reward around direct combat versus stealth
- optional side rooms containing supply caches

### Guardian

`The Iron Warden`

The guardian emphasizes:

- armor
- multi-round endurance
- punishments for poor preparation

### Iron Sigil Reward

Suggested permanent boon:

`Supply Discipline`

Effect:

- first supply purchase in each safe settlement costs 1 less coin, or
- once per expedition, ignore the provision loss of one travel step

Only one of those implementations should be chosen.  
The boon should be practical and readable, not flashy.

## Grave Sigil

### Purpose

The Grave Sigil teaches the player to engage with ruins, buried history, hidden paths, and deeper attrition.

### Fantasy

`I am uncovering what an erased world tried to bury, and every ruin is a piece of the truth.`

### Main Source Category

- ruins
- tomb-like dungeons
- historical inscriptions

### Valid Anchor Dungeon Families

- `Crypt`
- `Tomb`
- `Pyramid`
- `Necropolis`
- `Ziggurat`

### Discovery Flow

1. The first time the player meaningfully resolves a ruins site, the sigil becomes `rumored`.
2. The player must gather `2 Grave clues`.
3. At least one clue should come from a ruins-specific activity.
4. After both clues are gathered, a buried entrance or sealed chamber becomes accessible.

### Grave Clue Sources

- inscriptions in ruins
- map fragments found in undead or treasure chambers
- lore tablets in tomb or pyramid rooms
- a special result from deep ruin exploration

### Anchor Dungeon Example

`The Sepulcher Of Unnumbered Kings`

### Signature Mechanics

- secret paths
- traps
- curse-like status effects
- pressure to decide whether to open one more sealed chamber

### Guardian

`The Nameless King` or `The Keeper Of Ash Bones`

The guardian emphasizes:

- attrition
- summons
- curse management

### Grave Sigil Reward

Suggested permanent boon:

`Funerary Insight`

Effect:

- reveal one additional room property when entering a sigil or ruins dungeon, or
- once per dungeon, reroll a trap or secret-path check

This boon should make the player feel more knowledgeable rather than simply stronger.

## Rift Sigil

### Purpose

The Rift Sigil teaches the player to interact with the world's strangest rules: portals, anomalies, twisted geography, and unstable dungeon logic.

### Fantasy

`I am chasing the part of the world that should not exist, and I have to survive broken rules to claim it.`

### Main Source Category

- portals
- anomaly sites
- volcanic caves
- reef or other special sites that imply hidden passages

### Valid Anchor Dungeon Families

- `Laboratory`
- `Sanctuary`
- `Cave`
- unique portal dungeon

### Discovery Flow

1. The first meaningful portal or anomaly interaction marks the sigil as `rumored`.
2. The player must gather `2 Rift clues`.
3. One clue must come from a portal or otherworldly event chain.
4. After both clues are gathered, a reality-fractured dungeon entrance is revealed.

### Rift Clue Sources

- portal outcomes
- anomalous room inscriptions
- special site rewards such as reef caves or volcanic chambers
- defeating a strange non-native guardian

### Anchor Dungeon Example

`The Folded Observatory`

### Signature Mechanics

- altered movement logic
- teleportation or forced repositioning
- reality distortions
- rooms that connect in unusual ways

### Guardian

`The Gate Devourer` or `The Witness Beyond`

The guardian emphasizes:

- spatial disruption
- spell pressure
- chaotic but learnable phases

### Rift Sigil Reward

Suggested permanent boon:

`Anchor Mark`

Effect:

- once per expedition, cancel forced relocation, or
- once per campaign day, teleport to one previously visited safe hex

This boon should feel world-bending but still readable.

## World Sigil Campaign Flow

The recommended macro campaign sequence is:

1. Early game
   - survive
   - learn normal dungeon flow
   - discover the existence of the three sigils
2. Mid game
   - choose which sigil line to prioritize first
   - gather clues and unlock anchor dungeons
   - claim one or two sigils
3. Late game
   - claim the final sigil
   - reveal the World Heart entrance
   - prepare for the final mega dungeon
4. End game
   - complete the mega dungeon
   - choose the final outcome

This creates a natural act structure without requiring heavy authored quest content.

## Recommended Journal UI

The player should always be able to see:

- which sigils exist
- whether each is only rumored, partly solved, or claimed
- current clue count for each sigil
- known anchor dungeon name if discovered
- whether the World Heart is still sealed

Suggested journal summary:

```text
World Sigils
- Iron Sigil: 1/2 clues, stronghold not yet located
- Grave Sigil: claimed
- Rift Sigil: rumored, no anchor known
- World Heart: sealed, requires 3 sigils
```

The journal is not optional.  
This system only motivates players if progress is visible.

## Final Mega Dungeon: The World Heart

### Role In The Campaign

The final mega dungeon is the culmination of all three sigil lines.  
It should feel like:

- a clear end state
- a test of everything learned
- a place that could not be entered earlier

Recommended name:

`The World Heart Vault`

Alternative names:

- `The Sealed Heart`
- `The Deep Crown`
- `The Vault Beneath Worlds`

### Unlock Rules

The World Heart entrance becomes available only when:

1. all 3 sigils are in state `claimed`
2. the player has visited at least one major settlement after the third claim
3. a final omen or map event reveals the entrance hex

This final reveal moment is important.  
It turns the player's existing accomplishment into a visible last journey.

### Entrance Reveal Rules

Recommended reveal options:

- the nearest non-hostile city marks the entrance on the map
- the entrance appears in or near the starting region
- a portal points to the final entrance one time only

The best default is:

`The World Heart entrance appears on a previously known but sealed hex so the player can deliberately prepare for the final trip.`

### Entry Rules

- entering the World Heart costs `2 torches`
- the player may only enter when carrying all 3 sigils
- a warning prompt should communicate the commitment level

Suggested warning:

`The seals respond to the sigils. The path ahead is final. Continue?`

### Retreat Rules

Recommended retreat structure:

- the player may retreat freely from the outer antechamber
- each completed wing creates a checkpoint-style shortcut
- after the final core chamber opens, retreat is disabled until victory or death

This keeps tension high without making the whole dungeon feel unfair.

## World Heart Structure

The World Heart should have five major sections:

1. `Antechamber`
2. `Iron Wing`
3. `Grave Wing`
4. `Rift Wing`
5. `Core Chamber`

The player may choose the order of the three wings.

This is important because it preserves autonomy and lets the player decide which weakness to tackle first.

### 1. Antechamber

Purpose:

- confirm stakes
- socket sigils visually or narratively
- present the three wing choices

Rules:

- no full boss fight
- one short introductory challenge
- a permanent return gate remains available until the core is opened

### 2. Iron Wing

Theme:

- pressure
- punishment
- disciplined enemy encounters

Rules:

- higher ratio of combat rooms
- locked route choices
- one elite warden encounter

Completion Reward:

- `Heart Key Fragment: Iron`

### 3. Grave Wing

Theme:

- attrition
- traps
- secrets

Rules:

- more secret doors and trap pressure
- one curse-heavy miniboss or ritual room
- optional side chamber with a major reward and major risk

Completion Reward:

- `Heart Key Fragment: Grave`

### 4. Rift Wing

Theme:

- unstable navigation
- movement disruption
- reality shifts

Rules:

- unusual room graph behavior
- controlled teleport effects
- one anomalous miniboss or puzzle-combat hybrid encounter

Completion Reward:

- `Heart Key Fragment: Rift`

### 5. Core Chamber

Unlock:

- requires all 3 heart key fragments

Structure:

- final preparation node
- boss encounter
- ending choice

The core chamber should be more about correct strategic use of everything the player has earned than about random surprise.

## Final Boss Framework

The final boss should reflect the three sigils without demanding three separate full bosses again.

Recommended boss concept:

`The Heartbound Sovereign`

The fight has three readable phases plus a final burst:

1. `Iron Phase`
   - direct damage pressure
   - armor or guard mechanics
2. `Grave Phase`
   - curse, summons, or attrition pressure
3. `Rift Phase`
   - forced movement or spatial disruption
4. `Heartbreak Phase`
   - combines one mechanic from each prior phase at reduced intensity

This lets the campaign's earlier learning pay off.

## Ending Structure

After winning the final encounter, the player should make one clear ending choice.

Recommended ending set:

1. `Seal The World`
   The sigils are restored and the world's unstable powers are locked away.
2. `Rule The World`
   The player claims the power and becomes a new sovereign force.
3. `Break The Cycle`
   The old order is destroyed and the world changes into a new unknown state.

This ending choice gives narrative weight to the long campaign.

## Failure And Progress Safeguards

To keep the system motivating instead of exhausting, these safeguards are recommended.

### Do Not Reset Major Discovery Progress

Never remove:

- discovered anchor dungeon identities
- claimed sigils
- World Heart reveal

### Do Reset Expedition Resources

The game may take:

- HP
- provisions
- torches
- disposable items
- local expedition gains not safely extracted

This maintains tension while protecting long-term motivation.

### Use Visible Partial Progress

Every sigil line should show:

- clues found
- anchor known or unknown
- guardian alive or dead

Invisible progress does not motivate.

## Balance Guidelines

The system should obey the following balancing rules.

1. The first sigil should be discoverable relatively early.
2. The second sigil should require broader map use and stronger preparation.
3. The third sigil should prove the player understands the whole game.
4. The final mega dungeon should be difficult because it combines prior lessons, not because it is arbitrarily unfair.
5. Sigil rewards should be meaningful enough to change decisions but not so large that the first claimed sigil trivializes the campaign.

## State Model Suggestions

Suggested runtime state:

```json
{
  "world_goal": {
    "intro_revealed": true,
    "world_heart_status": "sealed",
    "world_heart_hex": [0, 0],
    "sigils": {
      "iron": {
        "status": "rumored",
        "clues_found": 1,
        "required_clues": 2,
        "anchor_hex": [2, -1],
        "anchor_dungeon_id": "dg_iron_001",
        "guardian_defeated": false,
        "claimed": false,
        "boon_enabled": false
      },
      "grave": {
        "status": "hidden",
        "clues_found": 0,
        "required_clues": 2,
        "anchor_hex": [0, 0],
        "anchor_dungeon_id": "",
        "guardian_defeated": false,
        "claimed": false,
        "boon_enabled": false
      },
      "rift": {
        "status": "hidden",
        "clues_found": 0,
        "required_clues": 2,
        "anchor_hex": [0, 0],
        "anchor_dungeon_id": "",
        "guardian_defeated": false,
        "claimed": false,
        "boon_enabled": false
      }
    }
  }
}
```

Suggested dungeon metadata additions:

```json
{
  "goal_role": "sigil_anchor",
  "sigil_type": "iron",
  "sigil_chamber_locked": true,
  "guardian_id": "iron_warden",
  "guardian_defeated": false,
  "heart_key_fragment": ""
}
```

## Event Hooks Needed

Recommended game hooks for implementation:

- on first city inquiry about ancient seals
- on first ruins resolution
- on first portal or anomaly resolution
- on sigil clue earned
- on anchor dungeon discovered
- on sigil guardian defeated
- on sigil claimed
- on third sigil claimed
- on World Heart entrance revealed
- on World Heart completed

## Implementation Priority

Recommended implementation order:

1. Add `world_goal` save state and journal UI.
2. Add sigil discovery and clue tracking.
3. Add one complete sigil line end to end.
4. Generalize anchor dungeon metadata.
5. Add the remaining two sigil lines.
6. Add World Heart reveal and final dungeon gating.
7. Add final boss and ending choice.

The first vertical slice should be:

`Discover one clue -> reveal one anchor dungeon -> defeat one guardian -> claim one sigil -> update journal`

If that slice feels good, the whole structure will work.

## Scope Protection

To keep scope under control, the following should be true in version one:

- only one anchor dungeon per sigil
- only one guardian encounter per sigil
- no large faction diplomacy tree required
- no separate base-building loop required
- no procedural narrative system required beyond rumors, clues, and journal text

The system should feel rich because of structure, not because of content volume alone.

## Final Recommendation

For this project, the strongest final design direction is:

`Hex exploration and dungeon extraction in service of a 3-sigil campaign, culminating in a final mega dungeon that tests all learned systems.`

This gives the player:

- a clear reason to leave safety
- a clear reason to return alive
- a visible long-term purpose
- a satisfying end state

It also preserves the best existing strengths of the project instead of fighting them.

## Reference Notes

This recommendation is aligned with well-established game design theory and successful game structures:

- MDA: strong emphasis on `Discovery`, `Challenge`, and `Fantasy`
- Self-Determination Theory: player retention through `autonomy` and `competence`
- Flow: repeated balance of danger and growing mastery
- successful reference structures seen in exploration-heavy roguelite and strategy loops where the next outing always advances a larger objective
