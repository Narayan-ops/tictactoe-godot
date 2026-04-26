# Technical Documentation — Tic Tac Toe (Godot 4)

**Author:** Narayan Sharan — [@Narayan-ops](https://github.com/Narayan-ops)
**Engine:** Godot 4.x Standard
**Language:** GDScript
**Deployment:** itch.io (web export)

---

## Architecture overview

The project uses Godot's scene system with one Autoload singleton for global state. Three scenes handle distinct phases of the game. The singleton (`GameState`) persists across scene changes so data like scores, round number, and the active WebSocket connection are never lost.

```
Menu.tscn
    ↓ (mode selected)
Lobby.tscn          ← only for online mode
    ↓ (both players connected)
Game.tscn           ← all three modes converge here
    ↓ (menu button)
Menu.tscn
```

---

## File reference

### `GameState.gd` — Autoload Singleton

**Purpose:** Global store for all data that needs to survive scene changes.
**Registered as:** `GameState` in Project → Settings → Autoload

| Variable | Type | Description |
|---|---|---|
| `vs_computer` | bool | True if playing against AI |
| `score_x` | int | X's cumulative score |
| `score_o` | int | O's cumulative score |
| `round_num` | int | Current round number, starts at 1 |
| `is_online` | bool | True when in an online match |
| `my_role` | String | "X" or "O" — this player's role in online mode |
| `my_nick` | String | This player's nickname from Lobby |
| `opp_nick` | String | Opponent's nickname received via WebSocket |
| `room_code` | String | The 4-letter room code for the current online session |
| `socket` | WebSocketPeer | Live WebSocket connection, passed from Lobby to Game |

**Methods:**

`reset_scores()` — resets `score_x`, `score_o`, and `round_num` to defaults. Called when returning to the main menu so a fresh session always starts clean.

---

### `Menu.gd`

**Purpose:** Handles the main menu screen. Sets the game mode in GameState and navigates to the correct next scene.

**Node it attaches to:** Root `Control` node of `Menu.tscn`

**Key behaviour:**
- Calls `GameState.reset_scores()` on `_ready()` so every visit to the menu wipes the previous session's scores
- Sets `GameState.is_online = false` for both local modes before scene change, ensuring online networking code in Game.gd never runs for local games

**Functions:**

| Function | Description |
|---|---|
| `_ready()` | Connects all button signals |
| `_on_two_player()` | Sets vs_computer=false, is_online=false, loads Game.tscn |
| `_on_vs_computer()` | Sets vs_computer=true, is_online=false, loads Game.tscn |
| `_on_online()` | Sets vs_computer=false, loads Lobby.tscn |

---

### `Lobby.gd`

**Purpose:** Handles online room creation and joining before the game starts. Manages the WebSocket connection lifecycle up until both players are confirmed, then hands the live socket to GameState and loads Game.tscn.

**Node it attaches to:** Root `Control` node of `Lobby.tscn`

**External dependency:** PieSocket (free WebSocket relay at piesocket.com). The API key and cluster are constants at the top of the file.

**How room codes work:**
The room code (e.g. `XKQZ`) is used directly as the PieSocket channel name with a prefix: `ttt-XKQZ`. Both players connect to the same channel. No database or backend is involved — if two players connect to the same channel name, they are in the same room.

**Connection flow:**

```
Host clicks Create Room
    → generates random 4-letter code
    → connects WebSocket to channel "ttt-CODE"
    → waits

Joiner enters code, clicks Join Room
    → connects WebSocket to channel "ttt-CODE"
    → sends { type: "join", nick: "..." }

Host receives "join" message
    → stores opponent nickname
    → sends { type: "confirm", nick: "..." }
    → calls _start_game()

Joiner receives "confirm" message
    → stores opponent nickname
    → calls _start_game()

Both players:
    → GameState.socket = socket
    → load Game.tscn
```

**Key design decision:** The socket is assigned to `GameState.socket` and then set to `null` in Lobby before the scene changes. This prevents Lobby's `_process()` from closing the socket when the scene unloads, because Godot calls `free()` on scene nodes during change.

**Functions:**

| Function | Description |
|---|---|
| `_on_create()` | Generates code, sets role to X, connects WebSocket |
| `_on_join()` | Validates code input, sets role to O, connects WebSocket |
| `_connect_to_room(code)` | Builds PieSocket URL and opens WebSocketPeer connection |
| `_process(_delta)` | Polls socket every frame, reads incoming packets |
| `_on_socket_open()` | Host waits silently; joiner sends join message |
| `_on_message(msg)` | Routes join/confirm messages to start the game |
| `_start_game()` | Finalises GameState, passes socket, changes scene |
| `_generate_code()` | Returns random 4-letter string from safe character set |
| `_set_status(msg, tone)` | Updates status label with colour coding (good/bad/dim) |

---

### `Game.gd`

**Purpose:** Core game logic. Handles all three modes (local 2-player, vs computer, online) from a single script. Mode-specific behaviour is gated behind `GameState.is_online` and `GameState.vs_computer` checks.

**Node it attaches to:** Root `Control` node of `Game.tscn`

**Board representation:**
The board is a flat Array of 9 strings. Index 0 is top-left, index 8 is bottom-right:
```
0 | 1 | 2
3 | 4 | 5
6 | 7 | 8
```
Empty cell = `""`, placed cell = `"X"` or `"O"`.

**Constants:**

`WIN_LINES` — array of 8 triplets, each representing a winning combination by board index:
```gdscript
const WIN_LINES = [
    [0,1,2],[3,4,5],[6,7,8],  # rows
    [0,3,6],[1,4,7],[2,5,8],  # columns
    [0,4,8],[2,4,6]            # diagonals
]
```

`COLOR_GOLD`, `COLOR_DIM`, `COLOR_PILL_ON`, `COLOR_PILL_OFF` — Color constants used throughout UI updates to keep colours consistent without magic values.

**Turn management:**
- `current` holds whose turn it is (`"X"` or `"O"`)
- In online mode, `is_my_turn` (bool) gates cell input — only the player whose role matches `current` can place
- Round alternation: `current = "O" if GameState.round_num % 2 == 0 else "X"` — even rounds start with O, odd with X

**Functions:**

| Function | Description |
|---|---|
| `_ready()` | Initialises board, connects signals, sets up nick labels, triggers AI if it goes first |
| `_on_cell_pressed(idx)` | Entry point for all player input. Validates move, calls _make_move, triggers AI or sends online move |
| `_make_move(idx, player)` | Places mark, runs tween animation, checks win/draw, switches turn |
| `_check_winner()` | Iterates WIN_LINES, returns winning player string or "" |
| `_get_win_line()` | Returns the winning line array for highlight purposes |
| `_highlight_win_line()` | Applies gold modulate and pulse tween to winning cells |
| `_board_full()` | Returns true if no empty cells remain |
| `_ai_pick()` | Returns best cell index for AI move |
| `_find_move(line, player)` | Checks if a line has 2 of player + 1 empty, returns empty index |
| `_setup_nick_labels()` | Sets pill nickname labels based on mode and roles |
| `_update_ui()` | Updates status text, round label, scores, pill styles |
| `_update_pills()` | Dynamically creates StyleBoxFlat for active/inactive pill |
| `_end_game(result)` | Sets game_over, shows Play Again, updates scores and colours |
| `_reset()` | Resets board for next round without going to menu |
| `_go_menu()` | Closes socket if online, resets online state, loads Menu.tscn |
| `_process(_delta)` | Polls GameState.socket every frame in online mode |
| `_on_online_message(msg)` | Handles move/rematch/disconnect messages from opponent |
| `_send_online(data)` | Sends a JSON message through GameState.socket |
| `_set_board_input(enabled)` | Enables/disables empty cells — used during AI thinking delay |

**AI logic detail (`_ai_pick`):**

The AI evaluates moves in strict priority order:
1. Check every WIN_LINE for a position where AI has 2 marks and 1 empty — take it (win)
2. Check every WIN_LINE for a position where opponent has 2 marks and 1 empty — take it (block)
3. Take center (index 4) if empty
4. Take a random available corner (indices 0, 2, 6, 8)
5. Take any remaining empty cell at random

`_find_move(line, player)` is the helper that checks a single line for the win/block condition. It counts how many of `player`'s marks are in the line and tracks the one empty cell. If count is 2 and there is exactly one empty cell, it returns that index.

**Online message protocol:**

All messages are JSON objects sent as text over WebSocket.

| Message | Sender | Fields | Description |
|---|---|---|---|
| `move` | Either player | `type`, `cell` (int) | Opponent made a move at cell index |
| `rematch` | Either player | `type` | Opponent accepted play again |
| `disconnect` | Either player | `type` | Player is leaving — end the game |

---

## UI system

### Theme
No global `.tres` theme file is used. All styling is applied per-node via **Theme Overrides** in the Inspector. This was intentional — it keeps styling explicit and visible without requiring knowledge of Godot's theme inheritance system.

### Fonts
| Font file | Used on |
|---|---|
| `BebasNeue-Regular.ttf` | Title labels, cell buttons, score numbers |
| `DMSans-Regular.ttf` | Subtitle, status, round, nick labels |
| `DMSans-Medium.ttf` | Menu and action buttons |
| `NotoSans-Regular.ttf` | Symbol labels (✕ ◯) — covers Unicode that Bebas Neue misses |

### Pill system
The score pills (X pill and O pill) use dynamically generated `StyleBoxFlat` resources created in `_update_pills()` every time the turn changes. The active player's pill gets a gold border and faint gold background. The inactive pill gets a dark border and near-black background. This approach was chosen over pre-made styles because it allows runtime colour changes without needing multiple theme override slots.

### Colour palette
| Colour | Hex | Used for |
|---|---|---|
| Background | `#0d0d0f` | All scene backgrounds |
| Off-white | `#f0ede6` | X marks, primary text |
| Gold | `#e8c96a` | O marks, active pill, win state, highlights |
| Mid-grey | `#555555` | Status text, inactive labels |
| Dark border | `#2a2a30` | Inactive pills, input borders |
| Dark hover | `#17171a` | Button/cell hover state |

---

## Deployment

**Platform:** itch.io
**Export type:** Godot Web Export (HTML5)
**Live URL:** https://devnarayan0.itch.io/tictactoe-godot

**Critical itch.io settings required for Godot 4:**
- SharedArrayBuffer support → **ON** (Godot 4 WASM requires this)
- Automatically start on page load → ON
- Fullscreen button → ON

**Why itch.io over GitHub Pages:**
GitHub Pages does not send the COOP/COEP HTTP headers that Godot 4's web export requires for SharedArrayBuffer. itch.io sets these headers automatically.

---

## Known limitations

- Online multiplayer requires both players to be connected simultaneously — there is no reconnection after a disconnect
- Room codes are not validated server-side — if two separate pairs accidentally generate the same code at the same time they would end up in the same channel (extremely unlikely with the character set used)
- PieSocket free tier has message limits — suitable for testing and low traffic but not for large scale use
- Online mode might have some bug project was deployed before intensive testing of online mode
