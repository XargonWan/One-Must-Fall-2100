# Tournament rosters (OMF:2100 circuit)

## How OMF:2097 builds a tournament (verified in the TRN data)
- A TRN holds a fixed list of opponents. **List position = rank**: the first ranked entry is rank 1 (the
  champion, the player starts at the bottom and climbs), secret opponents (`secret=1`) come after the
  ranked ones and are not counted. Each entry has power / agility / endurance, upgrades, a HAR (255 =
  buys a random one) and money.
- The same pilots reappear in several TRNs: stronger tournaments list them with higher stats and a
  different rank (Crystal 20 / 27 / 42 / 52 total in Desert / Las Vegas / WAR / World, rank 3 / 2 / 4 / 11).
  A pilot is never listed twice in one tournament. Ranks follow the stat totals only loosely (Las Vegas:
  Raven 25 is rank 1, Crystal 27 rank 2).

## What OMF:2100 adds (data/tournaments/omf2100_tournaments.json, `TournamentRun._apply_edits`)
- `identity`: HAR, 3 paint colours and gender of an OMF:2100 pilot, applied in every tournament.
- per-tournament `edits`: set `stats` [power, agility, endurance] of a pilot, optionally move him behind
  `after`; a new pilot is cloned from a `template` TRN opponent (money, upgrades, AI quirks) and inserted.
  Rank = position. `competitors` must equal the ranked count (tested).

## Tables (power/agility/endurance, total)
| Tournament | Imani | Akari |
|---|---|---|
| Nara Open (7) | not present (she is the champion of the harder Desert) | rank 4: 3/3/2 = 8 (Milano 9 above, Jean Paul 6 below) |
| Desert Storm (8) | **rank 1**: 8/11/6 = 25 (Jack 21, Crystal 20 next) | - |
| Las Vegas Royale (11 + 4 secret) | rank 3: 7/13/6 = 26 (behind Raven 25, Crystal 27) | - |
| Katushai (13 + 3 secret) | rank 9: 8/13/7 = 28 | rank 6: 9/9/7 = 25 (behind Marissa 26) |
| WAR Invitational (12 + 3 secret) | rank 11: 9/14/7 = 30 | - |
| World Championship (28) | rank 22: 12/18/10 = 40 (unchanged TRN values) | - |

Imani's totals grow 25 / 26 / 28 / 30 / 40 along the circuit (tested). Imani flies the Gargoyle (HAR 8)
everywhere (her pilot-data HAR); before, the Lynn slot used the Jaguar in the NORTH_AM based lists and
her stats (21 total) were below Jack's.

## Guesses (owner to confirm)
- Akari has no entry in the lore bible (v0.6/v0.7). HAR **Pyros (3)** is our pick: unused by the other
  opponents of Nara Open and not among Katushai's fixed HARs (Katushai's random-HAR opponents may still
  roll it), and it fits her red look. Colours red / near-black / rust come from her portrait; the AI
  profile is Milano's. Bio and the two pre-fight lines are provisional placeholders.
- Akari's ranks and stats ("mid rank") and Imani's climb values are our choice following the 2097 pattern above.
- Imani is not in Nara Open (the tournaments are ordered by difficulty; a Desert champion would not
  fight the beginner event).
- Saves made before this change in Nara Open, Katushai, Las Vegas or WAR lose the per-opponent progress
  (the list changed length, so index based progress cannot be mapped; `from_slim` starts the opponents fresh).

Dev dump of every built tournament: `godot --headless --path . -s tools/dev/dump_tournaments.gd`.

## Portraits
Akari is an opponent only (`opponent_only` in omf2100_pilots.json): `akari_vs.png` only, no melee crops.
Jacob's new mugshot (art_source/portraits/Jacob.png) replaced `jacob_vs.png`, the only crop he has
(tournament list, VS, fight HUD, mechlab). Rebuild only chosen pilots with
`build_pilot_portraits.py --pilot=jacob,akari`.
