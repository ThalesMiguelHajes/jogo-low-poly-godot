extends Node3D

enum State { INACTIVE, WARNING, ACTIVE }

var state := State.INACTIVE
var kind := 0
var ring: MeshInstance3D
var spikes: Node3D
var flame: MeshInstance3D
var disc_color: StandardMaterial3D

func _ready() -> void:
	ring = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.height = 0.035
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.radial_segments = 32
	ring.mesh = disc
	ring.position.y = 0.034
	disc_color = StandardMaterial3D.new()
	disc_color.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_color.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = disc_color
	add_child(ring)
	spikes = Node3D.new()
	add_child(spikes)
	for x in [-0.64, 0.0, 0.64]:
		for z in [-0.64, 0.0, 0.64]:
			var spike := _cone(0.17, 0.75, Color("#a5acb9"))
			spike.position = Vector3(x, 0.37, z)
			spikes.add_child(spike)
	flame = _cone(0.82, 1.45, Color("#fb621f"))
	flame.position.y = 0.72
	add_child(flame)
	update_visual(State.INACTIVE, 0, Vector3.ZERO)

func radius() -> float:
	return 1.55 if kind == 0 else 1.95

func update_visual(next: State, variant: int, at: Vector3) -> void:
	state = next
	kind = variant
	position = at
	visible = state != State.INACTIVE
	ring.scale = Vector3(radius(), 1.0, radius())
	disc_color.albedo_color = Color(1.0, 0.69, 0.12, 0.54) if state == State.WARNING else Color(0.95, 0.19, 0.1, 0.62)
	spikes.visible = state == State.ACTIVE and kind == 0
	flame.visible = state == State.ACTIVE and kind == 1

func _cone(width: float, height: float, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.0
	shape.bottom_radius = width
	shape.height = height
	shape.radial_segments = 7
	instance.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	instance.material_override = material
	return instance
