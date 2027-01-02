extends "res://src/bramble/part.gd"
## Dancing in time with the music.

## Dancing: one dance for slow music or no beat yet, one for medium and one for fast, and
## the movements up into each. They are played backwards on the way down.
const DANCES := ["drift", "nod", "spin"]
const DANCE_STEPS := ["cue", "bopdown", "spinup"]
## Beats a minute from which music counts as medium, and above which it counts as fast.
const MEDIUM_BPM := 90
const FAST_BPM := 125
## The length of the drifting loop in beats a minute, while there is no beat to keep to.
const NO_BEAT_BPM := 48.0
## For medium and fast music there is also the cow dance, reached from drifting. Each time
## Bramble starts dancing, this is the chance of doing that one. Its loop is longer.
const COW_CHANCE := 0.5
const COW_BEATS := 8
## Dancing goes in bursts, with a rest after each, in seconds, for each level of chaos.
const DANCE_BURST := [0.7, 1.0, 1.4]
const DANCE_REST := [80.0, 40.0, 15.0]

## The music playing now: its beats a minute (0 for none heard) and when a beat falls.
var _music := {}
var rest := 0.0
## Whether the step between two dances is going up or back down.
var going_up := true
## Whether this time it is the cow dance, and the chance of that (set by tests).
var cow := false
var cow_chance := COW_CHANCE


func on_music_heard(bpm: int, next: float, is_video := false) -> void:
	if _music.is_empty() and pet.menu.chatter:
		pet.chatter.notice("music")
	var is_new := _music.is_empty()
	_music = {"bpm": bpm, "beat": pet.time + next, "video": is_video}
	if is_new and rest <= 0.0 and pet.state in ["walk", "idle", "view"]:
		if pet.state == "view":
			pet.start("idle")
		pet.state_left = minf(pet.state_left, randf_range(0.5, 1.5))


func on_music_gone() -> void:
	_music = {}
	if pet.state == "dance":
		pet.start("idle")


func has_music() -> bool:
	return not _music.is_empty()


## Music that is not just the sound of the video being watched.
func has_music_of_its_own() -> bool:
	return has_music() and not _music.video


func can_dance() -> bool:
	return (not _music.is_empty() and pet.menu.dance and rest <= 0.0 and not pet.errands.loot
		and not pet.perching.is_on and not pet.watching.video.get("full", false))


## Which of the DANCES suits the music now, or -1 when it is time to stop.
func _dance_level() -> int:
	if pet.state != "dance" or not _music:
		return -1
	if _music.bpm > FAST_BPM:
		return 2
	return 1 if _music.bpm >= MEDIUM_BPM else 0


## From the dance at this level, carries on with it or steps towards the one that suits.
func next_step(level: int) -> void:
	var wanted := _dance_level()
	if cow and level == 0 and wanted >= 1:
		going_up = true
		pet.movement.begin("cowon")
	elif wanted > level:
		going_up = true
		pet.movement.begin(DANCE_STEPS[level + 1])
	elif wanted < level:
		going_up = false
		pet.movement.begin(DANCE_STEPS[level], 1.0)
	else:
		pet.movement.begin(DANCES[level])


## Plays a dance in time with the music. It changes only as a loop comes round, where the
## pictures match, unless there is a hurry.
func play(delta: float) -> void:
	var bpm: float = _music.get("bpm", 0)
	var beats := COW_BEATS if pet.clip == "cow" else 4
	var rate := (bpm if bpm > 0.0 else NO_BEAT_BPM) / (60.0 * beats)  # loops a second
	if bpm > 0.0:  # ease the beats of the dance onto those of the music
		var late := wrapf(fposmod((pet.time - _music.beat) * bpm / 60.0, 1.0) - fposmod(pet.progress * beats, 1.0), -0.5, 0.5)
		rate += clampf(late, -0.3, 0.3) * 1.6 / beats
	if pet.clip == "cow" and pet.state != "dance":
		rate *= 2.5  # it is a long way round, so hurry
	pet.progress += delta * rate
	var wrapped: bool = pet.progress >= 1.0
	pet.progress = fposmod(pet.progress, 1.0)
	var hurry: bool = pet.state != "dance" and pet.movement.is_rushing()
	if pet.clip == "cow":
		if hurry or (wrapped and _dance_level() < 1):
			going_up = false
			pet.movement.begin("cowon", 1.0)
		return
	var level := DANCES.find(pet.clip)
	if (wrapped and _dance_level() != level) or hurry:
		next_step(level)
