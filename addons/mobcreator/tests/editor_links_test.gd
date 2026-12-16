extends SceneTree

# Verifies the MobCreator editor link bar is wired: every community, support,
# and source button opens its URL, and the Ko-fi logo is present. The test
# never emits `pressed`, so it cannot launch a browser.

const EDITOR_SCENE_PATH := "res://addons/mobcreator/ui/editor/editor.tscn"
const PASS_MARKER := "MOBCREATOR_EDITOR_LINKS_PASS"
const FAIL_MARKER := "MOBCREATOR_EDITOR_LINKS_FAIL"

const EXPECTED_LINKS := {
	"ReportBug": "https://github.com/akintekk/MobCreator/issues",
	"Contribute": "https://github.com/akintekk/MobCreator",
	"Discord": "https://discord.gg/rZ8RnCp7p",
	"yt_button": "https://www.youtube.com/@16bitsofwisdom/",
	"ig": "https://www.instagram.com/akintekk_/",
	"Kofi": "https://ko-fi.com/Y6D12C47Z8",
}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	var packed := load(EDITOR_SCENE_PATH) as PackedScene
	if packed == null:
		failures.append("MobCreator editor scene did not load")
		_finish(failures)
		return

	var base_control := EditorInterface.get_base_control()
	var editor_ui := packed.instantiate()
	base_control.add_child(editor_ui)
	await process_frame
	await process_frame

	var links := editor_ui.find_child("Links1", true, false)
	if links == null:
		failures.append("Links bar is missing")
		_finish(failures)
		return

	var script := links.get_script()
	var constants: Dictionary = script.get_script_constant_map() if script != null else {}
	var declared: Dictionary = constants.get("LINKS", {})
	for node_name: String in EXPECTED_LINKS:
		var button := editor_ui.find_child(node_name, true, false) as BaseButton
		if button == null:
			failures.append("%s button is missing" % node_name)
			continue
		if declared.get(node_name, "") != EXPECTED_LINKS[node_name]:
			failures.append("%s link is %s, expected %s" % [node_name, declared.get(node_name, "<missing>"), EXPECTED_LINKS[node_name]])
		if button.pressed.get_connections().is_empty():
			failures.append("%s button has no pressed handler" % node_name)
		if button is TextureButton and (button.button_down.get_connections().is_empty() or button.button_up.get_connections().is_empty()):
			failures.append("%s button has no pressed tint handlers" % node_name)

	var kofi := editor_ui.find_child("Kofi", true, false) as TextureButton
	if kofi == null or kofi.texture_normal == null:
		failures.append("Ko-fi button has no logo texture")
	else:
		var tint: Color = constants.get("PRESSED_TINT", Color.WHITE)
		kofi.button_down.emit()
		if kofi.self_modulate != tint:
			failures.append("Ko-fi button does not tint when pressed")
		kofi.button_up.emit()
		if kofi.self_modulate != Color.WHITE:
			failures.append("Ko-fi button stays tinted after release")

	editor_ui.queue_free()
	_finish(failures)


func _finish(failures: Array[String]) -> void:
	if failures.is_empty():
		print(PASS_MARKER)
	else:
		for failure in failures:
			print(FAIL_MARKER, ": ", failure)
	quit(0 if failures.is_empty() else 1)
