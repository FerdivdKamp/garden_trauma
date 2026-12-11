extends SceneTree

const GumballScene := preload("res://scenes/gumball_projectile.tscn")
const WARMUP_SECONDS := 3.0
const SAMPLE_SECONDS := 6.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The effects benchmark needs a graphical renderer.")
		quit(1)
		return
	seed(42017)
	var enemy_count := 20
	if "--stress" in OS.get_cmdline_user_args():
		enemy_count = 100
	var garden := (load("res://scenes/tower_placement.tscn") as PackedScene).instantiate()
	root.add_child(garden)
	current_scene = garden
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	# Spread enemies deterministically and keep them within the route throughout the sample.
	var targets: Array[Node3D] = []
	for index in enemy_count:
		var enemy: Node3D = garden.spawn_enemy(index % 2)
		enemy.progress = 3.0 + float(index) / enemy_count * 48.0
		enemy.movement_speed = 0.6
		enemy.health = 100000.0
		targets.append(enemy)
	garden.waves.set_process(false)
	garden.waves.state = WaveController.State.SPAWNING
	garden.waves.state_changed.emit()
	for index in 8:
		var cell: Vector2i = garden.grid.route[3 + index * 3]
		garden.lava_field.launch(garden.grid.grid_to_world(cell) + Vector3.UP * 2.0, cell, garden.tower_definitions["lava_lamp"])

	_fire_volley(garden, targets)
	var repeat := Timer.new()
	repeat.wait_time = 1.0
	garden.add_child(repeat)
	repeat.timeout.connect(func() -> void: _fire_volley(garden, targets))
	repeat.start()
	await create_timer(WARMUP_SECONDS).timeout
	var samples := PackedFloat64Array()
	var start := Time.get_ticks_usec()
	var previous := start
	while previous - start < SAMPLE_SECONDS * 1000000.0:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now - previous) / 1000.0)
		previous = now
	var frame := root.get_texture().get_image()
	frame.save_png("user://garden_effects_benchmark.png")
	samples.sort()
	print("enemies=%d puddles=%d frames=%d median_ms=%.2f p95_ms=%.2f" % [
		enemy_count, garden.lava_field.puddles.size(), samples.size(),
		samples[floori(samples.size() * 0.5)], samples[ceili(samples.size() * 0.95) - 1]
	])
	repeat.stop()
	garden.lava_field.clear_wave()
	await create_timer(0.5).timeout
	var cleaned_up: bool = garden.lava_field.get_child_count() == 0
	print("lava_cleanup=%s screenshot=%s" % [cleaned_up, ProjectSettings.globalize_path("user://garden_effects_benchmark.png")])
	quit(0 if cleaned_up else 1)


func _fire_volley(garden: Node, targets: Array[Node3D]) -> void:
	var variation := {"speed": 1.0, "height": 1.0, "frequency": 1.0, "phase": 0.0}
	for index in 3:
		var target := targets[floori(index * targets.size() * 0.25)]
		var start := target.global_position + Vector3(3.0, 1.0, 3.0)
		garden.shot_effects.fire_water_rocket(start, target, garden.tower_definitions["water_rocket"], Vector3.UP)
		var ball := GumballScene.instantiate()
		garden.shot_effects.add_child(ball)
		var lane_start: Vector3 = garden.grid.grid_to_world(Vector2i(7, 4))
		lane_start.z += index * 0.28
		ball.configure(lane_start, lane_start + Vector3.RIGHT * 12.0, garden.tower_definitions["gumball"], garden.path, Color("f7cf4e"), variation)
