@tool
extends Trail3D

@export var settings: RocketTrailSettings:
	set(value):
		if settings != null and settings.changed.is_connected(_apply_settings):
			settings.changed.disconnect(_apply_settings)
		settings = value
		if is_node_ready():
			_bind_settings()


func _ready() -> void:
	_bind_settings()


func _bind_settings() -> void:
	if settings != null:
		settings.changed.connect(_apply_settings)
		_apply_settings()


func _apply_settings() -> void:
	width = settings.width
	max_length = settings.length
	color_gradient = settings.colours
