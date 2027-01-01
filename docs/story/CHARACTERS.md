# OMF:2100 characters (owner notes, story details to come)

- **Steffan Tommas**: the original OMF:2097 manual (MANUAL.DOC, Steffan, lines 191–200) identifies his family with Iolo Colony on Luna (Earth’s Moon), not Ganymede. It gives no royal title. At 17 in 2097, he sees the Ganymede post as a step toward the presidency of WAR.

- Synths **Rekku**, **Rei**, **Zero**: part of the story; playable characters.
- The 6 Tournament Mode player pilots (photo choices for a new Tournament pilot, names provisional P1-P6): selectable in Tournament and Campaign modes (owner; not in the melee/versus roster), they become full characters ("persone a tutti gli effetti") in the story.
  - **P1**: blond man with a scar on the cheek, coat collar (P1.png).
  - **P2**: Asian girl with purple hair (P2.png).
  - **P3**: man with a red bandana (P3.png).
  - **P4**: African woman with a white headband (P4.png).
  - **P5**: synth man, blue skin, white hair (P5.png).
  - **P6**: synth woman, blue skin, pink hair (P6.png).
- Canon story characters (portraits Old-P1..Old-P4.png, the first Tournament player portraits), playable in melee; further story details TBD:
  - **Nick** (Old-P1, sunglasses): "Lottatore estremamente forte e misterioso, dal passato sconosciuto."
  - **Annabelle** (Old-P2, blonde woman): "Modella professionista e pilota di HAR."
  - **Marcus** (Old-P3, long brown hair): "Attore cinematografico e pilota di HAR."
  - **Maya** (Old-P4, green sweater): "La più anziana dei quattro, veterana degli HAR e nostalgica della meccanica tradizionale."

- **Campaign introduction** (N01–N05): Milano Steele, under WAR investigation after Hydra, contacts Raven (under surveillance on Earth); Raven asks Plug McEllis for help. Retired Plug McEllis puts Raven in touch with Dr. Lynn Yarr, who coordinates the investigation with Crystal and Christian. The independent pilot starts aboard the Orion with a standard Jaguar, not their tournament machines.
- **Dr. Lynn Yarr**: replaces the original game's repair professor as the player's chief technician (not a rival, not a pilot). In game she replaces Plug McEllis everywhere in the UI (plug report after Tournament fights, name 'DR. LYNN YARR'), with three expressions (art_source/new_plug_lynn: happy = enhancement / clean win, neutral = narrow win, unimpressed = loss / forfeit / debt). She still speaks Plug's original ENGLISH.DAT lines: **her dialogue is to be rewritten**. Story handover TBD: earlier owner notes had Plug as the mechanic of the first tournament who then retires and introduces Lynn; for now Lynn simply replaces Plug.
- **Imani**: Emirati woman HAR pilot (Imani.png), takes the old 'Dr. Lynn Yarr' opponent slot of the original TRNs (Las Vegas Royale, World Championship) and is the champion of the Desert Storm Championship (UAE); playable in melee (id 24). Bio provisional.
- **Akari**: young Nara pilot (Akari.png: black twin tails, red bows, crimson sailor uniform), opponent only (id 26, Pyros, provisional): mid-rank pilot of the Nara Open and the Katushai Challenge (docs/design/TOURNAMENT_ROSTER.md). HAR, bio and lines are placeholders, not owner lore.
- **Rekku** bio (owner, verbatim): "The first SyntH to pilot a HAR, Rekku fights out of curiosity rather than ambition. Energetic and unpredictable, she explores the sensation of inhabiting a mechanical body, discovering her limits through combat."

## Tournament circuit (owner order)
The player's career starts in **Nara, Japan** (Nara Open). Order: Nara Open, Desert Storm Championship (UAE), Las Vegas Royale (formerly North American Open), Katushai Challenge, WAR Invitational, World Championship. Data in `data/tournaments/omf2100_tournaments.json` (fee, winnings, competitors, difficulty, opponents). Nara Open and Desert Storm opponent lists are PROVISIONAL (original pilots at lower stats). WAR Invitational has no new logo yet (original TRN logo shown).
- **The Doctor** (portrait Doctor.png): secret opponent in one of the tournaments, pilots a **Chronos**.
- Cyberpunk-themed portraits (e.g. Johnny Silverhand, V): bonus NON-playable cameo characters appearing in Tournament Mode. They reference third-party IP (CD Projekt): rename/redesign or get permission before any public release.

Portraits: art_source/portraits (owner's own work).

## Tournament photos (implementation)
- New-pilot photo select offers the 6 owner photos (photo_id 0-5 -> P1-P6) in the HD layout; the original 2D path (--menu-2d) keeps the PLAYERS.PIC photos.

## Melee roster (implementation)
- HD melee pilot select has 18 pilots in an 8-column grid: the 10 originals + Nick, Annabelle, Marcus, Maya (ids 20-23) + Rekku, Zero, Rei (ids 15-17) + Imani (id 24); P1-P6 (ids 11-14, 18-19) are `tournament_only` in the json, data in `data/pilots/omf2100_pilots.json`. Stats, colours, default HAR and bios there are PROVISIONAL placeholders (TODO story). New pilots reuse an original pilot's CPU personality (`ai_profile`: P1->Steffan, P2->Christian, P3->Jean-Paul, P4->Angel, P5->Crystal, P6->Milano, Nick->Christian, Annabelle->Jean-Paul, Marcus->Angel, Maya->Steffan, Rekku->Crystal, Zero->Raven, Rei->Milano) and have no VS pre-fight lines yet.
- The original 2D melee screen (F4 / --menu-2d) keeps the 5x2 grid of the 10 originals; new pilots are only selectable in HD (selected ones still display in 2D).

- Crystal and Christian are twins (Crystal is Christian's twin sister), as confirmed by the original OMF:2097 manual. Shown in both in-game bios.

- **Milano Steele (Angston)** (revision 2027-01-01, owner brief): son of Herbert Angston, a founder of WAR; uses the surname Steele to hide his family. Internationally renowned ex-kickboxer, recruited by Raven into WAR's security division in 2090. Original ending: ambition to become president of WAR and restore its founding ideals (an ambition, not an appointment). 2097: after Kreissack's fall he tries to reform WAR, but Nicoli becomes president and Milano stays in WAR, increasingly marginalised. After Project Hydra he is put under investigation, contacts Raven, and the Campaign begins. He opposes WAR's corrupt leadership, not the corporation: his aim is to restore it. Does not inherit Jean-Paul's research or Ganymede discovery. Open: exact 2100 post, personal responsibilities.
- **Jean-Paul**: market analyst, exceptionally intelligent, strategic, reserved, calculating, ambitious; fascinated by Project Nova's technology and the idea of merging his mind with a perfect artificial body. Original ending: discovers Kreissack's secret underground laboratory on Ganymede (canon). Playable, identity, portrait and stats unchanged. He was never WAR president in this continuity and is no longer the Campaign's initial informant. **Future role pending**; his relation to Hydra and Chimera is unresolved. Do not call him a scientist.
- **Nicoli**: becomes president of WAR in 2097 after Kreissack's fall (board backing); remains president in 2100.
