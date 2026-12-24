# Lightning Tower

Run `scenes/tower_demo.tscn`, select **Lightning tower**, and move the pawn within attack range to see a discharge. To see the chain, run **Tower Test**, place a Lightning Tower near the path, and send several ground units past it together.

`scenes/lightning_tower_visual.tscn` wraps the exported Blender model. Its script uses the authored `muzzle` marker and the `glass_dome` mesh bounds to keep three arcs flickering against different points on the glass. With a target in range, the cooldown fills and the arc count rises from three to six. During a shot, a stronger arc connects the muzzle to the point on the glass facing the first target and counts toward the six-arc limit. The outgoing bolt starts at that same point.

The tower can strike in any direction. The initial target uses the tower's normal attack and detection ranges. Lightning then jumps to the nearest eligible, previously unhit unit within 3 m of the last hit, up to two jumps. Each jump carries 70% of the previous link's base damage, with electric armor and tag modifiers applied per unit.

## How the bolt is drawn

`scenes/lightning_effect.tscn` is a reusable visual with a `strike(start, target)` method that takes world positions. Each segment is two crossed ribbons in an `ImmediateMesh`. Interior points jitter at each refresh while both ends stay anchored. Combat links can sample a moving unit's aim position on each refresh. Trail3D records the movement of an emitter over time, which fits the water rocket. The bolt needs to span both endpoints as soon as the shot fires.

Select an effect node to adjust **Width**, **Color** (the edge), **Core Color**, and **Core Emission**. The shader uses the UV coordinate across each ribbon to blend the colored edge into the bright core. The idle arcs share settings from `scenes/lightning_dome_arc.tscn`, and the tower script staggers their lifetimes. The discharge has its own settings in the tower visual scene. Placement preloads 16 pooled effects for links outside the tower. The damage rules live in `scripts/placement_tower_attack.gd`.

`scenes/lightning_strike.tscn` adds a soft blue halo by drawing a wider additive ribbon along the same path. This keeps the glow local to the bolt. The first hit also enables a shadowless `OmniLight3D` on the incoming side of the target, where it briefly lights the unit and nearby ground. The impact light fades with the bolt and switches off when the effect returns to the pool.
