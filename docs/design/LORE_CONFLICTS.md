# Lore conflicts: owner lore draft vs OMF 2097 and our canon

Audit of the owner's OMF 2100 lore draft (recap document, Italian) before anything from it enters the game.
Owner rule: if something CLASHES with the official OMF 2097 lore, report it BEFORE adding it; descriptions rely on the
ORIGINAL lore plus what is already decided canon in our lore. Nothing from the draft has been added to the game yet.

Sources checked: local original data (ENGLISH.DAT strings, MANUAL.DOC, NORTH_AM/KATUSHAI/WAR/WORLD.TRN dumped with
`TrnFormats`), `reference/openomf-upstream` (`pilots.c`, `cutscene.c`, `vs.c`), our `data/story/prologue.json`,
`data/pilots/*.json`, `data/tournaments/*.json`, `docs/story/CHARACTERS.md`, `docs/design/*`. ENGLISH.DAT ids are
the zero-based string ids used by `OmfLanguage.get_text`. Severity: HARD = contradicts a fact, SOFT = needs wording or a
decision, NAME = spelling. Original data stays git-ignored; short quotes only.

## A. Draft vs original OMF 2097

| # | Sev | Draft says | Original says (source) | Suggested resolution |
|---|---|---|---|---|
| A1 | RETRACTED | (owner, 2026-12-26) The 2100 Arcade is a NEW Arcade set three years AFTER 2097; it is not the 2097 Arcade and does not have to end on Kreissack or use random order. The comparison was based on a wrong premise. | - | No conflict. The 2097 Arcade (ending on Kreissack in Nova) stays what the faithful 2097 replica does; the 2100 Arcade story (stage 9 Rekku, stage 10 Chimera) is its own chapter. Open point only: how the game presents both (see B5) |
| A2 | RETRACTED | (owner, 2026-12-26) The 2100 Arcade is a NEW Arcade set three years AFTER 2097; it is not the 2097 Arcade and does not have to end on Kreissack or use random order. The comparison was based on a wrong premise. | - | No conflict. The 2097 Arcade (ending on Kreissack in Nova) stays what the faithful 2097 replica does; the 2100 Arcade story (stage 9 Rekku, stage 10 Chimera) is its own chapter. Open point only: how the game presents both (see B5) |
| A3 | SOFT | Raven was already complicit in WAR/Kreissack clandestine operations (continuity of 2099-2100 plot) | MANUAL.DOC: Raven is Kreissack's bodyguard but 'believes Kreissack is an ambitious fool' and wants an assassin to hit him; ENGLISH.DAT 971 'Once I win, Kreissack will die' | Say Raven served WAR/Kreissack and later Nicoli, but never loved Kreissack; do not make him a loyal accomplice |
| A4 | SOFT | SyntH are a brand-new life form (2099); a SyntH colony is a new off-world society, location open | Angel ending (ENGLISH.DAT 1000): non-human network on Ganymede, 'I am their leader for our moon. They call it Ganymede... they will perish'. Ganymede is WAR's colony prize (manual, Flail = colonisation model) | Treat Angel's ending as one non-canon ending (no canonical winner) OR as a precursor hint; do NOT put the SyntH colony on Ganymede; ask owner |
| A5 | SOFT | Before HARs, fights were human; Cosette 2082 accident made 'separating pilot from machine' necessary; neural interface enters then | MANUAL.DOC: first HAR prototypes active 2009, operated by a single human whose brain controls the robot 'via remote', 'no danger to the pilot'; The Arena (humans INSIDE 10-15 m frames) was the sport 15 years earlier, Cossette crippled there | Our prologue p5-6 has the same wording. Re-word: the Arena frames (not HARs) carried people inside; HARs existed from 2009 as remote industrial machines; after 2082 the sport moved to HARs |
| A6 | NAME | 'Cosette' (one s) | ENGLISH.DAT 28 'Cossette', TRN 'Cossette', our prefight lines 'Cossette Akira', tournaments | Use 'Cossette' everywhere; fix prologue (see B1) |
| A7 | NAME | Pilot list uses 'Jaquline', 'Eva', 'Ice Man', 'Jean-Paul' | TRN names: 'Jaqouline', 'Eva O'Ryan' AND 'Eva Earlong' (two pilots), 'ICEMAN', 'Jean Paul' (TRN) / 'Jean-Paul' (ENGLISH.DAT 25) | Use TRN spellings; Eva must be disambiguated (O'Ryan: Katushai/World; Earlong: WAR Invitational secret/World secret) |
| A8 | INFO | 'Gli altri piloti' list has Nicoli/Ian as new characters with no origin | Nicoli and Ian Tavares are ORIGINAL TRN pilots: Nicoli = WAR Invitational enemy 1 (Shadow) and World secret (Nova); Ian Tavares = World Championship enemy 1 on Nova (HAR 10) | Keep; use the original facts (Ian is top ranked of the World Championship, flew Nova) |
| A9 | SOFT | Tournaments of 2097 Tournament mode are placed in 2099 (Katushai, WAR Invitational, North American Open) | TRN descriptions: North American Open 'wrestle the North American title from the two time world champion, Raven'; Katushai = 'militant country' (not Japan); WAR Invitational 'second only to world champion' | Compatible. Keep Katushai location undefined (militant country), keep Raven two-time world champion |
| A10 | SOFT | Kreissack 'partecipa al torneo' of 2097 | Manual: ten applicants fight for Ganymede; Kreissack (103, President of WAR) is not an applicant, he is the secret final challenger in Nova | Say Kreissack faced the winner after the tournament, inside Nova |
| A11 | INFO | 2097 winner is never named | Each pilot has own ending (ENGLISH.DAT 993-1002, 1003-1008); every ending has that pilot winning | Consistent with 'no canonical winner'. But do not let one ending leak in as fact (e.g. Jean-Paul president 2098 coincides with no ending; keep it as OUR choice) |
| A12 | RESOLVED | Dr. Lynn Yarr is the technical lead, never a pilot | NORTH_AM.TRN and WORLD.TRN have 'Dr. Lynn Yarr' as an opponent pilot (HAR 0 / Gargoyle) | Already decided: her pilot slot goes to Imani (`omf2100_tournaments.json rename`). Keep |

