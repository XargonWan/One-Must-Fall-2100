# Katana: HD-reference detail pass

Method as in JAGUAR_DETAILS.md: `tools/comparison/hd_detail.py katana build/katana/mech out.png 0,3,5,10 --zoom r0,r1`
(HD remastered MECHLAB frame | Blender model | blend, same 4x scale). HD art is local reference only.
Channel layout checked against the native sprite channels (`f00.json`): HD gold = P, blue = T, red = S.

Bones are unchanged (pivots kept), so the traced pose library stays valid without a re-trace.
Same-scale overlay IoU 0/54/90/180/270: 0.87 / 0.66 / 0.88 / 0.87 / 0.85 (mean 0.82).

| Part | HD reference | Model before | Status |
|---|---|---|---|
| Upper chest | blue (T) armour above row ~24 | all gold (P) | FIXED: chest split, upper half T |
| Lower chest | gold V plates with blue centre line | P + stripe | OK (kept) |
| Chest flanks | red (S) fins down the chest sides, rows 25-34 | none | FIXED: S flank fins |
| Face | gold (P) cheek plates beside the blue face | plain T helmet | FIXED: cheek plates |
| Abdomen | stack of gold ribs | plain block | FIXED: 3 proud ribs |
| Upper arm | ribbed blue rings | plain loft | FIXED: 4 armour rings |
| Horns | thick crescent horns, curling tips | flat V crown | OPEN (silhouette already matches; curl not modelled) |
| Forearm | red cone tapering to the sword mount | straight box | OPEN |
| Knee | ribbed blue knee over the red greave | hex ball | OPEN |
| Shins / feet / blades / shoulder spikes | match at this scale | | OK |
