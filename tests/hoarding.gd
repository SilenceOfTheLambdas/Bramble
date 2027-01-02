extends "res://tests/case.gd"
## Fetching treasure, sleeping on it, and the pile being dragged about.

const CASES := ["fetch", "fetch_left", "fetch_moving", "nest", "limits", "remembered"]


func run() -> void:
	keep_calm()
	var pile: Window = pet.hoard
	match case:
		"fetch", "fetch_left", "fetch_moving":
			fill_pile(3)
			if case == "fetch_left":
				drag_pile(-9000)
			stand(700.0)
			pet.start("fetch")
			check(await until(func() -> bool: return pet.errands.loot != "", 40.0), "finds treasure")
			if case == "fetch_moving":
				await until(is_on_screen, 15.0)
				drag_pile(-1200)
			check(await until(func() -> bool: return pile.pieces.size() == 4, 60.0), "adds it to the pile")
			var right_spot: float = clampf(pet.errands.beside_hoard(0.0), area().position.x, area().end.x - pet.look.size.x)
			check(absf(pet.x - right_spot) < 20.0, "stands beside the pile")
			check(pet.direction == pile.side(), "faces the pile")
		"nest":
			fill_pile(3)
			stand(pile.position.x - area().position.x - 500.0)
			pet.start("nest")
			check(await until_clip("coiled", 40.0), "sleeps on it")
			check(absf(pet.x + pet.look.size.x / 2.0 - pet.errands.hoard_middle()) < 60.0, "right on top")
		"limits":
			fill_pile(7)
			stand()
			var before := pile.position.x
			drag_pile(3)
			check(pile.position.x == before, "a small wobble does not move it")
			drag_pile(-9000)
			check(pile.position.x == area().position.x and pile.side() == -1, "stops at the left edge")
			drag_pile(9000)
			check(pile.position.x + pile.size.x == area().end.x and pile.side() == 1, "stops at the right edge")
			fill_pile(40)
			check(pile.pieces.size() == 24 and pile.is_full(), "holds 24 pieces")
		"remembered":
			fill_pile(7)
			drag_pile(-700)
			var other: Window = pile.get_script().new()
			other.file = pile.file
			other.settle(area())
			root.add_child(other)
			check(other.position == pile.position, "is found where it was left")
			check(other.pieces == pile.pieces, "with the same pieces")
			other.queue_free()
			await wait(0.1)
