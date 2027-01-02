extends "res://src/bramble/part.gd"
## How Bramble looks: which picture to show, where the effects go round it, and his outline for clicks.

## Screen pixels per pixel of the rendered pictures, at normal size.
const NORMAL_SCALE := 0.36
## tools/shrink.gd makes the pictures at this scale, the largest size on the menu.
## Run it again after changing this.
const ART_SCALE := 0.45
const HOP_HEIGHT := 6.0
## How many pictures to keep ready: more than the longest loop, so that loops load only once.
const PICTURES_KEPT := 80

## How many pictures each animation has, and the ones loaded lately, oldest first.
var counts := {}
var _pictures := {}
## Set by the size on the menu. "ratio" is against ART_SCALE, where distances were tuned.
var ratio := 1.0
## Empty room on both sides of the picture, for the flames.
var margin := 0.0
## Outlines and mouths as rendered, before scaling.
var _raw := {}
## Outline of each animation in screen pixels, facing left.
var _hulls := {}
## Where the mouth is in each picture, and a point ahead of it, by animation.
var mouths := {}
var sprite := Sprite2D.new()
var antics := preload("res://src/effects/antics.gd").new()
var _snores: Array[Label] = []
## Size of the picture; the window also has a margin on each side.
var size := Vector2.ZERO
## Height of the soles below the top of the window.
var soles := 0.0
## How the picture is turned and squashed.
var angle := 0.0
var squash := 0.0
var stars := preload("res://src/effects/stars.gd").new()
var hearts := preload("res://src/effects/hearts.gd").new()
var dust := preload("res://src/effects/dust.gd").new()
var _shape_key := ""


func read_frames() -> void:
	_raw = JSON.parse_string(FileAccess.get_file_as_string("res://art/small/frames.json"))
	for animation: String in _raw:
		counts[animation] = int(_raw[animation].count)


## A picture of an animation. Loading one takes about a millisecond, and all of them would
## take up a few hundred megabytes, so only the latest are kept.
func _picture(animation: String, i: int) -> Texture2D:
	var path := "res://art/small/%s/%03d.png" % [animation, i]
	if path not in _pictures:
		if _pictures.size() >= PICTURES_KEPT:
			_pictures.erase(_pictures.keys()[0])
		_pictures[path] = load(path)
	return _pictures[path]


## Fits everything to the size on the menu, keeping Bramble's middle where it was.
func resize() -> void:
	var art: float = NORMAL_SCALE * pet.menu.size_factor
	ratio = art / ART_SCALE
	margin = 130.0 * ratio
	pet.movement.walk_speed = pet.movement.WALK_SPEED * art
	var middle: float = pet.x + size.x / 2.0
	size = (_picture("idle", 0).get_size() * ratio).round()
	pet.x = middle - size.x / 2.0
	for animation: String in _raw:
		var hull := PackedVector2Array()
		for point: Array in _raw[animation].hull:
			hull.append(Vector2(point[0], point[1]) * art)
		_hulls[animation] = hull
		mouths[animation] = []
		for spot: Array in _raw[animation].get("mouth", []):
			var spots := PackedVector2Array()
			for i in range(0, spot.size(), 2):
				spots.append(Vector2(spot[i], spot[i + 1]) * art)
			mouths[animation].append(spots)
		# Curling up has one head position for all its pictures. Give every picture one:
		# reading past the end crashes the packaged program.
		while mouths[animation] and mouths[animation].size() < counts[animation]:
			mouths[animation].append(mouths[animation][-1])
	soles = _lowest("idle") - 5.0 * art
	pet.voice.pitch = 1.0 / sqrt(pet.menu.size_factor)
	pet.fire.flames.scale = Vector2.ONE * ratio
	stars.scale = Vector2.ONE * art
	dust.scale = Vector2.ONE * art
	pet.fire.flames.put_out()
	_shape_key = ""
	# Legs that hang over the edge of a window need more room below.
	pet.get_window().size = Vector2i(roundi(size.x + 2.0 * margin), ceili(size.y + 30.0 * art))


func _lowest(animation: String) -> float:
	var lowest := 0.0
	for point: Vector2 in _hulls[animation]:
		lowest = maxf(lowest, point.y)
	return lowest


## The mouth in the window, and which way it points.
func mouth() -> Array[Vector2]:
	var picked := _pick()
	var spot: PackedVector2Array = mouths[picked[0]][picked[1]]
	var at := spot[0]
	var heading := (spot[1] - spot[0]).normalized()
	if picked[2]:
		at.x = size.x - at.x
		heading.x = -heading.x
	return [at + Vector2(margin, 0), heading]


func mouth_on_screen() -> Vector2:
	return Vector2(pet.get_window().position) + mouth()[0]


