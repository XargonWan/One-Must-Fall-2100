# Tournament new pilot: step order and on-screen keyboard

## Step order (owner)
NEW PILOT: CHARACTER (photo P1-P6, `--mechlab-menu=photo`) -> NAME (`--mechlab-menu=name`) ->
DIFFICULTY -> TOURNAMENT. Logic: `NewPilotFlow` (src/modes/new_pilot_flow.gd), pure and unit-tested.
ESC/BACK: character -> mechlab menu, name -> character, difficulty -> name.
Name rules (keyboard and OSK): upper case A-Z 0-9 and space, max 16, non-blank to confirm.

## On-screen keyboard (HoloOsk, src/ui/holo_osk.gd)
- `needs_osk(platform_flags, has_touch, has_keyboard, joypad)`: always on Android and Steam Deck;
  elsewhere only with touch/gamepad and no physical keyboard seen (a real key press hides it).
- `--osk=on|off|auto` (default auto). Desktop test: `-- --osk=on`.
- Android: first choice is the system keyboard (`DisplayServer.virtual_keyboard_show(text, rect, DEFAULT, 16, ...)`,
  hidden on confirm/leave); key events arrive as normal key events. If unavailable, the holo grid is used.
- Steam Deck (detected by env `SteamDeck=1`/`SteamOS=1` or `steamos` in /etc/os-release): holo grid
  (works in Gaming and Desktop mode; the name field is custom-drawn, so Steam's own OSK is not triggered).
- Controls: d-pad/stick-less d-pad moves, A types, B backspace, X space, Start confirms; mouse/touch taps keys.
  The touch-controls overlay is suppressed while the OSK is open.
- Not offered: shift/symbols, because names only allow A-Z, 0-9 and space.

## Verification
Verified: unit tests (`tests/unit/test_new_pilot_osk.gd`) for step order, back navigation, name rules, policy,
grid navigation, layout; wayland screenshots at 1366x768 and 2400x1080 with `--osk=on`.
NOT verified on hardware: real Android phone (system keyboard call, touch taps) and Steam Deck (detection, d-pad/A/B/Start).
