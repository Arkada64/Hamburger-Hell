# Hamburger Hell

**Hamburger Hell** is a gameplay and AI mod for **Hamburger Hill 0.15.1**. It keeps the base game rules and art, and changes how firefights work: suppression, cover, flanking, grenades, smoke, squad allies, fixed defenders, large spawns, AI movement, and player shot deviation. It also has bigger generated campaign maps with selectable province counts, allied companies with real faction rosters that can be played or auto-resolved, and a co-op company slot.

This repository holds only the mod source files and patch. It does not contain the game, game assets, extracted resources, or a rebuilt game executable. You need your own copy of Hamburger Hill 0.15.1. The repository is source-available under an all-rights-reserved license; see `LICENSE`.

## What the mod changes

### 1. Suppression for the player, allies, and enemies

Every fighter has a suppression level from 0.0 to 1.0. Nearby misses, hits, and real explosions add pressure. It decays when the fire stops.

- Near misses add pressure inside 3.0 m of the chest. Zero-gap pressure is 0.22.
- A landed non-burn hit adds 0.5.
- Real explosions add up to 0.85 near the blast and fade out 5 m past the larger hurt radius.
- Pressure decays by 0.16 per second.
- Spread multiplier goes from 1.0x to 3.0x.
- Suppression also adds a direct spread cone of up to 2.0 degrees. This works even on the first shot of a spray, where the normal pattern is zero.
- The player gets the cone in `weapon.gd`. AI gets the cone in `soldier.gd`.

AI reactions:

- At 0.38 suppression or more, a soldier out of cover seeks cover. It retries at most once per second.
- At 0.60 suppression or more in cover, it ducks and stays down while pressure stays high.
- Suppression raises the chance to field-flank.
- AI uses smoke when suppressed, wounded and exposed, or pressing and out of cover. Smoke comes from existing kit pouches.
- AI can throw frag grenades between bursts without a squad, using the existing grenadier rate and safety checks.

### 2. Better AI cover and flanking

- AI in combat seeks cover, pins down, flanks foes behind cover, throws smoke, and uses grenades.
- Field flanking still has priority on pauses. Flanking delay is 1.8 s, cooldown is 5 s, and the share gets a bonus when pressing or suppressed.
- A moving soldier can now fire single snap shots. See section 6.

### 3. Ally squad cover and stance

Following squad allies behave better near the player in a fight:

- They will not pick cover farther than 14 m from the player.
- They check for cover in a fight every 3.5 s when exposed, or when in cover but too far from the player.
- In the open they kneel at 10 m or farther and stand at 6 m or closer. Between 6 m and 10 m they keep their current stance.
- A fighting ally farther than 18 m from the player breaks off and rejoins.
- These rules apply only to living followers. They do not override HOLD orders, escort goals, scripted scenes, or the player being dead.

### 4. Fixed window and building defenders move under pressure

Enemies on fixed posts (windows, balconies, rooms, roofed guard posts, and planned building guards on attack maps) now react:

- A landed hit or 0.50 suppression or more makes them leave the post and look for cover within 8 m.
- They also move after 6 s of fighting, when the enemy gets within 5 m, or when a non-`stays_put` post loses sight for 1.5 s.
- If no cover is found, they try another clear spot near the old post inside the building, then keep the post and retry after 1 s if none is found.
- They hold the new cover and can react again later.
- Window search for indoor guards checks all directions around them.
- Outdoor spawn zones no longer place men under roofs.
- They dodge grenades instead of ignoring them.
- Machine gunners, tripod gunners, and fixed-line gunners stay on their weapons.

### 5. Covered spawns for large battles (such as 32v32)

- A dug-in spawn that builds its own fortifications now builds enough cover for all men (`SPAWN_COVER = 1.0`). This applies to both teams.
- Only the first ~65% of covered men hold their posts. The rest start behind cover but can still advance and flank.
- If no cover post is left, leftover men use the old open deployment grid. The zone always spawns the full set count.
- This removes the old problem where extra men stood idle in the open behind the spawn line.

### 6. Open-ground movement and moving fire

Solo fighters in a fight (for example in Deathmatch) now value cover more:

- In cover, a pressing soldier holds for 2 to 4 s before rolling to leave. It leaves only on a 30% roll.
- While holding cover, it kneels, aims 0.8 s longer, and fires again from cover.
- When it advances, it tries to move from cover to cover within 10 m (70% try chance).
- In the open, it tries nearby cover first at 60%, then bounds forward, then strafes.
- Field flanking still runs first on pauses, and a flanker still leaves cover for the flank spot.

Moving fire:

