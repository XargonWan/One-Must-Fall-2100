# Pilot portrait standard

Every pilot portrait (owner art in `art_source/portraits/`) is brought to one standard
before any crop is made, so all pilots line up the same way in every frame: mechlab
photo, VS screen, fight HUD, melee frames, roster cells.

## The standard

| Property | Value |
|---|---|
| Canvas | 1254 x 1254 px, RGBA, transparent background |
| Head | top of the hair to the chin = 48% of the canvas height |
| Eye line | 40% of the canvas height (55% down the head) |
| Horizontal | head centred on the vertical middle line |
| Body | shoulders reach the bottom edge |
| Pose | three-quarter view, facing right (like the originals; P2 sides get mirrored in game) |

Overlay for drawing: `art_source/portraits/_guide.png` (same size; red = top of hair and
chin, yellow = eye line, cyan = centre, green ellipse = head, blue boxes = what each crop
kind shows). Regenerate it with `tools/conversion/make_portrait_guide.py` after changing
the numbers.

## Pipeline

`tools/conversion/build_pilot_portraits.py`:

1. Removes a solid backdrop (if any).
2. `head_box`: finds the head on the opaque silhouette (topmost hair row, head width from
   the upper part, chin where the silhouette narrows to the neck; head-only drawings use
   the bottom / 1.25 x head width; horizontal centre = centroid of the face rows).
3. `normalize`: scales and moves the drawing onto the standard canvas.
4. `std_crop`: every kind (big, thumb, vs, hd, cell) is a fixed box on the standard canvas
   (`KIND_BOX`: head share of the crop height + air above the hair), centred on the head.
   No per-kind or per-pilot framing.

Art drawn on the guide passes through unchanged. For a drawing the detector gets wrong,
add a fallback to `art_source/portraits/framing.json` (fractions of the source size):

```json
{ "p1": { "norm": { "cx": 0.5, "top": 0.05, "h": 0.85 } } }
```

Review: `build_pilot_portraits.py --sheet` also writes the normalized images to
`build/portraits_norm/`; contact-sheet them with the guide lines and check that hair tops,
eye lines and chins line up.

Face centring (cell/hd only): `{ "<slug>": { "face": { "x": 0.6 } } }` = face centre as a fraction of the normalized canvas; the crop window slides right (image left) until the face is centred, but never past the source drawing's right edge (no empty band) and never left of the default window.
