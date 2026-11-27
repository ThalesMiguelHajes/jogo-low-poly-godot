class_name SteelCombat
extends Node3D

enum State { IDLE, WINDUP, ACTIVE, RECOVERY, BLOCKING, DODGING, STUNNED, KNOCKBACK, DEAD }
enum Action { NONE, ATTACK, DODGE }

const Rules = preload("res://resources/combat_rules.gd")
const HURT_LAYER := 4

var rules: Rules = preload("res://resources/longsword_rules.tres")
var health: float
var stamina: float
var state := State.IDLE
var remaining := 0.0
var dodge_wait := 0.0
var forced_velocity := Vector3.ZERO
var hitbox: Area3D
var hurtbox: Area3D
var targets: Dictionary[int, bool] = {}

func _ready() -> void:
	health = rules.max_health
	stamina = rules.max_stamina

	hurtbox = Area3D.new()
	hurtbox.collision_layer = HURT_LAYER
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.55
	capsule.radius = 0.43
	_add_shape(hurtbox, capsule, Vector3.UP * 0.775)

	hitbox = Area3D.new()
	hitbox.collision_layer = 0
	hitbox.collision_mask = HURT_LAYER
	hitbox.monitorable = false
	var box := BoxShape3D.new()
	box.size = Vector3(rules.sword_width, 1.2, rules.sword_reach)
	_add_shape(hitbox, box, Vector3(0, 0.8, -rules.sword_reach * 0.5))

func tick(delta: float, blocking: bool, action: Action, move: Vector3, forward: Vector3) -> void:
	dodge_wait = maxf(0.0, dodge_wait - delta)
	remaining = maxf(0.0, remaining - delta)
	if remaining == 0.0:
		match state:
			State.WINDUP: _enter(State.ACTIVE, rules.active)
			State.ACTIVE: _enter(State.RECOVERY, rules.recovery)
			State.RECOVERY, State.DODGING, State.STUNNED, State.KNOCKBACK: _enter(State.IDLE)
	if state != State.IDLE and state != State.BLOCKING:
		return
	stamina = minf(rules.max_stamina, stamina + rules.stamina_regen * delta * (0.35 if blocking else 1.0))
	if action == Action.DODGE and dodge_wait == 0.0 and stamina >= rules.dodge_cost:
		stamina -= rules.dodge_cost
		dodge_wait = rules.dodge_cooldown
		forced_velocity = (forward if move.is_zero_approx() else move.normalized()) * rules.dodge_speed
		_enter(State.DODGING, rules.dodge_duration)
	elif action == Action.ATTACK and not blocking and stamina >= rules.sword_cost:
		stamina -= rules.sword_cost
		targets.clear()
		_enter(State.WINDUP, rules.windup)
	else:
		_enter(State.BLOCKING if blocking else State.IDLE)

func strike() -> void:
	if state != State.ACTIVE:
		return
	for area in hitbox.get_overlapping_areas():
		var victim := area.get_parent() as SteelCombat
		if victim == self or not is_instance_valid(victim) or victim.is_queued_for_deletion():
			continue
		var target_id := victim.get_instance_id()
		if targets.has(target_id):
			continue
		var offset := victim.global_position - global_position
		var direction := Vector3(offset.x, 0, offset.z).normalized()
		if direction.dot(-global_basis.z) <= 0.0:
			continue
		var height := Vector3.UP * 0.65
		var wall := PhysicsRayQueryParameters3D.create(global_position + height, victim.global_position + height, 1)
		if not get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
			continue
		targets[target_id] = true
		victim.receive_hit(direction, rules.sword_damage, rules.knockback_speed)

func receive_hit(direction: Vector3, damage: float, impulse: float) -> void:
	if state == State.DEAD or (state == State.DODGING and remaining > rules.dodge_duration - rules.dodge_invulnerability):
		return
	if state == State.BLOCKING and (-direction).dot(-global_basis.z) >= rules.block_facing_dot:
		stamina = maxf(0.0, stamina - rules.block_cost)
		if stamina > 0.0:
			health = maxf(0.0, health - damage * rules.block_damage_scale)
			if health == 0.0:
				_enter(State.DEAD, rules.respawn_delay)
			return
		_enter(State.STUNNED, rules.guard_break)
	else:
		forced_velocity = direction * impulse
		_enter(State.KNOCKBACK, rules.knockback_duration)
	health = maxf(0.0, health - damage)
	if health == 0.0:
		_enter(State.DEAD, rules.respawn_delay)

func reset() -> void:
	health = rules.max_health
	stamina = rules.max_stamina
	dodge_wait = 0.0
	targets.clear()
	_enter(State.IDLE)

func _enter(next: State, duration: float = 0.0) -> void:
	state = next
	remaining = duration

func _add_shape(area: Area3D, shape: Shape3D, at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	area.add_child(collider)
	add_child(area)
