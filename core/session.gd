extends Node3D

const Combat = preload("res://components/combat.gd")
const CombatHUD = preload("res://ui/combat_hud.gd")
const Catalog = preload("res://resources/weapons/catalog.gd")
const Flow = preload("res://systems/match_flow.gd")
const Lobby = preload("res://ui/lobby.gd")
const Chaos = preload("res://systems/arena_chaos.gd")
const Objectives = preload("res://systems/match_objectives.gd")
const PROTOCOL_VERSION := 11
const Arenas = preload("res://resources/arenas/catalog.gd")
const Blockout = preload("res://maps/arena_blockout.gd")
const Player = preload("res://entities/player.gd")
const LocalView = preload("res://entities/local_view.gd")
const SessionMenu = preload("res://ui/session_menu.gd")
const COLORS: Array[Color] = [
	Color("#45a6ea"), Color("#e26348"), Color("#ffcc65"), Color("#62bd85"),
	Color("#be8df0"), Color("#f087ae"), Color("#66d4cc"), Color("#e49354"),
]

var flow := Flow.new()
var match_view: Dictionary = {}
var profiles: Dictionary[int, Dictionary] = {}
var observed_dead: Dictionary[int, bool] = {}
var match_sync := 0.0
var world_revision := 0
var lobby: Lobby
var chaos: Chaos
var objectives: Objectives
var current_arena: ArenaData
var arena_node: Node3D
var player_slots: Dictionary[int, int] = {}

var players: Dictionary[int, Player] = {}
var slots: Dictionary[int, int] = {}
var equipment: Dictionary[int, StringName] = {}
var requested_weapon: StringName
var input_at: Dictionary[int, int] = {}
var local_id := 0
var network: ENetMultiplayerPeer
var menu: SessionMenu
var hud: CombatHUD
var camera: LocalView
var preview: Camera3D
var connect_deadline := 0
var snapshot_tick := 0

func _ready() -> void:
	chaos = Chaos.new()
	chaos.arena = Arenas.ALL[0]
	add_child(chaos)
	objectives = Objectives.new()
	add_child(objectives)
	_set_arena(Arenas.ALL[0])
	preview = Camera3D.new()
	preview.position = Vector3(0, 16, 12.6)
	preview.rotation_degrees.x = -52.0
	preview.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview.size = 24
	preview.h_offset = -5.2
	add_child(preview)
	preview.make_current()
	hud = CombatHUD.new()
	add_child(hud)
	menu = SessionMenu.new()
	add_child(menu)
	menu.host_requested.connect(host)
	menu.join_requested.connect(join)
	menu.leave_requested.connect(_leave)
	lobby = Lobby.new()
	add_child(lobby)
	lobby.ready_changed.connect(_send_profile)
	lobby.advance_requested.connect(_advance)
	lobby.configure_requested.connect(_configure)
	lobby.leave_requested.connect(_leave)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	multiplayer.peer_disconnected.connect(_peer_left)

func _set_arena(selected: ArenaData) -> void:
	if current_arena == selected:
		return
	current_arena = selected
	if arena_node != null:
		remove_child(arena_node)
		arena_node.queue_free()
	arena_node = current_arena.scene.instantiate() as Node3D
	if arena_node is Blockout:
		(arena_node as Blockout).definition = current_arena
	add_child(arena_node)
	chaos.set_arena(current_arena)
	for id in players:
		var body := players[id]
		body.spawn_point = current_arena.spawn_points[player_slots[id]]
		body.position = body.spawn_point
		body.target_position = body.position

func host(port: int) -> void:
	if network != null:
		return
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(port, COLORS.size() - 1, 2)
	if result != OK:
		menu.show_menu("Falha ao abrir UDP %d. %s" % [port, error_string(result)])
		return
	network = peer
	multiplayer.multiplayer_peer = network
	local_id = 1
	lobby.show_host_endpoint(port)
	slots[1] = 0
	equipment[1] = menu.selected_weapon()
	_add_profile(1)
	_apply_roster(slots, _positions(), equipment)
	_publish_match()

