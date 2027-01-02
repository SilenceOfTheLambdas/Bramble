extends RefCounted
## One part of Bramble: something he does, or how he looks or moves. It keeps what it needs to
## remember, and reaches the rest of him through "pet".

var pet: Bramble


func _init(bramble: Bramble) -> void:
	pet = bramble
