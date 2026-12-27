extends Node

var main: Node3D


func _ready() -> void:
	if main.argument("pack"):
		pack()
		get_tree().quit()
		return
	for i in 40:
		await get_tree().physics_frame
	var under: Under = main.under
	var faces: Array = []
	var tones: Array = []
	var back := under.map.global_transform.affine_inverse()
	for node: MeshInstance3D in under.map.find_children("*", "MeshInstance3D", true, false):
		if node.get_parent() == under.burrow or not node.is_visible_in_tree() and under.map.visible or hidden(node, under.map):
			continue
		var skin: Material = node.material_override
		if not skin is ShaderMaterial:
			continue
		var tint: Variant = skin.get_shader_parameter("tint")
		if not tint is Color:
			continue
		var tone: Color = tint.srgb_to_linear()
		var raw := node.mesh.get_faces()
		var place := back * node.global_transform
		for i in range(0, raw.size(), 3):
			var a := place * raw[i]
			var b := place * raw[i + 1]
			var c := place * raw[i + 2]
			if (b - a).cross(c - a).length() < 0.00002:
				continue
			for p: Vector3 in [a, c, b]:
				faces.append_array([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)])
			tones.append_array([tone.r, tone.g, tone.b])
	var file := FileAccess.open(main.argument("out") + "/props.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"faces": faces, "tones": tones, "lights": under.works.baked}))
	file.close()
	var began := Time.get_ticks_msec()
	var nav := under.paths(true)
	Burrow.head = {}
	var start := Time.get_ticks_msec()
	Burrow.bind(Under.AT)
	print("SURVEY loads in %d ms" % (Time.get_ticks_msec() - start))
	print("SURVEY %d faces, %d lights, %d nav polygons in %d ms, %s" % [faces.size() / 9, under.works.baked.size(), nav.get_polygon_count(), Time.get_ticks_msec() - began, ResourceSaver.save(nav, "res://tunnel/nav.res")])
	get_tree().quit()


func pack() -> void:
	var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tunnel/shell.json"))
	if head.has("full"):
		return
	var raw := FileAccess.get_file_as_bytes("res://tunnel/shell.bin")
	head.full = raw.size()
	var small := raw.compress(FileAccess.COMPRESSION_ZSTD)
	var file := FileAccess.open("res://tunnel/shell.bin", FileAccess.WRITE)
	file.store_buffer(small)
	file.close()
	file = FileAccess.open("res://tunnel/shell.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(head))
	file.close()
	print("SURVEY packed %d KB to %d KB" % [raw.size() / 1024, small.size() / 1024])


func hidden(node: Node, top: Node) -> bool:
	while node != top:
		if node.is_in_group("unbaked"):
			return true
		node = node.get_parent()
	return false