## Which picture to draw: [animation, frame number, mirrored to face right].
func _pick() -> Array:
	var count: int = counts[pet.clip]
	var right: bool = pet.direction > 0
	match pet.clip:
		"turnback", "flyturnback":
			# Made from left to right like the others, so these play in reverse.
			return [pet.clip, clampi(int((1.0 - pet.progress) * count), 0, count - 1), false]
		"turn", "flyturn":
			right = false
		"circle":
			# The pictures turn a full circle, starting and ending facing left.
			var offset := 0.5 if right else 0.0
			return [pet.clip, int(fposmod(offset + minf(pet.progress, 0.999), 1.0) * count), false]
	if pet.clip == "fly" and pet.fire.blow >= 0.0:
		return ["flyfire", clampi(int(pet.progress * count), 0, count - 1), right]
	if pet.clip == "idle" and pet.state == "talk" and pet.bubble.mouth:
		return ["talk%d" % pet.bubble.mouth, clampi(int(pet.progress * count), 0, count - 1), right]
	return [pet.clip, clampi(int(pet.progress * count), 0, count - 1), right]


func show() -> void:
	var picked := _pick()
	var animation: String = picked[0]
	var mirrored: bool = picked[2]
	var lift := sin(pet.hop / 0.4 * PI) * HOP_HEIGHT if pet.hop > 0.0 else 0.0
	sprite.texture = _picture(animation, picked[1])
	sprite.flip_h = mirrored
	sprite.centered = false
	# Turned and squashed about the point that stays put: where Bramble is held or
	# touching something.
	var art: float = NORMAL_SCALE * pet.menu.size_factor
	var pivot := Vector2(pet.throwing.MIDDLE.x, soles / art)
	if animation in ["pickup", "held", "letgo"]:
		pivot = pet.throwing.GRIP
	elif animation == "tumble":
		pivot = pet.throwing.MIDDLE
	elif animation == "splat":
		pivot = pet.throwing.WALL
	var spot: Vector2 = pivot * art
	if mirrored:
		spot.x = size.x - spot.x
	sprite.offset = -spot / ratio
	sprite.position = spot + Vector2(margin, -lift)
	if animation in pet.perching.PERCHED:
		sprite.position += pet.perching.shift(mirrored)
	sprite.scale = Vector2(1.0 - squash, 1.0 + squash * 0.15) * ratio
	if animation == "splat":
		sprite.position = Vector2(sprite.position.x, size.y / 2.0) if pet.throwing.wall.x else Vector2(margin + size.x / 2.0, 1.0)
	elif squash:  # squashed downwards, by landing
		sprite.scale = Vector2(1.0 + squash * 0.3, 1.0 - squash) * ratio
	if animation in pet.pouncing.POUNCES:
		var t: float = pet.pouncing.time_in(animation, pet.progress)
		sprite.position += pet.pouncing.shift(mirrored)
		sprite.scale = pet.pouncing.squashed(animation, t) * ratio
		var lands: float = pet.pouncing.LANDINGS.get(animation, 2.0)
		if t >= lands and pet.pouncing.last_time < lands and pet.altitude < 5.0:
			dust.position = sprite.position - pet.pouncing.shift(mirrored)
			dust.puff()
		pet.pouncing.last_time = t
	else:
		pet.pouncing.last_time = 0.0
	var turned: float = pet.throwing.held_angle() if pet.state == "held" else angle
	sprite.rotation = turned

	pet.errands.loot_sprite.visible = pet.errands.loot != ""
	if pet.errands.loot:
		pet.errands.loot_sprite.texture = pet.hoard.texture(pet.errands.loot)
		pet.errands.loot_sprite.scale = Vector2.ONE * pet.hoard.PIECE / pet.errands.loot_sprite.texture.get_width()
		pet.errands.loot_sprite.position = sprite.position + ((mouth()[0] - spot - Vector2(margin, 0)) * sprite.scale / ratio).rotated(turned) + Vector2(0, 5.0)
		pet.errands.loot_sprite.rotation = sin(pet.time * 6.0) * 0.2

	var dizzy: bool = animation == "fumble" and pet.pouncing.time_in(animation, pet.progress) > 0.75 and pet.pouncing.time_in(animation, pet.progress) < 0.9
	stars.visible = (animation == "dazed" and pet.progress > 0.05 and pet.progress < 0.34) or dizzy or (animation == "dizzy" and pet.progress > 0.62 and pet.progress < 0.92)
	if stars.visible:
		var crown: Vector2 = mouths[animation][picked[1]][2]
		stars.position = Vector2((size.x - crown.x if mirrored else crown.x) + margin, crown.y - 2.0)
		if dizzy:
			stars.position += pet.pouncing.shift(mirrored)

	if animation in pet.movement.ANTICS:
		antics.show_antic(animation, pet.progress, mouths[animation][picked[1]], mirrored, size.x, margin, NORMAL_SCALE * pet.menu.size_factor)
	else:
		antics.show_antic()

	hearts.visible = pet.petting.stroked
	if pet.petting.stroked:
		var head := Vector2(size.x * 0.3, size.y * 0.5)  # curled up or lying on a window
		if animation not in ["coiled", "dangle", "settle", "settledown"]:
			# The top of the head, or for older pictures, a little above the mouth.
			var spots: PackedVector2Array = mouths[animation][picked[1]]
			head = spots[2] if spots.size() > 2 else spots[0] - Vector2(0, 25.0 * ratio)
		if mirrored:
			head.x = size.x - head.x
		hearts.scale = Vector2.ONE * ratio
		hearts.position = Vector2(head.x + margin, maxf(head.y, 46.0 * ratio))
	var asleep: bool = (animation == "coiled" and pet.state == "sleep") or (animation == "dangle" and pet.state == "perch")
	for i in _snores.size():
		var rise := fposmod(pet.time * 0.4 + i / 3.0, 1.0)
		var at := Vector2(0.3 - rise * 0.14, 0.52 - rise * 0.25) * size
		if mirrored:
			at.x = size.x - at.x - 10.0
		_snores[i].position = at + Vector2(margin, 0)
		_snores[i].modulate.a = sin(rise * PI)
		_snores[i].visible = asleep

	_set_shape(animation, mirrored)


