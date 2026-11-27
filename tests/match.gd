extends SceneTree

const Session = preload("res://core/session.gd")
const Combat = preload("res://components/combat.gd")
const Flow = preload("res://systems/match_flow.gd")
const MAIN = preload("res://main.tscn")

var session: Session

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
	var timed := Flow.new()
	timed.duration = 1
	timed.start([1, 2])
	if not _check(timed.tick(1.1) and timed.winners.size() == 2, "FFA timer and ties"):
		return
	session.host(port)
	session._configure(Flow.Mode.FREE_FOR_ALL, 60, 1, 2, 2)
	print("HOST_READY")
	if not await _until(func() -> bool: return session.profiles.size() == 2, "both lobby profiles"):
		return
	var remote: int = session.profiles.keys()[1]
	session._advance()
	if not _check(session.flow.phase == Flow.Phase.LOBBY, "unready host cannot start"):
		return
	if not await _until(func() -> bool: return session.profiles[remote].ready, "client readiness"):
		return
	if not _check(session.players[remote].weapon.id == &"axe" and session.profiles[remote].color == 4, "lobby loadout"):
		return
	session._send_profile(true, "Host")
	session._advance()
	_eliminate(remote, 1)
	if not await _until(func() -> bool: return session.flow.phase == Flow.Phase.FINAL_RESULT, "FFA score limit"):
		return
	if not _check(session.flow.scores[1] == 1 and session.flow.winners == [1], "FFA winner"):
		return
	await create_timer(0.35).timeout
	session._advance()
	if not _check(not session.profiles[remote].ready, "ready flags reset"):
		return
	session._configure(Flow.Mode.LAST_MAN_STANDING, 60, 10, 2, 2)
	session._send_profile(true, "Host")
	if not await _until(func() -> bool: return session.profiles[remote].ready, "ready for LMS"):
		return
	session._advance()
	_eliminate(remote, 1)
	if not await _until(func() -> bool: return session.flow.phase == Flow.Phase.ROUND_RESULT, "LMS round ends"):
		return
	var eliminated := session.players[remote]
	var spawns := eliminated.respawn_count
	eliminated.combat.remaining = 0
	await create_timer(0.35).timeout
	if not _check(eliminated.combat.state == Combat.State.DEAD and eliminated.respawn_count == spawns, "LMS no respawn"):
		return
	session._advance()
	if not _check(eliminated.respawn_count == spawns + 1 and session.flow.round_number == 2, "LMS next round resets players"):
		return
	await create_timer(0.25).timeout
	_eliminate(1, remote)
	if not await _until(func() -> bool: return session.flow.phase == Flow.Phase.FINAL_RESULT, "LMS final result"):
		return
	if not _check(session.flow.scores[1] == 1 and session.flow.scores[remote] == 1 and session.flow.winners.size() == 2, "LMS tie"):
		return
	await create_timer(0.6).timeout
	print("HOST_PASS")
	quit()

func _client(port: int) -> void:
	session.join("127.0.0.1", port)
	if not await _until(func() -> bool: return session.match_view.get("players", {}).size() == 2, "client lobby"):
		return
	session._send_profile(true, "Cliente", &"axe", 4)
	if not await _until(func() -> bool: return session.match_view.get("phase") == Flow.Phase.FINAL_RESULT, "FFA result replicated"):
		return
	if not _check(session.match_view.winners == [1] and session.lobby.panel.visible, "FFA results panel"):
		return
	if not await _until(func() -> bool:
		return session.match_view.get("phase") == Flow.Phase.LOBBY and session.match_view.get("mode") == Flow.Mode.LAST_MAN_STANDING,
		"LMS settings replicated"):
		return
	session._send_profile(true, "Cliente")
	if not await _until(func() -> bool: return session.match_view.get("phase") == Flow.Phase.ROUND_RESULT, "LMS round result replicated"):
		return
	if not _check(session.match_view.winners == [1], "LMS round winner"):
		return
	if not await _until(func() -> bool: return session.match_view.get("phase") == Flow.Phase.FINAL_RESULT, "LMS final replicated"):
		return
	if not _check(session.match_view.winners.size() == 2 and session.match_view.round_number == 2, "LMS final scores"):
		return
	print("CLIENT_PASS")
	quit()

func _eliminate(victim: int, attacker: int) -> void:
	var defender := session.players[victim].combat
	var source := session.players[attacker].combat
	defender.health = 1.0
	defender.receive_hit(Vector3.FORWARD, source.weapon.normal, source)

func _until(condition: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await physics_frame
	return _check(condition.call(), label)

func _check(result: bool, label: String) -> bool:
	if not result:
		push_error("Match test failed: " + label)
		quit(1)
	return result