- While moving in combat with sight of a foe (strafing, repositioning, running to cover, closing, flanking), AI can fire one aimed single shot every 0.9 to 1.6 s.
- It needs a clear line and a clear shot past allies.
- Before the shot, it snaps its facing toward the target and shows the shoot sprite for 0.14 s, then returns to the movement sprite.
- A moving shot uses 2.4x normal spread. It skips the extra no-slot wide penalty. Inside 7 m it uses 1.0x normal spread instead.
- A non-fatal hit opens a 0.6 s return-fire window. If the hit came from a live enemy, the soldier can fire a moving shot after 0.12 s even while in pain. The pain flinch does not hide the fire or movement sprite during that window.
- Machine gunners, tripod gunners, melee, flamethrowers, and launchers do not use moving shots.

### 7. Player shot deviation

Player guns now add direct spread on top of the weapon pattern, movement spread, and suppression cone:

- Base deviation is 0.28 degrees.
- Stance adds 0.42 degrees standing, 0.24 crouching, and 0.12 prone.
- Movement adds up to 1.25 degrees at full speed, capped at 1.4x normal move speed.
- Missing health adds up to 1.5 degrees at zero health.
- Rate of fire adds up to 0.95 degrees. It builds with the spray count over 4 fast shots and fades to zero when the gap since the last shot reaches 0.35 s.
- Aiming down sight scales all direct deviation by 0.38 at full aim.
- A healthy, still, standing player's first slow shot gets 0.70 degrees hip fire and 0.27 degrees aimed. A wounded player firing fast on the move gets more.
- This applies only to player firearms. Set `ENABLED = false` in `accuracy.gd` to restore the old accuracy.

### 8. Generated campaign maps, map choice, and larger maps

New campaigns can use the original map or a generated map. On the single-player New Campaign screen, SETTINGS opens a popout with DIFFICULTY, MAP, PROVINCES, COMPANIES, EXTRA ENEMIES, HARDCORE AIM, EXTRA DAMAGE, and ENEMY ACCURACY; the main screen only shows BACK, SETTINGS, and CONTINUE. MAP switches between ORIGINAL and GENERATED, PROVINCES picks 12, 20, 28, or 36 when the map is generated, and COMPANIES picks none, 1, 2, or 3 allied companies. The same campaign choices are in the co-op lobby and are set by the host.

- The same campaign seed and province count always make the same map. Generated ids are `seed-<number>` for 12 provinces and `seed-<number>-<count>` for larger maps.
- Generated map size grows with the province count around the base 440x328 size. The campaign map sits in a scroll container, so larger maps scroll with the mouse wheel, scrollbar, or by holding the left mouse button and dragging in any direction. Dragging past the click threshold moves the map and does not select a province. Hover and gamepad targeting stay aligned with the scroll offset.
- Sea is always at the bottom edge. One or both sides and the top may also be sea. Large inlets, headlands, bays, inland lakes, and narrow channels make the coast more varied than a single land blob.
- Province borders are wavy Voronoi cells around spread-out centers. Neighbors come from shared mask borders; coast flags come from provinces that touch water.
- The painting adds noise terrain, ridges and rock, forests, fields, shore sand, road lines, and river lines, not flat region colors.
- The first 12 province ids stay the base Granovia places so story openings still work. Larger maps add locations from `location_catalog.gd`, with 50 Vietnam-inspired names such as Hue Citadel, Khe Sanh, Cu Chi, Bien Hoa, Pleiku, and Da Nang. Each has a region and an optional faction home.
- Faction starts use those homes for the enemy factions where they fit, so new places can begin under GPA or Warlord control instead of being neutral. The player faction gets no free home territory, so the US campaign still starts with no ground on generated maps.
- Generated layouts must pass `WorldMap.validate()`. Bad graphs retry with another attempt.
- Layout data and images are cached in `user://campaign_layouts/`. New campaigns copy their layout, mask, and painting into a `saved-<seed>_<settings>/` snapshot and save that snapshot id. Loading reads the snapshot, so later generator tuning does not change the map or art of an existing save.
- Older generated saves with a `seed-<number>` id load from an older cached folder if the settings key changed, then pin to a snapshot. Old fixed layout files still load by id for old saves.
- Set `ENABLED = false` in `layout_generator.gd` to make new campaigns use the original map again.

### 9. Faction starting territories

Each player faction gets its own start, and the exact provinces vary by seed:

- US player: US starts with no ground. GPA and Warlord split the map; GPA gets 5 to 8 provinces. Generated US home locations do not give US free starting territory, so the first province the player takes over is the first US ground.
- Warlord player: Warlord grows from Dhal Stronghold and Smugglers' Cove and gets 4 to 6 provinces. GPA keeps Hill 712 and The Estate for the opening missions.
- GPA player: GPA gets 3 to 5 provinces from a seeded anchor. US keeps Port Alrin; Warlord keeps Alrin Docks and Dhal Stronghold, so GPA opening targets stay enemy-held.
- Territories grow from seeded anchors by neighboring provinces, so starts stay mostly connected.
- Set `ENABLED = false` in `faction_starts.gd` to use the old fixed start flips.

