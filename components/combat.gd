class_name SteelCombat
extends Node3D

enum State { IDLE, WINDUP, ACTIVE, RECOVERY, BLOCKING, DODGING, STUNNED, KNOCKBACK, DEAD, CHARGING }
enum Action { NONE, ATTACK, DODGE, SPECIAL, RELEASE_ATTACK, CANCEL_ATTACK, PRESS_GUARD, RELEASE_GUARD }
enum Feedback { NONE, HIT, GUARD, PARRY }

const Rules = preload("res://resources/combat_rules.gd")
const Catalog = preload("res://resources/weapons/catalog.gd")
const Attack = preload("res://resources/attack_data.gd")
const HURT_LAYER := 4

var team := -1
var friendly_fire := false
var rules: Rules = preload("res://resources/default_combat_rules.tres")
var weapon: Catalog.Weapon = Catalog.ALL[0]
var health: float
var stamina: float
var state := State.IDLE
var remaining := 0.0
var dodge_wait := 0.0
var dodge_buffer := 0.0
var special_wait := 0.0
var parry_remaining := 0.0
var charge_time := 0.0
var quick_attack: Attack
var combo_next := 0
var combo_wait := 0.0
var combo_queued := false
var forced_velocity := Vector3.ZERO
var hitbox: Area3D
var hurtbox: Area3D
var hit_shape: CollisionShape3D
var current_attack: Attack
var feedback := Feedback.NONE
var feedback_serial := 0
var last_attacker: SteelCombat
var last_push_source: SteelCombat
var push_credit_remaining := 0.0
const FALL_CREDIT_TIME := 2.0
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
	var hurt_shape := CollisionShape3D.new()
	hurt_shape.shape = capsule
	hurt_shape.position = Vector3.UP * 0.775
	hurtbox.add_child(hurt_shape)
	add_child(hurtbox)

	hitbox = Area3D.new()
	hitbox.collision_layer = 0
	hitbox.collision_mask = HURT_LAYER
	hitbox.monitorable = false
	hit_shape = CollisionShape3D.new()
	hitbox.add_child(hit_shape)
	add_child(hitbox)

func tick(delta: float, blocking: bool, action: Action, move: Vector3, forward: Vector3,
		attack_held: bool = false, cancel_charge: bool = false) -> void:
	if cancel_charge or blocking:
		_clear_combo()
	elif state == State.IDLE and combo_wait > 0.0:
		combo_wait = maxf(0.0, combo_wait - delta)
		if combo_wait == 0.0:
			_clear_combo()
	push_credit_remaining = maxf(0.0, push_credit_remaining - delta)
	dodge_wait = maxf(0.0, dodge_wait - delta)
	dodge_buffer = maxf(0.0, dodge_buffer - delta)
	if action == Action.DODGE and (state == State.RECOVERY or state in [State.IDLE, State.BLOCKING]) \
			and remaining <= rules.dodge_buffer_time and dodge_wait <= rules.dodge_buffer_time:
		dodge_buffer = rules.dodge_buffer_time
	special_wait = maxf(0.0, special_wait - delta)
	parry_remaining = maxf(0.0, parry_remaining - delta)
	remaining = maxf(0.0, remaining - delta)
	if state == State.RECOVERY and action == Action.ATTACK and combo_next > 0 and remaining <= weapon.combo_buffer:
		combo_queued = true
	if state == State.CHARGING:
		charge_time += delta
		if cancel_charge:
			quick_attack = null
			_enter(State.IDLE)
		elif not attack_held or charge_time >= rules.charge_limit:
			var attack := weapon.charged if charge_time >= rules.charge_threshold else quick_attack
			quick_attack = null
			if not _start_attack(attack if attack != null else weapon.normal):
				_clear_combo()
				_enter(State.IDLE)
		return
	if remaining == 0.0:
		match state:
			State.WINDUP: _enter(State.ACTIVE, current_attack.active)
			State.ACTIVE: _enter(State.RECOVERY, current_attack.recovery)
			State.RECOVERY:
				combo_wait = weapon.combo_window if combo_next > 0 else 0.0
				_enter(State.IDLE)
			State.DODGING, State.STUNNED, State.KNOCKBACK: _enter(State.IDLE)
	if state != State.IDLE and state != State.BLOCKING:
		return
	stamina = minf(rules.max_stamina, stamina + rules.stamina_regen * delta * (0.35 if blocking else 1.0))
	if (action == Action.DODGE or dodge_buffer > 0.0) and dodge_wait == 0.0 and stamina >= rules.dodge_cost:
		dodge_buffer = 0.0
		stamina -= rules.dodge_cost
		dodge_wait = rules.dodge_cooldown
		forced_velocity = (forward if move.is_zero_approx() else move.normalized()) * rules.dodge_speed
		_enter(State.DODGING, rules.dodge_duration)
		return
	if not blocking:
		if (action == Action.ATTACK or combo_queued) and not cancel_charge:
			var next := weapon.combo_followups[combo_next - 1] if combo_next > 0 else weapon.normal
			combo_queued = false
			if stamina >= next.stamina_cost:
				if attack_held:
					quick_attack = next
					charge_time = 0.0
					_enter(State.CHARGING)
				else:
					_start_attack(next)
				return
			_clear_combo()
		if action == Action.SPECIAL and weapon.special != null and special_wait == 0.0 and _start_attack(weapon.special):
			special_wait = weapon.special_cooldown
			return
	if blocking and state != State.BLOCKING:
		parry_remaining = rules.parry_window
	_enter(State.BLOCKING if blocking else State.IDLE)

