extends SceneTree

const PlacementEnemy = preload("res://scripts/placement_enemy.gd")
const PlacementTowerAttack = preload("res://scripts/placement_tower_attack.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := load("res://scenes/tower_placement.tscn") as PackedScene
	var demo := scene.instantiate()
	demo.debug_mode = true
	root.add_child(demo)
	demo.currency = 1000
	await process_frame
	var path := demo.path as Path3D
	var red := path.get_node("Enemy1") as PlacementEnemy
	_check(red != null and red.enemy_type == 0, "Scene starts with a wind-up robot")
	_check(red.robot.visible and not red.sphere.visible, "Robot uses the imported GLB")
	var robot_aim := red.robot.find_child("AimPoint", true, false) as Node3D
	_check(robot_aim != null and red.get_aim_position().is_equal_approx(robot_aim.global_position), "Robot uses its imported AimPoint")
	_check(red.robot.scale.is_equal_approx(Vector3.ONE * 3.0), "Robot model uses the scene's imported scale")
	red.progress = 1.0
	var path_forward := -red.global_transform.basis.z
	var eye_forward := red.robot.global_transform.basis * Vector3.LEFT
	_check(eye_forward.normalized().dot(path_forward.normalized()) > 0.99, "Robot eyes face along the path")
	var key := red.robot.find_child("Key_Pivot", true, false) as Node3D
	var antenna := red.robot.find_child("Antenna_pivot", true, false) as Node3D
	red.robot_animation.play(&"Walk")
	red.robot_animation.seek(0.0, true)
	var key_before := key.rotation.x
	red._process(0.25)
	_check(key.rotation.x > key_before and not is_zero_approx(antenna.rotation.z), "Robot key winds and antenna wobbles while moving")
	_check(red.leg_left.rotation.z > 0.0 and red.leg_right.rotation.z < 0.0 and red.arm_left.rotation.z < 0.0 and red.arm_right.rotation.z > 0.0, "Arms and legs swing around the side hinge in opposing pairs")
	_check(is_equal_approx(red.health, 50.0), "Robot starts at full health")
	red.movement_speed = 4.0
	red.progress = 0.0
	red._process(0.5)
	_check(is_equal_approx(red.progress, 2.0), "Path progress uses speed and delta")
	red.progress = path.curve.get_baked_length() - 0.5
	red._process(1.0)
	_check(is_equal_approx(red.progress, path.curve.get_baked_length()), "Enemy stops at route end")
	_check(red.reached_objective and red.objective_audio.playing, "Objective cue plays on arrival")

	demo.enemy_selector.select(1)
	var blue := demo.spawn_enemy() as PlacementEnemy
	_check(blue.enemy_type == 1 and blue.health == 75.0, "Selector spawns blue variant")
	_check(blue.sphere.visible and not blue.robot.visible, "Second enemy keeps its sphere visual")
	_check(blue.get_aim_position().is_equal_approx(blue.visual.global_position), "Placeholder retains visual-origin targeting")
	_check(blue.visual_scale > red.visual_scale, "Blue sphere uses its own scale setting")
	demo._set_enemy_value(5.0, "blue_speed")
	demo._set_enemy_value(1.6, "blue_scale")
	_check(is_equal_approx(blue.movement_speed, 5.0) and is_equal_approx(blue.visual.scale.x, 1.6), "Speed and visual scale update existing enemy")
	_check(is_equal_approx(red.movement_speed, 4.0), "Blue settings do not change red speed")
	var tank := demo.spawn_enemy(2) as PlacementEnemy
	var car := demo.spawn_enemy(3) as PlacementEnemy
	_check(tank.definition.id == "toy_tank" and tank.tank.visible and tank.health == 220.0, "Tank spawns through the battle scene")
	_check(car.definition.id == "formula_car" and car.formula_car.visible and car.health == 30.0, "Car spawns through the battle scene")
	var car_aim := car.formula_car.find_child("AimPoint", true, false) as Node3D
	_check(car_aim != null and car.get_aim_position().is_equal_approx(car_aim.global_position), "Car uses its imported AimPoint")
	car.visual.rotation.y = 0.8
	car.visual.scale = Vector3.ONE * 1.5
	_check(car_aim != null and car.get_aim_position().is_equal_approx(car_aim.global_position), "AimPoint follows the car's rotation and scale")
	tank.progress = path.curve.get_baked_length()
	car.progress = path.curve.get_baked_length()

	demo._select_tower(0)
	demo.place_tower(Vector3(-10, 0, -1))
	var tower := demo.placed_towers.get_child(0) as Node3D
	var attack := tower.get_node("Attack") as PlacementTowerAttack
	red.progress = 6.0
	# Reuse this enemy for the combat checks after testing its arrival state.
	red.reached_objective = false
	blue.progress = path.curve.get_baked_length()
	attack.definition.turn_speed = 360.0
	attack._process(1.0)
	_check(is_equal_approx(red.health, 40.0), "Tower damages nearest enemy in attack range")
	_check(demo.shot_effects.get_node_or_null("LaserBeam") != null, "Laser Tower draws a laser beam")
	var beam := demo.shot_effects.get_node_or_null("LaserBeam") as MeshInstance3D
	_check(beam != null and beam.mesh == demo.shot_effects.laser_template.mesh, "Laser reuses its preloaded mesh")
	_check(beam != null and beam.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "The live laser beam casts no shadow")
	var red_hit := demo.shot_effects.get_node_or_null("RedHit") as GPUParticles3D
	_check(red_hit != null and red_hit.process_material == demo.shot_effects.red_hit_template.process_material, "Laser reuses red hit particles")
	_check(red_hit != null and red_hit.global_position.is_equal_approx(red.get_aim_position()), "Laser impact appears at the robot's AimPoint")
	_check(is_equal_approx(blue.health, 75.0), "Out-of-range enemy takes no damage")
	_check(demo.enemy_health_label.text.contains("40 / 50 HP"), "Health display updates after damage")
	attack._process(0.2)
	_check(is_equal_approx(red.health, 40.0), "Shot interval limits attacks")
	# Changing typed definition data affects combat without reading JSON in the attack node.
	red.definition.armor["physical"] = 0.5
	attack.definition.bonus_vs_tags["ground"] = 2.0
	attack._process(0.8)
	_check(is_equal_approx(red.health, 30.0), "Armor and tag bonus modify damage")
	red.take_damage(100.0)
	_check(is_equal_approx(red.health, 0.0), "Health is clamped at zero")
	var stopped_at := red.progress
	red._process(1.0)
	_check(is_equal_approx(red.progress, stopped_at), "Defeated enemy stops moving")
	# The shell's mesh travels over time and is removed when its tween reaches the hit.
	demo.shot_effects.fire_shell(Vector3.ZERO, Vector3(1.0, 0.0, 0.0), 10.0)
	_check(demo.shot_effects.get_node_or_null("Shell") != null, "Shell is visible during flight")
	_check(demo.shot_effects.get_node_or_null("MuzzleSmoke") != null, "Shell creates muzzle smoke")
	var smoke := demo.shot_effects.get_node_or_null("MuzzleSmoke") as GPUParticles3D
	_check(smoke != null and smoke.process_material == demo.shot_effects.smoke_template.process_material, "Smoke reuses its particle material")
	await create_timer(0.25).timeout
	await process_frame
	_check(demo.shot_effects.get_node_or_null("Shell") == null, "Shell disappears on impact")

	demo.reset_enemies()
	_check(path.get_child_count() == 2, "Reset leaves one enemy and the path surface")
	var fresh_blue := path.get_child(1) as PlacementEnemy
	_check(fresh_blue.health == 75.0, "Reset restores selected enemy health")
	demo._select_tower(2)
	demo.place_tower(Vector3(-8.0, 0.0, -2.5))
	var lightning_attack := demo.placed_towers.get_child(1).get_node("Attack") as PlacementTowerAttack
	var lightning_tower := lightning_attack.get_parent() as Node3D
	var second := demo.spawn_enemy(1) as PlacementEnemy
	var third := demo.spawn_enemy(1) as PlacementEnemy
	var fourth := demo.spawn_enemy(1) as PlacementEnemy
	var distant := demo.spawn_enemy(1) as PlacementEnemy
	fresh_blue.global_position = lightning_tower.global_position + Vector3(5.5, 0, 0)
	second.global_position = lightning_tower.global_position + Vector3(7.5, 0, 0)
	third.global_position = lightning_tower.global_position + Vector3(10, 0, 0)
	fourth.global_position = lightning_tower.global_position + Vector3(12.5, 0, 0)
	distant.global_position = lightning_tower.global_position + Vector3(5.5, 0, 4)
	second.definition = DefinitionLoader.load_unit("res://data/units/blue_sphere.json")
	second.definition.armor["electric"] = 0.5
	var charge_step := lightning_attack.definition.cooldown / 4.0
	_check(lightning_tower.lightning_model.idle_arc_count == 3, "Lightning starts with three arcs")
	for expected_count in range(4, 7):
		lightning_attack._process(charge_step)
		_check(lightning_tower.lightning_model.idle_arc_count == expected_count, "Lightning adds arc %d during cooldown" % expected_count)
	_check(fresh_blue.health == 75.0, "Charging does not damage the target")
	lightning_attack._process(charge_step)
	_check(is_equal_approx(fresh_blue.health, 75.0 - 12.0), "Lightning deals full damage to the first target once")
	_check(is_equal_approx(second.health, 75.0 - 12.0 * 0.7 * 0.5), "Electric armor applies to chain damage")
	_check(is_equal_approx(third.health, 75.0 - 12.0 * 0.7 * 0.7), "Second jump falls off again and can reach beyond tower range")
	_check(fourth.health == 75.0 and distant.health == 75.0, "Jump count and distance limit the chain")
	var bolts: Array = demo.shot_effects.lightning_pool
	_check(bolts[0].active and bolts[1].active and bolts[2].active and not bolts[3].active, "Draws one bolt for each hit")
	_check(bolts[0].bolt_mesh.get_surface_count() == 2 and bolts[2].bolt_mesh.get_surface_count() == 2, "Primary and chain bolts both draw a halo")
	_check(bolts[0].impact_light.visible and not bolts[1].impact_light.visible and not bolts[2].impact_light.visible, "One impact flash lights the primary hit")
	var initial_energy: float = bolts[0].impact_light.light_energy
	bolts[0]._process(0.06)
	_check(bolts[0].impact_light.light_energy < initial_energy, "Impact light fades during the strike")
	bolts[0]._process(bolts[0].lifetime)
	_check(not bolts[0].impact_light.visible, "Impact light switches off when the pooled bolt finishes")
	_check(bolts[1].start_point.is_equal_approx(fresh_blue.get_aim_position()), "Chain starts from the previous unit")
	second.global_position += Vector3.RIGHT * 0.2
	bolts[1]._process(bolts[1].refresh_interval)
	_check(bolts[1].target_point.is_equal_approx(second.get_aim_position()), "Bolt follows the unit during its flash")
	if failures == 0:
		print("Placement combat tests passed")
	quit(1 if failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
