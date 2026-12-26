# INFINITY: WILD WORLD — Godot 4 development build

This is the native Godot project in the godot_project folder. The older browser prototype remains in the repository separately.

## Current first-stage foundation

- Landscape 3D third-person scene for the Ash Forest and Guardian Graveyard.
- Expanded 180×180 ash-forest ground, scattered ruins, dead trees, crypt entrance, watchtower and ritual monoliths.
- Rest shrine interaction (keyboard E / touch button), healing, save and enemy reset.
- SOFIAN movement, stamina, dodge, melee attacks, target lock and touch movement.
- Jumping, gravity, fall-damage calculation and knockback reactions.
- Four enemy archetypes with different health, speed and attack reach; Gravewarden with three rotating attack patterns and a second phase.
- Soul rewards, three hidden lore relics, persistent soul totals and a recoverable dropped-souls orb after death.
- Heavy attacks, timed parry with enemy stagger, three healing potions and a regenerating ember spell; keyboard and touch actions.
- More defined procedural SOFIAN silhouette with arms, legs, shoulder armor and a sword hilt; enemy silhouettes and emissive eyes vary by archetype.
- Procedural locomotion cycles, dodge lean and light/heavy sword swing motion for SOFIAN; idle/movement motion for enemies.
- Fixed the sword grip material reference to use its own local material.
- Twelve lightweight rigid-body props (crates/barrels) that can be pushed by weapon strikes.
- Touch buttons for attack, dodge, target lock and jump.

## Honest development status

This is still an early playable foundation, not a finished or visually polished game. Character and enemy visuals are primitive placeholders; there are no final rigged models, animation sets, final sound design, full inventory/loot progression or Android export yet. Godot is not installed in the authoring container. A GitHub Actions headless validation workflow is included; until it completes successfully, GDScript and runtime validation remain unconfirmed.

## Run locally

1. Install Godot 4.3 or newer.
2. Import this folder (godot_project/project.godot) in Godot.
3. Run the project main scene.

## Next first-stage priorities

1. Verify and fix the scene in Godot, then capture genuine gameplay screenshots.
2. Replace placeholder characters and enemies with properly rigged, licensed assets and animation state machines.
3. Finish the Gravewarden encounter, checkpoint/rest interaction, loot and save/load.
4. Improve mobile HUD scaling, camera lock-on and performance presets.
5. Package and test an Android build before calling the first stage complete.

Only the Ash Forest and Guardian Graveyard are in scope until this first stage is finished.
