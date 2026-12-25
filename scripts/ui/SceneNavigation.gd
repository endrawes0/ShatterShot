extends Object
class_name SceneNavigation

static func switch_to_scene(scene_instance: Node) -> void:
	for instance in all_scene_instances():
		if instance == null or not is_instance_valid(instance):
			continue
		set_scene_active(instance, instance == scene_instance)
	if scene_instance and is_instance_valid(scene_instance):
		App.get_tree().current_scene = scene_instance

static func set_scene_active(scene_instance: Node, active: bool) -> void:
	scene_instance.visible = active
	scene_instance.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED

static func show_menu_overlay() -> void:
	if App.menu_instance == null or not is_instance_valid(App.menu_instance):
		return
	App.menu_instance.visible = true
	App.menu_instance.process_mode = Node.PROCESS_MODE_INHERIT
	if App.run_instance and is_instance_valid(App.run_instance):
		App.run_instance.visible = false
		App.run_instance.process_mode = Node.PROCESS_MODE_DISABLED
	if App.get_tree() and App.get_tree().root:
		var root := App.get_tree().root
		root.move_child(App.menu_instance, root.get_child_count() - 1)

static func all_scene_instances() -> Array[Node]:
	return [App.menu_instance, App.run_instance, App.help_instance, App.settings_instance]
