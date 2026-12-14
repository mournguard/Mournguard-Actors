@tool
class_name ActorStats extends StatContract

const ORIGIN: StringName = &"Mournguard-Actors"
static var MOVE_SPEED: Stat = Stat.Construct(&"move_speed", ORIGIN, "Move Speed")

func _init() -> void:
	origin = ORIGIN
	stats = [MOVE_SPEED]
