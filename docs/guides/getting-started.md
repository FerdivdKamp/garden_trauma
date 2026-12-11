# Getting started

## Open the project

1. Open the repository root, the folder containing `project.godot`, in Godot 4.8 stable.
2. Press **F5** to run the game. The main menu opens first.
3. Choose **Start**, enter a name and select **Start new game**, or choose an existing player to continue. Select Garden 1, place towers, and start a wave. Garden 2 unlocks when Garden 1 is completed.

If you played before player selection was added, enter a name and choose **Import previous game** to copy your old campaign progress to that player. The original save remains on disk.

You can also open `scenes/tower_demo.tscn` or `scenes/tower_placement.tscn` and press **F6** to run a scene directly. The demo is a focused place to adjust tower behavior; the placement scene is the playable battle.

The three campaign gardens use continuous ground. To edit a route, open `scenes/garden_01_mask.tscn`, `scenes/garden_02_mask.tscn`, or `scenes/garden_03_mask.tscn` and select **PlacementPath**. Edit the Bézier handles in the 3D viewport and save the external curve resource. Press **F6** to regenerate the sand mask and play that garden directly. Tower placement still snaps to cells and checks the whole base for path clearance. Lava keeps one puddle per cell and lands on the curve in that cell.

Open `examples/previews/level_preview.tscn` and press **F6** to inspect Garden 1–3 or Tower Test from one picker. The same folder holds the robot walk and rocket trail previews. [Run a preview](playing-and-testing.md#run-a-preview)

## Read and edit the project

- [Playing and testing](playing-and-testing.md) covers controls, saves, and test commands.
- [Tower and unit data](game-data.md) explains how definitions and upgrades work.
- [Build a tile level](build-tile-level.md) walks through a map file.
- [Blender asset workflow](blender-workflow.md) explains exporting and reimporting models.
- [Project structure](../reference/project-structure.md) points to the main scenes, scripts, and data folders.

Run `python -m mkdocs serve` from the repository root to preview these docs, or `python -m mkdocs build --strict` to check the site. Both commands use `mkdocs.yml`; they require `mkdocs-material` in the active Python environment.
