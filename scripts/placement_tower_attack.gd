extends Node

const PlacementEnemy = preload("res://scripts/placement_enemy.gd")
const TowerVisual = preload("res://scripts/tower_visual.gd")
const ShotEffects = preload("res://scripts/placement_shot_effects.gd")
const MAX_LIGHTNING_JUMPS := 2
const LIGHTNING_JUMP_RANGE := 3.0
const LIGHTNING_DAMAGE_PER_JUMP := 0.7

# Added to placed towers only; the tower demo keeps its own editable pawn test.
var definition: TowerDefinition

var enemies: Node3D
var effects: ShotEffects
var shot_clock := 0.0
var next_barrel := 0
var upgrade_level := 0
var locked_target: PlacementEnemy


func next_upgrade() -> Dictionary:
	if definition == null or upgrade_level >= definition.upgrades.size():
		return {}
	return definition.upgrades[upgrade_level]


func buy_next_upgrade(available_currency: int) -> int:
	var upgrade := next_upgrade()
	if upgrade.is_empty() or available_currency < int(upgrade.cost):
		return 0
	# This node owns a copy of the definition, so other placed towers stay unchanged.
	for key in upgrade.attack:
		var property_name: String = "attack_range" if key == "range" else key
		definition.set(property_name, upgrade.attack[key])
	upgrade_level += 1
	var tower := get_parent() as TowerVisual
	tower.set_ranges(definition.attack_range, definition.detection_range)
	if tower.tower_type == 0:
		tower.set_laser_upgrade_level(upgrade_level)
	return int(upgrade.cost)


func _process(delta: float) -> void:
	if enemies == null:
		return
	var tower := get_parent() as TowerVisual
	var target := _choose_target(tower)
	shot_clock += delta
	if target == null:
		if tower.tower_type == 2:
			shot_clock = 0.0
			tower.lightning_model.set_charge_progress(0.0)
		return
	var target_distance := tower.global_position.distance_to(target.global_position)
	var in_attack_range := TowerRules.can_attack(target_distance, definition.attack_range, definition.detection_range)
	if tower.tower_type == 2:
		if not in_attack_range:
			shot_clock = 0.0
		tower.lightning_model.set_charge_progress(shot_clock / definition.cooldown)
	var hit_position := target.get_aim_position()
	var aimed := _aim_at(tower, hit_position, target_distance, delta)
	if shot_clock < definition.cooldown or not aimed or not in_attack_range:
		return
	shot_clock = 0.0
	if tower.tower_type == 3:
		# The cooldown starts now; the tween launches after the bellows compress.
		tower.pump_and_launch(_launch_water_rocket.bind(weakref(target), definition.copy()))
		return
	if tower.tower_type == 2:
		_fire_lightning(tower, target)
	else:
		if effects != null:
			var muzzle_position := tower.get_muzzle_position(next_barrel)
			if tower.tower_type == 0:
				effects.fire_laser(muzzle_position, hit_position)
			elif tower.tower_type == 1:
				effects.fire_shell(muzzle_position, hit_position, definition.projectile_speed)
				next_barrel = 1 - next_barrel
		_deal_damage(target, definition.damage)
	tower.play_fire_sound()


func _aim_at(tower: TowerVisual, hit_position: Vector3, target_distance: float, delta: float) -> bool:
	if tower.tower_type == 2:
		return true
	var pivot := tower.get_yaw_pivot()
	var direction := hit_position - pivot.global_position
	var desired_yaw := TowerRules.target_yaw(direction)
	if tower.tower_type == 3:
		desired_yaw += tower.water_model.PLATE_YAW_OFFSET
	pivot.rotation.y = TowerRules.step_yaw(pivot.rotation.y, desired_yaw, deg_to_rad(definition.turn_speed), delta)
	var aimed := absf(angle_difference(pivot.rotation.y, desired_yaw)) < deg_to_rad(5.0)
	if tower.tower_type == 0:
		aimed = tower.aim_pitch_at(hit_position, definition.turn_speed, delta) and aimed
	elif tower.tower_type == 3:
		aimed = tower.water_model.aim_pitch(target_distance, definition.attack_range, definition.turn_speed, delta) and aimed
	return aimed


