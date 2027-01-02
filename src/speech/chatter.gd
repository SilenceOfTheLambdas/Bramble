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
## With nothing else to say, he mutters after this long without a word, by level of talking.
const MUTTER_GAPS := [INF, 3600.0, 1500.0, 480.0]
## Commits in a day that are worth counting out loud, and failures in a row.
const MILESTONES := [5, 10, 20, 30, 50]
const FAIL_STREAK := 3
## These need only the clock, so they are made even with "Comment on what I do" off.
const CLOCK := ["mutter", "morning", "lunch", "friday", "weekend", "newyear", "valentine", "halloween", "christmas"]
const HOLIDAYS := {"01-01": "newyear", "02-14": "valentine", "10-31": "halloween", "12-25": "christmas"}
## Seconds between looks at the clock, and before the first one.
const LOOK_EVERY := 30.0
const FIRST_LOOK := 20.0
## What he says while making off with your pointer. Each belongs to its moment, so these are
## never held back by the spacing of answers.
const ALWAYS := ["chase", "yoink", "aww"]
## A remark not made within this many seconds is forgotten.
const FRESH := 60.0
## Things you have just done or been waiting for are worth a sooner remark.
## They are made at once, with only this pause after whatever he said last.
const EVENTS := ["commit", "push", "merge", "revert", "fail", "pass", "done", "quit", "commits", "fails", "comeback", "pc_low", "pc_plugged", "pc_busy", "pc_disk", "both", "triple"]
## These are said even over something full screen, as that is what a game is.
const ABOUT_THE_GAME := ["game", "gaming", "both", "triple"]
const EVENT_GAPS := [INF, 4.0, 4.0, 4.0]
const AGAIN := {"game": 60.0, "back": 60.0, "break": 60.0, "late": 14400.0, "hop": 1800.0, "music": 1800.0,
	"morning": 43200.0, "lunch": 43200.0, "friday": 43200.0, "weekend": 43200.0,
	"newyear": 86400.0, "valentine": 86400.0, "halloween": 86400.0, "christmas": 86400.0,
	"commit": 3.0, "push": 3.0, "merge": 3.0, "revert": 3.0, "fail": 3.0, "pass": 3.0, "done": 3.0, "quit": 60.0, "commits": 3.0, "fails": 3.0, "comeback": 3.0, "mutter": 0.0, "gaming": 0.0, "both": 1800.0, "triple": 1800.0, "pc_low": 600.0, "pc_plugged": 300.0, "pc_busy": 1800.0, "pc_disk": 86400.0}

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
		"Noted. In dragon memory, forever.",
		"Commit! Tiny victory dance.",
		"That is one way to do it.",
		"Small commit or big one? No matter.",
		"Committed to the bit. And to Git.",
		"Tuck it in somewhere safe.",
	],
	"push": [
		"Pushed! No hiding it now.",
		"Off it goes. Wave goodbye.",
		"It's out there. Be brave.",
		"Delivered. I'd have flown it there faster.",
		"Pushed. Let's pretend it was tested.",
		"Up, up and away!",
		"The others can see it now. Gulp.",
		"Shipped! Treasure time?",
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
	"morning": [
		"Morning. You look uncaffeinated.",
		"Good morning! I've been up for minutes.",
		"Rise and shine. Mostly shine.",
		"Morning. Did you bring breakfast?",
		"A new day. Same magnificent dragon.",
		"Early, aren't we? Suspicious.",
	],
	"lunch": [
		"Lunchtime. Feed the human.",
		"I smell lunch. I don't. Go make one.",
		"Eat something that isn't at your desk.",
		"Want it toasted? I can help.",
		"Midday. My belly is a clock.",
		"Lunch! Share the crusts.",
	],
	"friday": [
		"It's Friday. Why are we still here?",
		"Friday! Don't start anything big.",
		"Nearly the weekend. Look busy.",
		"Friday afternoon: nap o'clock.",
		"Ship it Monday. Trust the dragon.",
	],
	"weekend": [
		"It's the weekend! Go outside. Take me.",
		"Weekend! No meetings for dragons.",
		"You, here, on a weekend? Bold.",
		"Weekend plans: sit on treasure. Yours?",
		"Saturday-ish rules: naps are compulsory.",
	],
	"newyear": [
		"Happy New Year! My resolution is gold.",
		"New year, same dragon. You're welcome.",
	],
	"valentine": [
		"Happy Valentine's. I got you... nothing.",
		"Roses are red, I'm mostly green.",
	],
	"halloween": [
		"Happy Halloween. I'm going as a dragon.",
		"Boo! Scared? Just a bit?",
	],
	"christmas": [
		"Merry Christmas! Where's my present?",
		"Ho ho ho. I've been very good. Mostly.",
	],
	"commits": [
		"That's %d commits today. Show-off.",
		"%d commits! My hoard is jealous.",
		"Commit number %d. Who's counting? Me.",
		"%d today. Leave some for tomorrow.",
	],
	"fails": [
		"Fail number %d. I believe in you, barely.",
		"%d in a row. Shall I just burn it?",
		"That's %d. The computer is winning.",
		"%d fails. Snack break? Snack break.",
	],
	"comeback": [
		"It passed! After %d goes. Legend.",
		"%d fails and then THAT. Beautiful.",
		"Victory! We don't speak of the other %d.",
	],
	"pc_low": [
		"I'm running out of zap. So are you.",
		"Battery's low. Feed it. Quickly.",
		"The battery is sad. I can hear it.",
		"Plug me in. I mean it. Well, it.",
	],
	"pc_plugged": [
		"Ahh. Power. Delicious.",
		"Charging. I felt that.",
		"Saved by the cable.",
		"Zap! Much better.",
	],
	"pc_busy": [
		"Your fans are louder than my snoring.",
		"It's working hard. Unlike me.",
		"Warm in here. Nice.",
		"Something is eating your computer.",
	],
	"pc_disk": [
		"Your disk is nearly full. Even hoards end.",
		"No room left! Throw out a tab or two.",
		"The disk is stuffed. Like me after lunch.",
	],
	"gaming": [
		"How's %s going? Winning? Lie to me.",
		"So this is %s. I see. I don't.",
		"I'm watching you play %s. No pressure.",
		"Is %s supposed to look like that?",
		"You and %s again. Should I be jealous?",
		"I'd be brilliant at %s. No thumbs, though.",
		"Any treasure in %s? Asking for me.",
		"Good move. I think. Was it a move?",
		"If you lose at %s, blame the dragon.",
		"Behind you! Just kidding. Maybe.",
		"I'm learning %s by staring. Nearly got it.",
		"That looked expensive.",
	],
	"both": [
		"A game AND a video? Two eyes, I suppose.",
		"Playing %s and watching telly. Greedy.",
		"Which one are you actually looking at?",
		"I'll watch the video. You mind %s.",
		"Two screens of fun. One dragon. Hmm.",
		"You'll miss the good bit. Of both.",
	],
	"triple": [
		"Game, video AND music?! My head!",
		"Three things at once. Are you an octopus?",
		"%s, a video and a tune. Show-off.",
		"I can't dance AND watch both. Watch me try.",
		"Your brain has more tabs than your browser.",
		"All that's missing is a sandwich.",
	],
	"chase": [
		"I'm gonna get ya!",
		"Come here, little arrow!",
		"That pointer looks tasty.",
		"Don't move. Or do. More fun.",
		"Mine in three, two...",
		"Here, clicky clicky.",
		"You weren't using that, were you?",
	],
	"yoink": [
		"Yoink!",
		"Got it!",
		"Mine now!",
		"Ha! Finders keepers.",
		"Yoinky sploinky!",
		"Nom. Pointer.",
		"This is my arrow now.",
	],
	"aww": [
		"Awww.",
		":(",
		"Aww, so close.",
		"It got away.",
		"Rude. I almost had it.",
		"Fine. Keep your arrow.",
		"Hmph. Next time.",
	],
	"mutter": [
		"Is a pixel a kind of treasure?",
		"I could nap. I could also nap.",
		"What if the cursor is a tiny bird?",
		"My left horn itches.",
		"I'm thinking about gold. Again.",
		"Do taskbars have dragons under them?",
		"Hum de dum. Dragon business.",
		"I had a thought. It flew off.",
		"Knights are just tinned snacks.",
		"One day I'll count every coin. Twice.",
		"Wings: fine. Tail: fine. Me: splendid.",
		"I wonder what clouds taste like.",
		"If I sit very still, am I an icon?",
		"Fire is just spicy breathing.",
		"You type a lot. I roar a lot. Same thing.",
		"Somewhere, a sheep is worried.",
	],
}

