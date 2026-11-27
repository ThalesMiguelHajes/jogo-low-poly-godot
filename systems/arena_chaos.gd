extends Node3D

enum Level { LOW, NORMAL, HIGH, ABSOLUTE }
enum Action { PICK_UP, DROP, THROW }

const Prop = preload("res://interactables/arena_prop.gd")
const Hazard = preload("res://interactables/arena_hazard.gd")
const Player = preload("res://entities/player.gd")
const Combat = preload("res://components/combat.gd")
const Attack = preload("res://resources/attack_data.gd")
const CHAIR = preload("res://resources/props/chair.tres")
const BARREL = preload("res://resources/props/barrel.tres")

const LOCATIONS: Array[Vector3] = [
	Vector3(-7.3, 0, -5), Vector3(7.3, 0, 5), Vector3(-6, 0, 5), Vector3(6, 0, -5),
	Vector3(-2.6, 0, -6), Vector3(2.6, 0, 6), Vector3(8, 0, -6.5), Vector3(-8, 0, 6.5),
]
const ZONES: Array[Vector3] = [
	Vector3(-3.1, 0, 0), Vector3(3.1, 0, 0), Vector3(0, 0, 3.1), Vector3(0, 0, -3.1),
]
const PROP_LIMITS := [4, 6, 7, 8]
const INTERVALS := [24.0, 15.0, 10.0, 6.0]
const PICKUP_RANGE := 2.05
const WARNING_TIME := 1.25
const ACTIVE_TIME := 0.65

var props: Array[Prop] = []
var hazard: Hazard
var event_time := 0.0
var hazard_enabled := false
var level := Level.NORMAL
var queued: Dictionary[int, Action] = {}
var contacts: Array[Array] = []
var affected: Dictionary[int, bool] = {}
var rng := RandomNumberGenerator.new()
var last_zone := -1

func _ready() -> void:
	for index in range(LOCATIONS.size()):
		var prop := Prop.new()
		prop.data = CHAIR if index % 4 < 2 else BARREL
		prop.origin = LOCATIONS[index] + Vector3.UP * (prop.data.collider_size.y * 0.5 + 0.02)
		prop.impact.connect(_queue_contact)
		props.append(prop)
		add_child(prop)
	hazard = Hazard.new()
	add_child(hazard)
	reset(Level.NORMAL, false, false)

func reset(chaos_level: Level, events: bool, simulate: bool) -> void:
	level = chaos_level
	hazard_enabled = events
	event_time = INTERVALS[chaos_level]
	queued.clear()
	contacts.clear()
	affected.clear()
	last_zone = -1
	for index in range(props.size()):
		props[index].reset(simulate, index < PROP_LIMITS[level])
	hazard.update_visual(Hazard.State.INACTIVE, 0, Vector3.ZERO)

func finish() -> void:
	queued.clear()
	contacts.clear()
	for prop in props:
		prop.freeze = true
	hazard.update_visual(Hazard.State.INACTIVE, 0, Vector3.ZERO)

func request(id: int, action: Action) -> void:
	if not queued.has(id):
		queued[id] = action

func carried_by(id: int) -> Prop:
	if id == 0:
		return null
	for prop in props:
		if prop.carrier == id:
			return prop
	return null

func tick(delta: float, players: Dictionary[int, Player]) -> void:
	for contact in contacts:
		if is_instance_valid(contact[1]):
			_resolve_impact(contact[0], contact[1], contact[2], players)
	contacts.clear()

	for prop in props:
		if prop.carrier != 0:
			var body: Player = players.get(prop.carrier)
			if not is_instance_valid(body) or body.combat.state == Combat.State.DEAD:
				_release_on_departure(prop)
			else:
				prop.follow_carrier(body)
		elif not prop.broken:
			prop.sample_motion(delta)
			if prop.global_position.y < -3.0:
				prop.reset(true)

	for id in queued:
		var body: Player = players.get(id)
		if is_instance_valid(body) and body.combat.state == Combat.State.IDLE:
			_act(id, body, queued[id])
	queued.clear()
	if hazard_enabled:
		_tick_hazard(delta, players)

func _act(id: int, body: Player, action: Action) -> void:
	var prop := carried_by(id)
	if action == Action.PICK_UP:
		if prop == null:
			_pick_nearest(id, body)
		return
	if prop == null:
		return
	var forward := -body.global_basis.z
	var at := body.global_position + Vector3.UP * 1.12 + forward * 1.05
	var space := get_world_3d().direct_space_state
	var bottom_offset := Vector3.UP * (prop.collider.size.y * 0.5 - 0.02)
	var start := body.global_position + Vector3.UP * 1.12
	var line := PhysicsRayQueryParameters3D.create(start - bottom_offset, at - bottom_offset, 1)
	var placement := PhysicsShapeQueryParameters3D.new()
	placement.shape = prop.collider
	placement.transform = Transform3D(Basis.IDENTITY, at)
	placement.collision_mask = Prop.SOLID_MASK
	placement.exclude = [body.get_rid(), prop.get_rid()]
	if not space.intersect_ray(line).is_empty() or not space.intersect_shape(placement, 1).is_empty():
		return
	if action == Action.THROW:
		prop.release(at, forward * prop.data.throw_speed + Vector3.UP * 1.8, id)
	else:
		prop.release(at, forward, 0)

