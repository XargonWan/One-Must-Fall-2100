extends TestBase
## CODEX unlock rules: pure evaluation (filters, operators, cumulative counters, idempotence), persistence + toast
## queue through emit(), parse/dev flags and the data (every rule target exists in pages.json).

const RULES: Array = [
	{"id": "a", "when": {"event": "match_won", "mode": "arcade", "difficulty": ">=2", "opponent_har": "jaguar"}, "unlocks": ["d_a"]},
	{"id": "b", "when": {"event": "har_used", "har": "shadow", "count": {"n": 3}}, "unlocks": ["d_b"]},
	{"id": "c", "when": {"event": "match_won", "mode": ["arcade", "versus"], "perfect_streak": ">=3"}, "unlocks": ["d_c", "d_c2"]},
]


func test_filters_and_operators() -> void:
	var p: Dictionary = {"mode": "arcade", "difficulty": 2, "opponent_har": "Jaguar"}
	assert_eq(CodexEvents.evaluate(RULES, "match_won", p, {}).unlocked, ["d_a"], "all filters match, case-insensitive")
	assert_eq(CodexEvents.evaluate(RULES, "match_lost", p, {}).unlocked, [], "other event")
	assert_eq(CodexEvents.evaluate(RULES, "match_won", {"mode": "arcade", "difficulty": 1, "opponent_har": "jaguar"}, {}).unlocked, [], ">= fails")
	assert_eq(CodexEvents.evaluate(RULES, "match_won", {"mode": "versus", "difficulty": 3, "opponent_har": "jaguar"}, {}).unlocked, [], "== fails")
	assert_eq(CodexEvents.evaluate(RULES, "match_won", {"mode": "arcade", "difficulty": 3}, {}).unlocked, [], "missing param fails")
	assert_true(CodexEvents.matches("<=2", 2) and not CodexEvents.matches("<2", 2) and CodexEvents.matches("==2", 2.0), "ops")
	assert_true(CodexEvents.matches(["a", "b"], "B") and CodexEvents.matches("in:a,b", "a") and not CodexEvents.matches("in:a,b", "c"), "in")
	assert_true(CodexEvents.matches({"op": ">", "value": 1}, 2), "dict op")
	assert_eq(CodexEvents.evaluate(RULES, "match_won", {"mode": "versus", "perfect_streak": 3}, {}).unlocked, ["d_c", "d_c2"], "in + several unlocks")


func test_cumulative_counter_and_idempotence() -> void:
	var cs: Dictionary = {}
	var known: Array = []
	for i: int in 2:
		var r: Dictionary = CodexEvents.evaluate(RULES, "har_used", {"har": "shadow"}, cs, known)
		cs = r.counters
		assert_eq(r.unlocked, [], "below n at %d" % i)
	assert_eq(CodexEvents.evaluate(RULES, "har_used", {"har": "jaguar"}, cs).counters, cs, "other har does not count")
	var r3: Dictionary = CodexEvents.evaluate(RULES, "har_used", {"har": "shadow"}, cs, known)
	assert_eq(r3.unlocked, ["d_b"], "third use unlocks")
	known.append_array(r3.unlocked)
	assert_eq(CodexEvents.evaluate(RULES, "har_used", {"har": "shadow"}, r3.counters, known).unlocked, [], "already known: nothing new")
	assert_eq(cs, {"rule:b": 2}, "input counters untouched (pure)")


func test_parse_emit() -> void:
	var e: Dictionary = CodexEvents.parse_emit("match_won,har=jaguar,difficulty=2,perfect=true")
	assert_eq(e, {"event": "match_won", "params": {"har": "jaguar", "difficulty": 2, "perfect": true}}, "typed params")


func test_data_rules_point_at_existing_unlocks() -> void:
	var ids: Array = []
	for c: Dictionary in CodexData.categories():
		for pg: Dictionary in c.get("pages", []):
			ids.append(String((pg.get("unlocked_by", {}) as Dictionary).get("id", "")))
			for d: Dictionary in pg.get("details", []):
				ids.append(String(d.unlocked_by.id))
	assert_true(CodexEvents.rules().size() >= 40, "example rules present")
	for r: Dictionary in CodexEvents.rules():
		assert_true(String(r.when.event) in CodexEvents.EVENTS, "known event %s" % r.id)
		for u: String in r.unlocks:
			assert_true(u in ids, "unlock target %s exists" % u)


func test_emit_persists_and_queues_toast() -> void:
	var old: String = CodexData.state_path
	CodexData.state_path = "user://test_codex_events.cfg"
	DirAccess.remove_absolute(CodexData.state_path)
	CodexEvents.pending.clear()
	var p: Dictionary = {"mode": "arcade", "difficulty": 2, "opponent_har": "jaguar", "har": "thorn", "pilot": "crystal", "opponent": "x"}
	var fresh: Array = CodexEvents.emit("match_won", p)
	assert_eq(fresh, ["jaguar_pilot_notes"], "headless match_won unlocks the detail")
	assert_true("jaguar_pilot_notes" in CodexData.state().events, "persisted in codex.cfg")
	assert_eq(CodexEvents.pending, ["JAGUAR: PILOT NOTES"], "toast queued")
	assert_eq(CodexEvents.emit("match_won", p), [], "second emit: idempotent")
	assert_eq(CodexEvents.pending.size(), 1, "no duplicate toast")
	var jag: Dictionary = (CodexData.category("robots").pages as Array)[0]
	var det: Array = CodexData.details(jag, CodexData.state())
	assert_true(not det[0].locked and not String(det[0].text).is_empty() and det[1].locked and det[1].text == "", "details locked/unlocked")
	var t: CodexToast = CodexToast.new()
	t.title = "X"
	assert_eq(t.message(), "CODEX UPDATED: X", "toast text")
	t.free()
	CodexEvents.unlock_all()
	assert_true(CodexData.details(jag, CodexData.state()).all(func(d: Dictionary) -> bool: return not d.locked), "--codex-unlock-all")
	CodexEvents.pending.clear()
	DirAccess.remove_absolute(CodexData.state_path)
	CodexData.state_path = old


func test_perfect_streak_counter() -> void:
	var old: String = CodexData.state_path
	CodexData.state_path = "user://test_codex_events.cfg"
	DirAccess.remove_absolute(CodexData.state_path)
	CodexEvents.pending.clear()
	var p: Dictionary = {"har": "jaguar", "mode": "versus", "perfect": true}
	assert_eq(CodexEvents.emit("match_won", p), [], "1 perfect")
	assert_eq(CodexEvents.emit("match_won", p), [], "2 perfect")
	assert_eq(CodexEvents.emit("match_won", p), ["jaguar_flawless"], "3 consecutive perfects")
	assert_eq(int(CodexData.state().counters.perfect_streak), 3, "streak persisted")
	CodexEvents.emit("match_lost", {"har": "jaguar", "perfect": false})
	assert_eq(int(CodexData.state().counters.perfect_streak), 0, "a loss resets the streak")
	CodexEvents.pending.clear()
	DirAccess.remove_absolute(CodexData.state_path)
	CodexData.state_path = old
