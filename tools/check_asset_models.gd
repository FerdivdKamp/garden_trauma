extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() < 2 or arguments[0] not in ["staged", "imported"]:
		push_error("Expected staged or imported followed by at least one GLB path.")
		quit(1)
		return

	var failed := false
	for index in range(1, arguments.size()):
		var path := arguments[index]
		var model := _load_staged(path) if arguments[0] == "staged" else _load_imported(path)
		if model == null or not _has_mesh(model):
			push_error("No usable MeshInstance3D loaded from " + path)
			failed = true
		else:
			print("Loaded model " + path)
		if model != null:
			model.free()
	quit(1 if failed else 0)


func _load_staged(path: String) -> Node:
	# Staging is inside Godot's ignored cache, so parse directly without an editor import.
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return null
	return document.generate_scene(state)


func _load_imported(path: String) -> Node:
	var model := ResourceLoader.load(path, "PackedScene") as PackedScene
	return model.instantiate() if model != null else null


func _has_mesh(node: Node) -> bool:
	if node is MeshInstance3D and node.mesh != null and node.mesh.get_surface_count() > 0:
		return true
	for child in node.get_children():
		if _has_mesh(child):
			return true
	return false
