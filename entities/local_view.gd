extends Camera3D

@export_range(50.0, 65.0) var pitch_degrees: float = 58.0
@export var distance: float = 15.0

var target: CharacterBody3D

func follow(body: CharacterBody3D) -> void:
	target = body
	projection = PROJECTION_ORTHOGONAL
	size = 14.0
	rotation_degrees = Vector3(-pitch_degrees, 0, 0)
	position = _destination()
	make_current()

func _process(delta: float) -> void:
	if is_instance_valid(target):
		position = position.lerp(_destination(), 1.0 - exp(-9.0 * delta))

func movement() -> Vector2:
	var keys := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var right := global_basis.x
	var forward := global_basis.z
	var ground := Vector2(right.x, right.z).normalized() * keys.x
	ground += Vector2(forward.x, forward.z).normalized() * keys.y
	return ground.limit_length()

func aim_yaw(previous: float) -> float:
	return aim_at(get_viewport().get_mouse_position(), previous)

func aim_at(cursor: Vector2, previous: float) -> float:
	var origin := project_ray_origin(cursor)
	var ray := project_ray_normal(cursor)
	var hit: Variant = Plane(Vector3.UP, target.global_position.y).intersects_ray(origin, ray)
	if hit == null:
		return previous
	var offset: Vector3 = hit - target.global_position
	var ground := Vector2(offset.x, offset.z)
	if ground.length_squared() < 0.0025:
		return previous
	return atan2(-ground.x, -ground.y)

func _destination() -> Vector3:
	return target.global_position + Vector3.UP * 0.65 + basis.z * distance
