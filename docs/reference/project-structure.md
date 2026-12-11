# Project structure

| Path | Purpose |
| --- | --- |
| `project.godot` | Godot project configuration; `scenes/main_menu.tscn` is the main scene. |
| `scenes/` | Menus, tower demo, playable placement scene, enemies, effects, and tile scenes. |
| `examples/previews/` | Standalone level, robot, and rocket previews. Open a scene and run it with F6. |
| `scripts/` | Gameplay rules, loading, waves, UI behavior, progress, and audio. |
| `data/towers/`, `data/units/` | One JSON definition per tower or enemy type. |
| `data/dressing/` | Environment dressing chance, count, and scale settings. |
| `data/grass_material_settings.json` | Saved grass and lighting values from the material lab. |
| `data/schemas/` | JSON schemas for those definitions. |
| `levels/data/`, `levels/waves/` | Campaign mask layouts and Curve3D routes, tile maps for Tower Test and older layouts, and wave schedules. |
| `art/blender/` | Editable Blender source assets. |
| `assets/models/` | Exported models and material manifests used by Godot. |
| `assets/audio/` | Music, effects, and bus layout. See [audio sources](audio-sources.md). |
| `tools/` | Blender export pipeline, Godot material import script, and balance report. |
| `tools/voice_processor/` | Local recording segmentation, transcription, review, and voice asset export; see its README. |
| `tests/` | Focused Godot and Python checks. |

`scripts/level_progress.gd` lists the playable level IDs and links each to its map and waves. A campaign layout is a `MaskedGardenLayout` resource with board dimensions, a dressing seed, rock bed regions, and a `Curve3D`. The curve drives enemy movement and generates the sand mask at load time. Tower Test uses the [tile map format](../guides/build-tile-level.md). Entries marked `test` are available separately and do not advance the campaign. `TOWER_REWARDS` maps campaign completions to tower unlocks.

`LevelProgress` also owns the local player list and switches the active progress file when a player is selected. Names are display values; generated IDs identify save files. The main menu provides creation, selection, and one-time import of the old shared progress save.

`tools/model_exports.json` inventories tower and unit model sources; `tools/export_models.py` lists them and exports active entries. See the [Blender asset workflow](../guides/blender-workflow.md) for scope, caveats, and commands.
