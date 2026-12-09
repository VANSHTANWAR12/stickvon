extends CanvasLayer

const INK := Color("#0b1324")
const LINE := Color("#2c4261")
const CYAN := Color("#64e9fa")
const PINK := Color("#ff629d")
const WHITE := Color("#edf6ff")
const MUTED := Color("#a1b3c9")
const MAX_CALLOUTS := 4
const Profile := preload("res://arcade_profile.gd")
const Arena := preload("res://arena_fx.gd")

var game: Node
var root: Control
var backdrop: ColorRect
var panel: PanelContainer
var content: VBoxContainer
var hud: Control
var intensity: ProgressBar
var p1_charge: ProgressBar
var p2_charge: ProgressBar
var touch_root: Node2D
var title_label: Label
var capture_action: StringName = &""
var capture_button: Button
var previous_panel := "home"
var callouts: Array[Label] = []

func _ready() -> void:
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	hud = Control.new()
	root.add_child(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intensity = meter(hud, Vector2(436, 83), Vector2(280, 5), PINK)
	p1_charge = meter(hud, Vector2(35, 89), Vector2(135, 4), CYAN)
	p2_charge = meter(hud, Vector2(982, 89), Vector2(135, 4), PINK)
	var pause_button := button("Ⅱ  Pause", game.toggle_pause)
	pause_button.position = Vector2(719, 608)
	pause_button.custom_minimum_size = Vector2(82, 31)
	pause_button.add_theme_font_size_override("font_size", 14)
	pause_button.focus_mode = Control.FOCUS_NONE
	hud.add_child(pause_button)
	touch_root = Node2D.new()
	hud.add_child(touch_root)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		make_touch_controls()

func _process(_delta: float) -> void:
	if is_instance_valid(title_label) and not game.profile.values.reduced_motion:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1050.0)
		title_label.modulate = Color.WHITE.lerp(CYAN, pulse * 0.31)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"match_pause"):
		game.toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"restart") and not game.demo and not game.paused:
		game.start_match(game.mode, game.solo)
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if capture_action == &"" or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if key != KEY_ESCAPE:
		for action in Profile.ACTIONS:
			if action == capture_action:
				continue
			for bound in InputMap.action_get_events(action):
				if bound is InputEventKey and bound.physical_keycode == key:
					capture_button.text = "Key already used. Try another."
					get_viewport().set_input_as_handled()
					return
		game.profile.bind_key(capture_action, key)
		game.update_control_hints()
		_save()
	capture_button.text = _key_text(capture_action)
	capture_action = &""
	get_viewport().set_input_as_handled()

func close_panel() -> void:
	capture_action = &""
	title_label = null
	if is_instance_valid(backdrop):
		backdrop.hide()
		backdrop.queue_free()
	hud.visible = not game.demo and not game.game_over and not game.paused

func build_panel(heading: String, caption: String, wide: bool = false) -> VBoxContainer:
	close_panel()
	hud.hide()
	backdrop = ColorRect.new()
	backdrop.color = Color(0.014, 0.025, 0.049, 0.42 if game.demo else 0.75)
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	panel.position = Vector2(48, 40) if not wide else Vector2(242, 42)
	panel.size = Vector2(460, 568) if not wide else Vector2(668, 564)
	panel.add_theme_stylebox_override("panel", style(INK, LINE, 14, 1, 23))
	backdrop.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	panel.add_child(layout)
	title_label = label(heading, 42 if heading.begins_with("PONG") else 36, WHITE)
	layout.add_child(title_label)
	if not caption.is_empty():
		layout.add_child(label(caption, 16, MUTED))
	var rule := HSeparator.new()
	layout.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	layout.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	scroll.add_child(content)
	if not game.profile.values.reduced_motion:
		panel.modulate.a = 0.0
		create_tween().tween_property(panel, "modulate:a", 1.0, 0.23)
	return content

