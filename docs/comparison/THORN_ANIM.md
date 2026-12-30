# Thorn animation audit vs original AF sprites

HAR id 2 (`FIGHTR2.AF`, `fighter_id 2` in `reference/local/hars/2/animations.json`).

Method (same as `JAGUAR_ANIM.md`): every frame of every Thorn move in `data/hars/thorn/poses.json` rendered with
`render_pose3d_batch.py` (library yaw 45, sprite-box framing) and compared with `tools/comparison/anim_sheet.py`
(sprite | model | blend | diff: yellow both, red sprite only, green model only), plus compact review pages
(sprite | model | diff at 1-2x). Sheets contain original art and stay local
(`~/.hermes/cache/scratch/thorn_anim/s_0/m<N>.png`, `c0/page*.png`). IoU is a guide only; verdicts are by eye.
Thorn's thin limbs, horns and claws give a lower IoU baseline than the Jaguar (~0.55-0.65 for a correct pose).

Moves 7, 8, 12, 13, 14, 55, 56, 57 are effect objects (sprite height 7-45 px: sparks, debris, spike-dash trail),
drawn by HarFx or as objects, not HAR body poses: n/a.
Moves sharing one sprite set (checked by md5 of the channel maps): 15/16/17, 18/19, 30/32, 36/37, 39/50.
Fixes are made on the first move of each group and copied to the others.

## Audit before fixes (poses at 2178f14)

| move | what | mean IoU | verdict | wrong frames + why |
|---|---|---|---|---|
| 1 | jump | 0.53 | partly wrong | f2-f3 tuck: legs/horn offset, f3 trailing leg missing |
| 2 | stand up | 0.51 | partly wrong | f0 lying: legs short; f1 torso turned to face the camera, legs missing; f2 torso flipped (horn points down-left, sprite up-right) |
| 3 | stunned | 0.65 | ok | |
| 4 | crouch | 0.64 | ok | |
| 5 | stand block | 0.56 | ok-ish | legs slightly narrow |
| 6 | crouch block | 0.75 | ok | |
| 9 | damage / knockdown | 0.50 | partly wrong | f2 upright hit: body leaning/turned, arm across the chest (0.26); f12-f14, f21-f22 lying: chest turned up to the camera instead of lying in profile, legs short |
| 10 | walk | 0.57 | partly wrong | f1 legs crossed wrong (0.38); all frames: near elbow horn missing, legs narrower than the sprite's wide stance |
| 11 | idle | 0.46 | partly wrong | all frames: legs more vertical than the sprite's wide stance, near arm hangs down the middle instead of bent out with the elbow horn trailing to the floor |
| 15/16/17 | spike charge (K63) | 0.46 | partly wrong | f3 arms/horns tangle; f5-f6 horizontal lunge: model crumpled, spikes up, leg not trailing; f7 offset |
| 18/19 | crouch kick (K3/K2) | 0.47 | WRONG | f2-f3: the sprite kicks one LEG out horizontally (claw foot at the far right); the model has no extended limb (limb swap / leg folded) |
| 20 | P6 uppercut | 0.38 | WRONG | f0-f4: sprite stands tall with the claws raised high, model hunched and lower |
| 23 | P3 punch | 0.59 | ok | |
| 24 | K4 high kick | 0.51 | WRONG | f0 crouch offset; f3-f6: sprite kicks a LEG up-forward (claw foot at the top right), the model raises an ARM there (limb swap) |
| 29 | P4 punch | 0.54 | ok-ish | f2 arm short |
| 30/32 | crouch punch / P1 | 0.46 | partly wrong | f0-f1: whole body ~8 px too low (root height); f4 arm high, offset |
| 33 | K1 sweep | 0.47 | WRONG | f3-f5: sprite splits both legs wide and flat (sweep), model stays compact with folded legs |
| 34 | spike dash (P656) | 0.49 | partly wrong | f1-f4 trailing rear leg missing/short; f6-f7 offset |
| 35 | P6 punch | 0.46 | ok-ish | f1 arms a bit low |
| 36/37 | special P565454 / P258 | 0.49 | ok-ish | frontal frames read fine; f4-f6 arms raised lower than the sprite's |
| 38 | special P258585 | 0.53 | ok | |
| 39/50 | jump kick K3 / K412 | 0.46 | partly wrong | f2 tilt wrong; f4 body too low and limbs swapped (0.19); f6 lying stretch: limbs offset |
| 40 | land | 0.57 | ok | |
| 41 | K kick | 0.56 | ok-ish | f3 kick leg slightly low (earlier IK + stretch) |
| 42 | P punch | 0.52 | ok-ish | arms ambiguous (see THORN_DETAILS.md) |
| 43 | K jump kick | 0.42 | WRONG | f1-f3: whole body ~10 px too low and left; kicking leg folded |
| 44 | P jump punch | 0.36 | WRONG | f1-f3: body too low/turned, punching arm not along the sprite's diagonal |
| 48 | victory | 0.55 | partly wrong | f1 arm low; f3 sprite raises both arms overhead, model holds them horizontal |
| 49 | defeat (lying) | 0.41 | partly wrong | f0 lying: torso turned up, legs short |
