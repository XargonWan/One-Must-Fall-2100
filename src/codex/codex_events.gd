## CODEX unlock rules (docs/design/CODEX.md 'Unlock rules'): game points call `CodexEvents.emit(event, params)`;
## the PURE `evaluate` matches data/codex/unlocks.json rules (filters with operators, cumulative counters)
## and returns the newly unlocked ids; `emit` persists them in CodexData's state and queues a toast title.
class_name CodexEvents
extends RefCounted

const RULES_PATH: String = "res://data/codex/unlocks.json"
const EVENTS: PackedStringArray = ["match_won", "match_lost", "arcade_stage_cleared", "arcade_completed", "tournament_won",
	"tournament_round_won", "pilot_met", "arena_visited", "har_used", "perfect_streak", "secret_fight"]
const OPS: PackedStringArray = [">=", "<=", "==", ">", "<"]

## Titles waiting for the toast (CodexToast.show_pending drains it outside matches).
static var pending: Array[String] = []


static func rules() -> Array:
	return Array(CodexData._json(RULES_PATH).get("rules", []))


## One filter value against a parameter. spec: scalar (==), Array (in), "<op><n>" string, {op, value}.
static func matches(spec: Variant, value: Variant) -> bool:
	if value == null:
		return false
	if spec is Dictionary:
		return _cmp(String(spec.get("op", "==")), spec.get("value"), value)
	if spec is Array:
		for v: Variant in spec:
			if _cmp("==", v, value):
				return true
		return false
	if spec is String:
		var s: String = (spec as String).strip_edges()
		if s.begins_with("in:"):
			return matches(Array(s.substr(3).split(",")), value)
		for op: String in OPS:
			if s.begins_with(op):
				return _cmp(op, s.substr(op.length()).strip_edges(), value)
	return _cmp("==", spec, value)


static func _cmp(op: String, want: Variant, got: Variant) -> bool:
	var ws: String = str(want).strip_edges().to_lower()
	var gs: String = str(got).strip_edges().to_lower()
	if ws.is_valid_float() and gs.is_valid_float():
		var a: float = gs.to_float()
		var b: float = ws.to_float()
		match op:
			">=": return a >= b
			"<=": return a <= b
			">": return a > b
			"<": return a < b
		return is_equal_approx(a, b)
	return gs == ws if op == "==" else false


## PURE. Returns {unlocked: [ids not in `known`], counters: updated copy}. A rule fires when its event
## matches and every other `when` key (except `count`) matches the same-named param; with `count: {n}` the rule's
## own counter (counters[rule id]) must reach n. Re-evaluating with the result's ids in `known` unlocks nothing.
static func evaluate(rule_list: Array, event: String, params: Dictionary, counters: Dictionary, known: Array = []) -> Dictionary:
	var cs: Dictionary = counters.duplicate()
	var out: Array = []
	for r: Dictionary in rule_list:
		var w: Dictionary = r.get("when", {})
		if String(w.get("event", "")) != event:
			continue
		var ok: bool = true
		for k: String in w:
			if k != "event" and k != "count" and not matches(w[k], params.get(k)):
				ok = false
				break
		if not ok:
			continue
		if w.has("count"):
			var key: String = "rule:" + String(r.get("id", ""))
			cs[key] = int(cs.get(key, 0)) + 1
			if int(cs[key]) < int((w.count as Dictionary).get("n", 1)):
				continue
		for id: Variant in r.get("unlocks", []):
			if not (id in known) and not (id in out):
				out.append(id)
	return {"unlocked": out, "counters": cs}


## Records an event: persistent perfect-streak counter, rule evaluation, state save, toast queue. Returns new ids.
static func emit(event: String, params: Dictionary = {}) -> Array:
	var st: Dictionary = CodexData.state()
	var cs: Dictionary = st.counters
	var p: Dictionary = params.duplicate()
	var events: Array = [event]
	if (event == "match_won" or event == "match_lost") and p.has("perfect"):
		cs["perfect_streak"] = int(cs.get("perfect_streak", 0)) + 1 if (event == "match_won" and bool(p.perfect)) else 0
		p["perfect_streak"] = int(cs["perfect_streak"])
		if int(cs["perfect_streak"]) > 0:
			events.append("perfect_streak")
	var fresh: Array = []
	for ev: String in events:
		var res: Dictionary = evaluate(rules(), ev, p, cs, st.events + fresh)
		cs = res.counters
		fresh.append_array(res.unlocked)
	for id: String in fresh:
		st.events.append(id)
	st.counters = cs
	CodexData.save_state(st)
	for id: String in fresh:
		pending.append(CodexData.title_of(id))
	return fresh


## Hook helpers: lowercase ids as used by the rules (har "jaguar", pilot "crystal", mode arcade|versus|tournament|training).
static func har_key(har_id: int) -> String:
	return String(MatchSetup.HAR_NAMES[har_id]).to_lower()


static func mode_name(m: int) -> String:
	if TournamentRun.active:
		return "tournament"
	if ArcadeRun.active:
		return "arcade"
	return "training" if m == MatchSetup.MODE_TRAINING else "versus"


static func _side(i: int, pilots: Array, har_ids: Array) -> Dictionary:
	return {"pilot": String((pilots[i] as Dictionary).get("name", "")).to_lower(), "har": har_key(har_ids[i])}


