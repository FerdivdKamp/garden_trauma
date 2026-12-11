extends Node3D

@onready var grid: LevelGrid = $LevelGrid
@onready var camera: Camera3D = $Camera
@onready var camera_offset: Vector3 = camera.position
@onready var level_picker: OptionButton = $Controls/Panel/Options/Level
@onready var route_toggle: CheckBox = $Controls/Panel/Options/ShowRoute
@onready var message: Label = $Controls/Error


func _ready() -> void:
	GrassMaterialConfig.apply_lighting($Sun, $WorldEnvironment, GrassMaterialConfig.load_settings())
	for index in LevelProgress.LEVELS.size():
		var level: Dictionary = LevelProgress.LEVELS[index]
		level_picker.add_item(level.title)
		if level.map == grid.level_file:
			level_picker.select(level_picker.item_count - 1)
	level_picker.item_selected.connect(_load_level)
	route_toggle.toggled.connect(func(enabled: bool) -> void: grid.show_route = enabled)
	_update_view()


func _load_level(index: int) -> void:
	var map_path: String = LevelProgress.LEVELS[index].map
	# Read the battle's map directly without selecting a campaign level.
	if grid.load_level(map_path):
		grid.level_file = map_path
	_update_view()


func _update_view() -> void:
	# The authored camera offset frames a 20×20 board. Scale it for other maps.
	camera.position = camera_offset * maxf(1.0, maxi(grid.width, grid.height) / 20.0)
	message.text = grid.error_message
	message.visible = not message.text.is_empty()