func _pick_nearest(id: int, body: Player) -> void:
	var anchor := body.global_position + Vector3.UP * 0.65
	var distance := PICKUP_RANGE * PICKUP_RANGE
	var nearest: Prop
	var space := get_world_3d().direct_space_state
	for prop in props:
		if prop.broken or prop.carrier != 0 or prop.thrower != 0:
			continue
		var delta := anchor.distance_squared_to(prop.global_position)
		if delta >= distance:
			continue
		var sight := PhysicsRayQueryParameters3D.create(anchor, prop.global_position, 1)
		if space.intersect_ray(sight).is_empty():
			nearest = prop
			distance = delta
	if nearest != null:
		nearest.pick_up(id)
		nearest.follow_carrier(body)

func _release_on_departure(prop: Prop) -> void:
	var space := get_world_3d().direct_space_state
	var placement := PhysicsShapeQueryParameters3D.new()
	placement.shape = prop.collider
	placement.transform = prop.global_transform
	placement.collision_mask = Prop.SOLID_MASK
	placement.exclude = [prop.get_rid()]
	if space.intersect_shape(placement, 1).is_empty():
		prop.release(prop.global_position, Vector3.ZERO, 0)
	else:
		prop.reset(true)

func _queue_contact(prop: RigidBody3D, target: Node3D, incoming: Vector3) -> void:
	contacts.append([prop, target, incoming])

func _resolve_impact(prop: Prop, target: Node3D, incoming: Vector3, players: Dictionary[int, Player]) -> void:
	if not is_instance_valid(target) or prop.thrower == 0 or prop.broken:
		return
	var speed := incoming.length()
	if target is Player:
		var source: Player = players.get(prop.thrower)
		if target == source or target.combat.state == Combat.State.DEAD or speed < prop.data.minimum_impact_speed:
			return
		var attack := Attack.new()
		var strength := clampf(speed / prop.data.throw_speed, 0.25, 1.0)
		attack.damage = prop.data.max_damage * strength
		attack.knockback = prop.data.max_knockback * strength
		attack.guard_damage = attack.damage * 0.8
		var direction := Vector3(incoming.x, 0.0, incoming.z).normalized()
		target.combat.receive_hit(direction, attack, source.combat if is_instance_valid(source) else null)
		_maybe_break(prop, speed)
		prop.thrower = 0
	elif speed >= prop.data.minimum_impact_speed:
		if target is Prop:
			_maybe_break(target, speed)
		_maybe_break(prop, speed)

func _maybe_break(prop: Prop, speed: float) -> void:
	if prop.data.break_speed > 0.0 and speed >= prop.data.break_speed:
		prop.thrower = 0
		prop.carrier = 0
		prop.show_available(false, false)

func _tick_hazard(delta: float, players: Dictionary[int, Player]) -> void:
	event_time -= delta
	if event_time <= 0.0:
		match hazard.state:
			Hazard.State.INACTIVE:
				last_zone = (last_zone + rng.randi_range(1, ZONES.size() - 1)) % ZONES.size()
				hazard.update_visual(Hazard.State.WARNING, rng.randi_range(0, 1), ZONES[last_zone])
				event_time = WARNING_TIME
			Hazard.State.WARNING:
				affected.clear()
				hazard.update_visual(Hazard.State.ACTIVE, hazard.kind, hazard.position)
				event_time = ACTIVE_TIME
			Hazard.State.ACTIVE:
				hazard.update_visual(Hazard.State.INACTIVE, hazard.kind, hazard.position)
				event_time = INTERVALS[level]
	if hazard.state != Hazard.State.ACTIVE:
		return
	for id in players:
		var body := players[id]
		var offset := body.global_position - hazard.global_position
		if affected.has(id) or body.combat.state == Combat.State.DEAD or offset.length_squared() > pow(hazard.radius(), 2.0):
			continue
		affected[id] = true
		var damage := Attack.new()
		damage.damage = 25.0 if hazard.kind == 0 else 20.0
		damage.knockback = 5.5
		damage.blockable = false
		var direction := Vector3(offset.x, 0.0, offset.z).normalized()
		body.combat.receive_hit(direction, damage)

func snapshot() -> Array:
	var states: Array = []
	for prop in props:
		states.append([prop.global_transform, prop.carrier, prop.broken])
	return [states, hazard.state, hazard.kind, hazard.position]

func apply_snapshot(data: Array, snap: bool = false) -> void:
	for index in range(props.size()):
		var state: Array = data[0][index]
		props[index].accept_snapshot(state[0], state[1], state[2], snap)
	hazard.update_visual(data[1], data[2], data[3])

func interpolate(delta: float, players: Dictionary[int, Player]) -> void:
	for prop in props:
		if prop.carrier != 0 and players.has(prop.carrier):
			prop.follow_carrier(players[prop.carrier])
		else:
			prop.interpolate(delta)
