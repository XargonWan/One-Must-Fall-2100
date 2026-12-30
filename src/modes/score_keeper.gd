## Per-player fight score + flying score texts, a port of OpenOMF game/utils/score.c (chr_score).
## Pure logic (no drawing, no randomness, no scene access): MatchSim owns two of these and feeds
## them the HAR hooks of arena.c; the arena HUD draws `total` and the `texts` list.
## See docs/design/SCORE_TEXT.md.
class_name ScoreKeeper
extends RefCounted

const SLIDER_DISTANCE: int = 50 ## a text only moves while the previous one is >= this many ticks older
const SLIDER_HANG_TIME: int = 25 ## ticks a text stays at its start before it starts flying to the total
const SCRAP: int = 100000
const DESTRUCTION: int = 200000
## difficulty multipliers (score.c std_multipliers / tournament_multipliers)
const STD_MULT: Array[float] = [0.2, 0.4, 0.6, 0.8, 1.0, 1.2, 1.4]
const TOURNAMENT_MULT: Array[float] = [0.0, 0.0, 0.5, 0.0, 1.0, 1.5, 2.0]
## arena.c chr_score_set_pos (320x200 space): total at the top corner, texts fly to it
const POS_P1: Vector2i = Vector2i(4, 32)
const POS_P2: Vector2i = Vector2i(316, 32)
const Y_HIT_TEXT: int = 130 ## consecutive / combo texts: x = victim HAR, y = 130
const MID: Vector2i = Vector2i(160, 100) ## bonus texts (perfect, vitality, scrap, destruction)

var score: int = 0
var difficulty: int = 4
var tournament: bool = false
var secret_multiplier: int = 1
var selectable: bool = true ## human controlled: only these earn move points and show the total
var wins: int = 0
var rounds: int = 0
var consecutive_hits: int = 0
var consecutive_hit_score: int = 0
var combo_hits: int = 0
var combo_hit_score: int = 0
var scrap: bool = false
var destruction: bool = false
var done: bool = false
var right_side: bool = false
## each: {text:String, points:int, start:Vector2i, position:float (1.0 start .. 0.0 total), age:int}
var texts: Array[Dictionary] = []


func multiplier() -> float:
	var m: Array[float] = TOURNAMENT_MULT if tournament else STD_MULT
	return m[clampi(difficulty, 0, m.size() - 1)]


func anchor() -> Vector2i:
	return POS_P2 if right_side else POS_P1


## score_format(): thousands separated by commas, "-" prefix for negatives.
static func format(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func reset(wipe: bool = true) -> void:
	if wipe:
		score = 0
	rounds = 0
	consecutive_hits = 0
	consecutive_hit_score = 0
	combo_hits = 0
	combo_hit_score = 0
	done = false
	scrap = false
	destruction = false
	texts.clear()


## chr_score_add: x is centred on the text (the keeper has no font: width is a 6 px/char estimate
## of FONT_SMALL; the HUD recentres with the real width when drawing).
func add(text: String, points: int, pos: Vector2i) -> void:
	texts.append({"text": text, "points": points, "start": pos, "position": 1.0, "age": 0})


## chr_score_tick: runs every arena tick. Text i only moves once text i-1 is SLIDER_DISTANCE ticks ahead.
func tick() -> void:
	var last_age: int = -1
	var i: int = 0
	while i < texts.size():
		var t: Dictionary = texts[i]
		if last_age > 0 and last_age - int(t.age) < SLIDER_DISTANCE:
			break
		if int(t.age) > SLIDER_HANG_TIME:
			t.position = float(t.position) - 0.01
		last_age = int(t.age)
		t.age = int(t.age) + 1
		if float(t.position) < 0.0:
			score += int(t.points)
			texts.remove_at(i)
			continue
		i += 1


## Texts that are currently visible (render loop of chr_score_render: stops at the first text
## that is still queued behind a younger one).
func visible_texts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var last_age: int = -1
	for t: Dictionary in texts:
		if last_age > 0 and last_age - int(t.age) < SLIDER_DISTANCE:
			break
		out.append(t)
		last_age = int(t.age)
	return out


## chr_score_hit: points = move points x difficulty x secret multiplier; the hit itself always counts.
func hit(points: int) -> void:
	points = int(points * multiplier())
	points *= secret_multiplier
	score += points
	consecutive_hits += 1
	consecutive_hit_score += points
	combo_hits += 1
	combo_hit_score += points


## chr_score_interrupt: the victim of OUR hits attacked / was interrupted; > 3 hits show a text.
func interrupt(pos_x: int) -> bool:
	var shown: bool = false
	if consecutive_hits > 3:
		shown = true
		var s: String = "%d CONSECUTIVE HITS" % consecutive_hits
		if consecutive_hit_score > 0:
			s += " " + format(consecutive_hit_score)
		add(s, consecutive_hit_score, Vector2i(pos_x, Y_HIT_TEXT))
	consecutive_hits = 0
	consecutive_hit_score = 0
	return shown


## chr_score_end_combo: the victim recovered; > 1 hit shows "N HIT COMBO" worth 4x the combo points.
func end_combo(pos_x: int) -> bool:
	var shown: bool = false
	if combo_hits > 1:
		shown = true
		var s: String = "%d HIT COMBO" % combo_hits
		if combo_hit_score > 0:
			s += " " + format(combo_hit_score * 4)
		add(s, combo_hit_score * 4, Vector2i(pos_x, Y_HIT_TEXT))
	combo_hits = 0
	combo_hit_score = 0
	return shown


## chr_score_award_streaks: at the end of a round the winner flushes both streak counters.
func award_streaks() -> void:
	end_combo(MID.x)
	interrupt(MID.x)


## chr_score_victory: human winner vs AI loser only. PERFECT ROUND at 100% health, VITALITY always.
func victory(health_percent: int) -> void:
	wins += 1
	if health_percent == 100:
		var p: int = int(DESTRUCTION * multiplier()) * secret_multiplier
		add("PERFECT ROUND " + format(p), p, MID)
	var v: int = int(int(DESTRUCTION * multiplier()) * (health_percent / 100.0)) * secret_multiplier
	add("VITALITY " + format(v), v, MID)


func on_scrap() -> void:
	scrap = true


func on_destruction() -> void:
	destruction = true


## chr_score_done: the finisher animation ended -> bonus text (destruction wins over scrap).
func on_done() -> void:
	if done:
		return
	done = true
	if destruction:
		var p: int = int(DESTRUCTION * multiplier()) * secret_multiplier
		add("DESTRUCTION BONUS " + format(p), p, MID)
		destruction = false
	elif scrap:
		var p: int = int(SCRAP * multiplier()) * secret_multiplier
		add("SCRAP BONUS " + format(p), p, MID)
		scrap = false


## Position of a text (320x200 space): lerp from its start to the total, 1.0 = start, 0.0 = total.
## `width` is the real rendered text width: texts start centred on x and end justified at the anchor.
func text_pos(t: Dictionary, width: float) -> Vector2:
	var a: Vector2 = Vector2(anchor())
	if right_side:
		a.x -= width
	var s: Vector2 = Vector2(t.start) - Vector2(width * 0.5, 0.0)
	return a.lerp(s, float(t.position))
