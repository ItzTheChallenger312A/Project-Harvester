# Project: Harvester - Game Design Document

**Hard Deadline:** Before **2026-12-20** (Target Release Candidate: **2026-12-19**)
**Core Inspiration:** Corebound (Overcurve v1.2.1.1) + Slotbound (Steam App 4459590 v1.0.4) + *Among Us vs. Santa 1-4* (Thatonefigoh)

---

## 1. High-Concept Pitch

A 2D side-scrolling modular action-shooter with winter/Christmas theming built in **Godot 4.7.2**:
- **From Corebound:** 4-Sector Zone progression (`S1->S4` with one-way Gate rules), **8 Rarities (`*1 Scrap` -> `*8 Gilded`) + Relic (`Core Filter`)**, modular robot assembly (**4 Hulls + 9 Weapons + 12 Techs + Aux Core Filter**), **Smart Multi-Merge** with `x4` same-key bonus & `Shard` top-up, **Level Boost (`*1` -> `*7 Magmatic`)** with diamond-lattice aura shaders, **Secret Enemies** (*Spectrum* & *Voltheart*), **Collector Drone** ground-loot retrieval, and **Sandbox Dummy** live DPS readout.
- **From Slotbound:** Switchable **3x3 Festive Gift-Slot Machine** (**Nudge Machine** `[1/2/3]` vs **Blast Machine** cascade), `JOKER` wildcards + Special Jester unit, **10 Slot Cores** + Milestone Core Draft, **Drone Squad** with Imprints, Traits, `1*->2*->3*` Promotion & Faction Synergies, **Padlock + `[A]` Absorption + Auto-Absorb Lowest**, **Fate Stones (`[Q]`)**, **Essence Shop (`[R]`)**, and **Judgment Waves**.
- **Final Boss (`BOSS_SPEC.md`):** Multi-phase **Heavy Santa (with 80% HP Token Stagger) -> Grinch Wildcard (slippery ice + Hijacked Turrets) -> Super Santa (Orbital Laser + Meteor Storm + Swarm)** showdown, unlocking **Boss Rush** and **Endless Winter**.

---

## 2. Implemented Systems Summary

- **Hulls (4):** *Sleigh-Crawler* (3W / 4T `*1` up to 16T `*8`), *Blizzard-Dasher* (2W / 3T, Dash + twin Snow Mortar burst), *Icebreaker-Tank* (3W / 6T), *Reindeer-Strider* (3W / 3T, top speed + momentum inertia).
- **Weapons (9):** `candy_turret`, `icicle_ranger`, `frost_amp` (4-target chain), `snow_mortar` (fires on Jump/Hookshot/Dash), `aurora_nova` (close-range beam), `ember_hearth` (Burn DoT), `starlight_siphon` (multi-copy CD compression), `surge_ornament` (expands `Candy Spike` into electric AoE), `festive_node` (`+2/+3` Tech slots).
- **Techs (12) & Relic:** `grapple_hook`, `overdrive_cell`, `hull_shred`, `sleigh_motor`, `coil_spring`, `leech_core`, `spike_bumper`, `collector_drone`, `shield_unit` (max 1), `magnifier`, `snow_propeller`, `detacher` (max 1) + `core_filter`.
- **4 Winter Zones (4 Sectors each):**
  1. **Frozen Scrapyard (`*1`):** *Scrap Box*, *Springling*, Boss *Dreadnought*, Secret *Spectrum*.
  2. **Frostbite Quarry (`*2-*3`):** *Icicle Sentry* (cap `<= 2`), *Flareling* (cap `<= 3`), Judgment Wave (S2), Boss *Orbital Core*, Secret *Voltheart*.
  3. **Kinetic Toy Workshop (`*4-*5`):** *Nutcracker Thumper*, Judgment Wave (S2), Boss *Stridelord Mech* (breakable leg HP stun).
  4. **North Pole Core (`*6-*7`):** *Pyroclast Sleigh*, Final Boss **Heavy Santa -> Grinch -> Super Santa**.
- **Audio, Juice, Accessibility & LAN Co-op:** 6-bus audio graph (`Master`, `MusicDuck`, `Music`, `SFX`, `Ambience`, `UI`), trauma camera shake + overlap-safe hit-stop, Reduce Flashing / High-Contrast Telegraphs / Reduced Shake toggles, Base64 save backup code, and ENet LAN Co-op (`--host` / `--join`).
