# Speaker dialogue box (plug report, Dr. Lynn Yarr)

The box sizes to its text: `HoloLayout.dialogue_size(text, adv, cell_h, max_w)` wraps the text at the
maximum width (`plug_report.DLG_MAX_FRAC` = 58% of the screen, never past the right edge), then
narrows the box to the narrowest width that keeps the same line count, so a short line gives a
small box and a long one never gets taller than needed. Padding 5 x 4 logical px.

Anchoring (plug_report `_draw_hd`): a rigid `HoloLayout` (split_x huge, split_y 0) so the box is never
stretched on wide screens; left edge at logical x 86 (right of Lynn's portrait), bottom edge at 198;
name tag `DR. LYNN YARR` sits above the box's top-left. Longest Lynn line is slot 2 (155 chars), shortest
slot 7 (61). Tests: `tests/unit/test_dialogue_box.gd`. Only the plug report uses this box style; the newsroom
text bar and VS pre-fight box have their own fixed layouts.