### 10. Co-op host campaign seed and map options

- The host picks the campaign seed once and shares it in the room rules message.
- Guests store the host seed. A guest that starts a campaign uses that seed instead of rolling a new random seed.
- If no host seed is known, a guest refuses to start a random campaign.
- The host also shares ORIGINAL/GENERATED map choice, the province count, the 0-to-3 company count, extra enemies size, hardcore aim, extra damage level, and enemy accuracy. Guests see these as read-only values, and campaign start reads the host session values for every option, so guests cannot change campaign rules and all peers use the same settings.
- Reconnect and host resync send the seed and map options again. Leaving a room clears them.

### 11. Allied companies with real rosters

Before campaign start, the host picks none, 1, 2, or 3 allied companies of the player's chosen faction. The default is none. Each company is a real roster of 8 men (max 12), with its own kits, wounded men, casualties, recruits, and treasury.

- Each company uses a faction regiment/company name (for example 1st Cavalry Co, Delta Guard Co, Trail Band Co).
- Each company has its own money: it starts with `START_MONEY` (100) and gets `INCOME_PER_TURN` (30) each turn. It spends only its own money to train and rank up its own men and to recruit new men. It never uses the player's money.
- Each company gets a turn after the player ends the turn and before enemy factions react.
- On its turn, a company gets its income, spends its own money to promote a man when affordable and recruit 1 to 2 men, then uses the ordered target or picks an enemy province next to the player's ground and attacks it. A win gives the province to the player; a loss keeps it.
- The company's owner chooses PLAY to fight the attack with the company roster or AUTO to resolve it with the roster's strength. There is no support attack bonus.
- In a played fight, the company's fit men are the squad. Dead company men leave the roster; wounded company men stay on standby like army wounded.
- The ally panel shows the company selector, target/HOLD, ORDER and PLAY/AUTO buttons, roster counts, company treasury, and a roster tooltip. Company targets show a sword mark on the map.
- Old saves without company rosters get them seeded on load, and old companies get the start treasury. Set `ENABLED = false` in `ally_faction.gd` to turn companies off.

### 12. Co-op company slot and owner control

- In a co-op campaign, a guest can claim one unclaimed company with COMMAND. The host accepts the claim and shares it in the room rules. With 2 or 3 companies, guests can each manage one; guests without a company play as their own men.
- A company can have only one guest owner. Unclaimed companies are controlled by the host.
- The owner chooses the company target or HOLD, and PLAY or AUTO. ORDER cycles legal enemy provinces and HOLD. Played company battles use the company roster and the guest owner plays as a company man.
- The owner's target and mode are sent to the host as an ally order message. The host checks that the sender owns that company and that the target is legal.
- Leaving the room clears the guest's claim.

### 13. Wounded in action

- When a player or squad ally dies in a campaign battle, a background roll can turn a bullet death into a wound. The roll is 25% by default.
- Headshots, gibs, explosions, blades, and burns do not roll. Those deaths stay dead.
- A wounded soldier only survives if the battle is won. A lost battle still removes him as dead.
- A survivor goes into standby for 1d6 missions. He cannot join the squad while on standby and his tile shows the remaining missions in its tooltip.
- A wounded survivor loses one morale level.
- The player death overlay says WOUNDED IN ACTION instead of KILLED IN ACTION when the player's roll passes.
- The after action report shows WIA instead of KIA on the soldier tile for a wounded ally.
- Wounded soldiers are not counted as dead for support, newspapers, war records, or the DEAD tally.
- Standby counts down by one each completed campaign battle or side mission.
- Set `ENABLED = false` in `wounded_in_action.gd` to turn this feature off.

### 14. Field weapon pickup and ally ammo resupply

- Look at a dead enemy's body and press USE (E) to pick up their gun. It replaces your primary; a medic keeps the pistol as secondary and gains a primary instead. The gun comes with a full magazine and a rolled 20 to 40 reserve rounds. A body's gun can be taken once.
- Walk over a dead body whose gun you carry to get a rolled 10 to 20 reserve rounds for that gun. Each body gives this ammo once.
- When your current gun's reserve is at half of its maximum or below and a living ally near you uses the same gun, that ally refills one full magazine for it. Each ally can do this once per mission.
- Tunables are in `src/battle/player/field_loot.gd`.

### 15. AI self-preservation, defense spawn, near-miss suppression, settings cleanup

