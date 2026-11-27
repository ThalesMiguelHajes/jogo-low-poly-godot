class_name AttackData
extends Resource

enum Motion { SWEEP, OVERHEAD, THRUST, SPIN, PUNCH }

@export var motion := Motion.SWEEP
@export var animation: StringName = &"2H_Melee_Attack_Slice"
@export_range(0.05, 0.95) var contact_pose := 0.31
@export_range(0.05, 0.98) var finish_pose := 0.64

@export var damage := 34.0
@export var reach := 1.75
@export var width := 1.65
@export var windup := 0.19
@export var active := 0.12
@export var recovery := 0.36
@export var stamina_cost := 18.0
@export var knockback := 7.0
@export var guard_damage := 24.0
@export var radial := false
@export_range(0.0, 359.0) var sweep_arc_degrees := 0.0
@export var advance_speed := 0.0
@export var blockable := true
