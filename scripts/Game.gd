extends Control

# Game.gd
# Core game logic — handles turns, win detection, AI, online multiplayer, and UI.
# Board is a flat 9-element array: "" = empty, "X" = X, "O" = O.

const WIN_LINES = [
	[0,1,2],[3,4,5],[6,7,8],
	[0,3,6],[1,4,7],[2,5,8],
	[0,4,8],[2,4,6]
]

const COLOR_GOLD     = Color(0.910, 0.788, 0.416)
const COLOR_DIM      = Color(0.533, 0.533, 0.533)
const COLOR_PILL_ON  = Color(0.910, 0.788, 0.416, 0.08)
const COLOR_PILL_OFF = Color(0.051, 0.051, 0.059)

var board      : Array  = []
var current    : String = "X"
var game_over  : bool   = false
var is_my_turn : bool   = false

@onready var cells       = $ColorRect/CenterContainer/VBoxContainer/PanelContainer/GridContainer.get_children()
@onready var status_lbl  = $ColorRect/CenterContainer/VBoxContainer/StatusLabel
@onready var round_lbl   = $ColorRect/CenterContainer/VBoxContainer/PillRow/RoundLabel
@onready var play_again  = $ColorRect/CenterContainer/VBoxContainer/HBoxContainer/PlayAgainButton
@onready var menu_btn    = $ColorRect/CenterContainer/VBoxContainer/HBoxContainer/MenuButton
@onready var pill_x      = $ColorRect/CenterContainer/VBoxContainer/PillRow/PillX
@onready var pill_o      = $ColorRect/CenterContainer/VBoxContainer/PillRow/PillO
@onready var lbl_x_score = $ColorRect/CenterContainer/VBoxContainer/PillRow/PillX/VBoxContainer/HBoxContainer/LabelXScore
@onready var lbl_o_score = $ColorRect/CenterContainer/VBoxContainer/PillRow/PillO/VBoxContainer/HBoxContainer/LabelOScore
@onready var lbl_x_nick  = $ColorRect/CenterContainer/VBoxContainer/PillRow/PillX/VBoxContainer/LabelXNick
@onready var lbl_o_nick  = $ColorRect/CenterContainer/VBoxContainer/PillRow/PillO/VBoxContainer/LabelONick

func _ready() -> void:
	board     = ["","","","","","","","",""]
	game_over = false
	current   = "O" if GameState.round_num % 2 == 0 else "X"

	play_again.visible = false
	menu_btn.visible   = true

	play_again.pressed.connect(_reset)
	menu_btn.pressed.connect(_go_menu)
	for i in range(9):
		cells[i].pressed.connect(_on_cell_pressed.bind(i))

	if GameState.is_online:
		is_my_turn = (GameState.my_role == "X")

	_setup_nick_labels()
	_update_ui()

	if GameState.vs_computer and current == "O":
		_set_board_input(false)
		status_lbl.text = "Computer thinking…"
		await get_tree().create_timer(0.4).timeout
		_make_move(_ai_pick(), "O")
		_set_board_input(true)

# ── Player input ──────────────────────────────────────────────
func _on_cell_pressed(idx: int) -> void:
	if game_over or board[idx] != "":
		return
	if GameState.is_online and not is_my_turn:
		return
	_make_move(idx, current)
	if GameState.is_online:
		is_my_turn = false
		_send_online({ "type": "move", "cell": idx })
	elif not game_over and GameState.vs_computer and current == "O":
		_set_board_input(false)
		status_lbl.text = "Computer thinking…"
		await get_tree().create_timer(0.4).timeout
		_make_move(_ai_pick(), "O")
		_set_board_input(true)

func _set_board_input(enabled: bool) -> void:
	for cell in cells:
		if board[cells.find(cell)] == "":
			cell.disabled = not enabled

# ── Core move ─────────────────────────────────────────────────
func _make_move(idx: int, player: String) -> void:
	board[idx]          = player
	cells[idx].text     = player
	cells[idx].disabled = true

	var tween = create_tween()
	cells[idx].pivot_offset = Vector2(44, 44)
	tween.tween_property(cells[idx], "scale", Vector2(1.2, 1.2), 0.08)
	tween.tween_property(cells[idx], "scale", Vector2(1.0, 1.0), 0.12)

	var winner = _check_winner()
	if winner != "":
		await get_tree().create_timer(0.15).timeout
		_highlight_win_line()
		_end_game(winner)
	elif _board_full():
		_end_game("draw")
	else:
		current = "O" if current == "X" else "X"
		_update_ui()

# ── Win detection ─────────────────────────────────────────────
func _check_winner() -> String:
	for line in WIN_LINES:
		var a = board[line[0]]
		if a != "" and a == board[line[1]] and a == board[line[2]]:
			return a
	return ""

func _get_win_line() -> Array:
	for line in WIN_LINES:
		var a = board[line[0]]
		if a != "" and a == board[line[1]] and a == board[line[2]]:
			return line
	return []

func _highlight_win_line() -> void:
	var line = _get_win_line()
	for idx in line:
		cells[idx].modulate = COLOR_GOLD
		var tween = create_tween().set_loops(3)
		tween.tween_property(cells[idx], "scale", Vector2(1.1, 1.1), 0.15)
		tween.tween_property(cells[idx], "scale", Vector2(1.0, 1.0), 0.15)

func _board_full() -> bool:
	return board.all(func(c): return c != "")