## The longest line of your own that fits in the bubble comfortably.
const OWN_LONGEST := 90
## What a new file of your own lines starts with.
const OWN_HELP := """# Things for Bramble to say, one on each line. Save, and he picks them up.
#
# A plain line is something he mutters to himself:
#   I smell biscuits.
#
# Start a line with a moment to use it then instead:
#   back: Welcome back, boss.
#   commit: Another fine commit.
#
# Moments: %s
# Lines longer than %d letters are left out. Lines starting with # are ignored.
"""

var own_file := "user://lines.txt"
var _own := {}
var _own_read := -1
## What the game on now is called, or "".
var game_name := ""
## The remark waiting to be made, or "".
var pending := ""
## Whether what is in use fills its screen, and where its middle is.
var fills := false
var middle := Vector2i.ZERO

var _now := 0.0
var _waiting_since := 0.0
var _spoke_at := -1e9
var _said_at := {}
var _date := ""
var _commits := 0
var _fails := 0
var _numbers := {}
var _quipped_at := -1e9
var _bags := {}
var _program := 0
var _games := {}
var _changes: Array[float] = []
var _gone := false
var _worked := 0.0
var _heard_at := -1.0
var _idle := 0
var _look := FIRST_LOOK
var _today := func() -> Dictionary: return Time.get_datetime_dict_from_system()


