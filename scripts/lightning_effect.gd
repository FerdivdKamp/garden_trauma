extends Node3D

const BOLT_SHADER := preload("res://shaders/lightning_bolt.gdshader")

# One visual bolt between two world positions. Damage and targeting live in combat.
@export_range(2, 32, 1) var segment_count := 9
@export_range(0.01, 0.3, 0.01) var width := 0.14
@export_range(0.0, 1.0, 0.01) var jitter := 0.35
@export var color := Color("24b9ff")
@export var core_color := Color("e5faff")
@export_range(0.0, 8.0, 0.1) var core_emission := 0.6
@export_range(0.03, 1.0, 0.01) var lifetime := 0.18
@export_range(0.01, 0.2, 0.01) var refresh_interval := 0.035
@export_range(0.0, 2.0, 0.01) var halo_width := 0.0
@export var halo_material: ShaderMaterial

@onready var impact_light := get_node_or_null("ImpactLight") as OmniLight3D

var impact_energy := 0.0
var active := false
var start_point := Vector3.ZERO
var target_point := Vector3.ZERO
var remaining := 0.0
var refresh_clock := 0.0
var rng := RandomNumberGenerator.new()
var bolt_mesh: ImmediateMesh
var bolt_material: ShaderMaterial
var _start_aim: Callable
var _target_aim: Callable


func _ready() -> void:
	rng.randomize()
	bolt_mesh = ImmediateMesh.new()
	bolt_material = ShaderMaterial.new()
	bolt_material.shader = BOLT_SHADER
	_update_material()
	var visual := MeshInstance3D.new()
	visual.name = "BoltMesh"
	visual.mesh = bolt_mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	# A hidden starter surface lets Godot see the triangle/material combination
	# when the scene starts, before a strike is requested.
	_draw_ribbons([Vector3.ZERO, Vector3.UP * 0.01], width, bolt_material)
	if halo_material != null:
		_draw_ribbons([Vector3.ZERO, Vector3.UP * 0.01], halo_width, halo_material)
	if impact_light != null:
		impact_energy = impact_light.light_energy
	visible = false
	set_process(false)


func strike(start: Vector3, target: Vector3, start_aim := Callable(), target_aim := Callable(), flash := true) -> void:
	if start.distance_squared_to(target) < 0.0001:
		return
	start_point = start
	target_point = target
	_start_aim = start_aim
	_target_aim = target_aim
	remaining = lifetime
	refresh_clock = 0.0
	active = true
	_update_material()
	_redraw()
	visible = true
	if impact_light != null:
		impact_light.visible = flash
		_update_impact_light()
	set_process(true)


func stop() -> void:
	active = false
	visible = false
	if impact_light != null:
		impact_light.hide()
	set_process(false)


func _process(delta: float) -> void:
	remaining -= delta
	if remaining <= 0.0:
		stop()
		return
	refresh_clock += delta
	if refresh_clock >= refresh_interval:
		refresh_clock = fmod(refresh_clock, refresh_interval)
		# A freed unit invalidates its callable. Keep the last known point.
		if _start_aim.is_valid():
			start_point = _start_aim.call()
		if _target_aim.is_valid():
			target_point = _target_aim.call()
		_redraw()
	_update_impact_light()


func _update_impact_light() -> void:
	if impact_light == null or not impact_light.visible:
		return
	# Place the light on the incoming side of the hit so it illuminates the unit's surface.
	impact_light.global_position = target_point + target_point.direction_to(start_point) * 0.65 + Vector3.UP * 0.2
	var fade := remaining / lifetime
	impact_light.light_energy = impact_energy * fade * fade


func _redraw() -> void:
	bolt_mesh.clear_surfaces()
	if start_point.distance_squared_to(target_point) < 0.0001:
		return
	var from := to_local(start_point)
	var to := to_local(target_point)
	var axis := (to - from).normalized()
	var side := axis.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = axis.cross(Vector3.RIGHT).normalized()
	var other_side := axis.cross(side).normalized()
	var points: Array[Vector3] = []
	for index in range(segment_count + 1):
		var fraction := float(index) / float(segment_count)
		var point := from.lerp(to, fraction)
		if index > 0 and index < segment_count:
			# Taper jitter near the ends so the bolt stays attached to both points.
			var taper := sin(PI * fraction)
			point += side * rng.randf_range(-jitter, jitter) * taper
			point += other_side * rng.randf_range(-jitter, jitter) * taper
		points.append(point)
	_draw_ribbons(points, width, bolt_material)
	if halo_material != null:
		_draw_ribbons(points, halo_width, halo_material)


func _draw_ribbons(points: Array[Vector3], ribbon_width: float, material: ShaderMaterial) -> void:
	var last := points.size() - 1
	var axis := points[0].direction_to(points[last])
	var reference := axis.cross(Vector3.UP)
	if reference.length_squared() < 0.01:
		reference = axis.cross(Vector3.RIGHT)
	var sides := PackedVector3Array()
	var crossed_sides := PackedVector3Array()
	for index in points.size():
		# Neighboring segments share these offsets, so the wide halo stays
		# connected at a bend instead of showing the ends of individual quads.
		var before := points[maxi(index - 1, 0)]
		var after := points[mini(index + 1, last)]
		var tangent := before.direction_to(after)
		var side := tangent.cross(reference).normalized()
		sides.append(side * ribbon_width * 0.5)
		crossed_sides.append(tangent.cross(side) * ribbon_width * 0.5)
	bolt_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for index in last:
		var next := index + 1
		_add_quad(points[index], points[next], sides[index], sides[next])
		_add_quad(points[index], points[next], crossed_sides[index], crossed_sides[next])
	bolt_mesh.surface_end()


func _update_material() -> void:
	bolt_material.set_shader_parameter("edge_color", color)
	bolt_material.set_shader_parameter("core_color", core_color)
	bolt_material.set_shader_parameter("core_emission", core_emission)


func _add_quad(from: Vector3, to: Vector3, start_side: Vector3, end_side: Vector3) -> void:
	bolt_mesh.surface_set_uv(Vector2(0, 0))
	bolt_mesh.surface_add_vertex(from - start_side)
	bolt_mesh.surface_set_uv(Vector2(0, 1))
	bolt_mesh.surface_add_vertex(to - end_side)
	bolt_mesh.surface_set_uv(Vector2(1, 1))
	bolt_mesh.surface_add_vertex(to + end_side)
	bolt_mesh.surface_set_uv(Vector2(0, 0))
	bolt_mesh.surface_add_vertex(from - start_side)
	bolt_mesh.surface_set_uv(Vector2(1, 1))
	bolt_mesh.surface_add_vertex(to + end_side)
	bolt_mesh.surface_set_uv(Vector2(1, 0))
	bolt_mesh.surface_add_vertex(from + start_side)
