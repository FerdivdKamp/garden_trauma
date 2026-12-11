extends LevelGrid

const GROUND_SHADER := preload("res://shaders/procedural_noise_color_ramp.gdshader")
const GRASS_NOISE := preload("res://assets/textures/environment/garden/grass_color_noise.png")
const MASK_PIXELS_PER_METER := 13
const PATH_RADIUS := 1.0
const EDGE_BLEND := 0.1

var route_curve: Curve3D
var sand_mask: Image
var rock_beds: Array[Rect2i] = []
var path_targets: Dictionary[Vector2i, Vector3] = {}


func load_level(path: String) -> bool:
	if path.ends_with(".json"):
		var previous_curve := route_curve
		var previous_mask := sand_mask
		route_curve = null
		sand_mask = null
		if super.load_level(path):
			rock_beds = []
			path_targets.clear()
			return true
		route_curve = previous_curve
		sand_mask = previous_mask
		return false
	var layout := load(path) as MaskedGardenLayout
	if layout == null or layout.route == null or layout.route.point_count < 2 or layout.size.x < 1 or layout.size.y < 1:
		return _fail("%s: expected a masked layout with positive dimensions and a route" % path)
	width = layout.size.x
	height = layout.size.y
	level_name = path.get_file().get_basename()
	level_seed = layout.seed
	visual_seeds.clear()
	tiles.clear()
	route_curve = layout.route
	rock_beds = layout.rock_beds
	spawn = world_to_grid(route_curve.get_point_position(0))
	objective = world_to_grid(route_curve.get_point_position(route_curve.point_count - 1))
	sand_mask = _rasterize_sand_mask(route_curve.tessellate())
	_cache_path_targets()
	error_message = ""
	_rebuild_visuals()
	return true


func make_route_curve() -> Curve3D:
	return route_curve if route_curve != null else super.make_route_curve()


func terrain_at(cell: Vector2i) -> String:
	if sand_mask == null:
		return super.terrain_at(cell)
	if not contains_cell(cell):
		return ""
	for bed in rock_beds:
		if bed.has_point(cell):
			return "blocked"
	# The straight gumball lanes use the same sand mask the shader displays.
	var center := _mask_position(grid_to_world(cell))
	return "path_sand" if sand_mask.get_pixelv(Vector2i(center)).r >= 0.5 else "grass"


func is_buildable(cell: Vector2i, footprint_radius := 0.0) -> bool:
	if not super.is_buildable(cell, footprint_radius):
		return false
	if route_curve == null:
		return true
	var center := grid_to_world(cell)
	return center.distance_to(route_curve.get_closest_point(center)) >= PATH_RADIUS + footprint_radius


func is_walkable(cell: Vector2i) -> bool:
	return path_targets.has(cell) if route_curve != null else super.is_walkable(cell)


func path_target_position(cell: Vector2i) -> Vector3:
	return path_targets.get(cell, grid_to_world(cell))


func _cache_path_targets() -> void:
	route.clear()
	path_targets.clear()
	var spacing := 0.1
	var length := route_curve.get_baked_length()
	# A curved path can cross a cell without reaching its center. Lava still
	# uses that cell as its reservation key and lands on the route inside it.
	for index in ceili(length / spacing) + 1:
		var point := route_curve.sample_baked(minf(index * spacing, length))
		var cell := world_to_grid(point)
		if not contains_cell(cell):
			continue
		var center := grid_to_world(cell)
		if not path_targets.has(cell):
			route.append(cell)
			path_targets[cell] = point
		elif point.distance_squared_to(center) < path_targets[cell].distance_squared_to(center):
			path_targets[cell] = point


func _mask_position(point: Vector3) -> Vector2:
	var half_size := Vector2(width, height) * TILE_SIZE * 0.5
	return (Vector2(point.x, point.z) + half_size) * MASK_PIXELS_PER_METER


func _rasterize_sand_mask(points: PackedVector3Array) -> Image:
	var size := Vector2i(Vector2(width, height) * TILE_SIZE * MASK_PIXELS_PER_METER)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
	var radius := PATH_RADIUS * MASK_PIXELS_PER_METER
	var feather := EDGE_BLEND * MASK_PIXELS_PER_METER
	for index in range(points.size() - 1):
		var start := _mask_position(points[index])
		var end := _mask_position(points[index + 1])
		var padding := Vector2.ONE * (radius + feather)
		var lower := Vector2i((start.min(end) - padding).floor()).max(Vector2i.ZERO)
		var upper := Vector2i((start.max(end) + padding).ceil()).min(size)
		# Each segment paints a rounded stroke. Max combines overlaps at the bends.
		for z in range(lower.y, upper.y):
			for x in range(lower.x, upper.x):
				var sample := Vector2(x + 0.5, z + 0.5)
				var closest := Geometry2D.get_closest_point_to_segment(sample, start, end)
				var coverage := 1.0 - smoothstep(radius - feather, radius + feather, sample.distance_to(closest))
				if coverage > image.get_pixel(x, z).r:
					image.set_pixel(x, z, Color(coverage, 0.0, 0.0))
	return image


func _build_ground() -> void:
	if sand_mask == null:
		super._build_ground()
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, height) * TILE_SIZE
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("use_world_space", true)
	material.set_shader_parameter("grass_world_variation", true)
	material.set_shader_parameter("grass_color_noise", GRASS_NOISE)
	material.set_shader_parameter("grass_detail_scale", 8.0)
	material.set_shader_parameter("grass_detail_strength", 0.12)
	material.set_shader_parameter("use_sand_mask", true)
	material.set_shader_parameter("sand_mask", ImageTexture.create_from_image(sand_mask))
	material.set_shader_parameter("sand_mask_world_size", plane.size)
	var ground := MeshInstance3D.new()
	ground.name = "MaskedGround"
	ground.mesh = plane
	# GrassPalette updates per-surface overrides along with the border grass.
	ground.set_surface_override_material(0, material)
	add_child(ground)
	_build_rock_beds()


func _build_rock_beds() -> void:
	if rock_beds.is_empty():
		return
	var source := LevelBorderRocks.ROCK_MODEL.instantiate()
	var stone := source.find_child("Icosphere_baked", true, false) as MeshInstance3D
	var mesh := stone.mesh
	source.free()
	var bounds := mesh.get_aabb()
	for bed in rock_beds:
		var rock := MeshInstance3D.new()
		rock.name = "RockBed"
		rock.mesh = mesh
		# Fit the baked stone inside the reserved cells and sink its base slightly.
		rock.scale = Vector3(bed.size.x * TILE_SIZE - 0.2, 1.15, bed.size.y * TILE_SIZE - 0.2) / bounds.size
		var center := (grid_to_world(bed.position) + grid_to_world(bed.end - Vector2i.ONE)) * 0.5
		var mesh_center := bounds.get_center() * rock.scale
		rock.position = center - Vector3(mesh_center.x, bounds.position.y * rock.scale.y + 0.08, mesh_center.z)
		add_child(rock, true)
