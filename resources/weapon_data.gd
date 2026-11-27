class_name WeaponData
extends Resource

const Attack = preload("res://resources/attack_data.gd")
const FIRST_COMBO_VARIANT := 3

@export var id: StringName
@export var display_name: String
@export var description: String
@export var model: PackedScene
@export var model_scale := Vector3(0.8, 0.8, 0.8)
@export var icon: Texture2D
@export var weapon_type: StringName
@export var normal: Attack
@export var charged: Attack
@export var special: Attack
@export var combo_followups: Array[Attack] = []
@export var combo_buffer := 0.16
@export var combo_window := 0.28
@export var special_name: String
@export var special_cooldown := 4.0
@export var movement_scale := 1.0
@export var block_efficiency := 0.8
@export var grip_size := Vector3(0.12, 0.12, 0.42)
@export var blade_size := Vector3(0.17, 0.2, 0.62)
@export var attack_sound: AudioStream
@export var attack_effect: PackedScene

func attack_variant(attack: Attack) -> int:
	if attack == null or attack == normal:
		return 0
	if attack == charged:
		return 1
	if attack == special:
		return 2
	var index := combo_followups.find(attack)
	return FIRST_COMBO_VARIANT + index if index >= 0 else 0

func attack_for_variant(variant: int) -> Attack:
	if variant == 1:
		return charged
	if variant == 2 and special != null:
		return special
	var index := variant - FIRST_COMBO_VARIANT
	if index >= 0 and index < combo_followups.size():
		return combo_followups[index]
	return normal
