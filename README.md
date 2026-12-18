# Hamburger Hell

**Hamburger Hell** is a gameplay and AI mod for **Hamburger Hill 0.15.1**. It keeps the base game rules and art, and changes how firefights work: suppression, cover, flanking, grenades, smoke, squad allies, fixed defenders, large spawns, AI movement, and player shot deviation. It also has bigger generated campaign maps with selectable province counts, allied task forces with their own turns, and a co-op ally slot.

This repository holds only the mod files and patch. It does not contain the game, game assets, extracted resources, or a rebuilt game executable. You need your own copy of Hamburger Hill 0.15.1.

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

### 4. Fixed window defenders leave under pressure

Enemies on fixed posts (windows, balconies, rooms, and roofed guard posts) now react:

- A landed hit or 0.50 suppression or more makes them leave the post and look for cover within 8 m.
- If no cover is found, they keep the post and try again after 1 s.
- They hold the new cover and do not return to the old window.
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

New campaigns can use the original map or a generated map. On the single-player New Campaign screen, MAP switches between ORIGINAL and GENERATED, and PROVINCES picks 12, 20, 28, or 36 when the map is generated. The same choices are in the co-op lobby and are set by the host.

- The same campaign seed and province count always make the same map. Generated ids are `seed-<number>` for 12 provinces and `seed-<number>-<count>` for larger maps.
- Generated map size grows with the province count around the base 440x328 size. The campaign map sits in a scroll container, so larger maps scroll with the mouse wheel or scrollbar and keep click, hover, and gamepad targeting aligned.
- Sea is always at the bottom edge. One or both sides and the top may also be sea. Large inlets, headlands, bays, inland lakes, and narrow channels make the coast more varied than a single land blob.
- Province borders are wavy Voronoi cells around spread-out centers. Neighbors come from shared mask borders; coast flags come from provinces that touch water.
- The painting adds noise terrain, ridges and rock, forests, fields, shore sand, road lines, and river lines, not flat region colors.
- The first 12 province ids stay the base Granovia places so story openings still work. Larger maps add locations from `location_catalog.gd`, with 50 Vietnam-inspired names such as Hue Citadel, Khe Sanh, Cu Chi, Bien Hoa, Pleiku, and Da Nang. Each has a region and an optional faction home.
- Faction starts use those homes where they fit, so new places can begin under US, GPA, or Warlord control instead of being neutral.
- Generated layouts must pass `WorldMap.validate()`. Bad graphs retry with another attempt.
- Layout data and images are cached in `user://campaign_layouts/`. New campaigns copy their layout, mask, and painting into a `saved-<seed>_<settings>/` snapshot and save that snapshot id. Loading reads the snapshot, so later generator tuning does not change the map or art of an existing save.
- Older generated saves with a `seed-<number>` id load from an older cached folder if the settings key changed, then pin to a snapshot. Old fixed layout files still load by id for old saves.
- Set `ENABLED = false` in `layout_generator.gd` to make new campaigns use the original map again.

### 9. Faction starting territories

Each player faction gets its own start, and the exact provinces vary by seed:

- US player: US starts with no ground. GPA and Warlord split the map; GPA gets 5 to 8 provinces.
- Warlord player: Warlord grows from Dhal Stronghold and Smugglers' Cove and gets 4 to 6 provinces. GPA keeps Hill 712 and The Estate for the opening missions.
- GPA player: GPA gets 3 to 5 provinces from a seeded anchor. US keeps Port Alrin; Warlord keeps Alrin Docks and Dhal Stronghold, so GPA opening targets stay enemy-held.
- Territories grow from seeded anchors by neighboring provinces, so starts stay mostly connected.
- Set `ENABLED = false` in `faction_starts.gd` to use the old fixed start flips.

### 10. Co-op host campaign seed and map options

