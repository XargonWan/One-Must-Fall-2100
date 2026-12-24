# Shadow: HD-reference detail pass

Method as in JAGUAR_DETAILS.md (`hd_detail.py shadow build/shadow/mech out.png 0,3,5,10 --zoom r0,r1`, HD | model |
blend at the same 4x scale; HD art is local reference only). Bones unchanged by this pass.
Same-scale overlay IoU 0/54/90/180/270: 0.82 / 0.80 / 0.80 / 0.80 / 0.74.

| Part | HD reference | Model before | Status |
|---|---|---|---|
| Head | round dome | flat-topped egg | FIXED: extra dome ring |
| Greaves | stack of gold ribs | plain P block | FIXED: 3 proud P ribs |
| Chest rivets / flank studs / smile | red rivets, V smile | cream crosses, smile | OK (channel S/P as sprite) |
| Shoulder spikes, elbow blades, hand prongs | match | | OK |
| Arms | blue with gold sleeve segment | T + P band | OK |
| Knee | red round knee stud | hex ball | OPEN (small) |
| Torso | smooth rounded V taper | faceted taper | OK at this scale (low-poly style) |
