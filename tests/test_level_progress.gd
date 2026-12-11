extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var progress: Variant = root.get_node("LevelProgress")
	progress.save_path = "res://tests/.level_progress_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(progress.save_path))
	progress.completed_ids.clear()
	progress.level_stars.clear()
	var legacy := ConfigFile.new()
	legacy.set_value("levels", "completed_ids", ["garden_test_01"])
	legacy.save(progress.save_path)
	progress.load_progress()
	_check(progress.stars_for("garden_test_01") == 1, "An older completion receives one star")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(progress.save_path))
	progress.load_progress()
	progress.complete_level("tower_test", 2)
	_check(progress.stars_for("tower_test") == 0, "Tower Test does not save campaign stars")
	progress.selected_level_id = "garden_test_01"
	_check(progress.is_unlocked("garden_test_01") and not progress.is_unlocked("garden_test_02"), "Only the first level starts unlocked")
	_check(not progress.select_level("garden_test_02"), "Locked level cannot be selected")

	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu.get_node("Center/Menu/Start").pressed.emit()
	_check(menu.get_node("Center/PlayerPanel").visible, "Start opens player selection")
	# Player creation and selection have their own isolated save test.
	change_scene_to_file("res://scenes/level_select.tscn")
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path == "res://scenes/level_select.tscn", "Start opens level selection")
	var selection := current_scene
	var level_buttons := selection.get_node("Center/Panel/Content/Levels")
	_check(not level_buttons.get_child(0).disabled and not level_buttons.get_child(1).disabled and level_buttons.get_child(2).disabled, "Test and first garden are available, while Garden 2 is locked")
	level_buttons.get_child(1).pressed.emit()
	await process_frame
	await process_frame
	var garden := current_scene
	_check(garden.level_id == "garden_test_01" and garden.grid.level_file == "res://levels/data/garden_01_mask.tres", "First level loads its masked map")
	_check(garden.waves.schedule_file == "res://levels/waves/garden_test_01.json", "First level loads its waves")
	var first_curve: Curve3D = garden.path.curve
	var escaped_enemy := Node.new()
	garden._on_enemy_objective_reached(escaped_enemy)
	escaped_enemy.free()
	garden._finish_battle("victory")
	_check(progress.is_completed("garden_test_01") and progress.is_unlocked("garden_test_02"), "Victory saves completion and unlocks level 2")
	_check(progress.stars_for("garden_test_01") == 1, "A victory after health loss earns one star")
	_check(garden.get_node("UI/ResultOverlay/Center/Panel/Actions/Title").text.contains("1 / 3"), "Victory displays the stars earned")
	progress.complete_level("garden_test_01", 2)
	progress.complete_level("garden_test_01", 1)
	_check(progress.stars_for("garden_test_01") == 2, "A better replay improves stars and a worse replay does not reduce them")
	_check(garden.result_action_button.text == "Next level", "Victory offers the next level")
	progress.completed_ids.clear()
	progress.load_progress()
	_check(progress.is_completed("garden_test_01") and progress.stars_for("garden_test_01") == 2, "Completion and best stars survive loading from disk")
	garden.result_action_button.pressed.emit()
	await process_frame
	await process_frame
	var second := current_scene
	_check(second.level_id == "garden_test_02" and second.grid.level_file == "res://levels/data/garden_02_mask.tres", "Next level loads its own masked map")
	_check(second.grid.error_message == "" and second.path.curve != first_curve, "Second map has a valid, distinct route")
	_check(second.grid.get_node_or_null("MaskedGround") != null and second.grid.get_node_or_null("Tile_0_0") == null, "Garden 2 renders continuous terrain")
	_check(not second.grid.is_buildable(Vector2i(9, 7)), "Garden 2 retains its interior rock bed")
	for cell: Vector2i in second.grid.route:
		var target: Vector3 = second.grid.path_target_position(cell)
		_check(second.grid.is_walkable(cell) and second.grid.world_to_grid(target) == cell, "A winding path cell has a valid lava target")
	_check(second.waves.schedule_file == "res://levels/waves/garden_test_02.json" and second.waves.waves.size() == 4, "Second level loads its own waves")
	second.objective_health = 1
	second.waves.start_next_wave()
	second.waves._process(0.0)
	var escaping: PathFollow3D = second.path.get_node("Enemy1")
	escaping.progress = second.path.curve.get_baked_length() - 0.5
	escaping._process(1.0)
	_check(second.battle_result == "defeat" and not progress.is_completed("garden_test_02"), "Losing Garden 2 does not save completion")
	_check(progress.stars_for("garden_test_02") == 0, "Defeat earns no stars")
	second.get_node("UI/ResultOverlay/Center/Panel/Actions/Restart").pressed.emit()
	await process_frame
	await process_frame
	second = current_scene
	_check(second.level_id == "garden_test_02" and second.battle_result == "" and second.objective_health == second.starting_objective_health, "Retry restarts Garden 2")
	for wave_index in second.waves.waves.size():
		_check(second.waves.start_next_wave(), "Garden 2 wave %d starts" % [wave_index + 1])
		second.waves._process(100.0)
		for child in second.path.get_children():
			if child.has_method("take_damage") and child.health > 0.0:
				child.take_damage(1000.0)
		if wave_index < second.waves.waves.size() - 1:
			second.waves._process(100.0)
	_check(second.battle_result == "victory" and progress.is_completed("garden_test_02"), "Clearing Garden 2 saves its completion")
	_check(progress.stars_for("garden_test_02") == 2, "A flawless victory earns two stars")
	_check(second.result_action_button.text == "Next level", "Garden 2 victory offers Garden 3")
	second._return_to_menu()
	await process_frame
	await process_frame
	change_scene_to_file("res://scenes/level_select.tscn")
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path == "res://scenes/level_select.tscn", "Menu returns to selection")
	level_buttons = current_scene.get_node("Center/Panel/Content/Levels")
	_check(level_buttons.get_child(1).text.contains("Completed") and level_buttons.get_child(2).text.contains("Completed"), "Selection shows completed levels")
	_check(level_buttons.get_child(1).text.contains("2 / 3 stars"), "Selection shows the best star result")
	progress.completed_ids.clear()
	progress.load_progress()
	_check(progress.is_completed("garden_test_01") and progress.is_completed("garden_test_02"), "Both completions survive a reload")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(progress.save_path))
	if failures == 0:
		print("Level progression tests passed")
	quit(1 if failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
