class_name Sight
extends RefCounted

const SLACK := 0.02
const LOOSE := 0.035
const MISSED := 100.0
const DEEP := 0.45

var from := Vector3.ZERO
var aim := Vector3.FORWARD
var start := 0.0
var wall := INF


static func of(player: Player) -> Sight:
	var one := Sight.new()
	one.from = player.camera.global_position
	one.aim = -player.camera.global_basis.z
	one.start = (player.global_position + Vector3(0, 1.1, 0) - one.from).dot(one.aim) - 0.35
	var first := one.from + one.aim * maxf(0.0, one.start)
	var hit := player.cast(first, one.from + one.aim * 9.0)
	if not hit.is_empty():
		one.wall = one.from.distance_to(hit.position)
	return one


func box(low: Vector3, high: Vector3, slack := SLACK) -> float:
	var size := high - low
	var hit: Variant = AABB(low, size).grow(0.02).intersects_ray(from, aim)
	if hit != null:
		var deep := maxf(from.distance_to(hit), 0.0)
		return INF if deep < start - size.length() or deep > wall + DEEP else deep + 0.5 * minf(size.length() * 0.5, 1.0)
	var deep := ((low + high) / 2.0 - from).dot(aim)
	for turn in 2:
		deep = ((from + aim * deep).clamp(low, high) - from).dot(aim)
	return miss((from + aim * deep).distance_to((from + aim * deep).clamp(low, high)), deep, slack)


func ball(at: Vector3, radius: float, slack := SLACK) -> float:
	var deep := (at - from).dot(aim)
	var off := (from + aim * deep).distance_to(at)
	if off > radius:
		return miss(off - radius, deep, slack)
	return INF if deep < start or deep > wall + DEEP else deep + off * 5.0


func miss(off: float, deep: float, slack: float) -> float:
	if deep < maxf(start, 0.1) or deep > wall + DEEP or off / deep > slack:
		return INF
	return MISSED + off / deep * 100.0
