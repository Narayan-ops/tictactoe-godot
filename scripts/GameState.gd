extends Node

# GameState.gd
# Global singleton — persists across all scene changes.
# Register in Project > Project Settings > Autoload as "GameState"

# ── Local game state ──────────────────────────────────────────
var vs_computer : bool = false
var score_x     : int  = 0
var score_o     : int  = 0
var round_num   : int  = 1

# ── Online multiplayer state ──────────────────────────────────
var is_online   : bool          = false
var my_role     : String        = "X"
var my_nick     : String        = ""
var opp_nick    : String        = ""
var room_code   : String        = ""
var socket      : WebSocketPeer = null

func reset_scores() -> void:
	score_x   = 0
	score_o   = 0
	round_num = 1
