extends RefCounted

const Weapon = preload("res://resources/weapon_data.gd")
const UNARMED: Weapon = preload("res://resources/weapons/unarmed.tres")
const ALL: Array[Weapon] = [
	preload("res://resources/weapons/longsword.tres"),
	preload("res://resources/weapons/axe.tres"),
	preload("res://resources/weapons/spear.tres"),
]

static func find(id: StringName) -> Weapon:
	for weapon in ALL:
		if weapon.id == id:
			return weapon
	return ALL[0]
