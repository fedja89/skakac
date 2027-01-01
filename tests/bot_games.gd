extends SceneTree
## godot --headless --path . --script res://tests/bot_games.gd -- <first seed> <games>
## Plays whole games (up to 3 minutes each) and looks for broken states.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args.size() > 0 else 0
	var games := int(args[1]) if args.size() > 1 else 50
	var bad := 0
	var alive := 0
	var sum := 0
	for g in range(first, first + games):
		var s := Sim.new(g)
		for n in 60 * 180:
			if s.phase == Sim.Phase.OVER:
				break
			if s.phase == Sim.Phase.IDLE and n % 30 == 0:
				var t := Bot.choose(s)
				if t >= 0:
					s.jump(t)
			s.tick()
			if not is_finite(s.pos.y) or s.pos.y > 20.0 or s.at < 0 or s.at > 63:
				bad += 1
				printerr("FAIL: broken state, seed ", g)
				break
		if s.phase != Sim.Phase.OVER:
			alive += 1
		sum += s.score
	print("seeds %d+%d: average score %d, alive after 3 min %d, broken %d" % [first, games, sum / games, alive, bad])
	quit(1 if bad else 0)
