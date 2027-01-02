extends "res://tests/case.gd"
## The whole bedtime routine, and being woken from it.

const CASES := ["bed", "woken", "woken_early", "stroked_awake", "told_awake"]


func run() -> void:
	keep_calm()
	stand()
	match case:
		"bed":
			pet.start("potter")
			check(await until_clip("circle", 25.0), "circles on the spot")
			check(await until_clip("settle"), "settles down")
			check(await until_clip("coiled"), "sleeps")
			check(await until(func() -> bool: return pet.clip == "idle" or pet.clip == "walk", 45.0), "gets up by himself")
		"woken":
			sleep()
			await wait(2.0)
			click()
			check(await until_clip("idle", 6.0), "gets up")
		"woken_early":
			pet.start("potter")
			await until_clip("circle", 25.0)
			await wait(0.5)
			click()
			check(await until_clip("idle", 6.0), "stops circling")
			check("coiled" not in clips, "does not go to sleep")
		"stroked_awake", "told_awake":  # this once crashed the packaged program
			pet.menu.chaos = 2
			pet.menu.chatter = true
			pet.menu.talk = 2
			for turn in 5:
				pet.chatter._spoke_at = -1e9
				pet.chatter._said_at = {}
				sleep()
				await wait(0.6)
				if case == "told_awake":
					pet.chatter.notice("back")
					pet.chatter._quipped_at = pet.chatter._now  # the remark, not an answer to the click
				click()
				stroking = true
				await wait(3.0)
				check(("pet" if case == "stroked_awake" else "talk") in states, "turn %d: enjoys it once he is up, or speaks" % turn)
				stroking = false
				await wait(1.2)
