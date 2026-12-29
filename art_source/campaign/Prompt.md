# One Must Fall 2100: Campaign Mode Implementation

## Character Creation and Introductory Story Sequence

When starting a new Campaign, the player must go through a character creation process similar to the existing Tournament Mode.

### Character Creation

Reuse the existing Tournament Mode character creation systems wherever possible, including:

- Player name selection.
- Existing selectable player portraits, including human and SyntH characters.
- Existing character customization options, where applicable.
- Existing UI components, visual styling, and input handling.

Campaign characters must have independent profiles and progression data. Creating a Campaign character must not modify existing Tournament Mode profiles.

### Introductory Story Sequence

After character creation, and before entering the navigation interface for the first time, play the introductory story sequence described in:

`/home/xargon/gits/omf2100/art_source/campaign/story/prompt.md`

Read this file in its entirety before implementing the introductory sequence.

Treat it as the authoritative specification for the introduction, including its narrative, dialogue, characters, scenes, assets, transitions, and presentation requirements.

Reuse existing dialogue, cinematic, animation, and story presentation systems wherever possible.

Do not rewrite the introductory story, alter established lore, or invent additional narrative content unless explicitly required by the specification.

### New Campaign Flow

1. Select Campaign Mode.
2. Select New Campaign.
3. Create the player character.
4. Initialize the Campaign save state.
5. Play the introductory story sequence.
6. Initialize the starting gameplay conditions according to the introductory story specification.
7. Enter the Orion navigation interface.
8. Begin the open-ended Campaign sandbox.

The introductory sequence must be associated with the creation of a new Campaign.

Loading an existing Campaign must not replay the introduction if it has already been completed.

Persist the introduction completion state in the Campaign save data.

### Narrative Scope

The introductory story sequence is the only mandatory narrative content for the initial Campaign implementation.

All subsequent story progression, narrative missions, side quests, and fixer interactions remain outside the scope of this development phase.

The Missions and Fixers menus must remain visible but disabled after completing the introduction.

If any requirement in the introductory story specification conflicts with the general Campaign specification, identify and document the conflict before making assumptions.

### Additional Acceptance Tests

- A new Campaign begins with character creation.
- The player can select the same portraits available in Tournament Mode.
- Campaign and Tournament character profiles remain independent.
- Completing character creation starts the introductory sequence.
- The introductory sequence follows the supplied story specification.
- Completing the introduction transitions correctly into the Orion navigation interface.
- Loading an existing Campaign does not replay a completed introduction.
- Missions and Fixers remain disabled after the introduction.

## 1. Objective

Implement the first playable version of Campaign Mode for One Must Fall 2100.

Campaign Mode is a persistent, open-ended space navigation, HAR combat, economic management, and progression experience.

The initial implementation must focus on building a functional gameplay sandbox. Story progression, narrative events, dialogue, fixers, and mission systems will be implemented later.

The player controls the C-01 Orion, an Atlas-class multi-role transport ship capable of travelling between planets, moons, colonies, and space stations while carrying one or more HARs.

The core gameplay loop is:

1. Select a destination.
2. Select a navigation route.
3. Manage fuel, finances, and HAR conditions.
4. Travel through space.
5. Encounter hostile ships and engage in HAR combat.
6. Reach the destination.
7. Repair, purchase, sell, store, and upgrade HARs.
8. Upgrade the Orion.
9. Continue exploring and progressing.

## 2. Existing Codebase Integration

Before implementing anything:

- Inspect the existing repository structure, architecture, coding conventions, and game systems.
- Analyze the current Tournament Mode implementation.
- Identify existing reusable systems for HAR combat, statistics, upgrades, pricing, customization, pilot portraits, menus, AI opponents, and save data.
- Reuse existing components whenever possible.
- Avoid duplicating combat mechanics or HAR statistics.
- Keep Campaign-specific economic and progression rules separate from Tournament Mode.
- Do not introduce regressions or change existing Tournament or Arcade Mode behavior.
- Follow the project's existing UI, input handling, localization, and resource management conventions.
- Do not assume a particular implementation architecture before inspecting the codebase.

