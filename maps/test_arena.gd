extends Node3D

const TABLE = preload("res://assets/kaykit/dungeon/table_long.gltf.glb")
const CHAIR = preload("res://assets/kaykit/dungeon/chair.gltf.glb")
const BARREL = preload("res://assets/kaykit/dungeon/barrel_small.gltf.glb")
const MARKET = preload("res://assets/kaykit/medieval/building_market_red.gltf")

const SPAWNS: Array[Vector3] = [
	Vector3(-4, 0, 3), Vector3(4, 0, 3), Vector3(-4, 0, -3), Vector3(4, 0, -3),
	Vector3(-8, 0, 0), Vector3(8, 0, 0), Vector3(0, 0, 6), Vector3(0, 0, -6),
]

func _ready() -> void:
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("#222936")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("#c2cdeb")
	sky.environment.ambient_light_energy = 0.65
	add_child(sky)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)

	_box(Vector3(0, -0.25, 0), Vector3(22, 0.5, 18), Color("#9e8769"))
	for x in [-11.0, 11.0]:
		_box(Vector3(x, 0.4, 0), Vector3(0.5, 0.8, 18), Color("#525662"))
	for z in [-9.0, 9.0]:
		_box(Vector3(0, 0.4, z), Vector3(22, 0.8, 0.5), Color("#525662"))
	_prop(TABLE, Vector3(-6, 0, -5), Vector3(1.4, 0.7, 2.8), 0.7)
	_prop(TABLE, Vector3(6, 0, 5), Vector3(1.4, 0.7, 2.8), 0.7)
	_prop(CHAIR, Vector3(-7.3, 0, -5), Vector3(0.75, 1.18, 0.75))
	_prop(CHAIR, Vector3(7.3, 0, 5), Vector3(0.75, 1.18, 0.75))
	_prop(BARREL, Vector3(-6, 0, 5), Vector3(1, 1, 1))
	_prop(BARREL, Vector3(6, 0, -5), Vector3(1, 1, 1))
	_prop(MARKET, Vector3(-6, 0, -10.7), Vector3(3.6, 1.95, 2.6), 2.0)
	_prop(MARKET, Vector3(6, 0, -10.7), Vector3(3.6, 1.95, 2.6), 2.0)
	for x in range(-10, 11, 2):
		for z in range(-8, 9, 2):
			if (x + z) % 4 == 0:
				_tile(Vector3(x, 0.005, z))

func _prop(scene: PackedScene, at: Vector3, size: Vector3, model_scale: float = 1.0) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var model := scene.instantiate() as Node3D
	model.scale *= model_scale
	body.add_child(model)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.position.y = size.y * 0.5
	collider.shape = box
	body.add_child(collider)
	add_child(body)

func _tile(at: Vector3) -> void:
	var tile := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.95, 1.95)
	tile.mesh = plane
	tile.material_override = _material(Color("#967f64"))
	tile.position = at
	add_child(tile)

func _box(at: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(color)
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material
