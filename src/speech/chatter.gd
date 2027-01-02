extends Node
## Decides when Bramble has something to say about what you are doing, and what. It is told
## only how long you have been idle and a number for the program in use, and keeps nothing.

## Seconds without input that count as having gone away, and as a break.
const AWAY := 600.0
const BREAK := 300.0
const LONG_SESSION := 7200.0
const THEN_EVERY := 3600.0
## This many changes of program within HOP_SPAN seconds is hopping about.
const HOPS := 8
const HOP_SPAN := 30.0
const LATE_UNTIL := 5  # o'clock
## Seconds between remarks, for each level of talking: silent, quiet, normal and chatty.
const GAPS := [INF, 1800.0, 600.0, 180.0]
## Seconds between answers to what you do to him, for each level of talking. The same one
## comes again no sooner than three times that.
const QUIP_GAPS := [INF, 180.0, 45.0, 12.0]
## These follow hard on another answer, so they do not wait for it.
const QUIP_NOW := ["thrown", "bumped", "called"]
## A remark not made within this many seconds is forgotten.
const FRESH := 60.0
## Things you have just done or been waiting for are worth a sooner remark.
const EVENTS := ["commit", "merge", "revert", "fail", "pass", "done", "quit"]
const EVENT_GAPS := [INF, 360.0, 120.0, 45.0]
const AGAIN := {"game": 60.0, "back": 60.0, "break": 60.0, "late": 14400.0, "hop": 1800.0, "music": 1800.0,
	"commit": 600.0, "merge": 60.0, "revert": 60.0, "fail": 120.0, "pass": 300.0, "done": 60.0, "quit": 60.0}

