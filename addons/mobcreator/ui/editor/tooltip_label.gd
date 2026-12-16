@tool
extends Label

const WRAP_WIDTH := 420.0


func _make_custom_tooltip(for_text: String) -> Object:
	if for_text.is_empty():
		return null
	var rich := RichTextLabel.new()
	rich.fit_content = true
	rich.scroll_active = false
	rich.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rich.custom_minimum_size.x = WRAP_WIDTH
	rich.add_theme_font_size_override("normal_font_size", get_theme_font_size("font_size"))
	rich.add_theme_color_override("default_color", get_theme_color("font_color"))
	var paragraphs := for_text.split("\n\n", true, 1)
	rich.add_text(paragraphs[0])
	if paragraphs.size() > 1:
		rich.add_text("\n\n")
		rich.push_italics()
		rich.add_text(paragraphs[1])
		rich.pop()
	return rich