- Pressing enemies seek cover on contact 75% of the time, stop and fight farther away (18 m, 14 m on defense), move in shorter cover-to-cover hops, hold cover longer, and can flank in the open. In attack missions only 40% of calm, free enemies push toward the map middle; defense and deathmatch missions still send all.
- Defense missions keep the map's normal first enemy group. Waves spawn at the normal distance from the defender to that spawn, but in any direction around the defender. Water, buildings, steep ground, map edges, and blocked spots are rejected. Map bounds use the terrain when present, or the city layout ground bounds on city maps (including the uneven harbor bounds). Men placed by `SpawnDeployment` are also kept inside city ground bounds. If the normal distance is not valid, the old spawn logic is used instead of placing men outside the map.
- If a wave formation runs out of room, remaining men use a safe fallback ring up to 20 m around the spawn zone, with map bounds, water, collision, slope, and roof checks, and route-safe points first. If no local point works, they use a safe point near the defender zone. Reserve reinforcements and GPA commissar whistles use the same fallback, so waves are not short and clear victory is not blocked.
- Near-miss bullets add suppression pressure, so rounds that pass near an enemy can make it seek cover or move sideways, not only hits. Fixed-post guards now leave their post at 0.38 suppression.
- The New Campaign settings panel no longer shows the large CAMPAIGN SETTINGS heading, and the commander portraits and captions are hidden while the settings panel is open.
- Tunables are in `src/battle/ai/ai_preserve.gd`, `src/battle/ai/defense_spawn.gd`, `src/battle/suppression.gd`, `src/battle/enemies/field_advance.gd`, and `src/battle/enemies/window_defense.gd`.

### 16. Reserve-level extras, extra defense waves, counterattack, and no leave countdown

- Province reserve level comes from `garrison`: under 6 is level 0, under 15 is level 1, under 30 is level 2, and 30 or more is level 3. Chances rise with level and are never 100%. Rolls use the campaign seed, turn, target, mission kind, and a feature tag, so reloading the same order keeps the result.
- Extra enemies: generated campaign missions can get a small share of extra enemies at briefing, a little more with more players, capped low.
- Field extras: rural generated missions can roll hidden field traps that injure the player side when stepped on, a small walking patrol, or an enemy camp with tents, a cook fire, and a few guards. Each is a separate chance and only appears on maps where it fits (not city, beach, tunnels, tank, river, mountain, or trek). Field traps are off for the Warlordz campaign.
- Defense waves: the normal first group and second wave stay. Extra waves can arrive after them, with each extra wave lowering the chance of the next (up to 3). Extra waves use the same all-direction normal-distance placement. In a defense mission, extra waves and counterattack waves are full waves: the same size as the normal second wave (`sides[0].count * DEFENSE_WAVE_SHARE`).
- Leave prompt and counterattack: the leave-battle countdown is removed; the prompt stays until you leave. On a cleared campaign mission a reserve check can hold back the prompt and send one or two counterattack waves. Routed enemies still run away; after the counterattack is beaten, the prompt appears.
- Enemy artillery: when rolled, enemy fire support can call a normal enemy artillery mission after the enemy cooldown, with the usual warning and rounds.
- Civilian morph: when rolled, one or two civilians that leave your view are replaced by an enemy at that spot. This is disabled when you play the Warlordz campaign.
- Tunables are in `src/campaign/rules/reserve_mods.gd`, `src/battle/ai/battlefield_extras.gd`, `src/battle/ai/reserve_artillery.gd`, and `src/battle/ai/civilian_morph.gd`.

### 17. Version 2 campaign settings: extra enemies, hardcore aim, extra damage, enemy accuracy

- New Campaign SETTINGS panel has four more rows: EXTRA ENEMIES (`NORMAL`, `LARGE`, `HUGE`), HARDCORE AIM (`OFF`, `ON`), EXTRA DAMAGE (`OFF`, `1.5X`, `2.0X`, `2.5X`, `3.0X`), and ENEMY ACCURACY (`OFF`, `ON`). The same options are in the co-op lobby for the host and are shared in the room rules. All four save in the campaign file.
- EXTRA ENEMIES scales the extra enemy roll in `ReserveMods._apply_enemy_extra`: chance x1 / 1.35 / 1.7 (capped at 0.9, so never 100%), extra share x1 / 1.4 / 1.8, and cap x1 / 1.5 / 2.0. Player-count scaling and the deterministic roll stay the same.
- HARDCORE AIM removes the normal `shooter_slots` cap when enemies aim at the player. The cap becomes `max(8, shooter_slots)` (`Soldier.HARDCORE_SLOTS`) so many enemies can fire at the player, but the whole mission does not fire at once. Enemies aiming at allies or squadmates keep their normal `shooter_slots`.
- EXTRA DAMAGE multiplies damage the player takes from enemies by 1.5, 2.0, 2.5, or 3.0 (`BattleBrief.HARDCORE_DAMAGE_SCALES`), after the hit reaches the player and before health loss. Damage from the player's own side is not changed. The campaign stores the level 0 to 4.
- ENEMY ACCURACY multiplies enemy shot spread against the player by 0.65 (`Soldier.HARDCORE_ACCURACY_SPREAD`), so enemy fire is tighter. It applies only to enemy soldiers shooting at the player, not to allies or squadmates.
- Co-op host enforcement: guests cannot change campaign options in the lobby. The host values are shared in `Message.RULES` and `CampaignStart.begin()` always reads the host session values in a co-op room, so every peer starts with the same campaign options.
- Tunables are in `src/campaign/rules/reserve_mods.gd`, `src/campaign/bridge/battle_brief.gd`, `src/battle/enemies/soldier.gd`, and `src/battle/player/player.gd`.

