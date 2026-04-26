# Tic Tac Toe — Godot 4

**IEEE JUSB Recruitments 2026 — Task B**
**Author:** Narayan Sharan — [@Narayan-ops](https://github.com/Narayan-ops)
**Live Demo:** [devnarayan0.itch.io/tictactoe-godot](https://devnarayan0.itch.io/tictactoe-godot)

---

## What is this

A fully functional Tic Tac Toe game built in **Godot 4**, exported as a web game and deployed on itch.io. Built as a submission for IEEE JUSB Recruitments 2026 (Task B — Cypher).

### Features
- **Two Player** — local hotseat mode
- **vs Computer** — AI opponent that wins, blocks, and plays smart
- **Online Multiplayer** — play over the internet with a 4-letter room code, no signup required
- Round tracking with alternating first-move
- Persistent score across rounds
- Win highlight animation, pop animation on cell place
- Clean dark UI with gold accent theme, custom fonts (Bebas Neue + DM Sans)

---

## Screenshots



---

## How to run locally

### Requirements
- [Godot 4.x Standard](https://godotengine.org/download) (not .NET)
- No other dependencies

### Steps
```bash
git clone https://github.com/Narayan-ops/tictactoe-godot.git
```
1. Open Godot → **Import** → select the cloned folder → **Import & Edit**
2. Press **F5** to run
3. Main scene is `res://scenes/Menu.tscn`

### For web export
1. Editor → Export → Manage Export Templates → Download
2. Project → Export → Web → Export Project
3. Upload the export folder as a zip to itch.io
4. Enable **SharedArrayBuffer** on itch.io (required for Godot 4 web)

---

## Project structure

```
TicTacToe/
├── scenes/
│   ├── Menu.tscn        # Main menu — mode selection
│   ├── Lobby.tscn       # Online multiplayer lobby — room code UI
│   └── Game.tscn        # Game board — all three modes run here
├── scripts/
│   ├── GameState.gd     # Autoload singleton — global state
│   ├── Menu.gd          # Menu screen logic
│   ├── Lobby.gd         # Online room creation and joining
│   └── Game.gd          # Core game logic, AI, online networking
├── fonts/
│   ├── BebasNeue-Regular.ttf
│   ├── DMSans-Regular.ttf
│   ├── DMSans-Medium.ttf
│   └── NotoSans-Regular.ttf
└── export/              # Web export output (not tracked in git)
```

---

## Game logic overview

### Win detection
All 8 winning combinations are stored as a constant array of index triplets. After every move, all 8 lines are checked against the board array.

```gdscript
const WIN_LINES = [
    [0,1,2],[3,4,5],[6,7,8],  # rows
    [0,3,6],[1,4,7],[2,5,8],  # columns
    [0,4,8],[2,4,6]            # diagonals
]
```

### AI logic
The AI follows a strict priority order — it never plays randomly unless forced:
1. **Win** — take a winning move if available
2. **Block** — block the opponent's winning move
3. **Center** — take cell 4 if free
4. **Corner** — take a random available corner
5. **Random** — pick any remaining empty cell

### Online multiplayer
Uses [PieSocket](https://piesocket.com) as a free WebSocket relay. No backend server is needed. The room code is used as the channel name — both players connect to the same channel and exchange JSON messages for moves, rematches, and disconnects. All networking code runs inside GDScript using Godot's built-in `WebSocketPeer`.

---

## AI usage disclosure

As required by the task brief, here is an honest breakdown:

| What | Who |
|---|---|
| Scene structure and node trees | AI assisted (scaffolding) |
| Theme styling, StyleBoxFlat setup | HEAVILY AI guided, manually applied by me node by node |
| `WIN_LINES` constant and win detection loop | **Me** — understood and written myself |
| `_ai_pick()` priority logic (win/block/center/corner/random) | **Me** — designed and written myself |
| Turn alternation and round tracking | **Me** |
| `_update_pills()` dynamic StyleBox swapping | **Me** — written myself after understanding the pattern |
| Tween animations (pop on place, pulse on win) | **Me** |
| WebSocket relay architecture (PieSocket approach) | **ME** but ai helped in bug fixes |
| `Lobby.gd` WebSocket connection and message handling | AI assisted with boilerplate, I modified and debugged |
| `_on_online_message()` in Game.gd | **Me** — written myself |
| Deployment setup (itch.io, SharedArrayBuffer) | **ME** |

The core game logic — win detection, AI move picking, turn management — was written and is fully understood by me. AI was used primarily for Godot-specific boilerplate (node paths, export settings) and the networking architecture which I had not worked with before.


---

## License
MIT — free to use and modify.
