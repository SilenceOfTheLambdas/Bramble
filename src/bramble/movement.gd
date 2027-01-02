extends "res://src/bramble/part.gd"
## Plays his clips one after another, where their pictures match, and moves the window along with them.

const WALK_CYCLE := 1.0
const IDLE_CYCLE := 4.0
const FLAPS_PER_SECOND := 1.6
const BREATH_CYCLE := 3.6
## Window speed that matches the planted feet: 0.17 model units (190 picture
## pixels each) travelled in the 65% of a step that a foot is on the ground.
## In picture pixels: see walk_speed.
const WALK_SPEED := 0.17 * 190.0 / (0.65 * WALK_CYCLE)
const FLY_SPEED := 120.0
const CLIMB_SPEED := 110.0
## Bramble glides this high until the wings are up, then lands.
const LANDING_HEIGHT := 26.0
## How much faster he walks on an errand.
const TROT := 1.7
## How much faster everything goes when the hoard needs defending.
const RUSH_TROT := 3.2
const RUSH_FLIGHT := 2.6
const RUSH_FLAPS := 1.6
const RUSH_MOVES := 1.8

const ANTICS := ["sneeze", "dizzy", "toast"]
## How far a sneeze shoves him backwards, in the units of a rendered picture.
const RECOIL := 110.0
## Movements that play once, in seconds. Each joins two poses, so the pictures
## never jump: standing, mid-walk, mid-flight and curled up.
const MOVES := {
	"setoff": 0.5, "halt": 0.5, "halthalf": 0.5,
	"takeoff": 0.75, "land": 0.8,
	"turn": 1.2, "turnback": 1.2, "flyturn": 1.2, "flyturnback": 1.2,
	"circle": 2.6, "settle": 3.2, "fire": 2.2,
	"pickup": 0.22, "letgo": 0.3, "splat": 0.9, "dazed": 3.2,
	"settledown": 3.6, "slip": 2.3,
	"plonk": 2.0, "peek": 2.8, "laugh": 3.2, "fright": 3.0, "cheer": 2.6,
	"cue": 0.8, "bopdown": 1.1, "spinup": 0.6, "cowon": 0.5,
	"peton": 0.4, "rollon": 0.9,
	"stalk": 2.8, "spring": 1.7, "fumble": 2.4,
	"sneeze": 5.0, "dizzy": 5.0, "toast": 6.75,
}

var walk_speed := 0.0
var wants_turn := false
var landing_from := 0.0
var cruise_altitude := 200.0
var _pace := 1.0
## When the window last moved.
var moved_at := 0.0


## Moving the window is slow, even to where it already is.
func place_window(at: Vector2i) -> void:
	if at != pet.get_window().position:
		pet.get_window().position = at
		moved_at = pet.time


## Somebody touched the treasure, or the pointer is there for the taking.
func is_rushing() -> bool:
	return pet.state == "hunt" or (pet.state == "steal" and not pet.stealing.has_pointer) or (pet.state == "visit" and pet.errands.after in ["guard", "hunt"]) or pet.state == "leave" or (pet.state == "go" and pet.errands.then == "blast") or (pet.state == "blast" and pet.clip != "fire")


func fly_speed() -> float:
	return FLY_SPEED * (RUSH_FLIGHT if is_rushing() else 1.0)


func _climb_speed() -> float:
	if pet.state == "leave":
		return CLIMB_SPEED * pet.leaving.LEAVING_CLIMB
	return CLIMB_SPEED * (RUSH_FLIGHT if is_rushing() else 1.0)


