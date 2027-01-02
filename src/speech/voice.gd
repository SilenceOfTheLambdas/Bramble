extends Node
## Bramble's sounds, made by tools/sounds.py. They follow the movement: each cue
## is a point in a clip, from 0 to 1, and plays as the clip passes it.

const CUES := {
	"fly": [[0.02, "flap"]],
	"takeoff": [[0.45, "flap"]],
	"flyturn": [[0.01, "flap"], [0.5, "flap"]],
	"flyturnback": [[0.01, "flap"], [0.5, "flap"]],
	"fire": [[0.03, "inhale"], [0.36, "roar"]],
	"sneeze": [[0.1, "inhale"], [0.3, "inhale"], [0.46, "inhale"], [0.59, "roar"]],
	"dizzy": [[0.08, "chirp"], [0.8, "bonk"]],
	"toast": [[0.2, "inhale"], [0.5, "inhale"], [0.75, "purr"]],
	"coiled": [[0.75, "snore"]],  # as the back begins to rise
	"dangle": [[0.95, "snore"]],
	"spring": [[0.08, "chirp"]],
	"fumble": [[0.08, "chirp"], [0.57, "bonk"]],
}
## In decibels; quiet, as they play while someone is working.
const VOLUMES := {
	"flap": -25.0, "inhale": -25.0, "roar": -17.0, "clink": -19.0,
	"snore": -22.0, "chirp": -21.0, "growl": -15.0,
	"yelp": -22.0, "bonk": -14.0, "purr": -18.0,
}

## Above 1 for a small, squeaky Bramble.
var pitch := 1.0

var _players := {}


func _ready() -> void:
	for sound: String in VOLUMES:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://art/sounds/%s.wav" % sound)
		player.volume_db = VOLUMES[sound]
		add_child(player)
		_players[sound] = player


func play(sound: String) -> void:
	var player: AudioStreamPlayer = _players[sound]
	# A little different each time, so that repeats do not grate.
	player.pitch_scale = pitch * randf_range(0.93, 1.07)
	player.play()


func stop(sound: String) -> void:
	_players[sound].stop()


## Plays the cues between two points of a clip. Loops may pass their end.
func follow(clip: String, before: float, after: float) -> void:
	for cue: Array in CUES.get(clip, []):
		var at: float = cue[0]
		if (before < at and at <= after) or (after < before and (at > before or at <= after)):
			play(cue[1])
