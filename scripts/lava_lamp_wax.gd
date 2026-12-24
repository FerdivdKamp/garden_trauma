extends Node3D

@export_range(0.1, 2.0) var motion_speed := 0.55

@onready var travelling_blob: MeshInstance3D = $TravellingBlob
@onready var upper_blob: MeshInstance3D = $UpperBlob
@onready var lower_blob: MeshInstance3D = $LowerBlob
# The three blobs share one material within each lamp. Each lamp has its own copy.
@onready var wax_material: StandardMaterial3D = travelling_blob.material_override
@onready var idle_emission_energy := wax_material.emission_energy_multiplier

var elapsed := 0.0


func _ready() -> void:
	visibility_changed.connect(_update_processing)
	_update_processing()
	_update_wax()


func _process(delta: float) -> void:
	elapsed += delta * motion_speed
	_update_wax()


func _update_processing() -> void:
	set_process(is_visible_in_tree())


func set_emission_boost(boost: float) -> void:
	wax_material.emission_energy_multiplier = idle_emission_energy + boost


func _update_wax() -> void:
	var travel := sin(elapsed)
	travelling_blob.position = Vector3(0.24 * cos(elapsed), 0.96 * travel, 0.08 * sin(elapsed * 2.0))
	# Stretch on the way in, then round out when the spheres overlap.
	var stretch := 0.30 * sin(PI * absf(travel))
	travelling_blob.scale = Vector3(1.04 - stretch * 0.45, 1.04 + stretch, 1.04 - stretch * 0.45)

	# The end blobs swell and slide inward horizontally as the travelling blob arrives.
	_update_end_blob(upper_blob, 1.0, smoothstep(0.25, 1.0, travel), 0.78)
	_update_end_blob(lower_blob, -1.0, smoothstep(0.25, 1.0, -travel), 0.70)


func _update_end_blob(blob: MeshInstance3D, side: float, contact: float, base_scale: float) -> void:
	blob.position = Vector3(side * (0.27 - 0.13 * contact), side * (1.01 + 0.18 * contact), 0.0)
	blob.scale = base_scale * Vector3(1.0 + 0.16 * contact, 1.0 + 0.24 * contact, 1.0 + 0.16 * contact)
