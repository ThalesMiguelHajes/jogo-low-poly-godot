extends RigidBody3D

signal impact(prop: RigidBody3D, target: Node3D, incoming: Vector3)

const Data = preload("res://resources/prop_data.gd")
const PROP_LAYER := 8
const SOLID_MASK := 1 | 2 | PROP_LAYER

var data: Data
var origin: Vector3
var carrier := 0
var thrower := 0
var released_as_throw := false
var flight_time := 0.0
var broken := false
var target_pose := Transform3D.IDENTITY
var collider: BoxShape3D
var incoming_velocity := Vector3.ZERO

func _ready() -> void:
	mass = data.mass
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 6
	body_entered.connect(_on_contact)
	collider = BoxShape3D.new()
	collider.size = data.collider_size
	var collision := CollisionShape3D.new()
	collision.shape = collider
	add_child(collision)
	var model := data.model.instantiate() as Node3D
	model.position.y = -data.collider_size.y * 0.5
	add_child(model)
	reset(false)

func reset(simulate: bool, enabled: bool = true) -> void:
	carrier = 0
	thrower = 0
	released_as_throw = false
	flight_time = 0.0
	incoming_velocity = Vector3.ZERO
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis.IDENTITY, origin)
	target_pose = global_transform
	show_available(enabled, simulate)

func show_available(enabled: bool, simulate: bool) -> void:
	broken = not enabled
	visible = enabled
	freeze = not (enabled and simulate)
	collision_layer = PROP_LAYER if enabled and simulate else 0
	collision_mask = SOLID_MASK if enabled and simulate else 0

func pick_up(id: int) -> void:
	carrier = id
	thrower = 0
	released_as_throw = false
	flight_time = 0.0
	show_available(true, false)

func release(at: Vector3, velocity: Vector3, source: int) -> void:
	carrier = 0
	thrower = source
	released_as_throw = source != 0
	flight_time = 2.0 if source != 0 else 0.0
	global_transform = Transform3D(Basis.IDENTITY, at)
	show_available(true, true)
	sleeping = false
	linear_velocity = velocity
	incoming_velocity = velocity
	angular_velocity = Vector3.ZERO

func sample_motion(delta: float) -> void:
	if thrower != 0:
		flight_time = maxf(0.0, flight_time - delta)
		if flight_time == 0.0:
			thrower = 0
		incoming_velocity = linear_velocity

func follow_carrier(body: Node3D) -> void:
	global_transform = Transform3D(body.global_basis, body.global_position + Vector3.UP * 1.35 - body.global_basis.z * 0.85)

func accept_snapshot(pose: Transform3D, owner_id: int, unavailable: bool, was_thrown: bool, snap: bool) -> void:
	if snap or owner_id != carrier or unavailable != broken:
		global_transform = pose
	target_pose = pose
	carrier = owner_id
	released_as_throw = was_thrown
	show_available(not unavailable, false)

func interpolate(delta: float) -> void:
	if not broken:
		global_transform = global_transform.interpolate_with(target_pose, 1.0 - exp(-19.0 * delta))

func _on_contact(body: Node3D) -> void:
	if thrower != 0:
		impact.emit(self, body, incoming_velocity)
