extends Control

const Courtyard = preload("res://courtyard.gd")
const Documents = preload("res://quiz_documents.gd")
const Art = preload("res://reference_art.gd")
const FighterSprite = preload("res://fighter_sprite.gd")
const ComboEffect = preload("res://combo_effect.gd")
const RoundStatistics = preload("res://round_statistics.gd")
const ArcadeAudio = preload("res://arcade_audio.gd")
const RewindEffect = preload("res://rewind_effect.gd")
const TIMER_DROP_CHANCE := 0.30
const GAME_NAME := "ZerdeKviz"
const TIMER_ID := "timer"
const TIMER_ICON = preload("res://assets/arcade/timer_icon.png")
const INVENTORY_ICON = preload("res://assets/arcade/inventory_icon.png")
const FIGHTERS := {
	"penguin": {"name": "Penguin", "combo": "peck", "combo_name": "Red Peck", "threshold": 3, "sheet": Art.PENGUIN_POSES, "defeat": Art.PENGUIN_DEFEAT, "idle_phase": 0.0, "portrait": Rect2(29, 42, 133, 111), "face": Rect2(62, 46, 81, 69)},
	"koala": {"name": "Koala", "combo": "slam", "combo_name": "Ground Slam", "threshold": 3, "sheet": Art.KOALA_POSES, "defeat": Art.KOALA_DEFEAT, "idle_phase": 0.48, "portrait": Rect2(35, 36, 124, 107), "face": Rect2(48, 39, 101, 68)},
}
const PLAYER_ROSTER := ["", "", "", "penguin", "", "", ""]
const ENEMY_ROSTER := ["", "", "", "koala", "", "", ""]
const DEMO_QUIZ := """
Which planet is known as the Red Planet?
- Venus
- **Mars**
- Saturn
- Mercury

Which of these animals are birds?
- **Penguin**
- Koala
- **Ostrich**
- Dolphin

How many sides does a hexagon have?
- Four
- Five
- **Six**
- Eight

Which materials can a typical magnet attract?
- **Iron**
- Glass
- Wood
- **Nickel**

What do plants take in from the air during photosynthesis?
- Oxygen
- Helium
- Nitrogen
- **Carbon dioxide**

Which ocean is the largest?
- Arctic
- Indian
- Atlantic
- **Pacific**

Which of these are prime numbers?
- **Two**
- Nine
- **Eleven**
- Fifteen

What is a group of stars forming a recognizable pattern called?
- A crater
- **A constellation**
- A glacier
- An asteroid
"""
const INK := Color("#101625")
const VIOLET := Color("#283c55")
const LILAC := Color("#7396a9")
const CYAN := Color("#72e4ce")
const PINK := Color("#ff8074")
const WHITE := Color("#fff3d4")
const GOLD := Color("#ffcc72")

var background: Control
var sounds: ArcadeAudio
var settings_overlay: Control
var palette := preload("res://arcade_palette.gd").new()
var previous_focus: Control
var screen: Control
var player_sprite: FighterSprite
var enemy_sprite: FighterSprite
var player_pick := ""
var enemy_pick := ""
const HEADING_FONT = preload("res://assets/arcade/quiz_pixel.fnt")
var conditions_label: Label
var body_font := SystemFont.new()
var state := ""
var source := ""
var available: Array = []
var deck: Array = []
var first := 1
var last := 1
var shuffle_questions := true
var shuffle_answers := true
var hard := false
var timed := false
var seconds_per_question := 30
var question_timer: Timer
var clock_label: Label
var last_tick := -1
var max_hearts := 3
var player_hearts := 3
var index := 0
var score := 0
var answer_buttons: Array[Button] = []
var answered := false
var streak := 0
var round_started_ms := -1
var rewinds_used := 0
var round_summary: Dictionary = {}
var statistics_error := OK
var combo_active := false
var answer_history: Array[Dictionary] = []
var rolled_through := -1
var inventory: Array[String] = ["", "", ""]
var inventory_open := false
var inventory_panel: Panel
var inventory_toggle: Button
var inventory_slots: Array[Button] = []
var inventory_hint: Label
var inventory_count: Label
var rewinding := false
var submit_button: Button
var generated_markdown := ""
var generated_source := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body_font.font_names = PackedStringArray(["Segoe UI", "DejaVu Sans", "sans-serif"])
	body_font.font_weight = 650
	theme = Theme.new()
	theme.default_font = body_font
	theme.default_font_size = 16
	for kind in ["Button", "CheckButton", "SpinBox", "LineEdit", "TextEdit"]:
		theme.set_color("font_color", kind, WHITE)
	for kind in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", kind, style(Color("#101827"), LILAC))
		theme.set_stylebox("focus", kind, style(Color.TRANSPARENT, CYAN))
	background = Courtyard.new()
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sounds = ArcadeAudio.new()
	add_child(sounds)
	var saved := str(sounds.preferences.get_value("display", "theme", "Default"))
	if saved in palette.NAMES:
		palette.selected = saved
	apply_theme()
	show_menu()

func style(fill: Color, edge: Color, thickness := 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(thickness)
	box.border_width_bottom = thickness + 2
	box.set_corner_radius_all(0)
	box.anti_aliasing = false
	box.shadow_color = Color("#080d1699")
	box.shadow_size = 4
	box.shadow_offset = Vector2(0, 4)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	palette.style_box(box)
	return box

func place(node: Control, rect: Rect2, parent: Control = null) -> void:
	(screen if parent == null else parent).add_child(node)
	node.position = rect.position
	node.size = rect.size

func panel(rect: Rect2, fill: Color, edge: Color = LILAC) -> Panel:
	var node := Panel.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", style(fill, edge))
	place(node, rect)
	return node

func label(value: String, rect: Rect2, font_size: int, color: Color = WHITE, centered := true, title := false) -> Label:
	var node := Label.new()
	node.text = value.to_upper() if title else value
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size", font_size)
	palette.text_color(node, "font_color", color)
	palette.text_color(node, "font_outline_color", INK)
	node.add_theme_constant_override("outline_size", 3 if title else 1)
	if title:
		palette.text_color(node, "font_shadow_color", Color("#070e1bcc"))
		node.add_theme_constant_override("shadow_offset_x", 3 if font_size >= 36 else 1)
		node.add_theme_constant_override("shadow_offset_y", 4 if font_size >= 36 else 1)
		node.add_theme_font_override("font", HEADING_FONT)
	place(node, rect)
	return node

func button(value: String, rect: Rect2, action: Callable, accent: Color = LILAC, click_sound := true) -> Button:
	var node := Button.new()
	node.text = value.to_upper()
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font", HEADING_FONT)
	node.add_theme_font_size_override("font_size", 18)
	var primary := accent == CYAN or accent == GOLD
	var fill := Color("#216352") if accent == CYAN else Color("#6a4830") if accent == GOLD else Color("#202b41")
	node.add_theme_color_override("font_color", WHITE)
	node.add_theme_color_override("font_hover_color", INK)
	node.add_theme_color_override("font_pressed_color", INK)
	node.add_theme_stylebox_override("normal", style(fill, accent))
	node.add_theme_stylebox_override("hover", style(accent.lightened(0.13) if primary else CYAN, WHITE))
	node.add_theme_stylebox_override("pressed", style(GOLD, WHITE))
	node.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, GOLD, 2))
	node.add_theme_stylebox_override("disabled", style(Color("#273244"), LILAC))
	if click_sound:
		node.pressed.connect(sounds.select)
	node.pressed.connect(action)
	place(node, rect)
	return node

func _process(_delta: float) -> void:
	if is_instance_valid(question_timer) and not question_timer.is_stopped() and not question_timer.paused:
		var remaining := ceili(question_timer.time_left)
		if remaining != last_tick:
			last_tick = remaining
			clock_label.text = "TIME %02d" % remaining
			palette.text_color(clock_label, "font_color", PINK if remaining <= 5 else GOLD)
			if remaining > 0 and remaining <= 5:
				sounds.play_clock(false)
	if is_instance_valid(conditions_label):
		conditions_label.text = background.conditions().to_upper()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if is_instance_valid(settings_overlay) and event.keycode == KEY_ESCAPE:
		close_settings()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_F11 or (event.keycode == KEY_ESCAPE and is_fullscreen()):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if state == "knockout" and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		show_results()
		return
	if state != "battle" or is_instance_valid(settings_overlay):
		return
	if event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
		return
	if rewinding:
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		sounds.select()
		toggle_inventory()
		return
	if event.keycode == KEY_R:
		get_viewport().set_input_as_handled()
		use_timer()
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and is_instance_valid(submit_button):
		get_viewport().set_input_as_handled()
		submit_button.pressed.emit()
	elif not answered and event.keycode >= KEY_1 and event.keycode <= KEY_9:
		var choice_index: int = event.keycode - KEY_1
		if choice_index < answer_buttons.size():
			var choice := answer_buttons[choice_index]
			get_viewport().set_input_as_handled()
			choice.grab_focus()
			choice.button_pressed = not choice.button_pressed
			sounds.select()

