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

## Paint channels from the original palette (verified in OpenOMF)
`palette_load_player_colors` / `palette_load_altpal_player_color` (reference/openomf-upstream/src/formats/palette.c) copy 16-colour ALTPALS blocks into `player*48 + channel*16`. For a HAR sprite this means palette index **0x00-0x0F = primary, 0x10-0x1F = secondary, 0x20-0x2F = tertiary**; anything >= 0x30 is fixed. `tools/blender/sprite_ref.py` turns a frame into a channel map (P/S/T/#) and the builder paints every face from the frame pixel it covers (front-most part owns the pixel, occluded faces take the part's majority channel; hinges are always fixed metal). Vertex colour `paint` (glTF `COLOR_0`): R=primary, G=secondary, B=tertiary, black=fixed.

## Generator pipeline (all HARs)
- `tools/blender/hars/<har>.json`: AF id, idle frame, reference poses (punch/kick move+frame), joints measured on the idle sprite (px, x right/y down, optional depth), `extra_bones` (`x_<har>_*`), and `parts`: lofted chamfered-octagon plates along a joint pair (`sections: [t, width, depth, offset, dy]` in sprite px), `hinge`/`ball` joints, each with `component` and `bone`.
- `tools/blender/har_model.py` (stdlib): joints -> origin space (sprite frame offset, 1 px = 0.05 m), base skeleton, 2D projection, rasteriser, IoU, screen-plane pose fitter.
- `tools/blender/tune_har.py <har> diff|tune`: ASCII overlay; bounded tuning (joints +-2 px, widths +-35 %, offsets +-2 px) of the hand-measured parameters.
- `tools/blender/build_and_compare.sh <har>`: channel maps -> `blender -b -P tools/blender/build_har.py -- <har> build/<har>` (one skinned mesh per component, every vertex weight 1.0 on one bone, `socket_<component>` empties, `ref_idle/punch/kick` actions) -> renders at 8x -> `tools/comparison/silhouette_compare.py` -> installs GLB/.blend/components.json. Comparison images contain original sprites: keep them in build/, never commit.
- Shoulder bones go neck -> shoulder joint; components: head (head+neck), torso (chest+spine+extras), pelvis, arm_l/r (shoulder..hand), leg_l/r (thigh..foot). `_r` = near side (towards the camera, -Y), `_l` = far side.
