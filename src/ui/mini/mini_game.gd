class_name MiniGame
extends RefCounted
## The shape every corner mini game follows. A mini game owns its popup flow and any piece of the HUD that belongs to it,
## and reaches the board only through `main`. Adding a mini game means adding one subclass and one line in MiniGames.

var main  # the board scene (main.gd): engine, effects, popups layer


func _init(board) -> void:
	main = board


## The engine event types this game plays.
func handles() -> Array:
	return []


## Play one of those events. May wait on the player.
func play(_e: Dictionary) -> void:
	pass


## Add this game's pieces to the HUD, once.
func build_hud(_top: Control, _root: Control) -> void:
	pass


## Redraw this game's pieces from the engine state.
func refresh() -> void:
	pass


## Show or hide this game's pieces: only the board screen has them.
func set_board_only(_on_board: bool) -> void:
	pass


## Tests and quick runs skip the popups and take the default choice.
func skip_popups() -> bool:
	return main.auto_boost or main.anim_speed >= 5.0