const LINES := {
	"game": [
		"Ooh, a game. Can I watch you lose?",
		"Player two is ready. Player two has no thumbs.",
		"I'll keep score. I cheat, though.",
		"Is this the one you're bad at?",
		"If you rage quit, I saw nothing.",
		"Bring me back some treasure.",
		"Go on then. Impress a dragon.",
		"Ten minutes, was it? Sure.",
		"I've fought dragons in games. Rude.",
		"Don't worry, I'll guard the snacks.",
		"Is there a dragon in it? Am I the dragon?",
		"Winning optional. Screaming encouraged.",
		"Save often. Trust nobody. Especially chests.",
		"If you need a dragon, whistle.",
	],
	"back": [
		"You're back! I didn't touch anything.",
		"Oh, it's you. I wasn't asleep.",
		"Where did you go? Was there food?",
		"I counted the pixels. All there.",
		"Welcome back. Your chair missed you.",
		"I guarded everything. Mostly.",
		"That was ages. I aged. Look at me.",
		"Did you bring me anything?",
		"Quick, look busy. Oh, it's only you.",
		"I definitely didn't move your stuff.",
		"There you are. I was nearly worried.",
		"I kept your spot warm. With fire.",
	],
	"break": [
		"Two hours! Your legs have gone to sleep.",
		"Stretch. I'll show you. Watch the wings.",
		"Drink some water. Dragons insist.",
		"Your eyes want to look at something far off.",
		"Up you get. I'll keep the seat warm.",
		"Even I move more than this.",
		"Break time. I won't tell your to-do list.",
		"Still here? Your posture is a pretzel.",
		"Go on, five minutes. I'll mind the hoard.",
		"Blink. Go on. There you are.",
		"Wiggle your toes. I'm checking.",
		"Even hoards need airing. So do you.",
	],
	"late": [
		"It's late. I won't tell if you won't.",
		"One more thing, right? Sure it is.",
		"The moon says bed. I'm only passing it on.",
		"Night owl or just lost track?",
		"Tomorrow-you is going to have words.",
		"I'm nocturnal. What's your excuse?",
		"Psst. Beds exist.",
		"Dragons hoard sleep. You should try it.",
		"The stars are up. Why are you?",
		"Yawn with me. Come on.",
	],
	"hop": [
		"Looking for something? It's not in that tab.",
		"Window, window, window. I'm dizzy.",
		"Pick one! Any one!",
		"Is this a game? Can I play?",
		"You had it two windows ago.",
		"All that clicking. Very dramatic.",
		"Lost something? It wasn't me.",
		"Busy busy. Or very much not.",
		"Round and round. Like me and my tail.",
		"Settle down. You're making me itch.",
	],
	"commit": [
		"Committed. No take-backs. Well, some.",
		"Another one for the hoard.",
		"Saved it! I was worried for a second.",
		"Bold commit. I like your confidence.",
		"I hope the message says what you did.",
		"Shiny new commit. Can I keep it?",
		"Committed to the bit. And to Git.",
		"Tuck it in somewhere safe.",
	],
	"merge": [
		"Merged. Everyone hold your breath.",
		"Two branches become one. Very magical.",
		"No conflicts? Suspicious.",
		"I helped. Emotionally.",
		"Smooshed together. Lovely.",
	],
	"revert": [
		"Undo! Undo! We saw nothing.",
		"Going back in time, are we?",
		"That one didn't happen. Got it.",
		"I liked it. Briefly.",
		"Oops, backwards. I do that too.",
	],
	"fail": [
		"Red text! Wasn't me.",
		"That didn't go to plan.",
		"It worked on your machine. Oh. This is it.",
		"Want me to breathe fire on it?",
		"Have you tried staring at it?",
		"Failed. Still proud of you. Mostly.",
		"The computer says no. Rude computer.",
		"Nearly. In a very far away sense.",
	],
	"pass": [
		"It passed! Quick, don't touch it.",
		"Green! I barely believe it.",
		"Look at you, writing things that work.",
		"Victory. Treasure, please.",
		"All green. Like a handsome dragon.",
	],
	"done": [
		"Your thing's finished. I watched it for you.",
		"Ding! Done.",
		"All finished. You can stop pretending to wait.",
		"That took ages. I nearly napped.",
		"Done! I supervised.",
	],
	"quit": [
		"Done already? That was quick.",
		"Rage quit? I saw nothing.",
		"Short game. Short temper?",
		"The game started it. I believe you.",
		"That's that, then. Fancy watching me instead?",
	],
	"music": [
		"Oh, I like this one.",
		"Turn it up. The neighbours love it.",
		"My tail's started without me.",
		"Is this our song? It is now.",
		"Careful, I might dance.",
		"Good pick. Surprisingly.",
		"I know all the words. Rawr, mostly.",
		"Don't watch me. Fine, watch a bit.",
		"This one goes in the hoard.",
		"Louder. My horns can't hear.",
	],
	"petted": [
		"Left a bit. No, your left.",
		"Oh, go on then.",
		"I am a fearsome beast. Don't stop.",
		"Behind the horns. Yes. There.",
		"This changes nothing.",
		"You've done this before.",
		"Careful, I might purr. Too late.",
		"More. I'm not asking.",
	],
	"grabbed": [
		"Oi! That's my tail!",
		"Put me down. Gently. Please.",
		"I can fly on my own, you know.",
		"Unhand the dragon!",
		"This is very undignified.",
		"Where are we going? Is it snacks?",
	],
	"thrown": [
		"Wheeeee!",
		"Not the waaaall!",
		"I regret nothing!",
		"Incoming!",
		"You'll hear about thiiis!",
	],
	"bumped": [
		"I meant to hit that wall.",
		"Ow. Nice throw, though.",
		"Which way is up?",
		"Again! No. Maybe. Ow.",
		"The floor started it.",
		"Ten out of ten. My head disagrees.",
	],
	"woken": [
		"Five more minutes.",
		"I was dreaming about gold.",
		"Who poked the dragon?",
		"I'm up. I'm not happy, but I'm up.",
		"Mmf. Is it treasure? No? Rude.",
		"I wasn't snoring.",
	],
	"treasure": [
		"MINE.",
		"Hands off the hoard!",
		"I counted those!",
		"Thief! I mean you!",
		"That's my retirement fund!",
	],
	"missed": [
		"I meant to miss.",
		"The pointer moved. Cheating.",
		"You saw nothing.",
		"That was a practice pounce.",
		"Next time, little arrow.",
	],
	"sent": [
		"Fine. I've got dragon things to do.",
		"I'll go. I'll take the treasure too.",
		"Call me when it's boring.",
		"Off I pop!",
		"Suit yourself.",
	],
	"called": [
		"Miss me?",
		"The dragon returns!",
		"I was only behind the screen.",
		"Did someone say treasure?",
		"Back by popular demand. Yours.",
	],
}

