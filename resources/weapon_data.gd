class_name WeaponData
extends Resource

const Attack = preload("res://resources/attack_data.gd")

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
@export var special_name: String
@export var special_cooldown := 4.0
@export var movement_scale := 1.0
@export var block_efficiency := 0.8
@export var grip_size := Vector3(0.12, 0.12, 0.42)
@export var blade_size := Vector3(0.17, 0.2, 0.62)
@export var attack_sound: AudioStream
@export var attack_effect: PackedScene