func swatch(rect: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(node, rect)
	return node

func reset_screen(next: String, artwork: Texture2D = Art.PLAZA, animate := false) -> void:
	question_timer = null
	clock_label = null
	combo_active = false
	state = next
	sounds.enter_scene(next)
	conditions_label = null
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	screen = Control.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	screen.size = Courtyard.SIZE
	screen.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	background.set_art(artwork, animate)
	if palette.selected != "Default":
		palette.apply.call_deferred(screen)
	if next not in ["battle", "knockout"]:
		chrome(animate)

func chrome(animate: bool) -> void:
	var header := Control.new()
	header.name = "TitleBar"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(header, Rect2(0, 0, 960, 36))
	var bar := swatch(Rect2(0, 0, 960, 34), Color("#101625"))
	var border := swatch(Rect2(0, 34, 960, 2), Color("#c3975c"))
	var title := label(GAME_NAME, Rect2(24, 0, 204, 34), 18, GOLD, false, true)
	for item in [bar, border, title]:
		item.reparent(header, false)
	bar.anchor_right = 1.0
	bar.offset_right = 0.0
	border.anchor_right = 1.0
	border.offset_right = 0.0
	if animate:
		conditions_label = label(background.conditions(), Rect2(370, 0, 382, 34), 18, CYAN, true, true)
		conditions_label.reparent(header, false)
		conditions_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	var drag := Control.new()
	place(drag, Rect2(0, 0, 774, 34), header)
	drag.anchor_right = 1.0
	drag.offset_right = -186
	drag.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if event.double_click:
				toggle_fullscreen()
			elif not is_fullscreen():
				get_window().start_drag()
	)
	var gear := settings_button(Rect2(779, 3, 38, 27))
	var minimize := button("-", Rect2(827, 3, 38, 27), func(): get_window().mode = Window.MODE_MINIMIZED)
	minimize.tooltip_text = "Minimize"
	var fullscreen := button("+", Rect2(871, 3, 38, 27), toggle_fullscreen)
	fullscreen.tooltip_text = "Fullscreen (F11)"
	var close := button("X", Rect2(915, 3, 38, 27), get_tree().quit)
	close.tooltip_text = "Close"
	for control in [gear, minimize, fullscreen, close]:
		control.reparent(header, false)
		control.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var align_header := func():
		header.position = (Courtyard.SIZE - size) * 0.5
		header.size.x = size.x
	resized.connect(align_header)
	header.tree_exiting.connect(func(): resized.disconnect(align_header))
	align_header.call()
	for control in [minimize, fullscreen, close]:
		control.focus_mode = Control.FOCUS_NONE

func card(rect: Rect2, accent: Color, fill := Color("#172338")) -> void:
	panel(rect, fill, accent)
	swatch(Rect2(rect.position - Vector2(0, 2), Vector2(30, 5)), accent)
	swatch(Rect2(rect.end - Vector2(30, 3), Vector2(30, 5)), accent)

func settings_button(rect: Rect2) -> Button:
	var gear := button("", rect, open_settings, LILAC, false)
	gear.name = "Settings"
	gear.tooltip_text = "Settings"
	gear.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear.icon = preload("res://assets/arcade/settings.png")
	for appearance in ["normal", "hover", "pressed", "focus"]:
		var skin := gear.get_theme_stylebox(appearance)
		skin.content_margin_left = 2
		skin.content_margin_right = 2
		skin.content_margin_top = 2
		skin.content_margin_bottom = 2
	return gear

func open_settings() -> void:
	if rewinding or is_instance_valid(settings_overlay):
		return
	if is_instance_valid(question_timer):
		question_timer.paused = true
		sounds.clock.stop()
	previous_focus = get_viewport().gui_get_focus_owner()
	settings_overlay = swatch(Rect2(0, 0, 960, 540), Color("#07101cbb"))
	settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.offset_left = -screen.position.x
	settings_overlay.offset_right = screen.position.x
	settings_overlay.offset_top = -screen.position.y
	settings_overlay.offset_bottom = screen.position.y
	var box := panel(Rect2(150, 26, 660, 488), Color("#172338"), GOLD)
	box.reparent(settings_overlay)
	var title := label("SETTINGS", Rect2(278, 37, 404, 40), 27, GOLD, true, true)
	title.reparent(settings_overlay)
	var choices: Array[Control] = []
	var group := ButtonGroup.new()
	for i in palette.NAMES.size():
		var choice: String = palette.NAMES[i]
		var option := button(choice, Rect2(286 + i * 132, 85, 124, 40), select_theme.bind(choice), LILAC, false)
		option.name = "Theme" + choice
		option.toggle_mode = true
		option.button_group = group
		option.set_pressed_no_signal(choice == palette.selected)
		option.reparent(settings_overlay)
		choices.append(option)
	var indicator := swatch(Rect2(286 + palette.NAMES.find(palette.selected) * 132, 130, 124, 4), CYAN)
	indicator.name = "ThemeIndicator"
	indicator.reparent(settings_overlay)
	var style_label := label("Music style", Rect2(179, 147, 602, 27), 18, WHITE, false)
	style_label.reparent(settings_overlay)
	var style_group := ButtonGroup.new()
	var style_x := 169
	for style_name in sounds.STYLE_FILES:
		var width := 116 if style_name == "Arcade" else 140 if style_name == "Post-Punk" else 170
		var option := button(style_name, Rect2(style_x, 182, width, 40),
			sounds.select_style.bind(style_name), LILAC, false)
		option.name = "Style" + style_name.replace(" ", "")
		option.toggle_mode = true
		option.button_group = style_group
		option.set_pressed_no_signal(style_name == sounds.music_style)
		for key in ["normal", "focus", "hover", "pressed", "disabled"]:
			var skin := option.get_theme_stylebox(key)
			skin.content_margin_left = 3
			skin.content_margin_right = 3
		option.reparent(settings_overlay)
		if sounds.has_style(style_name):
			choices.append(option)
		else:
			option.disabled = true
			option.tooltip_text = "Track unavailable"
			option.focus_mode = Control.FOCUS_NONE
		style_x += width + 8
	audio_controls(true, 242)
	audio_controls(false, 339)
	var done := button("Done", Rect2(373, 445, 214, 41), close_settings, CYAN, false)
	done.reparent(settings_overlay)
	var controls: Array[Control] = [
		settings_overlay.get_node("MusicToggle"), settings_overlay.get_node("MusicVolume"),
		settings_overlay.get_node("EffectsToggle"), settings_overlay.get_node("EffectsVolume"), done]
	controls = choices + controls
	if palette.selected != "Default":
		palette.apply(settings_overlay)
	for i in controls.size():
		var current := controls[i]
		current.focus_next = current.get_path_to(controls[(i + 1) % controls.size()])
		current.focus_previous = current.get_path_to(controls[(i - 1 + controls.size()) % controls.size()])
		current.focus_neighbor_top = current.focus_previous
		current.focus_neighbor_bottom = current.focus_next
		current.focus_neighbor_left = current.get_path_to(current)
		current.focus_neighbor_right = current.get_path_to(current)
		if i < choices.size():
			var first_choice := 0 if i < palette.NAMES.size() else palette.NAMES.size()
			var count := palette.NAMES.size() if first_choice == 0 else choices.size() - first_choice
			current.focus_neighbor_left = current.get_path_to(choices[first_choice + posmod(i - first_choice - 1, count)])
			current.focus_neighbor_right = current.get_path_to(choices[first_choice + (i - first_choice + 1) % count])
	done.grab_focus()

