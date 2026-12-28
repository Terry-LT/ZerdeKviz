extends RefCounted

const NAMES := ["Default", "Dark", "White"]
const STYLES := ["panel", "normal", "hover", "pressed", "hover_pressed", "disabled",
	"focus", "slider", "grabber_area", "grabber_area_highlight"]
const TEXT_COLORS := ["font_color", "font_hover_color", "font_pressed_color",
	"font_focus_color", "font_disabled_color", "font_outline_color", "font_shadow_color"]

var selected := "Default"

func foreground(original: Color) -> Color:
	if selected == "Default" or original.a == 0:
		return original
	var light := selected == "White"
	var result := Color("#172437") if light else Color("#edf2fa")
	match original.to_html(false):
		"72e4ce":
			result = Color("#006b60") if light else Color("#8deadd")
		"ff8074":
			result = Color("#a43442") if light else Color("#ffa0a6")
		"ffcc72":
			result = Color("#855200") if light else Color("#ffd48e")
		"7396a9":
			result = Color("#536680") if light else Color("#a3b5ce")
	return result

func surface(original: Color) -> Color:
	if selected == "Default" or original.a == 0:
		return original
	if original.a < 0.8:
		return Color("#22324e66") if selected == "White" else Color("#06091099")
	var light := selected == "White"
	var result := Color.WHITE if light else Color("#121720")
	match original.to_html(false):
		"375064":
			result = Color("#d4dee8") if light else Color("#354457")
		"216352", "245a51", "203e43", "2b665a", "154d48", "173745", "284e56":
			result = Color("#d8f6ee") if light else Color("#153631")
		"61234f", "422e3e":
			result = Color("#ffe4e7") if light else Color("#471d2c")
		"6a4830":
			result = Color("#fff1d2") if light else Color("#392e20")
		"1f3047", "1c2c42", "202b41", "273244", "242e40", "1a293c", "20384f", "284c5b", "315663":
			result = Color("#edf2f8") if light else Color("#222a37")
		"345062", "2c4c58", "72e4ce", "ffcc72":
			result = Color("#c7e9ef") if light else Color("#34485b")
	return result

func border(original: Color) -> Color:
	if selected == "Default":
		return original
	if original.to_html(false) in ["72e4ce", "ff8074", "ffcc72"]:
		return foreground(original)
	return Color("#a1b1c2") if selected == "White" else Color("#53647b")

func style_box(box: StyleBoxFlat) -> void:
	if not box.has_meta("original"):
		box.set_meta("original", [box.bg_color, box.border_color, box.shadow_color])
	var colors: Array = box.get_meta("original")
	box.bg_color = surface(colors[0])
	box.border_color = border(colors[1])
	box.shadow_color = colors[2] if selected == "Default" else Color("#101b301e") if selected == "White" else Color("#00000066")

func text_color(node: Control, key: String, original: Color) -> void:
	node.set_meta("source_" + key, original)
	var color := foreground(original)
	if key in ["font_outline_color", "font_shadow_color"] and selected != "Default":
		color = Color.TRANSPARENT
	node.add_theme_color_override(key, color)

func apply(node: Node) -> void:
	if node is Control:
		for key in STYLES:
			if node.has_theme_stylebox_override(key):
				var box = node.get_theme_stylebox(key)
				if box is StyleBoxFlat:
					style_box(box)
		for key in TEXT_COLORS:
			if node.has_theme_color_override(key):
				var original: Color = node.get_meta("source_" + key, node.get_theme_color(key))
				text_color(node, key, original)
		if node.name == "Settings":
			node.self_modulate = Color.WHITE
			for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
				if selected == "Default":
					node.remove_theme_color_override(key)
				else:
					node.add_theme_color_override(key, foreground(Color.WHITE))
	if node is ColorRect or node is Polygon2D:
		if not node.has_meta("original_color"):
			node.set_meta("original_color", node.color)
		var original: Color = node.get_meta("original_color")
		# Scene shading and the settings backdrop belong to the artwork.
		if original.a < 0.8 and node is ColorRect:
			node.color = original
		elif original.to_html(false) in ["72e4ce", "ff8074", "ffcc72", "7994a5", "7396a9"]:
			node.color = border(original)
		else:
			node.color = surface(original)
	for child in node.get_children():
		apply(child)


