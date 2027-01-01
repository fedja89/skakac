extends Node
## Screens, input and sound around the simulation.

enum Screen { MENU, GAME, OVER, SCORES, OPTIONS, HELP }

const GOLD := Color("ffcf33")
const SOUNDS := {
	"jump": preload("res://assets/sounds/jump.wav"), "land": preload("res://assets/sounds/land.wav"),
	"point1": preload("res://assets/sounds/point1.wav"), "point2": preload("res://assets/sounds/point2.wav"),
	"point3": preload("res://assets/sounds/point3.wav"), "point4": preload("res://assets/sounds/point4.wav"),
	"point5": preload("res://assets/sounds/point5.wav"), "no": preload("res://assets/sounds/no.wav"), "bomb": preload("res://assets/sounds/bomb.wav"),
	"teleport": preload("res://assets/sounds/teleport.wav"), "level": preload("res://assets/sounds/level.wav"),
	"fall": preload("res://assets/sounds/fall.wav"), "click": preload("res://assets/sounds/click.wav"),
}

var scores := Scores.new()
var view: BoardView
var sim: Sim
var screen := Screen.MENU
var _ui := CanvasLayer.new()
var _panel: Control
var _confirm: Control ## the "leaving" message; the game waits while it is open
var _players := {}
var _clock := 0.0
var _quitting := false
var _bot_wait := 0.0
var _last_rank := 0
var _score_label: Label
var _level_label: Label
var _times_label: Label
var _goal_label: Label
var _bar: ProgressBar


func _ready() -> void:
	get_tree().auto_accept_quit = false
	for key: String in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = SOUNDS[key]
		player.max_polyphony = 4
		add_child(player)
		_players[key] = player
	add_child(_ui)
	_new_sim(true)
	_show(Screen.MENU)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


## Keeps the points of a running game. Sounds must end before the engine does, or Godot reports leaks.
func _quit() -> void:
	if _quitting:
		return
	_quitting = true
	if screen == Screen.GAME:
		scores.add(sim.score)
	for player: AudioStreamPlayer in _players.values():
		player.stop()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


func play(key: String) -> void:
	if scores.sound:
		var player: AudioStreamPlayer = _players[key]
		player.play()


func _new_sim(demo: bool) -> void:
	if view:
		view.queue_free()
	view = BoardView.new()
	add_child(view)
	sim = Sim.new()
	view.show_markers = not demo
	view.show_sim(sim)
	view.camera.make_current()
	_clock = 0.0
	if demo:
		view.camera.fov = 47.0
		view.camera.h_offset = -8.4 # the menu covers the left side
		sim.game_over.connect(func() -> void: _new_sim.call_deferred(true))
		return
	sim.jumped.connect(func(_a: int, _b: int) -> void: play("jump"))
	sim.landed.connect(func(_t: int) -> void: play("land"))
	sim.scored.connect(func(t: int, _p: int) -> void: play("point%d" % (sim.kind[t] + 1)))
	sim.bombed.connect(func(_t: int) -> void: play("bomb"))
	sim.teleported.connect(func(_a: int, _b: int) -> void: play("teleport"))
	sim.leveled_up.connect(_on_level_up)
	sim.game_over.connect(_on_game_over)


func _process(delta: float) -> void:
	if _confirm or _quitting:
		return
	_clock = minf(_clock + delta, 0.1)
	while _clock >= Sim.DT:
		_clock -= Sim.DT
		sim.tick()
	if screen == Screen.GAME:
		_score_label.text = "%d" % sim.score
		_level_label.text = "Level %d" % sim.level
		_times_label.text = "Points ×%d" % sim.level
		_goal_label.text = "Next level at %d" % sim.next_level_score()
		_bar.max_value = sim.level_goal()
		_bar.value = lerpf(_bar.value, sim.level_points, 1.0 - exp(-12.0 * delta))
	elif screen != Screen.OVER and sim.phase == Sim.Phase.IDLE:
		_bot_wait -= delta
		if _bot_wait < 0.0:
			_bot_wait = 0.5
			var t := Bot.choose(sim)
			if t >= 0:
				sim.jump(t)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _confirm:
			_stay()
		elif screen == Screen.GAME:
			_ask_to_leave()
		elif screen != Screen.MENU:
			_go_menu()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if screen == Screen.GAME:
			var t := view.tile_at(event.position)
			if t >= 0 and sim.phase == Sim.Phase.IDLE and not sim.jump(t):
				play("no")