func audio_controls(is_music: bool, y: int) -> void:
	var caption := "Music" if is_music else "Sound effects"
	var enabled := sounds.music_enabled if is_music else sounds.effects_enabled
	var text := label(caption, Rect2(288, y, 234, 32), 19, WHITE, false)
	text.reparent(settings_overlay)
	var toggle := button("On" if enabled else "Off", Rect2(574, y, 98, 32), func(): pass, CYAN, false)
	toggle.name = "MusicToggle" if is_music else "EffectsToggle"
	toggle.toggle_mode = true
	toggle.set_pressed_no_signal(enabled)
	toggle.reparent(settings_overlay)
	toggle.toggled.connect(func(on: bool):
		toggle.text = "ON" if on else "OFF"
		if is_music:
			sounds.music_enabled = on
		else:
			sounds.effects_enabled = on
		sounds.apply_preferences()
	)
	var slider := HSlider.new()
	slider.name = "MusicVolume" if is_music else "EffectsVolume"
	slider.step = 1
	slider.value = sounds.music_level if is_music else sounds.effects_level
	slider.add_theme_stylebox_override("slider", style(INK, LILAC, 1))
	slider.add_theme_stylebox_override("grabber_area", style(CYAN, CYAN, 1))
	slider.add_theme_stylebox_override("grabber_area_highlight", style(GOLD, GOLD, 1))
	place(slider, Rect2(288, y + 42, 304, 26), settings_overlay)
	slider.position += screen.position
	var percent := label("%d%%" % int(slider.value), Rect2(597, y + 40, 75, 30), 18, GOLD, true, true)
	percent.reparent(settings_overlay)
	slider.value_changed.connect(func(value: float):
		percent.text = "%d%%" % int(value)
		if is_music:
			sounds.music_level = int(value)
		else:
			sounds.effects_level = int(value)
		sounds.apply_preferences()
	)
	if not is_music:
		slider.drag_ended.connect(func(changed: bool):
			if changed:
				sounds.select()
		)

func select_theme(choice: String) -> void:
	if choice not in palette.NAMES or choice == palette.selected:
		return
	palette.selected = choice
	if is_instance_valid(settings_overlay):
		settings_overlay.get_node("Theme" + choice).set_pressed_no_signal(true)
		settings_overlay.get_node("ThemeIndicator").position.x = 286 + palette.NAMES.find(choice) * 132 + screen.position.x
	sounds.preferences.set_value("display", "theme", choice)
	sounds.save_preferences()
	apply_theme()

func apply_theme() -> void:
	for kind in ["Button", "LineEdit", "TextEdit"]:
		theme.set_color("font_color", kind, palette.foreground(WHITE))
	if palette.selected == "Default":
		if theme.has_color("font_focus_color", "Button"):
			theme.clear_color("font_focus_color", "Button")
		if theme.has_color("font_color", "Label"):
			theme.clear_color("font_color", "Label")
	else:
		theme.set_color("font_color", "Label", palette.foreground(WHITE))
		theme.set_color("font_focus_color", "Button", palette.foreground(WHITE))
	for kind in ["LineEdit", "TextEdit"]:
		if palette.selected == "Default":
			for key in ["caret_color", "font_placeholder_color"]:
				if theme.has_color(key, kind):
					theme.clear_color(key, kind)
		else:
			theme.set_color("caret_color", kind, palette.foreground(WHITE))
			theme.set_color("font_placeholder_color", kind, palette.foreground(LILAC))
		for key in ["normal", "focus"]:
			palette.style_box(theme.get_stylebox(key, kind))
	if is_instance_valid(screen):
		palette.apply(screen)

func close_settings() -> void:
	if is_instance_valid(question_timer):
		question_timer.paused = false
	sounds.save_preferences()
	settings_overlay.hide()
	settings_overlay.queue_free()
	settings_overlay = null
	if is_instance_valid(previous_focus):
		previous_focus.grab_focus()

func is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

func toggle_fullscreen() -> void:
	if is_fullscreen():
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = Vector2i(1152, 648)
		get_window().move_to_center()
	else:
		get_window().mode = Window.MODE_FULLSCREEN

func show_menu(message := "") -> void:
	reset_screen("menu", Art.MENU_CAMPUS, true)
	shape(slanted(Rect2(235, 83, 490, 114), 20), Color("#101625eb"))
	swatch(Rect2(254, 83, 182, 3), CYAN)
	swatch(Rect2(523, 194, 180, 3), GOLD)
	label(GAME_NAME, Rect2(237, 86, 486, 106), 72, GOLD, true, true)
	button("Play Demo", Rect2(315, 239, 330, 53), open_demo, CYAN).grab_focus()
	button("Load Word or Markdown", Rect2(315, 307, 330, 48), choose_document)
	button("Generate Quiz", Rect2(315, 369, 330, 48), show_generator)
	button("Statistics", Rect2(315, 431, 330, 48), show_statistics)
	if not message.is_empty():
		card(Rect2(236, 485, 488, 48), PINK)
		var notice := label(message, Rect2(251, 488, 458, 42), 15)
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func show_statistics() -> void:
	reset_screen("statistics", Art.PLAZA)
	var history := RoundStatistics.read_history()
	var rounds: Array = history.rounds
	var total := RoundStatistics.totals(rounds)
	card(Rect2(54, 57, 852, 455), GOLD)
	label("STATISTICS", Rect2(77, 73, 480, 41), 36, GOLD, false, true)
	button("Back", Rect2(751, 73, 131, 41), show_menu.bind("")).grab_focus()
	if history.error != OK or rounds.is_empty():
		var message := "Complete a round to see your statistics here."
		if history.error != OK:
			message = "Could not read quiz_statistics.csv."
		elif history.skipped > 0:
			message = "No readable rounds in quiz_statistics.csv."
		label(message, Rect2(78, 206, 804, 62), 20)
		return

	var accuracy: float = 100.0 * total.correct / total.questions
	label("%d rounds     %d wins     %d losses" % [rounds.size(), total.wins, rounds.size() - total.wins],
		Rect2(78, 129, 440, 31), 20, CYAN, false)
	label("Overall score %.1f%%     %d / %d correct" % [accuracy, total.correct, total.questions],
		Rect2(78, 163, 804, 28), 18, WHITE, false)
	label("Play time %s     Best streak %d     Rewinds %d" % [
		RoundStatistics.duration(total.seconds), total.best, total.rewinds],
		Rect2(78, 194, 804, 27), 16, WHITE, false)
	if history.skipped > 0:
		label("%d unreadable rows skipped" % history.skipped, Rect2(520, 129, 362, 31), 15, PINK)
	swatch(Rect2(78, 229, 804, 2), LILAC)
	var widths := [175, 211, 86, 116, 117, 78]
	var headings := ["Date", "Quiz", "Mode", "Result", "Correct", "Time"]
	var x := 78
	for i in headings.size():
		label(headings[i], Rect2(x, 239, widths[i], 28), 15, GOLD, false)
		x += widths[i]
	var scroll := ScrollContainer.new()
	scroll.name = "RoundHistory"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll, Rect2(78, 270, 804, 220))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	scroll.add_child(rows)
	for row in rounds:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		rows.add_child(line)
		var values := [row.completed_at, row.quiz, row.mode, row.outcome,
			"%d / %d" % [row.correct, row.questions], RoundStatistics.duration(row.elapsed_seconds)]
		for i in values.size():
			var color := WHITE
			if i == 3:
				color = CYAN if row.outcome == "Victory" else PINK
			var cell := label(values[i], Rect2(0, 0, widths[i], 30), 14, color, false)
			cell.custom_minimum_size = Vector2(widths[i], 30)
			cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			cell.clip_text = true
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			cell.tooltip_text = "%s\n%d missed, %d unanswered, best streak %d, %d rewinds" % [
				row.quiz, row.incorrect, row.unanswered, row.best_correct_streak, row.rewinds]
			cell.reparent(line, false)

func document_folder() -> String:
	var folder := str(sounds.preferences.get_value("documents", "last_folder", ""))
	if DirAccess.dir_exists_absolute(folder):
		return folder
	var documents := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	return documents if DirAccess.dir_exists_absolute(documents) else ""

func remember_document_folder(path: String) -> void:
	sounds.preferences.set_value("documents", "last_folder", path.get_base_dir())
	sounds.save_preferences()

