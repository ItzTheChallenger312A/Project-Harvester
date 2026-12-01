# Weekly Scope Guard & Mechanic Audit - 2026-12-01

- **Window:** 19 days remaining before 2026-12-20 (Target RC: 2026-12-19)
- **Current State:** Planning/design phase complete (`GDD.md`, `BOSS_SPEC.md`, `ROADMAP.md`); engine scaffold not created yet.

## Mechanic Coverage Audit
- **Corebound Core + Fixes:** Designed (3 Hulls, 7 Weapons incl. Node, Techs, Smart Multi-Merge, Sandbox Dummy, Spawn Cap). Code: 0/5.
- **Slotbound Sub-Mechanics:** Designed (3x3 Gift-Slot, Drone Absorption, Imprints, Odds Cores, Judgment Wave). Code: 0/5.
- **Santa & Grinch Boss:** Designed 3 phases (Heavy Santa -> Grinch Wildcard -> Super Santa). Code: 0/3.

## Scope Risk & Guardrails
- **High Risk:** Implementing all 7 weapons, 14 techs, 4 full procedural zones, AND full Slotbound systems from scratch in 19 days will slip past Dec 20 if not tightly scoped.
- **Must-Keep for RC (Dec 19):**
  1. 3 distinct Hulls (*Crawler*, *Dasher*, *Tank*) + 4 core Weapons (*Turret*, *Mortar*, *Laser/Siphon*, *Node*) + 5 core Techs (*Hookshot*, *Spike*, *Overdrive*, *Leech*, *Drone*).
  2. Smart Multi-Merge + Sandbox Dummy + Enemy Spawn Cap.
  3. Compact 3x3 Gift-Slot (6 symbols, 2 Odds Cores, Drone Absorption) + 1 Judgment Wave.
  4. 3-phase Santa/Grinch Final Boss + playable 4-zone progression.
- **Cut / Defer if behind by Dec 10:**
  - Defer *Boss Rush* and *Cloud/Backup Save Export* if Milestone 2 slips.
  - Keep procedural sectors modular (reuse room chunks across Zones 2-3 with winter palette/enemy swaps).
  - Treat any Thatonefigoh 2026 Episode 5 additions as optional Phase 3 polish only if Milestone 3 starts on time (Dec 14).
