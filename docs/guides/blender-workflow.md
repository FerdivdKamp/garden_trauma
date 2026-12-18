# Blender asset workflow

Keep editable `.blend` files under `art/blender/`. Run the pipeline from the repository root to export a `.glb` and matching `.materials.json` under `assets/models/`, preserving the source's relative path:

```powershell
python tools/asset_pipeline.py export art/blender/environment/garden/tiles/tile_path.blend
```

Use `validate` in place of `export` to inspect a source without writing output. `python tools/asset_pipeline.py gui` opens the desktop interface. If Blender is not on `PATH`, pass `--blender-exe` with its installed executable path.

## Tower and unit inventory and batch export

`tools/model_exports.json` lists each tower and unit definition, its likely Blender source, and its export collections. It is an artist-facing inventory, separate from the gameplay definitions in `data/` and from the generated `*.materials.json` files. The mappings record what is known today, not proof of a model's provenance.

From the project root:

```powershell
python tools/export_models.py list
python tools/export_models.py export --blender-exe "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
python tools/export_models.py export --kind unit --id windup_robot --blender-exe "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"

python tools/export_models.py export --kind tower --blender-exe "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
```

`list` writes nothing. `export` runs each **active** entry through the existing Blender exporter, reports each result, continues after failures, and exits with an error if any export failed. It currently exports four laser variants, the water rocket tower and its rocket, the robot, and the car. Check the laser source before using the batch: the older `laser_tower.blend` can produce the same output names and would replace those four GLBs. A failed export leaves its previous GLB in place. Review the results, then open Godot so it imports changed GLBs; explicitly reimport them in the editor if needed. This script exports GLBs; it does not run Godot or verify that gameplay uses a newly added node.

**Candidate** entries identify plausible Blender work that is not used by the current game visual. **Placeholder** entries have no known source. Both are listed and skipped by export, including when selected explicitly. The gumball has several possible Blender files; `gumball2.blend` is only a candidate. Confirm the intended file and wire its GLB into the appropriate Godot scene before making an entry active. To add an active mapping, set its source and add one or more export objects: `{}` uses the default filename and collection; `{"collection": "...", "output_name": "..."}` exports a named collection. IDs should match the corresponding definition files. Update this inventory when models are added or replaced.

The robot and car each contain a Blender Empty named `AimPoint`, imported as a `Node3D`. `placement_enemy.gd` provides its world position to the laser, shell, lightning and homing rocket attacks; its transform follows the model as it moves, rotates, or scales. Sphere and tank placeholders fall back to their visual origin. After editing a point, re-export the model and inspect it in Godot. The batch script does not yet validate the point.

### Import tower and unit models from Codex

The local asset MCP server reads the same inventory as the batch exporter. Use `list_assets` and `get_asset_info` to discover outputs. Use `plan_import` to preview file changes. These tools run without Blender or Godot.

Install the MCP SDK with Python 3.10 or later. These PowerShell commands create an isolated environment in the ignored `.godot` folder:

```powershell
python -m venv .godot/asset-mcp-venv
.\.godot\asset-mcp-venv\Scripts\python.exe -m pip install -r tools/asset_import_mcp_requirements.txt
```

