@tool
extends SceneTree

# Headless entry point for MobCreator's "Create Mob" button.
#
# Usage:
#   godot --headless --editor --path <project> \
#     --script res://addons/mobcreator/tools/create_mob_from_json.gd \
#     -- --spec=res://addons/mobcreator/tools/example_mob_spec.json
#
# The script instantiates the MobCreator editor panel, writes the JSON spec onto
# the panel widgets via apply_mob_spec(), then calls the same create_scene() the
# button calls. The accepted spec shape is example_mob_spec.json next to this
# file.

const EDITOR_SCENE_PATH := "res://addons/mobcreator/ui/editor/editor.tscn"
const PANEL_PATH := "."
const PASS_MARKER := "MOBCREATOR_CREATE_FROM_JSON_PASS"
const FAIL_MARKER := "MOBCREATOR_CREATE_FROM_JSON_FAIL"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var spec_path := _parse_spec_path(OS.get_cmdline_user_args())
	if spec_path.is_empty():
		_fail("No spec path supplied. Run with: -- --spec=res://path/to/mob_spec.json")
		return

	var spec_result := _load_spec(spec_path)
	if not spec_result.get("ok", false):
		_fail(spec_result.get("error", "Could not load spec."))
		return

	var packed := load(EDITOR_SCENE_PATH) as PackedScene
	if packed == null:
		_fail("MobCreator editor scene did not load: " + EDITOR_SCENE_PATH)
		return

	var base_control := EditorInterface.get_base_control()
	var editor_ui := packed.instantiate()
	base_control.add_child(editor_ui)
	await base_control.get_tree().process_frame
	await base_control.get_tree().process_frame

	var panel := editor_ui.get_node_or_null(PANEL_PATH)
	if panel == null:
		_fail("MobCreator controller panel is missing at " + PANEL_PATH)
		return

	var spec: Dictionary = spec_result["spec"]
	var apply_error: String = panel.apply_mob_spec(spec)
	if not apply_error.is_empty():
		_fail("Spec rejected: " + apply_error)
		return

	var create_error: String = panel.create_scene()
	if not create_error.is_empty():
		_fail("Create Mob failed: " + create_error)
		return

	var mob_name := str(spec.get("name", "")).strip_edges()
	print(PASS_MARKER + ": created res://mobs/%s/%s.tscn" % [mob_name, mob_name.to_snake_case()])
	base_control.get_tree().quit(0)


func _parse_spec_path(args: PackedStringArray) -> String:
	for arg in args:
		if arg.begins_with("--spec="):
			return arg.substr("--spec=".length())
	for arg in args:
		if not arg.begins_with("--"):
			return arg
	return ""


func _load_spec(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "Spec file not found: " + path}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Could not open spec file: " + path}
	var text := file.get_as_text()
	file.close()

	var json := JSON.new()
	var parse_error := json.parse(text)
	if parse_error != OK:
		return {
			"ok": false,
			"error": "Spec JSON is invalid at line %d: %s" % [json.get_error_line(), json.get_error_message()]
		}
	if not json.data is Dictionary:
		return {"ok": false, "error": "Spec JSON must be an object."}
	return {"ok": true, "spec": json.data}


func _fail(message: String) -> void:
	push_error(FAIL_MARKER + ": " + message)
	print(FAIL_MARKER + ": " + message)
	EditorInterface.get_base_control().get_tree().quit(1)