func join(address: String, port: int) -> void:
	if network != null:
		return
	if not address.is_valid_ip_address():
		menu.show_menu("Informe um endereço IPv4 ou IPv6 válido.")
		return
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(address, port, 2)
	if result != OK:
		menu.show_menu("Falha ao conectar. %s" % error_string(result))
		return
	network = peer
	multiplayer.multiplayer_peer = network
	requested_weapon = menu.selected_weapon()
	connect_deadline = Time.get_ticks_msec() + 6000
	menu.show_menu("Conectando…", true)

func _connected() -> void:
	local_id = multiplayer.get_unique_id()
	_register.rpc_id(1, PROTOCOL_VERSION, requested_weapon)

@rpc("any_peer", "call_remote", "reliable")
func _register(version: int, weapon_id: StringName) -> void:
	var id := multiplayer.get_remote_sender_id()
	if local_id != 1 or id <= 1 or slots.has(id):
		return
	if version != PROTOCOL_VERSION:
		_join_denied.rpc_id(id, "Versões diferentes. Atualize o jogo nos dois computadores.")
		return
	if flow.phase != Flow.Phase.LOBBY:
		_join_denied.rpc_id(id, "A partida já começou. Tente novamente quando voltar ao lobby.")
		return
	if profiles.size() >= flow.max_players:
		_join_denied.rpc_id(id, "A sessão está cheia.")
		return
	for slot in range(COLORS.size()):
		if not slots.values().has(slot):
			slots[id] = slot
			equipment[id] = Catalog.find(weapon_id).id
			_add_profile(id)
			_publish_roster()
			_publish_match()
			return

func _publish_roster() -> void:
	var positions := _positions()
	_apply_roster(slots, positions, equipment)
	_receive_roster.rpc(slots, positions, equipment)

func _positions() -> Dictionary:
	var positions := {}
	for id in slots:
		positions[id] = players[id].position if players.has(id) else current_arena.spawn_points[slots[id]]
	return positions

@rpc("authority", "call_remote", "reliable")
func _receive_roster(roster: Dictionary, positions: Dictionary, weapons: Dictionary) -> void:
	_apply_roster(roster, positions, weapons)

func _apply_roster(roster: Dictionary, positions: Dictionary, weapons: Dictionary) -> void:
	for id in players.keys():
		if not roster.has(id):
			players[id].queue_free()
			players.erase(id)
			player_slots.erase(id)
	for id: int in roster:
		player_slots[id] = roster[id]
		if players.has(id):
			continue
		var body := Player.new()
		body.locally_controlled = id == local_id
		body.tint = COLORS[roster[id]]
		body.weapon = Catalog.find(weapons[id])
		body.spawn_point = current_arena.spawn_points[roster[id]]
		body.position = positions[id]
		body.target_position = body.position
		players[id] = body
		add_child(body)
	if camera == null and players.has(local_id):
		camera = LocalView.new()
		add_child(camera)
		camera.follow(players[local_id])
		preview.make_current()
		connect_deadline = 0
		menu.panel.hide()

@rpc("authority", "call_remote", "reliable")
func _join_denied(message: String) -> void:
	_reset.call_deferred(message)

func _add_profile(id: int) -> void:
	profiles[id] = {
		"nickname": "Jogador %d" % (slots[id] + 1),
		"weapon": Catalog.find(equipment[id]).display_name,
		"weapon_id": equipment[id], "color": slots[id], "team_preference": -1,
		"ready": false,
	}

func _send_profile(ready: bool, nickname: String, weapon_id: StringName = &"", color: int = -1, team: int = -2) -> void:
	if local_id == 1:
		_set_profile(1, ready, nickname, weapon_id, color, team)
	elif local_id > 1:
		_profile_intent.rpc_id(1, ready, nickname, weapon_id, color, team)

@rpc("any_peer", "call_remote", "reliable")
func _profile_intent(ready: bool, nickname: String, weapon_id: StringName, color: int, team: int) -> void:
	if local_id == 1:
		_set_profile(multiplayer.get_remote_sender_id(), ready, nickname, weapon_id, color, team)

