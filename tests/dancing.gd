extends "res://tests/case.gd"
## Dancing to pretend music, told of every two seconds as by the helper.

const CASES := ["levels", "cow", "clicked", "music_stops", "switched_off", "hotkey", "cow_hotkey", "picked_up", "rests"]
const DANCES := ["drift", "nod", "spin", "cow"]

var bpm := -1
var _told := -10.0
var _first := 0.0


func run() -> void:
	keep_calm()
	stand(1200.0)
	pet.dancing.rest = 0.0
	pet.dancing.cow_chance = 1.0 if case.begins_with("cow") else 0.0
	_first = pet.time
	if case == "cow_hotkey":
		bpm = 130
	elif case == "levels" or case == "cow":
		bpm = 100
	else:
		bpm = 150
	var favourite: String = "cow" if case.begins_with("cow") else ("nod" if bpm == 100 else "spin")
	check(await until_clip(favourite, 15.0), "dances")
	pet.state_left = 1e9
	await wait(5.0)
	check(_off_beat() < 0.12, "is on the beat, not %.2f of a beat off" % _off_beat())
	match case:
		"levels":
			bpm = 150
			check(await until_clip("spin", 12.0), "speeds up")
			bpm = 72
			check(await until_clip("drift", 12.0), "slows down")
			bpm = 0
			await wait(4.0)
			check(pet.clip == "drift", "drifts when there is no beat")
		"cow":
			bpm = 72
			check(await until_clip("drift", 12.0), "is only for faster music")
		"clicked":
			click()
			check(await until_clip("idle", 10.0), "stops")
			check(pet.dancing.rest > 0.0, "and rests")
		"music_stops":
			bpm = -1
			pet.dancing.on_music_gone()
			check(await until_clip("idle", 10.0), "stops")
		"switched_off":
			bpm = -1
			pet.menu._dance_switch.button_pressed = false
			check(await until_clip("idle", 10.0), "stops")
		"hotkey", "cow_hotkey":
			pet.leaving.toggle()
			check(await until_state("away", 12.0), "goes away")
		"picked_up":
			spot = body()
			pet.fake = spot
			press(true)
			spot += Vector2(0, -150)
			await wait(1.0)
			check(pet.state == "held", "is picked up")
			press(false)
			await wait(1.0)
		"rests":
			pet.state_left = 1.0
			check(await until_clip("idle", 10.0), "has a rest after a while")


func _process(delta: float) -> bool:
	if pet and pet.is_node_ready() and bpm >= 0 and clock - _told > 2.0:
		_told = clock
		var beat := 60.0 / maxf(bpm, 1.0)
		pet.dancing.on_music_heard(bpm, beat - fposmod(pet.time - _first, beat) if bpm > 0 else 0.0)
	return super(delta)


func _off_beat() -> float:
	if pet.clip not in DANCES or bpm <= 0:
		return 1.0
	return absf(wrapf(fposmod(pet.progress * (8.0 if pet.clip == "cow" else 4.0), 1.0) - fposmod((pet.time - _first) * bpm / 60.0, 1.0), -0.5, 0.5))