## Tuning

Most tuning is in small files with named constants:

| File | What it controls |
| --- | --- |
| `src/battle/suppression.gd` | Pressure amounts, near-miss pressure, decay, spread gain, direct spread cone, AI thresholds. |
| `src/battle/ai/ai_preserve.gd` | Cover-first contact, hunting share and spread, push range, cover-hop distance, open flanking. |
| `src/battle/ai/defense_spawn.gd` | Defense wave distance floor, step, angle steps, edge margin, and second-wave angle gap. |
| `src/campaign/rules/reserve_mods.gd` | Province reserve thresholds and all extra chances, shares, caps, and defense wave falloff. |
| `src/battle/ai/battlefield_extras.gd` | Trap damage and spacing, camp guards, patrol size and radius. |
| `src/battle/ai/reserve_artillery.gd` | First enemy artillery delay, gap, retry, and salvo cap. |
| `src/battle/ai/civilian_morph.gd` | Morph count, start delay, check interval, and minimum player distance. |
| `src/battle/ai/spawn_deployment.gd` | Fallback ring step and ring count for safe placement when the normal formation is full or blocked. |
| `src/battle/squad/ally_combat.gd` | Ally cover distance, cover retry, stance distances, leash. |
| `src/battle/enemies/window_defense.gd` | Fixed-post leave threshold, cover radius, retry time, relocate timers. |
| `src/battle/enemies/field_advance.gd` | Open-ground cover chance, cover hold time, leave chance, Deathmatch bounding. |
| `src/battle/enemies/moving_fire.gd` | Moving spread, close-range distance, shot interval, hit return-fire timing, sprite show time. |
| `src/battle/player/accuracy.gd` | Player base deviation, stance, movement, missing health, and rate-of-fire spread. |
| `src/campaign/maps/layout_generator.gd` | Generated map shape, sea sides, inlets, lakes, channels, center spacing, border warp, painting style, and snapshot pinning. |
| `src/campaign/maps/location_catalog.gd` | Extra Vietnam-inspired locations, region and faction home, and selectable province counts. |
| `src/campaign/maps/faction_starts.gd` | Seeded starting ownership by player faction, fixed start provinces, faction homes, and start size ranges. |
| `src/campaign/rules/ally_faction.gd` | Company counts, start/max roster, start money and turn income, own-money training and recruitment, faction company names, target picking, and guest orders. |
| `src/battle/player/field_loot.gd` | Gun pickup reach, corpse ammo rolls and reach, ally resupply reach, and half-reserve threshold. |
| `src/campaign/rules/wounded_in_action.gd` | Wounded roll chance, eligible death causes, standby mission range, and standby countdown. |
| `src/battle/props/spawn_zone.gd` | `SPAWN_COVER` (how many men get cover posts) and `ON_COVER` (how many hold posts). |

Each feature has an `ENABLED` switch where it has its own tuning file. Set it to `false` to turn that feature off.

Main modified constants:

