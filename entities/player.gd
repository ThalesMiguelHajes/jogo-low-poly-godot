extends CharacterBody3D

const Combat = preload("res://components/combat.gd")
const Catalog = preload("res://resources/weapons/catalog.gd")
const CombatFX = preload("res://components/combat_fx.gd")
const Attack = preload("res://resources/attack_data.gd")
const KNIGHT = preload("res://assets/kaykit/adventurers/Knight.glb")
const Prop = preload("res://interactables/arena_prop.gd")
const PLAYER_LAYER := 2

@export var speed: float = 5.5
@export var acceleration := 43.0
@export var deceleration := 52.0
@export var turn_acceleration := 72.0
@export_range(0.0, 1.0) var windup_movement_scale := 0.28
@export_range(0.0, 1.0) var recovery_movement_scale := 0.82

var desired_move := Vector2.ZERO
var locally_controlled := false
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
var effects: CombatFX
var carrying_prop: Prop
var pickup_time := 0.0
var throw_time := 0.0
var remote_visual := false
var visual_clock := 0.0
var visual_variant := 0
var remote_combo_prompt := 0
var seen_feedback := 0
var sampled_pose := false
var last_animation: StringName
var dodge_clip: StringName = &"Dodge_Forward"
var last_visual_state := Combat.State.IDLE
var animator: AnimationPlayer
var knight: Node3D
var last_visual_position := Vector3.ZERO
var visual_velocity := Vector3.ZERO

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
	for mesh: MeshInstance3D in knight.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name).to_lower()
		if label == "badge_shield":
			shield = mesh
		if "sword" in label or "shield" in label:
			mesh.hide()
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
	var hand := knight.find_child("handslot_r", true, false) as BoneAttachment3D
	hand.add_child(weapon_socket)
	weapon_socket.position.y = 0.033
	weapon_socket.rotation.y = PI
	_show_weapon()
	effects = CombatFX.new()
	add_child(effects)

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
		model.scale = weapon.model_scale
		weapon_socket.add_child(model)
	else:
		_box(Vector3(0, weapon.grip_size.z * 0.27, 0),
			Vector3(weapon.grip_size.x, weapon.grip_size.z, weapon.grip_size.y), Color("#835536"))
		_box(Vector3(0, weapon.grip_size.z * 0.62 + weapon.blade_size.z * 0.45, 0),
			Vector3(weapon.blade_size.x, weapon.blade_size.z, weapon.blade_size.y), Color("#b9c4cf"))

func simulate(delta: float, allow_respawn: bool = true, carrying: bool = false) -> void:
	var move := Vector3(desired_move.x, 0.0, desired_move.y)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, desired_yaw)
	if carrying:
		desired_block = false
		attack_held = false
		if queued_action in [Combat.Action.ATTACK, Combat.Action.SPECIAL]:
			queued_action = Combat.Action.NONE
	combat.tick(delta, desired_block, queued_action, move, forward, attack_held, cancel_charge or carrying)
	cancel_charge = false
	queued_action = Combat.Action.NONE

	if combat.state == Combat.State.DEAD:
		collision_layer = 0
		velocity = Vector3.ZERO
		if allow_respawn and combat.remaining == 0.0:
			reset_for_spawn()
		_update_visibility()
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
		Combat.State.WINDUP:
			if is_equal_approx(combat.remaining, combat.current_attack.windup):
				rotation.y = desired_yaw
			movement *= windup_movement_scale
		Combat.State.RECOVERY:
			var progress := 1.0 - combat.remaining / maxf(combat.current_attack.recovery, 0.001)
			movement *= recovery_movement_scale * smoothstep(0.0, 1.0, progress)
		_:
			movement = Vector3.ZERO

	var planar := Vector2(velocity.x, velocity.z)
	var target := Vector2(movement.x, movement.z)
	planar = _steer(planar, target, delta)
	velocity.x = planar.x
	velocity.z = planar.y
	velocity.y -= 22.0 * delta
	move_and_slide()
	_update_visibility()

func _steer(current: Vector2, target: Vector2, delta: float) -> Vector2:
	if target.is_zero_approx():
		return current.move_toward(Vector2.ZERO, deceleration * delta)
	var turn := (1.0 - current.normalized().dot(target.normalized())) * 0.5
	var rate := lerpf(acceleration, turn_acceleration, turn) if current.length_squared() > 0.04 else acceleration
	return current.move_toward(target, rate * delta)

