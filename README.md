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

## What is better than in 2014

| | 2014 | Now |
|---|---|---|
| Difficulty | the same on every level | tiles sink faster on every level |
| Legal moves | never shown | glow on levels 1 to 3, then you are on your own |
| Teleport | never reached the last row and column, and could freeze the game | reaches every tile, no freeze |
| Speed | depended on the frame rate | the same on every computer |
| Start of a level | could be a teleport | always a safe tile, with time to think |
| Leaving a game | points were lost | points are saved, also when the window is closed |
| Art and sound | partly from asset stores | all made for this game, with soft, calm sounds |
| Menu | a spinning knight on a wooden chessboard | a demo game plays next to it, and there is a How to play page |

### The bot that would not fall

Before changing the difficulty, a simple bot played 1,000 games with the original 2014 rules (bugs fixed).
After 10 minutes it was **still alive in 719 of them**, so the original never really got harder.

With the new difficulty the same bot still survives 694 of 1,000. It picks a move within a third of a
second and needs no hints. Can you beat it?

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
