## Campaign owns the outcome; Tournament supplies only the upgraded HAR duel rules.
class_name CampaignFight
extends RefCounted

const COCKPIT := "res://scenes/campaign/campaign.tscn"
const KO_DAMAGE := 30 # structural points per full temporary health bar
const LOSS_MINIMUM := 10 # even an immediate forfeit has a cost
static var active: bool = false


static func start() -> void:
	if not prepare(CampaignRun.s, int(SettingsRef.node().get_value("gameplay/difficulty"))):
		return
	var tree := Engine.get_main_loop() as SceneTree
	tree.change_scene_to_file.call_deferred("res://scenes/modes/versus_proto.tscn")


static func prepare(state: Dictionary, difficulty: int) -> bool:
	if active or state.encounter.is_empty() or state.encounter.has("contact"):
		return false
	for har: Dictionary in state.hars:
		if har.id != state.active:
			continue
		if har.location != "ship" or not har.job.is_empty() or int(har.integrity) <= 0:
			return false
		var player := TournamentRun.new_pilot(state.name, int(state.photo), 0)
		player.har_id = int(har.har_id)
		player.starting_hp_percent = int(har.integrity)
		for u: Array in HarEconomy.UPGRADES:
			player[u[0]] = int(har.upgrades.get(u[0], 0))
		for i: int in mini(3, har.colors.size()):
			player["color_%d" % (i + 1)] = int(har.colors[i])
		var encounter: Dictionary = state.encounter
		var enemy := TrnFormats.new_pilot()
		enemy.name = encounter.name
		enemy.har_id = int(encounter.har_id)
		enemy.portrait = encounter.portrait
		var rng := OmfRandom.new(int(state.seed))
		enemy.pilot_id = rng.next_int(MatchSetup.PILOT_INFO.size())
		var info := MatchSetup.pilot_info(enemy.pilot_id)
		enemy.color_1 = info[3]
		enemy.color_2 = info[4]
		enemy.color_3 = info[5]
		TournamentRun.setup_duel(player, enemy, difficulty, rng.next_int(5))
		MatchSetup.start_fight = true
		active = true
		return true
	return false


static func portrait(slug: String) -> Texture2D:
	if slug in ["bruce", "bethany"]: return PilotPortraits.by_slug(slug, "vs")
	if slug not in ["pirate_m", "pirate_f", "WAR_pilot", "gltiched"]:
		return null
	return load("res://assets/campaign/%s.png" % slug) as Texture2D


static func damage(hp: int, maximum: int, won: bool) -> int:
	var total := maxi(maximum, 1)
	if not won and hp <= 0: return 100
	var lost := total - clampi(hp, 0, total)
	return maxi(0 if won else LOSS_MINIMUM, (lost * KO_DAMAGE + total - 1) / total)


static func clear() -> void:
	active = false
	MatchSetup.start_fight = false
	MatchSetup.configured = false
	MatchSetup.override_pilots = []
	MatchSetup.settings = {}


static func outcome(sim: MatchSim) -> Dictionary:
	var won := sim.over and sim.winner == 0
	var player: Har = sim.hars[0]
	# Only charge for HP lost during this fight, not existing damage.
	var lost := maxi(0, player.starting_health() - player.health)
	var hp := 0 if player.health <= 0 else player.health_max - lost
	return {"won": won, "damage": damage(hp, player.health_max, won)}


static func finish(sim: MatchSim) -> void:
	if not active:
		return
	clear()
	if sim == null: # no original data: keep the interception pending
		return
	var result := outcome(sim)
	CampaignNav.resolve(CampaignRun.s, result.won, result.damage)
	if not CampaignRun.save():
		push_error("Unable to save campaign after encounter")