| Where | Constant | Value |
| --- | --- | --- |
| `suppression.gd` | `DECAY_PER_SECOND` | 0.16 |
| `suppression.gd` | `SPREAD_GAIN` / `BLOOM_DEGREES` | 2.0 (max 3.0x) / 2.0 deg |
| `suppression.gd` | `BULLET_REACH` / `BULLET_PRESSURE` | 4.0 m / 0.32 |
| `suppression.gd` | `NEAR_MISS_PRESSURE` | 0.22 |
| `suppression.gd` | `BLAST_PRESSURE` / `BLAST_REACH` / `HIT_PRESSURE` | 0.85 / 5.0 m / 0.5 |
| `suppression.gd` | `TAKE_COVER` / `PINNED` / `SMOKE_LEVEL` / `FLANK_SHARE_BONUS` | 0.38 / 0.60 / 0.42 / 0.25 |
| `ally_combat.gd` | `COVER_FROM_PLAYER` / `COVER_RETRY` / `LEASH` | 14.0 m / 3.5 s / 18.0 m |
| `ally_combat.gd` | `KNEEL_RANGE` / `STAND_RANGE` | 10.0 m / 6.0 m |
| `window_defense.gd` | `LEAVE_SUPPRESSION` / `COVER_RADIUS` / `COVER_RETRY` | 0.38 / 8.0 m / 1.0 s |
| `window_defense.gd` | `RELOCATE_INTERVAL` / `LEAVE_UNSEEN` / `LEAVE_CLOSE` | 6.0 s / 1.5 s / 5.0 m |
| `ai_preserve.gd` | `AIM_IN_OPEN_CHANCE` / `HUNT_SHARE` / `HUNT_SPREAD` | 0.25 / 0.4 / 26.0 m |
| `ai_preserve.gd` | `PUSH_RANGE` / `DEFENSE_PUSH_RANGE` / `BOUND` / `OPEN_FLANK` | 18.0 m / 14.0 m / 7.0 m / true |
| `defense_spawn.gd` | `MIN_DISTANCE` / `RING_STEP` | 16.0 m / 4.0 m |
| `defense_spawn.gd` | `ANGLE_STEPS` / `AVOID_ANGLE` / `EDGE_MARGIN` | 24 / 55 deg / 12.0 m |
| `reserve_mods.gd` | `LEVEL_UNDER` / `ENEMY_EXTRA_CHANCE` / `COUNTER_CHANCE` | 6, 15, 30 / 0 to 0.52 / 0 to 0.28 |
| `reserve_mods.gd` | `ARTILLERY_CHANCE` / `TRAP_CHANCE` / `PATROL_CHANCE` / `CAMP_CHANCE` | 0 to 0.28 / 0 to 0.28 / 0 to 0.26 / 0 to 0.22 |
| `reserve_mods.gd` | `CIVILIAN_MORPH_CHANCE` / `DEFENSE_EXTRA_WAVE_CHANCE` / `DEFENSE_EXTRA_WAVE_FALL` | 0 to 0.28 / 0 to 0.3 / 0.45 |
| `reserve_mods.gd` | `ENEMY_SIZE_CHANCE` / `ENEMY_SIZE_SHARE` / `ENEMY_SIZE_CAP` | 1.0 to 1.7 / 1.0 to 1.8 / 1.0 to 2.0 |
| `reserve_mods.gd` | `ENEMY_EXTRA_CHANCE_MAX` | 0.9 |
| `soldier.gd` | `HARDCORE_SLOTS` / `HARDCORE_ACCURACY_SPREAD` | 8 / 0.65 |
| `battle_brief.gd` | `HARDCORE_DAMAGE_SCALES` / `HARDCORE_DAMAGE_NAMES` | 1.0 to 3.0 / OFF to 3.0X |
| `reserve_artillery.gd` | `FIRST_DELAY` / `GAP` / `MAX_SALVOS` | 35 to 65 s / 50 to 85 s / 3 |
| `battlefield_extras.gd` | `TRAP_DAMAGE` / `CAMP_GUARDS` / `PATROL_MEN` / `PATROL_RADIUS` | 20 to 34 / 2 / 2 / 6 to 11 m |
| `spawn_deployment.gd` | `FALLBACK_STEP` / `FALLBACK_RINGS` | 2.5 m / 8 |
| `field_advance.gd` | `OPEN_COVER_CHANCE` | 0.85 |
| `field_advance.gd` | `ADVANCE_FROM_COVER_CHANCE` / `COVER_HOLD` | 0.35 / 2.5 to 4.5 s |
| `field_advance.gd` | `COVER_AIM_EXTRA` / `DEATHMATCH_BOUND` / `BOUND_CHANCE` | 0.8 s / true / 0.65 |
| `moving_fire.gd` | `SPREAD` / `CLOSE_SPREAD` / `CLOSE_RANGE` | 2.4x / 1.0x / 7.0 m |
| `moving_fire.gd` | `INTERVAL` / `SHOW` | 0.9 to 1.6 s / 0.14 s |
| `moving_fire.gd` | `HIT_DELAY` / `HIT_WINDOW` | 0.12 s / 0.6 s |
| `accuracy.gd` | `BASE_DEGREES` | 0.28 deg |
| `accuracy.gd` | `STANCE_DEGREES` | 0.42 / 0.24 / 0.12 deg |
| `accuracy.gd` | `MOVE_DEGREES` / `MOVE_SPEED_CAP` | 1.25 deg / 1.4x |
| `accuracy.gd` | `WOUND_DEGREES` | 1.5 deg |
| `accuracy.gd` | `RAPID_DEGREES` / `RAPID_GAP` / `RAPID_SHOTS` | 0.95 deg / 0.35 s / 4 |
| `accuracy.gd` | `AIM_SCALE` | 0.38 |
| `layout_generator.gd` | `VERSION` / `BASE_WIDTH` / `BASE_HEIGHT` / `BASE_PROVINCES` | 8 / 440 / 328 / 12 |
| `layout_generator.gd` | `MAX_PROVINCES` | 36 |
| `layout_generator.gd` | `BOTTOM_DEPTH` / `SIDE_DEPTH` / `TOP_DEPTH` | 30 to 78 / 22 to 68 / 18 to 52 px |
| `layout_generator.gd` | `SIDE_SEA_CHANCE` / `BOTH_SIDES_CHANCE` / `TOP_SEA_CHANCE` | 0.75 / 0.22 / 0.30 |
| `layout_generator.gd` | `INLET_COUNT` / `INLET_DEPTH` / `INLET_WIDTH` | 1 to 2 / 28 to 86 px / 0.10 to 0.24 |
| `layout_generator.gd` | `BAY_COUNT` / `BAY_DEPTH` / `BAY_WIDTH` | 1 to 3 / 8 to 26 px / 16 to 46 px |
| `layout_generator.gd` | `LAKE_COUNT` / `LAKE_RADIUS` / `CHANNEL_CHANCE` | 0 to 3 / 14 to 42 px / 0.45 |
| `location_catalog.gd` | `PROVINCE_COUNTS` / `MIN_PROVINCES` / `MAX_PROVINCES` | [12, 20, 28, 36] / 12 / 36 |
| `ally_faction.gd` | `COUNTS` / `DEFAULT_COUNT` | [0, 3] / 0 |
| `ally_faction.gd` | `START_MEN` / `MAX_MEN` / `RECRUIT_PER_TURN` / `RECRUIT_EXTRA_CHANCE` | 8 / 12 / 1 / 0.5 |
| `wounded_in_action.gd` | `CHANCE` / `STANDBY_MIN` / `STANDBY_MAX` | 0.25 / 1 / 6 |
| `layout_generator.gd` | `COAST_WAVE` / `COAST_NOISE` | 12 px / 8 px |
| `layout_generator.gd` | `CENTER_WATER_MARGIN` / `CENTER_EDGE_MARGIN` / `CENTER_CANDIDATES` | 16 px / 18 px / 64 |
| `layout_generator.gd` | `BORDER_WARP` / `BORDER_WARP_MIN` / `GENERATION_ATTEMPTS` | 7 px / 3 px / 12 |
| `faction_starts.gd` | `US_GPA_SIZE` / `WARLORD_SIZE` / `GPA_SIZE` | 5 to 8 / 4 to 6 / 3 to 5 |
| `spawn_zone.gd` | `SPAWN_COVER` / `ON_COVER` | 1.0 / 0.65 |