Campaign Mode must have its own persistent progression and save data.

## 3. Available Art Assets

The following source assets are available locally.

### Orion ship marker

Top-down representation of the player's ship, to be used as the player position marker on the navigation map.

`/home/xargon/gits/omf2100/art_source/campaign/res/ship.png`

### Space background

Large starfield background without planets.

`/home/xargon/gits/omf2100/art_source/campaign/res/milky_bg.png`

### Navigation interface concept

Visual reference for the Campaign Mode navigation interface.

`/home/xargon/gits/omf2100/art_source/campaign/res/menu_concept.png`

Use this image as a design reference, not as a flattened interactive interface.

### HYDRA-controlled HAR portrait

Used for encounters against HARs controlled by HYDRA.

`/home/xargon/gits/omf2100/art_source/portraits/gltiched.png`

Note that the filename is intentionally provided exactly as it currently exists.

### WAR pilot portrait

Used for generic WAR-controlled HAR opponents.

`/home/xargon/gits/omf2100/art_source/portraits/WAR_pilot.png`

### Pirate portraits

Generic male and female pirate opponents.

`/home/xargon/gits/omf2100/art_source/portraits/pirate_m.png`

`/home/xargon/gits/omf2100/art_source/portraits/pirate_f.png`

### Pirate captain portrait

Reserved for a future pirate fixer NPC.

`/home/xargon/gits/omf2100/art_source/portraits/pirate_captain.png`

The pirate captain must not provide functional missions or fixer interactions in the initial implementation.

Integrate the required assets into the runtime resource structure using the project's existing asset pipeline. Do not rely on absolute development-machine paths at runtime.

## 4. Navigation Interface

Create an interactive navigation interface representing the Orion's onboard computer.

Follow the existing OMF 2100 visual language:

- Green holographic interface.
- Dark backgrounds.
- Angular panel borders.
- Existing typography and menu styling.
- Subtle CRT or scanline effects consistent with existing menus.
- Yellow text for important economic information and warnings.
- Clear visual distinction between friendly, neutral, and hostile entities.

The central area must display the space navigation map.

The player's pilot portrait should be displayed in the bottom-right corner.

The interface should display:

- Current location.
- Selected destination.
- Current route.
- Estimated travel time.
- Required fuel.
- Available fuel.
- Bank account balance.
- Outstanding debt, if applicable.
- Current in-game date and time.
- Orion status.
- Active HAR status.
- Navigation warnings.

Provide navigation buttons for:

| Menu | Initial status |
|---|---|
| Navigation | Enabled |
| HAR Hangar | Enabled |
| HAR Workshop | Enabled |
| Ship Upgrades | Enabled |
| Local Market | Enabled when available |
| HAR Storage | Enabled when available |
| Reputation | Enabled |
| Missions | Visible but disabled |
| Fixers | Visible but disabled |

The disabled menus must be visually recognizable as unavailable features.

Do not implement placeholder interactions that pretend to provide working missions or fixer functionality.

Support existing keyboard and controller navigation conventions.

## 5. Space Map

Implement a data-driven, interactive space map.

The initial map should include:

- Earth.
- Luna, Earth's Moon.
- Jupiter.
- Ganymede.
- Iolo Colony.

Iolo Colony is located on Ganymede.

Jupiter itself is primarily a geographical map element and does not necessarily need to be a visitable destination.

Additional planets, moons, colonies, stations, and outposts must be easy to add through configuration or data definitions.

Do not hardcode the entire map into the navigation interface.

Each destination should support properties such as:

- Unique ID.
- Display name.
- Location type.
- Map coordinates.
- Parent celestial body.
- Faction affiliation.
- Available services.
- Fuel availability.
- Fuel price.
- HAR market inventory.
- Upgrade kit inventory.
- External hangar availability.
- Ship upgrade availability.
- Reputation requirements.
- Local economic specialization.

Use the supplied starfield as the background and the supplied Orion sprite as the player's position marker.

The Orion marker must move along the selected navigation route and rotate according to its direction of travel.