## Moves the current clip on. Changes happen only where the pictures match.
func play(delta: float) -> void:
	if pet.state != "held" and pet.clip == {"potter": "walk", "sleep": "coiled", "perch": "dangle"}.get(pet.state, pet.state):
		pet.state_left -= delta
		if pet.state == "potter" and pet.state_left < pet.POTTER_SECONDS * 0.45 and pet.state_left + delta >= pet.POTTER_SECONDS * 0.45:
			wants_turn = true
		if pet.state_left <= 0.0:
			pet.start(pet.next_state())

	if pet.state == "dance" and (pet.clip in pet.dancing.DANCES or pet.clip == "cow"):
		pet.state_left -= delta
		if pet.state_left <= 0.0:
			pet.start(pet.next_state())

	var before: float = pet.progress
	if pet.clip in pet.dancing.DANCES or pet.clip == "cow":
		pet.dancing.play(delta)
		return
	if pet.clip in MOVES:
		var pace := 1.0
		if pet.clip == "settle" and pet.state != "sleep":
			pace = -1.3  # getting up again
		elif pet.clip == "settledown" and pet.state != "perch":
			pace = -2.0
		elif pet.clip == "plonk" and pet.state != "view":
			pace = -1.3
		elif (pet.clip in pet.dancing.DANCE_STEPS or pet.clip == "cowon") and not pet.dancing.going_up:
			pace = -1.0
		elif pet.clip == "peton" and pet.state != "pet":
			pace = -1.0
		elif pet.clip == "rollon" and not (pet.state == "pet" and pet.petting.treating):
			pace = -1.3  # back onto his feet
		elif pet.clip == "stalk" and pet.state != "pounce":
			pace = -2.5  # thinks better of it
		elif pet.clip in ["spring", "fumble"] and pet.state != "pounce":
			pace = 1.8
		elif pet.clip == "circle" and pet.state not in ["circle", "sleep"]:
			pace = 2.0  # woken while circling: hurry round
		if is_rushing():
			pace *= RUSH_MOVES
		pet.progress += delta * pace / MOVES[pet.clip]
		if pet.progress >= 1.0 or pet.progress <= 0.0:
			_finish(pet.progress >= 1.0)
		return

	_pace = move_toward(_pace, (RUSH_TROT if is_rushing() else TROT) if pet.state == "go" else 1.0, delta * (6.0 if is_rushing() else 1.5))
	var pace := 1.0
	if pet.clip == "walk":
		pace = _pace
	elif pet.clip == "fly" and is_rushing():
		pace = RUSH_FLAPS
	elif pet.clip == "view" and pet.state != "view":
		pace = 3.0  # get to where the pictures match
	elif pet.clip == "idle" and pet.state in ["pet", "pounce"]:
		pace = 5.0  # get to where the pictures match
	elif pet.clip in ["pet", "roll"] and pet.state != "pet":
		pace = 2.5
	pet.progress += delta * pace / {"pet": 1.6, "roll": 1.5, "idle": IDLE_CYCLE, "walk": WALK_CYCLE, "fly": 1.0 / FLAPS_PER_SECOND, "coiled": BREATH_CYCLE, "dangle": 4.2, "view": 5.0, "held": 0.9, "tumble": 0.5}[pet.clip]
	var wrapped: bool = pet.progress >= 1.0
	pet.progress = fposmod(pet.progress, 1.0)
	match pet.clip:
		"idle":
			if pet.state == "pet":
				if wrapped or (before < 0.5 and pet.progress >= 0.5):
					leave_standing()
			elif wrapped and pet.state != "idle":
				leave_standing()
		"pet":  # the rubbing is level half way round as well as at the start
			var level: bool = wrapped or (before < 0.5 and pet.progress >= 0.5)
			if level and pet.state != "pet":
				begin("peton", 1.0)
			elif wrapped and pet.petting.treating:
				begin("rollon")
		"roll":
			if wrapped and not (pet.state == "pet" and pet.petting.treating):
				begin("rollon", 1.0)
		"coiled":
			if pet.state != "sleep":  # the breathing is slight enough to wake at any point
				begin("settle", 1.0)
		"view":
			if pet.state != "view":
				if wrapped or is_rushing():
					begin("plonk", 1.0)
			elif wrapped:
				var roll: float = randf() - pet.watching.REACTION_CHANCE[pet.menu.chaos]
				if roll < 0.0:
					begin(pet.watching.REACTIONS.pick_random())
				elif roll < pet.watching.PEEK_CHANCE:
					begin("peek")
		"dangle":
			if pet.state != "perch":
				begin("settledown", 1.0)
		"walk":
			if wrapped or (before < 0.5 and pet.progress >= 0.5):
				_step_taken(0.0 if wrapped else 0.5)
		"fly":
			if wrapped and wants_turn:
				_begin_turn()
			elif wrapped and pet.state == "perch" and pet.perching.is_over():
				pet.perching.is_on = true
				pet.perching.ride = []
				landing_from = pet.altitude - pet.perching.height()
				begin("land")
			elif wrapped and not _stays_up() and pet.altitude <= LANDING_HEIGHT:
				landing_from = pet.altitude
				begin("land")


