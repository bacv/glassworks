class_name Resume
extends Node

const WAIT := 2.5
const WIDE := [0.0, 0.3, 0.6, 1.0, 1.5, 2.0, 2.6, 3.3, 4.0]
const WAYS := 12
const UP := Vector3(0, 0.4, 0)
const CHEST := Vector3(0, 1.0, 0)
const DEEP := 60.0
const CART := AABB(Vector3(-0.8, -1.0, -1.9), Vector3(1.6, 2.2, 3.0))

var main: Node3D
var waiting := true
var heard := false
var spent := 0.0
var start := Vector3.ZERO


func _ready() -> void:
	start = main.player.global_position


func _process(delta: float) -> void:
	if waiting and not heard and main.link and main.link.greeted:
		spent += minf(delta, 0.1)
		waiting = spent < WAIT


func hear(message: Dictionary) -> void:
	if heard or not waiting:
		return
	heard = true
	var saved: Dictionary = main.crew.sample(message.get("at"))
	var player: Player = main.player
	if saved and player.state == "ground" and player.global_position.distance_to(start) < 0.3:
		await put(saved.at, saved.yaw - PI)
	waiting = false


func put(at: Vector3, yaw: float) -> void:
	var player: Player = main.player
	var there := Dunes.over_there(at)
	if there:
		main.dunes.open()
		for i in 2:
			await get_tree().physics_frame
	var spot := safe(at)
	if there:
		main.dunes.arrive(true, spot if spot.is_finite() else Dunes.LANDING, yaw)
	elif Under.below(at):
		main.under.arrive(spot if spot.is_finite() else Under.WEST, yaw)
	if spot.is_finite():
		player.velocity = Vector3.ZERO
		player.place(spot + Vector3(0, 0.05, 0), yaw)
	if main.mate:
		while not main.mate.ready_to_walk:
			await get_tree().physics_frame
		main.mate.jump(player.global_position + player.global_basis.x * 1.3)


func safe(at: Vector3) -> Vector3:
	var player: Player = main.player
	var before := player.global_position
	var under := ground(at, DEEP)
	var found := Vector3.INF
	for sight: bool in [true, false]:
		for from: Vector3 in [at, under]:
			if not found.is_finite() and from.is_finite():
				found = around(from, sight)
	player.global_position = before
	return found


func around(from: Vector3, sight: bool) -> Vector3:
	for wide: float in WIDE:
		var best := Vector3.INF
		for i in (WAYS if wide else 1):
			var spot := ground(from + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / WAYS) * wide, 1.5)
			if not spot.is_finite() or best.is_finite() and best.distance_to(from) <= spot.distance_to(from):
				continue
			if sight and wide and not main.player.cast(from + CHEST, spot + CHEST).is_empty():
				continue
			if fits(spot, wide > 0.0):
				best = spot
		if best.is_finite():
			return best
	return Vector3.INF


func fits(spot: Vector3, open: bool) -> bool:
	if CART.has_point(main.under.cave.cart.to_local(spot)):
		return false
	main.player.global_position = spot + Vector3(0, 0.03, 0)
	return not main.player.jammed() and (not open or main.player.exits(6) > 5)


func ground(at: Vector3, deep: float) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + UP, at - Vector3(0, deep, 0))
	var skip: Array[RID] = [main.player.get_rid()]
	for i in 6:
		query.exclude = skip
		var hit: Dictionary = main.player.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		if not main.paint.moves(hit.collider) and not main.wreck.of_body(hit.collider):
			return hit.position if hit.normal.y > Player.STEEP else Vector3.INF
		skip.append(hit.rid)
	return Vector3.INF
