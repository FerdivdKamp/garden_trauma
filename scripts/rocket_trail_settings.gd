@tool
class_name RocketTrailSettings
extends Resource

## Width at the rocket before the taper, in world units.
@export_range(0.01, 2.0, 0.01, "or_greater", "suffix:m") var width := 0.42:
	set(value):
		width = value
		emit_changed()

## Maximum distance behind the rocket, in world units.
@export_range(0.1, 12.0, 0.1, "or_greater", "suffix:m") var length := 3.85:
	set(value):
		length = value
		emit_changed()

## Left is the rocket end, right is the far end. Alpha controls fading.
@export var colours: Gradient:
	set(value):
		colours = value
		emit_changed()
