extends Node

@export var air: Texture2D
@export var origin := Vector3.ZERO
@export var size := Vector3.ONE
@export var tiles := Vector3.ONE
@export var reach := 4.0
@export var base := 1.0
@export var most := 2.5
@export var fill := 0.0
@export var ground: Texture2D
@export var rect := Vector4.ZERO

var cells: Image
var land: Image
var now := 1.0
var worlds := []


func _ready() -> void:
	cells = air.get_image() if air else null
	if cells and cells.is_compressed():
		cells.decompress()
	land = ground.get_image() if ground else null
	if land and land.is_compressed():
		land.decompress()
	now = base


func _exit_tree() -> void:
	show(base)


func brightness(at: Vector3) -> float:
	var q := (at - origin) / size
	if cells == null or q.x < 0.0 or q.x > 1.0 or q.z < 0.0 or q.z > 1.0:
		return outdoors(at)
	var wide := cells.get_width() / int(tiles.x)
	var deep := cells.get_height() / int(tiles.y)
	var layer := clampi(int(q.y * tiles.z), 0, int(tiles.z) - 1)
	var x := (layer % int(tiles.x)) * wide + clampi(int(q.x * wide), 0, wide - 1)
	var y := (layer / int(tiles.x)) * deep + clampi(int(q.z * deep), 0, deep - 1)
	var cell := cells.get_pixel(x, y)
	return (cell.r * cell.r + cell.g * cell.g + cell.b * cell.b) / 3.0 * reach + fill + 0.5 * cell.a


func outdoors(at: Vector3) -> float:
	var u := (at.x - rect.x) * rect.z
	var v := (at.z - rect.y) * rect.w
	if land == null or u < 0.0 or u > 1.0 or v < 0.0 or v > 1.0:
		return 1.0
	var x := int(u * (land.get_width() - 1))
	var y := int(v * (land.get_height() - 1))
	var sum := 0.0
	for dy in [-4, 0, 4]:
		for dx in [-4, 0, 4]:
			var cell := land.get_pixel(clampi(x + dx, 0, land.get_width() - 1), clampi(y + dy, 0, land.get_height() - 1))
			sum += cell.r + cell.g + cell.b
	return sum / 27.0 * 1.6 + fill


func show(value: float) -> void:
	if not is_inside_tree():
		return
	if worlds.is_empty() or not worlds.all(is_instance_valid):
		worlds = get_tree().root.find_children("*", "WorldEnvironment", true, false)
	for world: WorldEnvironment in worlds:
		if world.environment:
			world.environment.tonemap_exposure = value


func wanted() -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return base
	return base * clampf(pow(0.35 / maxf(brightness(camera.global_position), 0.01), 0.6), 1.0, most)


func settle() -> void:
	now = wanted()
	show(now)


func _process(delta: float) -> void:
	now = lerpf(now, wanted(), 1.0 - exp(-delta * 1.6))
	show(now)
