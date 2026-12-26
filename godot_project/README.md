# INFINITY: WILD WORLD — Godot 4 development build

This is the native Godot project in the godot_project folder. The older browser prototype remains in the repository separately.

## Current first-stage foundation

- Fixed landscape-only Android orientation (Godot SCREEN_LANDSCAPE, not sensor/auto-rotate) with a 1280×720 viewport; portrait rotation is disabled. Third-person Ash Forest and Guardian Graveyard scene with full-area ground collision and invisible boundary walls.
- Expanded 180×180 ash-forest ground, scattered ruins, dead trees, crypt entrance, watchtower and ritual monoliths.
- Rest shrine interaction (keyboard E / touch button), full health/stamina/mana recovery, two-potion refill (up to five), save and enemy reset.
- Three persistent sword upgrade tiers and three armor upgrade tiers purchased with souls at the shrine; sword tiers improve melee damage while armor tiers reduce incoming damage. Both equipment appearances restore correctly after loading a save.
- A pausable inventory overlay (keyboard I / touch button) showing souls, lost souls, potions, collected supplies, lore memories and equipment levels.
- A sealed first-stage exit gate with two animated doors that swing open only after defeating the Gravewarden; boss defeat and stage completion persist across reloads, and the defeated boss does not respawn when resting or dying.
- Enemy defeat reactions now include a short visual collapse animation, safely cancelled when the encounter resets.
- Gravewarden encounter now has a readable frontal sweep, a wide radial ground slam and a forward charge, with a distinct second phase.
- SOFIAN movement, stamina, dodge, melee attacks, target lock and touch movement.
- Jumping, gravity, fall-damage calculation and knockback reactions.
- Four enemy archetypes with different health, speed and attack reach; Gravewarden with three rotating attack patterns and a second phase.
- Soul rewards, three hidden lore relics with persistent one-time collection, three persistent collectible supplies (healing herb, ember shard and soul cache), saved pickup state and a recoverable dropped-souls orb after death.
- Visible target-lock marker attached to the selected enemy and compact two-row touch controls with a responsive center-aligned boss HUD.
- Heavy attacks, timed parry with enemy stagger, three healing potions and a regenerating ember spell; keyboard and touch actions.
- More defined procedural SOFIAN silhouette with chest plate, waist guard, boots, arms, legs, shoulder armor and sword; enemies now have separate heads, arms, shoulder plates, legs and weapons with archetype-specific materials.
- Low-density drifting ash particles and colored point lights at the rest shrine and forgotten crypt; HUD tracks the three persistent lore memories.
- Procedural locomotion cycles, dodge lean and light/heavy sword swing motion for SOFIAN; idle/movement motion for enemies.
- Fixed the sword grip material reference to use its own local material.
- Twelve lightweight rigid-body props (crates/barrels) that can be pushed by weapon strikes.
- Touch buttons for movement, attack, heavy attack, dodge, target lock, jump, parry, potion, spell and rest interaction.
- HUD health, stamina and mana bars; boss bar/title appears on approach and identifies the second phase.

## Honest development status

This is still an early playable foundation, not a finished or visually polished game. Character and enemy visuals are procedural models rather than final rigged assets; skeletal animation sets, final sound design and a full equipment/armor inventory remain unfinished. Godot is not installed in the authoring container. GitHub Actions checks Godot import and runtime logs for script/resource errors and fails when those are found. The ARM64 debug APK export now succeeds, but headless validation does not replace visual gameplay testing or an Android device performance test.

## Display orientation

The Android app is locked to landscape using `display/window/handheld/orientation=0` (`SCREEN_LANDSCAPE`). This is a fixed orientation, not a sensor-based orientation, so rotating the phone will not switch the game to portrait.

## Android build

An Android ARM64 debug export preset is configured and the GitHub Actions pipeline now successfully builds an installable debug APK artifact. The APK is debug-signed and keeps the game offline. It is not a Play Store release and has not yet been installed or tested on a physical Android device.

## Run locally

1. Install Godot 4.3 or newer.
2. Import this folder (godot_project/project.godot) in Godot.
3. Run the project main scene.

## Next first-stage priorities

1. Install and test the Android debug APK on a physical phone; tune controls, camera and performance from real gameplay.
2. Replace procedural characters and enemies with properly rigged, licensed assets and animation state machines.
3. Finish equipment/armor inventory, loot progression, sound design and stage polish.
4. Capture genuine gameplay screenshots after visual testing in Godot.
5. Rebuild and verify the final Android package before calling the first stage complete.

Only the Ash Forest and Guardian Graveyard are in scope until this first stage is finished.
