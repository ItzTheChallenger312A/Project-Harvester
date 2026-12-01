# Project: Harvester

A 2D side-scrolling modular action-shooter built in **Godot 4.7.2** with a winter and Christmas theme. Designed as a focused 19-day side-quest targeting a playable release candidate before **December 20, 2026**.

## Inspirations & Core Pillars

- **Corebound (Overcurve):** Modular robot assembly (**Hull + Weapons + Tech**), progressive part fusion (`*1` to `*7`), and quality-of-life improvements from community feedback:
  - **Smart Multi-Merge:** Upgrade a target part in one click using unlocked spare parts (`x4` fuse bonus for matching parts, respecting equipped locks).
  - **Live Effective Stats & Sandbox Dummy:** Real-time DPS/HP calculation in the workshop and a 3-second rolling DPS target dummy in the arena.
  - **Hull-Weapon Synergies:** Distinct frames such as `Sleigh-Crawler`, `Blizzard-Dasher` (fires twin *Snow Mortar* shells on Dash), `Icebreaker-Tank`, and `Festive Node` (converts a weapon slot into +2 Tech slots).
- **Slotbound (Steam App 4459590):**
  - **3x3 Festive Gift-Slot Machine:** Spend Holiday Tokens to spin for line matches, summon drones/parts, roll **Imprints**, and manipulate odds with Run Cores (`loaded_dice`, `frostbite`).
  - **Drone Absorption:** Feed extra drone rolls into permanent run fire-rate scaling (`absorbed_drone_bonus`).
- **Final Boss (Thatonefigoh - *Among Us vs. Santa 1-4*):**
  - Planned 3-phase arcade showdown: **Heavy Santa** -> **Grinch Wildcard Interruption** -> **Super Santa** (see [BOSS_SPEC.md](BOSS_SPEC.md)).

## Current Playable Prototype (Milestone 1)

Implemented and verified:
- 2D winter platformer arena (`scenes/main.tscn`) with falling gravity, ice platforms, and `SandboxDummy` live DPS readout.
- Modular `GameState` autoload (`scripts/autoload/game_state.gd`) with 3 Hulls, 4 Weapon definitions, and 5 Tech definitions.
- `FuseSystem.smart_multi_merge` (`scripts/systems/fuse_system.gd`).
- `SlotMachineSystem.spin` 3x3 slot grid (`scripts/systems/slot_machine.gd`).
- In-game `WorkshopHUD` (`scripts/ui/workshop_hud.gd`) to swap hulls, toggle weapons, test Smart Multi-Merge, and spin the 3x3 Gift-Slot.

In progress / upcoming (see [ROADMAP.md](ROADMAP.md)):
- Zone 1 procedural sectors, winter enemies with Spawn Caps, ground loot drops, and Collector Drone pickup.
- Zone 2-3, Judgment Waves, and the 3-phase Santa & Grinch Final Boss.

## Controls

| Action | Keys / Input |
| :--- | :--- |
| Move | `A` / `D` or `Left` / `Right` |
| Jump / Grapple Double-Jump | `W` / `Space` / `Up` |
| Dash (*Blizzard-Dasher*) | `Shift` / `K` |
| Shoot (aims toward cursor on click) | `Left Click` / `J` |
| Toggle Workshop & 3x3 Gift-Slot | `E` / `Tab` or top-right button |

## Project Structure

```text
Project-Harvester/
|-- project.godot
|-- scenes/
|   |-- main.tscn
|   |-- player.tscn
|   |-- projectile.tscn
|   `-- sandbox_dummy.tscn
|-- scripts/
|   |-- autoload/game_state.gd
|   |-- actors/player.gd
|   |-- actors/projectile.gd
|   |-- actors/sandbox_dummy.gd
|   |-- systems/fuse_system.gd
|   |-- systems/slot_machine.gd
|   `-- ui/workshop_hud.gd
|-- tests/
|   `-- test_runner.gd
|-- GDD.md
|-- BOSS_SPEC.md
|-- ROADMAP.md
|-- DAILY_STATUS.md
`-- WEEKLY_CUTLIST.md
```

## Running & Headless Verification

Requirements: **Godot 4.7.2** (`godot` on `PATH`).

Open in Godot Editor or run directly:

```powershell
godot --path .
```

Run headless import and automated test suite:

```powershell
godot --headless --path . --import
godot --headless --path . --script res://tests/test_runner.gd
```