## B. Draft vs OUR canon (repo)

| # | Sev | Draft says | Our canon (source) | Suggested resolution |
|---|---|---|---|---|
| B1 | SOFT | 2099: Plug retires; at the start of 2100 he is already retired; Lynn is present from the start | `prologue.json` ch. 2099 'Passing the Torch': 'Veteran mechanic Plug McEllis began working alongside Dr. Lynn Yarr ... Together they prepared for the upcoming tournament season'. Prologue also spells 'Cosette Akira' | Add one prologue line (Plug retires after the handover) or word the codex as 'handed over in 2099, retired by 2100'. Fix Cosette spelling in prologue |
| B2 | HARD | Rekku, Rei, Zero are unlocked by completing Arcade; Arcade roster excludes them | `CHARACTERS.md` + `omf2100_pilots.json`: Rekku (15), Zero (16), Rei (17) are playable in melee from the start | Add an `unlock` flag (Arcade clear) or keep them selectable and only hide them from the Arcade opponent pool. Owner decision |
| B3 | SOFT | Ian becomes 2099 champion (no mention of his defeat) | Canon: Ian Tavares was BEATEN by an unnamed winner (the player of the previous chapter); never named, never 'reigning champion' (`prefight_lines.json` ian_tavares/pairs) | Add 'later beaten by an unnamed challenger' to the codex page; no pilot may claim the win |
| B4 | SOFT | 2100 calendar: Nara, Desert Storm, Las Vegas Royale, North American Open (separate), World. Katushai/WAR Invitational are 2099 events | `omf2100_tournaments.json`: Nara Open, Desert Storm, Las Vegas Royale (= formerly North American Open, same event), Katushai Challenge, WAR Invitational, World Championship, all in the 2100 season | Pick one: LVR = renamed NAO (ours, 6 events) or NAO stays separate (draft, 5 events without Katushai/WAR). Draft's own line says the calendar is still to consolidate |
| B5 | RESOLVED | Kreissack dead; his body found, announced by news | Same in prologue ('body ... outside the NOVA laboratories'). But `prefight_lines.json` has a live Kreissack pilot ('They found a body outside NOVA. Are you sure it was mine?', pair '*' vs kreissack: 'Kreissack is dead. Who's in that HAR?') and ArcadeRun ends on him | Owner: Kreissack lines/ending belong to the 2097 replica; for 2100 they will be examined and rewritten when the 2100 Arcade is built (ROADMAP). |
| B6 | SOFT | 'Esclusivamente tre modalita': Arcade, Tournament, Career | Menu has Arcade, Versus, Training, Tournament, Story, Codex (`docs/design/TRAINING.md`, `STORY.md`, `CODEX.md`); Career not started | Say: three STORY modes; Versus and Training are utility modes. Career name pending |
| B7 | SOFT | Roster table lists 'P4' as a pilot, no P1-P3/P5/P6 | P1-P6 are tournament photo placeholders, `tournament_only`, hidden from melee/versus (`CHARACTERS.md`); Nick/Annabelle/Marcus/Maya are the old P1-P4 art | Drop 'P4' from the lore table; P1-P6 become full characters only when the owner names them |
| B8 | INFO | Jester is the secret Tournament fighter (3 consecutive Perfects, once per entry) | `CHARACTERS.md`: The Doctor (Chronos) is a secret opponent in one tournament; codex events already use 'flawless' (3 perfect) unlocks | Two secret opponents is fine; do not reuse the same trigger without telling the owner |
| B9 | INFO | Jester 'inspired by Kefka Palazzo' | Skill/ASSET_LICENSES rule: third-party IP needs redesign/permission (like Cyberpunk cameo portraits) | Inspiration only, no copied name/story; keep note out of in-game text |
| B10 | INFO | Document embeds openai-hosted images (Old-Games.RU screenshots, ModDB OMF Destiny, World Anvil, GetYourGuide, NASA/Krispmedia) | Licensing gate: only owner art or licensed assets | Ignore every image link; they are not ours to use |
| B11 | OK | Kreissack 'il maggiore', Jean-Paul/Nicoli roles | SUPERSEDED 2027-01-01: prologue now says Nicoli president from 2097, no coup, Jean-Paul never president (see REVISION_2027-01-01.md). Other items match ( Raven released by WAR, Rekku first SyntH, Nara first) | No conflict: confirmed consistent |
| B12 | SOFT | Act IX: WAR council meeting 'alla presenza di Jean-Paul' | Same document: Jean-Paul expelled from WAR and under investigation. SUPERSEDED 2027-01-01: the investigated WAR officer is Milano Steele; Jean-Paul held no WAR office | Internal inconsistency in the draft: Jean-Paul cannot sit in the WAR council in Career; ask owner (maybe a flashback or 'former board member') |
| B13 | SOFT | New HARs Kraken, Pulse, Scorpion, Korean taekwondo HAR (name pending); Chimera/Hydra secret | None in repo (11 HARs only, Nova normal pilot HAR). Names do not clash with 2097 (manual mentions Mantis and Omega only as Ibrahim designs) | OK; keep Chimera/Hydra out of the codex until revealed |

No other contradictions found: Kreissack dead, Raven released by WAR (controversial), Jean-Paul coup and Nicoli, SyntH distrusted or
curious with Rekku first, Nova a normal pilot-controlled HAR, season opens in Nara, Lynn replaces Plug, Imani Desert Storm
champion, Cosette 2082 accident, Devroe 2092 shuttle, Shirro's plan: all match.

## C. Arenas (locations)

Original arenas (ENGLISH.DAT 56+id name, 66+id description; ARENA<id>.BK; music arena<id>.ogg; upstream `vs.c`):

| id | Name | Original description |
|---|---|---|
| 0 | Stadium | 'This is where the W.A.R. machines get their first testing. The general public is invited to view the event.' |
| 1 | Danger Room | 'This was W.A.R.'s first danger arena. Combatants must avoid the dangerous spikes.' |
| 2 | Power Plant | 'Built inside a 21st century lightning receptive power plant, the walls deliver quite a shock.' |
| 3 | Fire Pit | 'The ultimate test, computers project holographic spheres that, when hit, ignite fireballs under your enemy's feet.' |
| 4 | The Desert | 'Stay on your toes and dodge the attacks of the fighter jets to survive in the Desert.' |

Our own data adds NO new fight arena yet. New 2100 locations exist only as tournament venues in
`data/tournaments/omf2100_tournaments.json` (they reuse the original BK/arena set): Nara, Japan (Nara Open; draft: announced near
Todai-ji), United Arab Emirates (Desert Storm Championship, skyline), Las Vegas, USA (Las Vegas Royale, formerly North American Open,
original TRN backdrop NORTH_AM.BK), Katushai (original: 'militant country', location undefined), WAR Invitational (no new logo,
WAR.BK), World Championship (WORLD.BK). Tournament fights pick a random arena 0..4.

## D. Pilots roster

Originals (ENGLISH.DAT 20-30, bios 135-144; stats/colours `pilots.c`; HAR chosen freely, Kreissack always Nova): Crystal 5/16/9 (twin of Christian, 23,
Devroe), Steffan 13/9/8 (17), Milano 7/20/4 (35, Angston family, hired by Raven 2090), Christian 9/7/15 (23), Shirro 20/1/8 (73, head of PR, idea of the
tournament), Jean-Paul 9/10/11 (27, market analyst), Ibrahim 10/1/20 (48, Jaguar designer), Angel 7/10/13 (unknown), Cossette 14/8/8 (39, Electra
co-designer), Raven 14/4/12 (26), Kreissack 16/15/16 (non-playable boss, id 10).

OMF:2100 (`data/pilots/omf2100_pilots.json`): P1 (11, Jaguar, tournament-only), P2 (12, Thorn, t-o), P3 (13, Electra, t-o), P4 (14, Shredder, t-o),
P5 (18, Pyros, synth man, t-o), P6 (19, Gargoyle, synth woman, t-o); Rekku (15, Katana, bio owner-written, not provisional), Zero (16, Shadow,
provisional), Rei (17, Chronos, provisional); Nick (20, Jaguar), Annabelle (21, Thorn), Marcus (22, Electra), Maya (23, Shredder) with owner one-line
bios; Imani (24, Gargoyle, provisional). Art (art_source/portraits) also exists for TRN pilots (Ariel, Bethany, Bruce, Eva O Ryan, Ian Tavares,
Jack, Jacob, Jahrod, James, Jaqouline, Killian, Marissa, Nathaniel, Nicoli, Prince Vassar, Rolland, Scarlet, Selenna, Steel Claw, Iceman),
plus The Doctor, Jester, Plug McEllis, Major Kreissack (untracked), Johnny Silverhand and V (third-party IP cameo).

Major Kreissack: Hans Kreissack, age 103, President of WAR, 'Major'; created Katana (2078); ran the Nova Project for two years (human brain into
an artificial body); Iron Fist killed Dr. Devroe and wife on his order (ending 993/996); body found at 18:00 in a garbage bin outside the Nova
laboratories, scientists dead in a fire, records destroyed (ending 992). Bio line ENGLISH.DAT 145 is a placeholder ('Boss guy's description').
Prologue ch. 2097 matches.

Plug McEllis: Team Chief of the player's repair crew ('Plug' McEllis, MANUAL.DOC intro), gruff older mechanic who calls the pilot 'kid'; his
post-fight lines are ENGLISH.DAT 587-605 (mentions his wife and 'if I was younger'). Our canon: Lynn Yarr replaces him in the UI
(`lynn_lines.json`, same 19 slots); prologue: works with Lynn in 2099. No bio exists in the original.


## Decision 2027-01-01: Milano replaces Jean-Paul in the Campaign role (owner brief, Lore Bible v0.7)
- Supersedes: B11/B12 above and the earlier 'Jean-Paul president 2098 / Nicoli coup 2100' prologue; Jean-Paul as the Campaign informant (N01-N04); his 'former president' Arcade pre-fight lines.
- New canon: Nicoli president since 2097; Milano Steele (Angston) reformer, marginalised, investigated after Hydra, contacts Raven (under surveillance on Earth) -> Plug McEllis -> Dr. Lynn Yarr. Crystal/Orion/investigation sequence unchanged. Hydra's final battle stays on Earth.
- Jean-Paul unchanged as a distinct playable pilot; Ganymede lab canon kept.
- Open: Jean-Paul's future role; Jean-Paul/Hydra/Chimera relation; Milano's exact 2100 post; Raven's status (prologue scene 22 says WAR released him, Campaign says he is under surveillance and cannot leave Earth); no WRDE NEWS texts exist in the repo; prologue scene 21 image (prologue_23) still shows Rekku.