- The host picks the campaign seed once and shares it in the room rules message.
- Guests store the host seed. A guest that starts a campaign uses that seed instead of rolling a new random seed.
- If no host seed is known, a guest refuses to start a random campaign.
- The host also shares ORIGINAL/GENERATED map choice and the province count. Guests use the host's choices instead of their own.
- Reconnect and host resync send the seed and map options again. Leaving a room clears them.

### 11. Allied task forces on the campaign map

Each campaign gets 1 to 4 allied task forces on the player's side, scaled by map size. They are separate from the three major factions and have their own names, strength, target, and result.

- Each ally gets a turn after the player ends the turn and before enemy factions react.
- On its turn, an ally recruits a few men, picks an enemy province next to the player's ground, and attacks it. A win gives the province to the player; a loss weakens the ally.
- The player can select an ally in the panel at the bottom of the map and press SUPPORT ALLY. One supported ally gets a 35% attack bonus that turn.
- Ally targets show a sword mark on the map. Old saves without allies get them on load.
- The ally panel sits mostly over the bottom sea so it does not cover province centers.
- Set `ENABLED = false` in `ally_faction.gd` to turn allied task forces off.

### 12. Co-op guest ally slot and full control

- In a co-op campaign, a guest can open the ally panel and press TAKE COMMAND on an unclaimed ally. The host accepts the claim and shares it in the room rules.
- An ally can have only one guest owner. The owner cannot claim a second ally.
- A guest-owned ally is fully commanded by that guest. CHANGE ORDER cycles through legal enemy provinces and HOLD. The ally only attacks the ordered target on its turn and has no automatic target. After an attack the order clears so the guest picks the next one.
- The owner's order is sent to the host as an ally order message. The host checks that the sender owns that ally and that the target is a legal enemy province next to player ground (or a coastal province if the player holds no ground).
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

## Tuning

Most tuning is in small files with named constants:

| File | What it controls |
| --- | --- |
| `src/battle/suppression.gd` | Pressure amounts, decay, spread gain, direct spread cone, AI thresholds. |
| `src/battle/squad/ally_combat.gd` | Ally cover distance, cover retry, stance distances, leash. |
| `src/battle/enemies/window_defense.gd` | Fixed-post leave threshold, cover radius, retry time. |
| `src/battle/enemies/field_advance.gd` | Open-ground cover chance, cover hold time, leave chance, Deathmatch bounding. |
| `src/battle/enemies/moving_fire.gd` | Moving spread, close-range distance, shot interval, hit return-fire timing, sprite show time. |
| `src/battle/player/accuracy.gd` | Player base deviation, stance, movement, missing health, and rate-of-fire spread. |
| `src/campaign/maps/layout_generator.gd` | Generated map shape, sea sides, inlets, lakes, channels, center spacing, border warp, painting style, and snapshot pinning. |
| `src/campaign/maps/location_catalog.gd` | Extra Vietnam-inspired locations, region and faction home, and selectable province counts. |
| `src/campaign/maps/faction_starts.gd` | Seeded starting ownership by player faction, fixed start provinces, faction homes, and start size ranges. |
| `src/campaign/rules/ally_faction.gd` | Ally count, recruitment, attack margin, support bonus, guest target orders, and target picking. |
| `src/campaign/rules/wounded_in_action.gd` | Wounded roll chance, eligible death causes, standby mission range, and standby countdown. |
| `src/battle/props/spawn_zone.gd` | `SPAWN_COVER` (how many men get cover posts) and `ON_COVER` (how many hold posts). |

Each feature has an `ENABLED` switch where it has its own tuning file. Set it to `false` to turn that feature off.

Main modified constants:

