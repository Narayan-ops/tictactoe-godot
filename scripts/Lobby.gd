extends Control

# Lobby.gd
# Handles online room creation and joining.
# Host creates a room and gets a 4-letter code to share with their opponent.
# Joiner types the code to connect.
# Uses PieSocket as a free WebSocket relay — all logic stays inside Godot.
# Once both players confirm, loads Game.tscn automatically.

# ── PieSocket credentials ─────────────────────────────────────
# Sign up free at piesocket.com, paste your values below
const API_KEY = "OESlO73LvwXwiFHdPbfafsZAisJW6iSugYbZ94uN"
const CLUSTER = "free.blr2"

# ── Internal state ────────────────────────────────────────────
var socket         : WebSocketPeer = null
var room_code      : String = ""
var is_host        : bool   = false
var connected      : bool   = false
var opponent_ready : bool   = false

@onready var nick_input      = $ColorRect/CenterContainer/VBoxContainer/NickInput
@onready var create_btn      = $ColorRect/CenterContainer/VBoxContainer/CreateButton
@onready var or_label        = $ColorRect/CenterContainer/VBoxContainer/OrLabel
@onready var code_input      = $ColorRect/CenterContainer/VBoxContainer/CodeInput
@onready var join_btn        = $ColorRect/CenterContainer/VBoxContainer/JoinButton
@onready var room_code_label = $ColorRect/CenterContainer/VBoxContainer/RoomCodeLabel
@onready var status_label    = $ColorRect/CenterContainer/VBoxContainer/StatusLabel
@onready var back_btn        = $ColorRect/CenterContainer/VBoxContainer/BackButton

func _ready() -> void:
	room_code_label.visible = false
	create_btn.pressed.connect(_on_create)
	join_btn.pressed.connect(_on_join)
	back_btn.pressed.connect(_on_back)

# ── Create room ───────────────────────────────────────────────
func _on_create() -> void:
	is_host           = true
	room_code         = _generate_code()
	GameState.my_role = "X"
	GameState.my_nick = nick_input.text.strip_edges()
	if GameState.my_nick == "":
		GameState.my_nick = "Player 1"

	room_code_label.visible = true
	room_code_label.text    = "Your code:  " + room_code
	_set_status("Waiting for opponent to join…", "dim")
	_disable_inputs()
	_connect_to_room(room_code)

# ── Join room ─────────────────────────────────────────────────
func _on_join() -> void:
	is_host           = false
	room_code         = code_input.text.strip_edges().to_upper()
	GameState.my_role = "O"
	GameState.my_nick = nick_input.text.strip_edges()
	if GameState.my_nick == "":
		GameState.my_nick = "Player 2"

	if room_code.length() != 4:
		_set_status("Please enter a valid 4-letter code.", "bad")
		return

	_set_status("Connecting…", "dim")
	_disable_inputs()
	_connect_to_room(room_code)

# ── WebSocket connect ─────────────────────────────────────────
func _connect_to_room(code: String) -> void:
	var channel = "ttt-" + code
	var url     = "wss://%s.piesocket.com/v3/%s?api_key=%s&notify_self=0" \
				  % [CLUSTER, channel, API_KEY]
	socket = WebSocketPeer.new()
	var err = socket.connect_to_url(url)
	if err != OK:
		_set_status("Could not connect. Check your internet.", "bad")
		_enable_inputs()
		socket = null

# ── Poll every frame ──────────────────────────────────────────
func _process(_delta: float) -> void:
	if socket == null:
		return

	socket.poll()

	match socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not connected:
				connected = true
				_on_socket_open()
			while socket.get_available_packet_count() > 0:
				var raw    = socket.get_packet().get_string_from_utf8()
				var parsed = JSON.parse_string(raw)
				if parsed != null:
					_on_message(parsed)

		WebSocketPeer.STATE_CLOSED:
			if not opponent_ready:
				_set_status("Connection lost. Please try again.", "bad")
				_enable_inputs()
				socket   = null
				connected = false

# ── Socket opened ─────────────────────────────────────────────
func _on_socket_open() -> void:
	if is_host:
		_set_status("Room ready! Share this code: " + room_code, "good")
	else:
		_send({ "type": "join", "nick": GameState.my_nick })
		_set_status("Waiting for host to confirm…", "dim")

# ── Handle incoming messages ───────────────────────────────────
func _on_message(msg: Dictionary) -> void:
	match msg.get("type", ""):

		"join":
			# Only host handles this — joiner just entered the room
			if is_host:
				GameState.opp_nick = msg.get("nick", "Opponent")
				_send({ "type": "confirm", "nick": GameState.my_nick })
				_start_game()

		"confirm":
			# Only joiner handles this — host confirmed, both ready
			if not is_host:
				GameState.opp_nick = msg.get("nick", "Opponent")
				_start_game()

# ── Launch game ───────────────────────────────────────────────
func _start_game() -> void:
	opponent_ready       = true
	GameState.is_online  = true
	GameState.room_code  = room_code
	GameState.reset_scores()

	# Hand the live socket to GameState so Game.gd can use it
	# Set to null here so Lobby doesn't close it when this scene unloads
	GameState.socket = socket
	socket           = null

	get_tree().change_scene_to_file("res://scenes/Game.tscn")

# ── Helpers ───────────────────────────────────────────────────
func _send(data: Dictionary) -> void:
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(data))

func _set_status(msg: String, tone: String = "dim") -> void:
	status_label.text = msg
	match tone:
		"good":
			status_label.add_theme_color_override("font_color", Color(0.910, 0.788, 0.416))  # gold
		"bad":
			status_label.add_theme_color_override("font_color", Color(0.8, 0.3, 0.3))        # red
		_:
			status_label.add_theme_color_override("font_color", Color(0.333, 0.333, 0.333))  # dim

func _disable_inputs() -> void:
	create_btn.disabled = true
	join_btn.disabled   = true
	code_input.editable = false
	nick_input.editable = false

func _enable_inputs() -> void:
	create_btn.disabled = false
	join_btn.disabled   = false
	code_input.editable = true
	nick_input.editable = true

func _generate_code() -> String:
	# 4-letter random code, skips look-alike characters (0/O, 1/I)
	const CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var code = ""
	for i in range(4):
		code += CHARS[randi() % CHARS.length()]
	return code

func _on_back() -> void:
	if socket != null:
		socket.close()
	get_tree().change_scene_to_file("res://scenes/Menu.tscn")
