# MobCreator

MobCreator is a Godot 4 editor addon for creating AI-controlled 2D mobs from a form or a JSON spec. It generates a mob scene, script, stats resource, behavior tree, and optional animation resources, then updates `res://mobs/mobs_db.json`.

This is the standalone public edition. It is not a fork of any game project and does not include game-specific content.

## Requirements

- Godot **4.7.2** (the version used for clean-project verification; earlier versions are not claimed as tested).
- [Beehave](https://godotengine.org/asset-library/asset/1913) **2.9.2** — behavior trees. Keep the addon at `res://addons/beehave/`.
- [Godot State Charts](https://godotengine.org/asset-library/asset/1349) **0.22.5** — lifecycle state charts. Keep the addon at `res://addons/godot_state_charts/`.

Install MobCreator by copying `addons/mobcreator/` into your project's `res://addons/` folder, then enable **MobCreator** in **Project > Project Settings > Plugins**. Enabling the plugin registers the `PlayerInitializer` autoload and creates the `mobs/` output directory. Disabling it removes the autoload.

The plugin checks for Beehave and Godot State Charts when enabled and prints a warning if either is missing. Both dependencies are external and are not bundled in this release.

## Authoring in the editor

Open the **MobCreator** main screen tab:

- **Create Mob** — set identity, stats, movement and combat presets, animation mode, collision layers, and optional projectile visuals. Click **Create Mob** to generate `res://mobs/<Mob Name>/`.
- **Base Stats** — reference panel for the available stat fields and presets.
- **Create NPC** — this edition has no NPC authoring. The tab shows a static **Feature in development.** notice and links to support the project; it does not create NPC scenes or resources.

Generated mobs support:

- **Movement presets:** Patrol, Sentry, Charge, Strafe, Flee.
- **Combat presets:** Melee Rushdown, Ranged Kiter, Burst and Retreat, Berserker, Pack Signal, Turret.
- **Animation backends:** AnimationTree (with the included self-contained state-machine template), AnimatedSprite2D, and layered parts via `MobRig`.
- **Universal lifecycle:** Alive, Stunned, and terminal Death state-chart states.
- **Melee combat:** two-step melee combo with windup, active hitbox window, recovery, cancellation, and timer fallback when an animation has no attack-window method tracks.
- **Ranged combat:** `MobProjectileProfile` support with bundled fallback projectile spawning and optional custom projectile sprite strips.
- **Stats metadata:** `StatsData` stores authored `max_health`, `defence`, `attack`, `dexterity`, `max_mana`, `mana_regeneration`, and `xp_drop` values. Ordinary `stats.defence` metadata is preserved; generated mobs have no defense-archetype option.

Regenerating an existing mob replaces its generated outputs and updates the matching `mobs_db.json` entry while preserving unrelated files in the mob folder. Failed generation rolls back its written files.

## Scripted CLI

A JSON mob spec can drive the same Create Mob path headlessly:

```bash
godot --headless --editor --path . \
  --script res://addons/mobcreator/tools/create_mob_from_json.gd \
  -- --spec=res://addons/mobcreator/tools/example_mob_spec.json
```

The CLI prints `MOBCREATOR_CREATE_FROM_JSON_PASS` and exits 0 on success, or prints `MOBCREATOR_CREATE_FROM_JSON_FAIL` and exits 1 on rejection or generation failure. The accepted spec shape is shown by `tools/example_mob_spec.json`. The public edition accepts only mob authoring: specs with a non-`mob` `kind`, NPC payload fields (`npc`, `npc_payload`, `narrative_npc`), or any `defense_archetype` value (including `"none"`) are rejected before any widget mutation or output write.

## Public edition limitations

- No NPC authoring, NPC resources, or NPC generation paths.
- No combat-alert telegraph node, telegraph resources, or telegraph toggle; generated mobs simply have no `combat_alerts` node.
- No `defense_archetype` preset injection or authoring UI.
- No membership checks, telemetry, or payment integration; opening the Create NPC tab performs no network activity.
- Layered animation and experimental animation-queue inputs are generator features; review generated scenes before shipping them.

## Output layout

Generated mobs are written to `res://mobs/<Mob Name>/` with the scene, script, optional animation resources, and any saved behavior scene. Authored `StatsData` resources are written under `res://addons/mobcreator/data/`, and optional projectile profiles/visuals are written under the addon's runtime/data folders.

## License and notices

MobCreator code and original UI art are MIT licensed under the root `LICENSE`. Bundled Lucide-derived collision icons remain covered by `addons/mobcreator/assets/icons/LUCIDE_LICENSE.txt`. Brand marks used as link affordances (Discord, YouTube, Instagram, Ko-fi, and the MobCreator logo) are excluded from the MIT grant and remain the property of their respective owners. Beehave and Godot State Charts are external dependencies with their own licenses.
