extends SceneTree

const Session = preload("res://core/session.gd")
const Flow = preload("res://systems/match_flow.gd")
const Chaos = preload("res://systems/arena_chaos.gd")
const Arenas = preload("res://resources/arenas/catalog.gd")
const Player = preload("res://entities/player.gd")
const Attack = preload("res://resources/attack_data.gd")
const MAIN = preload("res://main.tscn")

var session: Session

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	session = MAIN.instantiate()
	root.add_child(session)
	if args[0] == "host":
		if await _inspect_arenas():
			await _host(int(args[1]))
	else:
		await _client(int(args[1]))

func _inspect_arenas() -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.55
	capsule.radius = 0.43
	for arena in Arenas.ALL:
		session._set_arena(arena)
		await physics_frame
		await physics_frame
		var space := session.get_world_3d().direct_space_state
		if not _check(arena.spawn_points.size() == 8 and arena.prop_points.size() == 8, "%s marker counts" % arena.id):
			return false
		for point in arena.spawn_points:
			var floor_ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 2.0, point - Vector3.UP, 1)
			var floor_hit := space.intersect_ray(floor_ray)
			if not _check(not floor_hit.is_empty() and absf(floor_hit.position.y - point.y) < 0.06, "%s supported spawn %s" % [arena.id, point]):
				return false
			var probe := PhysicsShapeQueryParameters3D.new()
			probe.shape = capsule
			probe.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.83)
			probe.collision_mask = 1
			if not _check(space.intersect_shape(probe, 1).is_empty(), "%s clear spawn %s" % [arena.id, point]):
				return false
			for prop_point in arena.prop_points:
				if not _check(point.distance_to(prop_point) >= 0.95, "%s separates spawns from props" % arena.id):
					return false
		var check_floor: Array[Vector3] = []
		for point in arena.prop_points:
			check_floor.append(point)
		for point in arena.hazard_zones:
			check_floor.append(point)
		for point in check_floor:
			var floor_ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 1.8, point - Vector3.UP, 1)
			var surface := space.intersect_ray(floor_ray)
			if not _check(not surface.is_empty() and absf(surface.position.y - point.y) < 0.06, "%s floor below %s" % [arena.id, point]):
				return false
		if not await _physics_sample(arena):
			return false
		if arena.id == &"village" and not _check_chain():
			return false
	session._set_arena(Arenas.ALL[0])
	return true

func _check_chain() -> bool:
	var world := session.chaos
	world.reset(Chaos.Level.ABSOLUTE, true, true)
	world._maybe_break(world.props[2], world.props[2].data.break_speed)
	var nobody: Dictionary[int, Player] = {}
	world.tick(0.016, nobody)
	if not _check(world.hazard.state == Chaos.Hazard.State.WARNING and not world.props[3].broken, "Village chain warns before spreading"):
		return false
	world.tick(Chaos.WARNING_TIME, nobody)
	return _check(world.props[3].broken and not world.ignitions.is_empty(), "Village fire ignites nearby barrel")

func _physics_sample(arena: ArenaData) -> bool:
	var bots: Dictionary[int, Player] = {}
	for slot in range(arena.spawn_points.size()):
		var body := Player.new()
		body.position = arena.spawn_points[slot]
		session.add_child(body)
		bots[slot + 1] = body
	session.chaos.reset(Chaos.Level.ABSOLUTE, false, true)
	var total_usec := 0
	for sample in range(15):
		await physics_frame
		var started := Time.get_ticks_usec()
		for body in bots.values():
			body.simulate(1.0 / 60.0)
		session.chaos.tick(1.0 / 60.0, bots)
		total_usec += Time.get_ticks_usec() - started
	var stable := true
	for body in bots.values():
		stable = stable and body.position.y >= -0.1
		body.queue_free()
	session.chaos.finish()
	var average := float(total_usec) / 15.0
	print("HEADLESS %s: 8 jogadores, 8 objetos, média %.0f us de simulação em script" % [arena.id, average])
	return _check(stable and average < 16000.0, "%s stable headless simulation" % arena.id)

func _host(port: int) -> void:
	session.host(port)
	session._configure(Flow.Mode.FREE_FOR_ALL, 60, 10, 1, 2, Chaos.Level.NORMAL, true, &"castle")
	session._send_profile(true, "Host")
	print("HOST_READY")
	if not await _until(func() -> bool:
		return session.profiles.size() == 2 and session.profiles.values().all(func(profile: Dictionary) -> bool: return profile.ready),
		"client ready on Castle"):
		return
	var guest_id: int = session.profiles.keys()[1]
	session._advance()
	var host := session.players[1]
	session.menu.show_menu("Arena test", true)
	host.position = session.current_arena.hazard_lever
	session._send_interaction(Chaos.Action.PICK_UP)
	if not await _until(func() -> bool: return session.chaos.hazard.state == Chaos.Hazard.State.WARNING, "Castle lever starts warning"):
		return
	await create_timer(0.25).timeout
	session.flow.finish()
	session._publish_match(true)
	await create_timer(0.25).timeout
	session._advance()
	session._configure(Flow.Mode.FREE_FOR_ALL, 60, 10, 1, 2, Chaos.Level.HIGH, false, &"forge")
	session._send_profile(true, "Host")
	if not await _until(func() -> bool: return session.profiles[guest_id].ready, "client ready on Forge"):
		return
	session._advance()
	session.menu.show_menu("Arena test", true)
	host.position = Vector3(4.9, 0, 0)
	var shove := Attack.new()
	shove.damage = 1.0
	shove.knockback = 9.0
	host.combat.receive_hit(Vector3.LEFT, shove, session.players[guest_id].combat)
	if not await _until(func() -> bool: return host.combat.state == Chaos.Combat.State.DEAD, "Forge pit kills after knockback"):
		return
	if not _check(session.flow.scores[guest_id] == 1, "Forge fall credits recent attacker"):
		return
	var before := host.respawn_count
	if not await _until(func() -> bool: return host.respawn_count > before, "Forge FFA respawn"):
		return
	if not _check(host.position.distance_to(host.spawn_point) < 0.05, "respawn uses Forge spawn point"):
		return
	await create_timer(0.5).timeout
	print("HOST_PASS")
	quit()

func _client(port: int) -> void:
	session.join("127.0.0.1", port)
	if not await _until(func() -> bool: return session.current_arena.id == &"castle", "Castle replicated to client"):
		return
	session._send_profile(true, "Cliente")
	if not await _until(func() -> bool: return session.chaos.hazard.state == Chaos.Hazard.State.WARNING, "Castle lever warning replicated"):
		return
	if not await _until(func() -> bool: return session.current_arena.id == &"forge", "Forge replicated to client"):
		return
	if not _check(session.players[session.local_id].spawn_point == session.current_arena.spawn_points[1], "Forge client spawn point"):
		return
	session._send_profile(true, "Cliente")
	if not await _until(func() -> bool: return session._in_match() and session.players[1].combat.health == 0, "Forge fall replicated"):
		return
	if not await _until(func() -> bool: return session.players[1].combat.health == session.players[1].combat.rules.max_health, "Forge respawn replicated"):
		return
	print("CLIENT_PASS")
	quit()

func _until(condition: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await physics_frame
	return _check(condition.call(), label)

func _check(result: bool, label: String) -> bool:
	if not result:
		push_error("Arena test failed: " + label)
		quit(1)
	return result
