# HAR 3D model research (Phase 0)

Status: **initial pass, 2026-12-22. Licenses NOT yet verified from the source pages** — the web-extract tool was unavailable, so only search-result snippets were read. Nothing below may be committed or used until verified.

| HAR | Author | Source | Format | License (as seen) | Rig/anim/tex | Suitability |
|---|---|---|---|---|---|---|
| Jaguar (3D-print, posed) | JoranK3D | https://www.thingiverse.com/thing:4540000 | STL | unknown, to verify | none | Reference geometry only; print-oriented mesh |
| Jaguar (separated parts) | JoranK3D | https://www.thingiverse.com/thing:4540020 | STL | unknown, to verify | none | Best candidate for proportion reference; separate limbs |
| Pyros | JoranK3D | https://www.thingiverse.com/thing:4540066 | STL | unknown, to verify | none | Later |
| Jaguar, Shadow, Thorn, Pyros, Electra, Flail, Nova, Shredder, Katana | LayeredPortal | https://cults3d.com/en/3d-model/game/one-must-fall-2097-jaguar (+ siblings) | STL (paid, US$4.49) | "CULTS PU No AI", 3D printing usage only | none | **Not usable**: paid, personal-use license, no redistribution |
| Jaguar | TwilightPenguin | https://sketchfab.com/3d-models/jaguar-3f0e096 | FBX/Sketchfab | to verify; page states texture missing | unknown | Probably a different "Jaguar" (not OMF); check |
| Jaguar | Anees Animates | Sketchfab 73d82c3 | – | – | – | Realistic muscle model, **not OMF** |
| OMF-2097-Remastered (HD frames rendered from Blender models) | Jared-woodruff (+forks) | https://github.com/Jared-woodruff/OMF-2097-Remastered | repo + NOTICE.md | to verify | repo says robots rendered in Blender from "the same models" | **Key lead**: check whether the Blender models are published and under what license |

## Dey models (best lead, downloaded 2026-12-22)
- Author: Attila "Dey" Deák (http://dey-animation.com/), via the Sidnify OMF remix video credits.
- Contents: Jaguar, Nova, Electra as **Maya binary .mb** (Maya 2024) with rig, plus PBR textures (Jaguar PNG, others EXR).
- License: **CC BY-NC-SA 4.0** (license file inside the archive). Usable for a free, non-commercial fan game with attribution; derived models must stay CC BY-NC-SA. Code license (MIT) is unaffected.
- Blocker: Blender cannot read .mb. It needs a conversion to FBX/glTF in Maya (author or someone with Maya), or a request to the author for FBX.
- Stored locally only in reference/local/dey-models (git-ignored) until the conversion is done and attribution is in place.

## Next steps
1. Read each source page in a browser and record the exact license text.
2. Inspect OMF-2097-Remastered NOTICE.md and its "how" doc for model availability.
3. Search forums (omf2097.com, wiki.omf2097.com), Archive.org, Blender community.
4. If no redistributable model exists: reconstruct Jaguar from original sprites (needs locally supplied data) per spec §7–8.