func begin(next: String, from := 0.0) -> void:
	pet.clip = next
	pet.progress = from


func _begin_turn() -> void:
	wants_turn = false
	begin(("flyturn" if pet.clip == "fly" else "turn") + ("back" if pet.direction > 0 else ""))
	pet.direction = -pet.direction


func leave_standing() -> void:
	if pet.perching.is_on:
		if pet.state == "perch":
			begin("settledown")
		else:  # everything else happens on the ground, so fly down first
			pet.perching.forget()
			begin("takeoff")
		return
	match pet.state:
		"talk":
			begin("idle")
		"pounce":
			if pet.pouncing.is_behind(pet.pointer()):
				begin("setoff")
			else:
				pet.pouncing.begin()
		"pet":
			begin("peton")
		"fly":
			begin("takeoff")
		"sleep":
			begin("settle")
		"view":
			begin("plonk")
		"dance":
			pet.dancing.going_up = true
			begin("cue")
		"fire", "blast":
			begin("fire")
		"sneeze", "dizzy", "toast":
			begin(pet.state)
		"fetch", "leave", "steal", "visit", "perch", "hunt":
			begin("takeoff")
		"drop":
			pet.hoard.add(pet.errands.loot, Vector2(pet.get_window().position) + pet.errands.loot_sprite.position)
			pet.errands.loot = ""
			pet.start("idle")
			begin("idle")
		"go":
			var distance := absf(pet.errands.target_x - pet.x)
			if distance > pet.errands.FAR:
				pet.errands.coming_down = false
				begin("takeoff")
			elif distance <= pet.errands.NEAR and pet.errands.target_facing in [0, pet.direction]:
				pet.start(pet.errands.then)
				leave_standing()
			else:
				begin("setoff")
		"idle":
			begin("idle")
		_:
			begin("setoff")


## Called each half cycle of the walk, when one of the back feet lifts.
func _step_taken(phase: float) -> void:
	if pet.state == "go":
		var ahead: float = (pet.errands.target_x - pet.x) * pet.direction
		if absf(ahead) <= pet.errands.NEAR and pet.errands.target_facing in [0, pet.direction]:
			pet.start(pet.errands.then)
		else:
			wants_turn = ahead < -pet.errands.NEAR or absf(ahead) <= pet.errands.NEAR
	if pet.state == "pounce":  # turn round to it first, then stop
		wants_turn = pet.pouncing.is_behind(pet.pointer())
	# Mirrored pictures swap the near and far legs, which puts them half a cycle out.
	if phase == (0.0 if pet.direction < 0 else 0.5):
		if wants_turn:
			_begin_turn()
			return
		if pet.state == "circle":
			begin("circle")
			return
	if pet.state == "pounce" and wants_turn:
		return  # walk on until the step it turns on
	var too_far: bool = pet.state == "go" and absf(pet.errands.target_x - pet.x) > pet.errands.FAR
	if too_far or pet.state not in ["walk", "potter", "circle", "go"]:
		begin("halthalf" if phase == 0.5 else "halt")


