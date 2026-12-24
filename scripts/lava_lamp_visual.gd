class_name LavaLampVisual
extends Node3D

const LavaLampWax = preload("res://scripts/lava_lamp_wax.gd")

@onready var visual_root: Node3D = $VisualRoot
@onready var base: Node3D = $VisualRoot/Base
@onready var chamber: Node3D = $VisualRoot/GlassChamber
@onready var lava: LavaLampWax = $VisualRoot/LavaContents
@onready var cap: Node3D = $VisualRoot/TopCap
@onready var muzzle: Marker3D = $VisualRoot/Muzzle

var pressure := 0.0
var firing_tween: Tween


func _ready() -> void:
	var housing := _material(Color("603b83"), 0.15, 0.62)
	var rim := _material(Color("eacb6d"), 0.7, 0.26)
	var glass := _material(Color(0.49, 0.77, 0.94, 0.16), 0.0, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic_specular = 0.85
	glass.rim_enabled = true
	glass.rim = 0.9
	_add_cylinder(base, "WideBase", 0.52, 0.88, 0.32, 0.18, housing)
	_add_cylinder(base, "GoldFoot", 0.7, 0.72, 0.08, 0.05, rim)
	_add_cylinder(chamber, "GlassShell", 0.37, 0.5, 1.75, 1.15, glass, true)
	_add_cylinder(chamber, "LowerRim", 0.53, 0.51, 0.09, 0.38, rim)
	_add_cylinder(cap, "UpperRim", 0.38, 0.5, 0.1, 2.04, rim)
	_add_cylinder(cap, "Cap", 0.23, 0.39, 0.37, 2.28, housing)
	_add_cylinder(cap, "Nozzle", 0.11, 0.15, 0.12, 2.49, rim)


func _apply_pressure(value: float) -> void:
	pressure = value
	cap.position.y = pressure * 0.16
	lava.set_emission_boost(pressure * 2.3)


func fire() -> void:
	if firing_tween != null:
		firing_tween.kill()
	firing_tween = create_tween()
	firing_tween.tween_method(_apply_pressure, pressure, 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	firing_tween.tween_method(_apply_pressure, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func set_preview(valid: bool, preview: bool) -> void:
	for part in visual_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_part := part as MeshInstance3D
		mesh_part.transparency = 0.35 if preview else 0.0
		if preview and not valid:
			var warning := StandardMaterial3D.new()
			warning.albedo_color = Color(1.0, 0.18, 0.15, 0.65)
			warning.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mesh_part.material_overlay = warning
		else:
			mesh_part.material_overlay = null


func _add_cylinder(parent: Node3D, part_name: String, top: float, bottom: float, height: float, y: float, material: Material, open_ended := false) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 0
	mesh.cap_top = not open_ended
	mesh.cap_bottom = not open_ended
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	part.position.y = y
	if open_ended:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func _material(color: Color, metal: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = roughness
	return material
