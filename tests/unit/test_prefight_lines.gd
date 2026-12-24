extends TestBase

const Prefight = preload("res://src/modes/prefight_lines.gd")

const D: Dictionary = {
	"generic": [["G taunt", "G reply"]],
	"pilots": {"a": {"taunts": ["A taunt"], "replies": ["A reply"]}, "b": {"taunts": ["B taunt"], "replies": ["B reply"]}},
	"pairs": [
		{"a": "a", "b": "b", "lines": [["AB taunt", "AB reply"]]},
		{"a": "*", "b": "c", "lines": [["xC taunt", "xC reply"]]},
	],
}


func test_priority_pair_wildcard_pilot_generic() -> void:
	assert_eq(Prefight.pick("a", "b", 1, D), ["AB taunt", "AB reply"], "exact pair")
	assert_eq(Prefight.pick("a", "c", 1, D), ["xC taunt", "xC reply"], "wildcard pair")
	assert_eq(Prefight.pick("b", "a", 1, D), ["B taunt", "A reply"], "per-pilot")
	assert_eq(Prefight.pick("a", "zz", 1, D), ["A taunt", "G reply"], "per-pilot + generic reply")
	assert_eq(Prefight.pick("x", "y", 1, D), ["G taunt", "G reply"], "generic")


func test_deterministic_with_seed_and_real_data_complete() -> void:
	for seed_value: int in [1, 7, 99]:
		assert_eq(Prefight.for_pilots(15, 8, seed_value), Prefight.for_pilots(15, 8, seed_value), "same seed")
	var pilots: Dictionary = Prefight.data().get("pilots", {})
	for pid: int in MatchSetup.roster():
		assert_eq(pilots.has(MatchSetup.portrait_slug(pid)), true, "lines for " + MatchSetup.portrait_slug(pid))
	for slug: String in pilots:
		for k: String in ["taunts", "replies"]:
			for l: String in pilots[slug][k]:
				assert_eq(l.length() <= 90 and (l.length() < 5 or l != l.to_upper()), true, "short mixed-case line: " + l)
	var ex: Array = Prefight.for_pilots(0, 9, 3) # Crystal vs Raven: 2100 rivalry pair
	assert_eq(String(ex[0]).contains("let you out"), true, "Crystal vs Raven pair")