func open_home() -> void:
	previous_panel = "home"
	var page := build_panel("PONG / OVERDRIVE", "")
	add_button(page, "Play Solo", func(): game.start_match("Overdrive", true), true)
	add_button(page, "Local Multiplayer", func(): game.start_match("Local Multiplayer", false))
	add_button(page, "Game Modes", open_modes)
	add_button(page, "Arena Selection", open_arenas)
	add_button(page, "Customization", open_customization)
	add_button(page, "Statistics", open_statistics)
	add_button(page, "Settings", open_settings)
	add_button(page, "Exit", game.quit_game)

func open_modes() -> void:
	var page := build_panel("GAME MODES", "Choose how you want to play.", true)
	var descriptions := [
		"Traditional first-to-target Pong against the CPU",
		"Charged shots and collectible power-ups",
		"Clear 8 waves before the CPU wins 3 points",
		"Random modifiers activate throughout the match",
		"Beat 3 opponents with different abilities",
		"Two players on one keyboard or touchscreen",
		"Train against the CPU without a score limit"
	]
	for i in range(game.MODES.size()):
		var next: String = game.MODES[i]
		var action := add_button(page, next + "   /   " + descriptions[i],
			func(): game.start_match(next, next != "Local Multiplayer"), i == 0)
		action.tooltip_text = descriptions[i]
	add_button(page, "Back", open_home)

func open_arenas() -> void:
	var page := build_panel("ARENAS", "Select a theme to preview it behind the menu.", true)
	for i in range(Arena.NAMES.size()):
		var index := i
		var selected: bool = int(game.profile.values.theme) == i
		var item := add_button(page, Arena.NAMES[i] + ("   ✓" if selected else ""),
			func():
				game.profile.values.theme = index
				game.apply_profile()
				_save()
				open_arenas(), selected)
		item.add_theme_color_override("font_color", Arena.PALETTES[i][2])
	add_button(page, "Back", open_home)

func open_customization() -> void:
	var page := build_panel("CUSTOMIZATION", "Player names, colors, and match rules", true)
	text_field(page, "Player 1 name", "name1")
	text_field(page, "Player 2 name", "name2")
	color_field(page, "Player 1 paddle", "paddle1")
	color_field(page, "Player 2 paddle", "paddle2")
	color_field(page, "Ball core", "ball_color")
	selection(page, "Arena", "theme", Arena.NAMES)
	selection(page, "AI difficulty", "difficulty", ["Easy", "Normal", "Hard", "Expert", "Impossible"])
	slider(page, "Winning score", "win_score", 3, 21, 1)
	slider(page, "Starting ball speed", "ball_speed", 280, 700, 10)
	toggle(page, "Ball trails", "trail")
	toggle(page, "Impact effects", "impacts")
	toggle(page, "Power-ups", "powers")
	toggle(page, "Dash", "dash")
	add_button(page, "Back", open_home, true)

func open_settings() -> void:
	var page := build_panel("SETTINGS", "Audio, display, and accessibility", true)
	slider(page, "Master volume", "master", 0, 1, 0.05)
	slider(page, "Music volume", "music", 0, 1, 0.05)
	slider(page, "Sound effects", "sfx", 0, 1, 0.05)
	if not OS.has_feature("mobile"):
		toggle(page, "Fullscreen", "fullscreen")
		selection(page, "Window resolution", "resolution", ["1152 × 648", "1280 × 720", "1600 × 900", "1920 × 1080"])
	toggle(page, "VSync", "vsync")
	slider(page, "Frame rate limit", "fps", 30, 144, 6)
	slider(page, "Screen shake", "shake", 0, 1, 0.05)
	selection(page, "Particle quality", "particles", ["Off", "Low", "High"])
	slider(page, "Glow intensity", "glow", 0, 1.5, 0.05)
	toggle(page, "CRT scanlines", "crt")
	toggle(page, "Chromatic effects", "chromatic")
	toggle(page, "Reduced motion", "reduced_motion")
	toggle(page, "Reduced flashing", "reduced_flashing")
	toggle(page, "Slow motion on critical saves", "slowmo")
	add_button(page, "Remap Keys", open_keys)
	add_button(page, "Back", open_pause if game.paused else open_home, true)