Support map panning and zooming where appropriate.

The map is a gameplay abstraction and does not need to represent astronomical distances or orbital mechanics accurately.

## 6. Navigation Routes

Implement the navigation network as a graph of locations connected by routes.

Multiple routes must be allowed between the same destinations.

Each route should define:

- Origin.
- Destination.
- Route geometry.
- Distance.
- Base travel time.
- Base fuel consumption.
- Security level.
- Pirate activity.
- WAR activity.
- HYDRA activity.
- Optional faction or reputation requirements.

Different routes should offer meaningful trade-offs.

Examples:

- Longer but safer commercial routes.
- Shorter routes with increased pirate activity.
- Corporate-controlled routes.
- Dangerous routes with limited security.
- Smuggling routes for future content.

Before departure, display the estimated travel time, fuel consumption, and known risk level.

The player must explicitly select and confirm a route.

## 7. Time System

Implement a persistent in-game time system.

Time must advance during:

- Space navigation.
- HAR repairs.
- HAR upgrade installation.
- HAR upgrade removal, if applicable.
- Ship upgrade installation, if applicable.
- Waiting while docked.

Time should also support:

- NPC ship movement.
- Market inventory refreshes.
- Future mission deadlines.
- Future scheduled narrative events.

Provide a Wait function while docked.

Support accelerated time progression so that players are not required to wait for long periods in real time.

Combat and blocking menus should pause navigation simulation when necessary.

Time progression must be deterministic and consistent with saved game state.

## 8. Fuel System

The Orion has a limited fuel capacity.

Each route consumes a predictable amount of fuel, affected by the ship's installed engine efficiency upgrades.

Before departure:

- Calculate the total required fuel.
- Verify that the Orion has enough fuel to reach the destination.
- If the destination has no refuelling services, also account for the fuel required to reach an accessible refuelling location afterwards.
- Block departure if these requirements are not satisfied.

Fuel must never run out unexpectedly in the middle of a valid journey.

Combat encounters, forced retreats, and random events must not consume the fuel reserved for completing the journey.

### Refuelling

Refuelling is available only at locations offering the appropriate service.

Fuel prices vary by location.

General economic principles:

- Fuel-producing colonies offer cheaper fuel.
- Earth generally offers competitive fuel prices.
- Colonies importing fuel may charge more.
- Remote outposts may have expensive or unavailable fuel.

Keep fuel production and local prices configurable.

Do not establish new canonical lore about fuel production without existing supporting project documentation. Use provisional data where necessary.

Fuel cannot be resold.

## 9. Economic System

Implement a persistent bank account for the player.

Income sources include:

- Combat rewards.
- Sale of HARs.
- Sale of upgrade kits.
- Sale of installed upgrades.
- Future mission rewards.
- Future tournament and fixer activities.

Expenses include:

- Fuel.
- HAR purchases.
- HAR repairs.
- Upgrade kits.
- Upgrade installation.
- Ship upgrades.
- External hangar purchases.

### Bank debt

The player's bank account may become negative.

A negative balance represents an outstanding bank debt.

All subsequent income automatically reduces the debt before becoming available as positive spending money.

While indebted, the player cannot:

- Purchase HARs.
- Purchase upgrade kits.
- Install new paid upgrades.
- Purchase external hangars.
- Purchase ship upgrades.
- Make other non-essential purchases.

Fuel is the only permitted purchase while the player is indebted, subject to emergency credit restrictions.

### Emergency fuel credit

The emergency credit system must prevent economic softlocks without allowing unlimited debt-funded travel.

Implement safeguards such as:

- Restrict debt-funded fuel purchases to the minimum amount required for a valid recovery journey.
- Prevent fuel resale.
- Prevent unnecessary fuel stockpiling through emergency credit.
- Ensure at least one reachable destination offers a way to earn money.
- Prevent repeated debt-funded travel without meaningful recovery opportunities.

Do not introduce mandatory interest payments in the initial version.

The debt system must never automatically confiscate or sell player-owned assets.

In particular, unlike Tournament Mode, financial losses must not automatically sell installed HAR upgrades.

