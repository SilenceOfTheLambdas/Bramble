extends "res://src/bramble/part.gd"
## Stopping to say what there is to be said, and what he does on hearing of a commit or a build.

var words := ""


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
	if not pet.menu.chatter or not pet.chatter.is_due(pet.menu.chaos):
		return
	if pet.state not in ["walk", "idle", "dance"] or pet.altitude > 0.0 or pet.perching.is_on or pet.errands.loot or pet.throwing.pressed or pet.menu.visible:
		return
	# Not over something that takes the whole of his screen.
	if pet.chatter.fills and DisplayServer.get_screen_from_rect(Rect2(pet.chatter.middle, Vector2.ONE)) == pet.screen:
		return
	if pet.state == "dance":
		return  # after this dance
	words = pet.chatter.take()
	pet.start("talk")
