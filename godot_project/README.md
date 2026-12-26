# INFINITY: WILD WORLD — Godot 4 development build

This is the native Godot project in the godot_project folder. The older browser prototype remains in the repository separately.

## Current first-stage foundation

- Landscape 3D third-person scene for the Ash Forest and Guardian Graveyard, with full-area ground collision and invisible boundary walls to prevent falling out of the playable region.
- Expanded 180×180 ash-forest ground, scattered ruins, dead trees, crypt entrance, watchtower and ritual monoliths.
- Rest shrine interaction (keyboard E / touch button), full health/stamina/mana recovery, two-potion refill (up to five), save and enemy reset.
- Three persistent sword upgrade tiers purchased with souls at the shrine; each tier improves melee damage and visibly refines the blade.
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

This is still an early playable foundation, not a finished or visually polished game. Character and enemy visuals are primitive placeholders; there are no final rigged models, animation sets, final sound design, full equipment inventory and weapon/armor progression or Android export yet. Godot is not installed in the authoring container. GitHub Actions now checks Godot import and runtime logs for script/resource errors and fails when those are found. Headless validation still does not replace visual gameplay testing or an Android device performance test.

## Android build

An Android export preset targets ARM64 devices (Android 6.0+ minimum, API 34 target) and keeps the game offline. The Android Debug APK workflow builds an installable debug package and publishes it as a GitHub Actions artifact when the export environment is available. This is a debug build, not a Play Store release; it still requires device installation and real gameplay/performance testing.

## Run locally

1. Install Godot 4.3 or newer.
2. Import this folder (godot_project/project.godot) in Godot.
3. Run the project main scene.

## Next first-stage priorities

1. Verify and fix the scene in Godot, then capture genuine gameplay screenshots.
2. Replace placeholder characters and enemies with properly rigged, licensed assets and animation state machines.
3. Replace procedural placeholder art with licensed rigged character/environment assets and finish loot/inventory progression.
4. Improve mobile HUD scaling, camera lock-on and performance presets.
5. Package and test an Android build before calling the first stage complete.

Only the Ash Forest and Guardian Graveyard are in scope until this first stage is finished.
