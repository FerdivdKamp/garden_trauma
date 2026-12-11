# Upgrade Garden Trauma to Godot 4.8 stable

See the [verification report](godot-4.8-verification.md) for the run results, evidence, and remaining gaps.

Upgrade Garden Trauma from the current Godot 4.7 baseline on the `godot-4.8-upgrade` branch. Keep the game playable and verify the engine migration before introducing visual experiments. Put migration fixes and experiments in separate commits so each can be reviewed and tested on its own.

Use this executable to open the editor:

```text
C:\GameDesign\Godot\Godot_v4.8-stable_mono_win64\Godot_v4.8-stable_mono_win64.exe
```

Use the matching `Godot_v4.8-stable_mono_win64_console.exe` for `--version`, headless commands, and export logs. The installed console build reports `4.8.stable.mono.official.6b1d9928d`. Read the repository instructions and the [getting started guide](../../guides/getting-started.md), [testing guide](../../guides/playing-and-testing.md), [Blender workflow](../../guides/blender-workflow.md), and [garden rendering baseline](../../reference/garden-rendering.md).

## Checklist

- [ ] **Create a project copy and open it in Godot 4.8.** The branch already exists in the source checkout. Record its starting commit and create a separate local clone checked out on that branch, with its own fresh `.godot/` cache. Use disposable test data in an isolated Godot user-data directory, including for exported-build checks. Confirm the editor version, import the copy, and review editor output and Git changes before making targeted compatibility fixes. Keep Mobile, D3D12, and Jolt as the baseline settings. Exclude local untracked assets, import caches, and exports from the migration commits.
- [ ] **Run tests and verify Blender-derived assets.** Run the existing `tests/test_*.gd` scripts with `--headless --path . --script` after import, capturing exit codes and logs. No GUT add-on is tracked. Look for an existing local or CI GUT setup and run its suite if available. If absent, record GUT as unavailable and report the standalone suite results. Compare any failures against 4.7. Inspect representative garden tiles, towers, and enemies for import errors, material overrides, textures, pivots, and animation tracks. Use the existing GLB and material-manifest pipeline and the material import tests.
- [ ] **Compare garden rendering with 4.7.** Use the reference screenshots in the garden rendering guide and capture fresh matched frames in both engines where possible. Use `tools/capture_garden_frame.gd` with a graphical process for the fixed gameplay views. Match the camera, resolution, renderer, palette, and scene state. Compare ambient fill, contact shading and ambient occlusion where supported, shadow softness, grass and path colors, and readability of towers and enemies. Record the rendering settings and point to before/after images.
- [ ] **Prototype Trail3D for the homing water rocket and bouncing gumballs.** Keep the prototypes easy to toggle or run in a small example scene. Check continuity through tight turns and bounces, readability from the gameplay camera, and cleanup when projectiles hit, expire, or leave play. Verify that rocket tracking, gumball bounce behavior, and damage still pass the focused tests.
- [ ] **Prototype animated lava decals and stress-test a busy wave.** Try an animated decal for the Lava Lamp puddle on the Mobile renderer. Check path-tile alignment, overlap, visibility, and wave-end cleanup while preserving the existing damage behavior. Pick repeatable normal and stress enemy counts, record the counts and simultaneous effects, and use the same hardware, resolution, wave setup, and capture duration. Compare 4.7 with 4.8 using existing effects, then compare 4.8 with prototypes off and on. Record frame times and visible stutter after warm-up.
- [ ] **Verify animations, gameplay, UI, and a Windows export.** Use Tower Test and the tower demo to check aiming, firing, rocket launch, and animation playback. Play Garden 1 and Garden 2 to exercise placement, upgrades, waves, pause/options, win/loss, and save/reload with a test profile. Check menu and HUD at the documented 16:9 and 4:3 sizes. Export with matching 4.8 templates and smoke-test the packaged build from a separate output directory. No export preset is tracked. Check for an existing local Windows preset, or create a minimal Windows Desktop preset in the project copy and record the settings used.

## Deliverables

- A reviewable engine migration on `godot-4.8-upgrade`, with the engine version in `project.godot` and the getting started and testing guides updated after validation.
- Separately reviewable effects prototypes, with a short note on how to run each and whether it is ready to enable in gameplay.
- A verification report with engine builds, test outcomes, matched screenshots, performance measurements, export smoke-test results, and any remaining blockers or regressions. Mark skipped checks explicitly.
