extends Node3D

const Flow = preload("res://systems/match_flow.gd")
const Player = preload("res://entities/player.gd")
const Combat = preload("res://components/combat.gd")
const HILL_RADIUS := 1.8
const HILL_INTERVAL := 25.0
const FLAG_RADIUS := 1.05
const FLAG_RETURN := 14.0

var hill: MeshInstance3D
var flag_meshes: Array[Node3D] = []
var hill_index := 0
var hill_point := Vector3.ZERO
var hill_time := 0.0
var controller := 0
var control_time := 0.0
var bases: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var flags: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var carriers: Array[int] = [0, 0]
var returns: Array[float] = [0.0, 0.0]

func _ready() -> void:
	hill = _disc(HILL_RADIUS, Color("#eac878"))
	add_child(hill)
	for team in range(Flow.TEAM_COLORS.size()):
		var color: Color = Flow.TEAM_COLORS[team]
		var marker := Node3D.new()
		add_child(marker)
		var base := _disc(FLAG_RADIUS, color)
		marker.add_child(base)
		_box(marker, Vector3(0, 0.77, 0), Vector3(0.085, 1.54, 0.085), Color("#e5dabf"))
		_box(marker, Vector3(0.29, 1.3, 0), Vector3(0.54, 0.36, 0.085), color)
		var caption := Label3D.new()
		caption.text = Flow.TEAM_NAMES[team]
		caption.position = Vector3.UP * 1.77
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		caption.pixel_size = 0.006
		caption.font_size = 38
		marker.add_child(caption)
		flag_meshes.append(marker)
	visible = false

func reset(arena: ArenaData) -> void:
	hill_index = 0
	hill_point = arena.hazard_zones[0]
	hill_time = HILL_INTERVAL
	controller = 0
	control_time = 0.0
	bases = [arena.spawn_points[4], arena.spawn_points[5]]
	for team in range(2):
		_return_flag(team)

func tick(delta: float, flow: Flow, arena: ArenaData, players: Dictionary[int, Player]) -> bool:
	match flow.mode:
		Flow.Mode.KING_OF_THE_HILL:
			return _advance_hill(delta, flow, arena.hazard_zones, players)
		Flow.Mode.CAPTURE_THE_FLAG:
			return _advance_flags(delta, flow, players)
	return false

func _advance_hill(delta: float, flow: Flow, zones: PackedVector3Array, players: Dictionary[int, Player]) -> bool:
	hill_time -= delta
	if hill_time <= 0.0:
		hill_index = (hill_index + 1) % zones.size()
		hill_point = zones[hill_index]
		hill_time = HILL_INTERVAL
		controller = 0
		control_time = 0.0
		return true
	var occupant := 0
	for id in players:
		var body := players[id]
		if _inside(body, hill_point, HILL_RADIUS):
			if occupant != 0:
				occupant = -1
				break
			occupant = id
	if controller != occupant:
		controller = occupant
		control_time = 0.0
		return true
	if controller > 0:
		control_time += delta
		if control_time >= 1.0:
			control_time -= 1.0
			flow.score_objective(controller)
			return true
	return false

func _advance_flags(delta: float, flow: Flow, players: Dictionary[int, Player]) -> bool:
	var changed := false
	for flag in range(2):
		if carriers[flag] != 0:
			var holder: Player = players.get(carriers[flag])
			if not is_instance_valid(holder):
				changed = drop_carrier(carriers[flag], flags[flag]) or changed
			elif holder.combat.state == Combat.State.DEAD:
				changed = drop_carrier(carriers[flag], holder.position) or changed
			else:
				flags[flag] = holder.position
			continue
		if returns[flag] > 0.0:
			returns[flag] = maxf(0.0, returns[flag] - delta)
			var ally := _nearby_player(players, flow, flag, flags[flag])
			if returns[flag] == 0.0 or ally != 0:
				_return_flag(flag)
				changed = true
				continue
		var thief := _nearby_player(players, flow, 1 - flag, flags[flag])
		if thief != 0:
			carriers[flag] = thief
			returns[flag] = 0.0
			changed = true
	for flag in range(2):
		var carrier := carriers[flag]
		var home := 1 - flag
		if carrier == 0 or carriers[home] != 0 or returns[home] > 0.0:
			continue
		if _inside(players[carrier], bases[home], FLAG_RADIUS):
			flow.score_objective(carrier)
			_return_flag(flag)
			changed = true
	return changed

func drop_carrier(id: int, at: Vector3) -> bool:
	var flag := carriers.find(id)
	if id == 0 or flag == -1:
		return false
	if at.y < -0.1:
		_return_flag(flag)
	else:
		carriers[flag] = 0
		flags[flag] = at
		returns[flag] = FLAG_RETURN
	return true

func _return_flag(flag: int) -> void:
	flags[flag] = bases[flag]
	carriers[flag] = 0
	returns[flag] = 0.0

func _nearby_player(players: Dictionary[int, Player], flow: Flow, team: int, at: Vector3) -> int:
	for id in players:
		if flow.teams.get(id, -1) == team and _inside(players[id], at, FLAG_RADIUS):
			return id
	return 0

func _inside(body: Player, at: Vector3, radius: float) -> bool:
	return body.combat.state != Combat.State.DEAD and body.position.distance_squared_to(at) <= radius * radius

func view() -> Dictionary:
	return {
		"hill_point": hill_point, "controller": controller,
		"flags": flags.duplicate(), "carriers": carriers.duplicate(), "returns": returns.duplicate(),
	}

func present(match_view: Dictionary, players: Dictionary[int, Player]) -> void:
	var mode: int = match_view.get("mode", -1)
	var active: bool = match_view.get("phase") == Flow.Phase.PLAYING
	var territory := mode == Flow.Mode.KING_OF_THE_HILL
	visible = active and (territory or mode == Flow.Mode.CAPTURE_THE_FLAG)
	if not visible:
		return
	var data: Dictionary = match_view.objectives
	hill.visible = territory
	hill.position = data.hill_point + Vector3.UP * 0.025
	for flag in range(2):
		var marker := flag_meshes[flag]
		marker.visible = not territory
		var holder: Player = players.get(data.carriers[flag])
		marker.position = holder.position + Vector3.UP * 1.15 if is_instance_valid(holder) else data.flags[flag]
		marker.get_child(0).visible = not is_instance_valid(holder)

func _disc(radius: float, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.04
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color, 0.48)
	instance.material_override = material
	instance.position.y = 0.025
	return instance

func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	node.material_override = material
	parent.add_child(node)
