class_name Hand
extends RefCounted

enum { SPRAY, PEN, CHALK, MILK }

const GAP := 1.5
const SPACE := 3.6
const LINE := [14.5, 15.0, 14.5, 14.5]
const CORE := [0.92, 0.42, 0.52, 0.50]
const SPREAD := [2.5, 1.25, 1.3, 1.9]
const SMOOTH := [5, 4, 4, 5]
const WILD := [1.0, 0.75, 1.0, 0.8]

static var glyphs := {}


static func open() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/hand.json"))
	for letter: String in raw:
		var strokes: Array[PackedVector2Array] = []
		for text: String in raw[letter].slice(1):
			var points := PackedVector2Array()
			for word in text.split(" "):
				var pair := word.trim_suffix("*").split(",")
				points.append(Vector2(pair[0].to_float(), pair[1].to_float()))
				if word.ends_with("*"):
					strokes.append(points)
					points = PackedVector2Array([points[-1]])
			strokes.append(points)
		glyphs[letter] = [float(raw[letter][0]), strokes]


static func wide(text: String) -> float:
	var sum := 0.0
	for letter in text:
		sum += SPACE if letter == " " else glyphs.get(letter, [2.0])[0] + GAP
	return sum


static func fold(text: String, limit: float) -> PackedStringArray:
	var out: PackedStringArray = []
	for part in text.split("\n"):
		var line := ""
		for word in part.split(" ", false):
			var longer := word if line.is_empty() else line + " " + word
			if not line.is_empty() and wide(longer) > limit:
				out.append(line)
				line = word
			else:
				line = longer
		out.append(line)
	return out


static func curve(points: PackedVector2Array, steps: int) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var a := points[maxi(i - 1, 0)]
		var d := points[mini(i + 2, points.size() - 1)]
		for k in steps:
			out.append(points[i].cubic_interpolate(points[i + 1], a, d, float(k) / steps))
	out.append(points[-1])
	return out


static func write(text: String, width: float, tall: float, style: int, seed: int) -> Array:
	if glyphs.is_empty():
		open()
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var unit := tall / 10.0
	var lines := fold(text, width / unit if width > 0.0 else INF)
	var step: float = LINE[style]
	var wild: float = WILD[style]
	var slant := random.randf_range(0.04, 0.16) * wild
	var half := Vector2(0, (lines.size() - 1) * step / 2.0 + 5.0)
	var tool := {"v": PackedVector3Array(), "u": PackedVector2Array(), "w": PackedVector2Array(), "i": PackedInt32Array()}
	var core: float = CORE[style] * random.randf_range(0.9, 1.12)
	for n in lines.size():
		var x := -wide(lines[n]) / 2.0 + random.randf_range(-1.0, 1.0) * wild
		half.x = maxf(half.x, wide(lines[n]) / 2.0)
		var base: float = (lines.size() - 1) * step / 2.0 - n * step - 5.0
		var climb := random.randf_range(-0.012, 0.022) * wild
		for letter in lines[n]:
			if letter == " ":
				x += SPACE * random.randf_range(0.85, 1.15)
				continue
			if not glyphs.has(letter):
				continue
			var size := random.randf_range(0.93, 1.07)
			var turn := random.randf_range(-0.06, 0.06) * wild
			var foot := Vector2(x, base + climb * x + random.randf_range(-0.35, 0.35) * wild)
			for stroke: PackedVector2Array in glyphs[letter][1]:
				var points := PackedVector2Array()
				for p in stroke:
					points.append(p + Vector2(random.randf_range(-0.16, 0.16), random.randf_range(-0.16, 0.16)) * wild)
				points = curve(points, SMOOTH[style])
				for k in points.size():
					var p := points[k] * size
					points[k] = foot + Vector2(p.x + p.y * slant, p.y).rotated(turn)
				ribbon(tool, points, core * random.randf_range(0.9, 1.1), SPREAD[style], unit, 1.0)
				if style == SPRAY and random.randf() < 0.13:
					var low := points[0]
					for p in points:
						if p.y < low.y:
							low = p
					ribbon(tool, PackedVector2Array([low, low + Vector2(random.randf_range(-0.1, 0.1), -random.randf_range(2.0, 9.0))]), core * 0.34, 1.3, unit, 0.55)
			x += (glyphs[letter][0] + GAP) * random.randf_range(0.96, 1.04)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = tool.v
	arrays[Mesh.ARRAY_TEX_UV] = tool.u
	arrays[Mesh.ARRAY_TEX_UV2] = tool.w
	arrays[Mesh.ARRAY_INDEX] = tool.i
	var normals := PackedVector3Array()
	normals.resize(tool.v.size())
	normals.fill(Vector3.BACK)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	if tool.v:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return [mesh, half * 2.0 * unit]


static func ribbon(tool: Dictionary, points: PackedVector2Array, core: float, spread: float, unit: float, last: float) -> void:
	var reach := core * spread
	var count := points.size()
	var first: int = tool.v.size()
	for i in count + 2:
		var k := clampi(i - 1, 0, count - 1)
		var ahead := (points[mini(k + 1, count - 1)] - points[maxi(k - 1, 0)]).normalized()
		var thick := reach * lerpf(1.0, last, float(k) / maxi(count - 1, 1))
		var middle := points[k] + ahead * (thick * (-1.0 if i == 0 else (1.0 if i == count + 1 else 0.0)))
		var off := ahead.orthogonal() * thick
		var over := 1.0 if i == 0 or i == count + 1 else 0.0
		for side: float in [-1.0, 1.0]:
			var p := (middle + off * side) * unit
			tool.v.append(Vector3(p.x, p.y, 0.0))
			tool.u.append(Vector2(side, over))
			tool.w.append(Vector2(1.0 / spread, 0.0))
		if i > 0:
			var a := first + i * 2 - 2
			tool.i.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])


static func put(to: Node3D, text: String, at: Vector3, width: float, tall: float, style: int, colour: Color, seed: int) -> Array:
	var made := write(text, width, tall, style, seed)
	var node := MeshInstance3D.new()
	node.mesh = made[0]
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/hand.gdshader")
	material.set_shader_parameter("tint", colour)
	material.set_shader_parameter("style", style)
	material.set_shader_parameter("grit", 0.10 / tall)
	material.set_shader_parameter("own", style == MILK)
	if style == SPRAY:
		material.set_shader_parameter("rim", Color(0.03, 0.03, 0.04, 0.80) if colour.get_luminance() > 0.12 else Color(0.80, 0.77, 0.68, 0.55))
	node.material_override = material
	to.add_child(node)
	return [node, made[1]]