func _finish(at_end: bool) -> void:
	# Where the walk carries on from after turning or circling.
	var phase := 0.0 if pet.direction < 0 else 0.5
	match pet.clip:
		"setoff":
			begin("walk")
		"takeoff":
			begin("fly", 0.4)
		"flyturn", "flyturnback":
			begin("fly")
		"turn", "turnback":
			begin("walk", phase)
			if pet.state in ["go", "pounce"]:
				_step_taken(phase)
		"circle":
			if pet.state == "circle":
				pet.start("sleep")
			begin("walk", phase)
			_step_taken(phase)
		"fire":
			if pet.state in ["fire", "blast"]:
				pet.start("idle")
			leave_standing()
		"settle":
			if at_end:
				begin("coiled")
			else:
				leave_standing()
		"settledown":
			if at_end:
				begin("dangle")
			else:
				leave_standing()
		"slip":
			pet.perching.fall_off()
		"plonk":
			if at_end:
				begin("view")
			else:
				leave_standing()
		"peek", "laugh", "fright", "cheer":
			begin("view")
		"cue", "bopdown", "spinup":
			# The level reached: this step's dance, or the one below after going back down.
			var level: int = pet.dancing.DANCE_STEPS.find(pet.clip) - (0 if at_end else 1)
			if level < 0:
				leave_standing()
			else:
				pet.dancing.next_step(level)
		"cowon":
			if at_end:
				begin("cow")
			else:
				pet.dancing.next_step(0)
		"stalk":
			# A button held down or a full screen calls it off. A pointer that has moved
			# makes him go for where it was, and miss.
			if pet.state == "pounce" and at_end and not pet.hotkey.busy:
				var dodged: bool = Vector2(pet.pointer() - pet.pouncing.prey).length() > pet.pouncing.DODGE
				begin("fumble" if dodged or randf() < pet.pouncing.FUMBLE_CHANCE else "spring")
			else:
				if pet.state == "pounce":
					pet.start("idle")
				leave_standing()
		"spring", "fumble":
			if pet.clip == "fumble" and pet.state == "pounce":
				pet.talking.quip("missed")
			if pet.state == "pounce":
				pet.start("idle")
			leave_standing()
		"peton":
			if at_end:
				begin("pet")
			else:
				leave_standing()
		"rollon":
			begin("roll" if at_end else "pet")
		"pickup":
			begin("held")
		"letgo":
			begin("fly")
		"splat":  # peel off and drop
			begin("tumble")
			pet.throwing.speed = Vector2(-pet.throwing.wall) * 110.0
			pet.throwing.spin = signf(pet.throwing.spin) * 4.0
			pet.throwing.middle -= Vector2(pet.throwing.wall) * 0.3 * pet.throwing.reach()
		"dazed":
			pet.start("deliver" if pet.errands.loot else "idle")
			leave_standing()
		_:  # halted or landed
			leave_standing()