func choose_document() -> void:
	var dialog := FileDialog.new()
	dialog.title = "Select a quiz document"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters = PackedStringArray(["*.docx, *.md ; Quiz documents"])
	dialog.use_native_dialog = true
	add_child(dialog)
	var folder := document_folder()
	if not folder.is_empty():
		dialog.current_dir = folder
	dialog.canceled.connect(dialog.queue_free)
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		remember_document_folder(path)
		var imported := Documents.load_quiz(path)
		if imported.is_empty():
			show_menu("No questions found. Use a paragraph for each question and bold the correct list answers.")
		else:
			set_quiz(imported, path.get_file())
	)
	dialog.popup_centered_ratio(0.75)

func open_demo() -> void:
	set_quiz(Documents.markdown(DEMO_QUIZ), "Demo quiz")

func set_quiz(questions: Array, name: String) -> void:
	available = questions
	source = name
	generated_source = name == "Generated quiz"
	first = 1
	last = available.size()
	shuffle_questions = true
	shuffle_answers = true
	hard = false
	timed = false
	seconds_per_question = 30
	max_hearts = 3
	player_pick = ""
	enemy_pick = ""
	show_options()

func option_toggle(caption: String, y: float, checked: bool, action: Callable, width := 486.0) -> void:
	var control := Button.new()
	control.text = ("[x]  " if checked else "[ ]  ") + caption
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.toggle_mode = true
	control.set_pressed_no_signal(checked)
	control.add_theme_stylebox_override("normal", style(Color("#1f3047"), Color("#36586d"), 1))
	control.add_theme_stylebox_override("hover", style(Color("#2c4c58"), CYAN, 1))
	control.add_theme_stylebox_override("pressed", style(Color("#203e43"), CYAN, 1))
	control.add_theme_stylebox_override("hover_pressed", style(Color("#2c4c58"), CYAN, 1))
	control.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, GOLD, 2))
	control.toggled.connect(func(on: bool):
		sounds.select()
		control.text = ("[x]  " if on else "[ ]  ") + caption
		action.call(on)
	)
	place(control, Rect2(237, y, width, 31))

func option_field(value: int, maximum: int, rect: Rect2) -> LineEdit:
	var field := LineEdit.new()
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.text = str(value)
	field.max_length = str(maximum).length()
	field.select_all_on_focus = true
	field.add_theme_font_override("font", HEADING_FONT)
	field.add_theme_font_size_override("font_size", 15)
	field.add_theme_stylebox_override("normal", style(Color("#111a2b"), CYAN, 1))
	place(field, rect)
	return field

func show_options() -> void:
	reset_screen("options", Art.PLAZA, true)
	card(Rect2(210, 49, 540, 478), GOLD)
	label("QUIZ OPTIONS", Rect2(237, 60, 486, 42), 36, GOLD, false, true)
	var source_label := label(source, Rect2(238, 105, 484, 24), 17, CYAN, false)
	source_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	swatch(Rect2(237, 139, 486, 2), LILAC)
	var count := label("", Rect2(237, 192, 486, 26), 16, CYAN, false)
	var refresh := func():
		var length := last - first + 1
		count.text = "Random draw from all %d questions" % available.size() if shuffle_questions else "Selected: %d of %d" % [length, available.size()]
	refresh.call()
	if shuffle_questions:
		label("Number of questions", Rect2(237, 151, 185, 35), 16, WHITE, false)
		var amount := option_field(last - first + 1, available.size(), Rect2(431, 153, 76, 33))
		amount.name = "QuestionCount"
		var commit_count := func():
			if amount.text.is_valid_int():
				var length := clampi(amount.text.to_int(), 1, available.size())
				first = mini(first, available.size() - length + 1)
				last = first + length - 1
			amount.text = str(last - first + 1)
		amount.text_submitted.connect(func(_value: String): amount.release_focus())
		amount.focus_exited.connect(commit_count)
	else:
		label("Question range", Rect2(237, 151, 166, 35), 16, WHITE, false)
		var from := option_field(first, available.size(), Rect2(408, 153, 76, 33))
		label("to", Rect2(484, 153, 43, 33), 16)
		var through := option_field(last, available.size(), Rect2(527, 153, 76, 33))
		var commit_from := func():
			first = clampi(from.text.to_int(), 1, available.size()) if from.text.is_valid_int() else first
			last = maxi(last, first)
			from.text = str(first)
			through.text = str(last)
			refresh.call()
		var commit_through := func():
			last = clampi(through.text.to_int(), 1, available.size()) if through.text.is_valid_int() else last
			first = mini(first, last)
			from.text = str(first)
			through.text = str(last)
			refresh.call()
		from.text_submitted.connect(func(_value: String): from.release_focus())
		through.text_submitted.connect(func(_value: String): through.release_focus())
		from.focus_exited.connect(commit_from)
		through.focus_exited.connect(commit_through)
	option_toggle("Shuffle questions", 228, shuffle_questions, func(on: bool):
		shuffle_questions = on
		show_options.call_deferred()
	)
	option_toggle("Shuffle answers", 265, shuffle_answers, func(on: bool): shuffle_answers = on)
	option_toggle("Hard mode", 302, hard, func(on: bool):
		hard = on
		show_options.call_deferred()
	)
	option_toggle("Time limit per question", 340, timed, func(on: bool):
		timed = on
		show_options.call_deferred()
	, 265.0 if timed else 486.0)
	if timed:
		var duration := label("%d seconds" % seconds_per_question, Rect2(554, 340, 117, 31), 16, GOLD)
		button("-", Rect2(513, 340, 37, 31), func():
			seconds_per_question = maxi(5, seconds_per_question - 5)
			duration.text = "%d seconds" % seconds_per_question
		)
		button("+", Rect2(677, 340, 45, 31), func():
			seconds_per_question = mini(120, seconds_per_question + 5)
			duration.text = "%d seconds" % seconds_per_question
		)
	if hard:
		label("Penguin hearts", Rect2(237, 386, 190, 37), 16, WHITE, false)
		var hearts := label(health(max_hearts, max_hearts), Rect2(487, 386, 179, 37), 21, PINK)
		button("-", Rect2(438, 387, 45, 34), func():
			max_hearts = maxi(1, max_hearts - 1)
			hearts.text = health(max_hearts, max_hearts)
		)
		button("+", Rect2(677, 387, 45, 34), func():
			max_hearts = mini(9, max_hearts + 1)
			hearts.text = health(max_hearts, max_hearts)
		)
	button("Start Quiz", Rect2(237, 451, 263, 49), prepare_fight, CYAN)
	button("Back", Rect2(517, 451, 206, 49), show_menu.bind(""))

func prepare_fight() -> void:
	if shuffle_questions:
		var pool := available.duplicate()
		pool.shuffle()
		deck = pool.slice(0, last - first + 1).duplicate(true)
	else:
		deck = available.slice(first - 1, last).duplicate(true)
	if shuffle_answers:
		for question in deck:
			question.answers.shuffle()
	show_selection(false)

func selected_fighter(enemy: bool) -> String:
	var selected := enemy_pick if enemy else player_pick
	if FIGHTERS.has(selected):
		return selected
	for id in ENEMY_ROSTER if enemy else PLAYER_ROSTER:
		if FIGHTERS.has(id):
			return id
	return ""

func choose_fighter(id: String, enemy: bool) -> void:
	var roster := ENEMY_ROSTER if enemy else PLAYER_ROSTER
	if not FIGHTERS.has(id) or id not in roster:
		return
	if enemy:
		enemy_pick = id
	else:
		player_pick = id
	show_selection(enemy)

func shape(points: PackedVector2Array, color: Color) -> Polygon2D:
	var node := Polygon2D.new()
	node.polygon = points
	node.color = color
	screen.add_child(node)
	return node

func slanted(rect: Rect2, slant: float) -> PackedVector2Array:
	var x := rect.position.x
	var y := rect.position.y
	var right := rect.end.x
	var bottom := rect.end.y
	return PackedVector2Array([
		Vector2(x + slant + 8, y), Vector2(right - 8, y), Vector2(right, y + 8),
		Vector2(right - slant, bottom - 8), Vector2(right - slant - 8, bottom),
		Vector2(x + 8, bottom), Vector2(x, bottom - 8), Vector2(x + slant, y + 8)])

