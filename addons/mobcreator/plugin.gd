@tool

extends EditorPlugin

const MainPanel = preload("res://addons/mobcreator/ui/editor/editor.tscn")
var main_panel_instance

func _enter_tree() -> void:
	main_panel_instance = MainPanel.instantiate()
	# Add the main panel to the editor's main viewport.
	get_editor_interface().get_editor_main_screen().add_child(main_panel_instance)
	# Hide the main panel by default.
	_make_visible(false)

func _exit_tree() -> void:
	if main_panel_instance:
		main_panel_instance.queue_free()
#endregion

func _has_main_screen() -> bool:
	return true

#region			---------------			make visible	-----------------
func _make_visible(visible: bool) -> void:
	if main_panel_instance:
		main_panel_instance.visible = visible
#endregion

#region 	---------------		get plugin name		--------------
func _get_plugin_name() -> String:
	return "MobCreator"
#endregion

#region		--------------	 get plugin icon	 ------------
func _get_plugin_icon() -> Texture2D:
	# Replace with icon path
	return get_editor_interface().get_base_control().get_theme_icon("Object", "EditorIcons")
#endregion

#region	--------------	 	enable		--------------
func _enable_plugin() -> void:
	# Check for Beehave dependency
	var beehave_path = "res://addons/beehave/plugin.cfg"
	if not FileAccess.file_exists(beehave_path):
		push_warning("MobCreator: Beehave addon not found. Please install and enable Beehave from the Asset Library first.")
		print("MobCreator: Download Beehave from https://godotengine.org/asset-library/asset/1913")
	
	# Check for State Charts dependency
	var state_charts_path = "res://addons/godot_state_charts/plugin.cfg"
	if not FileAccess.file_exists(state_charts_path):
		push_warning("MobCreator: Godot State Charts addon not found. Please install and enable State Charts from the Asset Library first.")
		print("MobCreator: Download State Charts from https://godotengine.org/asset-library/asset/1349")
	
	# Add necessary autoloads
	add_autoload_singleton("PlayerInitializer", "res://addons/mobcreator/autoloads/player_initializer.gd")
	
	# Create mobs directory if it doesn't exist
	var dir = DirAccess.open("res://")
	if dir and not dir.dir_exists("mobs"):
		dir.make_dir("mobs")
		print("MobCreator: Created mobs/ output directory")
	
	# Show welcome message
	print("========================================")
	print("MobCreator v1.0.0 enabled successfully!")
	print("Quick Start:")
	print("1. Click the 'MobCreator' tab in the editor")
	print("2. Create your first mob and hit 'Create Mob'")
	print("3. See README.md for full documentation")
	print("========================================")
#endregion

#region     	disable		----------
func _disable_plugin() -> void:
	remove_autoload_singleton("PlayerInitializer")
#endregion