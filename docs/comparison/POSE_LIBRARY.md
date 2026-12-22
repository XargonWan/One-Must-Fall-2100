# HAR pose libraries (3D fighters)

Each HAR model is posed in the fight from `data/hars/<har>/poses.json`: one pose per original
sprite frame of every AF move, keyed by (animation id, sprite id), exactly the pair the sim
exposes (`SimObject.anim_id`, `cur_sprite_id`). Poses are fitted automatically against the
sprite silhouettes by `tools/blender/fit_pose_library.py` (whole-body starts: 360 deg pelvis,
crouch depths, centroid-aligned root offset, warm start from the previous frame of the move,
then the `har_model` chain search + coordinate descent), screen-plane bone angles only.

Reproduce (local original data needed): `python3 tools/blender/fit_pose_library.py <har>`
(about 4-5 min per HAR on 15 cores), then `python3 tools/comparison/pose_coverage.py`.

Core = jumping 1, standup/knockdown 2, stunned 3, crouch 4, blocks 5/6, damage 9, walk 10, idle 11.
Attack/special = every other HAR move (punches, kicks, specials, throws, victory/defeat,
scrap/destruction); effect objects 7/8/12/13/14 are not HAR bodies and are skipped.
Unposed frames are corrupt sprite headers (Jaguar 1, Katana 6); the game draws the original
sprite for them.

| HAR | core frames posed | core IoU | attack/special frames posed | attack/special IoU | frames IoU>=0.70 |
|---|---|---|---|---|---|
| jaguar | 52/53 | 0.756 | 169/169 | 0.690 | 54% |
| shadow | 52/52 | 0.751 | 223/223 | 0.731 | 74% |
| thorn | 48/48 | 0.648 | 167/167 | 0.614 | 13% |
| pyros | 47/47 | 0.804 | 126/126 | 0.704 | 61% |
| electra | 60/60 | 0.711 | 196/196 | 0.652 | 37% |
| katana | 52/52 | 0.732 | 210/216 | 0.693 | 49% |
| shredder | 58/58 | 0.783 | 160/160 | 0.726 | 71% |
| flail | 53/53 | 0.633 | 233/233 | 0.568 | 12% |
| gargoyle | 51/51 | 0.669 | 142/142 | 0.622 | 19% |
| chronos | 65/65 | 0.763 | 164/164 | 0.709 | 66% |
| nova | 47/47 | 0.752 | 184/184 | 0.725 | 65% |

IoU here is the 2D fit (rig polygons vs sprite mask, same measure as the idle "2D fit" in the
per-HAR logs). Before the whole-body fitter (plain `har_model.fit_pose`, Chronos): jump 0.22-0.37
-> 0.67-0.79, crouch 0.48 -> 0.80, damage 0.29-0.79 -> 0.60-0.79.

Not faithful yet: frames where the sprite turns the torso towards the camera, rolls in depth
or foreshortens limbs cannot be matched by screen-plane angles (low IoU on Thorn, Flail,
Gargoyle and Electra, whose silhouettes also depend on details the models simplify: ribs,
chain/wheel, wing ribs, arcs). Hand-keyed fixes and depth rotations are the next step; human
review of the overlay mode (F2 twice) decides.