func _on_level_up(level: int) -> void:
	play("level")
	var text := "LEVEL %d" % level
	if level == Sim.HINT_LEVELS + 1:
		text += "\nNo more hints!"
	var label := _label(text, 90, GOLD)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(label)
	var tween := label.create_tween()
	tween.tween_interval(0.7 if sim.hints() else 1.1)
	tween.tween_property(label, "modulate:a", 0.0, 0.4)
	tween.tween_callback(label.queue_free)


func _on_game_over() -> void:
	play("fall")
	_last_rank = scores.add(sim.score)
	_show(Screen.OVER)


func _start() -> void:
	_new_sim(false)
	_show(Screen.GAME)


func _ask_to_leave() -> void:
	if _confirm:
		return
	_confirm = ColorRect.new()
	# Nearly opaque, so that pausing does not give free time to study the board.
	(_confirm as ColorRect).color = Color(0.02, 0.08, 0.09, 0.96)
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(_confirm)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 36)
	center.add_child(box)
	box.add_child(_label("Leaving game now will save your points as is.", 34))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	for button: Button in [_button("OK", _go_menu), _button("Cancel", _stay)]:
		button.custom_minimum_size = Vector2(200, 60)
		row.add_child(button)


func _stay() -> void:
	_confirm.queue_free()
	_confirm = null
	_clock = 0.0


func _go_menu() -> void:
	if screen in [Screen.GAME, Screen.OVER]:
		if screen == Screen.GAME:
			scores.add(sim.score)
		_new_sim(true)
	_show(Screen.MENU)


func _show(next: Screen) -> void:
	screen = next
	_confirm = null
	if _panel:
		_panel.queue_free()
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_panel)
	if next == Screen.GAME:
		_build_hud()
		return
	if next == Screen.MENU:
		_build_menu()
		return
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.08, 0.09, 0.7 if next == Screen.OVER else 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)
	match next:
		Screen.OVER:
			box.add_child(_label("GAME OVER", 80, GOLD))
			box.add_child(_label("%d points, level %d" % [sim.score, sim.level], 40))
			if _last_rank == 1:
				box.add_child(_label("New best score!", 30, GOLD))
			elif _last_rank > 1:
				box.add_child(_label("Number %d on your top list" % _last_rank, 30, GOLD))
			box.add_child(_gap(16))
			box.add_child(_button("Play again", _start))
			box.add_child(_button("Menu", _go_menu))
		Screen.SCORES:
			box.add_child(_label("HIGH SCORES", 70, GOLD))
			for i in Scores.KEEP:
				var text := "%d.   %s" % [i + 1, str(scores.top[i]) if i < scores.top.size() else "–"]
				box.add_child(_label(text, 40))
			box.add_child(_gap(16))
			box.add_child(_button("Back", _go_menu))
		Screen.OPTIONS:
			box.add_child(_label("OPTIONS", 70, GOLD))
			var toggle := _button("Sound: %s" % ("on" if scores.sound else "off"), Callable())
			toggle.pressed.connect(func() -> void:
				scores.sound = not scores.sound
				scores.save()
				toggle.text = "Sound: %s" % ("on" if scores.sound else "off"))
			box.add_child(toggle)
			box.add_child(_button("Back", _go_menu))
		Screen.HELP:
			box.add_child(_label("HOW TO PLAY", 70, GOLD))
			box.add_child(_label("You are a chess knight. Click or tap a glowing tile to jump.\nA tile sinks while you stand on it, so choose quickly.\nFill the bar to reach the next level and get a new board.\nTiles sink faster on every level, and after level %d the glow\ndisappears: then you must know the knight's moves yourself!" % Sim.HINT_LEVELS, 26))
			box.add_child(_gap(8))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			grid.add_theme_constant_override("h_separation", 20)
			grid.add_theme_constant_override("v_separation", 12)
			for line: Array in [[4, "Points: 1 to 5, multiplied by your level"], [5, "Bomb: knocks down all tiles around it"], [6, "Teleport: throws you onto a random tile"]]:
				var icon := TextureRect.new()
				icon.texture = BoardView.FACES[line[0]]
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.custom_minimum_size = Vector2(64, 64)
				grid.add_child(icon)
				var text := _label(line[1], 26)
				text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				grid.add_child(text)
			box.add_child(grid)
			box.add_child(_gap(8))
			box.add_child(_button("Back", _go_menu))


