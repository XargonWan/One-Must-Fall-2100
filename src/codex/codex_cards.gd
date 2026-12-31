## CODEX info panel content as CARDS (bordered blocks with a header + status chip). Pure data and
## geometry: `build` makes the card models of a page/tab, `card_height` measures one, `place` stacks
## them in one or two masonry columns. Drawing lives in codex.gd (`_paint_cards`).
class_name CodexCards
extends RefCounted

const WIDE_ASPECT: float = 1.6 # screens at least this wide use two columns of cards
const MIN_COL_W: float = 180.0 # narrowest card column (units of HoloUi scale) before falling back to one
const GAP: float = 11.0 # gap between cards (units of scale: 10-12 px at 1080p-ish sizes)
const STAT_MAX: float = 10.0 # bar scale of numeric stat rows
const BODY_PX: float = 15.0
const LINE_H: float = 1.25
const UNLOCKED: String = "UNLOCKED"
const LOCKED: String = "LOCKED"

const EVENT_HINTS: Dictionary = {
	"tournament_won": "WIN A TOURNAMENT WITH THIS HAR",
	"tournament_round_won": "WIN A TOURNAMENT ROUND WITH THIS HAR",
	"arcade_completed": "COMPLETE ARCADE WITH THIS HAR",
	"arcade_stage_cleared": "CLEAR AN ARCADE STAGE WITH THIS HAR",
	"match_won": "WIN A FIGHT WITH THIS HAR",
	"match_lost": "LOSE A FIGHT WITH THIS HAR",
	"har_used": "FIGHT WITH THIS HAR",
	"perfect_streak": "WIN FIGHTS WITHOUT TAKING DAMAGE",
	"pilot_met": "MEET ITS PILOT",
	"arena_visited": "VISIT ITS ARENA",
	"secret_fight": "FIND A SECRET FIGHT",
}


## One-line unlock hint of the rule that unlocks `unlock_id` (unlocks.json), or "" when no rule exists.
static func hint_for(unlock_id: String, rules: Array = []) -> String:
	if rules.is_empty():
		var f: FileAccess = FileAccess.open("res://data/codex/unlocks.json", FileAccess.READ)
		if f != null:
			rules = (JSON.parse_string(f.get_as_text()) as Dictionary).get("rules", [])
	for r: Dictionary in rules:
		if unlock_id in (r.get("unlocks", []) as Array):
			return hint_of_rule(r)
	return ""


static func hint_of_rule(rule: Dictionary) -> String:
	var w: Dictionary = rule.get("when", {})
	var ev: String = String(w.get("event", ""))
	if not EVENT_HINTS.has(ev):
		return ""
	var n: int = int((w.get("count", {}) as Dictionary).get("n", 0)) if w.get("count") is Dictionary else 0
	if ev == "har_used" and n > 0:
		return "FIGHT %d TIMES WITH THIS HAR" % n
	if w.has("perfect_streak") and ev == "match_won":
		var m: String = String(w.perfect_streak).trim_prefix(">=").trim_prefix(">").strip_edges()
		return "WIN %s FIGHTS IN A ROW WITH A PERFECT" % m if m.is_valid_int() else "WIN FIGHTS WITH A PERFECT"
	if ev == "match_won" and w.has("opponent_har"):
		var mode: String = String(w.get("mode", ""))
		return "BEAT THIS HAR%s" % ((" IN " + mode.to_upper()) if mode != "" else "")
	return String(EVENT_HINTS[ev])


## Card models: {id, title, status, kind: text|stats|locked, body, rows: [{label, value, num}], hint}.
static func build(pg: Dictionary, raw: Dictionary, st: Dictionary, tab: int, rules: Array = []) -> Array:
	var out: Array = []
	if tab == 0:
		var story: String = String(pg.get("story", "")).strip_edges()
		var desc: String = String(pg.get("description", "")).strip_edges()
		if story != "":
			out.append(_text_card("story", "STORY", story))
		if desc != "" and not story.contains(desc):
			out.append(_text_card("description", "DESCRIPTION", desc))
		return out
	out.append({"id": "stats", "title": "ROBOT DATA", "status": UNLOCKED, "kind": "stats", "body": "", "hint": "",
		"rows": rows_of(pg)})
	var pil: Array = pg.get("pilots", [])
	if not pil.is_empty():
		out.append(_text_card("pilots", "KNOWN PILOT", ", ".join(PackedStringArray(pil))))
	for d: Dictionary in CodexData.details(raw, st):
		if d.locked:
			var hint: String = ""
			for rd: Dictionary in raw.get("details", []):
				if rd.id == d.id:
					hint = hint_for(String((rd.get("unlocked_by", {}) as Dictionary).get("id", "")), rules)
			out.append({"id": d.id, "title": String(d.title) if String(d.title) != "" else "???", "status": LOCKED, "kind": "locked",
				"body": "", "hint": hint if hint != "" else "NOT DISCOVERED", "rows": []})
		else:
			out.append(_text_card(String(d.id), String(d.title), String(d.text)))
	return out


