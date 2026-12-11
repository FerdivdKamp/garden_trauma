# Godot 4.8 upgrade verification

The upgrade uses Godot `4.8.stable.mono.official.6b1d9928d`. The comparison build was `4.7.2.stable.official.ed1daf0bf`. Both ran the same project snapshot in isolated copies, on Mobile with D3D12 and Jolt. The baseline uses the existing Blender-to-GLB import pipeline. The editor imported the copy and the material import, grass, border, stone, tower pivot, and combat checks passed.

## Gameplay and Windows export

- The 28 standalone Godot tests and 11 Python tests passed. No GUT installation was found in the repository. The three original failures reproduced on both engine versions. The Gumball and Lava Lamp fixtures now use Tower Test for access to those towers, and the level grid checks a blocked cell in Garden 2. The rocket test steps the pump tween directly so machine speed cannot move the live rocket before the launch assertion.
- A Windows x86-64 release export built and launched using matching 4.8 .NET templates. The export preset was local to the test copy and included the runtime JSON definitions, levels, and material manifests. A second package with a temporary smoke runner exercised menu and player creation, tower placement and upgrades, pause and options, Garden 1 waves and victory, progress reload, Garden 2 defeat, and the tower demo. The runner accelerated the waves and resolved enemies programmatically. Full manual campaign playthroughs were outside this check.
- The packaged game initially dropped the loaded water rocket nested under the imported muzzle. The visual script now instances it after the GLB hierarchy is ready. This preserves muzzle-local positioning and the pump sequence in gameplay. The loaded rocket is visible when the scene runs. Authoring still uses the imported muzzle in the editor.
- The owner confirmed audio worked. Later graphical runs used `--audio-driver Dummy` to mute only the test process. Both engine versions logged a Windows root certificate store error in the test environment.

## Garden rendering

The matched Garden 1 captures at 1600 × 900 and 1200 × 900 show comparable ambient fill, grass and path colors, and fence and tower shadows. The review was visual. Mobile does not support screen-space ambient occlusion, so the comparison covered the contact shading visible with the existing scene settings. [Godot renderer feature table](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html)

The test folder `.godot/upgrade48/` contains the side-by-side Garden screenshots, benchmark captures, export logs, and the updated playtest executable at `windows-build/GardenTrauma-RocketRibbon.exe`.

## Effects and stress runs

The successful first playtest was followed by enabling all three effects by default on the upgrade branch. The gumball trail follows the bouncing mesh while hit detection stays on its horizontal path. The rocket ribbon follows the muzzle-side water emitter. The lava decal rotates and pulses a projected texture, then fades it when the wave ends.

Playtesting found that the flight droplets were visible while the rocket ribbon nearly vanished. Godot 4.8 derives the ribbon width from the cross product of the trail node's Y axis and its direction of travel. The rocket points along local +Y, so a trail with the same orientation lost most of its width. The trail node is now rotated 90 degrees relative to the rocket. A Garden 1 capture from the gameplay camera shows the continuous ribbon on its own. The separate muzzle splash still fires at launch, and the original flight droplets are available through the legacy switch. [Godot 4.8 Trail3D implementation](https://github.com/godotengine/godot/blob/4.8-stable/scene/3d/trail_3d.cpp#L550-L594)

From the project directory, use the matching `_console.exe` if `godot` is missing from PATH. Run the default effects or compare the previous effects using the two switches below.

```powershell
godot --audio-driver Dummy --path .
godot --audio-driver Dummy --path . -- --legacy-projectile-effects --legacy-lava-puddles
godot --audio-driver Dummy --path . --script res://tools/benchmark_garden_effects.gd -- --stress
```

In the game, choose **Tower Test** to place all three towers. For the benchmark, omit `--stress` for 20 enemies. Add either legacy switch after `--` to compare its effect independently. The benchmark uses an RTX 2080 Super Max-Q at 1600 × 900 with VSync disabled, eight puddles, and a volley of three rockets and three gumballs each second. It samples six seconds after a three-second warmup. The capture is saved under `user://garden_effects_benchmark.png`.

| First pass | 20 enemies median / p95 | 100 enemies median / p95 |
| --- | ---: | ---: |
| 4.7.2 default | 9.09 / 16.36 ms | 14.82 / 19.63 ms |
| 4.8 legacy effects | 7.75 / 13.39 ms | 17.58 / 30.22 ms |
| 4.8 prototype trails and decals | 4.81 / 9.53 ms | 27.47 / 101.80 ms |

The muted repeat at 100 enemies ran in reverse order. Median and p95 were 17.70 and 25.72 ms on 4.7.2, 17.89 and 25.68 ms on 4.8 with legacy effects, and 18.82 and 27.54 ms with both prototypes. The large spike in the first prototype run did not reproduce. All nine runs cleared the lava effects. The short runs varied and measure the changes together.