## Repository contents

- `patches/mod.patch`: unified diff for the edited base scripts.
- `mod/src/battle/suppression.gd`: new.
- `mod/src/battle/squad/ally_combat.gd`: new.
- `mod/src/battle/enemies/window_defense.gd`: new.
- `mod/src/battle/ai/ai_preserve.gd`: new.
- `mod/src/battle/ai/defense_spawn.gd`: new.
- `mod/src/campaign/rules/reserve_mods.gd`: new.
- `mod/src/battle/ai/battlefield_extras.gd`: new.
- `mod/src/battle/ai/reserve_artillery.gd`: new.
- `mod/src/battle/ai/civilian_morph.gd`: new.
- `mod/src/battle/enemies/field_advance.gd`: new.
- `mod/src/battle/enemies/moving_fire.gd`: new.
- `mod/src/battle/player/accuracy.gd`: new.
- `mod/src/battle/player/field_loot.gd`: new.
- `mod/src/campaign/maps/layout_generator.gd`: new.
- `mod/src/campaign/maps/location_catalog.gd`: new.
- `mod/src/campaign/maps/faction_starts.gd`: new.
- `mod/src/campaign/model/campaign_ally.gd`: new.
- `mod/src/campaign/rules/ally_faction.gd`: new.
- `mod/src/campaign/rules/wounded_in_action.gd`: new.
- `mod/src/render/province_overlay.gdshader`: updated so the overlay supports up to 40 provinces.

The patch edits these base scripts:

