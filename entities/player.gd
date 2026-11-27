extends CharacterBody3D

const Combat = preload("res://components/combat.gd")
const Catalog = preload("res://resources/weapons/catalog.gd")
const KNIGHT = preload("res://assets/kaykit/adventurers/Knight.glb")
const Prop = preload("res://interactables/arena_prop.gd")
const PLAYER_LAYER := 2

@export var speed: float = 5.5
@export var acceleration: float = 29.0
@export var deceleration: float = 35.0

var desired_move := Vector2.ZERO
var desired_yaw := 0.0
var target_position := Vector3.ZERO
var target_yaw := 0.0
var tint := Color.WHITE
var marker_material: StandardMaterial3D
var spawn_point := Vector3.ZERO
var desired_block := false
var weapon: Catalog.Weapon = Catalog.ALL[0]
var attack_held := false
var cancel_charge := false
var queued_action := Combat.Action.NONE
var respawn_count := 0
var combat: Combat
var appearance: Node3D
var weapon_socket: Node3D
var shield: MeshInstance3D
var spinning := false
var spin_progress := 0.0
var animator: AnimationPlayer
var knight: Node3D
var last_visual_position := Vector3.ZERO

func _ready() -> void:
	collision_layer = PLAYER_LAYER
	collision_mask = 1 | PLAYER_LAYER | Prop.PROP_LAYER
	appearance = Node3D.new()
	add_child(appearance)
	combat = Combat.new()
	combat.weapon = weapon
	add_child(combat)
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.55
	capsule.radius = 0.43
	collider.shape = capsule
	collider.position.y = 0.775
	add_child(collider)
	knight = KNIGHT.instantiate() as Node3D
	knight.rotation.y = PI
	knight.scale = Vector3.ONE * 0.85
	appearance.add_child(knight)
	for mesh in knight.find_children("*", "MeshInstance3D", true, false):
		if "sword" in mesh.name.to_lower() or "shield" in mesh.name.to_lower():
			(mesh as MeshInstance3D).hide()
	animator = knight.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	last_visual_position = position
	var ring := MeshInstance3D.new()
	var marker := TorusMesh.new()
	marker.inner_radius = 0.44
	marker.outer_radius = 0.53
	ring.mesh = marker
	ring.position.y = 0.038
	marker_material = StandardMaterial3D.new()
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_material.albedo_color = tint
	ring.material_override = marker_material
	appearance.add_child(ring)
	weapon_socket = Node3D.new()
	weapon_socket.position = Vector3(0.38, 0.7, -0.12)
	appearance.add_child(weapon_socket)
	_show_weapon()
	shield = _box(Vector3(-0.25, 0.79, -0.49), Vector3(0.49, 0.62, 0.12), Color("#ad8655"))
	shield.hide()

func equip(selected: Catalog.Weapon, color: Color) -> void:
	if color != tint:
		tint = color
		marker_material.albedo_color = color
	if weapon != selected:
		weapon = selected
		combat.weapon = selected
		_show_weapon()

func _show_weapon() -> void:
	for attachment in weapon_socket.get_children():
		attachment.queue_free()
	if weapon == Catalog.UNARMED:
		return
	if weapon.model != null:
		var model := weapon.model.instantiate() as Node3D
		model.rotation.x = -PI * 0.5
		model.scale = Vector3.ONE * 0.60
		weapon_socket.add_child(model)
	else:
		_box(Vector3(0, 0, -weapon.grip_size.z * 0.33), weapon.grip_size, Color("#835536"), weapon_socket)
		_box(Vector3(0, 0, -weapon.grip_size.z * 0.65 - weapon.blade_size.z * 0.45),
			weapon.blade_size, Color("#b9c4cf"), weapon_socket)

