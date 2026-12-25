# Island Survival

A native 3D survival game prototype built with **Godot 4** for Android.

## Current prototype
- Procedurally generated island terrain with collision
- Ocean, atmospheric fog, sunlight and a slow day/night cycle
- Procedurally scattered trees and rocks
- Third-person camera with first-person toggle
- Rigged human survivor model with idle, walk and run animation clips (downloaded during Android CI builds)
- Mobile touch movement, look, sprint and pickup controls
- Health, hunger, thirst and stamina values
- Collectible wood, stone, fiber, berries and coconuts
- Three manual local save slots and a 60-second autosave for player position, stats and inventory
- Beach and inland resource pickups for wood, stone, fiber, berries and coconuts
- Craftable campfires (4 wood + 3 stone) with animated flames and dynamic light
- Campfires restore health and stamina while hunger and thirst are above zero
- A three-wolf pack with patrol, chase, attack and death animations
- Craftable spear (3 wood + 2 fiber), melee attacks and a matching spear-thrust animation
- Defeated wolves drop meat that restores hunger
- Buildable wooden lean-to shelter (8 wood + 5 fiber), saved per slot
- Rest at a shelter to recover health and stamina and advance time to morning
- Death state with save-slot recovery
- Campfire locations are stored in manual save slots and autosaves
- Standing near a campfire restores health and stamina while hunger and thirst are above zero
- Collected resource pickups are recorded in a separate local world-state file and stay collected across reloads on the same installation

## Next milestones
- Install and test the exported Android APK on a real device
- Replace primitive vegetation and placeholder environment props with properly licensed environment assets
- Expand the character animation set with combat, climbing, swimming and interaction clips
- Add more wildlife and enemy types, stealth, ranged combat and gathering tools
- Expand crafting into more tools, upgrades and per-save-slot resource/world persistence
- Expand the island with story locations, abandoned facilities and dangerous regions
- Tune graphics and performance for supported Android devices

## Honest development status
This is an early gameplay prototype, not a finished or polished game. The island trees, rocks and resource pickups are still temporary procedural blockout assets. The player uses a licensed rigged human model in CI-built Android packages; editor copies without the downloaded asset retain a capsule fallback. Manual save slots currently store player position, camera direction, survival stats and inventory. Collected resource pickups persist globally on the device, rather than being stored separately in each save slot. A 43 MB Android debug APK has been successfully exported by GitHub Actions. It has not yet been installed and tested on a physical Android device.

## Engine
Godot 4.3, GDScript, Compatibility renderer.

## Asset credits
- "Base Bodies" (Average Man) by vinish.dev, https://vinish.dev/free-3d-models/, licensed under CC BY 4.0. The Android build workflow downloads the GLB into `assets/characters/survivor.glb` before importing the project.
- Animated Wolf by Mint, https://mint.gg/free-3d-models/wolf, CC0 1.0. The Android build workflow downloads the animated GLB into `assets/creatures/wolf.glb` before importing the project.
- Weapon Combat animation set by vinish.dev, https://vinish.dev/free-3d-models/animation-library, CC BY 4.0. The Sword Thrust clip is retargeted onto the survivor's matching 65-bone skeleton for spear attacks.