## Match end for every human side (winner -> match_won, loser -> match_lost); training/demo emit nothing.
static func emit_match(sim: MatchSim, pilots: Array, har_ids: Array, m: int, arena_id: int) -> void:
	if TournamentRun.sim_fight or m == MatchSetup.MODE_TRAINING or m == MatchSetup.MODE_DEMO or sim.winner < 0 or sim.winner > 1:
		return
	var diff: int = int(TournamentRun.pilot().get("difficulty", 0)) if TournamentRun.active else MatchSetup.ai_difficulty
	for i: int in 2:
		if sim.player_is_ai[i]:
			continue
		var me: Dictionary = _side(i, pilots, har_ids)
		var op: Dictionary = _side(1 - i, pilots, har_ids)
		var h: Har = sim.hars[i]
		var p: Dictionary = {"pilot": me.pilot, "har": me.har, "opponent": op.pilot, "opponent_har": op.har, "mode": mode_name(m),
			"difficulty": diff, "rounds": sim.rounds, "arena": arena_id, "perfect": sim.winner == i and h.health >= h.health_max}
		if TournamentRun.active:
			p["tournament"] = String(TournamentRun.pilot().get("trn_name", ""))
		emit("match_won" if sim.winner == i else "match_lost", p)


## Fight start: har_used / arena_visited / pilot_met for the human sides (not training-dummy, not demo).
static func emit_fight_start(pilots: Array, har_ids: Array, m: int, arena_id: int, human: Array) -> void:
	if TournamentRun.sim_fight or m == MatchSetup.MODE_DEMO:
		return
	for i: int in 2:
		if not human[i]:
			continue
		var me: Dictionary = _side(i, pilots, har_ids)
		var p: Dictionary = {"pilot": me.pilot, "har": me.har, "mode": mode_name(m), "arena": arena_id}
		emit("har_used", p)
		emit("arena_visited", p)
	if TournamentRun.active and int(TournamentRun.fight_pilot(1).get("secret", 0)) != 0:
		emit("secret_fight", {"opponent": String(pilots[1].get("name", "")).to_lower(), "mode": "tournament"})


## VS screen (pre-fight): the opponent is met (also unlocks pilot pages via CodexData.discover).
static func emit_pilot_met(opponent: Dictionary, m: int) -> void:
	if m == MatchSetup.MODE_DEMO or m == MatchSetup.MODE_TRAINING or TournamentRun.sim_fight:
		return
	var key: String = String(opponent.get("name", "")).to_lower()
	CodexData.discover("pilot_met", key)
	emit("pilot_met", {"pilot": key, "opponent": key, "mode": mode_name(m)})


## Arcade win bookkeeping (after ArcadeRun.record_result) and tournament round/champion (after TournamentRun.record_result).
static func emit_run_result(winner: int, pilots: Array, har_ids: Array) -> void:
	if winner != 0:
		return
	var p: Dictionary = {"pilot": String(pilots[0].get("name", "")).to_lower(), "har": har_key(har_ids[0]),
		"opponent": String(pilots[1].get("name", "")).to_lower(), "opponent_har": har_key(har_ids[1])}
	if TournamentRun.active:
		p["tournament"] = String(TournamentRun.pilot().get("trn_name", ""))
		p["mode"] = "tournament"
		emit("tournament_round_won", p)
		if TournamentRun.just_became_champion:
			emit("tournament_won", p)
	elif ArcadeRun.active:
		p["mode"] = "arcade"
		p["difficulty"] = MatchSetup.ai_difficulty
		p["stage"] = ArcadeRun.beaten()
		emit("arcade_stage_cleared", p)
		if ArcadeRun.game_won():
			emit("arcade_completed", p)


## `--codex-emit=match_won,har=jaguar,difficulty=2` -> {event, params} (numbers and true/false are typed).,har=jaguar,difficulty=2` -> {event, params} (numbers and true/false are typed).
static func parse_emit(arg: String) -> Dictionary:
	var parts: PackedStringArray = arg.split(",")
	var p: Dictionary = {}
	for i: int in range(1, parts.size()):
		var v: String = parts[i].get_slice("=", 1)
		p[parts[i].get_slice("=", 0)] = v.to_int() if v.is_valid_int() else (v == "true" if v in ["true", "false"] else v)
	return {"event": parts[0], "params": p}


## Dev flags `--codex-emit=...` (repeatable) and `--codex-unlock-all`.
static func apply_dev_flags(args: PackedStringArray) -> void:
	for a: String in args:
		if a == "--codex-unlock-all":
			unlock_all()
		elif a.begins_with("--codex-emit="):
			var e: Dictionary = parse_emit(a.substr(a.find("=") + 1))
			emit(String(e.event), e.params)


## Dev/cheat: every rule/detail/page unlock id and every pilot page.
static func unlock_all() -> void:
	var st: Dictionary = CodexData.state()
	for r: Dictionary in rules():
		for id: String in r.get("unlocks", []):
			if not (id in st.events):
				st.events.append(id)
	for c: Dictionary in CodexData.categories():
		for pg: Dictionary in c.get("pages", []):
			for ub: Variant in [pg.get("unlocked_by")] + (pg.get("details", []) as Array).map(func(d: Dictionary) -> Variant: return d.get("unlocked_by")):
				if ub is Dictionary:
					var key: String = "pilots_met" if ub.get("type") == "pilot_met" else "events"
					if not (String(ub.id) in st[key]):
						st[key].append(String(ub.id))
	CodexData.save_state(st)