func _start_attack(attack: Attack) -> bool:
	if stamina < attack.stamina_cost:
		return false
	stamina -= attack.stamina_cost
	targets.clear()
	current_attack = attack
	_clear_combo()
	if not weapon.combo_followups.is_empty():
		var index := weapon.combo_followups.find(attack)
		if attack == weapon.normal:
			combo_next = 1
		elif index >= 0 and index + 1 < weapon.combo_followups.size():
			combo_next = index + 2
	if attack.radial or attack.sweep_arc_degrees > 0.0:
		var sphere := SphereShape3D.new()
		sphere.radius = attack.reach
		hit_shape.shape = sphere
		hit_shape.position = Vector3.UP * 0.8
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(attack.width, 1.2, attack.reach)
		hit_shape.shape = box
		hit_shape.position = Vector3(0, 0.8, -attack.reach * 0.5)
	_enter(State.WINDUP, attack.windup)
	return true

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
		var arc := current_attack.sweep_arc_degrees
		var min_dot := cos(deg_to_rad(arc * 0.5)) if arc > 0.0 else 0.0
		if not current_attack.radial and direction.dot(-global_basis.z) <= min_dot:
			continue
		var height := Vector3.UP * 0.65
		var wall := PhysicsRayQueryParameters3D.create(global_position + height, victim.global_position + height, 1)
		if not get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
			continue
		targets[target_id] = true
		victim.receive_hit(direction, current_attack, self)
		if state != State.ACTIVE:
			break

func receive_hit(direction: Vector3, attack: Attack, attacker: SteelCombat = null) -> void:
	if attacker != null and attacker != self and team >= 0 and team == attacker.team and not friendly_fire:
		return
	if state == State.DEAD or (state == State.DODGING and remaining > rules.dodge_duration - rules.dodge_invulnerability):
		return
	var damage := attack.damage
	if attack.blockable and state == State.BLOCKING and (-direction).dot(-global_basis.z) >= rules.block_facing_dot:
		if attacker != null and parry_remaining > 0.0 and stamina >= rules.parry_cost:
			stamina -= rules.parry_cost
			parry_remaining = 0.0
			_notify(Feedback.PARRY)
			attacker._enter(State.STUNNED, rules.parry_stun)
			return
		stamina = maxf(0.0, stamina - attack.guard_damage)
		if stamina > 0.0:
			_notify(Feedback.GUARD)
			damage *= 1.0 - weapon.block_efficiency
		else:
			_notify(Feedback.HIT)
			_enter(State.STUNNED, rules.guard_break)
	else:
		_notify(Feedback.HIT)
		forced_velocity = direction * attack.knockback
		if attacker != null and not forced_velocity.is_zero_approx():
			last_push_source = attacker
			push_credit_remaining = FALL_CREDIT_TIME
		_enter(State.KNOCKBACK, rules.knockback_duration)
	health = maxf(0.0, health - damage)
	if health == 0.0:
		last_attacker = attacker
		_enter(State.DEAD, rules.respawn_delay)

func _notify(kind: Feedback) -> void:
	feedback = kind
	feedback_serial += 1

func _clear_combo() -> void:
	combo_next = 0
	combo_wait = 0.0
	combo_queued = false

func combo_prompt() -> int:
	if combo_next == 0 or combo_queued:
		return 0
	if (state == State.IDLE and combo_wait > 0.0) or (state == State.RECOVERY and remaining <= weapon.combo_buffer):
		return combo_next + 1
	return 0

func visual_state() -> Vector4:
	var clock := charge_time if state == State.CHARGING else remaining
	return Vector4(clock, weapon.attack_variant(current_attack), feedback_serial, feedback)

func fall() -> void:
	if state != State.DEAD:
		health = 0.0
		last_attacker = last_push_source if push_credit_remaining > 0.0 and is_instance_valid(last_push_source) else null
		_enter(State.DEAD, rules.respawn_delay)

func reset() -> void:
	health = rules.max_health
	stamina = rules.max_stamina
	dodge_wait = 0.0
	dodge_buffer = 0.0
	special_wait = 0.0
	parry_remaining = 0.0
	last_attacker = null
	last_push_source = null
	push_credit_remaining = 0.0
	current_attack = null
	quick_attack = null
	_clear_combo()
	targets.clear()
	_enter(State.IDLE)

func _enter(next: State, duration: float = 0.0) -> void:
	if next in [State.BLOCKING, State.DODGING, State.STUNNED, State.KNOCKBACK, State.DEAD]:
		_clear_combo()
		quick_attack = null
	state = next
	remaining = duration