- `src/battle/ai/spawn_deployment.gd`
- `src/battle/battle.gd`
- `src/battle/escort/jungle_escort_battle.gd`
- `src/battle/enemies/cover.gd`
- `src/battle/enemies/soldier.gd`
- `src/battle/hud/damage_overlay.gd`
- `src/battle/player/player.gd`
- `src/battle/player/weapon.gd`
- `src/battle/props/spawn_zone.gd`
- `src/battle/weapons/blast.gd`
- `src/campaign/bridge/battle_brief.gd`
- `src/campaign/bridge/battle_result.gd`
- `src/campaign/bridge/briefing.gd`
- `src/campaign/bridge/war_report.gd`
- `src/campaign/maps/granovia.gd`
- `src/campaign/missions/side_missions.gd`
- `src/campaign/model/army.gd`
- `src/campaign/model/battle_order.gd`
- `src/campaign/model/campaign.gd`
- `src/campaign/model/man.gd`
- `src/campaign/model/province.gd`
- `src/campaign/model/roster.gd`
- `src/campaign/rules/aftermath.gd`
- `src/campaign/rules/morale.gd`
- `src/campaign/rules/squad_pick.gd`
- `src/campaign/rules/turn_runner.gd`
- `src/campaign/ui/campaign_map.gd`
- `src/campaign/ui/campaign_start.gd`
- `src/campaign/ui/map_view.gd`
- `src/campaign/ui/squad_screen.gd`
- `src/campaign/ui/strategy_art.gd`
- `src/coop/coop_codec.gd`
- `src/coop/coop_score.gd`
- `src/coop/coop_session.gd`
- `src/levels/tutorial/tutorial.gd`
- `src/menu/coop_screen.gd`
- `src/menu/score_screen.gd`

## How to use

1. Extract and decompile your own copy of Hamburger Hill 0.15.1 with GDRE Tools. The mod is built for the decompiled Godot 4.7.2 project from that version.
2. From the recovered project root, apply the patch:

   ```bash
   git apply /path/to/Hamburger-Hell/patches/mod.patch
   ```

   If `git apply` rejects due to line endings, use `patch -p1 < /path/to/Hamburger-Hell/patches/mod.patch`.
3. Copy the new files into the project, keeping their paths:

   ```bash
   cp -r /path/to/Hamburger-Hell/mod/src/* /path/to/recovered-project/src/
   ```
4. Open `project.godot` in Godot 4.7.2. Let the editor import once. Run or export the game.

The patch is a unified diff with paths relative to the recovered project root. Apply it only to matching 0.15.1 scripts.

## Status

- The mod was built and boot-tested with a local copy of the recovered project and Godot 4.7.2.
- Script parse checks, editor import, export build, and headless boot passed at each pass.
- Earlier suppression, ally, and window defender passes were played in a live battle by the author. The latest spawn cover, open-ground, moving fire, hit return-fire, suppression tuning, player shot deviation, generated maps and map choice, location catalog, faction starts, co-op seed and map options, saved layout snapshots, allied companies, co-op company control, wounded in action, company treasuries, settings popout, map drag panning, field pickups, and interior post movement still need more live testing.
- The latest passes have headless checks for map generation and validation at 12, 20, 28, and 36 provinces, original vs generated campaign start, larger MapView sizing, 0-to-3 company setup, real company rosters, company own-money turns leaving player money unchanged, auto-resolve and played orders, roster casualties, campaign save/load migration, co-op campaign packing, wounded-in-action rolls, standby, morale, support, newspaper dead counts, lost-battle deaths, the settings popout and company selector, map left-drag panning without province clicks, gun pickup, corpse ammo once, medic pickup, once-per-ally resupply, indoor guard movement in city and plantation maps, defense wave spawn distance, reserve-level extra rolls (stable on reload, and no Warlordz civilian morph or field traps), an assault mission with camp, patrol, traps, counterattack, artillery and civilian morph, a defense mission with extra waves and no leave countdown, near-miss enemy movement, campaign save/load of the version 2 settings (enemy size, hardcore aim, damage level 0 to 4, enemy accuracy), stable enemy extra rolls with all chance levels under 100%, full defense extra wave size, US starts with zero provinces across 15 generated maps while enemy home locations stay owned, and text fit checks for the ally panel, settings panel, and co-op lobby controls. The screens and pickups were not viewed live. The hardcore aim, enemy accuracy, and extra damage options were not played live.
- No live automated battle test is included in this repository.

## License

The Mod is source-available and all rights reserved. You may not use its code in public projects, or fork, continue, or publish modified versions, without prior written permission from Arkada64. See `LICENSE` for the full terms.

## Notes

- This is a fan mod and is not affiliated with the creators of Hamburger Hill.
- Base game code, art, sounds, and other assets belong to their owners.
- This repository intentionally shares only the mod patch, new scripts, documentation, and license. Do not upload the game files or a rebuilt game executable.