func move(delta: float) -> void:
	if pet.state == "held":
		pet.throwing.hang(delta)
		return
	if pet.clip == "slip":  # hanging in the air for a moment
		place_window(Vector2i(roundi(pet.x - pet.look.margin), roundi(DisplayServer.screen_get_usable_rect(pet.screen).end.y - pet.look.soles - pet.altitude)))
		return
	if pet.perching.is_on:
		pet.perching.ride_along(delta)
		return
	if pet.state == "thrown" and pet.clip != "dazed":
		pet.throwing.hurtle(delta)
		return
	pet.look.angle = move_toward(pet.look.angle, 0.0, delta * 5.0)
	pet.look.squash = move_toward(pet.look.squash, 0.0, delta * 2.5)
	if pet.clip in pet.pouncing.POUNCES:
		# A click while he has it pinned sends him off it at once.
		if pet.clip == "spring" and pet.hotkey.busy and pet.pouncing.time_in(pet.clip, pet.progress) > 0.7 and pet.pouncing.time_in(pet.clip, pet.progress) < 0.87:
			pet.progress = inverse_lerp(0.54, 1.0, 0.87)
		pet.pouncing.move()
		return
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var window := pet.get_window()
	var speed := 0.0
	var heading := float(pet.direction)
	match pet.clip:
		"sneeze":  # shoved back, fast and then slowing
			var u := clampf(inverse_lerp(0.58, 0.72, pet.progress), 0.0, 1.0)
			speed = -RECOIL * pet.look.NORMAL_SCALE * pet.menu.size_factor * 6.0 * u * (1.0 - u) / (0.14 * MOVES["sneeze"])
		"walk":
			speed = walk_speed * _pace
		"setoff":
			speed = walk_speed * smoothstep(0.0, 1.0, pet.progress)
		"halt", "halthalf":
			speed = walk_speed * smoothstep(1.0, 0.0, pet.progress)
		"takeoff":
			var off := smoothstep(0.55, 1.0, pet.progress)
			speed = fly_speed() * off
			pet.altitude += _climb_speed() * off * delta
		"land":
			speed = fly_speed() * smoothstep(0.5, 0.0, pet.progress)
			pet.altitude = landing_from * smoothstep(0.4, 0.0, pet.progress)
		"turn", "turnback", "flyturn", "flyturnback":
			# The window follows the curve: slowing, then setting off back.
			speed = fly_speed() if pet.clip.begins_with("fly") else walk_speed
			heading = -pet.direction * cos(PI * lerpf(pet.progress, smoothstep(0.0, 1.0, pet.progress), 0.6))
	if pet.clip.begins_with("fly"):
		speed = fly_speed()
		if pet.state == "steal":
			speed = pet.stealing.swoop(delta)
		elif pet.state == "hunt":
			speed = pet.defending.hunt(delta)
		elif pet.state == "perch":
			speed = pet.perching.approach()
		var target := cruise_altitude if _stays_up() else LANDING_HEIGHT * 0.9
		pet.altitude = move_toward(pet.altitude, target, _climb_speed() * delta)

	var left_edge := area.position.x
	var right_edge: float = area.end.x - pet.look.size.x
	var inside: bool = pet.x >= left_edge and pet.x <= right_edge
	if pet.state == "fetch" and not inside and pet.clip == "fly" and is_out_of_sight():
		pet.errands.away_left -= delta
		if pet.errands.away_left <= 0.0:
			pet.errands.come_back_with_loot()
	else:
		pet.x += heading * speed * delta

	# Turning waits for the right moment in the step or wingbeat, so ask early.
	var ahead: float = (pet.x - left_edge) if pet.direction < 0 else (right_edge - pet.x)
	if pet.state == "fetch" or (pet.state == "leave" and pet.errands.exit):
		wants_turn = pet.direction != pet.errands.exit
	elif pet.state == "visit":
		wants_turn = pet.direction != pet.errands.exit
		if pet.clip == "fly":
			pet.errands.cross_over()
			area = DisplayServer.screen_get_usable_rect(pet.screen)
	elif pet.state == "go":
		if pet.clip == "fly":
			wants_turn = inside and (pet.errands.target_x - pet.x) * pet.direction < -40.0
	elif pet.state in ["steal", "perch", "hunt"]:
		pass  # pet.stealing.swoop and pet.perching.approach decide
	elif pet.clip == "walk" and ahead < walk_speed * (WALK_CYCLE + 0.4):
		wants_turn = true
	elif pet.clip == "fly" and ahead < FLY_SPEED * (1.0 / FLAPS_PER_SECOND + 0.4):
		wants_turn = true
	if inside and pet.state not in ["fetch", "visit"] and not (pet.state == "leave" and pet.errands.exit):
		pet.x = clampf(pet.x, left_edge, right_edge)
	if pet.state == "leave" and pet.clip.begins_with("fly") and pet.leaving.is_gone():
		pet.leaving.vanish()
		return
	place_window(Vector2i(roundi(pet.x - pet.look.margin), roundi(area.end.y - pet.look.soles - pet.altitude)))
	if pet.stealing.has_pointer:
		pet.stealing.pointer_put = Vector2i(pet.look.mouth_on_screen())
		pet.put_pointer(pet.stealing.pointer_put)


## How high to fly for the mouth to be level with this point on the screen.
func height_to_reach(y: float) -> float:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	return area.end.y - pet.look.soles + pet.look.mouths["fly"][0][0].y - y


## Whether Bramble keeps its height, or comes down to land.
func _stays_up() -> bool:
	if pet.state == "go" and not pet.errands.coming_down:
		var area := DisplayServer.screen_get_usable_rect(pet.screen)
		var ahead: float = (pet.errands.target_x - pet.x) * pet.direction
		var inside: bool = pet.x >= area.position.x and pet.x <= area.end.x - pet.look.size.x
		var run: float = pet.altitude * FLY_SPEED / CLIMB_SPEED + (150.0 if is_rushing() else 90.0)
		pet.errands.coming_down = inside and (absf(ahead) < 200.0 or (ahead > 0.0 and ahead < run))
	return pet.state in ["fly", "fetch", "leave", "steal", "visit", "perch", "hunt"] or (pet.state == "go" and not pet.errands.coming_down)


func is_out_of_sight() -> bool:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	return pet.x < area.position.x - pet.look.size.x - 20.0 or pet.x > area.end.x + 20.0
