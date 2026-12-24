# Jaguar: HD-reference detail pass

Reference: HD MECHLAB turntable frames from OMF-2097-Remastered (AI-redrawn art, LOCAL REFERENCE ONLY, never
committed), extracted with `tools/extraction/extract_hd_reference.py` into git-ignored `reference/local/hd/`.
Close-ups: `tools/comparison/hd_detail.py jaguar build/jaguar/mech out.png 0,3,5,10 --zoom r0,r1 --halfw W --px P`
(HD | Blender model | 50% blend, same 4x scale, no rescale). Saved as `~/.hermes/cache/scratch/jaguar_detail_<part>.png`.
Colours in the Blender render are the generic channel palette (T grey-blue, P red, S cream); the HD art uses the
MECHLAB palette (blue / gold joints / red emblem), so only shape and channel layout are compared.

Bones are unchanged by this pass (pivots stay where they were), so the traced pose library stays valid.
Turntable mean IoU 0.815 -> 0.812 (native silhouettes); same-scale overlay 0/54/90/180: 0.89 / 0.86 / 0.90 / 0.86.

| Part | HD reference | Model before | Status |
|---|---|---|---|
| Eyes | wide slanted red diamonds, outer end high, recessed in the visor | 1-px slits, mostly buried | FIXED: wide slanted slabs, proud of the visor |
| Neck | wide gold ring (cylinder) | small red block | FIXED: 8-sided ring r 3.8 |
| Helmet back | faceted point (triangle facet, apex down) | flat | FIXED: low pyramid wedge |
| Helmet shape | straight-sided inverted pyramid, flared top rim | rounded lower prow | OPEN (prow profile was owner-tuned on the native sprite; needs a decision) |
| Chest emblem | cat mask ends in a chin point | 1-px stem down to the belt | FIXED: chin point |
| Chest back | V facet (triangle apex down) | flat back plate | FIXED: low pyramid wedge |
| Chest side | stepped plates (upper box + two horizontal bands) | single block | OPEN |
| Waist / hip joints | vertical metal drums | hex balls across y | FIXED: vertical 8-sided drums |
| Knee | metal cylinder across the leg in the thigh/shin gap, shin top has a small lip | flat pad | FIXED: cylinder (lip OPEN) |
| Ankle | flared metal ring round the leg | flat band | FIXED: 8-sided ring |
| Heel spur | small cone under the ankle ring (back view) | none | OPEN (hidden inside the heel when tried) |
| Abdomen / pelvis | trapezoid blocks with chamfer facets | similar | OK |
| Arms, claws, shoulder spikes | match at this scale | | OK |

In game (melee HAR page, pilots Crystal and Shirro): both colour schemes clean, no shards or floating parts.
