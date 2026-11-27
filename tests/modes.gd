extends SceneTree

const Session = preload("res://core/session.gd")
const Flow = preload("res://systems/match_flow.gd")
const Combat = preload("res://components/combat.gd")
const Catalog = preload("res://resources/weapons/catalog.gd")
const MAIN = preload("res://main.tscn")

const MODES := [
	Flow.Mode.TEAM_DEATHMATCH, Flow.Mode.KING_OF_THE_HILL, Flow.Mode.CAPTURE_THE_FLAG,
	Flow.Mode.DUEL, Flow.Mode.TAVERN_BRAWL,
]

var session: Session
var guest_id: int

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	session = MAIN.instantiate()
	root.add_child(session)
	if args[0] == "host":
		await _host(int(args[1]))
	else:
		await _client(int(args[1]))

func _host(port: int) -> void:
	session.host(port)
	session._configure(MODES[0], 60, 1, 3, 2, 1, false)
	print("HOST_READY")
	if not await _until(func() -> bool: return session.profiles.size() == 2, "roster"):
		return
	guest_id = session.profiles.keys()[1]
	for mode: int in MODES:
		session._configure(mode, 60, 1, 3, 2, 1, false)
		session._send_profile(true, "Host", &"", -1, 0)
		if not await _until(func() -> bool: return session.profiles[guest_id].ready, "mode ready %d" % mode):
			return
		session._advance()
		if not _check(session._in_match(), "mode start %d" % mode):
			return
		if not await _play_mode(mode):
			return
		if not await _until(func() -> bool: return session.flow.phase == Flow.Phase.FINAL_RESULT, "final result %d" % mode):
			return
		if not _check(session.flow.winners == [1], "host wins mode %d" % mode):
			return
		await create_timer(0.18).timeout
		if mode != MODES.back():
			session._advance()
	print("HOST_PASS")
	await create_timer(0.4).timeout
	quit()

func _play_mode(mode: int) -> bool:
	var host := session.players[1]
	var guest := session.players[guest_id]
	var world := session.objectives
	match mode:
		Flow.Mode.TEAM_DEATHMATCH:
			if not _check(host.combat.team == 0 and guest.combat.team == 1, "balanced teams"):
				return false
			guest.combat.team = 0
			guest.combat.receive_hit(Vector3.FORWARD, host.weapon.normal, host.combat)
			if not _check(guest.combat.health == guest.combat.rules.max_health, "friendly fire disabled"):
				return false
			guest.combat.friendly_fire = true
			guest.combat.receive_hit(Vector3.FORWARD, host.weapon.normal, host.combat)
			if not _check(guest.combat.health < guest.combat.rules.max_health, "friendly fire enabled"):
				return false
			guest.combat.team = 1
			_eliminate()
		Flow.Mode.KING_OF_THE_HILL:
			var first := world.hill_point
			host.position = first + Vector3(0, 0, 0.6)
			guest.position = first - Vector3(0, 0, 0.6)
			if not await _until(func() -> bool: return world.controller == -1, "contested hill"):
				return false
			if not _check(session.flow.scores[1] == 0, "contested hill awards no points"):
				return false
			world.hill_time = 0.0
			if not await _until(func() -> bool: return first != world.hill_point, "hill rotates"):
				return false
			guest.position = guest.spawn_point
			host.position = world.hill_point
			if not await _until(func() -> bool: return world.controller == 1, "uncontested hill"):
				return false
		Flow.Mode.CAPTURE_THE_FLAG:
			host.position = world.bases[1]
			guest.position = world.bases[0]
			if not await _until(func() -> bool: return world.carriers == [guest_id, 1], "both flags stolen"):
				return false
			guest.position = world.bases[0] + Vector3(0, 0, 2)
			host.position = world.bases[0]
			await physics_frame
			await physics_frame
			if not _check(session.flow.team_scores == [0, 0], "capture requires home flag"):
				return false
			_eliminate()
			if not await _until(func() -> bool: return world.returns[0] > 0.0 and world.carriers[0] == 0, "flag dropped on death"):
				return false
			await create_timer(0.12).timeout
			host.position = world.flags[0]
			if not await _until(func() -> bool: return world.returns[0] == 0.0, "ally returns dropped flag"):
				return false
			host.position = world.bases[0]
		Flow.Mode.DUEL:
			if not _check(not session.flow.can_start(3), "duel requires two players"):
				return false
			_eliminate()
			if not await _until(func() -> bool: return session.flow.phase == Flow.Phase.ROUND_RESULT, "duel next round"):
				return false
			await create_timer(0.12).timeout
			session._advance()
			if not _check(guest.combat.health == guest.combat.rules.max_health, "duel respawn between rounds"):
				return false
			_eliminate()
			if not await _until(func() -> bool: return session.flow.phase == Flow.Phase.FINAL_RESULT, "best-of clinched at two"):
				return false
			return _check(session.flow.round_number == 2 and session.flow.scores[1] == 2, "duel wins without third round")
		Flow.Mode.TAVERN_BRAWL:
			if not _check(session.current_arena.id == &"tavern" and host.weapon == Catalog.UNARMED and guest.weapon.special == null, "tavern and fists"):
				return false
			_eliminate()
	return true

func _client(port: int) -> void:
	session.join("127.0.0.1", port)
	for mode: int in MODES:
		if not await _until(func() -> bool:
			return session.match_view.get("phase") == Flow.Phase.LOBBY and session.match_view.get("mode") == mode,
			"replicated mode %d" % mode):
			return
		session._send_profile(true, "Cliente", &"", -1, 0)
		if mode == Flow.Mode.CAPTURE_THE_FLAG:
			if not await _until(func() -> bool:
				return session.match_view.get("objectives", {}).get("carriers", []) == [session.local_id, 1],
				"carried flags replicated"):
				return
		if not await _until(func() -> bool:
			return session.match_view.get("phase") == Flow.Phase.FINAL_RESULT and session.match_view.get("mode") == mode,
			"replicated result %d" % mode):
			return
		if not _check(session.match_view.winners == [1], "replicated winner"):
			return
		if Flow.team_mode(mode) and not _check(session.match_view.team_scores == [1, 0], "replicated team score"):
			return
		if mode == Flow.Mode.TAVERN_BRAWL:
			if not _check(session.players[session.local_id].weapon == Catalog.UNARMED, "replicated fists"):
				return
	print("CLIENT_PASS")
	quit()

func _eliminate() -> void:
	var source := session.players[1]
	var victim := session.players[guest_id].combat
	victim.health = 1.0
	victim.receive_hit(Vector3.FORWARD, source.weapon.normal, source.combat)

func _until(condition: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await physics_frame
	return _check(condition.call(), label)

func _check(result: bool, label: String) -> bool:
	if not result:
		push_error("Mode test failed: " + label)
		quit(1)
	return result