Add the following entry to your Codex `config.toml`, using absolute paths to the Python executable and server script in your checkout. Restart Codex and check `/mcp` to see the registered tools. [Codex MCP configuration](https://learn.chatgpt.com/docs/extend/mcp?surface=cli#configure-with-configtoml)

```toml
[mcp_servers.garden_assets]
command = 'C:\GameDesign\Godot\test_01\garden_trauma\.godot\asset-mcp-venv\Scripts\python.exe'
args = ['-B', 'C:\GameDesign\Godot\test_01\garden_trauma\tools\asset_import_mcp.py']

[mcp_servers.garden_assets.env]
GARDEN_BLENDER_EXE = 'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe'
GARDEN_GODOT_EXE = 'C:\GameDesign\Godot\Godot_v4.8-stable_win64_console.exe'
```

Set these executable paths for your checkout, or put `blender` and `godot` on PATH. Use the console executable for Godot on Windows.

Try these prompts in Codex.

- “List the registered tower models and show the laser tower's export collections.”
- “Plan a reimport of the `laser_tower_mk2` output for the `laser_tower` tower. Which files would be replaced?”
- “Inspect the `windup_robot` unit and preview all its registered exports.”
- “Use $import-tower-asset to reimport just the `laser_tower_mk2` output of `laser_tower` and verify the upgrade in Godot.”
- “Use $import-unit-asset to reimport `windup_robot` and verify its generated model in Godot.”

Omit `output_name` to plan all exports for an asset. Plans report each GLB and material manifest as `create` or `replace`. Candidate and placeholder entries remain visible in the inventory and are blocked in plans. A `planned` status confirms the file checks. Blender content, material behavior, and scene references still need validation.

1. Run `validate_asset` with the same kind, gameplay ID, and output name. It checks the selected Blender collection and reports warnings separately from export errors.
2. Run `import_tower` or `import_unit` in `create` mode for new destinations or `reimport` mode to update existing outputs. To add a new model, first register its reviewed source and collections as active in `tools/model_exports.json`. Wire a new visual into the appropriate scene and gameplay definition as a separate project edit. If the visual needs procedural material translation, select `tools/godot_material_post_import.gd` as its import script in Godot.
3. Run `verify_import` with the same selection. It runs the headless editor import, loads the resulting Godot scenes, and runs the project's headless material and gameplay checks.

The server stages the full export selection in `.godot` and asks Godot to load each GLB before replacing generated files. It retains existing Godot import settings and writes the material sidecar before publishing its GLB. The server serializes exports and verification. Run the independent CLI separately from MCP import and verification. If the server exits unexpectedly while holding the lock, stop any remaining import processes before removing the empty `.godot/garden-assets.lock` directory.

Run the tool contract tests from the project root:

```powershell
.\.godot\asset-mcp-venv\Scripts\python.exe -B -m unittest discover -s tests -p test_asset_import_mcp.py
```

### Outside this inventory

- **Grass and path tiles, and garden borders:** environment assets rather than towers or units. Borders also use three named exports from one Blender file, and their materials require the Godot post-import script.
- **Flowers, grass tufts, and pebbles:** garden dressing with a separate placement workflow; they are not combat models.
- **Fence and rocks:** border props with special preparation or baking steps. A generic batch export could bypass those steps.
- **Other assets and backup/experimental Blender files:** not established tower or unit sources. Avoid guessing their output mappings.

These assets can be added later after their source-to-output mappings and special steps are recorded explicitly. Until then, use their existing individual workflows below and in [Level dressing](level-dressing.md) and [Garden border assets](garden-border-assets.md).

For supported procedural materials, the export manifest records shader settings. Set the GLB's Godot **Import Script** to `res://tools/godot_material_post_import.gd`; the script reads the manifest and rebuilds supported materials with `shaders/procedural_noise_color_ramp.gdshader`. Existing path and grass tile imports have this setting. Re-export after changing a `.blend`, then open Godot or reimport the GLB. Unsupported Blender node graphs keep the GLB material and may render differently.

Sand path tile tops use world-space procedural noise. Grass tile tops use a shared color field from `assets/textures/environment/garden/grass_color_noise.png`, sampled in world space so the pattern continues across neighboring tiles, including rotated variants. The grass shader also blends top normals toward vertical to soften the lighting facets from the mesh bumps. `tools/godot_material_post_import.gd` sets the grass color strength and normal blend for all three grass GLBs; reimport those GLBs after changing these settings.

This is a visual tiling change: the three grass meshes still occupy 2 m cells, but the imported `GrassTop` material samples a continuous 64 m color field using world X/Z. Rotating or changing a tile variant therefore does not restart the color pattern at its edge. The post-import script applies this mode to `tile_grass*.glb` and the three border GLBs. It uses continuous world-space procedural noise for `tile_path*.glb`; other supported Blender materials use their mesh-local generated coordinates. The dressing GLBs sit above the grass and use their exported materials, so their placement and colors do not alter the ground shader. See [Level dressing](level-dressing.md) for the Garden decorations and their density controls.

Regenerate the deterministic grass color field with `Godot --headless --path . --script res://tools/generate_grass_noise.gd`, then open the project to import the PNG. Its 64 m span covers the 40 m Garden without repeating the pattern. The image changes broad color only; the tile mesh and scattered tufts provide small-scale detail. To compare changes from the level camera, run `Godot --path . --script res://tools/render_grass_fix.gd`. It saves `.godot/grass_material_world_noise.png`.

The current path and grass tiles use GLB-backed scenes under `scenes/tiles/`. The blocked rock tile remains a placeholder. The older [pipeline plan](../roadmap/plans/asset-pipeline.md) and [import design](../roadmap/plans/blender-asset-import.md) describe the intended conventions and possible extensions; their proposed phases are not all implemented.

## Garden border prototypes

`art/blender/environment/garden/tiles/garden_borders.blend` keeps the three organic border pieces in one editable file. Its `Border Export` scene has one object at the tile origin in each collection: `border_straight_1`, `corner_outer_1`, and `corner_inner_1`. The other scenes are layout references. Export one piece at a time with `--collection` and a matching `--output-name`:

```powershell
python tools/asset_pipeline.py export art/blender/environment/garden/tiles/garden_borders.blend --blender-exe "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --collection border_straight_1 --output-name border_straight_1
python tools/asset_pipeline.py export art/blender/environment/garden/tiles/garden_borders.blend --blender-exe "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --collection corner_outer_1 --output-name corner_outer_1
python tools/asset_pipeline.py export art/blender/environment/garden/tiles/garden_borders.blend --blender-exe "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --collection corner_inner_1 --output-name corner_inner_1
```

The exported meshes have `UVMap` for ordinary texture use. The current Godot grass material instead samples world position, so the border GLBs also need the normal post-import script to receive the shared grass color field. Each export object has a `FixedJoins` group for selecting every edge vertex that must meet another tile, plus a `VariationMask` group that fades from zero at those joins to full influence inside. Blender's proportional editing does not obey vertex-group locks: hide the full `FixedJoins` selection before editing, or use `VariationMask` with a vertex-group-aware modifier for guaranteed fixed joins. Restore hidden vertices before export.

After changing the post-import script, explicitly reimport the border GLBs in Godot. The editor can keep a cached import made with older shader settings even when the `.glb` and manifest have not changed. `tests/test_asset_material_import.gd` checks the imported border materials for the shared world-space grass field.

The Garden grid now reads surrounding grass cells when it creates each path tile. The lowered `tile_path.blend` is exported as `tile_path.glb`, and `PathTileVisual` always uses that one sand mesh for now. The border pieces are visual children of path tiles; the route and buildable cells still come from the level JSON. One path tile owns each piece, so changing a level's tile symbols and reloading rebuilds the borders.

| Grass relative to a path cell | Border piece | Base direction |
| --- | --- | --- |
| One cardinal side | `border_straight_1` | West |
| Two adjacent cardinal sides | `corner_outer_1` | West + north |
| Diagonal only, with both adjacent sides path | `corner_inner_1` | Southeast |

The script rotates these base directions in quarter turns and puts each piece at the path tile's authored center. On a one-cell-wide path, two opposing straight pieces are mirrored across the sand. Map edges and blocked cells do not count as grass. `PlacementPath` still supplies the enemy route, but its old flat beige `Surface` is hidden in `tower_placement.tscn`; otherwise it sits above the imported geometry and makes the entire path look square. Inspect the result at play zoom after changing mesh heights or making wider variations in Blender.

## Wooden level fence

`art/blender/props/border/fence.blend` is the editable fence source. The original
`fence_post` and `horizontal_beams` objects keep the artist's array modifiers.
The `fence_straight_01` collection uses their base meshes for a repeatable 2 m
section: one post at the start and two rails reaching the next post. The warm
wood material is assigned to this export collection. `fence1.blend` remains
the separate backup provided with the source.

After editing the source meshes or bevels, regenerate the export collection and
export it:

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background art/blender/props/border/fence.blend --python tools/prepare_fence_module.py
python tools/asset_pipeline.py export art/blender/props/border/fence.blend --blender-exe "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --collection fence_straight_01 --output-name fence_straight_01
```

`scripts/level_border.gd` repeats the GLB around the outside edge of whatever
dimensions `LevelGrid` loads. The source section points along Blender +Y,
which imports as Godot local -Z. Its origin is at the first post at ground
level, and its rails span exactly one 2 m cell. The fence is visual only; the
level JSON still owns buildable cells and the enemy route. Run
`Godot --headless --path . --script res://tests/test_level_border.gd` to check
the imported size and placement count, then inspect Garden 1 from the normal
camera. Corner and end variants can be added when the border receives an entry
gate or a different outline.

`LevelGrid` exposes **Fence Horizontal Scale** and **Fence Height Scale** in the
Inspector. The current values are 2 and 4. Godot scales each 2 m source section
to 4 m along the border, doubles its thickness, and makes it four times taller.
Garden 1 therefore uses ten sections per side. If a side has an odd number of
cells, its last rail is shortened to one cell without changing post thickness.
The Blender source remains at its original size. See the
[4× height, 2× horizontal render](../reference/fence_height4_horizontal2_render.png)
for the current gameplay-camera result.

## Tower pivot template

`art/blender/towers/laser_tower.blend` contains four laser tower collections. Export each collection to its own GLB:

```powershell
$blender = "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
python tools/asset_pipeline.py export art/blender/towers/laser_tower.blend --blender-exe $blender --collection tower_laser_mk1 --output-name laser_tower
python tools/asset_pipeline.py export art/blender/towers/laser_tower.blend --blender-exe $blender --collection tower_laser_mk2 --output-name laser_tower_mk2
python tools/asset_pipeline.py export art/blender/towers/laser_tower.blend --blender-exe $blender --collection tower_laser_mk3 --output-name laser_tower_mk3
python tools/asset_pipeline.py export art/blender/towers/laser_tower.blend --blender-exe $blender --collection tower_laser_mk4 --output-name laser_tower_mk4
```

`scenes/tower_visual.tscn` contains mk1 so it is visible in the editor. `scripts/tower_visual.gd` swaps to mk2, mk3, then mk4 after each purchase. The explicit `--collection` option includes models hidden in Blender while another version is being edited. Keep the base mesh at the origin, place a yaw empty at the turret's turning center, nest a pitch empty at the gun's hinge, and put a muzzle empty at the barrel tip in each collection. The script uses those imported pivots directly for aiming and shot origins. Future towers can follow this hierarchy, but each should get its own definition and scene wiring when its model is added.

For the current visual test, the four GLBs above were exported from `laser_tower2.blend` with the same collection and output names. Its objects now use the same pivot names as the normal source, so no scene or script paths change. To restore the normal models, rerun the four commands above with `laser_tower.blend`, then reimport the GLBs in Godot.

The scales are applied in the current source. Blender still reports one generic material name; renaming it would make later edits easier to inspect.

## Wind-up robot enemy

`art/blender/units/robot.blend` is the editable source for the first enemy. Export it with:

```powershell
python tools/asset_pipeline.py export art/blender/units/robot.blend --blender-exe "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"
```

`scenes/windup_robot_visual.tscn` instances the resulting `assets/models/units/robot.glb`. Open the visual scene, select **AnimationPlayer**, and choose **Walk** in the bottom Animation panel to play or scrub the loop. The tracks rotate the arms, legs, head, antenna, and wind-up key through their imported `Node3D` pivots. Preserve the pivot names and hierarchy on re-export so the tracks still resolve.

The eyes point along the model's local `-X` axis. The enemy scene rotates the Robot visual 90 degrees around Y so its eyes align with `PathFollow3D`'s local `-Z` forward direction. The arms and legs swing around their local `Z` axes. The enemy advances the same Walk clip during gameplay while the path controls its position.

The second enemy still uses the blue sphere placeholder. The robot, car and other enemy visuals share the same `Visual` parent so the existing visual scale control works for each. The car points along Blender +Y, which exports as Godot -Z, and its current dimensions fit the path without additional scene scaling.

## Garden grass mesh variants

The Garden uses `tile_grass.blend`, `tile_grass2.blend`, and `tile_grass3.blend`. Exact copies of their original, rougher sources are in `art/blender/environment/garden/tiles/backups/`. The current sources have baked geometry: matching subdivision density, reduced height variation, and flat border normals. This lets the three variants meet without a square lighting seam while preserving small interior differences.

`tools/soften_grass_tile.py` records the one-time Blender conversion. It expects an original source with its Displace modifier, so restore a backup before rerunning it. Export the modified source with the normal pipeline command shown above. The fourth grass variant was removed; the grass scene now chooses from these three.
