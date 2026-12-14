@tool
class_name Nav3DMotor extends Component

# TODO: Move this in game consts now that I have them
const UNIT_ACCELERATION = 0.1
const ENTITY_LOOKAT_SPEED = 16.0
const UNIT_DECELERATION_DIST = 10.0
const UNIT_MAX_DECELERATION = 0.6
const UNIT_STEERING_STRENGTH = 2.0

signal movement_start
signal movement_stop

var _lookat_target: Vector3
var _current_velocity: Vector3
var _target_velocity: Vector3
var _direct_movement: bool

var _character: CharacterBody3D
var _navigation_agent: NavigationAgent3D
var _selectable: Selectable

func move_to(global_position: Vector3) -> void:
	_navigation_agent.target_position = global_position
	movement_start.emit()

func move_towards(normal: Vector3) -> void:
	normal = normal.normalized()

	if normal.length():
		if !_direct_movement:
			movement_start.emit()
			_direct_movement = true
	else:
		movement_stop.emit()
		_direct_movement = false

	# TODO: This might still not result in the same behavior between direct and target movement but at least they both end up positioned correctly.
	_target_velocity = (normal - Vector3.UP * _navigation_agent.path_height_offset).normalized() * C(Stats).get_value(ActorStats.MOVE_SPEED)

	_update_velocity()
	_on_velocity_computed(_current_velocity)

func _get_configuration_requirements() -> Array[Variant]: return [Body, Stats]

func _ready() -> void:
	_character = C(Body).get_collision_object()
	_navigation_agent = C(Body).get_navigation_agent()
	_navigation_agent.velocity_computed.connect(_on_velocity_computed)
	_navigation_agent.target_reached.connect(_on_target_reached)
	_selectable = C(Selectable)
	if _selectable:
		if !_selectable.selection_changed.is_connected(_on_selection_changed):
			_selectable.selection_changed.connect(_on_selection_changed)
		_set_avoidance_priority(_selectable.selected)
	_stop()

func _exit_tree() -> void:
	if _selectable and _selectable.selection_changed.is_connected(_on_selection_changed):
		_selectable.selection_changed.disconnect(_on_selection_changed)

func _on_selection_changed(selected_entities: Array) -> void:
	_set_avoidance_priority(selected_entities.has(E()))

func _set_avoidance_priority(selected: bool) -> void:
	if _navigation_agent:
		_navigation_agent.avoidance_priority = 1.0 if selected else 0.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return

	if not _navigation_agent.is_navigation_finished():
		_steer()
	else:
		_stop()

	_gaze(delta)

func _steer() -> void:
	var next := _navigation_agent.get_next_path_position()
	_agent_steer((next - _character.global_position).normalized() * C(Stats).get_value(ActorStats.MOVE_SPEED))

func _agent_steer(v: Vector3) -> void:
	_set_velocity(v)
	_update_velocity()

	if _navigation_agent.avoidance_enabled:
		_navigation_agent.set_velocity(_current_velocity)
	else:
		_on_velocity_computed(_current_velocity)

func _set_velocity(_velocity: Vector3) -> void:
	var decelerate := _navigation_agent.distance_to_target() < UNIT_DECELERATION_DIST
	_target_velocity = _velocity if not decelerate else _velocity.lerp(_velocity * max((_navigation_agent.distance_to_target() - _navigation_agent.target_desired_distance) / UNIT_DECELERATION_DIST, 1 - UNIT_MAX_DECELERATION), .6)

func _update_velocity() -> void:
	if not _current_velocity.is_equal_approx(_target_velocity):
		var dir := (_navigation_agent.target_position - E().global_position).normalized()
		var acceleration := UNIT_ACCELERATION + (1 - _current_velocity.normalized().dot(dir)) * UNIT_STEERING_STRENGTH
		acceleration = min(acceleration, UNIT_ACCELERATION * 2)
		_current_velocity = _current_velocity.slerp(_target_velocity, acceleration)

func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if Engine.is_editor_hint(): return

	if safe_velocity.is_equal_approx(Vector3.ZERO):
		return

	_current_velocity = safe_velocity

	var look_dir: Vector3 = _character.global_position + C(Body).get_collision_object().get_velocity()
	if !look_dir.is_equal_approx(_character.global_position):
		_lookat_target = look_dir

	_execute_move(safe_velocity)

func _on_target_reached() -> void:
	_current_velocity = Vector3.ZERO
	_stop()

func _execute_move(_velocity: Vector3) -> void:
	_character.velocity = _velocity # Internal velocity unrelated to member variable
	_character.move_and_slide()

func _gaze(_delta: float) -> void:
	# Same check as in source to avoid error coming from colinear vectors.
	# See: https://github.com/godotengine/godot/blob/967e2d499acd7d03a3e69002d373880e43fe0e45/core/math/basis.cpp#L1032
	var v_z := (_lookat_target - _character.global_transform.origin).normalized();
	var v_x := Vector3.UP.cross(v_z);
	if v_x.is_zero_approx(): return

	var looking_at := _character.global_transform.looking_at(_lookat_target, Vector3.UP, true)
	_character.global_rotation.y = lerp_angle(_character.global_rotation.y, looking_at.basis.get_euler().y, _delta * ENTITY_LOOKAT_SPEED)

func _stop() -> void:
	if _navigation_agent.target_position == _character.global_position:
		return # Already stopped

	_navigation_agent.target_position = _character.global_position

	_set_velocity(Vector3.ZERO)
	_update_velocity()
	movement_stop.emit()

func _get_configuration_warnings() -> PackedStringArray:
	var warnings := super()
	if !C(Stats) || !C(Stats).get_value(ActorStats.MOVE_SPEED):
		warnings.append("Parent [Stats] component missing required ["+str(ActorStats.MOVE_SPEED)+"] stat.")
	return warnings
