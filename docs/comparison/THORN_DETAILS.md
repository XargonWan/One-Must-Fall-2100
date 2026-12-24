# Thorn: HD-reference detail pass

Method as in JAGUAR_DETAILS.md (`hd_detail.py thorn build/thorn/mech out.png 0,3,5,10 --zoom r0,r1`; HD art is
local reference only). Bones unchanged by this pass. Same-scale overlay IoU 0/54/90/180/270: 0.77 / 0.70 / 0.73 / 0.75 / 0.75.

| Part | HD reference | Model before | Status |
|---|---|---|---|
| Eyes | two big round red lenses proud of the face | 3x4 px square slabs | FIXED: octagon lenses r 2.7, proud |
| Head | domed cylinder with a brim | stepped dome | OK (brim OPEN) |
| Chest V, rib spikes, shoulder blades, struts | match | | OK |
| Thin legs + gold knee blocks, claw feet | match | | OK |
| Back | narrow pyramid back with spike rows | broad flat yoke back | OPEN (silhouette matches at 180, shading differs) |
