class_name Bubbles
extends CanvasLayer

const GAP := 6.0
const WIDE := 340.0
const EDGE := 8.0
const LETTER := 14
const DOT := 2.0
const TURN := 26.0
const CURVE := 2.0
const BEHIND := 0.25
const WIDEST := 0.35

const FADE := 1.2
const STAYS := [5, 10, 20, 30, 60, 120]

static var stay := 30.0
static var here := Vector3.INF
static var reading := false
static var blocked: Array[Rect2] = []
static var count := 0

var shown: Array[Speech] = []


class Frame:
	extends StyleBox

	var tint := Color.BLACK

	func _draw(on: RID, box: Rect2) -> void:
		var d := DOT
		var p := box.position.round()
		var s := box.size.round()
		var line := Color(1.0, 0.98, 0.92, 0.85)
		for part: Array in [[Rect2(p.x + d, p.y + d * 2, s.x - d * 2, s.y - d * 4), tint], [Rect2(p.x + d * 2, p.y + d, s.x - d * 4, d), tint], [Rect2(p.x + d * 2, p.y + s.y - d * 2, s.x - d * 4, d), tint], [Rect2(p.x + d * 2, p.y, s.x - d * 4, d), line], [Rect2(p.x + d * 2, p.y + s.y - d, s.x - d * 4, d), line], [Rect2(p.x, p.y + d * 2, d, s.y - d * 4), line], [Rect2(p.x + s.x - d, p.y + d * 2, d, s.y - d * 4), line]]:
			RenderingServer.canvas_item_add_rect(on, part[0], part[1])
		for x: float in [p.x + d, p.x + s.x - d * 2]:
			for y: float in [p.y + d, p.y + s.y - d * 2]:
				RenderingServer.canvas_item_add_rect(on, Rect2(x, y, d, d), line)


static func next() -> int:
	count += 1
	return count


static func over(node: Node) -> Bubbles:
	var root := node.get_tree().root
	var found := root.get_node_or_null("Bubbles")
	if found:
		return found
	var made := Bubbles.new()
	made.name = "Bubbles"
	root.add_child(made)
	return made


static func card(tint: Color) -> PanelContainer:
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := Frame.new()
	style.tint = Color(tint, 0.88)
	style.content_margin_left = 11
	style.content_margin_right = 11
	style.content_margin_top = 5
	style.content_margin_bottom = 6
	paper.add_theme_stylebox_override("panel", style)
	var text := Label.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.clip_text = true
	Lcd.open()
	text.add_theme_font_override("font", Lcd.words)
	text.add_theme_font_size_override("font_size", LETTER)
	text.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
	paper.add_child(text)
	return paper


static func clear(far: float) -> float:
	return 1.0 - pow(clampf(far / Speech.SIGHT, 0.0, 1.0), CURVE)


static func in_front(camera: Camera3D, one: Speech, top: Vector3) -> bool:
	var slack := 0.0 if one.ahead else 0.15
	var from := top - camera.global_position
	if from.dot(-camera.global_basis.z) < from.length() * (WIDEST + slack * 0.3):
		return false
	if not here.is_finite():
		return true
	var gap := (one.global_position - here).slide(Vector3.UP)
	if gap.length() < 0.3:
		return true
	return gap.dot(camera.global_basis.x.cross(Vector3.DOWN).normalized()) > slack - BEHIND


static func start_of(foot: float, block: float, wide: float, swing: float) -> float:
	return foot - block / 2.0 + (block - wide) * (1.0 - swing) / 2.0


func choose_sides(camera: Camera3D, feet: Dictionary, delta: float) -> void:
	var middle := get_viewport().get_visible_rect().size.x / 2.0
	var chest := here + Vector3(0, 1.4, 0)
	if here.is_finite() and not camera.is_position_behind(chest) and camera.global_position.distance_to(chest) > 0.8:
		middle = camera.unproject_position(chest).x
	var mine: Speech = null
	var newest: Speech = null
	for one: Speech in feet:
		if here.is_finite() and one.global_position.distance_to(here) < 0.3:
			mine = one
			continue
		var off: float = feet[one].x - middle
		if one.side == 0.0 or absf(off) > TURN:
			one.turn_to(-1.0 if off >= 0.0 else 1.0)
		if newest == null or one.all()[-1].born > newest.all()[-1].born:
			newest = one
	if mine:
		mine.turn_to(-newest.side if newest else -1.0)
	for one: Speech in feet:
		one.swing = move_toward(one.swing, one.side, delta * 9.0)