func _set_profile(id: int, ready: bool, nickname: String, weapon_id: StringName, color: int, team: int) -> void:
	if flow.phase != Flow.Phase.LOBBY or not profiles.has(id):
		return
	nickname = nickname.left(20).replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	profiles[id].nickname = nickname if not nickname.is_empty() else "Jogador %d" % (slots[id] + 1)
	profiles[id].ready = ready
	if not weapon_id.is_empty():
		var selected := Catalog.find(weapon_id)
		profiles[id].weapon_id = selected.id
		profiles[id].weapon = selected.display_name
		equipment[id] = selected.id
	if color >= 0 and color < COLORS.size():
		profiles[id].color = color
	if team >= -1 and team <= 1:
		profiles[id].team_preference = team
	_publish_match()

func _configure(mode: int, duration: int, score_limit: int, rounds: int, max_players: int = 8,
		level: int = Chaos.Level.NORMAL, hazards_enabled: bool = true, arena_id: StringName = &"courtyard", friendly_fire: bool = false) -> void:
	if local_id != 1 or flow.phase != Flow.Phase.LOBBY:
		return
	flow.mode = clampi(mode, Flow.Mode.FREE_FOR_ALL, Flow.Mode.TAVERN_BRAWL) as Flow.Mode
	flow.duration = clampi(duration, 60, 900)
	flow.score_limit = clampi(score_limit, 1, 50)
	flow.rounds = (3 if rounds < 5 else 5) if flow.mode == Flow.Mode.DUEL else clampi(rounds, 1, 9)
	flow.max_players = 2 if flow.mode == Flow.Mode.DUEL else clampi(max_players, maxi(2, profiles.size()), COLORS.size())
	flow.friendly_fire = friendly_fire
	flow.chaos_level = clampi(level, Chaos.Level.LOW, Chaos.Level.ABSOLUTE)
	flow.hazards_enabled = hazards_enabled
	var selected := Arenas.find(arena_id)
	if flow.mode not in selected.compatible_modes:
		selected = Arenas.for_mode(flow.mode)
	flow.arena_id = selected.id
	_publish_match()

func _advance() -> void:
	if local_id != 1:
		return
	match flow.phase:
		Flow.Phase.LOBBY:
			if not flow.can_start(profiles.size()):
				return
			for profile in profiles.values():
				if not profile.ready:
					return
			var preferences := {}
			for id in profiles:
				preferences[id] = profiles[id].team_preference
			flow.start(profiles.keys(), preferences)
			_reset_round_players()
		Flow.Phase.ROUND_RESULT:
			if profiles.size() < 2:
				flow.finish()
			else:
				flow.begin_round()
				_reset_round_players()
		Flow.Phase.FINAL_RESULT:
			flow.phase = Flow.Phase.LOBBY
			world_revision += 1
			chaos.reset(flow.chaos_level, flow.hazards_enabled, false)
			for profile in profiles.values():
				profile.ready = false
		_:
			return
	_publish_match(true)

func _reset_round_players() -> void:
	world_revision += 1
	chaos.reset(flow.chaos_level, flow.hazards_enabled, true)
	observed_dead.clear()
	objectives.reset(current_arena)
	var spawn_order: Array = range(current_arena.spawn_points.size())
	spawn_order.sort_custom(func(a: int, b: int) -> bool: return current_arena.spawn_points[a].x < current_arena.spawn_points[b].x)
	var team_positions := [0, spawn_order.size() - 1]
	for id in players:
		var slot := player_slots[id]
		if flow.teams.has(id):
			var team := flow.teams[id]
			slot = spawn_order[team_positions[team]]
			team_positions[team] += 1 if team == 0 else -1
		var body := players[id]
		body.spawn_point = current_arena.spawn_points[slot]
		body.reset_for_spawn()

