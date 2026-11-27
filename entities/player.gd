extends CharacterBody3D

const Combat = preload("res://components/combat.gd")
const PLAYER_LAYER := 2

@export var speed: float = 5.5
@export var acceleration: float = 29.0
@export var deceleration: float = 35.0

var desired_move := Vector2.ZERO
var desired_yaw := 0.0
var target_position := Vector3.ZERO
var target_yaw := 0.0
var tint := Color.WHITE
var spawn_point := Vector3.ZERO
var desired_block := false
var queued_action := Combat.Action.NONE
var respawn_count := 0
var combat: Combat
var appearance: Node3D
var sword: MeshInstance3D
var shield: MeshInstance3D

func _ready() -> void:
	collision_layer = PLAYER_LAYER
	collision_mask = 1 | PLAYER_LAYER
	appearance = Node3D.new()
	add_child(appearance)
	combat = Combat.new()
	add_child(combat)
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
	sword = _box(Vector3(0.38, 0.7, -0.38), Vector3(0.17, 0.2, 0.62), Color("#b9c4cf"))
	shield = _box(Vector3(-0.25, 0.79, -0.49), Vector3(0.49, 0.62, 0.12), Color("#ad8655"))
	shield.hide()

func simulate(delta: float) -> void:
	var move := Vector3(desired_move.x, 0.0, desired_move.y)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, desired_yaw)
	combat.tick(delta, desired_block, queued_action, move, forward)
	queued_action = Combat.Action.NONE

	if combat.state == Combat.State.DEAD:
		collision_layer = 0
		velocity = Vector3.ZERO
		if combat.remaining == 0.0:
			position = spawn_point
			respawn_count += 1
			combat.reset()
			collision_layer = PLAYER_LAYER
		_update_appearance()
		return

	var movement := move * speed
	match combat.state:
		Combat.State.IDLE, Combat.State.BLOCKING:
			rotation.y = desired_yaw
			if combat.state == Combat.State.BLOCKING:
				movement *= 0.45
		Combat.State.DODGING, Combat.State.KNOCKBACK:
			movement = combat.forced_velocity
			velocity.x = movement.x
			velocity.z = movement.z
		_:
			if combat.state == Combat.State.WINDUP and is_equal_approx(combat.remaining, combat.rules.windup):
				rotation.y = desired_yaw
			movement = Vector3.ZERO

	var rate := deceleration if movement.is_zero_approx() else acceleration
	velocity.x = move_toward(velocity.x, movement.x, rate * delta)
	velocity.z = move_toward(velocity.z, movement.z, rate * delta)
	velocity.y -= 22.0 * delta
	move_and_slide()
	_update_appearance()

func apply_snapshot(at: Vector3, yaw: float, stats: Vector4) -> void:
	target_position = at
	target_yaw = yaw
	combat.health = stats.x
	combat.stamina = stats.y
	combat.state = int(stats.z) as Combat.State
	if int(stats.w) != respawn_count:
		respawn_count = int(stats.w)
		position = at
		rotation.y = yaw
	_update_appearance()

func _update_appearance() -> void:
	appearance.visible = combat.state != Combat.State.DEAD
	shield.visible = combat.state == Combat.State.BLOCKING
	match combat.state:
		Combat.State.WINDUP: sword.rotation.y = -0.95
		Combat.State.ACTIVE: sword.rotation.y = 0.85
		Combat.State.RECOVERY: sword.rotation.y = 0.4
		_: sword.rotation.y = 0.0

func interpolate(delta: float) -> void:
	var weight := 1.0 - exp(-20.0 * delta)
	position = position.lerp(target_position, weight)
	rotation.y = lerp_angle(rotation.y, target_yaw, weight)

func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	visual.material_override = material
	visual.position = at
	appearance.add_child(visual)
	return visual