func _process(delta: float) -> void:
	_now += delta
	if pending and _now - _waiting_since > FRESH:
		pending = ""
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		_check_the_clock()


## Notices a time of day or a date worth a greeting, unless you seem to be away or there is
## already something to say.
func _check_the_clock() -> void:
	if (pending and pending != "mutter") or _idle >= BREAK:
		return
	var today: Dictionary = _today.call()
	var due: Array[String] = []
	var date := "%02d-%02d" % [today.month, today.day]
	if date in HOLIDAYS:
		due.append(HOLIDAYS[date])
	if today.hour >= 5 and today.hour < 11:
		due.append("morning")
	if today.hour >= 12 and today.hour < 14:
		due.append("lunch")
	if today.weekday == 5 and today.hour >= 15 and today.hour < 19:
		due.append("friday")
	if today.weekday in [0, 6] and today.hour >= 9 and today.hour < 20:
		due.append("weekend")
	for moment in due:
		notice(moment)
		if pending and pending != "mutter":
			return
	notice("mutter")


## Forgets what it has seen, as when it is switched off.
func reset() -> void:
	pending = ""
	_program = 0
	_games = {}
	_changes = []
	_gone = false
	_idle = 0
	_worked = 0.0
	_heard_at = -1.0


func heard(idle: int, program: int, game: bool, filled: bool, at: Vector2i) -> void:
	fills = filled
	middle = at
	var since := 0.0 if _heard_at < 0.0 else minf(_now - _heard_at, 5.0)
	_heard_at = _now
	_idle = idle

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
	if _today.call().hour < LATE_UNTIL and idle < 60:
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
	moment = _count(moment)
	if _now - _said_at.get(moment, -1e9) < AGAIN[moment]:
		return
	if moment not in EVENTS and (pending in EVENTS or (pending in ["game", "back"] and moment not in ["game", "back"])):
		return
	pending = moment
	_waiting_since = _now