func open_keys() -> void:
	var page := build_panel("KEY BINDINGS", "Select an action, then press a key. Esc cancels capture.", true)
	for action in Profile.ACTIONS:
		var key: StringName = action
		var row := setting_row(page, Profile.ACTIONS[key])
		var item := Button.new()
		item.text = _key_text(key)
		item.custom_minimum_size.x = 170
		row.add_child(item)
		item.pressed.connect(func():
			if is_instance_valid(capture_button) and capture_action != &"":
				capture_button.text = _key_text(capture_action)
			capture_button = item
			capture_action = key
			item.text = "Press a key…")
	add_button(page, "Back", open_settings, true)

func open_statistics() -> void:
	var page := build_panel("STATISTICS", "Career totals", true)
	var totals: Dictionary = game.profile.totals
	for pair in [["Matches completed", totals.matches], ["Player 1 wins", totals.wins], ["Paddle returns", totals.hits],
			["Longest rally", totals.best], ["Power-ups collected", totals.powers]]:
		stat_line(page, pair[0], str(pair[1]))
	add_button(page, "Back", open_home, true)

func open_pause() -> void:
	var page := build_panel("PAUSED", game.mode, true)
	add_button(page, "Resume", game.toggle_pause, true)
	add_button(page, "Restart Match", func(): game.start_match(game.mode, game.solo))
	add_button(page, "Settings", open_settings)
	add_button(page, "Main Menu", game.show_menu)

func open_results() -> void:
	var headline := "DEFEAT" if game.solo and game.winner == 2 else "VICTORY"
	var victor: String = ("CPU" if game.solo else str(game.profile.values.name2)) if game.winner == 2 else str(game.profile.values.name1)
	var page := build_panel(headline, "%s wins   /   %s   /   %02d–%02d" % [victor, game.mode, game.p1_score, game.p2_score], true)
	title_label.add_theme_color_override("font_color", PINK if game.winner == 2 else CYAN)
	for pair in [["Total hits", game.hits], ["Longest rally", game.best_rally], ["Highest speed", int(game.max_speed)],
			["Perfect returns", game.perfect_returns], ["Power-ups collected", game.powers_collected],
			["Dashes", game.dashes], ["Match time", "%02d:%02d" % [int(game.elapsed) / 60, int(game.elapsed) % 60]]]:
		stat_line(page, pair[0], str(pair[1]))
	add_button(page, "Rematch", func(): game.start_match(game.mode, game.solo), true)
	add_button(page, "Main Menu", game.show_menu)

func update_hud() -> void:
	intensity.value = game.arena.intensity
	p1_charge.value = game.player1.charge
	p2_charge.value = game.player2.charge
	p1_charge.visible = game.player1.charge_enabled
	p2_charge.visible = game.player2.charge_enabled
	touch_root.visible = hud.visible
	if touch_root.get_child_count() >= 8:
		for i in range(4, 8):
			touch_root.get_child(i).visible = not game.solo