func _build_menu() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(0.02, 0.08, 0.09, 0.95))
	fade.set_color(1, Color(0.02, 0.08, 0.09, 0.0))
	fade.set_offset(0, 0.3)
	fade.set_offset(1, 0.62)
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(shade)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	box.offset_left = 64
	box.offset_right = 490
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	box.add_child(_title())
	box.add_child(_left(_label("Keep jumping. Every tile you touch sinks.", 22, Color("b9d6da"))))
	box.add_child(_gap(20))
	var start := _button("Play", _start)
	start.custom_minimum_size = Vector2(340, 76)
	start.add_theme_font_size_override("font_size", 36)
	start.add_theme_stylebox_override("normal", _flat(GOLD, 16))
	start.add_theme_stylebox_override("hover", _flat(Color("ffe07a"), 16))
	start.add_theme_stylebox_override("pressed", _flat(Color("d9a917"), 16))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		start.add_theme_color_override(state, Color("2b2000"))
	var buttons: Array[Button] = [
		start, _button("How to play", _show.bind(Screen.HELP)),
		_button("High scores", _show.bind(Screen.SCORES)), _button("Options", _show.bind(Screen.OPTIONS)),
	]
	if not OS.has_feature("web"):
		buttons.append(_button("Quit", _quit))
	for button in buttons:
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if button != start:
			button.custom_minimum_size = Vector2(340, 52)
			button.add_theme_font_size_override("font_size", 24)
			button.add_theme_stylebox_override("normal", _flat(Color(0.09, 0.33, 0.37, 0.75), 12))
		box.add_child(button)
	if not scores.top.is_empty():
		box.add_child(_gap(4))
		box.add_child(_left(_label("Your best: %d" % scores.top[0], 24, GOLD)))


## The name written on the game's own tiles, which dip one after another.
func _title() -> Control:
	var title := Control.new()
	title.custom_minimum_size = Vector2(414, 92)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var faces := [Color("35c759"), Color("3ccbe8"), Color("f0524a"), Color("d957d6"), Color("ffcf33"), Color("ff9a3c")]
	for i in 6:
		var style := _flat(faces[i], 14)
		style.border_color = BoardView.SIDES[i]
		style.border_width_bottom = 9
		var tile := Panel.new()
		tile.add_theme_stylebox_override("panel", style)
		tile.position = Vector2(i * 70, 0)
		tile.size = Vector2(64, 74)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var letter := _label("SKAKAC"[i], 48, Color("0b2226"))
		letter.add_theme_constant_override("outline_size", 0)
		letter.size = Vector2(64, 65)
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tile.add_child(letter)
		title.add_child(tile)
		var tween := tile.create_tween().set_loops()
		tween.tween_interval(0.6 + i * 0.28)
		tween.tween_property(tile, "position:y", 14.0, 0.3).set_trans(Tween.TRANS_SINE)
		tween.tween_property(tile, "position:y", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
		tween.tween_interval(2.4 - i * 0.28)
	return title


func _left(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func _build_hud() -> void:
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bar.offset_bottom = 14
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("background", _flat(Color(0, 0, 0, 0.4), 0))
	_bar.add_theme_stylebox_override("fill", _flat(GOLD, 0))
	_panel.add_child(_bar)
	var box := VBoxContainer.new()
	box.position = Vector2(32, 36)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_score_label = _label("0", 76, GOLD)
	_level_label = _label("", 34)
	_times_label = _label("", 26)
	_goal_label = _label("", 26)
	for label: Label in [_score_label, _level_label, _times_label, _goal_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(label)
	var menu := _button("Menu", _ask_to_leave)
	menu.custom_minimum_size = Vector2(130, 56)
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu.offset_left = -162
	menu.offset_right = -32
	menu.offset_top = 36
	menu.offset_bottom = 92
	_panel.add_child(menu)


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("06181b"))
	label.add_theme_constant_override("outline_size", maxi(6, size / 8))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(320, 60)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 28)
	button.add_theme_stylebox_override("normal", _flat(Color("17545e"), 14))
	button.add_theme_stylebox_override("hover", _flat(Color("20707d"), 14))
	button.add_theme_stylebox_override("pressed", _flat(Color("0f3c44"), 14))
	button.pressed.connect(play.bind("click"))
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _gap(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


func _flat(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style
