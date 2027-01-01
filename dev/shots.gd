extends SceneTree
## Plays with real mouse clicks and saves screenshots: --script res://dev/shots.gd -- <folder>

var main: Node
var out := OS.get_cmdline_user_args()[0]


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child.call_deferred(main)
	_run.call_deferred()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func press(text: String) -> void:
	for b: Button in main._panel.find_children("*", "Button", true, false):
		if b.text.begins_with(text):
			await click(b.get_global_rect().get_center())
			return
	printerr("FAIL: no button ", text)


func expect(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)


func key_escape() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	await process_frame


func _leave_test() -> void:
	await press("Play")
	await wait(0.4)
	main.sim.score = 77
	main.sim.jump(main.sim.legal_targets()[0])
	await wait(0.3)
	var points: int = main.sim.score
	await press("Menu")
	var before: Vector3 = main.sim.pos
	await wait(1.0)
	await shot("leave")
	expect(main._confirm != null and main.sim.pos == before, "message opens and the game waits")
	await click(Vector2(640, 200))
	expect(main.sim.pos == before, "clicks do not reach the board")
	await press("Cancel")
	await wait(0.3)
	expect(main.screen == main.Screen.GAME and main.sim.pos != before and main.scores.top.is_empty(), "Cancel continues, nothing saved")
	await key_escape()
	expect(main._confirm != null, "Esc opens the message")
	await key_escape()
	expect(main._confirm == null and main.screen == main.Screen.GAME, "Esc again cancels")
	await press("Menu")
	await press("OK")
	expect(main.screen == main.Screen.MENU and main.scores.top == [points], "OK saves the points and opens the menu")
	await press("Play")
	await wait(0.3)
	main.sim.score = 500
	print("waiting for the window to be closed")
	while not main._quitting:
		await process_frame
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	expect(Scores.new("user://shots.cfg").top == [500, points], "closing the window saves the points once")
	DirAccess.remove_absolute("user://shots.cfg")


func _run() -> void:
	main.scores = Scores.new("user://shots.cfg")
	await wait(1.5)
	await shot("menu")
	if OS.get_cmdline_user_args().has("menu"):
		main.scores.add(1234)
		main._show(main.Screen.MENU)
		await wait(1.2)
		await shot("menu_best")
		root.size = Vector2i(1024, 768)
		await wait(1.0)
		await shot("menu_4x3")
		DirAccess.remove_absolute("user://shots.cfg")
		await press("Quit")
		return
	if OS.get_cmdline_user_args().has("leave"):
		await _leave_test()
		return
	await press("How to play")
	await wait(0.3)
	await shot("help")
	await press("Back")
	await wait(0.2)
	await press("Play")
	await wait(0.6)
	await shot("start")
	var jumps := 0
	main.sim.leveled_up.connect(func(l: int) -> void:
		print("level-up seen: ", l)
		await wait(0.3)
		await shot("level"))
	var misses := 0
	while jumps < 7 and main.screen == main.Screen.GAME:
		if main.sim.phase == Sim.Phase.IDLE:
			var t := Bot.choose(main.sim)
			if t >= 0:
				var xz := Sim.tile_xz(t)
				await click(main.view.camera.unproject_position(Vector3(xz.x, main.sim.tile_y[t] + 0.25, xz.y)))
				if main.sim.at == t:
					jumps += 1
				else:
					misses += 1
				if jumps == 4:
					main.sim.level = 3
					main.sim.level_points = 179
				if jumps in [2, 4, 6]:
					await wait(0.35)
					await shot("air%d" % jumps)
					await wait(1.3)
					await shot("play%d" % jumps)
		await process_frame
	print("jumps %d, missed clicks %d, score %d, level %d" % [jumps, misses, main.sim.score, main.sim.level])
	while main.screen == main.Screen.GAME:
		await process_frame
	await wait(0.5)
	await shot("over")
	await press("Menu")
	await wait(0.2)
	await press("High scores")
	await wait(0.2)
	await shot("scores")
	DirAccess.remove_absolute("user://shots.cfg")
	await press("Back")
	await wait(0.2)
	await press("Quit")
