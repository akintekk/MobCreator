@tool
extends HBoxContainer

## Opens the MobCreator community, support, and source links from the editor bar.

const LINKS := {
	"ReportBug": "https://github.com/akintekk/MobCreator/issues",
	"Contribute": "https://github.com/akintekk/MobCreator",
	"Discord": "https://discord.gg/rZ8RnCp7p",
	"yt_button": "https://www.youtube.com/@16bitsofwisdom/",
	"ig": 'https://www.instagram.com/akintekk_/',
	"Kofi": "https://ko-fi.com/Y6D12C47Z8",
}

## Multiplied into the texture while a TextureButton is held down.
const PRESSED_TINT := Color(0.55, 0.55, 0.6)


func _ready() -> void:
	var search_root := get_parent() if get_parent() != null else self
	for node_name: String in LINKS:
		var button := search_root.find_child(node_name, true, false) as BaseButton
		if button == null:
			continue
		var open := OS.shell_open.bind(LINKS[node_name])
		if button.pressed.is_connected(open):
			continue
		button.pressed.connect(open)
		if button is TextureButton:
			button.button_down.connect(_tint_pressed.bind(button))
			button.button_up.connect(_untint.bind(button))


func _tint_pressed(button: TextureButton) -> void:
	button.self_modulate = PRESSED_TINT


func _untint(button: TextureButton) -> void:
	button.self_modulate = Color.WHITE
