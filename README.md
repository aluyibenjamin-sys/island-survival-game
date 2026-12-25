# Island Survival

A native 3D survival game prototype built with **Godot 4** for Android.

## Current prototype
- Procedurally generated island terrain with collision
- Ocean, atmospheric fog, sunlight and a slow day/night cycle
- Procedurally scattered trees and rocks
- Third-person camera with first-person toggle
- Mobile touch movement, look, sprint and pickup controls
- Health, hunger, thirst and stamina values
- Collectible wood, stone, fiber, berries and coconuts
- Three manual local save slots and a 60-second autosave for player position, stats and inventory
- Collected beach pickups are recorded in a separate local world-state file and stay collected across reloads on the same installation

## Next milestones
- Produce and test a working Android install build on a real device
- Replace the temporary capsule player and primitive vegetation with properly licensed character/environment assets
- Add proper character rigging and animation
- Add wildlife, threats, combat, stealth and gathering tools
- Add crafting, shelter building and per-save-slot world persistence
- Expand the island with story locations, abandoned facilities and dangerous regions
- Tune graphics and performance for supported Android devices

## Honest development status
This is an early gameplay prototype, not a finished or polished game. The player capsule, trees, rocks and resource pickups are temporary procedural blockout assets. Manual save slots currently store player position, camera direction, survival stats and inventory. Collected beach pickups persist globally on the device, rather than being stored separately in each save slot. Android export is being validated through GitHub Actions; a successful APK has not yet been confirmed.

## Engine
Godot 4.3, GDScript, Compatibility renderer.