func is_due(level: int) -> bool:
	if pending == "mutter":  # not soon after starting, either
		return _now - maxf(_spoke_at, 0.0) >= MUTTER_GAPS[level]
	var gaps: Array = EVENT_GAPS if pending in EVENTS else GAPS
	return pending != "" and _now - _spoke_at >= gaps[level]


## Reads your own lines again if the file has changed.
func _read_own() -> void:
	var changed := int(FileAccess.get_modified_time(own_file)) if FileAccess.file_exists(own_file) else 0
	if changed == _own_read:
		return
	_own_read = changed
	_own = {}
	_bags = {}
	if not changed:
		return
	for line in FileAccess.get_file_as_string(own_file).split("\n"):
		var words := line.strip_edges()
		if words.is_empty() or words.begins_with("#"):
			continue
		var moment := "mutter"
		var named := words.get_slice(":", 0).strip_edges().to_lower()
		if ":" in words and named in LINES:
			moment = named
			words = words.substr(words.find(":") + 1).strip_edges()
		if words and words.length() <= OWN_LONGEST:
			if moment not in _own:
				_own[moment] = []
			_own[moment].append(words)


## Opens your file of lines, making it first if there is none.
func edit_own() -> void:
	if not FileAccess.file_exists(own_file):
		var file := FileAccess.open(own_file, FileAccess.WRITE)
		if not file:
			return
		file.store_string(OWN_HELP % [", ".join(LINES.keys()), OWN_LONGEST])
		file.close()
	OS.shell_open(ProjectSettings.globalize_path(own_file))


## Keeps the day's count of commits and the run of failures, and swaps in a remark about the
## number when it has reached one worth saying. Forgotten when he closes.
func _count(moment: String) -> String:
	if moment not in ["commit", "fail", "pass"]:
		return moment
	var today: Dictionary = _today.call()
	var date := "%02d-%02d" % [today.month, today.day]
	if date != _date:
		_date = date
		_commits = 0
		_fails = 0
	match moment:
		"commit":
			_commits += 1
			if _commits in MILESTONES:
				_numbers["commits"] = _commits
				return "commits"
		"fail":
			_fails += 1
			if _fails >= FAIL_STREAK:
				_numbers["fails"] = _fails
				return "fails"
		"pass":
			var after := _fails
			_fails = 0
			if after >= FAIL_STREAK:
				_numbers["comeback"] = after
				return "comeback"
	return moment


## The words for the waiting remark. Each is used once before any comes round again.
func take() -> String:
	var moment := pending
	pending = ""
	_spoke_at = _now
	_said_at[moment] = _now
	return _draw_line(moment)


## An answer to something you have just done to him, or "" if it is too soon for one.
func quip(moment: String, level: int) -> String:
	if level == 0:
		return ""
	if moment not in ALWAYS:
		if _now - _said_at.get(moment, -1e9) < QUIP_GAPS[level] * 3.0:
			return ""
		if moment not in QUIP_NOW and _now - _quipped_at < QUIP_GAPS[level]:
			return ""
	_quipped_at = _now
	_said_at[moment] = _now
	return _draw_line(moment)


func _draw_line(moment: String) -> String:
	_read_own()
	if not _bags.get(moment):
		var bag: Array = LINES[moment] + _own.get(moment, [])
		bag.shuffle()
		_bags[moment] = bag
	var line: String = _bags[moment].pop_back()
	return line.replace("%d", str(_numbers.get(moment, 0))).replace("%s", game_name if game_name else "this game")
