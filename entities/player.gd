extends CharacterBody3D

@export var speed: float = 5.5
@export var acceleration: float = 29.0
@export var deceleration: float = 35.0

var desired_move := Vector2.ZERO
var desired_yaw := 0.0
var target_position := Vector3.ZERO
var target_yaw := 0.0
var tint := Color.WHITE

func _ready() -> void:
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.55
	capsule.radius = 0.43
	collider.shape = capsule
	collider.position.y = 0.775
	add_child(collider)
	_box(Vector3(0, 0.68, 0), Vector3(0.75, 0.8, 0.6), tint)
	_box(Vector3(0, 1.28, 0), Vector3(0.49, 0.45, 0.48), Color("#d6ba8f"))
	_box(Vector3(0, 1.28, -0.27), Vector3(0.33, 0.12, 0.1), Color("#2c3037"))
	_box(Vector3(0.38, 0.7, -0.38), Vector3(0.17, 0.2, 0.62), Color("#b9c4cf"))

func simulate(delta: float) -> void:
	var movement := Vector3(desired_move.x, 0.0, desired_move.y) * speed
	var rate := deceleration if desired_move.is_zero_approx() else acceleration
	velocity.x = move_toward(velocity.x, movement.x, rate * delta)
	velocity.z = move_toward(velocity.z, movement.z, rate * delta)
	velocity.y -= 22.0 * delta
	rotation.y = desired_yaw
	move_and_slide()

func interpolate(delta: float) -> void:
	var weight := 1.0 - exp(-20.0 * delta)
	position = position.lerp(target_position, weight)
	rotation.y = lerp_angle(rotation.y, target_yaw, weight)

func _box(at: Vector3, size: Vector3, color: Color) -> void:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	visual.material_override = material
	visual.position = at
	add_child(visual)