func impact_callout(value: String, point: Vector2, color: Color, emphasis: bool = false) -> void:
	if not hud.visible:
		return
	if callouts.size() >= MAX_CALLOUTS:
		var oldest: Label = callouts.pop_front()
		oldest.queue_free()

	var word := label(value, 34 if emphasis else 25, color.lerp(WHITE, 0.35))
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.add_theme_color_override("font_outline_color", INK)
	word.add_theme_constant_override("outline_size", 8)
	hud.add_child(word)
	callouts.append(word)
	word.size = word.get_combined_minimum_size()
	word.pivot_offset = word.size * 0.5
	var offset_y := -52.0 if point.y > 185.0 else 35.0
	var origin := Vector2(
		clampf(point.x - word.size.x * 0.5, 76.0, 1076.0 - word.size.x),
		clampf(point.y + offset_y, 112.0, 555.0 - word.size.y))
	word.position = origin

	var tween := word.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	if game.profile.values.reduced_motion:
		tween.tween_interval(0.62)
	else:
		word.scale = Vector2.ONE * 0.62
		word.rotation = -0.10 if point.x < 576.0 else 0.10
		tween.tween_property(word, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(word, "rotation", 0.0, 0.20)
		tween.parallel().tween_property(word, "position", origin + Vector2(0, -17), 0.65)
	tween.tween_property(word, "modulate:a", 0.0, 0.21)
	tween.tween_callback(func():
		callouts.erase(word)
		word.queue_free())

func clear_callouts() -> void:
	for word in callouts:
		word.hide()
		word.queue_free()
	callouts.clear()

func add_button(page: VBoxContainer, title: String, action: Callable, primary: bool = false) -> Button:
	var item := button(title, action, primary)
	page.add_child(item)
	if primary:
		item.grab_focus.call_deferred()
	return item

func button(title: String, action: Callable, primary: bool = false) -> Button:
	var item := Button.new()
	item.text = title
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.custom_minimum_size = Vector2(0, 43)
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		item.add_theme_stylebox_override("normal", button_style(Color("#15334a"), CYAN))
	item.pressed.connect(func():
		game.arcade_audio.play(&"select")
		action.call())
	item.focus_entered.connect(func(): game.arcade_audio.play(&"nav"))
	return item

func label(value: String, point_size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_color_override("font_color", color)
	item.add_theme_font_size_override("font_size", point_size)
	return item

func stat_line(page: VBoxContainer, title: String, value: String) -> void:
	var row := setting_row(page, title)
	row.add_child(label(value, 19, CYAN))

func setting_row(page: VBoxContainer, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 34
	var name := label(title, 16, MUTED)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	page.add_child(row)
	return row

func toggle(page: VBoxContainer, title: String, key: String) -> void:
	var row := setting_row(page, title)
	var item := CheckButton.new()
	item.button_pressed = game.profile.values.get(key, false)
	item.toggled.connect(func(value: bool): _change(key, value))
	row.add_child(item)

func slider(page: VBoxContainer, title: String, key: String, minimum: float, maximum: float, step: float) -> void:
	var row := setting_row(page, title)
	var item := HSlider.new()
	item.custom_minimum_size.x = 160
	item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.min_value = minimum
	item.max_value = maximum
	item.step = step
	item.value = float(game.profile.values[key])
	var value_label := label("", 15, WHITE)
	value_label.custom_minimum_size.x = 52
	var format := "%3d%%" if maximum <= 1.5 else "%4d"
	var multiplier := 100.0 if maximum <= 1.5 else 1.0
	value_label.text = format % roundi(item.value * multiplier)
	item.value_changed.connect(func(value: float):
		value_label.text = format % roundi(value * multiplier)
		_change(key, value))
	row.add_child(item)
	row.add_child(value_label)

func selection(page: VBoxContainer, title: String, key: String, labels: Array) -> void:
	var row := setting_row(page, title)
	var item := OptionButton.new()
	item.custom_minimum_size.x = 170
	for option in labels:
		item.add_item(option)
	item.select(int(game.profile.values[key]))
	item.item_selected.connect(func(value: int): _change(key, value))
	row.add_child(item)

func text_field(page: VBoxContainer, title: String, key: String) -> void:
	var row := setting_row(page, title)
	var item := LineEdit.new()
	item.custom_minimum_size.x = 170
	item.max_length = 14
	item.text = game.profile.values[key]
	item.text_changed.connect(func(value: String): _change(key, value))
	row.add_child(item)

func color_field(page: VBoxContainer, title: String, key: String) -> void:
	var row := setting_row(page, title)
	var item := ColorPickerButton.new()
	item.custom_minimum_size.x = 100
	item.edit_alpha = false
	item.color = game.profile.values[key]
	item.color_changed.connect(func(value: Color): _change(key, value))
	row.add_child(item)

func _key_text(action: StringName) -> String:
	var entries := InputMap.action_get_events(action)
	return entries[0].as_text().replace(" (Physical)", "").replace(" - Physical", "") if not entries.is_empty() else "Unbound"

func control_hint(player: int, charge: bool, dash: bool) -> String:
	var keys := [_key_text(StringName("p%d_up" % player)), _key_text(StringName("p%d_down" % player))]
	var description := "%s / %s  MOVE" % keys
	if dash:
		description += "   %s  DASH" % _key_text(StringName("p%d_dash" % player))
	if charge:
		description += "   %s  CHARGE" % _key_text(StringName("p%d_charge" % player))
	return description

func _change(key: String, value: Variant) -> void:
	game.profile.values[key] = value
	if key in ["master", "music", "sfx", "fullscreen", "resolution", "vsync", "fps"]:
		game.profile.apply_settings(get_window())
	else:
		game.apply_profile()
	_save()

func _save() -> void:
	var error: Error = game.profile.save_profile()
	if error != OK:
		push_warning("Could not save Pong Overdrive settings: " + error_string(error))

func meter(parent: Control, at: Vector2, dimensions: Vector2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = at
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", style(Color("#243550"), LINE, 2, 0, 0))
	bar.add_theme_stylebox_override("fill", style(color, color, 2, 0, 0))
	parent.add_child(bar)
	bar.size = dimensions
	return bar

func make_touch_controls() -> void:
	var points := [Vector2(90, 477), Vector2(90, 558), Vector2(168, 558), Vector2(168, 477)]
	var keys := ["up", "down", "dash", "charge"]
	var captions := ["↑", "↓", "DASH", "CHG"]
	for player in range(1, 3):
		for index in range(4):
			var item := TouchScreenButton.new()
			var shape := CircleShape2D.new()
			shape.radius = 34.0
			item.shape = shape
			item.action = "p%d_%s" % [player, keys[index]]
			item.position = points[index] if player == 1 else Vector2(1152.0 - points[index].x, points[index].y)
			item.texture_normal = touch_texture(Color(CYAN if player == 1 else PINK, 0.23))
			item.texture_pressed = touch_texture(Color(CYAN if player == 1 else PINK, 0.62))
			item.position -= Vector2(34, 34)
			var mark := label(captions[index], 17, WHITE)
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mark.size = Vector2(68, 68)
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			item.add_child(mark)
			touch_root.add_child(item)

func touch_texture(color: Color) -> ImageTexture:
	var image := Image.create_empty(68, 68, false, Image.FORMAT_RGBA8)
	for y in range(68):
		for x in range(68):
			var distance := Vector2(x - 33.5, y - 33.5).length()
			if distance < 33.0:
				image.set_pixel(x, y, color if distance < 31.0 else Color(color, 0.78))
	return ImageTexture.create_from_image(image)

func make_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 17
	result.set_color("font_color", "Button", WHITE)
	result.set_color("font_hover_color", "Button", CYAN)
	result.set_color("font_focus_color", "Button", CYAN)
	result.set_stylebox("normal", "Button", button_style(Color("#111e34"), LINE))
	result.set_stylebox("hover", "Button", button_style(Color("#1a2d46"), CYAN))
	result.set_stylebox("pressed", "Button", button_style(Color("#254662"), CYAN))
	result.set_stylebox("focus", "Button", style(Color.TRANSPARENT, CYAN, 7, 2, 0))
	return result

func button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := style(fill, border, 7, 1, 12)
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	return box

func style(fill: Color, border: Color, radius: int, thickness: int, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(thickness)
	box.set_corner_radius_all(radius)
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(edge, padding)
	return box
