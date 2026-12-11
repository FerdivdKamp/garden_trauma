class_name MaskedGardenLayout
extends Resource

@export var size := Vector2i(20, 20)
@export var seed := 42017
@export var route: Curve3D
# Rectangles use placement-cell coordinates, with their end excluded.
@export var rock_beds: Array[Rect2i] = []
