# Project: Harvester

A 2D side-scrolling modular action-shooter built in **Godot 4.7.2** with a winter and Christmas theme, combining **Corebound** modular robot assembly and **Slotbound** 3x3 slot-machine squad tactics with a 3-phase **Santa & Grinch** final boss.

## Controls

| Action | Keys / Input |
| :--- | :--- |
| Move | `A` / `D` or `Left` / `Right` |
| Jump / Grapple Double-Jump / Propeller Glide (hold) | `W` / `Space` / `Up` |
| Dash (*Blizzard-Dasher*) | `Shift` / `K` |
| Shoot (aims toward cursor on click) | `Left Click` / `J` |
| Toggle Workshop & 3x3 Gift-Slot | `E` / `Tab` |
| Nudge Slot Columns 1 / 2 / 3 | `1` / `2` / `3` |
| Toggle Drone Absorb Mode | `A` (in Squad tab) |
| Crack Fate Stone | `Q` |
| Reroll Essence Shop | `R` (in Shop tab) |
| Zone Map & Level Boost | `M` |
| Settings, Save Backup & LAN Co-op | `Esc` |
| Toggle Fullscreen | `F11` |

## Running, Co-op & Headless Verification

Requirements: **Godot 4.7.2** (`godot` on `PATH`) and Python 3.10+ (`Pillow`).

```powershell
# Run the game
godot --path .

# Host or join LAN Co-op via CLI
godot --path . -- --host
godot --path . -- --join 127.0.0.1

# Headless import & automated test suite
godot --headless --path . --import
godot --headless --path . --script res://tests/test_runner.gd
```
