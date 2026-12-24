# Shredder: HD-reference detail pass

Method as in JAGUAR_DETAILS.md (`hd_detail.py shredder build/shredder/mech out.png 0,3,5,10`; HD art is local
reference only). Bones unchanged. Same-scale overlay IoU 0/54/90/180/270: 0.82 / 0.78 / 0.82 / 0.80 / 0.78.

| Part | HD reference | Model before | Status |
|---|---|---|---|
| Chest triangle | ONE big inverted triangle from the shoulders to row 34 | top trapezoid, sunk in the middle, separate lower tip | FIXED: continuous, proud by 1.1 px, apex at row 34 |
| Crest | red mohawk blade with swept fins | crest + fin + lobe (owner pass) | OK |
| Head, eye patches | round dome, eye lenses | | OK |
| Arms | blue tubes with gold rod inlays, red claw hands | blue + P stripe, claws | OK (inlay simplified) |
| Abdomen V, legs with stripes, claw feet | match | | OK |
| Chest triangle width | reaches the shoulder spike roots | ~2 px narrower each side (group fit) | OPEN |
