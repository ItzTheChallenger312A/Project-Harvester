# Corebound: Frostcore (Christmas Side-Quest GDD)

**Hard Deadline:** Before **2026-12-20** (Target Release Candidate: **2026-12-19**)
**Core Inspiration:** Corebound (Overcurve) + Slotbound (Steam App 4459590) + *Among Us vs. Santa 1-4* (Thatonefigoh)

---

## 1. High-Concept Pitch

A 2D side-scrolling modular action-shooter with winter/Christmas theming:
- **From Corebound:** Short procedural Sector runs, modular robot assembly (**Hull + Weapons + Tech + Aux Relic**), progressive **Fusing** (*1 to *7), **Boost** difficulty scaling, and **85%+ offline single-player loop**.
- **From Corebound Improvement Analysis:** Built-in **Smart Multi-Merge** (one-click target-tier upgrade), **Effective Stats + Sandbox Dummy** in Loadout, **Enemy Spawn Caps** (preventing unfair flyer/CC stacks), and **Hull-specific synergies**.
- **From Slotbound (Sub-Mechanics):** Between Sectors, players spin a **3x3 Festive Gift-Slot Machine** to summon/upgrade combat Drones & Turret Mods, **absorb** duplicate/weaker drones to scale stats, roll **Imprints** (random winter traits) and **Odds-Manipulating Cores**, and survive timed **Judgment Waves**.
- **Final Boss (Thatonefigoh Inspiration):** Multi-phase arcade-style **Heavy Santa -> Grinch Wildcard -> Super Santa** showdown.

---

## 2. Core Gameplay Loop

1. **Enter Winter Sector:** Traverse a procedurally generated winter sector, fight rogue holiday machines and naughty Amogus-style raiders.
2. **Collect Parts & Presents:** Enemies drop Parts directly on the ground (auto-collected at end if at least 1 Collector Drone is equipped) + end-of-sector Gift Crates.
3. **3x3 Gift-Slot Phase (Slotbound Sub-Mechanic):** Spend Holiday Tokens earned in the Sector to spin a 3x3 slot grid:
   - Matching rows/columns/diagonals summon Festive Drones, Turret Overlays, or Imprint Shards.
   - **Absorption:** Feed extra summoned drones/turrets into your active unit/loadout to scale HP/DPS permanently for the run.
   - **Cores:** Equip up to 2 Run Cores that bend slot odds (e.g., *Loaded Dice Core* guarantees 1 Tech column; *Frostbite Core* converts absorbed units into Chill stacks).
4. **Loadout & Smart Multi-Merge:**
   - **Hulls (3 launch hulls):**
     - *Sleigh-Crawler* (Balanced, 3 Weapon slots, 4 Tech slots)
     - *Blizzard-Dasher* (High speed + Dash; fires 2 Mortar/Snowball shells per Dash; 2 Weapon slots, 3 Tech slots)
     - *Icebreaker-Tank* (High HP, 3 Weapon slots, 6 Tech slots; built for Node + Drone/Spike synergy)
   - **Weapons:** Candy Turret, Icicle Ranger, Snow-Mortar, Starlight Laser (Siphon-style 12s burst), Frost-Amp, Ember-Hearth, **Node** (converts 1 Weapon slot into +2/+3 Tech slots).
   - **Techs:** Grapple-Hookshot (double/triple jump), Snow-Propeller, Spring, Spike-Bumper, Overdrive Cell (fire rate / dash CD), Leech Core (on-kill heal), Drone, Magnifier (+loot).
   - **Smart Multi-Merge:** Pick any part + target star tier; auto-consumes unlocked excess parts in one click (respecting Loadout locks).
   - **Sandbox Dummy:** Toggleable test dummy inside the Loadout/Workshop screen showing live Effective DPS, EHP, Move Speed, and Loot %.
5. **Judgment Waves & Final Boss:**
   - Every 2 Sectors ends with a high-intensity **Judgment Wave** (timed survival + mini-boss).
   - Sector 4 culminates in the **North Pole Core** Boss Fight.

---

## 3. Winter Zones (4 Tightly Scoped Zones for 19-Day Sprint)

1. **Frozen Scrapyard (*1):** Snowy junkyard, introduces basic crawlers, turrets, and first Gift-Slot tutorial.
2. **Frostbite Quarry (*2-*3):** Ice cliffs, Sniper Sentries (with Spawn Cap <= 2), Flyer Drones, unlocks *Dasher* & *Imprints*.
3. **Kinetic Toy Workshop (*4-*5):** Conveyor belts, Nutcracker mechs, *Judgment Wave* ambush, unlocks *Node* & *Tank*.
4. **North Pole Core (*6-*7):** Final gauntlet + **Super Santa & Grinch** multi-phase boss fight. Unlocks **Boss Rush** after first clear.
