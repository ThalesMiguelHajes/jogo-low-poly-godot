class_name ArenaData
extends Resource

enum Layout { COURTYARD, TAVERN, CASTLE, VILLAGE, COLOSSEUM, FORGE }

@export var id: StringName
@export var display_name: String
@export var description: String
@export var scene: PackedScene
@export var image: Texture2D
@export var layout: Layout
@export var recommended_players := Vector2i(2, 8)
@export var compatible_modes := PackedInt32Array([0, 1, 2, 3, 4, 5])
@export var spawn_points := PackedVector3Array()
@export var prop_points := PackedVector3Array()
@export var hazard_zones := PackedVector3Array()
@export var hazard_kinds := PackedInt32Array([0, 1])
@export var chaos_intervals := PackedFloat32Array([24, 15, 10, 6])
@export var prop_limits := PackedInt32Array([4, 6, 7, 8])
@export var hazard_lever := Vector3.ZERO
@export var lever_enabled := false
@export var barrel_chain := false
@export var fall_height := -3.0