The player retains ownership of:

- HARs.
- Installed upgrades.
- Uninstalled upgrade kits.
- Orion upgrades.
- External hangars.

The player may voluntarily sell eligible assets to recover financially.

## 10. NPC Ships

Implement NPC ships that move along the navigation network.

Initial ship categories:

### Civilian ships

Neutral traffic that contributes to making the map feel populated.

### Pirate ships

Potentially hostile ships that intercept the Orion.

Use the supplied male and female pirate portraits for their HAR pilots.

### WAR ships

Corporate ships associated with WAR.

Use the supplied WAR pilot portrait.

Hostility should be determined by faction configuration and reputation.

### HYDRA-controlled ships or encounters

Hostile encounters involving HYDRA-controlled HARs.

Use the supplied glitched portrait.

Keep the exact narrative context and spawning restrictions configurable for future story integration.

NPC ships should support:

- Current route.
- Current position.
- Destination.
- Movement speed.
- Faction.
- Hostility.
- Detection or interception range.
- Encounter cooldown.
- Available HAR opponents.
- Configurable loot tables.

Use existing HAR AI and combat systems for encounters.

## 11. Random Combat Encounters

Hostile NPC ships may intercept the Orion during navigation.

Encounters should be associated with actual NPC ships moving along routes rather than relying exclusively on invisible random encounter rolls.

When an interception occurs:

1. Pause navigation.
2. Identify the hostile faction and opponent.
3. Display the appropriate pilot portrait.
4. Allow the player to select an available onboard HAR.
5. Start a HAR battle using the existing combat system.
6. Resolve the outcome.
7. Apply rewards, damage, reputation changes, and potential loot.
8. Resume navigation.

### Victory

A victory may provide:

- Monetary rewards.
- Upgrade kit loot.
- Reputation changes.

The player's HAR retains persistent damage resulting from combat.

### Defeat

Defeat must not immediately end the Campaign.

Instead:

- The Orion escapes.
- The defeated HAR retains persistent damage.
- The player resumes the journey.
- Reputation may be affected.

If the opponent is a pirate, the player also loses a small amount of money.

Pirate theft must be capped and must not create additional bank debt. Pirates may only steal from a positive available balance.

A ship that has already intercepted the Orion must not repeatedly trigger encounters during the same journey.

Implement appropriate cooldowns and encounter state tracking.

## 12. HAR Persistent Condition

Unlike Tournament Mode, HARs in Campaign Mode have persistent structural condition.

Separate persistent structural integrity from temporary combat health.

Damage sustained during battles must affect the HAR's persistent condition.

For the initial implementation, use a single structural integrity value rather than multiple independently damaged subsystems.

An HAR with zero structural integrity is not combat-ready.

The relationship between structural integrity and combat performance should be configurable and must not require duplicating the existing combat engine.

## 13. HAR Workshop

The Orion contains an onboard workshop operated by its engineers.

The workshop allows the player to:

- Inspect owned onboard HARs.
- Repair HARs.
- Install upgrade kits.
- Remove upgrades.
- Manage HAR customization.
- Review ongoing workshop jobs.

### Repairs

Unlike Tournament Mode, repairs require both money and in-game time.

Repair costs and durations depend on:

- HAR type.
- Amount of structural damage.
- Existing repair pricing rules where applicable.
- Orion Workshop Equipment level.

Repairs may continue during navigation.

An HAR undergoing repairs is unavailable for combat until it becomes operational or the repair job is completed, depending on the implemented job rules.

Display repair cost and estimated completion time before confirmation.

### Emergency repairs

Implement a limited emergency repair mechanism to prevent softlocks when the player is indebted and has no operational HAR.

Emergency repairs should:

- Restore only a minimum operational condition.
- Never restore an HAR to full integrity for free.
- Be unavailable when another operational HAR is already onboard.
- Not create profitable repair-and-resale exploits.

Emergency repairs are a recovery mechanism, not a replacement for normal paid repairs.

## 14. HAR Upgrade Kits

Reuse the existing Tournament Mode HAR upgrade categories, levels, and statistical effects.