## The click area. Windows also clips drawing to it, so it covers the whole
## animation, the hop, and the sleeping z's.
func _set_shape(animation: String, mirrored: bool) -> void:
	var key := "%s %s %s %s %s" % [animation, mirrored, pet.errands.loot, pet.petting.stroked, animation == "flyfire"]
	if key == _shape_key:
		return
	_shape_key = key
	var points := PackedVector2Array()
	for point: Vector2 in _hulls[animation]:
		var across := size.x - point.x if mirrored else point.x
		points.append(Vector2(across, point.y))
		points.append(Vector2(across, point.y - HOP_HEIGHT))
	if animation in pet.perching.PERCHED:
		for i in points.size():
			points[i] += pet.perching.shift(mirrored)
	if animation in pet.pouncing.POUNCES:  # shifted like the picture, with room for squashing it
		var foot := Vector2(size.x / 2.0, soles)
		for i in points.size():
			points[i] = foot + (points[i] - foot) * Vector2(1.17, 1.1) + pet.pouncing.shift(mirrored)
	if animation in ["coiled", "dangle"]:
		for corner: Vector2 in [Vector2(0.1, 0.2), Vector2(0.4, 0.2), Vector2(0.4, 0.62)]:
			var across := 1.0 - corner.x if mirrored else corner.x
			points.append(Vector2(across, corner.y) * size)
	if pet.errands.loot:
		for spot: PackedVector2Array in mouths[animation]:
			var at := Vector2(size.x - spot[0].x if mirrored else spot[0].x, spot[0].y + 5.0)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(at + corner * pet.hoard.PIECE * 0.7)
	if animation in ["fire", "sneeze", "toast"]:  # room in front for flames and the stick
		for corner: Vector2 in [Vector2(-margin, 0), Vector2(-margin, size.y), Vector2(size.x * 0.3, size.y)]:
			points.append(Vector2(size.x - corner.x if mirrored else corner.x, corner.y))
	if pet.petting.stroked:  # room for the hearts
		for corner: Vector2 in [Vector2(-margin * 0.5, 0.0), Vector2(size.x + margin * 0.5, 0.0)]:
			points.append(corner)
	if animation in pet.throwing.LOOSE or animation == "flyfire":
		points = [Vector2(-margin, 0), Vector2(size.x + margin, 0), size + Vector2(margin, 0), Vector2(-margin, size.y)]
	for i in points.size():
		points[i].x += margin
	pet.get_window().mouse_passthrough_polygon = Geometry2D.convex_hull(points)


func add_snores() -> void:
	for i in 3:
		var snore := Label.new()
		snore.text = "z"
		snore.add_theme_font_size_override("font_size", 12 + i * 2)
		snore.add_theme_color_override("font_color", Color("f4efd8"))
		snore.add_theme_color_override("font_outline_color", Color("2b2321"))
		snore.add_theme_constant_override("outline_size", 4)
		snore.mouse_filter = Control.MOUSE_FILTER_IGNORE
		snore.visible = false
		pet.add_child(snore)
		_snores.append(snore)