func _update_match(delta: float) -> void:
	var changed := false
	for id in players:
		var body := players[id]
		if body.combat.state != Combat.State.DEAD:
			observed_dead.erase(id)
		elif not observed_dead.has(id):
			observed_dead[id] = true
			body.present_elimination()
			var scorer := 0
			for candidate in players:
				if players[candidate].combat == body.combat.last_attacker:
					scorer = candidate
					break
			flow.record_death(id, scorer)
			changed = true
	var objective_changed := objectives.tick(delta, flow, current_arena, players)
	var ended := flow.tick(delta)
	if ended:
		chaos.finish()
	match_sync += delta
	if changed or objective_changed or ended or match_sync >= 1.0:
		match_sync = 0.0
		_publish_match(ended)

func _publish_match(include_states: bool = false) -> void:
	var view := {
		"phase": flow.phase, "mode": flow.mode, "duration": flow.duration,
		"score_limit": flow.score_limit, "max_players": flow.max_players, "rounds": flow.rounds, "round_number": flow.round_number,
		"arena_id": flow.arena_id, "remaining": ceili(flow.remaining), "players": profiles.duplicate(true),
		"scores": flow.scores.duplicate(), "winners": flow.winners.duplicate(),
		"teams": flow.teams.duplicate() if flow.phase != Flow.Phase.LOBBY else {},
		"team_scores": flow.team_scores.duplicate(), "winning_team": flow.winning_team,
		"friendly_fire": flow.friendly_fire, "objectives": objectives.view(),
		"chaos_level": flow.chaos_level, "hazards_enabled": flow.hazards_enabled, "world_revision": world_revision,
	}
	if include_states:
		view["states"] = _snapshot_data()
		view["chaos"] = chaos.snapshot()
	_receive_match(view)
	for id in profiles:
		if id != 1:
			_receive_match.rpc_id(id, view)

@rpc("authority", "call_remote", "reliable")
func _receive_match(view: Dictionary) -> void:
	match_view = view
	_set_arena(Arenas.find(view.arena_id))
	if view.phase == Flow.Phase.LOBBY and chaos.level != view.chaos_level:
		chaos.reset(view.chaos_level, false, false)
	if local_id != 1 and view.has("states"):
		_apply_states(view.states)
		chaos.apply_snapshot(view.chaos, true)
		_refresh_carried_props()
	for id in players:
		if view.players.has(id):
			var profile: Dictionary = view.players[id]
			var body := players[id]
			var team: int = view.teams.get(id, -1)
			var color: Color = Flow.TEAM_COLORS[team] if team >= 0 else COLORS[profile.color]
			var weapon := Catalog.find(profile.weapon_id)
			if view.phase != Flow.Phase.LOBBY and view.mode == Flow.Mode.TAVERN_BRAWL:
				weapon = Catalog.UNARMED
			body.equip(weapon, color)
			body.combat.team = team
			body.combat.friendly_fire = view.friendly_fire
	var in_play := _in_match()
	if in_play and camera != null:
		camera.make_current()
	else:
		preview.make_current()
		menu.panel.hide()
		hud.panel.hide()
	objectives.present(view, players)
	lobby.render(view, local_id)

func _in_match() -> bool:
	return match_view.get("phase", Flow.Phase.LOBBY) == Flow.Phase.PLAYING

