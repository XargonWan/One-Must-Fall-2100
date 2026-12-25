#!/usr/bin/env python3
"""Writes a steps.json for run_original.py: menus -> 2-player match (P1 Pyros, P2 Pyros, Stadium) -> recorded moves.
    python3 make_steps.py moves out.json     # idle, walk, jab, kick, crouch, jump, forward punch/kick, P656, P525, K
    python3 make_steps.py fire out.json      # P525, P656, P6, K(flame), P65656, P25258 (flame/jet specials)
Keys are xdotool names (OpenOMF defaults): P1 arrows + Return (punch) + Shift_R (kick); P2 WASD-ish + Control_L / Shift_L.
Menu: Return, Down (TWO PLAYER), Return, P1 pilot Return, P2 pilot Control_L, HAR grid P1 Right x3 = Pyros, P2 'a' once
(P2 starts on Electra) + Return/Control_L, then the arena VS screen: wait ~14 s until FIGHT is over.
"""
import json, sys
kind, out = sys.argv[1], sys.argv[2]
S = [["sleep", 9], ["key", "Return"], ["sleep", 2], ["key", "Down"], ["sleep", 0.5], ["key", "Return"], ["sleep", 2],
     ["key", "Return"], ["sleep", 1.5], ["key", "Control_L"], ["sleep", 2],
     ["keys", ["Right", "Right", "Right"]], ["key", "a"], ["key", "Return"], ["sleep", 1], ["key", "Control_L"], ["sleep", 7],
     ["key", "Return"], ["sleep", 14], ["shot", "start"], ["rec", kind], ["log", "idle"], ["sleep", 6 if kind == "moves" else 2]]
t = 0.14
def tap(k): return ["key", k, t]
def act(name, steps, wait=1.5):
    S.append(["log", name]); S.extend(steps); S.append(["sleep", wait])
if kind == "moves":
    act("walk_fwd", [["down", "Right"], ["sleep", 0.8], ["up", "Right"]])
    act("walk_back", [["down", "Left"], ["sleep", 0.8], ["up", "Left"]])
    act("jab", [["key", "Return"], ["sleep", 0.8]])
    act("kick", [["key", "Shift_R"], ["sleep", 0.8]])
    act("crouch", [["down", "Down"], ["sleep", 1.0], ["up", "Down"]])
    act("jump", [["key", "Up"], ["sleep", 1.2]])
    act("fwd_punch", [["down", "Right"], ["key", "Return"], ["up", "Right"], ["sleep", 0.8]])
    act("fwd_kick", [["down", "Right"], ["key", "Shift_R"], ["up", "Right"], ["sleep", 0.8]])
else:
    act("P525", [tap("Down"), ["sleep", 0.12], ["down", "Down"], ["sleep", 0.05], tap("Return"), ["up", "Down"]], 3.5)
    act("P656", [tap("Right"), ["sleep", 0.12], ["down", "Right"], ["sleep", 0.05], tap("Return"), ["up", "Right"]], 4.5)
    act("P6", [["down", "Right"], ["sleep", 0.05], tap("Return"), ["up", "Right"]], 3.5)
    act("K_flame", [["down", "Right"], ["sleep", 0.05], tap("Shift_R"), ["up", "Right"]], 3.5)
    act("P65656", [tap("Right"), ["sleep", 0.1], tap("Right"), ["sleep", 0.1], ["down", "Right"], ["sleep", 0.05], tap("Return"), ["up", "Right"]], 4.5)
    act("P25258", [tap("Down"), ["sleep", 0.1], tap("Down"), ["sleep", 0.1], tap("Down"), ["sleep", 0.1], ["down", "Up"], ["sleep", 0.05], tap("Return"), ["up", "Up"]], 5)
S += [["log", "end"], ["stop"]]
json.dump({"steps": S}, open(out, "w"))