func aside(box: Rect2) -> float:
	for other in blocked:
		if not box.grow(GAP - 0.5).intersects(other):
			continue
		var left := other.position.x - GAP - box.end.x
		var right := other.end.x + GAP - box.position.x
		var by := left if -left < right else right
		if absf(by) <= box.size.x * 0.6 and box.position.x + by >= EDGE and box.end.x + by <= get_viewport().get_visible_rect().size.x - EDGE:
			return by
	return 0.0


func room_for(box: Rect2, low: bool) -> Rect2:
	var middle := get_viewport().get_visible_rect().size.y / 2.0
	for turn in 4:
		for other in blocked:
			if (other.get_center().y > middle) == low and box.grow(GAP - 0.5).intersects(other):
				box.position.y = other.position.y - box.size.y - GAP if low else other.end.y + GAP
	return box


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	shown = shown.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	if camera == null:
		return
	var screen := get_viewport().get_visible_rect().size
	var list := []
	var feet := {}
	for one: Speech in shown:
		var notes := one.all()
		if notes.is_empty():
			continue
		var top: Vector3 = one.crown(camera)
		var far := one.global_position.distance_to(here) if here.is_finite() else top.distance_to(camera.global_position)
		var seen := far < Speech.SIGHT and one.is_visible_in_tree() and in_front(camera, one, top)
		one.ahead = seen
		if not seen:
			one.slide = INF
			one.span = INF
			one.side = 0.0
		var foot := camera.unproject_position(top) if seen else Vector2.ZERO
		if seen:
			feet[one] = foot
		for note in notes:
			note.paper.visible = seen
			if seen:
				list.append({"note": note, "foot": foot, "far": far, "who": one, "newest": note == notes[-1]})
			else:
				note.lift = INF
	choose_sides(camera, feet, delta)
	var shifts := {}
	var blocks := {}
	for one: Speech in feet:
		var wide := 0.0
		for note in one.all():
			wide = maxf(wide, note.full + 22.0)
		blocks[one] = wide
		one.span = wide if one.span == INF else lerpf(one.span, wide, 1.0 - exp(-delta * 12.0))
		var left: float = feet[one].x - wide / 2.0
		shifts[one] = clampf(left, EDGE, maxf(EDGE, screen.x - wide - EDGE)) - left
		var last: Speech.Bubble = one.all()[-1]
		var size := Vector2(last.full + 22.0, last.words.custom_minimum_size.y + 11.0)
		shifts[one] += aside(Rect2(Vector2(start_of(feet[one].x, wide, size.x, one.swing) + shifts[one], feet[one].y - size.y), size))
		one.slide = shifts[one] if one.slide == INF else lerpf(one.slide, shifts[one], 1.0 - exp(-delta * 12.0))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.note.born > b.note.born)
	for i in list.size():
		var each: Dictionary = list[i]
		var drawn: Vector2 = each.note.words.custom_minimum_size + Vector2(22, 11)
		each.note.paper.size = drawn
		each.x = start_of(each.foot.x, each.who.span, drawn.x, each.who.swing) + each.who.slide
		var size := Vector2(each.note.full + 22.0, drawn.y)
		var box := Rect2(Vector2(start_of(each.foot.x, blocks[each.who], size.x, each.who.swing) + shifts[each.who], minf(each.foot.y, screen.y - EDGE) - size.y), size)
		if each.newest:
			box = room_for(box, true)
		each.pile = i
		var moved := true
		while moved:
			moved = false
			for k in i:
				if box.grow(GAP - 0.5).intersects(list[k].box):
					box.position.y = list[k].box.position.y - size.y - GAP
					moved = true
					var old: int = list[k].pile
					for one: Dictionary in list.slice(0, i):
						if one.pile == old:
							one.pile = each.pile
		each.box = box
	var down := {}
	for each: Dictionary in list:
		if each.newest:
			var box: Rect2 = each.box
			box.position.y = maxf(box.position.y, EDGE)
			down[each.pile] = maxf(down.get(each.pile, 0.0), room_for(box, false).position.y - each.box.position.y)
	for each: Dictionary in list:
		var note: Speech.Bubble = each.note
		var lift: float = each.box.position.y + down.get(each.pile, 0.0) - each.foot.y
		note.lift = lift if note.lift == INF else lerpf(note.lift, lift, 1.0 - exp(-delta * 14.0))
		note.paper.position = Vector2(each.x, each.foot.y + note.lift)
		var alpha := clampf(note.left / FADE, 0.0, 1.0) * clear(each.far)
		note.paper.modulate.a = alpha