func _physics_process(delta: float) -> void:
	if connect_deadline > 0 and Time.get_ticks_msec() >= connect_deadline:
		_reset("Sem resposta do host. Use o IP mostrado no lobby do host e verifique a porta UDP e o firewall.")
	if camera == null or not _in_match():
		return
	var local := players[local_id]
	var playing := not menu.panel.visible
	var direction := camera.movement() if playing else Vector2.ZERO
	var yaw := camera.aim_yaw(local.rotation.y) if playing else local.rotation.y
	_send_local_input(direction, yaw)
	if playing:
		if Input.is_action_just_pressed("dodge"):
			_send_action(Combat.Action.DODGE)
		elif Input.is_action_just_pressed("special"):
			_send_action(Combat.Action.SPECIAL)
		elif Input.is_action_just_pressed("attack"):
			_send_action(Combat.Action.ATTACK)
		if Input.is_action_just_released("attack"):
			_send_action(Combat.Action.RELEASE_ATTACK)
		if Input.is_action_just_pressed("block"):
			_send_action(Combat.Action.PRESS_GUARD)
		if Input.is_action_just_released("block"):
			_send_action(Combat.Action.RELEASE_GUARD)
		if Input.is_action_just_pressed("interact"):
			_send_interaction(Chaos.Action.PICK_UP)
	if local_id == 1:
		var now := Time.get_ticks_msec()
		for id in players:
			if id != 1 and now - input_at.get(id, 0) > 350:
				players[id].desired_move = Vector2.ZERO
				players[id].desired_block = false
				if players[id].attack_held:
					_queue_action(id, Combat.Action.CANCEL_ATTACK)
			var body := players[id]
			body.simulate(delta, not Flow.round_mode(flow.mode), chaos.carried_by(id) != null)
			if body.position.y < current_arena.fall_height:
				body.combat.fall()
		for body in players.values():
			body.combat.strike()
		chaos.tick(delta, players)
		snapshot_tick += 1
		if slots.size() > 1:
			if snapshot_tick % 2 == 0:
				_snapshot.rpc(world_revision, _snapshot_data())
			if snapshot_tick % 3 == 0:
				_arena_snapshot.rpc(world_revision, chaos.snapshot())
		_update_match(delta)
	else:
		chaos.interpolate(delta, players)
	if local_id == 1:
		_refresh_carried_props()
	objectives.present(match_view, players)
	var prop := chaos.carried_by(local_id)
	var carried := prop.data.display_name if prop != null else ""
	var notice := ""
	if chaos.hazard.state != Chaos.Hazard.State.INACTIVE:
		var hazard_name := "espinhos" if chaos.hazard.kind == 0 else "chamas"
		notice = ("Cuidado: %s prestes a surgir" if chaos.hazard.state == Chaos.Hazard.State.WARNING
			else "Perigo: %s") % hazard_name
	hud.update_values(local.combat, match_view, local_id, playing and _in_match(),
		local.combo_prompt(), Input.is_action_pressed("scoreboard"), carried, notice, chaos.near_lever(local.position) and match_view.hazards_enabled)

func _send_interaction(action: Chaos.Action) -> void:
	if local_id == 1:
		_queue_interaction(1, action)
	else:
		_interaction_intent.rpc_id(1, action)

@rpc("any_peer", "call_remote", "reliable")
func _interaction_intent(action: int) -> void:
	if local_id == 1:
		_queue_interaction(multiplayer.get_remote_sender_id(), action)

func _queue_interaction(id: int, action: int) -> void:
	if _in_match() and players.has(id) and action == Chaos.Action.PICK_UP:
		chaos.request(id, Chaos.Action.PICK_UP)

func _send_action(action: Combat.Action) -> void:
	if local_id == 1:
		_queue_action(1, action)
	else:
		_combat_intent.rpc_id(1, action)

@rpc("any_peer", "call_remote", "reliable")
func _combat_intent(action: int) -> void:
	if local_id == 1:
		_queue_action(multiplayer.get_remote_sender_id(), action)

func _queue_action(id: int, action: int) -> void:
	if not _in_match() or not players.has(id):
		return
	var player := players[id]
	var carrying := chaos.carried_by(id) != null
	match action:
		Combat.Action.RELEASE_ATTACK:
			player.attack_held = false
		Combat.Action.RELEASE_GUARD:
			player.desired_block = false
		Combat.Action.CANCEL_ATTACK:
			player.attack_held = false
			player.cancel_charge = true
			player.combat.dodge_buffer = 0.0
			player.desired_block = false
		Combat.Action.PRESS_GUARD:
			if carrying:
				player.desired_block = false
				chaos.request(id, Chaos.Action.DROP)
			else:
				player.desired_block = true
		Combat.Action.ATTACK:
			if carrying:
				chaos.request(id, Chaos.Action.THROW)
			elif not player.attack_held and player.queued_action == Combat.Action.NONE \
					and player.combat.state != Combat.State.CHARGING:
				player.attack_held = true
				player.queued_action = Combat.Action.ATTACK
		Combat.Action.DODGE:
			if player.queued_action == Combat.Action.NONE:
				player.queued_action = Combat.Action.DODGE
		Combat.Action.SPECIAL:
			if not carrying and player.queued_action == Combat.Action.NONE:
				player.queued_action = Combat.Action.SPECIAL

