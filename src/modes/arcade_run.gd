## ARCADE MODE progression (was ONE PLAYER GAME). Logical port of the single-player bits of OpenOMF
## (MIT, (C) OpenOMF Project): mainmenu.c resets sp_wins, melee.c / newsroom.c pick the next
## opponent (a random pilot 0..9 not yet beaten and not the player's own, random HAR 0..9; once
## every other pilot is beaten: Kreissack on Nova), arena.c sets sp_wins |= 2 << loser pilot,
## newsroom.c ends the game when sp_wins == 4094 ^ (2 << own pilot) and offers CONTINUE on a loss.
## Static state, like game_player->sp_wins living across scenes.
class_name ArcadeRun
extends RefCounted

## Final stage: PLACEHOLDER Jester on Nova instead of Major Kreissack (story TODO, owner request).
const FINAL_PILOT: int = MatchSetup.PILOT_JESTER
const REGULAR_COUNT: int = 10 # original pilots 0..9

static var active: bool = false
static var sp_wins: Array[int] = [0, 0]
static var rng: OmfRandom = OmfRandom.new(1)
## Result of the last fight: winner player index and the winner's remaining health percent.
static var last_winner: int = -1
static var last_health: int = 0


static func start(seed: int) -> void:
	active = true
	sp_wins = [0, 0]
	rng = OmfRandom.new(seed)
	last_winner = -1
	MatchSetup.mode = MatchSetup.MODE_VS_CPU
	MatchSetup.wins = [0, 0]


static func stop() -> void:
	active = false
	sp_wins = [0, 0]


## Unbeaten regular opponents (original pilots 0..9, never the player's own pilot).
static func remaining_regulars() -> Array[int]:
	var own: int = MatchSetup.pilot_ids[0]
	var r: Array[int] = []
	for i: int in REGULAR_COUNT:
		if i != own and ((2 << i) & sp_wins[0]) == 0:
			r.append(i)
	return r


## Every regular pilot (not the player's own) beaten: the final stage is next.
static func final_stage() -> bool:
	return remaining_regulars().is_empty()


## melee.c / newsroom.c opponent choice; writes MatchSetup.pilot_ids[1] / har_ids[1].
## Never loops: the candidate list is explicit (the old rejection loop spun forever when the
## player's own pilot was not one of 0..9, because the "all beaten" test never matched).
static func pick_opponent() -> void:
	var left: Array[int] = remaining_regulars()
	if left.is_empty():
		MatchSetup.pilot_ids[1] = FINAL_PILOT
		MatchSetup.har_ids[1] = MatchSetup.HAR_NOVA
	else:
		MatchSetup.pilot_ids[1] = left[rng.next_int(left.size())]
		MatchSetup.har_ids[1] = rng.next_int(10)
	if not MatchSetup.is_valid_pilot(MatchSetup.pilot_ids[1]):
		push_warning("ArcadeRun: opponent %d has no pilot data, using placeholder" % MatchSetup.pilot_ids[1])
		MatchSetup.pilot_ids[1] = 0 if MatchSetup.pilot_ids[0] != 0 else 1
	MatchSetup.stats[1] = []


## arena.c arena_end bookkeeping for single player.
static func record_result(winner: int, health_percent: int) -> void:
	last_winner = winner
	last_health = health_percent
	if winner >= 0 and winner < 2:
		sp_wins[winner] |= 2 << MatchSetup.pilot_ids[1 - winner]


static func player_won_last() -> bool:
	return sp_wins[1] == 0


static func game_won() -> bool:
	return final_stage() and (sp_wins[0] & (2 << FINAL_PILOT)) != 0


## Number of opponents beaten so far (for display).
static func beaten() -> int:
	var n: int = 0
	for i: int in FINAL_PILOT + 1:
		if (sp_wins[0] & (2 << i)) != 0:
			n += 1
	return n


## newsroom_continue_dialog_clicked YES: retry the same opponent.
static func continue_after_loss() -> void:
	sp_wins[1] = 0