func simulate(delta: float, allow_respawn: bool = true) -> void:
	var move := Vector3(desired_move.x, 0.0, desired_move.y)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, desired_yaw)
	combat.tick(delta, desired_block, queued_action, move, forward, attack_held, cancel_charge)
	cancel_charge = false
	queued_action = Combat.Action.NONE

	if combat.state == Combat.State.DEAD:
		collision_layer = 0
		velocity = Vector3.ZERO
		if allow_respawn and combat.remaining == 0.0:
			reset_for_spawn()
		_update_appearance()
		return

	var movement := move * speed * weapon.movement_scale
	match combat.state:
		Combat.State.IDLE, Combat.State.BLOCKING:
			rotation.y = desired_yaw
			if combat.state == Combat.State.BLOCKING:
				movement *= 0.45
		Combat.State.CHARGING:
			rotation.y = desired_yaw
			movement *= 0.45
		Combat.State.DODGING, Combat.State.KNOCKBACK:
			movement = combat.forced_velocity
			velocity.x = movement.x
			velocity.z = movement.z
		Combat.State.ACTIVE:
			movement = -basis.z * combat.current_attack.advance_speed
			if combat.current_attack.advance_speed > 0.0:
				velocity.x = movement.x
				velocity.z = movement.z
		_:
			if combat.state == Combat.State.WINDUP and is_equal_approx(combat.remaining, combat.current_attack.windup):
				rotation.y = desired_yaw
			movement = Vector3.ZERO

	var rate := deceleration if movement.is_zero_approx() else acceleration
	velocity.x = move_toward(velocity.x, movement.x, rate * delta)
	velocity.z = move_toward(velocity.z, movement.z, rate * delta)
	velocity.y -= 22.0 * delta
	move_and_slide()
	_update_appearance(combat.state == Combat.State.ACTIVE and combat.current_attack.radial)

func present_elimination() -> void:
	collision_layer = 0
	_update_appearance()

func reset_for_spawn() -> void:
	position = spawn_point
	velocity = Vector3.ZERO
	desired_move = Vector2.ZERO
	desired_block = false
	attack_held = false
	cancel_charge = false
	queued_action = Combat.Action.NONE
	respawn_count += 1
	combat.reset()
	collision_layer = PLAYER_LAYER
	_update_appearance()

func apply_snapshot(at: Vector3, yaw: float, stats: Vector4, special_wait: float, spin: bool) -> void:
	target_position = at
	target_yaw = yaw
	combat.special_wait = special_wait
	combat.health = stats.x
	combat.stamina = stats.y
	combat.state = int(stats.z) as Combat.State
	if int(stats.w) != respawn_count:
		respawn_count = int(stats.w)
		position = at
		rotation.y = yaw
	_update_appearance(spin)

func _process(delta: float) -> void:
	var moved := position.distance_squared_to(last_visual_position) > 0.00009
	last_visual_position = position
	var clip := "Running_A" if moved else "Idle"
	match combat.state:
		Combat.State.CHARGING, Combat.State.WINDUP: clip = "2H_Melee_Idle"
		Combat.State.ACTIVE, Combat.State.RECOVERY:
			clip = "Unarmed_Melee_Attack_Punch_A" if weapon == Catalog.UNARMED else "2H_Melee_Attack_Slice"
		Combat.State.BLOCKING: clip = "Blocking"
		Combat.State.DODGING: clip = "Dodge_Forward"
		Combat.State.STUNNED, Combat.State.KNOCKBACK: clip = "Hit_A"
	if spinning:
		clip = "2H_Melee_Attack_Spin"
	if animator.assigned_animation != clip:
		animator.play(clip, 0.08)
	elif moved and clip == "Running_A" and not animator.is_playing():
		animator.play(clip)
	if spinning:
		spin_progress = minf(1.0, spin_progress + delta / weapon.special.active)
		appearance.rotation.y = -TAU * spin_progress

func _update_appearance(spin: bool = false) -> void:
	if spin != spinning:
		spinning = spin
		spin_progress = 0.0
		appearance.rotation.y = 0.0
	appearance.visible = combat.state != Combat.State.DEAD
	shield.visible = combat.state == Combat.State.BLOCKING
	match combat.state:
		Combat.State.CHARGING: weapon_socket.rotation.y = -1.35
		Combat.State.WINDUP: weapon_socket.rotation.y = -0.95
		Combat.State.ACTIVE: weapon_socket.rotation.y = 0.85
		Combat.State.RECOVERY: weapon_socket.rotation.y = 0.4
		_: weapon_socket.rotation.y = 0.0

func interpolate(delta: float) -> void:
	var weight := 1.0 - exp(-20.0 * delta)
	position = position.lerp(target_position, weight)
	rotation.y = lerp_angle(rotation.y, target_yaw, weight)

func _box(at: Vector3, size: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	visual.material_override = material
	visual.position = at
	(appearance if parent == null else parent).add_child(visual)
	return visual
