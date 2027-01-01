class_name Bot
extends RefCounted
## Simple player for the menu background and the automated tests.


static func choose(sim: Sim) -> int:
	var best := -1
	var best_value := -INF
	for t in sim.legal_targets():
		var value := sim.tile_y[t] * 3.0
		match sim.kind[t]:
			Sim.Kind.BOMB: value -= 6.0
			Sim.Kind.TELEPORT: value -= 2.0
			_: value += sim.kind[t]
		for n in Sim.knight_targets(t):
			if sim.tile_y[n] > -1.0:
				value += 0.8
		if value > best_value:
			best_value = value
			best = t
	return best