# ── Nick labels ───────────────────────────────────────────────
func _setup_nick_labels() -> void:
	if GameState.is_online:
		# Show (You) tag so player always knows which pill is theirs
		# regardless of which symbol they are this round
		if GameState.my_role == "X":
			lbl_x_nick.text = GameState.my_nick + " (You)"
			lbl_o_nick.text = GameState.opp_nick
		else:
			lbl_x_nick.text = GameState.opp_nick
			lbl_o_nick.text = GameState.my_nick + " (You)"
	else:
		lbl_x_nick.text = "Player 1"
		lbl_o_nick.text = "Player 2" if not GameState.vs_computer else "Computer"

# ── AI ────────────────────────────────────────────────────────
func _ai_pick() -> int:
	for line in WIN_LINES:
		var idx = _find_move(line, "O")
		if idx != -1: return idx
	for line in WIN_LINES:
		var idx = _find_move(line, "X")
		if idx != -1: return idx
	if board[4] == "": return 4
	var corners = [0, 2, 6, 8].filter(func(i): return board[i] == "")
	if corners.size() > 0:
		return corners[randi() % corners.size()]
	var empty = range(9).filter(func(i): return board[i] == "")
	return empty[randi() % empty.size()]

func _find_move(line: Array, player: String) -> int:
	var count = 0
	var empty = -1
	for i in line:
		if board[i] == player:
			count += 1
		elif board[i] == "":
			empty = i
	return empty if count == 2 else -1

# ── UI ────────────────────────────────────────────────────────
func _update_ui() -> void:
	status_lbl.text  = current + "'s turn"
	round_lbl.text   = "Round %d" % GameState.round_num
	lbl_x_score.text = str(GameState.score_x)
	lbl_o_score.text = str(GameState.score_o)
	_update_pills()

func _update_pills() -> void:
	var sx = StyleBoxFlat.new()
	sx.corner_radius_top_left     = 20
	sx.corner_radius_top_right    = 20
	sx.corner_radius_bottom_left  = 20
	sx.corner_radius_bottom_right = 20
	sx.content_margin_left        = 14
	sx.content_margin_right       = 14
	sx.content_margin_top         = 8
	sx.content_margin_bottom      = 8
	sx.border_width_left          = 1
	sx.border_width_right         = 1
	sx.border_width_top           = 1
	sx.border_width_bottom        = 1

	var so = sx.duplicate()

	if current == "X":
		sx.bg_color     = COLOR_PILL_ON
		sx.border_color = COLOR_GOLD
		so.bg_color     = COLOR_PILL_OFF
		so.border_color = Color(0.165, 0.165, 0.188)
	else:
		so.bg_color     = COLOR_PILL_ON
		so.border_color = COLOR_GOLD
		sx.bg_color     = COLOR_PILL_OFF
		sx.border_color = Color(0.165, 0.165, 0.188)

	pill_x.add_theme_stylebox_override("panel", sx)
	pill_o.add_theme_stylebox_override("panel", so)

func _end_game(result: String) -> void:
	game_over          = true
	play_again.visible = true

	if result == "draw":
		status_lbl.text = "It's a draw!"
		status_lbl.add_theme_color_override("font_color", COLOR_DIM)
	else:
		status_lbl.text = result + " wins!"
		status_lbl.add_theme_color_override("font_color", COLOR_GOLD)
		if result == "X":
			GameState.score_x += 1
		else:
			GameState.score_o += 1

	GameState.round_num += 1
	lbl_x_score.text = str(GameState.score_x)
	lbl_o_score.text = str(GameState.score_o)

func _reset() -> void:
	board     = ["","","","","","","","",""]
	game_over = false
	current   = "O" if GameState.round_num % 2 == 0 else "X"

	play_again.visible = false
	status_lbl.add_theme_color_override("font_color", COLOR_DIM)

	for cell in cells:
		cell.text     = ""
		cell.disabled = false
		cell.modulate = Color(1, 1, 1)
		cell.scale    = Vector2(1, 1)

	_update_ui()

	if GameState.vs_computer and current == "O":
		_set_board_input(false)
		status_lbl.text = "Computer thinking…"
		await get_tree().create_timer(0.4).timeout
		_make_move(_ai_pick(), "O")
		_set_board_input(true)

func _go_menu() -> void:
	if GameState.is_online and GameState.socket != null:
		_send_online({ "type": "disconnect" })
		GameState.socket.close()
		GameState.socket    = null
		GameState.is_online = false
	get_tree().change_scene_to_file("res://scenes/Menu.tscn")

# ── Online networking ─────────────────────────────────────────

func _process(_delta: float) -> void:
	if not GameState.is_online or GameState.socket == null:
		return
	GameState.socket.poll()
	while GameState.socket.get_available_packet_count() > 0:
		var raw    = GameState.socket.get_packet().get_string_from_utf8()
		var parsed = JSON.parse_string(raw)
		if parsed != null:
			_on_online_message(parsed)

func _on_online_message(msg: Dictionary) -> void:
	match msg.get("type", ""):
		"move":
			var idx = int(msg.get("cell", -1))
			if idx >= 0 and idx < 9:
				_make_move(idx, current)
				is_my_turn = true
		"rematch":
			_reset()
			is_my_turn = (GameState.my_role == "X")
		"disconnect":
			game_over          = true
			status_lbl.text    = "Opponent disconnected."
			play_again.visible = false

func _send_online(data: Dictionary) -> void:
	if GameState.socket and GameState.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		GameState.socket.send_text(JSON.stringify(data))
