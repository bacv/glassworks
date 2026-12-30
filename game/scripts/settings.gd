class_name Settings
extends RefCounted

const FILE := "user://settings.cfg"

signal changed(key: String, value: Variant)

var values := {"volume": 0.8, "mouse": 1.0, "zoom": 0, "parkour": false, "graphics": 2, "size": 0.65, "edges": 1, "shadow": 1, "air": 1, "plants": 1, "far": 1, "shine": 0, "detail": 1, "limit": 0, "renderer": 0, "found": 0, "worn": 0, "ps1": false, "fullscreen": false, "speech": true, "bubbles": 3, "agent": false, "woman": false, "toured": false}
var saved := true


func _init(persistent: bool) -> void:
	saved = persistent
	if not saved:
		return
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	var before: Variant = file.get_value("game", "quality") if file.has_section_key("game", "quality") else null
	if before is int and before != 1:
		values.graphics = 0 if before == 0 else clampi(before + 1, 1, 4)
	for key: String in values:
		var value: Variant = file.get_value("game", key, values[key])
		if typeof(value) == typeof(values[key]):
			values[key] = value


func put(key: String, value: Variant) -> void:
	values[key] = value
	changed.emit(key, value)
	if not saved:
		return
	var file := ConfigFile.new()
	for each: String in values:
		file.set_value("game", each, values[each])
	file.save(FILE)


func announce() -> void:
	for key: String in values:
		changed.emit(key, values[key])