func _fire_lightning(tower: TowerVisual, first_target: PlacementEnemy) -> void:
	var start := tower.lightning_model.discharge_toward(first_target.get_aim_position())
	var target := first_target
	var previous_aim := Callable()
	var hit_enemies: Array[PlacementEnemy] = []
	var damage := definition.damage
	for hop in MAX_LIGHTNING_JUMPS + 1:
		var hit_position := target.get_aim_position()
		if effects != null:
			effects.fire_lightning(start, hit_position, previous_aim, target.get_aim_position, hop == 0)
		hit_enemies.append(target)
		_deal_damage(target, damage)
		if hop == MAX_LIGHTNING_JUMPS:
			break
		previous_aim = target.get_aim_position
		start = hit_position
		target = _nearest_lightning_target(target.global_position, hit_enemies)
		if target == null:
			break
		damage *= LIGHTNING_DAMAGE_PER_JUMP


func _nearest_lightning_target(origin: Vector3, hit_enemies: Array[PlacementEnemy]) -> PlacementEnemy:
	var nearest: PlacementEnemy
	var nearest_distance := LIGHTNING_JUMP_RANGE * LIGHTNING_JUMP_RANGE
	for child in enemies.get_children():
		var enemy := child as PlacementEnemy
		if not _eligible_target(enemy) or enemy in hit_enemies:
			continue
		# Each jump is measured from the previous unit, so a chain can reach
		# beyond the tower's initial attack range.
		var distance := origin.distance_squared_to(enemy.global_position)
		if distance <= nearest_distance and (nearest == null or distance < nearest_distance):
			nearest = enemy
			nearest_distance = distance
	return nearest


func _deal_damage(target: PlacementEnemy, damage: float) -> void:
	var multiplier := 1.0 - target.definition.armor_for(definition.damage_type)
	for tag in target.definition.tags:
		if definition.bonus_vs_tags.has(tag):
			multiplier *= float(definition.bonus_vs_tags[tag])
	target.take_damage(damage * multiplier)


func _choose_target(tower: TowerVisual) -> PlacementEnemy:
	# Detection can be wider than attack range. Only lock enemies we can fire at,
	# so a detected enemy outside firing range cannot block an attackable one.
	if is_instance_valid(locked_target) and _eligible_target(locked_target):
		var distance := tower.global_position.distance_to(locked_target.global_position)
		if TowerRules.can_attack(distance, definition.attack_range, definition.detection_range):
			return locked_target
	locked_target = null
	var best: PlacementEnemy
	var best_priority := -INF
	var best_can_attack := false
	for child in enemies.get_children():
		var enemy := child as PlacementEnemy
		if not _eligible_target(enemy):
			continue
		var distance := tower.global_position.distance_to(enemy.global_position)
		if not TowerRules.can_detect(distance, definition.detection_range):
			continue
		var can_attack := TowerRules.can_attack(distance, definition.attack_range, definition.detection_range)
		var priority_score := -distance
		if definition.priority == "first":
			priority_score = enemy.progress
		elif definition.priority == "last":
			priority_score = -enemy.progress
		if (can_attack and not best_can_attack) or (can_attack == best_can_attack and priority_score > best_priority):
			best = enemy
			best_priority = priority_score
			best_can_attack = can_attack
	if best_can_attack:
		locked_target = best
	return best


func _eligible_target(enemy: PlacementEnemy) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() \
		and enemy.get_parent() == enemies and enemy.health > 0.0 \
		and not enemy.reached_objective and _can_target(enemy)


func _launch_water_rocket(target_ref: WeakRef, shot_definition: TowerDefinition) -> void:
	var tower := get_parent() as TowerVisual
	if effects == null or not is_instance_valid(tower):
		return
	effects.fire_water_rocket(
		tower.get_muzzle_position(), target_ref.get_ref(), shot_definition,
		tower.water_model.launch_direction()
	)
	tower.play_fire_sound()


func _can_target(enemy: PlacementEnemy) -> bool:
	for target_tag in definition.targets:
		if target_tag in enemy.definition.tags:
			return true
	return false
