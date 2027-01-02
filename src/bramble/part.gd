extends RefCounted
## One part of Bramble: something he does, or how he looks or moves. It keeps what it needs to
## remember, and reaches the rest of him through "pet".

## The node in main.gd. It is not declared as that: when two scripts name each other, Godot keeps
## what it worked out while reading them, which came to nine megabytes.
var pet: Node2D


func _init(bramble: Node2D) -> void:
	pet = bramble
