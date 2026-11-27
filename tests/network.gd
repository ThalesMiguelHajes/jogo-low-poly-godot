extends SceneTree

const Combat = preload("res://components/combat.gd")
const Flow = preload("res://systems/match_flow.gd")
const Session = preload("res://core/session.gd")
const MAIN = preload("res://main.tscn")

var session: Session

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var port := int(args[1])
	session = MAIN.instantiate()
	root.add_child(session)
	if args[0] == "host":
		await _host(port)
	else:
		await _client(port, OS.get_environment("STEEL_TEST_HOST_IP") if OS.has_environment("STEEL_TEST_HOST_IP") else "127.0.0.1")

func _host(port: int) -> void:
	session.menu.weapon_selection.select(1)
	session.host(port)
	if not _check(session.local_id == 1, "host could not bind"):
		return
	if not _check(str(port) in session.lobby.host_endpoint.text, "host UDP port shown"):
		return
	session.lobby.nickname.text = "Host de teste"
	session.lobby.advance_button.pressed.emit()
	if not _check(session.profiles[1].ready and session.lobby.advance_button.text == "Cancelar prontidão", "solo host can ready but cannot start"):
		return
	session.lobby.advance_button.pressed.emit()
	if not _check(not session.profiles[1].ready, "host can cancel readiness"):
		return
	print("HOST_READY")
	if not await _until(func() -> bool: return session.players.size() == 2, "client spawn"):
		return
	var guest: int = session.players.keys()[1]
	if not await _until(func() -> bool: return session.profiles[guest].ready, "ready from client"):
		return
	if not _check(session.lobby.advance_button.text == "Estou pronto", "guest readiness does not skip host readiness"):
		return
	session.lobby.advance_button.pressed.emit()
	if not _check(session.flow.phase == Flow.Phase.LOBBY and session.lobby.advance_button.text == "Iniciar partida", "first host click arms the start button"):
		return
	session.lobby.advance_button.pressed.emit()
	if not _check(session.flow.phase == Flow.Phase.PLAYING, "match started"):
		return
	var remote: int = session.players.keys()[1]
	if not _check(session.players[1].weapon.id == &"axe" and session.players[remote].weapon.id == &"spear", "authority equipment selection"):
		return
	var origin: Vector3 = session.players[remote].position
	var own_origin: Vector3 = session.players[1].position
	Input.action_press("move_up")
	if not await _until(func() -> bool: return session.players[remote].position.x > origin.x + 1.0, "remote WASD on authority"):
		return
	Input.action_release("move_up")
	if not _check(session.players[1].position.z < own_origin.z - 0.5, "host WASD"):
		return
	if not await _until(func() -> bool: return session.players[remote].combat.special_wait > 0.0, "host accepts spear special"):
		return
	if not await _until(func() -> bool: return session.players[remote].combat.state == Combat.State.RECOVERY, "spear lunge finishes on host"):
		return
	Input.action_press("move_up")
	session._send_action(Combat.Action.DODGE)
	if not await _until(func() -> bool: return session.players[1].effects.dodge_instance.visible, "host dodge draws a trail"):
		return
	Input.action_release("move_up")
	if not await _until(func() -> bool: return session.players.size() == 1, "client despawn"):
		return
	if not await _until(func() -> bool: return session.flow.phase == Flow.Phase.FINAL_RESULT, "match ends after disconnect"):
		return
	session._advance()
	if not await _until(func() -> bool: return session.players.size() == 2, "client reconnect"):
		return
	await create_timer(0.5).timeout
	session._leave()
	if not _check(session.players.is_empty() and session.camera == null, "host cleanup"):
		return
	print("HOST_PASS")
	await create_timer(0.5).timeout
	quit()

func _client(port: int, host_ip: String) -> void:
	session.join("invalid", port)
	if not _check(session.network == null, "invalid IP accepted"):
		return
	session.menu.weapon_selection.select(2)
	session.join(host_ip, port)
	if not await _until(func() -> bool: return session.players.size() == 2 and session.lobby.panel.visible, "roster and lobby"):
		return
	if not _check(session.lobby.advance_button.visible and session.lobby.advance_button.text == "Estou pronto", "guest ready button is visible"):
		return
	session.lobby.nickname.text = "Cliente de teste"
	session.lobby.advance_button.pressed.emit()
	if not await _until(func() -> bool: return session._in_match(), "replicated match start"):
		return
	var player := session.players[session.local_id]
	if not _check(player.weapon.id == &"spear" and session.players[1].weapon.id == &"axe", "replicated equipment"):
		return
	if not _check(session.camera.target == player and root.get_camera_3d() == session.camera, "local camera"):
		return
	var right := player.global_position + Vector3.RIGHT * 3.0
	var right_screen := session.camera.unproject_position(right)
	if not _check(absf(session.camera.aim_at(right_screen, 0.0) + PI / 2.0) < 0.01, "mouse projection"):
		return
	var own_origin: Vector3 = player.position
	var host_origin: Vector3 = session.players[1].position
	Input.action_press("move_right")
	if not await _until(func() -> bool:
		return player.position.x > own_origin.x + 1.5 and session.players[1].position.z < host_origin.z - 0.5,
		"authority snapshots for both peers"):
		return
	Input.action_release("move_right")
	await create_timer(0.25).timeout
	var pre_thrust := player.position
	session._send_action(Combat.Action.SPECIAL)
	if not await _until(func() -> bool: return player.combat.special_wait > 0.0, "replicated cooldown"):
		return
	if not await _until(func() -> bool: return player.position.distance_to(pre_thrust) > 0.75, "replicated spear lunge"):
		return
	var host_trail := session.players[1].effects.dodge_instance
	if not await _until(func() -> bool: return host_trail.visible and host_trail.mesh.get_surface_count() == 2, "client sees the host dodge trail"):
		return
	if not await _until(func() -> bool: return not host_trail.visible, "remote dodge trail fades"):
		return
	if not await _until(func() -> bool: return player.combat.state == Combat.State.IDLE, "spear special recovery ends"):
		return
	_tap_attack()
	if not await _until(func() -> bool: return player.combo_prompt() == 2, "client sees second hit window"):
		return
	_tap_attack()
	if not await _until(func() -> bool: return player.visual_variant == 3 and player.last_animation == player.weapon.combo_followups[0].animation, "sweep animation replicated"):
		return
	if not await _until(func() -> bool: return player.combo_prompt() == 3, "client sees third hit window"):
		return
	_tap_attack()
	if not await _until(func() -> bool: return player.visual_variant == 4 and player.last_animation == player.weapon.combo_followups[1].animation, "spin animation replicated"):
		return
	session._leave()
	if not _check(session.players.is_empty() and root.get_camera_3d() == session.preview, "client cleanup"):
		return
	await create_timer(0.3).timeout
	session.join(host_ip, port)
	if not await _until(func() -> bool: return session.players.size() == 2, "roster after reconnect"):
		return
	if not await _until(func() -> bool: return session.local_id == 0 and session.menu.panel.visible, "host disconnect"):
		return
	print("CLIENT_PASS")
	quit()

func _tap_attack() -> void:
	session._send_action(Combat.Action.ATTACK)
	session._send_action(Combat.Action.RELEASE_ATTACK)

func _until(condition: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await physics_frame
	return _check(condition.call(), label)

func _check(result: bool, label: String) -> bool:
	if not result:
		push_error("Network test failed: " + label)
		quit(1)
	return result
