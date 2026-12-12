@tool
class_name Highlight extends Component

signal visibilty_changed(visible: bool)

static var MATERIAL_DEFAULT := preload("uid://bk6x5i8rogq3r").duplicate()
static var MATERIAL_PARTY := preload("uid://bk6x5i8rogq3r").duplicate()
static var MATERIAL_FRIENDLY := preload("uid://bk6x5i8rogq3r").duplicate()
static var MATERIAL_NEUTRAL := preload("uid://bk6x5i8rogq3r").duplicate()
static var MATERIAL_ENEMY := preload("uid://bk6x5i8rogq3r").duplicate()
static var MATERIAL_OBJECT := preload("uid://bk6x5i8rogq3r").duplicate()

func _get_configuration_requirements() -> Array[Variant]: return [Body]

@export var meshes: Array[GeometryInstance3D] = []:
	set(v):
		meshes = ArrayTools.Cleanup(v, true)
		_setup_meshes()

@export var visible: bool:
	set(_v):
		visible = _v
		visibilty_changed.emit(visible)
		_sync_visible()

var material: Material = MATERIAL_NEUTRAL

func _ready() -> void:
	_sync_visible()

func _sync_visible() -> void:
	if visible: _turn_on()
	else: _turn_off()

func _turn_on() -> void:
	print('hi')
	for mesh in meshes:
		mesh.material_overlay = material

func _turn_off() -> void:
	for mesh in meshes:
		mesh.material_overlay = MATERIAL_DEFAULT

func _setup_meshes() -> void:
	for mesh in meshes:
		if !mesh.tree_exiting.is_connected(_on_mesh_tree_exiting.bind(mesh)):
			mesh.tree_exiting.connect(_on_mesh_tree_exiting.bind(mesh))
		mesh.material_overlay = MATERIAL_DEFAULT

func _on_mesh_tree_exiting(mesh: Node) -> void:
	meshes.erase(mesh)
