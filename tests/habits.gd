extends "res://tests/case.gd"
## Left to himself for a minute and a half, with a window to rest on and the pointer put down here and there.

const CASES := ["calm", "annoying", "menace", "big", "small"]


func set_up() -> void:
	super()
	pet.menu.chaos = {"calm": 0, "annoying": 1}.get(case, 2)
	pet.menu.size_factor = {"big": 1.25, "small": 0.75}.get(case, 1.0)


func run() -> void:
	var at := area()
	pet.hotkey.perches.append({"window": "1", "left": at.position.x + 300, "right": at.position.x + 1500, "top": at.end.y - 500,
		"in_use": false, "window_left": at.position.x + 300, "window_right": at.position.x + 1500})
	pet.stealing.rest = 0.0
	pet.pouncing.rest = 0.0
	var chance := RandomNumberGenerator.new()
	chance.seed = 7
	for i in 9:
		var x := chance.randf_range(at.position.x + 50, at.end.x - 50)
		spot = Vector2(x, at.end.y - chance.randf_range(10, 300))
		await wait(10.0)
	var kinds := {}
	for clip in clips:
		kinds[clip] = true
	check(kinds.size() >= 6, "does several different things, not %d" % kinds.size())
