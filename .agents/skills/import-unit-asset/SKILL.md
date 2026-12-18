---
name: import-unit-asset
description: Use garden_assets to inspect, validate, import, reimport, and verify Garden Trauma enemy unit models and variants from Blender.
---

Call `get_asset_info` with `kind="unit"` and the gameplay ID. Set `output_name` when the user requests one of several registered outputs. A preview request ends after `plan_import`.

For an authorized export, call `plan_import`, then `validate_asset` with the same selection. Report validation errors and resolve them before writing. Call `import_unit` with `mode="create"` for unused destinations or `mode="reimport"` to update existing generated files. Call `verify_import` with the same selection and report changed paths and check results.

For a new unit, register the reviewed source and collection in `tools/model_exports.json`. Wire the visual into the placement enemy scene and unit definition when requested. For the wind-up robot, preserve the `AimPoint` Empty and the node paths used by the hand-authored `Walk` animation in `scenes/windup_robot_visual.tscn`.

Example prompt: “Use $import-unit-asset to reimport `windup_robot` and verify its generated model in Godot.”