## The remark waiting to be made, or "".
var pending := ""
## Whether what is in use fills its screen, and where its middle is.
var fills := false
var middle := Vector2i.ZERO

var _now := 0.0
var _waiting_since := 0.0
var _spoke_at := -1e9
var _said_at := {}
var _quipped_at := -1e9
var _bags := {}
var _program := 0
var _games := {}
var _changes: Array[float] = []
var _gone := false
var _worked := 0.0
var _heard_at := -1.0
var _hour := func() -> int: return Time.get_time_dict_from_system().hour


func _process(delta: float) -> void:
	_now += delta
	if pending and _now - _waiting_since > FRESH:
		pending = ""


## Forgets what it has seen, as when it is switched off.
func reset() -> void:
	pending = ""
	_program = 0
	_games = {}
	_changes = []
	_gone = false
	_worked = 0.0
	_heard_at = -1.0


func heard(idle: int, program: int, game: bool, filled: bool, at: Vector2i) -> void:
	fills = filled
	middle = at
	var since := 0.0 if _heard_at < 0.0 else minf(_now - _heard_at, 5.0)
	_heard_at = _now

	if idle >= AWAY:
		_gone = true
	if idle >= BREAK:
		_worked = 0.0
		return
	_worked += since
	if _gone and idle < 5:
		_gone = false
		notice("back")
	if _worked >= LONG_SESSION:
		_worked -= THEN_EVERY
		notice("break")
	if _hour.call() < LATE_UNTIL and idle < 60:
		notice("late")

	if program != _program and program:
		if _program:
			_changes.append(_now)
		_program = program
		if game and program not in _games:
			_games[program] = true
			notice("game")
	while _changes and _now - _changes[0] > HOP_SPAN:
		_changes.pop_front()
	if _changes.size() >= HOPS:
		_changes = []
		notice("hop")


## Something worth a remark has happened. Made when there is a chance, if not too soon after
## the same one. A game or your return matters more than the rest.
func notice(moment: String) -> void:
	if _now - _said_at.get(moment, -1e9) < AGAIN[moment]:
		return
	if pending in ["game", "back"] and moment not in ["game", "back"]:
		return
	pending = moment
	_waiting_since = _now


func is_due(level: int) -> bool:
	var gaps: Array = EVENT_GAPS if pending in EVENTS else GAPS
	return pending != "" and _now - _spoke_at >= gaps[level]


## The words for the waiting remark. Each is used once before any comes round again.
func take() -> String:
	var moment := pending
	pending = ""
	_spoke_at = _now
	_said_at[moment] = _now
	return _draw_line(moment)


## An answer to something you have just done to him, or "" if it is too soon for one.
func quip(moment: String, level: int) -> String:
	if level == 0 or _now - _said_at.get(moment, -1e9) < QUIP_GAPS[level] * 3.0:
		return ""
	if moment not in QUIP_NOW and _now - _quipped_at < QUIP_GAPS[level]:
		return ""
	_quipped_at = _now
	_said_at[moment] = _now
	return _draw_line(moment)


func _draw_line(moment: String) -> String:
	if not _bags.get(moment):
		var bag: Array = LINES[moment].duplicate()
		bag.shuffle()
		_bags[moment] = bag
	return _bags[moment].pop_back()