However, Campaign Mode separates the cost of each upgrade into:

1. Physical upgrade kit acquisition.
2. Installation fee.

The existing Tournament Mode upgrade price should be used as a balancing reference for the combined cost.

### Kit acquisition

Upgrade kits can be obtained through:

- Local markets.
- Loot after winning battles.
- Future mission rewards.
- Future black market and fixer activities.

Mission-based acquisition must be supported by the data model but does not need to be functional in the initial implementation.

Kit prices and availability vary between locations.

### Kit inventory

Implement a persistent upgrade kit inventory.

Each kit should define:

- Unique identifier.
- Upgrade category.
- Upgrade level.
- Compatibility requirements.
- Base commercial value.
- Standard installation fee.
- Installation duration.
- Quantity.

Reuse existing upgrade compatibility and progression rules where possible.

### Installation

Installation is performed by the Orion's engineers.

Requirements:

- The player owns the required kit.
- The selected HAR is compatible.
- Existing upgrade prerequisites are satisfied.
- The player can afford the installation fee.
- The player is not prevented from spending by active debt.

The installation fee is standardized for the corresponding upgrade and does not vary by location or kit acquisition method.

Installation consumes the required kit and takes in-game time.

Installation jobs may progress during navigation.

### Upgrade ownership and resale

Installed upgrades remain the player's property.

They must never be automatically sold because of financial losses, unlike Tournament Mode.

Allow voluntary resale of:

- Uninstalled upgrade kits.
- Installed upgrades.

Prefer implementing installed upgrade resale through a removal operation that returns a corresponding kit or recoverable component to the inventory.

Removal costs, removal duration, and cross-HAR compatibility should remain configurable.

Do not allow upgrade duplication through installation, removal, cancellation, resale, or save/load operations.

## 15. Battle Loot

Winning battles may reward the player with upgrade kits.

Loot should be determined by configurable loot tables.

Loot may depend on:

- Opponent faction.
- Opponent HAR.
- Opponent difficulty.
- Encounter type.
- Existing installed upgrades, where appropriate.

Examples:

- Pirates may drop common or salvaged kits.
- WAR opponents may drop military-grade components.
- HYDRA-controlled opponents may have specialized loot tables.

Not every victory must provide loot.

Loot rewards must be granted exactly once per resolved encounter.

## 16. Local HAR Markets

Each location may provide an independent HAR market.

HAR prices and availability must reflect local economic specialization.

Examples:

- Mining colonies may sell mining HARs at reduced prices.
- Industrial colonies may offer locally manufactured HARs.
- Salvage markets may sell heavily damaged HARs.
- Earth may offer a broader selection of commercially available HARs.

Do not assume every location sells every HAR.

Support market inventories containing:

- New HARs.
- Used HARs.
- Worn HARs.
- Damaged HARs.
- Non-operational salvage HARs.

Each market listing should define:

- HAR model.
- Structural condition.
- Asking price.
- Installed upgrades, if applicable.
- Availability.
- Unique listing identifier.

The player may purchase damaged or non-operational HARs at reduced prices and restore them later.

For example, a mining colony could offer a damaged Scorpion at a fraction of its normal price.

Keep specific colony inventories and production assignments data-driven and provisional until the lore is finalized.

### Market trading

Allow players to purchase and voluntarily sell HARs and upgrade kits.

Market prices may vary according to:

- Local supply.
- Economic specialization.
- HAR condition.
- Reputation.
- Item availability.

Use limited inventories, buy/sell price differences, and configurable inventory refresh intervals.

Prevent infinite same-market buy/sell loops.

Profitable trading between different locations and restoring damaged HARs for resale are intentional gameplay opportunities.

## 17. Orion Ship Upgrades

The Orion itself has a persistent upgrade progression system.

The initial ship configuration supports one HAR.

Implement the following core ship upgrade categories:

### Engine Efficiency

Reduces fuel consumption.

### Engine Power

Reduces travel time by increasing navigation speed.

### Fuel Tank Capacity

Increases maximum fuel capacity and allows longer journeys.

