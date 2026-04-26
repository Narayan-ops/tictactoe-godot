extends Node

# Main.gd
# Root scene that handles switching between Menu and Game scenes.
# Uses change_scene_to_file() to swap scenes cleanly.

const MENU_SCENE = "res://scenes/Menu.tscn"
const GAME_SCENE = "res://scenes/Game.tscn"

func _ready() -> void:
	go_to_menu()

func go_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)

func go_to_game(vs_computer: bool) -> void:
	# Store the game mode so Game.gd can read it
	GameState.vs_computer = vs_computer
	get_tree().change_scene_to_file(GAME_SCENE)
