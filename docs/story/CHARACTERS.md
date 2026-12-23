# OMF:2100 characters (owner notes, story details to come)

- Synths **Rekku**, **Rei**, **Zero**: part of the story; playable characters.
- The 4 Tournament Mode player pilots: playable, they become full characters ("persone a tutti gli effetti") in the story.
- Dr. Lynn Yarr: replaces the original game's repair professor as the player's chief technician (not a rival).
- **The Doctor** (portrait Doctor.png): secret opponent in one of the tournaments, pilots a **Chronos**.
- Cyberpunk-themed portraits (e.g. Johnny Silverhand, V): bonus NON-playable cameo characters appearing in Tournament Mode. They reference third-party IP (CD Projekt): rename/redesign or get permission before any public release.

Portraits: art_source/portraits (owner's own work).

## Melee roster (implementation)
- HD melee pilot select has 17 pilots: the 10 originals + P1-P4 (ids 11-14) + Rekku, Zero, Rei (ids 15-17), data in `data/pilots/omf2100_pilots.json`. Stats, colours, default HAR and bios there are PROVISIONAL placeholders (TODO story). New pilots reuse an original pilot's CPU personality (`ai_profile`: P1->Steffan, P2->Christian, P3->Jean-Paul, P4->Angel, Rekku->Crystal, Zero->Raven, Rei->Milano) and have no VS pre-fight lines yet.
- The original 2D melee screen (F4 / --menu-2d) keeps the 5x2 grid of the 10 originals; new pilots are only selectable in HD (selected ones still display in 2D).
