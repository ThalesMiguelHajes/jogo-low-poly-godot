extends Node3D

const Attack = preload("res://resources/attack_data.gd")
const Combat = preload("res://components/combat.gd")
const SEGMENTS := 16
const IMPACT_DURATION := 0.23
const DODGE_TRAIL_LIFETIME := 0.22
const DODGE_SAMPLE_SPACING := 0.13
const DODGE_SAMPLE_LIMIT := 20

var trail := ImmediateMesh.new()
var sparks := ImmediateMesh.new()
var dodge_mesh := ImmediateMesh.new()
var trail_instance: MeshInstance3D
var spark_instance: MeshInstance3D
var dodge_instance: MeshInstance3D
var dodge_samples: Array[Vector4] = []
var dodge_clock := 0.0
var previous_dodge_position: Vector3
var impact_time := 0.0
var impact_color := Color.WHITE

func _ready() -> void:
	trail_instance = _instance(trail)
	spark_instance = _instance(sparks)
	dodge_instance = _instance(dodge_mesh)
	previous_dodge_position = global_position

func strike_trail(attack: Attack, progress: float, fade: float, variant: int) -> void:
	if fade <= 0.0 or progress <= 0.0:
		trail_instance.hide()
		return
	trail_instance.show()
	trail.clear_surfaces()
	var width := 0.25 if attack.motion == Attack.Motion.THRUST else 0.32
	var hue := Color("#f6ad42")
	if variant == 1:
		hue = Color("#ff733f")
	elif variant == 2:
		hue = Color("#81d7fc")
	var tail := maxf(0.0, progress - 0.58 - (1.0 - fade) * 0.18)
	trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in range(SEGMENTS + 1):
		var ratio := float(index) / float(SEGMENTS)
		var t := lerpf(tail, progress, ratio)
		var point := _path(attack, t)
		var thick := width * (0.2 + 0.8 * sin(ratio * PI * 0.85))
		var normal := Vector3(point.x, 0.0, point.z).normalized()
		if attack.motion in [Attack.Motion.THRUST, Attack.Motion.PUNCH]:
			normal = Vector3.RIGHT
		trail.surface_set_color(Color(hue.darkened(0.21), ratio * fade * 0.96))
		trail.surface_add_vertex(point + normal * thick * 0.45)
		trail.surface_set_color(Color(hue.lerp(Color.WHITE, 0.32), ratio * fade * 0.46))
		trail.surface_add_vertex(point - normal * thick)
	trail.surface_end()

func clear_trail() -> void:
	trail_instance.hide()

func update_dodge_trail(delta: float, dodging: bool) -> void:
	dodge_clock += delta
	var at := global_position
	var travel := at - previous_dodge_position
	if travel.length_squared() > 2.25:
		clear_dodge_trail()
	elif dodging and Vector2(travel.x, travel.z).length_squared() > 0.0001:
		if dodge_samples.is_empty():
			dodge_samples.append(Vector4(previous_dodge_position.x, previous_dodge_position.y, previous_dodge_position.z, dodge_clock))
		if at.distance_to(_dodge_point(dodge_samples.back())) >= DODGE_SAMPLE_SPACING:
			dodge_samples.append(Vector4(at.x, at.y, at.z, dodge_clock))
		if dodge_samples.size() > DODGE_SAMPLE_LIMIT:
			dodge_samples.pop_front()
	previous_dodge_position = at
	while not dodge_samples.is_empty() and dodge_clock - dodge_samples[0].w >= DODGE_TRAIL_LIFETIME:
		dodge_samples.pop_front()
	dodge_instance.visible = dodge_samples.size() >= 2
	if dodge_instance.visible:
		_draw_dodge_trail()

func clear_dodge_trail() -> void:
	dodge_samples.clear()
	previous_dodge_position = global_position
	dodge_instance.hide()

