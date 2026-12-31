# Tournament selection with tabs (mechlab, HD)

The TRNSELECT step (ENTER/NEW TOURNAMENT, and the new-pilot TOURNAMENT step) draws one tab per
tournament over a single content panel (`src/presentation/trn_tabs.gd`, `_hd_trnselect` in
`scenes/tournament/mechlab.gd`). The 2D/original 2097 drawing path is untouched.

- Tabs: equal width, fully inside the screen at every aspect (label shrinks, never clipped);
  short labels from `TrnTabs.short_name` (full name stays the panel title). Active tab: filled,
  glowing, joined to the panel; others dimmed. The new-pilot step has a leading NO TRN tab.
  There is no lock state in the tournament data, so no lock glyph yet.
- Input: LEFT/RIGHT (wrap-around, as before), gamepad L1/R1, click/tap a tab; the panel SELECT
  button (or the console SELECT / ENTER) enters. Signals, data and flow unchanged.
- Content: art left (aspect kept, >= 12 px below the tabs), right: title, description (fitted),
  FEE / WINNINGS / COMPETITORS / DIFFICULTY rows, SELECT. Body text is brighter green.
- Test: `tests/unit/test_trn_tabs.gd`. Screenshots: `--mechlab-dev-pilot --mechlab-menu=trnselect --trn-index=N`.
