extends "res://src/bramble/part.gd"
## Stopping to say what there is to be said, and what he does on hearing of a commit or a build.

var words := ""
## An answer to make once he is in sight.
var _waiting := ""


## Says something about what you have just done to him, without stopping for it.
func quip(moment: String) -> void:
	if pet.snapshot_path or pet.hotkey.full or pet.menu.visible or pet.watching.video.get("full", false):
		return
	var said: String = pet.chatter.quip(moment, pet.menu.talk)
	if said:
		pet.bubble.say(said)


## As soon as he is on the screen to be seen saying it.
func quip_when_seen(moment: String) -> void:
	_waiting = moment


## Keeps the bubble above his head, whatever he is up to.
func _follow_him() -> void:
	# Curling up and asleep have no mouth recorded.
	var at := Vector2(pet.get_window().position) + Vector2(pet.look.margin + pet.look.size.x / 2.0, pet.look.size.y * 0.5)
	if not pet.look.mouths[pet.clip].is_empty():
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
	if pet.state not in ["walk", "idle", "dance"] or pet.altitude > 0.0 or pet.perching.is_on or pet.errands.loot or pet.throwing.pressed or pet.menu.visible or pet.hotkey.full or pet.watching.video.get("full", false):
		return
	# Not over something that takes the whole of his screen.
	if pet.chatter.fills and DisplayServer.get_screen_from_rect(Rect2(pet.chatter.middle, Vector2.ONE)) == pet.screen:
		return
	if pet.state == "dance":
		return  # after this dance
	words = pet.chatter.take()
	pet.start("talk")
