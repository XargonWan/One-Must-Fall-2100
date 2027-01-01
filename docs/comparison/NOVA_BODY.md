# Nova BODY audit vs the reference materials (owner: "not at all equal to the reference ... also the BODY")

Tools: `tools/comparison/nova_body_sheet.py` (sheet: sprite | HD bay front | HD turntable | ours, poses idle m11f0, punch m41f1,
kick m42f2, jump m9f8; local only, shows originals), `tools/comparison/nova_body_measure.py` (per-part numbers in the MECHLAB
turntable views 0/3/5/10, sprite px). Evidence: `~/.hermes/cache/scratch/review/nova_body_audit.png`.
Note: `reference/local/hd/nova/ending` is NOT Nova (see NOVA_DETAILS.md); the HD references used here are the bay picture
(`vs_front/nova.png`, front, arms down, NOT the same pose) and the HD turntable (T-pose views). Sprite columns are the real frames.

## Part by part (shape / proportion / colour)

| Part | Shape | Proportion (T-pose turntable, px) | Colour channel |
|---|---|---|---|
| chest | sprite+HD: red V chest with a gold plate on top, flaring dark shoulder yoke; ours: flat blue torso shell with a gold bib block; red only as a narrow band | chest 34x32 vs sprite 40x38 incl. 3 px margin, IoU 0.90 (ok) | chest_plate is P(gold) where the sprite has S (red) over the centre: agree 0.49; torso 0.64-0.79 |
| shoulder plate | sprite/HD: angular bow-tie with a V lower edge, wings upswept; ours: a wide smooth bowl/bib (reads like a wing/bib in poses, swept far forward) | 60x15 vs sprite 66x21 (box+6), IoU 0.85, over 0.02 | T/T agree 0.81-0.89 |
| upper arm | HD: short red tube with gold ring; ours: red tube + gold elbow, right | 74x10 total arm span ok | elbow ring gold in model where sprite is T/S at views 3 (agree 0.00-0.21): ring too visible from 3/4 |
| forearm | sprite/HD: plain bevelled blue box, long, tapering to a gold cuff. Ours: same box but **ribbed** (`fa_ribs`, 6 stepped rings) - the references have no ribs; the poster shows a "ribbed cylinder" | box 15 px tall vs sprite ~12: **over 0.21-0.25** (model pixels outside the sprite silhouette), wrist 0.43 over | T ok (0.99) |
| hips/pelvis | two-facet angled skirts, blue; ours: boxy skirts + hip balls, IoU 0.93 | 40x17 vs 41 (box+6) ok; side view 8 wide vs 14 (thin) miss 0.08 | T ok (0.93) |
| thigh | slim red; ours red, too deep front-to-back in side view | view 5 thigh 10 px deep vs sprite ~5: **over 0.35** | S ok |
| shin | sprite: slim blue shin, gold knee strip; ours: thicker shin + `knee` block + `shin_ribs` grille (ribbed shins on the poster) | over 0.18-0.33 (view 5 worst: 11 px deep vs sprite 7-8), knee block over 0.30-0.38 | T ok; kneepad agree 0.53-0.72 |
| foot | sprite/HD: wedge boot with a pointed toe + red winged cuff; ours: flat boxy boot, long | boot over 0.18-0.35, toe over 0.6-0.7 (toe protrudes beyond sprite) | T ok |

Pose-level (poster): in all 4 pose rows the sprite body is a deep squat with a thick, tapered shield-like shoulder, forearms
plain; ours reads as long parallel tubes with ribs, wide flat feet. Poses are rough (IoU 0.52-0.72, NOVA_DETAILS.md); this step
fixes the part shapes, not the pose library.

Biggest three (numbers above): 1 forearm thickness + ribs (over 0.21-0.25), 2 shin/knee/boot width and ribs (over 0.18-0.35),
3 thigh depth in side views (over 0.35).

## Fixes applied (4 commits, turntable IoU per view 0/3/5/10)

| step | commit | view 0 | view 3 | view 5 | view 10 |
|---|---|---|---|---|---|
| before | - | 0.65 | 0.63 | 0.78 | 0.61 |
| 1 limbs thinner (`nova_body_fixes.patch`), `fa_ribs`/`shin_ribs` removed | 4c5df5c | 0.65 | 0.62 | 0.79 | 0.60 |
| 2 wedge boot (pointed toe, heel block higher, old flat boot + `toe` removed) | step 2 | 0.64 | 0.61 | 0.79 | 0.60 |
| 3 bow-tie shoulder plate (flat thin wing panels, V lower edge), `chest_plate` and `elbow` to the red channel | dcb7830 | 0.65 | 0.61 | 0.79 | 0.61 |
| 4 head scaled x0.78 about the head base (oval 29.6 -> 23 px wide), neck top raised | step 4 | 0.72 | 0.63 | 0.81 | 0.66 |

Connectivity after each step: 0 floating / 0 rest gaps / 0 posed bad. Unit suite after step 4: 408 tests, 0 failures.
Sheets: `~/.hermes/cache/scratch/review/nova_body_r1..r3.png`, `nova_head_scaled.png` (local only).

Still different: the bow-tie plate is thin and mostly hidden behind the torso in the centre (only the wing tips read clearly), the
sprite plate is a large forward-facing triangle; legs still sit forward in side views; wedge toe is less pointed than the HD boot;
poses unchanged (IoU 0.52-0.72); HEAD_UP lift kept (the plate is not touched, lowering it would move tubes/neck).
