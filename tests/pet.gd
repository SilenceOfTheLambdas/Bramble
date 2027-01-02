extends "res://src/main.gd"
## Bramble with a pretend pointer and a pretend helper.

const Helper := preload("res://tests/helper.gd")

var fake := Vector2(-900, -900)
## How many times he has moved the pointer.
var puts := 0


func _init() -> void:
	_hotkey.free()
	_hotkey = Helper.new()


func _pointer() -> Vector2i:
	return Vector2i(fake)


func _put_pointer(at: Vector2i) -> void:
	fake = at
	puts += 1