### HAR Bay Expansion

Increases the number of HARs that can be transported onboard.

- Standard: 1 HAR.
- First expansion: 2 HARs.
- Second expansion: 3 HARs.

Three HARs is the maximum onboard capacity.

### Workshop Equipment

Reduces:

- HAR repair costs.
- HAR repair duration.

It may also reduce upgrade installation duration if supported by the final balancing configuration.

It must not reduce the standardized upgrade installation fee.

Ship upgrades are purchased at locations offering appropriate ship upgrade services.

All upgrade prices, levels, effects, and availability must be configurable.

Potential future ship upgrades include:

- Sensor arrays.
- Electronic countermeasures.
- Additional cargo management features.

These future upgrades are not required for the initial implementation.

## 18. Multiple HAR Ownership

The player can own multiple HARs.

The maximum number of HARs onboard the Orion depends on the installed HAR Bay Expansion level.

The maximum number of HARs owned globally is determined by the player's available onboard and external storage capacity.

Each owned HAR must be represented as an individual persistent instance.

Its state should include:

- Unique instance ID.
- HAR model.
- Structural condition.
- Installed upgrades.
- Customization.
- Current storage location.
- Current workshop job, if any.
- Operational status.

Multiple instances of the same HAR model should be supported unless existing game rules explicitly prohibit them.

Before an encounter, the player may select any operational onboard HAR.

HARs stored elsewhere cannot participate in combat.

## 19. External Hangar Bays

Allow the player to purchase external HAR storage bays at supported locations.

External hangars allow the player to own more HARs than the Orion can carry simultaneously.

Each external hangar should define:

- Unique ID.
- Location.
- Purchase price.
- Storage capacity.
- Ownership status.
- Optional reputation requirements.
- Optional available services.

The player must physically reach the location to deposit or retrieve HARs.

Do not implement instant teleportation of HARs between distant hangars.

Transfers must respect both onboard and external storage capacity.

Provide a global HAR inventory interface displaying the location and condition of every owned HAR.

For the initial implementation:

- Purchased hangars have no recurring maintenance fees.
- External hangars cannot be purchased while indebted.
- Stored HARs cannot be automatically confiscated.
- Reputation restrictions must not permanently prevent recovery of player-owned HARs.

A paid commercial HAR transportation service may be implemented later.

## 20. Reputation System

Implement a persistent, data-driven reputation system.

Reputation should be tracked independently for factions and relevant locations.

Initial supported reputation categories may include:

- WAR.
- Pirate factions.
- Colonial authorities.
- SyntH communities.
- Other corporate factions.

HYDRA hostility should be configurable independently from ordinary reputation rules.

Reputation may influence:

- NPC hostility.
- Encounter behavior.
- Market prices.
- Service availability.
- Location access.
- Future mission availability.
- Future fixer interactions.

Combat outcomes should be able to modify reputation.

Avoid hardcoding the entire faction system around the initial set of factions.

Reputation must never permanently softlock the player.

## 21. Future Features: Missions and Fixers

Do not implement functional missions or fixers in this initial version.

However, prepare the architecture to support these systems later.

### Missions

The Missions menu must be visible but disabled.

Future mission types may include:

- Combat contracts.
- Bounties.
- Escort missions.
- Cargo transportation.
- Salvage operations.
- Corporate assignments.
- Colonial assignments.
- Story missions.

The future mission system must be able to grant money, upgrade kits, reputation changes, and other rewards.

### Fixers

The Fixers menu must be visible but disabled.

Fixers will be NPCs providing assignments, contracts, information, and access to specialized opportunities.

A pirate captain will act as a future fixer, offering shady and potentially illegal assignments, similar in nature to Killian's activities.

Use the supplied pirate captain portrait when implementing this feature in the future.

Do not introduce a finalized name, backstory, or mission content for this character yet.

## 22. Anti-Softlock Requirements

The Campaign must remain recoverable even when the player performs poorly.

Enforce the following invariants:

