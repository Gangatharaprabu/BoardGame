class_name MiniGames
extends RefCounted
## The three corner mini games, in one place. main.gd asks this for everything mini-game: which game plays an event,
## the HUD pieces, which game sits on which corner tile. To add a game: write a MiniGame subclass and list it below.

var boosts: BoostGame
var crates: CratesGame
var gifts: GiftsGame
var all: Array = []
var _by_event := {}


func _init(board) -> void:
	boosts = BoostGame.new(board)
	crates = CratesGame.new(board)
	gifts = GiftsGame.new(board)
	all = [boosts, crates, gifts]
	for g in all:
		for t in g.handles():
			_by_event[t] = g


## Does a mini game play this engine event?
func plays(event_type: String) -> bool:
	return _by_event.has(event_type)


func play(e: Dictionary) -> void:
	await _by_event[str(e.type)].play(e)


func build_hud(top: Control, root: Control) -> void:
	for g in all:
		g.build_hud(top, root)


func refresh() -> void:
	for g in all:
		g.refresh()


func set_board_only(on_board: bool) -> void:
	for g in all:
		g.set_board_only(on_board)


## Which game's tile (for the corner art) sits on board tile `i`.
static func corner_kind(data: Dictionary, i: int) -> String:
	if i == int(data.gifts.corner):
		return "gift"
	if i == int(data.crates.corner):
		return "crate"
	return "boost"
