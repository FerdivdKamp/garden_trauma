extends Node3D

const LightningEffect = preload("res://scripts/lightning_effect.gd")
const MIN_IDLE_ARCS := 3

@onready var model: Node3D = $Model
@onready var muzzle: Node3D = model.find_child("muzzle", true, false)
@onready var dome: MeshInstance3D = model.find_child("glass_dome", true, false)
@onready var arcs: Node3D = $Arcs
@onready var idle_arcs := $Arcs/Idle.get_children()
@onready var discharge: LightningEffect = $Arcs/Discharge

var idle_arc_count := MIN_IDLE_ARCS
var sector_timer := 0.0
var sector_offset := 0.0


func _ready() -> void:
	set_process(false)


func set_arcs_enabled(enabled: bool) -> void:
	if arcs.visible == enabled:
		return
	arcs.visible = enabled
	set_process(enabled)
	if enabled:
		sector_timer = 0.0
		_process(0.0)
	else:
		idle_arc_count = MIN_IDLE_ARCS
		for arc in idle_arcs:
			(arc as LightningEffect).stop()
		discharge.stop()


func _process(delta: float) -> void:
	sector_timer -= delta
	if sector_timer <= 0.0:
		sector_timer = randf_range(0.25, 0.5)
		sector_offset = randf_range(0.0, TAU)
	_refresh_idle_arcs(delta)


func set_charge_progress(progress: float) -> void:
	var steps := idle_arcs.size() - MIN_IDLE_ARCS + 1
	var count := mini(MIN_IDLE_ARCS + floori(clampf(progress, 0.0, 1.0) * steps), idle_arcs.size())
	if count != idle_arc_count:
		idle_arc_count = count
		if arcs.visible:
			_refresh_idle_arcs(0.0)


func _refresh_idle_arcs(delta: float) -> void:
	# Reserve one place for the firing flash among the six visible arcs.
	var count := idle_arcs.size() - 1 if discharge.active else idle_arc_count
	for index in idle_arcs.size():
		var arc := idle_arcs[index] as LightningEffect
		if index >= count:
			if arc.active:
				arc.stop()
		elif not arc.active or arc.remaining <= delta:
			# Keep the strands spread around the glass and refresh them at different times.
			var angle := sector_offset + TAU * (float(index) + randf_range(-0.25, 0.25)) / float(count)
			var direction := Vector3(cos(angle), randf_range(0.1, 1.4), sin(angle))
			# The child ticks after this node, so include this frame in its lifetime.
			arc.lifetime = delta + randf_range(0.16, 0.32)
			arc.strike(muzzle.global_position, _dome_surface_toward(dome.global_position + direction))


func discharge_toward(target: Vector3) -> Vector3:
	var exit_point := _dome_surface_toward(target)
	discharge.strike(muzzle.global_position, exit_point)
	_refresh_idle_arcs(0.0)
	return exit_point


func _dome_surface_toward(target: Vector3) -> Vector3:
	# The glass is spherical. Measure it in mesh space, where the imported
	# parent scales and Blender-to-Godot axis conversion have no effect.
	var bounds := dome.get_aabb()
	var center := bounds.get_center()
	var radii := bounds.size * 0.5
	var direction := (dome.to_local(target) - center) / radii
	if direction.is_zero_approx():
		direction = Vector3.UP
	return dome.to_global(center + direction.normalized() * radii)
