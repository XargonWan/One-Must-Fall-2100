# HAR modeling standard (draft)

Driven by brief §9-10 and the Tournament Mode requirement: **every HAR part is a separable, swappable component at runtime**.

## Components (provisional, extensible)
`head`, `torso`, `pelvis`, `arm_l`, `arm_r`, `leg_l`, `leg_r`, `equipment_*`, `internal_*`.
Each component is its own mesh object (own GLB node), rigidly bound to one bone or a small bone chain, never skinned across component borders.

## Attachment convention
- Every component exposes a socket empty named `socket_<component>` at its parent joint, at the joint's true pivot.
- Common base skeleton bone names: `root, pelvis, spine, chest, neck, head, shoulder_{l,r}, upperarm_{l,r}, forearm_{l,r}, hand_{l,r}, thigh_{l,r}, shin_{l,r}, foot_{l,r}`.
- HAR-specific extra bones use the prefix `x_<har>_` (e.g. Flail chain, Kraken tentacles) and are owned by the component that needs them, so a part brings its bones with it.
- Units: 1 Blender unit = 1 m; +Y up in Godot, facing +X (right); left-facing is a mirror of the presentation, not a second model.

## Materials
Recolouring must work like the original: in OMF:2097 the HAR sprites use three player-colour palette ranges (the grey in the extracted sprites is those ranges before the player's colours are applied), and the game remaps them to the colours the player picks. In 3D every component gets mask-based paint channels (`paint_primary`, `paint_secondary`, `paint_tertiary`) as vertex colours or an RGB mask texture, driven by shader uniforms set by the game at runtime. Fixed parts (metal, joints, emissive eyes) stay outside the channels. The original colour choices are the default palette. Every component has its own material slots, so paint and damage work per part.

## Data
Component definitions in `data/hars/<har>/components.json` (mesh, socket, bones, paint channels, future stats). Gameplay stats per part are not decided yet (brief §17): keep the hook, do not impose rules.
