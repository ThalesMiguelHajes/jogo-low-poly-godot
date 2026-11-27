extends SceneTree

const Session = preload("res://core/session.gd")
const Combat = preload("res://components/combat.gd")
const Chaos = preload("res://systems/arena_chaos.gd")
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
	session.host(port)
	session._configure(Flow.Mode.FREE_FOR_ALL, 60, 10, 1, 2, Chaos.Level.ABSOLUTE, true)
	session._send_profile(true, "Host")
	print("HOST_READY")
	if not await _until(func() -> bool:
		return session.profiles.size() == 2 and session.profiles.values().all(func(profile: Dictionary) -> bool: return profile.ready),
		"both players ready"):
		return
	session._advance()
	var world := session.chaos
	world.event_time = 60.0
	if not _check(world.props.all(func(prop: Chaos.Prop) -> bool: return not prop.broken), "absolute chaos prop count"):
		return
	var host := session.players[1]
	var remote: int = session.players.keys()[1]
	var guest := session.players[remote]
	var barrel := world.props[2]
	session.menu.show_menu("Chaos test", true)
	host.position = Vector3(1.55, 0, 0)
	guest.position = Vector3.ZERO
	barrel.global_position = Vector3(0, 0.55, -0.8)

	if not await _until(func() -> bool: return barrel.carrier == remote, "client picks up barrel"):
		return
	session._queue_interaction(1, Chaos.Action.PICK_UP)
	await physics_frame
	await physics_frame
	if not _check(barrel.carrier == remote and world.carried_by(1) == null, "exclusive possession"):
		return
	if not await _until(func() -> bool: return barrel.carrier == 0, "guard input drops item"):
		return
	if not _check(not guest.desired_block and guest.combat.state != Combat.State.BLOCKING, "guard input never blocks while carrying"):
		return
	if not await _until(func() -> bool: return barrel.carrier == remote, "client can pick up dropped barrel"):
		return
	host.position = Vector3(0, 0, -3.5)
	var full_hp := host.combat.health
	if not await _until(func() -> bool: return host.combat.health < full_hp and barrel.broken, "attack input throws item and breaks barrel"):
		return
	if not _check(guest.combat.current_attack == null and guest.combat.stamina == guest.combat.rules.max_stamina, "carrying suppresses melee and specials"):
		return
	var after_throw := host.combat.health
	if not _check(after_throw >= full_hp - barrel.data.max_damage and host.combat.last_attacker == null, "bounded nonlethal object damage"):
		return
	if not await _until(func() -> bool: return host.position.z < -3.8, "object impact applies knockback"):
		return
	world.event_time = 0.0
	if not await _until(func() -> bool: return world.hazard.state == Chaos.Hazard.State.WARNING, "hazard warning"):
		return
	if not await _until(func() -> bool: return host.combat.state == Chaos.Combat.State.IDLE, "knockback settles before trap"):
		return
	host.position = world.hazard.position
	await create_timer(0.15).timeout
	if not _check(host.combat.health == after_throw, "warning does not deal damage"):
		return
	if not await _until(func() -> bool: return host.combat.health < after_throw, "active hazard hits"):
		return
	var after_trap := host.combat.health
	if not await _until(func() -> bool: return world.hazard.state == Chaos.Hazard.State.INACTIVE, "hazard ends"):
		return
	if not _check(host.combat.health == after_trap and host.combat.health > 0.0, "one hazard hit per activation"):
		return
	await create_timer(0.45).timeout
	print("HOST_PASS")
	quit()

func _client(port: int) -> void:
	session.join("127.0.0.1", port)
	if not await _until(func() -> bool: return session.match_view.get("players", {}).size() == 2, "client lobby"):
		return
	if not _check(session.match_view.chaos_level == Chaos.Level.ABSOLUTE and session.match_view.hazards_enabled, "replicated settings"):
		return
	session._send_profile(true, "Client")
	if not await _until(func() -> bool: return session._in_match(), "match begins"):
		return
	var barrel := session.chaos.props[2]
	var host := session.players[1]
	session.set_physics_process(false)
	if not await _until(func() -> bool: return barrel.target_pose.origin.z > -1.05 and barrel.target_pose.origin.z < -0.55, "barrel starts near guest"):
		return
	session._send_local_input(Vector2.ZERO, 0.0)
	session._send_interaction(Chaos.Action.PICK_UP)
	if not await _until(func() -> bool: return barrel.carrier == session.local_id, "replicated pickup"):
		return
	if not _check(not session.players[session.local_id].weapon_socket.visible, "held prop hides equipped weapon"):
		return
	session._send_action(Combat.Action.SPECIAL)
	await create_timer(0.23).timeout
	session._send_local_input(Vector2.ZERO, 0.0)
	session._send_action(Combat.Action.PRESS_GUARD)
	if not await _until(func() -> bool: return barrel.carrier == 0, "replicated drop"):
		return
	session._send_action(Combat.Action.RELEASE_GUARD)
	session._send_action(Combat.Action.PRESS_GUARD)
	var guest := session.players[session.local_id]
	if not await _until(func() -> bool: return guest.combat.state == Combat.State.BLOCKING, "fresh guard press blocks with empty hands"):
		return
	session._send_action(Combat.Action.RELEASE_GUARD)
	if not await _until(func() -> bool: return guest.combat.state == Combat.State.IDLE, "released guard clears block"):
		return
	if not _check(barrel.freeze and barrel.collision_layer == 0, "client prop stays non-simulated"):
		return
	await create_timer(0.2).timeout
	session._send_interaction(Chaos.Action.PICK_UP)
	if not await _until(func() -> bool: return barrel.carrier == session.local_id, "replicated new owner"):
		return
	if not await _until(func() -> bool: return host.target_position.z < -3.3, "target ahead of throw"):
		return
	session._send_local_input(Vector2.ZERO, 0.0)
	session._send_action(Combat.Action.ATTACK)
	session._send_action(Combat.Action.RELEASE_ATTACK)
	if not await _until(func() -> bool: return barrel.broken and host.combat.health < host.combat.rules.max_health, "replicated break and damage"):
		return
	var world := session.chaos
	if not await _until(func() -> bool: return world.hazard.state == Chaos.Hazard.State.WARNING, "warning replicated"):
		return
	if not await _until(func() -> bool: return world.hazard.state == Chaos.Hazard.State.ACTIVE, "activation replicated"):
		return
	print("CLIENT_PASS")
	await create_timer(1.3).timeout
	quit()

func _until(condition: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await physics_frame
	return _check(condition.call(), label)

func _check(result: bool, label: String) -> bool:
	if not result:
		push_error("Chaos test failed: " + label)
		quit(1)
	return result
