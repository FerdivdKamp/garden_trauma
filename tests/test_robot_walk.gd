extends SceneTree

const EnemyScene := preload("res://scenes/placement_enemy.tscn")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var route := Path3D.new()
	route.curve = Curve3D.new()
	route.curve.add_point(Vector3.ZERO)
	route.curve.add_point(Vector3(0, 0, -20))
	root.add_child(route)
	var enemy := EnemyScene.instantiate()
	route.add_child(enemy)
	enemy.set_process(false)

	var player: AnimationPlayer = enemy.robot_animation
	var walk := player.get_animation(&"Walk")
	_check(walk != null and walk.loop_mode == Animation.LOOP_LINEAR, "Robot has a looping Walk clip")
	if walk == null:
		quit(1)
		return
	var animation_root := player.get_node(player.root_node)
	for index in walk.get_track_count():
		var target := String(walk.track_get_path(index)).get_slice(":", 0)
		_check(animation_root.has_node(target), "Walk track resolves to %s" % target)

	# Step the enemy once to inspect its animation and path movement without frame timing.
	enemy._process(0.19635)
	_check(enemy.progress > 0.0, "PathFollow moves the robot along the route")
	_check(is_equal_approx(enemy.leg_left.rotation_degrees.z, 20.0), "Walk animates the left leg")
	_check(is_equal_approx(enemy.leg_right.rotation_degrees.z, -20.0), "Walk animates the right leg in opposition")
	var key := enemy.robot.find_child("Key_Pivot", true, false) as Node3D
	_check(key != null and is_equal_approx(key.rotation_degrees.x, 45.0), "Walk turns the wind-up key")
	player.seek(walk.length - 0.01, true)
	enemy._process(0.02)
	_check(is_equal_approx(player.current_animation_position, 0.01), "Walk loops across its last keyframe")
	quit(1 if failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