func _draw_dodge_trail() -> void:
	dodge_mesh.clear_surfaces()
	var last := dodge_samples.size() - 1
	for side: float in [-1.0, 1.0]:
		dodge_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for index in range(dodge_samples.size()):
			var sample := dodge_samples[index]
			var incoming := _dodge_point(dodge_samples[maxi(0, index - 1)])
			var outgoing := _dodge_point(dodge_samples[mini(last, index + 1)])
			var tangent := outgoing - incoming
			var normal := Vector3(-tangent.z, 0.0, tangent.x).normalized()
			var fade := 1.0 - (dodge_clock - sample.w) / DODGE_TRAIL_LIFETIME
			var strength := fade * lerpf(0.10, 1.0, float(index) / float(last))
			var center := _dodge_point(sample) + Vector3.UP * 0.16 + normal * side * 0.30
			var width := 0.18 * strength
			dodge_mesh.surface_set_color(Color(Color("#36a6cc"), strength * 0.80))
			dodge_mesh.surface_add_vertex(to_local(center + normal * side * width * 0.64))
			dodge_mesh.surface_set_color(Color(Color("#a8edff"), strength * 0.46))
			dodge_mesh.surface_add_vertex(to_local(center - normal * side * width))
		dodge_mesh.surface_end()

func _dodge_point(sample: Vector4) -> Vector3:
	return Vector3(sample.x, sample.y, sample.z)

func impact(kind: int) -> void:
	match kind:
		Combat.Feedback.HIT: impact_color = Color("#ffad6b")
		Combat.Feedback.GUARD: impact_color = Color("#b4d7ef")
		Combat.Feedback.PARRY: impact_color = Color("#fff0ae")
		_: return
	impact_time = IMPACT_DURATION

func _process(delta: float) -> void:
	impact_time = maxf(0.0, impact_time - delta)
	spark_instance.visible = impact_time > 0.0
	if impact_time <= 0.0:
		return
	sparks.clear_surfaces()
	sparks.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var fade := impact_time / IMPACT_DURATION
	for index in range(9):
		var angle := float(index) * TAU / 9.0
		var direction := Vector3(cos(angle), 0.16 + 0.04 * float(index % 3), sin(angle))
		var start := Vector3.UP * 0.93 + direction * (0.26 + (1.0 - fade) * 0.88)
		var side := Vector3(-direction.z, 0.0, direction.x) * (0.018 + fade * 0.024)
		sparks.surface_set_color(Color(impact_color, fade * 0.85))
		sparks.surface_add_vertex(start - side)
		sparks.surface_add_vertex(start + side)
		sparks.surface_set_color(Color(impact_color, 0.0))
		sparks.surface_add_vertex(start + direction * (0.19 + 0.28 * fade))
	sparks.surface_end()

func _path(attack: Attack, t: float) -> Vector3:
	match attack.motion:
		Attack.Motion.THRUST:
			return Vector3(lerpf(0.33, 0.04, t), lerpf(1.02, 0.83, t), -lerpf(0.52, attack.reach, t))
		Attack.Motion.PUNCH:
			return Vector3(lerpf(0.32, 0.18, t), 0.92, -lerpf(0.44, attack.reach, t))
		Attack.Motion.OVERHEAD:
			var angle := lerpf(-0.40, 0.54, t)
			var radius := lerpf(attack.reach * 0.57, attack.reach, t)
			return Vector3(sin(angle) * radius, lerpf(1.75, 0.47, t), -cos(angle) * radius)
		_:
			var radial := attack.motion == Attack.Motion.SPIN
			var half_arc := deg_to_rad(attack.sweep_arc_degrees * 0.5) if attack.sweep_arc_degrees > 0.0 else 1.18
			var yaw := lerpf(-PI, PI, t) if radial else lerpf(-half_arc, half_arc, t)
			var radius := attack.reach * (1.0 if radial else 0.90)
			return Vector3(sin(yaw) * radius, 0.90 + 0.19 * sin(PI * t), -cos(yaw) * radius)

func _instance(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	node.material_override = material
	node.hide()
	add_child(node)
	return node
