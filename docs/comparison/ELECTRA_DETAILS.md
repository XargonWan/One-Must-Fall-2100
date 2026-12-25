# Electra: rebuild to match the sprites

Method as in JAGUAR_DETAILS.md: `har_sheet.py electra build/electra/mech out.png 0,3,5,10` (sprite | HD | model |
50% blend | channel diff). HD art is local reference only. The original sprite is the authority. Bones are
unchanged. The old `electra_tune.json` group fit is dropped: it moved and scaled whole parts off the sprite, so
the measured numbers in `electra_parts.py` now rule.

| Sprite / HD feature | Model part | Match by eye |
|---|---|---|
| Crown: cream V horns, red V under them, gold face plate | `crown`, `face` | yes (front/back) |
| Cream torso, blue faceted chest triangle proud of it | `body`, `chest_t` | yes. Body made thinner (side x +5.5..-10) |
| Lower cream V in two halves with the 1-col slit, in front of the thighs | `pelvis_v` (mirrored halves) | yes (f00); edge pixels still magenta in the diff |
| Shoulder spikes, cream arms, red bolt forearms/spear hands | `fin`, `arm_rod`, `fore_rod`, `bolt` | yes |
| Red legs as the outer bands beside the V, then separate legs with a 1-col gap | `thigh`, `shin` (old `leg_fin` merged in) | yes (f00/f10) |
| Splayed claw feet: one point forward, one back, one straight down | `toe0-2` thin spikes from the ankle | yes (side) |
| Back: blue triangle with red neck patch | `chest_t` back face, crown | mostly: the red patch under the crown is small in the model |

Open: the 54 deg and side views still show ~13% sprite-only / ~24% model-only pixels on the side (body depth vs
the sprite's flat shading). The red neck patch at the back is undersized. Colour error comes mostly from the
pre-rendered shading against flat colours.

In game: the blank strips from the interrupted run (4-13 KB PNGs) were an environment problem, not the model.
The Wayland session was not rendering overnight, and a Katana strip taken at the same time was blank too. With
the display back, the same scripts produce normal screenshots.