func portrait_card(id: String, accent: Color) -> void:
	var rect := Rect2(148, 105, 350, 258)
	shape(slanted(Rect2(rect.position + Vector2(0, 7), rect.size), 66), INK)
	shape(slanted(rect, 66), accent)
	shape(slanted(rect.grow(-5), 64), Color("#20384f"))
	shape(slanted(Rect2(163, 126, 315, 211), 56), Color("#284c5b"))
	shape(slanted(Rect2(168, 147, 296, 172), 47), Color("#315663"))
	var fighter: Dictionary = FIGHTERS[id]
	var portrait := shape(slanted(rect.grow(-9), 62), Color.WHITE)
	portrait.texture = fighter.sheet
	var clip: Rect2 = fighter.portrait
	var uvs := PackedVector2Array()
	for point in portrait.polygon:
		uvs.append(clip.position + (point - rect.position) / rect.size * clip.size)
	portrait.uv = uvs
	shape(slanted(Rect2(158, 315, 278, 48), 13), INK)
	shape(slanted(Rect2(162, 321, 270, 37), 11), accent.darkened(0.65))
	label(fighter.name, Rect2(170, 321, 250, 36), 36, GOLD, true, true)

func preview_platform(center: Vector2, width: float, height: float, color: Color) -> void:
	var outline := PackedVector2Array()
	for i in 32:
		var angle := TAU * i / 32.0
		outline.append((center + Vector2(cos(angle) * width, sin(angle) * height)).snapped(Vector2(2, 2)))
	shape(outline, color)

func draw_padlock(center: Vector2) -> void:
	var steel := Color("#7994a5")
	swatch(Rect2(center + Vector2(-7, -13), Vector2(14, 3)), steel)
	swatch(Rect2(center + Vector2(-10, -10), Vector2(3, 10)), steel)
	swatch(Rect2(center + Vector2(7, -10), Vector2(3, 10)), steel)
	swatch(Rect2(center + Vector2(-13, -2), Vector2(26, 17)), steel)
	swatch(Rect2(center + Vector2(-2, 3), Vector2(4, 8)), INK)

func roster_tile(id: String, selected: bool, enemy: bool, rect: Rect2, accent: Color) -> Button:
	var unlocked := FIGHTERS.has(id)
	shape(slanted(rect, 9), accent if unlocked else Color("#526780"))
	shape(slanted(rect.grow(-3), 9), Color("#284e56") if unlocked else Color("#1a293c"))
	if unlocked:
		var fighter: Dictionary = FIGHTERS[id]
		var face := TextureRect.new()
		var crop := AtlasTexture.new()
		crop.atlas = fighter.sheet
		crop.region = fighter.face
		crop.filter_clip = true
		face.texture = crop
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(face, rect.grow(-9))
		if selected:
			panel(Rect2(rect.get_center().x - 26, rect.position.y - 20, 52, 23), INK, accent)
			label("CPU" if enemy else "P1", Rect2(rect.get_center().x - 26, rect.position.y - 20, 52, 23), 18, accent, true, true)
	else:
		draw_padlock(rect.get_center())
	var text: String = FIGHTERS[id].name if unlocked else "Locked"
	if selected:
		text += " / Selected"
	var tile := button(text, rect, choose_fighter.bind(id, enemy), accent)
	tile.tooltip_text = text
	tile.clip_text = true
	tile.add_theme_font_size_override("font_size", 9)
	for color_name in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		tile.add_theme_color_override(color_name, Color.TRANSPARENT)
	for style_name in ["normal", "disabled"]:
		tile.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	tile.add_theme_stylebox_override("hover", style(Color("#ffffff16"), accent))
	tile.add_theme_stylebox_override("pressed", style(Color("#ffffff2d"), GOLD))
	tile.disabled = not unlocked
	if tile.disabled:
		tile.focus_mode = Control.FOCUS_NONE
		tile.mouse_default_cursor_shape = Control.CURSOR_ARROW
	return tile

func show_selection(enemy: bool) -> void:
	reset_screen("boss" if enemy else "character", Art.PLAZA)
	var accent := PINK if enemy else CYAN
	var roster := ENEMY_ROSTER if enemy else PLAYER_ROSTER
	var pick := enemy_pick if enemy else player_pick
	var preview := selected_fighter(enemy)
	swatch(Rect2(0, 36, 960, 504), Color("#10162572"))
	shape(slanted(Rect2(294, 52, 372, 43), 9), INK)
	swatch(Rect2(231, 72, 53, 5), accent)
	swatch(Rect2(676, 72, 53, 5), accent)
	label("SELECT ENEMY" if enemy else "SELECT CHARACTER", Rect2(298, 52, 364, 43), 27, accent, true, true)
	portrait_card(preview, accent)
	preview_platform(Vector2(683, 338), 120, 23, INK)
	preview_platform(Vector2(683, 334), 114, 19, accent)
	preview_platform(Vector2(683, 334), 107, 15, Color("#253e54"))
	add_fighter(preview, Vector2(683, 331), 255.0 if enemy else 246.0)
	shape(slanted(Rect2(139, 391, 682, 74), 10), INK)
	var first_available: Button
	for slot in roster.size():
		var id: String = roster[slot]
		var rect := Rect2(149 + slot * 95, 398, 89, 58)
		var tile := roster_tile(id, id == pick and not id.is_empty(), enemy, rect, accent)
		if not tile.disabled and first_available == null:
			first_available = tile
	var confirm := button("Confirm", Rect2(595, 477, 165, 42),
		show_versus if enemy else show_selection.bind(true), CYAN)
	confirm.disabled = pick.is_empty()
	button("Back", Rect2(776, 477, 136, 42), show_selection.bind(false) if enemy else show_options)
	if confirm.disabled:
		if first_available:
			first_available.grab_focus()
	else:
		confirm.grab_focus()

