## ARCADE MODE progression (was ONE PLAYER GAME). Logical port of the single-player bits of OpenOMF
## (MIT, (C) OpenOMF Project): mainmenu.c resets sp_wins, melee.c / newsroom.c pick the next
## opponent (a random pilot 0..9 not yet beaten and not the player's own, random HAR 0..9; once
## every other pilot is beaten: Kreissack on Nova), arena.c sets sp_wins |= 2 << loser pilot,
## newsroom.c ends the game when sp_wins == 4094 ^ (2 << own pilot) and offers CONTINUE on a loss.
## Static state, like game_player->sp_wins living across scenes.
class_name ArcadeRun
extends RefCounted

const ALL_BUT_KREISSACK: int = 2046
const ALL: int = 4094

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


## melee.c / newsroom.c opponent choice; writes MatchSetup.pilot_ids[1] / har_ids[1].
static func pick_opponent() -> void:
	var own: int = MatchSetup.pilot_ids[0]
	if sp_wins[0] == (ALL_BUT_KREISSACK ^ (2 << own)):
		MatchSetup.pilot_ids[1] = MatchSetup.PILOT_KREISSACK
		MatchSetup.har_ids[1] = MatchSetup.HAR_NOVA
	else:
		while true:
			var i: int = rng.next_int(10)
			if ((2 << i) & sp_wins[0]) != 0 or i == own:
				continue
			MatchSetup.pilot_ids[1] = i
			MatchSetup.har_ids[1] = rng.next_int(10)
			break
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
	return sp_wins[0] == (ALL ^ (2 << MatchSetup.pilot_ids[0]))


## Number of opponents beaten so far (for display).
static func beaten() -> int:
	var n: int = 0
	for i: int in 11:
		if (sp_wins[0] & (2 << i)) != 0:
			n += 1
	return n


## newsroom_continue_dialog_clicked YES: retry the same opponent.
static func continue_after_loss() -> void:
	sp_wins[1] = 0
