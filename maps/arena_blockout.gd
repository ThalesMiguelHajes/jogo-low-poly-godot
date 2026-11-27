extends "res://maps/arena_geometry.gd"

const TABLE = preload("res://assets/kaykit/dungeon/table_long.gltf.glb")
const MARKET = preload("res://assets/kaykit/medieval/building_market_red.gltf")

var definition: ArenaData

func _ready() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#232937") if definition.layout != ArenaData.Layout.FORGE else Color("#331923")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#ccd0dd")
	environment.environment.ambient_light_energy = 0.76
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, -34.0, 0.0)
	sun.light_color = Color("#ffd8b0")
	sun.shadow_enabled = true
	add_child(sun)
	match definition.layout:
		ArenaData.Layout.TAVERN: _tavern()
		ArenaData.Layout.CASTLE: _castle()
		ArenaData.Layout.VILLAGE: _village()
		ArenaData.Layout.COLOSSEUM: _colosseum()
		ArenaData.Layout.FORGE: _forge()

func _tavern() -> void:
	_rectangle(Color("#846147"), Color("#422e2a"))
	for row in range(-8, 9, 2):
		_slab(Vector3(0, 0.002, row), Vector3(21.5, 0.01, 0.9), Color("#956d4d"))
	_box(Vector3(-4, 0.55, -7.8), Vector3(10.5, 1.1, 0.95), Color("#42292a"))
	_box(Vector3(-4, 1.14, -7.8), Vector3(10.7, 0.16, 1.13), Color("#aa774a"))
	for x in [-3.15, 3.15]:
		_prop(TABLE, Vector3(x, 0, 0), Vector3(1.5, 0.75, 3.0), 0.75)
	for x in [-9.15, 9.15]:
		_box(Vector3(x, 0.32, 3.25), Vector3(0.6, 0.64, 3.0), Color("#6e4331"))
	for x in [-8.0, 0.0, 8.0]:
		_box(Vector3(x, 0.8, -8.6), Vector3(0.5, 1.6, 0.5), Color("#54373a"))

func _castle() -> void:
	_rectangle(Color("#878a83"), Color("#556372"))
	for x in [-6.0, 6.0]:
		_box(Vector3(x, 0.6, 0), Vector3(1.65, 1.2, 2.1), Color("#687582"))
	for x in [-8.7, 8.7]:
		_box(Vector3(x, 0.85, -7.65), Vector3(2.3, 1.7, 1.55), Color("#626f7a"))
	for x in range(-9, 10, 2):
		if abs(x) >= 3:
			_box(Vector3(x, 0.73, -8.75), Vector3(0.9, 0.55, 0.8), Color("#768391"))
	_box(Vector3(-2.0, 0.75, -7.9), Vector3(0.6, 1.5, 0.7), Color("#59454a"))
	_box(Vector3(2.0, 0.75, -7.9), Vector3(0.6, 1.5, 0.7), Color("#59454a"))
	_slab(Vector3(0, 0.01, -7.6), Vector3(3.75, 0.02, 2.7), Color("#a58468"))
	var lever := definition.hazard_lever
	_slab(lever + Vector3.UP * 0.12, Vector3(0.62, 0.24, 0.55), Color("#5c5550"))
	_slab(lever + Vector3.UP * 0.4, Vector3(0.13, 0.7, 0.13), Color("#ecd45b"), 0.0, 0.35)

func _village() -> void:
	_rectangle(Color("#8c7650"), Color("#606b47"))
	_slab(Vector3(0, 0.01, 0), Vector3(4.0, 0.01, 17.6), Color("#bda27c"))
	_slab(Vector3(0, 0.015, 0), Vector3(21.6, 0.01, 3.5), Color("#b09870"))
	for x in [-7.5, 7.5]:
		for z in [-6.95, 6.95]:
			_prop(MARKET, Vector3(x, 0, z), Vector3(3.2, 1.8, 2.55), 1.8)
	for x in [-5.9, 5.9]:
		_box(Vector3(x, 0.3, 4.9), Vector3(0.8, 0.6, 0.8), Color("#885b39"))
		_box(Vector3(x, 0.25, -4.9), Vector3(0.7, 0.5, 0.7), Color("#916e45"))

func _colosseum() -> void:
	_disc(Vector3(0, -0.27, 0), 10.4, 0.54, Color("#c09a66"), true)
	_disc(Vector3(0, 0.013, 0), 5.3, 0.025, Color("#cbad7b"), false)
	_disc(Vector3(0, 0.029, 0), 1.28, 0.025, Color("#b38759"), false)
	for index in range(20):
		var angle := TAU * float(index) / 20.0
		var outward := Vector3(sin(angle), 0, cos(angle))
		_box(outward * 9.95 + Vector3.UP * 0.39, Vector3(3.25, 0.78, 0.55), Color("#9a715b"), angle)
		_slab(outward * 10.55 + Vector3.UP * 0.51, Vector3(3.25, 1.02, 0.9), Color("#644c50"), angle)
		_slab(outward * 11.15 + Vector3.UP * 0.75, Vector3(3.5, 1.5, 0.8), Color("#7f5b55"), angle)

func _forge() -> void:
	_slab(Vector3(0, -1.35, 0), Vector3(27, 0.05, 22), Color("#b43b25"))
	for x in range(-12, 13, 2):
		_slab(Vector3(x, -1.31, 0), Vector3(0.3, 0.035, 21), Color("#f28b32"))
	for x in [-7.4, 7.4]:
		_box(Vector3(x, -0.38, 0), Vector3(5.7, 0.76, 7.8), Color("#544851"))
		_box(Vector3(x, 0.55, -3.65), Vector3(2.2, 1.1, 0.42), Color("#76615e"))
	_box(Vector3(0, -0.37, 0), Vector3(3.0, 0.74, 11.0), Color("#61525a"))
	for z in [-2.25, 2.25]:
		_box(Vector3(0, -0.15, z), Vector3(11.0, 0.30, 1.5), Color("#817173"))
	for z in [-4.3, 4.3]:
		_slab(Vector3(0, 0.022, z), Vector3(2.7, 0.03, 1.55), Color("#85716b"))

func _rectangle(floor_color: Color, wall_color: Color) -> void:
	_box(Vector3(0, -0.25, 0), Vector3(22, 0.5, 18), floor_color)
	for x in [-11.0, 11.0]:
		_box(Vector3(x, 0.4, 0), Vector3(0.5, 0.8, 18), wall_color)
	for z in [-9.0, 9.0]:
		_box(Vector3(0, 0.4, z), Vector3(22, 0.8, 0.5), wall_color)

func _slab(at: Vector3, size: Vector3, color: Color, yaw: float = 0.0, tilt: float = 0.0) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = _material(color)
	instance.position = at
	instance.rotation = Vector3(0.0, yaw, tilt)
	add_child(instance)

func _disc(at: Vector3, radius: float, height: float, color: Color, solid: bool) -> void:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 48
	instance.mesh = mesh
	instance.material_override = _material(color)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var collision := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		collision.shape = shape
		body.add_child(collision)
		body.add_child(instance)
		add_child(body)
	else:
		instance.position = at
		add_child(instance)