- The Orion cannot depart without sufficient fuel.
- The Orion cannot become stranded during a valid journey.
- Destinations without fuel services require an appropriate onward fuel reserve.
- Emergency fuel credit provides a controlled recovery mechanism.
- Defeat does not immediately terminate the Campaign.
- Combat retreats do not consume reserved navigation fuel.
- The player must always have a viable path to regain operational HAR capability.
- The player must not voluntarily sell or abandon their last viable means of combat without an alternative recovery mechanism.
- The player must have access to repeatable income opportunities.
- Debt does not automatically liquidate assets.
- Reputation cannot permanently lock all recovery destinations.
- Purchased HARs and storage assets cannot become permanently inaccessible.
- Workshop jobs must not create unrecoverable situations when no other operational HAR is available.

Provide meaningful warnings before actions that would violate these invariants.

Do not solve softlocks by granting unlimited free resources.

## 23. Anti-Exploit Requirements

Prevent:

- Unlimited debt-funded fuel purchases.
- Fuel resale.
- Infinite same-market buy/sell profit loops.
- HAR duplication.
- Upgrade kit duplication.
- Repeated encounter reward claims.
- Repeated loot claims.
- Profitable emergency repair abuse.
- Storage capacity bypasses.
- Free upgrade duplication through removal or cancellation.
- Negative purchase prices.
- Negative inventory quantities.
- Save/load duplication exploits.
- Repeated interceptions by the same NPC during a single journey.

Economic transactions, inventory changes, workshop jobs, and encounter resolution should be atomic wherever possible.

## 24. Save System

Campaign progression must persist independently from other game modes.

Save at least:

- Player identity and portrait.
- Bank balance and debt state.
- Current in-game time.
- Orion position and navigation state.
- Fuel quantity.
- Ship upgrades.
- Owned HAR instances.
- HAR structural conditions.
- Installed HAR upgrades.
- Upgrade kit inventory.
- External hangar ownership.
- HAR storage locations.
- Reputation values.
- Market inventories and refresh state.
- Workshop jobs and completion times.
- NPC encounter state.
- Random generation state where required for consistency.

Follow the existing save architecture and implement appropriate versioning or migration support.

Ensure that saving and loading during navigation, workshop operations, and encounters cannot duplicate rewards or corrupt progression.

## 25. Data-Driven Design

Avoid hardcoding balancing values directly into UI or gameplay logic.

Use the project's existing data configuration mechanisms for:

- Locations.
- Routes.
- Factions.
- Fuel prices.
- HAR markets.
- Upgrade kit markets.
- Loot tables.
- Ship upgrades.
- Workshop costs and durations.
- Reputation thresholds.
- Encounter probabilities.
- NPC ship definitions.
- Hangar capacities and prices.
- Emergency recovery rules.

Use provisional balancing values when final values are unavailable.

Clearly document which values are temporary.

Do not invent permanent lore or overwrite existing canonical project information.

## 26. Implementation Roadmap

Implement the mode incrementally, ensuring each stage is testable.

### Phase 1: Foundation and navigation

- [ ] Inspect existing systems and architecture.
- [ ] Add Campaign Mode entry point.
- [ ] Implement Campaign save state.
- [ ] Implement navigation interface.
- [ ] Integrate supplied art assets.
- [ ] Implement celestial bodies and locations.
- [ ] Implement route graph.
- [ ] Implement Orion movement.
- [ ] Implement in-game time.

### Phase 2: Economy and fuel

- [ ] Bank account.
- [ ] Local fuel prices.
- [ ] Refuelling.
- [ ] Route fuel consumption.
- [ ] Departure validation.
- [ ] Emergency fuel credit.
- [ ] Debt restrictions.
- [ ] Economic recovery mechanisms.

### Phase 3: Encounters

- [ ] NPC ship movement.
- [ ] Pirate encounters.
- [ ] WAR encounters.
- [ ] Configurable HYDRA encounters.
- [ ] Existing combat system integration.
- [ ] Victory and defeat resolution.
- [ ] Pirate theft.
- [ ] Persistent HAR damage.
- [ ] Combat rewards.
- [ ] Encounter cooldowns.

### Phase 4: HAR management