static func _text_card(id: String, title: String, body: String) -> Dictionary:
	return {"id": id, "title": title.to_upper(), "status": UNLOCKED, "kind": "text", "body": body, "hint": "", "rows": []}


## Stat rows of a robot page: CLASS, then the ROBOT DATA lines. `LABEL: 7` lines carry a number (bar),
## `LABEL:` alone is a section label, anything else is a plain row (the special moves have no numbers).
static func rows_of(pg: Dictionary) -> Array:
	var rows: Array = [{"label": "CLASS", "value": String(pg.get("role", "")).to_upper(), "num": -1.0, "section": false}]
	for l: String in pg.get("stats", PackedStringArray()):
		rows.append(parse_row(l))
	if (pg.get("stats", PackedStringArray()) as PackedStringArray).is_empty():
		rows.append({"label": "MOVE DATA NOT AVAILABLE IN THIS BUILD", "value": "", "num": -1.0, "section": false})
	return rows


static func parse_row(line: String) -> Dictionary:
	var t: String = line.strip_edges()
	if t.ends_with(":"):
		return {"label": t.trim_suffix(":").to_upper(), "value": "", "num": -1.0, "section": true}
	var i: int = t.rfind(":")
	if i > 0:
		var v: String = t.substr(i + 1).strip_edges()
		if v.is_valid_float():
			return {"label": t.substr(0, i).to_upper(), "value": v, "num": v.to_float(), "section": false}
	return {"label": t, "value": "", "num": -1.0, "section": false}


static func columns_for(screen: Vector2, inner_w: float, s: float) -> int:
	if screen.x / maxf(screen.y, 1.0) >= WIDE_ASPECT and (inner_w - GAP * s) * 0.5 >= MIN_COL_W * s:
		return 2
	return 1


static func head_h(s: float) -> float:
	return 30.0 * s


static func pad(s: float) -> float:
	return 12.0 * s


static func row_h(row: Dictionary, s: float) -> float:
	return (30.0 if float(row.num) >= 0.0 else 22.0) * s


## Height of one card of width w.
static func card_height(card: Dictionary, w: float, s: float) -> float:
	var h: float = head_h(s) + pad(s)
	var px: int = int(BODY_PX * s)
	match String(card.kind):
		"text":
			h += TextFit.wrap_lines(HoloUi.font(), String(card.body), px, w - 2.0 * pad(s)).size() * px * LINE_H
		"stats":
			for r: Dictionary in card.rows:
				h += row_h(r, s)
		_:
			h += 2.0 * 14.0 * s + 8.0 * s + 14.0 * s # 2 redacted bars + the hint line
	return h + pad(s)


## Masonry placement: each card goes to the shortest column. Returns {rects (relative to 0,0), total, cols}.
static func place(heights: Array, width: float, gap: float, cols: int) -> Dictionary:
	cols = maxi(cols, 1)
	var cw: float = (width - gap * (cols - 1)) / cols
	var ys: Array = []
	ys.resize(cols)
	ys.fill(0.0)
	var rects: Array = []
	for h: float in heights:
		var c: int = 0
		for i: int in cols:
			if float(ys[i]) < float(ys[c]) - 0.01:
				c = i
		rects.append(Rect2(c * (cw + gap), ys[c], cw, h))
		ys[c] += h + gap
	var total: float = 0.0
	for y: float in ys:
		total = maxf(total, y - gap)
	return {"rects": rects, "total": maxf(total, 0.0), "cols": cols}
