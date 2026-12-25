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

## Next milestones
- Validate the first Android install build on a real device
- Replace the temporary capsule player and primitive vegetation with properly licensed character/environment assets
- Add proper character rigging and animation
- Add wildlife, threats, combat, stealth and gathering tools
- Add crafting, shelter building and persistent world-object state
- Expand the island with story locations, abandoned facilities and dangerous regions
- Tune graphics and performance for supported Android devices

## Honest development status
This is an early gameplay prototype, not a finished or polished game. The player capsule, trees, rocks and resource pickups are temporary procedural blockout assets. Save slots currently store player position, survival stats and inventory; collected-world-object persistence is not implemented yet. Android export is being tested through GitHub Actions.

## Engine
Godot 4.x, GDScript, Compatibility renderer.