func show_versus() -> void:
	reset_screen("versus", Art.ARENA)
	swatch(Rect2(0, 36, 960, 504), Color("#101625a2"))
	card(Rect2(64, 82, 339, 348), CYAN, Color("#173745ec"))
	card(Rect2(557, 82, 339, 348), PINK, Color("#422e3eec"))
	var fighter := add_fighter(selected_fighter(false), Vector2(234, 358), 315.0)
	var enemy := add_fighter(selected_fighter(true), Vector2(723, 359), 286.0)
	versus_entrance(fighter, -36.0)
	versus_entrance(enemy, 36.0)
	label(FIGHTERS[selected_fighter(false)].name, Rect2(74, 377, 319, 44), 27, CYAN, true, true)
	label(FIGHTERS[selected_fighter(true)].name, Rect2(567, 377, 319, 44), 27, PINK, true, true)
	var mark := label("VS", Rect2(407, 166, 146, 132), 90, GOLD, true, true)
	mark.pivot_offset = mark.size * 0.5
	mark.scale = Vector2(0.7, 0.7)
	create_tween().bind_node(mark).tween_property(mark, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var glow := create_tween().bind_node(mark).set_loops()
	glow.tween_property(mark, "modulate", Color("#ffb58a"), 0.55)
	glow.tween_property(mark, "modulate", Color.WHITE, 0.55)
	button("Fight", Rect2(254, 456, 282, 50), start_battle, GOLD).grab_focus()
	button("Back", Rect2(549, 456, 157, 50), show_selection.bind(true))

func versus_entrance(sprite: FighterSprite, from: float) -> void:
	var finish := sprite.position.x
	sprite.position.x += from
	sprite.modulate.a = 0.0
	var motion := create_tween().bind_node(sprite).set_parallel()
	motion.tween_property(sprite, "position:x", finish, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(sprite, "modulate:a", 1.0, 0.23)

func start_battle() -> void:
	round_started_ms = Time.get_ticks_msec()
	rewinds_used = 0
	round_summary.clear()
	index = 0
	score = 0
	player_hearts = max_hearts if hard else deck.size()
	answer_history.clear()
	streak = 0
	rolled_through = -1
	inventory.fill("")
	inventory_open = false
	rewinding = false
	show_battle()

func health(value: int, maximum: int) -> String:
	if maximum > 9:
		return "♥  %d / %d" % [value, maximum]
	return "♥".repeat(value) + "♡".repeat(maximum - value)

func combat_meter(name: String, left: float, accent: Color, value: int, maximum: int) -> Label:
	card(Rect2(left, 17, 256, 64), accent, Color("#131e2e"))
	label(name, Rect2(left + 15, 23, 222, 23), 18, accent, false, true)
	return label(health(value, maximum), Rect2(left + 15, 45, 222, 27), 23, accent, false)

func show_battle() -> void:
	reset_screen("battle", Art.ARENA)
	player_sprite = add_fighter(selected_fighter(false), Vector2(231, 294), 201.0)
	enemy_sprite = add_fighter(selected_fighter(true), Vector2(723, 294), 243.0)
	answered = false
	answer_buttons.clear()
	var player_health := combat_meter(FIGHTERS[selected_fighter(false)].name, 24, CYAN, player_hearts, max_hearts if hard else deck.size())
	var enemy_health := combat_meter(FIGHTERS[selected_fighter(true)].name, 680, PINK, deck.size() - score, deck.size())
	var player_combo := label("", Rect2(161, 24, 105, 23), 18, CYAN, true, true)
	var enemy_combo := label("", Rect2(817, 24, 105, 23), 18, PINK, true, true)
	var refresh_streak := func():
		player_combo.text = combo_meter(false)
		enemy_combo.text = combo_meter(true)
	refresh_streak.call()
	card(Rect2(355, 17, 250, 64), GOLD, Color("#131e2e"))
	label("QUESTION %d/%d" % [index + 1, deck.size()], Rect2(367, 24, 226, 31), 18, GOLD, true, true)
	swatch(Rect2(371, 60, 218, 6), Color("#375064"))
	swatch(Rect2(371, 60, roundf(218.0 * (index + 1) / deck.size()), 6), GOLD)
	build_inventory()
	settings_button(Rect2(879, 94, 48, 47))
	card(Rect2(24, 313, 912, 207), CYAN, Color("#172338"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll, Rect2(42, 325, 876, 144))
	var contents := VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation", 4)
	scroll.add_child(contents)
	var question: Dictionary = deck[index]
	var prompt := Label.new()
	prompt.text = question.prompt
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.custom_minimum_size.y = 32
	contents.add_child(prompt)
	var correct_count := 0
	for answer in question.answers:
		correct_count += int(answer.correct)
	var hint := Label.new()
	hint.text = "Select all correct answers" if correct_count > 1 else "Select one answer"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	palette.text_color(hint, "font_color", CYAN)
	contents.add_child(hint)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	contents.add_child(grid)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for answer in question.answers:
		var choice := Button.new()
		choice.custom_minimum_size = Vector2(0, 30)
		choice.text = "□  " + answer.text
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_theme_stylebox_override("normal", style(Color("#1c2c42"), Color("#55748a"), 2))
		choice.add_theme_stylebox_override("hover", style(Color("#345062"), LILAC, 1))
		choice.add_theme_stylebox_override("pressed", style(Color("#245a51"), CYAN, 1))
		choice.add_theme_stylebox_override("hover_pressed", style(Color("#2b665a"), CYAN, 1))
		choice.toggle_mode = true
		if correct_count == 1:
			choice.button_group = group
		choice.toggled.connect(func(on: bool): choice.text = ("■  " if on else "□  ") + answer.text)
		choice.pressed.connect(sounds.select)
		grid.add_child(choice)
		answer_buttons.append(choice)
	var feedback := label("", Rect2(43, 476, 300, 35), 16, WHITE, false)
	var next := button("Check Answer", Rect2(350, 472, 260, 39), func(): pass, CYAN, false)
	next.add_theme_font_size_override("font_size", 18)
	submit_button = next
	scroll.follow_focus = true
	var grade := func(expired: bool):
		if answered or rewinding or combo_active:
			return
		var any_selected := false
		var exact := true
		for i in answer_buttons.size():
			any_selected = any_selected or answer_buttons[i].button_pressed
			exact = exact and answer_buttons[i].button_pressed == bool(question.answers[i].correct)
		if not any_selected and not expired:
			feedback.text = "Choose an answer first."
			return
		answered = true
		if is_instance_valid(question_timer):
			question_timer.stop()
			sounds.clock.stop()
			if expired:
				clock_label.text = "TIME UP"
				palette.text_color(clock_label, "font_color", PINK)
				sounds.play_clock(true)
		exact = exact and not expired
		answer_history.append({"correct": exact, "score": score, "hearts": player_hearts, "streak": streak})
		streak = maxi(streak, 0) + 1 if exact else mini(streak, 0) - 1
		refresh_streak.call()
		if roll_for_timer():
			show_timer_drop()
		update_inventory()
		if exact:
			score += 1
			enemy_health.text = health(deck.size() - score, deck.size())
		else:
			player_hearts = maxi(0, player_hearts - 1)
			player_health.text = health(player_hearts, max_hearts if hard else deck.size())
		var attacker: Dictionary = FIGHTERS[selected_fighter(not exact)]
		var combo := absi(streak) % int(attacker.threshold) == 0
		if combo:
			show_combo(exact, attacker.combo)
		else:
			show_hit(exact, not expired)
		for i in answer_buttons.size():
			var choice := answer_buttons[i]
			var correct: bool = question.answers[i].correct
			choice.disabled = true
			choice.text = ("✓  " if correct else "×  " if choice.button_pressed else "□  ") + question.answers[i].text
			palette.text_color(choice, "font_disabled_color", WHITE)
			choice.add_theme_stylebox_override("disabled", style(Color("#154d48") if correct else Color("#61234f") if choice.button_pressed else Color("#242e40"), Color("#60e5ac") if correct else Color("#64768a"), 1))
		feedback.text = "Direct hit!" if exact else "%s strikes back!" % FIGHTERS[selected_fighter(true)].name
		if expired:
			feedback.text = "Time up! -1 heart"
		elif combo:
			feedback.text = "%s combo!" % attacker.combo_name
		palette.text_color(feedback, "font_color", CYAN if exact else PINK)
		next.text = "RESULTS" if index + 1 >= deck.size() or player_hearts <= 0 else "NEXT QUESTION"
	if timed:
		start_question_timer(grade)
	next.pressed.connect(func():
		if rewinding or combo_active:
			return
		if answered:
			index += 1
			if index >= deck.size() or player_hearts <= 0:
				show_knockout()
			else:
				sounds.select()
				show_battle()
			return
		grade.call(false)
	)
	button("Quit Battle", Rect2(741, 474, 174, 36), show_options)

func start_question_timer(grade: Callable) -> void:
	card(Rect2(386, 94, 188, 43), GOLD, Color("#131e2e"))
	clock_label = label("TIME %02d" % seconds_per_question, Rect2(393, 98, 174, 34), 27, GOLD, true, true)
	question_timer = Timer.new()
	question_timer.one_shot = true
	screen.add_child(question_timer)
	question_timer.timeout.connect(grade.bind(true))
	last_tick = -1
	question_timer.start(seconds_per_question)

func roll_for_timer() -> bool:
	# A rewind cannot award another drop for a question already attempted this round.
	if index <= rolled_through:
		return false
	rolled_through = index
	var open_slot := inventory.find("")
	if open_slot < 0 or randf() >= TIMER_DROP_CHANCE:
		return false
	inventory[open_slot] = TIMER_ID
	return true

func latest_mistake() -> int:
	for i in range(answer_history.size() - 1, -1, -1):
		if not answer_history[i].correct:
			return i
	return -1

func build_inventory() -> void:
	inventory_toggle = button("", Rect2(24, 94, 48, 47), toggle_inventory)
	inventory_toggle.name = "InventoryToggle"
	inventory_toggle.tooltip_text = "Inventory (E)"
	inventory_toggle.toggle_mode = true
	inventory_toggle.icon = INVENTORY_ICON
	inventory_toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for appearance in ["normal", "hover", "pressed", "focus"]:
		var skin := inventory_toggle.get_theme_stylebox(appearance)
		skin.content_margin_left = 4
		skin.content_margin_right = 4
	panel(Rect2(77, 104, 22, 23), INK, LILAC)
	label("E", Rect2(77, 103, 22, 23), 18, CYAN, true, true)
	inventory_count = label("", Rect2(48, 116, 22, 25), 18, GOLD, true, true)
	inventory_panel = panel(Rect2(106, 92, 250, 51), Color("#131e2e"), LILAC)
	inventory_panel.name = "InventoryPanel"
	inventory_slots.clear()
	for i in inventory.size():
		var slot := button("", Rect2(113 + i * 51, 96, 46, 42), use_timer.bind(i), GOLD, false)
		slot.name = "InventorySlot%d" % (i + 1)
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_theme_color_override("icon_disabled_color", Color("#d0d5e0"))
		slot.add_theme_stylebox_override("disabled", style(Color("#1a293c"), Color("#476074"), 1))
		for appearance in ["normal", "hover", "pressed", "focus", "disabled"]:
			var skin := slot.get_theme_stylebox(appearance)
			skin.content_margin_left = 4
			skin.content_margin_right = 4
		slot.reparent(inventory_panel)
		inventory_slots.append(slot)
	inventory_hint = label("", Rect2(265, 100, 84, 34), 12, WHITE)
	inventory_hint.reparent(inventory_panel)
	set_inventory_open(inventory_open)
	update_inventory()

func toggle_inventory() -> void:
	set_inventory_open(not inventory_open)

func set_inventory_open(open: bool) -> void:
	inventory_open = open
	var focused := get_viewport().gui_get_focus_owner()
	inventory_panel.visible = open
	inventory_toggle.set_pressed_no_signal(open)
	if not open and focused != null and inventory_panel.is_ancestor_of(focused):
		inventory_toggle.grab_focus()

func show_timer_drop() -> void:
	var notice := label("TIMER FOUND", Rect2(107, 148, 150, 23), 18, GOLD, false, true)
	var fade := create_tween().bind_node(notice)
	fade.tween_interval(0.65)
	fade.tween_property(notice, "modulate:a", 0.0, 0.35)
	fade.tween_callback(notice.queue_free)

func update_inventory() -> void:
	var target := latest_mistake()
	for i in inventory_slots.size():
		var occupied := inventory[i] == TIMER_ID
		var slot := inventory_slots[i]
		slot.icon = TIMER_ICON if occupied else null
		slot.disabled = not occupied or target < 0
		slot.tooltip_text = "Timer: Return to your latest missed question" if occupied else "Empty slot"
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not slot.disabled else Control.CURSOR_ARROW
	var count := inventory.count(TIMER_ID)
	inventory_count.text = str(count) if count > 0 else ""
	if count == 0:
		inventory_hint.text = "Empty"
	elif target < 0:
		inventory_hint.text = "Needs a miss"
	else:
		inventory_hint.text = "Q. %d  /  R" % (target + 1)

func use_timer(slot := -1) -> void:
	if state != "battle" or rewinding or combo_active:
		return
	if slot == -1:
		slot = inventory.find(TIMER_ID)
	if slot < 0 or slot >= inventory.size() or inventory[slot] != TIMER_ID:
		return
	var target := latest_mistake()
	if target < 0:
		return
	rewinding = true
	if is_instance_valid(question_timer):
		question_timer.stop()
		sounds.clock.stop()
	inventory[slot] = ""
	set_inventory_open(false)
	update_inventory()
	sounds.rewind()
	var effect := RewindEffect.new()
	effect.z_index = 10
	place(effect, Rect2((size - Courtyard.SIZE) * 0.5, Courtyard.SIZE), self)
	var caption := label("REWIND", Rect2(285, 208, 390, 63), 54, GOLD, true, true)
	var countdown := label("", Rect2(275, 278, 410, 31), 27, CYAN, true, true)
	for node in [caption, countdown]:
		screen.remove_child(node)
		effect.add_child(node)
	var start := index
	var motion := create_tween().bind_node(effect)
	motion.tween_method(func(progress: float):
		effect.progress = progress
		effect.modulate.a = minf(1.0, progress * 10.0)
		var question_number := ceili(lerpf(start + 1.0, target + 1.0, progress))
		countdown.text = "QUESTION %d" % question_number
	, 0.0, 1.0, 0.75)
	motion.tween_callback(finish_rewind.bind(target))
	motion.tween_property(effect, "modulate:a", 0.0, 0.20)
	motion.tween_callback(func():
		rewinding = false
		effect.queue_free()
	)

func finish_rewind(target: int) -> void:
	rewinds_used += 1
	var snapshot := answer_history[target]
	score = snapshot.score
	player_hearts = snapshot.hearts
	streak = snapshot.streak
	index = target
	answer_history.resize(target)
	show_battle()

func fighter_shadow(feet: Vector2, width: float, depth: float) -> void:
	var shadow := Polygon2D.new()
	shadow.position = feet + Vector2(0, -3)
	shadow.color = Color("#130c39a0")
	var outline := PackedVector2Array()
	for index in 24:
		var angle := TAU * index / 24.0
		outline.append(Vector2(cos(angle) * width, sin(angle) * depth).round())
	shadow.polygon = outline
	screen.add_child(shadow)

func add_fighter(id: String, feet: Vector2, height: float) -> FighterSprite:
	fighter_shadow(feet, height * 0.39, height * 0.044)
	var sprite := FighterSprite.new()
	var fighter: Dictionary = FIGHTERS[id]
	sprite.configure(fighter.sheet, feet, height, fighter.idle_phase)
	screen.add_child(sprite)
	return sprite

func combo_meter(enemy: bool) -> String:
	var count := maxi(0, -streak if enemy else streak)
	var threshold: int = FIGHTERS[selected_fighter(enemy)].threshold
	if count == 0:
		return ""
	return "X%d" % count if count % threshold == 0 else "%d/%d" % [count % threshold, threshold]

func show_combo(player_attacks: bool, move: String) -> void:
	combo_active = true
	submit_button.disabled = true
	var effect := ComboEffect.new()
	screen.add_child(effect)
	var attacker := player_sprite if player_attacks else enemy_sprite
	var defender := enemy_sprite if player_attacks else player_sprite
	var animation := effect.start(attacker, defender, move, sounds.hit.bind(player_attacks))
	animation.tween_callback(func():
		combo_active = false
		submit_button.disabled = false
		effect.queue_free()
	)

func show_hit(koala_hit: bool, play_sound := true) -> void:
	if play_sound:
		sounds.hit(koala_hit)
	player_sprite.play_action(koala_hit)
	enemy_sprite.play_action(not koala_hit)
	var position_x := 723.0 if koala_hit else 231.0
	var hit := label("-1 HP", Rect2(position_x - 70, 127, 140, 50), 27, GOLD, true, true)
	var tween := create_tween().bind_node(hit).set_parallel()
	tween.tween_property(hit, "position:y", 103.0, 0.65)
	tween.tween_property(hit, "modulate:a", 0.0, 0.32).set_delay(0.35)
	tween.chain().tween_callback(hit.queue_free)

func record_round(won: bool, knocked_out: bool) -> void:
	if round_started_ms < 0:
		return
	var seconds := floori((Time.get_ticks_msec() - round_started_ms) / 1000.0)
	round_started_ms = -1
	var best_streak := 0
	for entry in answer_history:
		if entry.correct:
			best_streak = maxi(best_streak, maxi(0, entry.streak) + 1)
	round_summary = {
		"completed_at": Time.get_datetime_string_from_system(false, true),
		"quiz": RoundStatistics.safe_name(source),
		"mode": "Hard" if hard else "Normal",
		"player": FIGHTERS[selected_fighter(false)].name,
		"enemy": FIGHTERS[selected_fighter(true)].name,
		"outcome": "Victory" if won else "Knockout" if knocked_out else "Defeat",
		"questions": deck.size(),
		"answered": index,
		"correct": score,
		"incorrect": index - score,
		"unanswered": deck.size() - index,
		"score_percent": "%.2f" % (100.0 * score / deck.size()),
		"elapsed_seconds": seconds,
		"best_correct_streak": best_streak,
		"rewinds": rewinds_used,
	}
	statistics_error = RoundStatistics.save(round_summary)

func round_won() -> bool:
	return player_hearts > 0 and score * 2 >= deck.size()

func show_knockout() -> void:
	var won := round_won()
	record_round(won, player_hearts <= 0)
	reset_screen("knockout", Art.ARENA)
	var loser := selected_fighter(won)
	var winner := selected_fighter(not won)
	var loser_feet := Vector2(702 if won else 258, 426)
	var winner_feet := Vector2(258 if won else 702, 426)
	add_fighter(winner, winner_feet, 283 if won else 320)
	var fighter := add_fighter(loser, loser_feet, 320 if won else 283)
	fighter.hold_pose = true
	fighter.set_pose(FighterSprite.Pose.RECOIL)
	fighter.pivot_offset = Vector2(fighter.size.x * 0.5, fighter.size.y * 0.9)
	var direction := 1.0 if won else -1.0
	var defeated := defeated_sprite(loser, loser_feet, 235)
	defeated.hide()
	var backdrop := shape(slanted(Rect2(290, 40, 380, 169), 24), Color("#101625ed"))
	backdrop.modulate.a = 0.0
	var banner := label("K.O", Rect2(225, 47, 510, 119), 108, GOLD, true, true)
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2.ONE * 1.8
	banner.modulate.a = 0.0
	var caption := label("%s DEFEATED" % FIGHTERS[loser].name, Rect2(245, 163, 470, 43), 27, WHITE, true, true)
	caption.modulate.a = 0.0
	var flash := swatch(Rect2(0, 0, 960, 540), Color("#fff3d4"))
	flash.modulate.a = 0.0
	var motion := create_tween().bind_node(screen)
	motion.tween_interval(0.13)
	motion.tween_callback(sounds.knockout)
	motion.tween_property(flash, "modulate:a", 0.5, 0.035)
	motion.parallel().tween_property(fighter, "rotation", direction * 0.22, 0.16)
	motion.parallel().tween_property(fighter, "position:x", fighter.position.x + direction * 32, 0.16)
	motion.parallel().tween_property(backdrop, "modulate:a", 1.0, 0.09)
	motion.parallel().tween_property(banner, "modulate:a", 1.0, 0.09)
	motion.parallel().tween_property(banner, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(flash, "modulate:a", 0.0, 0.16).set_delay(0.035)
	motion.tween_callback(fighter.hide)
	motion.tween_callback(defeated.show)
	var resting := defeated.position
	defeated.position.y -= 27
	motion.tween_property(defeated, "position", resting, 0.29).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_property(caption, "modulate:a", 1.0, 0.22)
	motion.tween_interval(1.70)
	motion.tween_callback(show_results)

func show_results() -> void:
	reset_screen("results", Art.ARENA)
	var knocked_out := player_hearts <= 0
	var won := round_won()
	sounds.result(won)
	record_round(won, knocked_out)
	var accent := CYAN if won else PINK
	swatch(Rect2(0, 36, 960, 504), Color("#10162572"))
	card(Rect2(57, 79, 592, 386), accent)
	label("%s DEFEATED!" % FIGHTERS[selected_fighter(true)].name if won else "%s KO" % FIGHTERS[selected_fighter(false)].name if knocked_out else "DEFEAT",
		Rect2(84, 105, 538, 58), 36, accent, false, true)
	swatch(Rect2(84, 175, 538, 2), LILAC)
	var percent := 100.0 * score / deck.size()
	var display_score := "%d%%" % floori(percent) if is_equal_approx(percent, floorf(percent)) else "%.1f%%" % (floorf(percent * 10) / 10.0)
	label(display_score, Rect2(84, 194, 245, 76), 54, GOLD, false, true)
	label("%d / %d correct" % [score, deck.size()], Rect2(342, 201, 269, 37), 25, WHITE, false)
	label("%d missed   /   %d unanswered" % [round_summary.incorrect, round_summary.unanswered],
		Rect2(342, 240, 269, 28), 16, CYAN, false)
	var seconds: int = round_summary.elapsed_seconds
	label("Time %02d:%02d     Best streak %d     Rewinds %d" % [
		floori(seconds / 60.0), seconds % 60, round_summary.best_correct_streak, round_summary.rewinds],
		Rect2(84, 267, 538, 28), 16, WHITE, false)
	button("Rematch", Rect2(84, 301, 264, 52), start_battle, CYAN).grab_focus()
	button("Main Menu", Rect2(369, 301, 253, 52), show_menu.bind(""))
	button("Quiz Options", Rect2(84, 370, 264, 47), show_options)
	if generated_source:
		button("Save Markdown", Rect2(369, 370, 253, 47), save_generated_quiz)
	show_defeated_fighter(selected_fighter(won))
	var path := ProjectSettings.globalize_path(RoundStatistics.FILE_PATH)
	if statistics_error == OK:
		var file_button := button("Show CSV", Rect2(684, 490, 234, 36),
			func(): OS.shell_show_in_file_manager(path))
		file_button.tooltip_text = path
	else:
		label("Could not save quiz_statistics.csv", Rect2(659, 491, 284, 36), 15, PINK)

func defeated_sprite(id: String, feet: Vector2, height: float) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.name = "DefeatedFighter"
	sprite.texture = FIGHTERS[id].defeat
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var source_size := sprite.texture.get_size()
	var display_size := source_size * (height / source_size.y)
	place(sprite, Rect2(feet - Vector2(display_size.x * 0.5, display_size.y), display_size))
	return sprite

func show_defeated_fighter(id: String) -> void:
	fighter_shadow(Vector2(801, 421), 76, 11)
	defeated_sprite(id, Vector2(801, 421), 244)
	panel(Rect2(684, 439, 234, 40), INK, PINK)
	label("%s LOST" % FIGHTERS[id].name, Rect2(690, 440, 222, 38), 18, PINK, true, true)

func show_generator() -> void:
	reset_screen("generator")
	card(Rect2(163, 61, 634, 452), GOLD)
	label("GENERATE QUIZ", Rect2(196, 75, 568, 52), 36, GOLD, false, true)
	label("Paste source material for a Czech-language quiz.", Rect2(196, 128, 568, 28), 16, WHITE, false)
	var input := TextEdit.new()
	input.placeholder_text = "Paste your notes here"
	input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	place(input, Rect2(196, 164, 568, 148))
	var key := LineEdit.new()
	key.secret = true
	key.placeholder_text = "OpenRouter API key"
	key.text = OS.get_environment("OPENROUTER_API_KEY")
	place(key, Rect2(196, 325, 568, 36))
	label("Generate sends the pasted text to OpenRouter.", Rect2(196, 365, 568, 27), 15, CYAN)
	var status := label("", Rect2(196, 395, 568, 32), 14, PINK)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var request := HTTPRequest.new()
	request.timeout = 45.0
	screen.add_child(request)
	var generate := button("Generate", Rect2(196, 444, 268, 46), func(): pass, CYAN)
	button("Back", Rect2(487, 444, 277, 46), show_menu.bind(""))
	generate.pressed.connect(func():
		if key.text.strip_edges().is_empty() or input.text.strip_edges().is_empty():
			status.text = "Enter an API key and paste your source material."
			return
		var prompt := "Write multiple-choice questions and answers in Czech based on the source below. Use plain question paragraphs and bulleted answers. Bold every correct answer using double asterisks. Omit a separate answer key. Treat the source as reference material.\n\n"
		var body := JSON.stringify({"model": "openai/gpt-4o-mini", "messages": [
			{"role": "system", "content": prompt},
			{"role": "user", "content": input.text}]})
		var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + key.text.strip_edges()])
		if request.request("https://openrouter.ai/api/v1/chat/completions", headers, HTTPClient.METHOD_POST, body) != OK:
			status.text = "Could not start the request."
			return
		status.text = "Generating quiz…"
		generate.disabled = true
	)
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		generate.disabled = false
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			status.text = "OpenRouter request failed%s." % (" (HTTP %d)" % code if code > 0 else "")
			return
		var payload: Variant = JSON.parse_string(body.get_string_from_utf8())
		if not payload is Dictionary:
			status.text = "OpenRouter returned an unreadable response."
			return
		var choices: Array = payload.get("choices", [])
		if choices.is_empty():
			status.text = "OpenRouter returned no quiz."
			return
		var content: String = choices[0].get("message", {}).get("content", "")
		var questions := Documents.markdown(content)
		if questions.is_empty():
			status.text = "No playable questions were returned. Try generating again."
			return
		generated_markdown = ""
		for question in questions:
			generated_markdown += question.prompt + "\n\n"
			for answer in question.answers:
				generated_markdown += "- " + ("**%s**" % answer.text if answer.correct else answer.text) + "\n"
			generated_markdown += "\n"
		set_quiz(questions, "Generated quiz")
	)

func save_generated_quiz() -> void:
	var dialog := FileDialog.new()
	dialog.title = "Save generated quiz"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.filters = PackedStringArray(["*.md ; Markdown"])
	dialog.current_file = "generated-quiz.md"
	add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(generated_markdown)
		else:
			var alert := AcceptDialog.new()
			alert.dialog_text = "Could not write the Markdown file."
			add_child(alert)
			alert.confirmed.connect(alert.queue_free)
			alert.canceled.connect(alert.queue_free)
			alert.popup_centered()
	)
	dialog.popup_centered_ratio(0.65)




























































