extends "res://src/bramble/part.gd"
## Keeping you company while a game is on: remarks on it, and with a video or music going as
## well, turns at watching each and dancing.

## How long each turn lasts, in seconds.
const TURN := Vector2(20.0, 35.0)
## How often he thinks of something more to say about it. How often he says it is the
## Talking setting's business.
const THINK_EVERY := 30.0
## After you click him, how long before he takes turns again.
const PUT_OFF := 45.0

## The game on the screen: where its window is, whether it fills it, and its name or "".
var game := {}
## What he sits down to watch: the "video" or the "game".
var looking := "video"
var turn_lasts := TURN
var rest := 0.0
var _turns := 0
var _left := 0.0
var _think := 0.0
var _thought := 0
var _was := ""


func on_game_seen(at: Rect2i, full_screen: bool, title: String) -> void:
	if game.is_empty():
		_turns = 0
		_think = THINK_EVERY
		_left = randf_range(turn_lasts.x, turn_lasts.y)
		if pet.state in ["walk", "idle"] and not pet.watching.video.is_empty():
			pet.state_left = minf(pet.state_left, randf_range(1.0, 3.0))
	game = {"at": at, "full": full_screen, "name": title}
	pet.chatter.game_name = title


func on_game_gone() -> void:
	game = {}
	_was = ""
	pet.chatter.game_name = ""
	_stop_watching_game()


## "gaming", "both" with a video, "triple" with music as well, or "" without a game.
func situation() -> String:
	if game.is_empty():
		return ""
	if pet.watching.video.is_empty():
		return "gaming"
	return "triple" if pet.dancing.has_music_of_its_own() else "both"


func is_taking_turns() -> bool:
	return (not game.is_empty() and rest <= 0.0 and pet.menu.videos
		and not pet.watching.video.is_empty() and not pet.watching.video.full)


## You have shooed him off it.
func put_off() -> void:
	rest = PUT_OFF


## What to do next: "dance" or "watch".
func take_turn() -> String:
	var turns := ["video", "game"]
	if pet.dancing.has_music() and pet.menu.dance:
		turns = ["dance", "video", "dance", "game"]
	var pick: String = turns[_turns % turns.size()]
	_turns += 1
	_left = randf_range(turn_lasts.x, turn_lasts.y)
	if pick == "dance":
		pet.dancing.rest = 0.0
		return "dance"
	looking = pick
	pet.watching.rest = 0.0
	return "watch"


func mind(delta: float) -> void:
	rest = maxf(rest - delta, 0.0)
	_comment(delta)
	if not is_taking_turns():
		_stop_watching_game()
		return
	if pet.state not in ["view", "dance"]:
		return
	_left -= delta
	if pet.state == "dance":
		pet.state_left = maxf(pet.state_left, 1.0)  # the turn says when it ends
	if _left <= 0.0:
		pet.start("idle")
		pet.state_left = 0.5


func _stop_watching_game() -> void:
	if looking != "game":
		return
	looking = "video"
	if pet.state == "view" or (pet.state == "go" and pet.errands.then == "view"):
		pet.start("idle")
	elif pet.state == "visit" and pet.errands.after == "watch":
		pet.start("fly")


func _comment(delta: float) -> void:
	var now := situation()
	if not now:
		return
	if now != _was:
		_was = now
		if now != "gaming":
			pet.chatter.notice(now)
	_think -= delta
	if _think > 0.0:
		return
	_think = THINK_EVERY
	if not pet.chatter.pending:
		_thought += 1
		pet.chatter.notice(now if _thought % 3 == 0 else "gaming")
