---
name: import-tower-asset
description: Use garden_assets to inspect, validate, import, reimport, and verify Garden Trauma tower models and upgrade variants from Blender.
---

Call `get_asset_info` with `kind="tower"` to find the registered output names. Set `output_name` when the user requests one upgrade or one model from a shared Blender file. A preview request ends after `plan_import`.

For an authorized export, call `plan_import`, then `validate_asset` with the same selection. Report validation errors and resolve them before writing. Call `import_tower` with `mode="create"` for unused destinations or `mode="reimport"` to update existing generated files. Call `verify_import` with the same selection and report changed paths and check results.

For a new tower, register the reviewed source and collections in `tools/model_exports.json`. Wire the visual through the existing Godot scene and tower definition conventions when requested. Preserve the upgrade variants' yaw, pitch, and muzzle node paths when updating an existing model.

Example prompt: “Use $import-tower-asset to reimport just the `laser_tower_mk2` output of `laser_tower` and verify the upgrade in Godot.”
