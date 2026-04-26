extends Control

# Menu.gd
# Main menu — lets player pick local 2-player, vs computer, or online.

@onready var btn_two_player = $ColorRect/CenterContainer/VBoxContainer/TwoPlayerButton
@onready var btn_vs_cpu     = $ColorRect/CenterContainer/VBoxContainer/VsComputerButton
@onready var btn_online     = $ColorRect/CenterContainer/VBoxContainer/OnlineButton

func _ready() -> void:
	GameState.reset_scores()
	btn_two_player.pressed.connect(_on_two_player)
	btn_vs_cpu.pressed.connect(_on_vs_computer)
	btn_online.pressed.connect(_on_online)

func _on_two_player() -> void:
	GameState.vs_computer = false
	GameState.is_online   = false
	get_tree().change_scene_to_file("res://scenes/Game.tscn")

func _on_vs_computer() -> void:
	GameState.vs_computer = true
	GameState.is_online   = false
	get_tree().change_scene_to_file("res://scenes/Game.tscn")

func _on_online() -> void:
	GameState.vs_computer = false
	GameState.is_online   = false  # gets set to true inside Lobby once connected
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
