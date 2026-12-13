@tool
class_name Interactable extends Component

static var RadialMenuTarget: Entity
static var HoveredInteractable: Interactable
static var SelectedInteractable: Interactable
static var ControllerSelectionLock: Lock = Lock.new("ControllerSelection")
static var InteractionDisplayLock: Lock = Lock.new("InteractionDisplay")
static var _highlights_suppressed: bool = false

static func ToggleHighlights(enabled: bool) -> void:
	_highlights_suppressed = !enabled
	var tree := Engine.get_main_loop() as SceneTree
	if !tree: return
	for interactable: Interactable in tree.get_nodes_in_group("Interactable"):
		interactable.highlight_on() if enabled else interactable.highlight_off()

static func ResetHighlights() -> void:
	_highlights_suppressed = false
	var tree := Engine.get_main_loop() as SceneTree
	if !tree: return
	for interactable: Interactable in tree.get_nodes_in_group("Interactable"):
		if interactable._highlight_locks.is_locked:
			interactable.highlight_on()
		else:
			interactable.highlight_off()

static func SetInteractionDisplayVisible(visible: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if !tree: return
	for interactable: Interactable in tree.get_nodes_in_group("Interactable"):
		if visible:
			interactable._highlight_locks.lock(InteractionDisplayLock)
		else:
			interactable._highlight_locks.unlock(InteractionDisplayLock)

func _get_configuration_requirements() -> Array[Variant]: return [Body, Highlight]

@export var radial_menu_renderer: RadialMenuRenderer

signal hover_changed(hovered: bool)

var _menu: RadialMenu
var _highlight_locks: LockList = LockList.new()

func _ready() -> void:
	add_to_group("Interactable")

	_highlight_locks.unlocked.connect(highlight_off)
	_highlight_locks.locked.connect(highlight_on)

func _exit_tree() -> void:
	if SelectedInteractable == self:
		SelectedInteractable = null
	if _menu: _menu.close()

func on_mouse_entered(fake: bool = false) -> void:
	if !fake and HoveredInteractable != self:
		HoveredInteractable = self
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	hover_changed.emit(true)
	_highlight_locks.lock(Lock.MouseOverLock)

func on_mouse_exited(fake: bool = false) -> void:
	if !fake and HoveredInteractable == self:
		HoveredInteractable = null
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	hover_changed.emit(false)
	_highlight_locks.unlock(Lock.MouseOverLock)

func select() -> void:
	if SelectedInteractable and SelectedInteractable != self:
		SelectedInteractable._highlight_locks.unlock(ControllerSelectionLock)
	SelectedInteractable = self
	_highlight_locks.lock(ControllerSelectionLock)

func deselect() -> void:
	if SelectedInteractable == self:
		SelectedInteractable = null
	_highlight_locks.unlock(ControllerSelectionLock)

func highlight_on() -> void:
	if _highlights_suppressed: return

	if C(Highlight):
		C(Highlight).visible = true

func highlight_off() -> void:
	if C(Highlight):
		C(Highlight).visible = false

func open_radial_menu(position: Vector2, actor: Actor) -> void:
	var menu_options := get_options(actor)
	_menu = RadialMenu.Open(menu_options, position, E().C(Body).get_collision_object())
	RadialMenuTarget = E()
	_menu.tree_exited.connect(func() -> void:
		RadialMenuTarget = null
	)

func get_options(actor: Actor) -> Array:
	if !radial_menu_renderer or !actor: return []
	var menu_options := radial_menu_renderer.get_options(self, actor)
	if menu_options.is_empty(): return []
	return menu_options

func get_main_option(actor: Actor) -> RadialMenuOption:
	if !radial_menu_renderer or !actor: return null
	var menu_options := get_options(actor)
	var main_option_index := radial_menu_renderer.get_main_option_index(self, actor)
	if main_option_index < 0 or main_option_index >= menu_options.size(): return null
	return menu_options[main_option_index] as RadialMenuOption

func interact(actor: Actor) -> void:
	var option := get_main_option(actor)
	if option: option.callable.call()
