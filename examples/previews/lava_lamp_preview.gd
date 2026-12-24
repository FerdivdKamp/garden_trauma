extends Node3D

@onready var camera: Camera3D = $InspectionCamera
@onready var default_camera_size := camera.size
@onready var zoom_slider: HSlider = $Interface/ZoomPanel/Margin/ZoomControls/ZoomSlider
@onready var zoom_value: Label = $Interface/ZoomPanel/Margin/ZoomControls/ZoomValue


func _ready() -> void:
	_set_zoom(zoom_slider.value)


func _set_zoom(magnification: float) -> void:
	# Orthographic size is the visible height in world units. A smaller size zooms in.
	camera.size = default_camera_size / magnification
	zoom_value.text = "%.1fx" % magnification
