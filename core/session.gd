extends Node3D

const Combat = preload("res://components/combat.gd")
const CombatHUD = preload("res://ui/combat_hud.gd")
const Catalog = preload("res://resources/weapons/catalog.gd")
const PROTOCOL_VERSION := 3
const Arena = preload("res://maps/test_arena.gd")
const Player = preload("res://entities/player.gd")
const LocalView = preload("res://entities/local_view.gd")
const SessionMenu = preload("res://ui/session_menu.gd")
const COLORS: Array[Color] = [
	Color("#45a6ea"), Color("#e26348"), Color("#ffcc65"), Color("#62bd85"),
	Color("#be8df0"), Color("#f087ae"), Color("#66d4cc"), Color("#e49354"),
]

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
	add_child(Arena.new())
	preview = Camera3D.new()
	preview.position = Vector3(0, 16, 10)
	preview.rotation_degrees.x = -58.0
	preview.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview.size = 22
	add_child(preview)
	preview.make_current()
	hud = CombatHUD.new()
	add_child(hud)
	menu = SessionMenu.new()
	add_child(menu)
	menu.host_requested.connect(host)
	menu.join_requested.connect(join)
	menu.leave_requested.connect(_leave)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	multiplayer.peer_disconnected.connect(_peer_left)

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
	slots[1] = 0
	equipment[1] = menu.selected_weapon()
	_apply_roster(slots, _positions(), equipment)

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
		network.disconnect_peer(id)
		return
	for slot in range(COLORS.size()):
		if not slots.values().has(slot):
			slots[id] = slot
			equipment[id] = Catalog.find(weapon_id).id
			_publish_roster()
			return

func _publish_roster() -> void:
	var positions := _positions()
	_apply_roster(slots, positions, equipment)
	_receive_roster.rpc(slots, positions, equipment)

func _positions() -> Dictionary:
	var positions := {}
	for id in slots:
		positions[id] = players[id].position if players.has(id) else Arena.SPAWNS[slots[id]]
	return positions

@rpc("authority", "call_remote", "reliable")
func _receive_roster(roster: Dictionary, positions: Dictionary, weapons: Dictionary) -> void:
	_apply_roster(roster, positions, weapons)

func _apply_roster(roster: Dictionary, positions: Dictionary, weapons: Dictionary) -> void:
	for id in players.keys():
		if not roster.has(id):
			players[id].queue_free()
			players.erase(id)
	for id: int in roster:
		if players.has(id):
			continue
		var body := Player.new()
		body.tint = COLORS[roster[id]]
		body.weapon = Catalog.find(weapons[id])
		body.spawn_point = Arena.SPAWNS[roster[id]]
		body.position = positions[id]
		body.target_position = body.position
		players[id] = body
		add_child(body)
	if camera == null and players.has(local_id):
		camera = LocalView.new()
		add_child(camera)
		camera.follow(players[local_id])
		connect_deadline = 0
		menu.panel.hide()

func _physics_process(delta: float) -> void:
	if connect_deadline > 0 and Time.get_ticks_msec() >= connect_deadline:
		_reset("Sem resposta do host. Verifique o IP, a porta UDP e se há vaga.")
	if camera == null:
		return
	var local := players[local_id]
	var playing := not menu.panel.visible
	var direction := camera.movement() if playing else Vector2.ZERO
	var yaw := camera.aim_yaw(local.rotation.y) if playing else local.rotation.y
	_send_local_input(direction, yaw, playing and Input.is_action_pressed("block"))
	if playing:
		if Input.is_action_just_pressed("dodge"):
			_send_action(Combat.Action.DODGE)
		elif Input.is_action_just_pressed("special"):
			_send_action(Combat.Action.SPECIAL)
		elif Input.is_action_just_pressed("attack"):
			_send_action(Combat.Action.ATTACK)
		if Input.is_action_just_released("attack"):
			_send_action(Combat.Action.RELEASE_ATTACK)
	if local_id == 1:
		var now := Time.get_ticks_msec()
		for id in players:
			if id != 1 and now - input_at.get(id, 0) > 350:
				players[id].desired_move = Vector2.ZERO
				players[id].desired_block = false
				if players[id].attack_held:
					_queue_action(id, Combat.Action.CANCEL_ATTACK)
			players[id].simulate(delta)
		for body in players.values():
			body.combat.strike()
		snapshot_tick += 1
		if snapshot_tick % 3 == 0 and slots.size() > 1:
			var states := {}
			for id in players:
				var body := players[id]
				states[id] = [
					body.position, body.rotation.y,
					Vector4(body.combat.health, body.combat.stamina, body.combat.state, body.respawn_count),
					body.combat.special_wait, body.spinning,
				]
			_snapshot.rpc(states)
	else:
		for body in players.values():
			body.interpolate(delta)
	hud.update_values(local.combat, playing)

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
	if not players.has(id):
		return
	var player := players[id]
	match action:
		Combat.Action.RELEASE_ATTACK:
			player.attack_held = false
		Combat.Action.CANCEL_ATTACK:
			player.attack_held = false
			player.cancel_charge = true
		Combat.Action.ATTACK:
			if not player.attack_held and player.queued_action == Combat.Action.NONE \
					and player.combat.state != Combat.State.CHARGING:
				player.attack_held = true
				player.queued_action = Combat.Action.ATTACK
		Combat.Action.DODGE, Combat.Action.SPECIAL:
			if player.queued_action == Combat.Action.NONE:
				player.queued_action = action as Combat.Action

func _send_local_input(direction: Vector2, yaw: float, blocking: bool) -> void:
	if local_id == 1:
		_apply_input(1, direction, yaw, blocking)
	else:
		_input_intent.rpc_id(1, direction, yaw, blocking)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _input_intent(direction: Vector2, yaw: float, blocking: bool) -> void:
	if local_id == 1:
		_apply_input(multiplayer.get_remote_sender_id(), direction, yaw, blocking)

func _apply_input(id: int, direction: Vector2, yaw: float, blocking: bool) -> void:
	if not players.has(id) or not direction.is_finite() or not is_finite(yaw):
		return
	players[id].desired_move = direction.limit_length()
	players[id].desired_yaw = wrapf(yaw, -PI, PI)
	players[id].desired_block = blocking
	input_at[id] = Time.get_ticks_msec()

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snapshot(states: Dictionary) -> void:
	for id in states:
		if players.has(id):
			var state: Array = states[id]
			players[id].apply_snapshot(state[0], state[1], state[2], state[3], state[4])

func _unhandled_input(event: InputEvent) -> void:
	if camera != null and event.is_action_pressed("pause"):
		if menu.panel.visible:
			menu.panel.hide()
		else:
			_send_action(Combat.Action.CANCEL_ATTACK)
			menu.show_menu("Partida em andamento", true)
		get_viewport().set_input_as_handled()

func _peer_left(id: int) -> void:
	if local_id == 1 and slots.erase(id):
		input_at.erase(id)
		equipment.erase(id)
		_publish_roster()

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
	slots.clear()
	equipment.clear()
	input_at.clear()
	hud.panel.hide()
	menu.show_menu(message)
