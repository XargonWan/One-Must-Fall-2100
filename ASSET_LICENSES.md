# Asset provenance and licensing

Rule: nothing is committed to `assets/` or `art_source/` unless its row below says **redistributable = yes** and links the evidence.

| Asset | Path | Origin | License | Redistributable | Evidence |
|---|---|---|---|---|---|
| Dey HAR models (Jaguar, Nova, Electra) | not committed yet | Attila "Dey" Deák | CC BY-NC-SA 4.0 | yes, non-commercial + attribution + share-alike | license file in the archive |
| Menu music: OMF 2097 main theme remix | not committed | Sidnify (remix); composer Kenny Chow (original) | **none stated** | **UNLICENSED, local placeholder for concept builds only** (assets/audio/unlicensed, git-ignored); permission needed from Sidnify, and the original composition is owned by the original rights holders | YouTube description |

Decision 2026-12-22: Dey models (CC BY-NC-SA, Maya) not used; all HARs are rebuilt in-house.
Research on external models: `docs/HAR_MODEL_RESEARCH.md`.

## Takedown / concerns
All assets are provisional and not final. If you believe your work is used improperly, open an issue on this repository to request removal or to discuss it with the developers.

## Original OMF:2097 music and sound effects (placeholder)
- Source: user's local copy of OMF:2097 (freeware since 1999, released by Epic MegaGames). Freeware status covers free distribution of the game as a whole; it is not an explicit license for extracted assets in other projects.
- Decision (project owner): use the original music (.PSM) and sounds (SOUNDS.DAT) as placeholders for early builds, to be replaced later.
- Handling: extracted at build/dev time from `reference/omf2097-data/` into git-ignored `assets/audio/unlicensed/`; not committed to the public repo until a clear redistribution permission exists.
