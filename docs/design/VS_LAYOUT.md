# VS pre-fight screen layout (HD holo)

Source of truth: `VsLayout.hd_layout()` in `src/presentation/vs_layout.gd` (unit test: `tests/unit/test_vs_layout.gd`).

- No frames around the HARs. The two 3D HARs stand at 30% / 70% of the width (mirrored, facing each other),
  texture height 60% of the screen (capped by 46% of the width), shared floor line.
- VS sits between the robots at chest height; Rekku // Jean-Paul text under it; FIGHT button below.
- Portraits on the OUTER side of each robot (top-left / top-right); small PLAYER 1 / OPPONENT tag, name and HAR
  name under the portrait, aligned outward.
- Dialogues: no outer container. One centred column (<= 54% width), each phrase keeps its own bordered bubble with
  the speaker tag; player bubble left of centre, opponent bubble right (staggered). In 2-player mode the column sits above the ARENA panel.
- Touch controls / BACK / OK stay in the corners. Checked at 2400x1080, 1920x1080, 1280x800, 1024x768.
- Other screens with similar boxed layouts (not changed): melee_select.gd (HAR select panels), tournament screens using `HoloUi.quote_fields`.
