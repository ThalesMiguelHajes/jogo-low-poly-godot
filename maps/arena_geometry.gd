extends Node3D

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

func _box(at: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = yaw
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