func _send_local_input(direction: Vector2, yaw: float) -> void:
	if local_id == 1:
		_apply_input(1, direction, yaw)
	else:
		_input_intent.rpc_id(1, direction, yaw)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _input_intent(direction: Vector2, yaw: float) -> void:
	if local_id == 1:
		_apply_input(multiplayer.get_remote_sender_id(), direction, yaw)

func _apply_input(id: int, direction: Vector2, yaw: float) -> void:
	if not _in_match() or not players.has(id) or not direction.is_finite() or not is_finite(yaw):
		return
	players[id].desired_move = direction.limit_length()
	players[id].desired_yaw = wrapf(yaw, -PI, PI)
	input_at[id] = Time.get_ticks_msec()

func _snapshot_data() -> Dictionary:
	var states := {}
	for id in players:
		var body := players[id]
		states[id] = [
			body.position, body.rotation.y,
			Vector4(body.combat.health, body.combat.stamina, body.combat.state, body.respawn_count),
			body.combat.special_wait, body.combat.visual_state(), body.combat.combo_prompt(),
		]
	return states

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snapshot(revision: int, states: Dictionary) -> void:
	if _in_match() and revision == match_view.world_revision:
		_apply_states(states)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _arena_snapshot(revision: int, effects: Array) -> void:
	if _in_match() and revision == match_view.world_revision:
		chaos.apply_snapshot(effects)
		_refresh_carried_props()

func _refresh_carried_props() -> void:
	for id in players:
		players[id].set_carried_prop(chaos.carried_by(id))

func _apply_states(states: Dictionary) -> void:
	for id in states:
		if players.has(id):
			var state: Array = states[id]
			players[id].apply_snapshot(state[0], state[1], state[2], state[3], state[4], state[5])

func _unhandled_input(event: InputEvent) -> void:
	if camera != null and _in_match() and event.is_action_pressed("pause"):
		if menu.panel.visible:
			menu.panel.hide()
		else:
			_send_action(Combat.Action.CANCEL_ATTACK)
			menu.show_pause()
		get_viewport().set_input_as_handled()

func _peer_left(id: int) -> void:
	if local_id == 1 and slots.erase(id):
		if players.has(id):
			objectives.drop_carrier(id, players[id].position)
		input_at.erase(id)
		equipment.erase(id)
		profiles.erase(id)
		observed_dead.erase(id)
		flow.remove(id)
		_publish_roster()
		_publish_match()

func _leave() -> void:
	_reset("Sessão encerrada.")

func _connection_failed() -> void:
	_reset("Não foi possível conectar ao host.")

func _server_disconnected() -> void:
	_reset("O host encerrou a conexão.")

func _reset(message: String) -> void:
	local_id = 0
	connect_deadline = 0
	multiplayer.multiplayer_peer = null
	if network != null:
		network.close()
		network = null
	if camera != null:
		camera.clear_current(false)
		camera.queue_free()
		camera = null
	preview.make_current()
	for body in players.values():
		body.queue_free()
	players.clear()
	player_slots.clear()
	slots.clear()
	equipment.clear()
	input_at.clear()
	profiles.clear()
	observed_dead.clear()
	match_view.clear()
	flow = Flow.new()
	objectives.hide()
	_set_arena(Arenas.ALL[0])
	chaos.reset(Chaos.Level.NORMAL, false, false)
	match_sync = 0.0
	world_revision = 0
	lobby.panel.hide()
	hud.panel.hide()
	menu.show_menu(message)
