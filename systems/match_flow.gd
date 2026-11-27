extends RefCounted

enum Phase { LOBBY, PLAYING, ROUND_RESULT, FINAL_RESULT }
enum Mode { FREE_FOR_ALL, LAST_MAN_STANDING, TEAM_DEATHMATCH, KING_OF_THE_HILL, CAPTURE_THE_FLAG, DUEL, TAVERN_BRAWL }

const MODE_NAMES := ["Free for All", "Last Man Standing", "Team Deathmatch", "King of the Hill", "Capture the Flag", "Duel", "Tavern Brawl"]
const TEAM_NAMES := ["Azul", "Vermelho"]
const TEAM_COLORS := [Color("#5399ef"), Color("#ef685f")]

var phase := Phase.LOBBY
var mode := Mode.FREE_FOR_ALL
var duration := 300
var score_limit := 10
var rounds := 3
var max_players := 8
var arena_id: StringName = &"courtyard"
var chaos_level := 1
var hazards_enabled := true
var friendly_fire := false
var remaining := 0.0
var round_number := 0
var scores: Dictionary[int, int] = {}
var teams: Dictionary[int, int] = {}
var team_scores: Array[int] = [0, 0]
var eliminated: Dictionary[int, bool] = {}
var winners: Array[int] = []
var winning_team := -1

static func team_mode(value: int) -> bool:
	return value == Mode.TEAM_DEATHMATCH or value == Mode.CAPTURE_THE_FLAG

static func round_mode(value: int) -> bool:
	return value == Mode.LAST_MAN_STANDING or value == Mode.DUEL

func can_start(count: int) -> bool:
	return count == 2 if mode == Mode.DUEL else count >= 2

func start(ids: Array, preferences: Dictionary = {}) -> void:
	scores.clear()
	teams.clear()
	team_scores = [0, 0]
	for id: int in ids:
		scores[id] = 0
	if team_mode(mode):
		_assign_teams(ids, preferences)
	round_number = 0
	begin_round()

func _assign_teams(ids: Array, preferences: Dictionary) -> void:
	var counts := [0, 0]
	var capacity := ceili(ids.size() * 0.5)
	for id: int in ids:
		var choice: int = preferences.get(id, -1)
		if choice in [0, 1] and counts[choice] < capacity:
			teams[id] = choice
			counts[choice] += 1
	for id: int in ids:
		if not teams.has(id):
			var team := 0 if counts[0] <= counts[1] else 1
			teams[id] = team
			counts[team] += 1

func begin_round() -> void:
	phase = Phase.PLAYING
	round_number += 1
	eliminated.clear()
	winners.clear()
	winning_team = -1
	remaining = duration

func remove(id: int) -> void:
	scores.erase(id)
	teams.erase(id)
	eliminated.erase(id)

func record_death(victim: int, attacker: int) -> void:
	if round_mode(mode):
		eliminated[victim] = true
	elif mode in [Mode.FREE_FOR_ALL, Mode.TAVERN_BRAWL] and attacker != victim and scores.has(attacker):
		scores[attacker] += 1
	elif mode == Mode.TEAM_DEATHMATCH and teams.has(attacker) and teams.has(victim) and teams[attacker] != teams[victim]:
		score_objective(attacker)

func score_objective(id: int) -> void:
	if scores.has(id):
		scores[id] += 1
		if teams.has(id):
			team_scores[teams[id]] += 1

func tick(delta: float) -> bool:
	if phase != Phase.PLAYING:
		return false
	remaining = maxf(0.0, remaining - delta)
	if round_mode(mode):
		return _tick_round()
	if team_mode(mode):
		if remaining == 0.0 or teams.values().count(0) == 0 or teams.values().count(1) == 0 or team_scores.max() >= score_limit:
			finish()
			return true
	elif remaining == 0.0 or scores.size() < 2 or scores.values().max() >= score_limit:
		finish()
		return true
	return false

func _tick_round() -> bool:
	var survivors: Array[int] = []
	for id in scores:
		if not eliminated.has(id):
			survivors.append(id)
	if remaining > 0.0 and survivors.size() > 1:
		return false
	if survivors.size() == 1:
		scores[survivors[0]] += 1
	var majority := roundi(ceilf(float(rounds) / 2.0))
	if round_number >= rounds or scores.size() < 2 or (mode == Mode.DUEL and scores.values().max() >= majority):
		finish()
	else:
		phase = Phase.ROUND_RESULT
		winners = survivors if survivors.size() == 1 else []
	return true

func finish() -> void:
	phase = Phase.FINAL_RESULT
	winners.clear()
	if team_mode(mode):
		var blue_present := 0 in teams.values()
		var red_present := 1 in teams.values()
		if blue_present != red_present:
			winning_team = 0 if blue_present else 1
		elif blue_present and team_scores[0] != team_scores[1]:
			winning_team = 0 if team_scores[0] > team_scores[1] else 1
		for id in teams:
			if teams[id] == winning_team:
				winners.append(id)
	elif not scores.is_empty():
		var best: int = scores.values().max()
		for id in scores:
			if scores[id] == best:
				winners.append(id)
