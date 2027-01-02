extends "res://src/bramble/part.gd"
## Saying what there is to be said, and what he does on hearing of a commit or a build. He stops
## for it if he is only walking or standing; otherwise he says it while carrying on. Not while
## you are busy with him.

var words := ""
## An answer to make once he is in sight.
var _waiting := ""
## A remark said without stopping is on show.
var _remarking := false


## Says something about what you have just done to him, without stopping for it.
func quip(moment: String) -> void:
	if pet.snapshot_path or pet.hotkey.full or pet.menu.visible or pet.watching.video.get("full", false):
		return
	var said: String = pet.chatter.quip(moment, pet.menu.talk)
	if said:
		_remarking = false
		pet.bubble.say(said)


## As soon as he is on the screen to be seen saying it.
func quip_when_seen(moment: String) -> void:
	_waiting = moment


## Keeps the bubble above his head, whatever he is up to.
func _follow_him() -> void:
	# Curling up and asleep have no mouth recorded.
	var at := Vector2(pet.get_window().position) + Vector2(pet.look.margin + pet.look.size.x / 2.0, pet.look.size.y * 0.5)
	if pet.state in ["dance", "view"]:  # steady, while his head is moving or turned away
		at.y -= pet.look.size.y * 0.1
	elif not pet.look.mouths[pet.clip].is_empty():
		at = pet.look.mouth_on_screen()
	pet.bubble.follow(at - Vector2(0, 52.0 * pet.look.ratio), DisplayServer.screen_get_usable_rect(pet.screen), pet.direction)


func on_event(moment: String) -> void:
	pet.chatter.notice(moment)
	if pet.snapshot_path or pet.state in ["away", "leave"] or pet.hotkey.full:
		return
	if moment == "pass" and not pet.hoard.away:
		pet.hoard.add("coin", pet.look.mouth_on_screen())
	elif moment == "fail" and pet.clip != "fire" and pet.fire.blow < 0.0 and not pet.fire.huffing:
		pet.fire.huff()


## Stops to say what is waiting to be said, then follows him with the bubble.
func mind() -> void:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	if _waiting and pet.x >= area.position.x and pet.x <= area.end.x - pet.look.size.x:
		quip(_waiting)
		_waiting = ""
	if _remarking and (not pet.bubble.is_speaking() or _is_busy_with_you()):
		if _is_busy_with_you():
			pet.bubble.hush()
		_remarking = false
	if pet.state != "talk" and pet.bubble.is_speaking():
		_follow_him()
		return
	if pet.state == "talk":
		if words and pet.clip == "idle":
			pet.bubble.say(words)
			words = ""
			pet.voice.play("chirp")
		if words:
			return  # still coming to a halt
		if not pet.bubble.is_speaking():
			pet.start("idle")
			return
		# Just above the snout, and not moving with his breathing.
		var mouth: Vector2 = pet.look.mouths["idle"][0][0]
		var at := Vector2(pet.get_window().position) + Vector2((pet.look.size.x - mouth.x if pet.direction > 0 else mouth.x) + pet.look.margin, mouth.y - 52.0 * pet.look.ratio)
		pet.bubble.follow(at, DisplayServer.screen_get_usable_rect(pet.screen), pet.direction)
		return
	if not pet.chatter.is_due(pet.menu.talk) or (not pet.menu.chatter and pet.chatter.pending not in pet.chatter.CLOCK):
		return
	if _is_busy_with_you() or pet.state in ["leave", "away"] or pet.hotkey.full or pet.watching.video.get("full", false):
		return
	# Only news is worth talking in his sleep for.
	if pet.state == "sleep" and pet.chatter.pending not in pet.chatter.EVENTS:
		return
	# Not over something that takes the whole of his screen.
	if pet.chatter.fills and pet.chatter.pending not in pet.chatter.ABOUT_THE_GAME and DisplayServer.get_screen_from_rect(Rect2(pet.chatter.middle, Vector2.ONE)) == pet.screen:
		return
	var said: String = pet.chatter.take()
	if pet.state in ["walk", "idle"] and pet.altitude <= 0.0 and not pet.perching.is_on and not pet.errands.loot:
		words = said
		pet.start("talk")
	else:
		_remarking = true
		pet.bubble.say(said)
		pet.voice.play("chirp")


## Whether you have hold of him or his treasure, or he is after your pointer.
func _is_busy_with_you() -> bool:
	return (pet.state in ["held", "thrown", "pet", "hunt", "blast", "steal", "pounce"] or pet.throwing.pressed or pet.menu.visible
		or pet.petting.stroked or pet.defending.burn != null or pet.hoard.is_held()
		or (pet.state == "go" and pet.errands.then == "blast") or (pet.state == "visit" and pet.errands.after in ["guard", "hunt"]))