| Where | Constant | Value |
| --- | --- | --- |
| `suppression.gd` | `DECAY_PER_SECOND` | 0.16 |
| `suppression.gd` | `SPREAD_GAIN` / `BLOOM_DEGREES` | 2.0 (max 3.0x) / 2.0 deg |
| `suppression.gd` | `BULLET_REACH` / `BULLET_PRESSURE` | 3.0 m / 0.22 |
| `suppression.gd` | `BLAST_PRESSURE` / `BLAST_REACH` / `HIT_PRESSURE` | 0.85 / 5.0 m / 0.5 |
| `suppression.gd` | `TAKE_COVER` / `PINNED` / `SMOKE_LEVEL` / `FLANK_SHARE_BONUS` | 0.38 / 0.60 / 0.42 / 0.25 |
| `ally_combat.gd` | `COVER_FROM_PLAYER` / `COVER_RETRY` / `LEASH` | 14.0 m / 3.5 s / 18.0 m |
| `ally_combat.gd` | `KNEEL_RANGE` / `STAND_RANGE` | 10.0 m / 6.0 m |
| `window_defense.gd` | `LEAVE_SUPPRESSION` / `COVER_RADIUS` / `COVER_RETRY` | 0.5 / 8.0 m / 1.0 s |
| `field_advance.gd` | `OPEN_COVER_CHANCE` | 0.6 |
| `field_advance.gd` | `ADVANCE_FROM_COVER_CHANCE` / `COVER_HOLD` | 0.3 / 2.0 to 4.0 s |
| `field_advance.gd` | `COVER_AIM_EXTRA` / `DEATHMATCH_BOUND` / `BOUND_CHANCE` | 0.8 s / true / 0.7 |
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
| `ally_faction.gd` | `PER_PROVINCES` / `MIN_ALLIES` / `MAX_ALLIES` | 9.0 / 1 / 4 |
| `ally_faction.gd` | `RECRUIT_PER_TURN` / `ATTACK_MARGIN` / `SUPPORT_BONUS` | 5 / 1.35 / 0.35 |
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
- `mod/src/battle/enemies/field_advance.gd`: new.
- `mod/src/battle/enemies/moving_fire.gd`: new.
- `mod/src/battle/player/accuracy.gd`: new.
- `mod/src/campaign/maps/layout_generator.gd`: new.
- `mod/src/campaign/maps/location_catalog.gd`: new.
- `mod/src/campaign/maps/faction_starts.gd`: new.
- `mod/src/campaign/model/campaign_ally.gd`: new.
- `mod/src/campaign/rules/ally_faction.gd`: new.
- `mod/src/campaign/rules/wounded_in_action.gd`: new.
- `mod/src/render/province_overlay.gdshader`: updated so the overlay supports up to 40 provinces.

The patch edits these base scripts:

- `src/battle/battle.gd`
- `src/battle/enemies/soldier.gd`
- `src/battle/hud/damage_overlay.gd`
- `src/battle/player/player.gd`
- `src/battle/player/weapon.gd`
- `src/battle/props/spawn_zone.gd`
- `src/battle/weapons/blast.gd`
- `src/campaign/bridge/battle_result.gd`
- `src/campaign/bridge/war_report.gd`
- `src/campaign/maps/granovia.gd`
- `src/campaign/missions/side_missions.gd`
- `src/campaign/model/army.gd`
- `src/campaign/model/campaign.gd`
- `src/campaign/model/man.gd`
- `src/campaign/model/province.gd`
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
- Earlier suppression, ally, and window defender passes were played in a live battle by the author. The latest spawn cover, open-ground, moving fire, hit return-fire, suppression tuning, player shot deviation, generated maps and map choice, location catalog, faction starts, co-op seed and map options, saved layout snapshots, ally task forces, co-op ally full control, and wounded in action still need more live testing.
- The latest passes have headless checks for map generation and validation at 12, 20, 28, and 36 provinces, original vs generated campaign start, larger MapView sizing, ally turns, campaign save/load with allies, co-op campaign packing, and wounded-in-action rolls, standby, morale, support, newspaper dead counts, and lost-battle deaths. The screens were not viewed live.
- No live automated battle test is included in this repository.

## Notes

- This is a fan mod and is not affiliated with the creators of Hamburger Hill.
- Base game code, art, sounds, and other assets belong to their owners.
- This repository intentionally shares only the mod patch and new scripts. Do not upload the game files or a rebuilt game executable.
