extends RefCounted

const ALL: Array[ArenaData] = [
	preload("res://resources/arenas/courtyard.tres"),
	preload("res://resources/arenas/tavern.tres"),
	preload("res://resources/arenas/castle.tres"),
	preload("res://resources/arenas/village.tres"),
	preload("res://resources/arenas/colosseum.tres"),
	preload("res://resources/arenas/forge.tres"),
]

static func find(id: StringName) -> ArenaData:
	for arena in ALL:
		if arena.id == id:
			return arena
	return ALL[0]

static func for_mode(mode: int) -> ArenaData:
	for arena in ALL:
		if mode in arena.compatible_modes:
			return arena
	return ALL[0]