func present_elimination() -> void:
	collision_layer = 0
	effects.clear_dodge_trail()
	_update_visibility()

func reset_for_spawn() -> void:
	position = spawn_point
	velocity = Vector3.ZERO
	desired_move = Vector2.ZERO
	desired_block = false
	attack_held = false
	cancel_charge = false
	queued_action = Combat.Action.NONE
	respawn_count += 1
	carrying_prop = null
	pickup_time = 0.0
	throw_time = 0.0
	last_visual_position = position
	visual_velocity = Vector3.ZERO
	effects.clear_trail()
	effects.clear_dodge_trail()
	combat.reset()
	collision_layer = PLAYER_LAYER
	_update_visibility()

func apply_snapshot(at: Vector3, yaw: float, stats: Vector4, special_wait: float, visual: Vector4, prompt: int) -> void:
	remote_visual = true
	remote_combo_prompt = prompt
	target_position = at
	target_yaw = yaw
	combat.special_wait = special_wait
	combat.health = stats.x
	combat.stamina = stats.y
	combat.state = int(stats.z) as Combat.State
	if combat.state == Combat.State.CHARGING:
		combat.charge_time = visual.x
	if int(stats.w) != respawn_count:
		respawn_count = int(stats.w)
		position = at
		rotation.y = yaw
		last_visual_position = at
		visual_velocity = Vector3.ZERO
		seen_feedback = int(visual.z)
		pickup_time = 0.0
		throw_time = 0.0
		effects.clear_dodge_trail()
	_read_visual(visual)
	_update_visibility()

func set_carried_prop(next: Prop) -> void:
	if carrying_prop == next:
		return
	if next != null:
		pickup_time = 0.24
		throw_time = 0.0
	elif is_instance_valid(carrying_prop) and carrying_prop.released_as_throw:
		throw_time = 0.38
	carrying_prop = next
	_update_visibility()

func _read_visual(data: Vector4) -> void:
	visual_clock = data.x
	visual_variant = int(data.y)
	if int(data.z) != seen_feedback:
		seen_feedback = int(data.z)
		effects.impact(int(data.w))

func _process(delta: float) -> void:
	if remote_visual:
		interpolate(delta)
		visual_clock += delta if combat.state == Combat.State.CHARGING else -delta
	else:
		_read_visual(combat.visual_state())
	var sample := ((position - last_visual_position) / maxf(delta, 0.001)).limit_length(16.0)
	last_visual_position = position
	visual_velocity = visual_velocity.lerp(sample, 1.0 - exp(-14.0 * delta))
	var motion := basis.inverse() * visual_velocity
	pickup_time = maxf(0.0, pickup_time - delta)
	throw_time = maxf(0.0, throw_time - delta)
	effects.update_dodge_trail(delta, combat.state == Combat.State.DODGING)
	var lean := Vector2.ZERO
	if combat.state in [Combat.State.IDLE, Combat.State.BLOCKING, Combat.State.DODGING]:
		lean = Vector2(motion.z, -motion.x).limit_length(speed) * 0.022
	var tilt_weight := 1.0 - exp(-13.0 * delta)
	knight.rotation.x = lerpf(knight.rotation.x, lean.x, tilt_weight)
	knight.rotation.z = lerpf(knight.rotation.z, lean.y, tilt_weight)
	var charge_glow := 0.0
	if combat.state == Combat.State.CHARGING:
		charge_glow = clampf(visual_clock / combat.rules.charge_threshold, 0.0, 1.0)
	marker_material.albedo_color = tint.lerp(Color("#ffd189"), charge_glow * 0.75)
	if combat.state not in [Combat.State.ACTIVE, Combat.State.RECOVERY]:
		effects.clear_trail()
	if combat.state in [Combat.State.WINDUP, Combat.State.ACTIVE, Combat.State.RECOVERY]:
		_present_attack(weapon.attack_for_variant(visual_variant))
	elif combat.state == Combat.State.CHARGING:
		var attack := weapon.charged
		var pose := lerpf(0.03, attack.contact_pose * 0.77, clampf(visual_clock / combat.rules.charge_threshold, 0.0, 1.0))
		_pose(attack.animation, pose)
	else:
		_present_body(motion)
	last_visual_state = combat.state

