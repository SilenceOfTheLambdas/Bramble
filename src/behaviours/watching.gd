extends "res://src/bramble/part.gd"
## Watching videos (and games, when it is their turn), and keeping out of the way of
## full-screen videos.

## Watching a video: how likely a reaction is each time round, for each level of chaos,
## how likely a look over the shoulder is, and how long before watching again, in seconds.
const REACTIONS := ["laugh", "fright", "cheer"]
const REACTION_CHANCE := [0.12, 0.2, 0.3]
const PEEK_CHANCE := 0.35
const VIDEO_REST := 45.0

## The video playing now: where its window is, and whether it is full screen.
var video := {}
var rest := 0.0
## A video has just started, so go and see.
var is_curious := false
## Gone away because of a full-screen video, or called back in spite of it.
var makes_way := false
var stays_anyway := false


func on_video_seen(at: Rect2i, full_screen: bool) -> void:
	var is_new := video.is_empty()
	video = {"at": at, "full": full_screen}
	if full_screen:
		return  # see mind
	_come_back_from_full_screen()
	if is_new:
		is_curious = true
		if pet.state in ["walk", "idle"]:
			pet.state_left = minf(pet.state_left, randf_range(1.0, 3.0))


func on_video_gone() -> void:
	video = {}
	is_curious = false
	_come_back_from_full_screen()
	_stop_watching()


func _stop_watching() -> void:
	if pet.state == "view" or (pet.state == "go" and pet.errands.then == "view"):
		pet.start("idle")
	elif pet.state == "visit" and pet.errands.after == "watch":
		pet.start("fly")


func _come_back_from_full_screen() -> void:
	stays_anyway = false
	if makes_way:
		makes_way = false
		if pet.state in ["away", "leave"]:
			pet.leaving.toggle()


## Keeps out of the way of a full-screen video, and facing one that is moved about.
func mind() -> void:
	if not video:
		return
	if video.full:
		_stop_watching()
		if not stays_anyway and pet.state not in ["away", "leave", "held", "thrown"] and video_screen() in [pet.screen, pet.errands.home]:
			pet.leaving.toggle()
			makes_way = true
	elif pet.clip == "view" and pet.state == "view":
		var ahead: float = (target().get_center().x - pet.x - pet.look.size.x / 2.0) * pet.direction
		if target_screen() != pet.screen or ahead < -60.0:
			pet.start("watch")


func video_screen() -> int:
	return maxi(pet.screens.screen_at(video.at.get_center()), 0) if video else pet.errands.home


## The window to sit down in front of.
func target() -> Rect2i:
	return pet.gaming.game.at if pet.gaming.looking == "game" and pet.gaming.game else video.at


func target_screen() -> int:
	return maxi(pet.screens.screen_at(target().get_center()), 0) if video or pet.gaming.game else pet.errands.home


func can_watch() -> bool:
	if not video or video.full or rest > 0.0:
		return false
	var side := signi(video.at.get_center().x - DisplayServer.screen_get_usable_rect(pet.screen).get_center().x)
	return video_screen() == pet.screen or (side != 0 and pet.screens.neighbour(side) == video_screen())


## Sits to one side of the middle of the video or game, whichever is nearer, and faces it. A
## game that fills its screen is watched from well over to one side, clear of its middle.
func go_and_watch() -> void:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var at := target()
	var middle: float = at.get_center().x
	var aside := clampf(at.size.x * 0.22, 80.0, 320.0)
	if pet.gaming.looking == "game" and pet.gaming.game and pet.gaming.game.full:
		aside = at.size.x * 0.38
	var side := 1 if pet.x + pet.look.size.x / 2.0 > middle else -1
	var seat := middle + side * aside
	if seat + pet.look.size.x / 2.0 > area.end.x or seat - pet.look.size.x / 2.0 < area.position.x:
		side = -side
		seat = middle + side * aside
	pet.errands.go(seat - pet.look.size.x / 2.0, -side, "view")
