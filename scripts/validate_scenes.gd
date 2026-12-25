extends SceneTree

func _initialize() -> void:
	# Scene scripts reference autoloads, which are registered after initialization.
	_validate.call_deferred()

func _validate() -> void:
	var ok: bool = true
	var scenes: PackedStringArray = ResourceLoader.list_directory("res://scenes")
	var count: int = 0
	for file in scenes:
		if not file.ends_with(".tscn"):
			continue
		count += 1
		var path: String = "res://scenes/" + file
		var scene: PackedScene = load(path) as PackedScene
		if scene == null or not scene.can_instantiate():
			push_error("Failed to load scene: " + path)
			ok = false
			continue
		var instance: Node = scene.instantiate()
		if instance == null:
			push_error("Failed to instantiate scene: " + path)
			ok = false
			continue
		if not _valid_scripts(instance) or (file != "Shop.tscn" and instance.get_script() == null):
			push_error("Invalid scene script: " + path)
			ok = false
		instance.free()
	if count == 0:
		push_error("No scenes found")
		ok = false
	if ok:
		print("Scene validation OK (%d)" % count)
	quit(0 if ok else 1)

func _valid_scripts(node: Node) -> bool:
	var script: Script = node.get_script() as Script
	if script != null and not script.can_instantiate():
		return false
	for child in node.get_children():
		if not _valid_scripts(child):
			return false
	return true
