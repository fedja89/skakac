extends SceneTree
## godot --headless --path . --script res://tests/run_tests.gd

var failed := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func settle(s: Sim, limit := 600) -> void:
	for i in limit:
		if s.phase == Sim.Phase.IDLE or s.phase == Sim.Phase.OVER:
			return
		s.tick()


func plain(at: int, k := Sim.Kind.ONE) -> Sim:
	var s := Sim.new(1)
	s.at = at
	s.rebuild()
	s.kind.fill(k)
	return s


func _initialize() -> void:
	check(Sim.knight_targets(0) == [10, 17] or Sim.knight_targets(0).size() == 2, "corner has 2 moves")
	check(Sim.knight_targets(27).size() == 8, "centre has 8 moves")
	var total := 0
	for t in 64:
		total += Sim.knight_targets(t).size()
		for n in Sim.knight_targets(t):
			check(Sim.knight_targets(n).has(t), "moves are symmetric")
	check(total == 336, "336 knight moves in total")
	check(Sim.neighbours(0).size() == 3 and Sim.neighbours(3).size() == 5 and Sim.neighbours(27).size() == 8, "neighbours")

	var s := plain(0)
	for i in 600:
		s.tick()
	check(s.tile_y[0] == 0.0 and s.phase == Sim.Phase.IDLE, "first tile waits for the player")
	check(not s.jump(1) and not s.jump(0) and not s.jump(63), "illegal jumps refused")
	check(s.loose[1] == 0, "illegal click does not loosen")
	check(s.jump(10) and s.score == 1, "legal jump scores")
	check(not s.jump(20), "no second jump in the air")
	var ticks := 0
	while s.phase != Sim.Phase.IDLE and ticks < 999:
		s.tick()
		ticks += 1
	print("jump locked for %.2f s" % (ticks * Sim.DT))
	check(s.tile_y[10] < 0.0, "tile sinks under the knight")
	var sink := 0
	while s.phase != Sim.Phase.OVER and sink < 9999:
		s.tick()
		sink += 1
	print("time to jump again before falling: %.2f s" % (sink * Sim.DT))
	check(s.phase == Sim.Phase.OVER, "waiting loses the game")
	check(s.legal_targets().is_empty() and not s.jump(20), "no moves after the end")

	for k in 5:
		s = plain(0, k)
		s.level = 3
		s.jump(10)
		check(s.score == (k + 1) * 3, "points times level")

	s = plain(0)
	s.level_points = 59
	s.score = 59
	check(s.next_level_score() == 60, "target of level 1")
	s.jump(10)
	check(s.level == 2 and s.pending_level and s.next_level_score() == 180, "level 2 needs 180 in total")
	settle(s)
	check(not s.pending_level and s.tile_y[10] == 0.0 and s.loose[10] == 0, "board rebuilt after landing")

	s = plain(0)
	s.kind[17] = Sim.Kind.BOMB
	s.jump(17)
	for n in Sim.neighbours(17):
		check(s.loose[n] == 1 and s.tile_v[n] == -4.0, "bomb drops neighbours")
	check(s.score == 0 and s.loose[63] == 0, "bomb gives nothing, far tiles stay")
	s = plain(13)
	s.kind[7] = Sim.Kind.BOMB
	s.at = 13
	s.kind[7] = Sim.Kind.BOMB
	s.at = 22
	s.jump(7)
	check(s.loose[6] == 1 and s.loose[14] == 1 and s.loose[15] == 1 and s.loose[8] == 0, "corner bomb does not wrap")

	var last := INF
	for l: int in [1, 2, 3, 4, 5, 8, 11, 20]:
		s = plain(0)
		s.level = l
		s.jump(10)
		settle(s)
		var left := 0
		while s.phase != Sim.Phase.OVER:
			s.tick()
			left += 1
		print("level %d: %.2f s to choose, hints %s" % [l, left * Sim.DT, s.hints()])
		check(left <= last and left > 60, "less time on higher levels, but over 1 s")
		check(s.hints() == (l <= 3), "hints end after level 3")
		last = left
	check(Sim.new(1).weight() == 1.0, "level 1 keeps the 2014 speed")

	var seen := {}
	for i in 3000:
		s = plain(0)
		s.rng.seed = i
		s.kind[10] = Sim.Kind.TELEPORT
		for t in 32:
			s.tile_y[t] = -5.0
		s.tile_y[10] = 0.0
		s.at = 10
		s._teleport()
		seen[s.at] = true
		check(s.at >= 32, "teleport avoids sunk tiles")
	check(seen.size() == 32, "teleport reaches every free tile")
	s = plain(0)
	s.kind[0] = Sim.Kind.TELEPORT
	s.tile_y.fill(-5.0)
	s._teleport()
	check(s.at == 0, "teleport without free tiles does not hang")

	var counts := PackedInt32Array()
	counts.resize(7)
	for i in 170000:
		counts[s.random_kind()] += 1
	for k in 7:
		check(absf(counts[k] / 10000.0 - Sim.WEIGHTS[k]) < 0.15, "tile odds")

	var file := "user://test_scores.cfg"
	DirAccess.remove_absolute(file)
	var sc := Scores.new(file)
	check([sc.add(10), sc.add(30), sc.add(20), sc.add(20), sc.add(5), sc.add(1), sc.add(0), sc.add(40)] == [1, 1, 2, 3, 5, 0, 0, 1], "ranks")
	check(Scores.new(file).top == [40, 30, 20, 20, 10], "scores saved in order")
	DirAccess.remove_absolute(file)

	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
