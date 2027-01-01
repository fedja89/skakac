# Skakac

**Keep jumping. Every tile you touch sinks.**

You are a chess knight on an 8x8 board. Jump the way a knight does, collect points, and choose
your next tile before the one under you is gone.

![A game in progress](docs/game.png)

## The story

*Skakač* ("jumper") is the Serbian name of the chess knight. I made the first version in 2014 as a
faculty project in Unity 4.5. The source code was lost, but the Android build survived. On the first
day of 2027 its rules, tile odds and physics values were read back from that build, and the game was
remade in Godot with new code, art and sound, together with Claude.

## How to play

- Click or tap a tile that is a knight's move away.
- A tile sinks while you stand on it. Sinking tiles can still be jumped on, if you dare.
- **1 to 5**: points, multiplied by your level.
- **Bomb**: knocks down all the tiles around it.
- **Teleport**: throws you onto a random tile.
- Fill the bar to reach the next level and get a new board.
- Tiles sink faster on every level. Legal moves glow on levels 1 to 3; after that you are on your own.

## Download

Linux (x86_64): get `skakac-linux.tar.gz` from the [latest release](https://github.com/fedja89/skakac/releases/latest),
unpack it and run `skakac.x86_64`. Nothing to install.

## Run it from source

Open the folder in [Godot 4.8](https://godotengine.org) and press F5.

## Tests

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/bot_games.gd -- 0 50
```

`scripts/sim.gd` holds the whole game without graphics, so the tests play the real rules.
`dev/make_assets.py` draws the tiles and synthesises the sounds.

## License

[MIT](LICENSE), for the code, art and sounds.