- [ ] Persistent HAR instances.
- [ ] HAR Workshop.
- [ ] Paid timed repairs.
- [ ] Emergency repairs.
- [ ] Upgrade kit inventory.
- [ ] Upgrade installation.
- [ ] Upgrade removal and resale.
- [ ] Battle loot.
- [ ] Local HAR markets.
- [ ] Local upgrade kit markets.
- [ ] Damaged HAR purchases.
- [ ] HAR resale.

### Phase 5: Ship progression and storage

- [ ] Engine Efficiency.
- [ ] Engine Power.
- [ ] Fuel Tank Capacity.
- [ ] HAR Bay Expansion.
- [ ] Workshop Equipment.
- [ ] Multiple onboard HARs.
- [ ] Active HAR selection.
- [ ] External hangar purchases.
- [ ] HAR storage transfers.
- [ ] Global HAR inventory.

### Phase 6: Reputation and future feature preparation

- [ ] Faction reputation.
- [ ] Reputation-based hostility.
- [ ] Reputation-based market modifiers.
- [ ] Disabled Missions menu.
- [ ] Disabled Fixers menu.
- [ ] Future mission reward interfaces.
- [ ] Future fixer integration points.

### Phase 7: Testing and balancing

- [ ] Save/load consistency.
- [ ] Economy validation.
- [ ] Fuel validation.
- [ ] Route accessibility validation.
- [ ] Inventory consistency.
- [ ] Workshop job consistency.
- [ ] Encounter reward consistency.
- [ ] Anti-softlock testing.
- [ ] Anti-exploit testing.
- [ ] Controller and keyboard navigation.
- [ ] Regression testing of Tournament and Arcade modes.

## 27. Acceptance Tests

At minimum, verify the following scenarios:

1. A new player can select a destination and complete a journey.
2. Departure is blocked when fuel is insufficient.
3. A destination without refuelling services cannot strand the player.
4. Different routes offer different fuel costs, travel times, and encounter risks.
5. NPC ships visibly travel along routes.
6. A pirate interception starts a valid HAR battle.
7. Winning a battle can provide money and upgrade kit loot.
8. Losing a battle damages the HAR without ending the Campaign.
9. Pirate theft cannot create additional debt.
10. A player with no money can access controlled emergency fuel credit.
11. An indebted player cannot purchase non-essential items.
12. Financial losses never automatically sell installed upgrades.
13. HAR repairs consume both money and in-game time.
14. Workshop Equipment reduces repair costs and durations.
15. A looted upgrade kit can be installed by paying only the standard installation fee.
16. The same kit can have different purchase prices at different locations.
17. A damaged HAR can be purchased, repaired, and voluntarily resold.
18. The Orion can be expanded from one to three HAR bays.
19. Additional HARs can be stored in purchased external hangars.
20. HARs cannot be retrieved remotely from external hangars.
21. Saving and loading preserves all progression and ongoing jobs.
22. Missions and Fixers remain visible but disabled.
23. Existing Tournament and Arcade modes continue functioning unchanged.
24. A player in severe financial difficulty with no operational HAR still has a valid recovery path.

## 28. Final Implementation Instructions

Implement a functional gameplay sandbox, not merely a visual mockup.

Prioritize:

- Reusability.
- Maintainability.
- Data-driven configuration.
- Persistent progression.
- Consistency with existing OMF 2100 systems.
- Prevention of softlocks and economic exploits.
- Compatibility with future narrative content.

Do not implement the main story, mission content, fixer dialogue, or narrative progression yet.

Do not make unnecessary architectural changes to existing game modes.

If an existing implementation conflicts with these requirements, inspect the relevant code and choose the least invasive integration strategy.

Document important architectural decisions, provisional balancing values, assumptions, known limitations, and deferred features.

After implementation, provide a summary of:

- Implemented features.
- Modified and added files.
- Reused existing systems.
- Tests performed.
- Remaining issues.
- Provisional configuration values.
- Recommended next development steps.

The final result should be a playable Campaign Mode foundation upon which the full One Must Fall 2100 story can later be built.
