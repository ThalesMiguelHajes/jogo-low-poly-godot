extends RefCounted

enum Phase { LOBBY, PLAYING, ROUND_RESULT, FINAL_RESULT }
enum Mode { FREE_FOR_ALL, LAST_MAN_STANDING }

var phase := Phase.LOBBY
var mode := Mode.FREE_FOR_ALL
var duration := 300
var score_limit := 10
var rounds := 3
var max_players := 8
var arena_id: StringName = &"courtyard"
var chaos_level := 1
var hazards_enabled := true
var remaining := 0.0
var round_number := 0
var scores: Dictionary[int, int] = {}
var eliminated: Dictionary[int, bool] = {}
var winners: Array[int] = []

func start(ids: Array) -> void:
	scores.clear()
	for id: int in ids:
		scores[id] = 0
	round_number = 0
	begin_round()

func begin_round() -> void:
	phase = Phase.PLAYING
	round_number += 1
	eliminated.clear()
	winners.clear()
	remaining = duration

func remove(id: int) -> void:
	scores.erase(id)
	eliminated.erase(id)

func record_death(victim: int, attacker: int) -> void:
	if mode == Mode.LAST_MAN_STANDING:
		eliminated[victim] = true
	elif attacker != victim and scores.has(attacker):
		scores[attacker] += 1

func tick(delta: float) -> bool:
	if phase != Phase.PLAYING:
		return false
	remaining = maxf(0.0, remaining - delta)
	if mode == Mode.LAST_MAN_STANDING:
		var survivors: Array[int] = []
		for id in scores:
			if not eliminated.has(id):
				survivors.append(id)
		if remaining == 0.0 or survivors.size() <= 1:
			if survivors.size() == 1:
				scores[survivors[0]] += 1
			if round_number < rounds and scores.size() >= 2:
				phase = Phase.ROUND_RESULT
				winners = survivors if survivors.size() == 1 else []
			else:
				finish()
			return true
	elif remaining == 0.0 or scores.size() < 2 or scores.values().max() >= score_limit:
		finish()
		return true
	return false

func finish() -> void:
	phase = Phase.FINAL_RESULT
	winners.clear()
	if scores.is_empty():
		return
	var best: int = scores.values().max()
	for id in scores:
		if scores[id] == best:
			winners.append(id)
