extends SceneTree

const Flow = preload("res://systems/match_flow.gd")
const Session = preload("res://core/session.gd")
const Combat = preload("res://components/combat.gd")
const Player = preload("res://entities/player.gd")
const MAIN = preload("res://main.tscn")

var session: Session

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	session = MAIN.instantiate()
	root.add_child(session)
	if args[0] == "host":
		if _defense() and _advanced_attacks() and _movement_and_buffer() and await _axe_range_and_spin() and await _spear_combo():
			await _host(int(args[1]))
	else:
		await _client(int(args[1]))

func _defense() -> bool:
	var fighter := Combat.new()
	root.add_child(fighter)
	var rules := fighter.rules
	var attack := fighter.weapon.normal
	var forward := Vector3.FORWARD
	fighter.tick(0.016, true, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.receive_hit(Vector3.BACK, attack)
	var front_ok := is_equal_approx(fighter.health, rules.max_health - attack.damage * (1.0 - fighter.weapon.block_efficiency))
	front_ok = front_ok and is_equal_approx(fighter.stamina, rules.max_stamina - attack.guard_damage)
	fighter.receive_hit(forward, attack)
	var rear_ok := fighter.state == Combat.State.KNOCKBACK and fighter.forced_velocity == forward * attack.knockback
	fighter.reset()
	fighter.stamina = attack.guard_damage * 0.5
	fighter.tick(0.016, true, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.receive_hit(Vector3.BACK, attack)
	var break_ok := fighter.state == Combat.State.STUNNED and fighter.stamina == 0.0
	fighter.reset()
	fighter.tick(0.016, false, Combat.Action.DODGE, Vector3.RIGHT, forward)
	var dodge_ok := fighter.forced_velocity == Vector3.RIGHT * rules.dodge_speed
	fighter.receive_hit(forward, attack)
	dodge_ok = dodge_ok and fighter.health == rules.max_health
	dodge_ok = dodge_ok and fighter.stamina == rules.max_stamina - rules.dodge_cost
	fighter.tick(rules.dodge_duration + 0.01, false, Combat.Action.DODGE, Vector3.RIGHT, forward)
	dodge_ok = dodge_ok and fighter.state == Combat.State.IDLE
	fighter.free()
	return _check(front_ok and rear_ok and break_ok and dodge_ok, "directional defense, guard break, dodge cost and cooldown")

func _advanced_attacks() -> bool:
	var fighter := Combat.new()
	var opponent := Combat.new()
	root.add_child(fighter)
	root.add_child(opponent)
	var rules := fighter.rules
	var forward := Vector3.FORWARD

	fighter.tick(0.016, false, Combat.Action.ATTACK, Vector3.ZERO, forward, true)
	fighter.tick(0.05, false, Combat.Action.NONE, Vector3.ZERO, forward)
	var quick := fighter.current_attack == fighter.weapon.normal and fighter.state == Combat.State.WINDUP

	fighter.reset()
	fighter.tick(0.016, false, Combat.Action.ATTACK, Vector3.ZERO, forward, true)
	fighter.tick(rules.charge_threshold + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward, true)
	var held := fighter.state == Combat.State.CHARGING and fighter.stamina == rules.max_stamina
	fighter.tick(0.016, false, Combat.Action.NONE, Vector3.ZERO, forward)
	var charged := fighter.current_attack == fighter.weapon.charged
	charged = charged and fighter.stamina == rules.max_stamina - fighter.weapon.charged.stamina_cost

	fighter.reset()
	fighter.tick(0.016, true, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.receive_hit(Vector3.BACK, opponent.weapon.normal, opponent)
	var parried := fighter.health == rules.max_health and opponent.state == Combat.State.STUNNED
	parried = parried and fighter.stamina == rules.max_stamina - rules.parry_cost
	fighter.receive_hit(Vector3.BACK, opponent.weapon.normal, opponent)
	parried = parried and fighter.health < rules.max_health

	fighter.reset()
	fighter.tick(0.016, false, Combat.Action.SPECIAL, Vector3.ZERO, forward)
	var spin := fighter.current_attack.radial and fighter.hit_shape.shape is SphereShape3D
	var previous_wait := fighter.special_wait
	fighter.tick(fighter.current_attack.windup + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.tick(fighter.current_attack.active + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.tick(fighter.current_attack.recovery + 0.01, false, Combat.Action.SPECIAL, Vector3.ZERO, forward)
	spin = spin and fighter.special_wait > 0.0 and fighter.special_wait < previous_wait
	spin = spin and fighter.state == Combat.State.IDLE

	fighter.free()
	opponent.free()
	return _check(quick and held and charged and parried and spin, "charged attack, parry and sword special")

func _movement_and_buffer() -> bool:
	var player := Player.new()
	var delta := 1.0 / 60.0
	var straight := Vector2.RIGHT * player.speed
	var diagonal := Vector2(1.0, 1.0).normalized() * player.speed
	var straight_step := player._steer(Vector2.ZERO, straight, delta)
	var diagonal_step := player._steer(Vector2.ZERO, diagonal, delta)
	var same_acceleration := is_equal_approx(straight_step.length(), diagonal_step.length())
	for tick in range(9):
		straight_step = player._steer(straight_step, straight, delta)
		diagonal_step = player._steer(diagonal_step, diagonal, delta)
	var same_speed := is_equal_approx(straight_step.length(), player.speed)
	same_speed = same_speed and is_equal_approx(diagonal_step.length(), player.speed)
	var reversed := player._steer(straight, -straight, delta)
	var responsive := straight.x - reversed.x > player.acceleration * delta
	player.free()

	var fighter := Combat.new()
	root.add_child(fighter)
	fighter._enter(Combat.State.RECOVERY, 0.10)
	fighter.tick(0.016, false, Combat.Action.DODGE, Vector3.RIGHT, Vector3.FORWARD)
	var buffered := fighter.state == Combat.State.RECOVERY and fighter.dodge_buffer > 0.0
	fighter.tick(0.09, false, Combat.Action.NONE, Vector3.RIGHT, Vector3.FORWARD)
	buffered = buffered and fighter.state == Combat.State.DODGING and fighter.forced_velocity.x > 0.0
	fighter.reset()
	fighter._enter(Combat.State.RECOVERY, 0.23)
	fighter.tick(0.016, false, Combat.Action.DODGE, Vector3.RIGHT, Vector3.FORWARD)
	fighter.tick(0.23, false, Combat.Action.NONE, Vector3.ZERO, Vector3.FORWARD)
	var expires := fighter.state == Combat.State.IDLE and fighter.stamina == fighter.rules.max_stamina
	fighter.free()
	return _check(same_acceleration and same_speed and responsive and buffered and expires, "planar steering and short dodge buffer")

func _axe_range_and_spin() -> bool:
	var fighter := Combat.new()
	var forward_target := Combat.new()
	var rear_target := Combat.new()
	forward_target.position = Vector3.FORWARD * 2.44
	rear_target.position = Vector3.BACK * 2.44
	root.add_child(fighter)
	root.add_child(forward_target)
	root.add_child(rear_target)
	var sword := fighter.weapon
	fighter.weapon = Combat.Catalog.find(&"axe")
	var axe := fighter.weapon
	var costs := axe.normal.stamina_cost > sword.normal.stamina_cost and axe.charged.stamina_cost > sword.charged.stamina_cost
	var styles := axe.normal.animation == sword.normal.animation and axe.charged.reach > sword.charged.reach
	fighter.tick(0.016, false, Combat.Action.ATTACK, Vector3.ZERO, Vector3.FORWARD)
	await physics_frame
	await physics_frame
	fighter.tick(axe.normal.windup + 0.01, false, Combat.Action.NONE, Vector3.ZERO, Vector3.FORWARD)
	fighter.strike()
	var reach := forward_target.health == forward_target.rules.max_health - axe.normal.damage
	reach = reach and rear_target.health == rear_target.rules.max_health
	forward_target.reset()
	fighter.reset()
	fighter.stamina = axe.special.stamina_cost - 2.0
	fighter.tick(0.016, false, Combat.Action.SPECIAL, Vector3.ZERO, Vector3.FORWARD)
	var requires_stamina := fighter.state == Combat.State.IDLE and fighter.special_wait == 0.0
	fighter.reset()
	fighter.tick(0.016, false, Combat.Action.SPECIAL, Vector3.ZERO, Vector3.FORWARD)
	var spent := fighter.stamina == fighter.rules.max_stamina - axe.special.stamina_cost
	await physics_frame
	await physics_frame
	fighter.tick(axe.special.windup + 0.01, false, Combat.Action.NONE, Vector3.ZERO, Vector3.FORWARD)
	fighter.strike()
	fighter.strike()
	var radial := forward_target.health == forward_target.rules.max_health - axe.special.damage
	radial = radial and rear_target.health == rear_target.rules.max_health - axe.special.damage
	fighter.free()
	forward_target.free()
	rear_target.free()
	return _check(costs and styles and reach and requires_stamina and spent and radial, "axe cuts at range and its costly spin hits front and rear once")

func _spear_combo() -> bool:
	var fighter := Combat.new()
	var flank := Combat.new()
	var rear := Combat.new()
	flank.position = Vector3.RIGHT * 1.6
	rear.position = Vector3.BACK * 1.6
	root.add_child(fighter)
	root.add_child(flank)
	root.add_child(rear)
	fighter.weapon = Combat.Catalog.find(&"spear")
	var lance := fighter.weapon
	var sweep := lance.combo_followups[0]
	var spin := lance.combo_followups[1]
	var forward := Vector3.FORWARD

	fighter.tick(0.016, false, Combat.Action.ATTACK, Vector3.ZERO, forward)
	fighter.tick(lance.normal.windup + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.tick(lance.normal.active + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	var timing := fighter.combo_prompt() == 0
	fighter.tick(lance.normal.recovery - 0.11, false, Combat.Action.NONE, Vector3.ZERO, forward)
	timing = timing and fighter.combo_prompt() == 2
	fighter.tick(0.016, false, Combat.Action.ATTACK, Vector3.ZERO, forward)
	timing = timing and fighter.state == Combat.State.RECOVERY and fighter.combo_queued
	fighter.tick(0.10, false, Combat.Action.NONE, Vector3.ZERO, forward)
	timing = timing and fighter.state == Combat.State.WINDUP and fighter.current_attack == sweep
	await physics_frame
	await physics_frame
	fighter.tick(sweep.windup + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.strike()
	var arcs := flank.health == flank.rules.max_health - sweep.damage and rear.health == rear.rules.max_health
	fighter.tick(sweep.active + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.tick(sweep.recovery + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	timing = timing and fighter.combo_prompt() == 3
	fighter.tick(0.016, false, Combat.Action.ATTACK, Vector3.ZERO, forward, true)
	fighter.tick(0.05, false, Combat.Action.NONE, Vector3.ZERO, forward)
	timing = timing and fighter.current_attack == spin
	await physics_frame
	await physics_frame
	fighter.tick(spin.windup + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.strike()
	fighter.strike()
	arcs = arcs and rear.health == rear.rules.max_health - spin.damage
	arcs = arcs and flank.health == flank.rules.max_health - sweep.damage - spin.damage
	fighter.tick(spin.active + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.tick(spin.recovery + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	var reset := fighter.combo_prompt() == 0
	fighter._start_attack(lance.normal)
	fighter._enter(Combat.State.RECOVERY, 0.05)
	fighter.tick(0.06, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.tick(lance.combo_window + 0.01, false, Combat.Action.ATTACK, Vector3.ZERO, forward)
	reset = reset and fighter.current_attack == lance.normal
	fighter.reset()
	fighter._start_attack(lance.normal)
	fighter._enter(Combat.State.RECOVERY, 0.05)
	fighter.tick(0.06, false, Combat.Action.NONE, Vector3.ZERO, forward)
	fighter.tick(0.016, false, Combat.Action.ATTACK, Vector3.ZERO, forward, true)
	fighter.tick(fighter.rules.charge_threshold + 0.01, false, Combat.Action.NONE, Vector3.ZERO, forward)
	reset = reset and fighter.current_attack == lance.charged and fighter.combo_next == 0
	fighter.free()
	flank.free()
	rear.free()
	return _check(timing and arcs and reset, "spear combo timing, lateral and rear coverage, and restart")

func _host(port: int) -> void:
	session.host(port)
	if not _check(session.local_id == 1, "host UDP bind"):
		return
	session._send_profile(true, "Host de teste")
	print("HOST_READY")
	if not await _until(func() -> bool: return session.players.size() == 2, "client spawn"):
		return
	if not await _until(func() -> bool: return session.profiles.values().all(func(profile: Dictionary) -> bool: return profile.ready), "ready from client"):
		return
	session._advance()
	if not _check(session.flow.phase == Flow.Phase.PLAYING, "match started"):
		return
	session.menu.show_menu("Combat test", true)
	var defender := session.players[1]
	var initial_spawns := defender.respawn_count
	var attacker := session.players[session.players.keys()[1]]
	defender.position = Vector3(0, 0, -1.35)
	attacker.position = Vector3.ZERO
	var rules := attacker.combat.rules
	if not await _until(func() -> bool: return defender.combat.health < rules.max_health, "first remote hit"):
		return
	await create_timer(0.25).timeout
	if not _check(is_equal_approx(defender.combat.health, rules.max_health - attacker.weapon.normal.damage), "only one hit in active window"):
		return
	if not _check(defender.position.z < -1.7, "knockback displacement"):
		return
	defender.position = Vector3(0, 0, -1.35)
	if not await _until(func() -> bool: return defender.combat.health < rules.max_health - attacker.weapon.normal.damage, "second remote hit"):
		return
	await create_timer(0.25).timeout
	defender.position = Vector3(0, 0, -1.35)
	if not await _until(func() -> bool: return defender.combat.state == Combat.State.DEAD, "authoritative death"):
		return
	if not await _until(func() -> bool: return defender.respawn_count > initial_spawns, "authoritative respawn"):
		return
	if not _check(defender.position.distance_to(defender.spawn_point) < 0.1, "spawn point"):
		return
	await create_timer(0.6).timeout
	print("HOST_PASS")
	quit()

func _client(port: int) -> void:
	session.join("127.0.0.1", port)
	if not await _until(func() -> bool: return session.players.size() == 2, "combat roster"):
		return
	session._send_profile(true, "Cliente de teste")
	if not await _until(func() -> bool: return session._in_match(), "replicated match start"):
		return
	var defender := session.players[1]
	if not await _until(func() -> bool: return defender.respawn_count > 0, "initial round positions"):
		return
	var initial_spawns := defender.respawn_count
	var attacker := session.players[session.local_id]
	session.set_physics_process(false)
	for swing in range(3):
		for frame in range(8):
			session._send_local_input(Vector2.ZERO, 0.0)
			await physics_frame
		session._send_action(Combat.Action.ATTACK)
		session._send_action(Combat.Action.RELEASE_ATTACK)
		if swing == 0:
			if not await _until(func() -> bool: return attacker.combat.stamina < attacker.combat.rules.max_stamina, "replicated stamina cost"):
				return
			if not await _until(func() -> bool: return attacker.effects.trail_instance.visible, "replicated swing trail"):
				return
			if not await _until(func() -> bool: return defender.seen_feedback > 0, "replicated impact feedback"):
				return
		await create_timer(0.82).timeout
	if not _check(defender.combat.state == Combat.State.DEAD and defender.combat.health == 0.0, "replicated death"):
		return
	if not await _until(func() -> bool: return defender.respawn_count > initial_spawns, "replicated respawn"):
		return
	if not _check(defender.combat.health == defender.combat.rules.max_health and defender.appearance.visible, "replicated restored health"):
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
		push_error("Combat test failed: " + label)
		quit(1)
	return result