func combo_prompt() -> int:
	return remote_combo_prompt if remote_visual else combat.combo_prompt()

func _present_attack(attack: Attack) -> void:
	var pose: float
	match combat.state:
		Combat.State.WINDUP:
			var progress := _elapsed(attack.windup)
			var initial_pose := attack.contact_pose * 0.72 if visual_variant == 1 else 0.03
			pose = lerpf(initial_pose, attack.contact_pose, smoothstep(0, 1, progress))
		Combat.State.ACTIVE:
			var progress := _elapsed(attack.active)
			pose = lerpf(attack.contact_pose, attack.finish_pose, progress)
			effects.strike_trail(attack, maxf(0.04, progress), 1.0, visual_variant)
		_:
			var progress := _elapsed(attack.recovery)
			pose = lerpf(attack.finish_pose, 0.98, 1.0 - pow(1.0 - progress, 1.5))
			var fade := maxf(0.0, 1.0 - (attack.recovery - maxf(0.0, visual_clock)) / 0.15)
			effects.strike_trail(attack, 1.0, fade, visual_variant)
	_pose(attack.animation, pose)

func _present_body(motion: Vector3) -> void:
	var step_rate := clampf(Vector2(motion.x, motion.z).length() / speed, 0.65, 1.25)
	match combat.state:
		Combat.State.DEAD:
			return
		Combat.State.DODGING:
			if last_visual_state != Combat.State.DODGING:
				dodge_clip = &"Dodge_Forward"
				if absf(motion.x) > absf(motion.z):
					dodge_clip = &"Dodge_Right" if motion.x > 0.0 else &"Dodge_Left"
				elif motion.z > 0.0:
					dodge_clip = &"Dodge_Backward"
			_pose(dodge_clip, _elapsed(combat.rules.dodge_duration) * 0.85)
		Combat.State.KNOCKBACK, Combat.State.STUNNED:
			_play(&"Hit_A", 0.04, 1.3)
		Combat.State.BLOCKING:
			_play(&"Blocking", 0.10)
		_:
			if pickup_time > 0.0:
				_pose(&"PickUp", lerpf(0.20, 0.55, 1.0 - pickup_time / 0.24))
			elif throw_time > 0.0:
				_pose(&"Throw", lerpf(0.30, 0.89, 1.0 - throw_time / 0.38))
			elif Vector2(motion.x, motion.z).length_squared() <= 0.16:
				if is_instance_valid(carrying_prop):
					_pose(&"PickUp", 0.55)
				else:
					_play(&"Idle", 0.15, 1.0, true)
			elif absf(motion.x) > absf(motion.z) * 1.18:
				_play(&"Running_Strafe_Right" if motion.x > 0.0 else &"Running_Strafe_Left", 0.13, step_rate, true)
			elif motion.z > 0.0:
				_play(&"Walking_Backwards", 0.13, step_rate * 1.25, true)
			else:
				_play(&"Running_A", 0.13, step_rate, true)

func _elapsed(duration: float) -> float:
	return clampf(1.0 - visual_clock / maxf(duration, 0.001), 0.0, 1.0)

func _pose(clip: StringName, position_ratio: float) -> void:
	if not sampled_pose or last_animation != clip:
		animator.speed_scale = 1.0
		animator.play(clip)
		animator.speed_scale = 0.0
		last_animation = clip
		sampled_pose = true
	animator.seek(animator.get_animation(clip).length * clampf(position_ratio, 0.0, 0.999), true)

func _play(clip: StringName, blend: float, rate: float = 1.0, repeat: bool = false) -> void:
	if sampled_pose or last_animation != clip or (repeat and not animator.is_playing()):
		animator.play(clip, blend)
		last_animation = clip
		sampled_pose = false
	animator.speed_scale = rate

func _update_visibility() -> void:
	appearance.visible = combat.state != Combat.State.DEAD
	weapon_socket.visible = not is_instance_valid(carrying_prop)
	shield.visible = combat.state == Combat.State.BLOCKING and not is_instance_valid(carrying_prop)

func interpolate(delta: float) -> void:
	var response := 31.0 if locally_controlled else 22.0
	var weight := 1.0 - exp(-response * delta)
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
	weapon_socket.add_child(visual)
