class_name Parkour
extends RefCounted

const MOST := 3.0
const LATE := 0.14
const EARLY := 0.11
const ARMS := 1.86
const AWAY := 0.33
const CRAWL := 2.4
const SHAPES := ["hang", "vault", "slide", "roll", "wall", "mantle", "pilot"]
const BASES := [1, 1, 0, 0, 1, 2, 3]

const GUIDE := [
	["C, RUNNING AT A LEDGE", "Vault low over it. Best close before the ledge."],
	["SPACE AFTER A VAULT", "Vault jump: far and fast. At once is best."],
	["C, RUNNING", "Slide, also under low things"],
	["SPACE IN A SLIDE", "Slide jump. Late in the slide it goes higher."],
	["SPACE WHEN YOU LAND", "Second jump, then the third, each higher"],
	["SPACE, RUNNING AT A WALL", "Run up the wall, highest one step before it"],
	["SPACE AT A WALL IN THE AIR", "Wall jump. Then the next wall, and so on."],
	["JUMP AT A HIGH LEDGE", "Hang. A and D move, S or C lets go."],
	["SPACE WHILE HANGING", "Climb up. At once: a boost over the edge."],
	["SPACE, LOOKING AWAY", "Leap from the ledge"],
	["C JUST BEFORE LANDING", "Roll out of a high fall and keep your speed"],
]

signal did(what: String, great: bool)

var on := false
var player: Player
var flow := 0.0
var clock := 0.0
var streak := 0
var pose := ""
var pose_left := 0.0
var sliding := 0.0
var slid := -9.0
var way := Vector3.ZERO
var vaulted := -9.0
var landed := -9.0
var landed_fast := false
var pressed_jump := -9.0
var pressed_low := -9.0
var was_grounded := true
var falling := 0.0
var bounce := 0
var touched := -9.0
var touching := Vector3.ZERO
var last_wall := Vector3.ZERO
var ran_up := false
var ledge := {}
var hung := -9.0
var let_go := -9.0
var pop := false
var stunned := 0.0
var kicked := -9.0
var climbed := -9.0
var path: Array[Vector3] = []
var along := 0.0
var lasts := 0.4
var leave := Vector3.ZERO


static func code(shown: String, plain: int) -> int:
	var i := SHAPES.find(shown)
	return plain if i < 0 else int(BASES[i])


static func hint(shown: String, speed: float) -> float:
	return snappedf(snappedf(speed, 0.1) + 0.01 * (SHAPES.find(shown) + 1), 0.01)


static func shape(plain: int, speed: float) -> String:
	var i := posmod(roundi(speed * 100.0), 10) - 1
	return SHAPES[i] if i >= 0 and i < SHAPES.size() and plain == BASES[i] else ""


static func ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, skip: Array[RID]) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, skip))


static func lip(space: PhysicsDirectSpaceState3D, feet: Vector3, ahead: Vector3, least: float, most: float, reach: float, skip: Array[RID]) -> Dictionary:
	var above := INF
	var y := most
	while y >= least - 0.12:
		var from := feet + Vector3(0, y, 0)
		var hit := ray(space, from, from + ahead * reach, skip)
		var far := INF
		if not hit.is_empty() and absf(hit.normal.y) < 0.35:
			far = Vector2(hit.position.x - from.x, hit.position.z - from.z).length()
			if above > far + 0.14 and y < most:
				var over := Vector3(hit.position.x, from.y + 0.13, hit.position.z) + ahead * 0.06
				var top := ray(space, over, over - Vector3(0, 0.17, 0), skip)
				if not top.is_empty() and top.normal.y > 0.8 and top.position.y >= feet.y + least:
					var out := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
					return {"at": Vector3(hit.position.x, top.position.y, hit.position.z), "out": out, "far": far, "high": top.position.y - feet.y}
		above = far
		y -= 0.12
	return {}


func space() -> PhysicsDirectSpaceState3D:
	return player.get_world_3d().direct_space_state


func mine() -> Array[RID]:
	return [player.get_rid()]


func fits(feet: Vector3, tall := 1.72) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = tall - 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.exclude = mine()
	query.collision_mask = 1 | Glass.LAYER
	query.transform = Transform3D(Basis(), feet + Vector3(0, 0.04 + capsule.height / 2.0, 0))
	return space().intersect_shape(query, 1).is_empty()


func show(what: String, seconds: float) -> void:
	pose = what
	pose_left = seconds


func trick(what: String, more: float, great := false) -> void:
	flow = clampf(flow + more, 0.0, MOST)
	streak += 1
	did.emit(what, great)


func reset() -> void:
	flow = 0.0
	streak = 0
	sliding = 0.0
	pose_left = 0.0
	stunned = 0.0
	pop = false
	ledge = {}
	player.duck(false)
	if player.state in ["hang", "vault"]:
		player.state = "ground"


func pace(run: bool) -> float:
	if stunned > 0.0:
		return Player.WALK * 0.5
	return Player.RUN + flow if run else Player.WALK


func grip(usual: float) -> float:
	if sliding > 0.0 or player.ducked:
		return 0.5
	if player.grounded:
		return usual
	if clock - kicked < 0.45:
		return 0.15
	return 1.0 if flow > 0.2 or bounce > 0 else usual


func flat() -> Vector3:
	return Vector3(player.velocity.x, 0, player.velocity.z)


func step(direction: Vector3, delta: float) -> bool:
	clock += delta
	pose_left -= delta
	stunned -= delta
	if player.grounded and not was_grounded:
		land()
	was_grounded = player.grounded
	if player.grounded:
		falling = 0.0
		var going := player.want_run and direction.length() > 0.5
		if sliding <= 0.0 and clock - landed > 0.35:
			flow = move_toward(flow, 0.0, delta * (0.7 if going else 5.0))
		if clock - landed > 1.5 and flow < 0.1:
			streak = 0
	else:
		falling = minf(player.velocity.y, 0.0)
		feel()
	if player.want_low:
		pressed_low = clock
		if player.grounded and flat().length() > 2.8 and sliding <= 0.0:
			if start_vault():
				return true
			if clock - slid > 0.5:
				sliding = 0.75
				player.duck(true)
				way = flat().normalized()
				show("slide", 0.75)
				trick("Slide", 0.6)
	if sliding > 0.0:
		sliding -= delta
		if sliding <= 0.0 or not player.grounded:
			sliding = 0.0
			slid = clock
			pose_left = 0.0
		else:
			player.velocity.x = way.x * (Player.RUN + flow)
			player.velocity.z = way.z * (Player.RUN + flow)
	if player.ducked and sliding <= 0.0:
		if fits(player.global_position):
			player.duck(false)
		else:
			show("slide", 0.2)
			if direction.length() > 0.3:
				way = direction.normalized()
			player.velocity.x = way.x * CRAWL
			player.velocity.z = way.z * CRAWL
			player.want_jump = false
			pressed_jump = -9.0
			return false
	if player.want_jump:
		pressed_jump = clock
	if clock - pressed_jump < EARLY and jump(direction):
		pressed_jump = -9.0
		player.want_jump = false
		return player.state != "ground"
	if not player.grounded and grab(direction):
		return true
	return false


func land() -> void:
	landed = clock
	bounce = 0
	last_wall = Vector3.ZERO
	ran_up = false
	landed_fast = flat().length() > 3.4
	if falling > -6.6:
		return
	if clock - pressed_low < 0.24:
		show("roll", 0.5)
		var ahead := player.body.global_basis.z
		var speed := maxf(flat().length(), 3.6)
		player.velocity.x = ahead.x * speed
		player.velocity.z = ahead.z * speed
		trick("Roll", 0.7, clock - pressed_low < 0.12)
	elif falling < -8.0:
		flow = 0.0
		streak = 0
		stunned = 0.35
		player.velocity.x *= 0.3
		player.velocity.z *= 0.3
		did.emit("Hard landing", false)


func jump(direction: Vector3) -> bool:
	if player.leap > 0.0:
		return false
	if player.ducked:
		if not fits(player.global_position):
			return false
		player.duck(false)
	if not player.grounded and player.coyote >= 0.12:
		return off_wall(direction)
	var speed := flat().length()
	var up := Player.JUMP
	if clock - vaulted < 0.35:
		trick("Vault jump", 0.8, clock - vaulted < 0.15)
		up = Player.JUMP * 0.96
		vaulted = -9.0
	elif sliding > 0.0 and sliding < 0.45:
		trick("Slide jump", 0.9, sliding < 0.22)
		up = Player.JUMP * (1.12 if sliding < 0.22 else 1.03)
		sliding = 0.0
		slid = clock
		pose_left = 0.0
	elif run_up(direction, speed):
		return true
	elif player.try_mantle():
		return true
	elif landed_fast and clock - landed < LATE:
		chain += 1
		up = Player.JUMP * [1.0, 1.10, 1.24][mini(chain, 2)]
		trick("Second jump" if chain == 1 else "Third jump", 0.35, chain >= 2)
		if chain >= 2:
			chain = 0
	else:
		chain = 0
	var ahead := direction.normalized() if direction.length() > 0.3 else flat().normalized()
	if speed > 1.0:
		player.velocity = ahead * maxf(speed, pace(player.want_run) if player.want_run else speed)
	player.velocity.y = up
	player.coyote = 1.0
	player.grounded = false
	return true


var chain := 0


func run_up(direction: Vector3, speed: float) -> bool:
	if ran_up or speed < 3.0 or direction.length() < 0.5:
		return false
	var ahead := flat().normalized()
	var chest := player.global_position + Vector3(0, 1.2, 0)
	var hit := ray(space(), chest, chest + ahead * 1.15, mine())
	if hit.is_empty() or absf(hit.normal.y) > 0.3 or hit.normal.dot(ahead) > -0.75:
		return false
	var high := chest + Vector3(0, 1.0, 0)
	if ray(space(), high, high + ahead * 1.3, mine()).is_empty():
		return false
	var far := chest.distance_to(hit.position)
	var great := far > 0.45 and far < 0.85
	ran_up = true
	player.velocity = ahead * 1.6 + Vector3(0, 7.3 if great else 6.3, 0)
	player.body.rotation.y = atan2(ahead.x, ahead.z)
	player.coyote = 1.0
	player.grounded = false
	show("wall", 0.42)
	climbed = clock
	touching = Vector3.ZERO
	trick("Run up the wall", 0.2, great)
	return true


func feel() -> void:
	var found := Vector3.ZERO
	var least := 0.56
	var chest := player.global_position + Vector3(0, 1.0, 0)
	for i in 8:
		var out := Vector3(sin(i * TAU / 8.0), 0, cos(i * TAU / 8.0))
		var hit := ray(space(), chest, chest + out * 0.56, mine())
		if hit.is_empty() or absf(hit.normal.y) > 0.3:
			continue
		var far := chest.distance_to(hit.position)
		var normal := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
		if far < least and normal.dot(last_wall) < 0.6:
			least = far
			found = normal
	if found != Vector3.ZERO and touching.dot(found) < 0.9:
		touched = clock
	touching = found


func off_wall(direction: Vector3) -> bool:
	if touching == Vector3.ZERO or clock - climbed < 0.18:
		return false
	kicked = clock
	var great := clock - touched < 0.16
	var side := flat()
	side -= touching * side.dot(touching)
	var push := touching * (4.6 if great else 3.8) + side * 0.8
	if direction.dot(touching) > 0.2:
		push += direction * 0.8
	player.velocity = push + Vector3(0, 6.1 if great else 5.2, 0)
	player.body.rotation.y = atan2(push.x, push.z)
	last_wall = touching
	touching = Vector3.ZERO
	bounce += 1
	show("wall", 0.22)
	trick("Wall jump" if bounce == 1 else "Wall jump x%d" % bounce, 0.35, great)
	return true


func grab(direction: Vector3) -> bool:
	if clock - let_go < 0.4 or player.velocity.y > 3.2 or direction.length() < 0.3 and pose != "wall":
		return false
	var ahead := direction.normalized() if direction.length() > 0.3 else player.body.global_basis.z
	var found := lip(space(), player.global_position, ahead, 1.75, 2.35, 0.75, mine())
	if found.is_empty() or found.out.dot(ahead) > -0.5:
		return false
	var at: Vector3 = found.at + found.out * AWAY - Vector3(0, ARMS, 0)
	if not fits(at):
		return false
	ledge = found
	player.state = "hang"
	player.velocity = Vector3.ZERO
	player.body.rotation.y = atan2(-found.out.x, -found.out.z)
	from = player.global_position
	goal = at
	eased = 0.0
	hung = clock
	last_wall = Vector3.ZERO
	return true


var from := Vector3.ZERO
var goal := Vector3.ZERO
var eased := 1.0


func hang(delta: float) -> void:
	clock += delta
	pose_left = 0.0
	was_grounded = false
	falling = 0.0
	if player.want_jump:
		pressed_jump = clock
	eased = minf(eased + delta / 0.12, 1.0)
	if player.global_position.distance_to(from.lerp(goal, eased)) > 1.0:
		drop()
		return
	player.global_position = from.lerp(goal, smoothstep(0.0, 1.0, eased))
	if eased < 1.0:
		return
	var out: Vector3 = ledge.out
	var look := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
	if player.want_low or player.wish.y > 0.5 and look.dot(out) < 0.0:
		drop()
		return
	if clock - pressed_jump < 0.2:
		var quick := pressed_jump - hung < 0.32
		pressed_jump = -9.0
		if look.dot(out) > 0.15:
			player.state = "ground"
			player.velocity = look * (5.2 if quick else 4.4) + Vector3(0, 6.0 if quick else 5.2, 0)
			player.body.rotation.y = atan2(look.x, look.z)
			let_go = clock
			show("wall", 0.22)
			trick("Ledge leap", 0.5, quick)
		else:
			climb(quick)
		return
	var side := (Basis(Vector3.UP, player.yaw) * Vector3(player.wish.x, 0, 0)).dot(Vector3.UP.cross(out))
	if absf(side) > 0.3:
		var by := Vector3.UP.cross(out) * signf(side) * 1.2 * delta
		var next := lip(space(), goal + by, -out, 1.75, 2.35, 0.75, mine())
		if not next.is_empty() and next.out.dot(out) > 0.8:
			var at: Vector3 = next.at + next.out * AWAY - Vector3(0, ARMS, 0)
			if fits(at) and at.distance_to(goal) < 0.12:
				ledge = next
				goal = at
				from = at
				player.global_position = at
				player.body.rotation.y = lerp_angle(player.body.rotation.y, atan2(-next.out.x, -next.out.z), 0.3)


func drop() -> void:
	player.state = "ground"
	player.velocity = Vector3.ZERO
	player.coyote = 1.0
	let_go = clock


func climb(quick: bool) -> void:
	var top: Vector3 = ledge.at - ledge.out * 0.42 + Vector3(0, 0.03, 0)
	if not fits(top):
		did.emit("No room up there", false)
		return
	player.state = "mantle"
	player.from = player.global_position
	player.to = top
	player.progress = 0.0
	pop = quick
	if quick:
		trick("Ledge boost", 0.5, true)


func haste() -> float:
	return 2.6 if pop else 1.0


func risen() -> void:
	if not pop:
		return
	pop = false
	var ahead := player.body.global_basis.z
	player.velocity = ahead * (Player.RUN + flow) * 0.8 + Vector3(0, Player.JUMP * 1.22, 0)
	player.coyote = 1.0
	player.grounded = false


func start_vault() -> bool:
	var ahead := flat().normalized()
	var feet := player.global_position
	var edge := lip(space(), feet, ahead, 0.38, 1.36, 1.7, mine())
	if edge.is_empty() or edge.out.dot(ahead) > -0.6:
		return false
	var top: float = edge.at.y
	var far: float = edge.far
	var deep := 0.0
	var over := false
	while deep < 1.7:
		deep += 0.1
		var p := Vector3(feet.x, top + 0.35, feet.z) + ahead * (far + deep)
		var hit := ray(space(), p, p - Vector3(0, 0.75, 0), mine())
		if hit.is_empty():
			over = true
			break
		if hit.position.y > top + 0.12:
			return false
	var end := feet + ahead * (far + (deep + 0.38 if over else 0.6))
	end.y = top + 0.04
	if over:
		var under := ray(space(), end + Vector3(0, 0.3, 0), end - Vector3(0, 0.45, 0), mine())
		end.y = maxf(top - 0.3, under.position.y + 0.03 if not under.is_empty() else -INF)
	var middle := feet + ahead * (far + minf(deep, 1.0) * 0.5)
	middle.y = top + 0.03
	if not fits(end) or not fits(middle, 1.0):
		return false
	var speed := flat().length()
	var great := far > 0.45 and far < 1.05
	trick("Perfect vault" if great else "Vault", 1.3 if great else 0.5, great)
	path = [feet, middle, end]
	along = 0.0
	leave = ahead * (Player.RUN + flow)
	lasts = maxf((feet.distance_to(middle) + middle.distance_to(end)) / maxf(speed + 0.6, 4.0), 0.30)
	player.state = "vault"
	player.velocity = leave
	player.body.rotation.y = atan2(ahead.x, ahead.z)
	return true


func vault(delta: float) -> void:
	clock += delta
	if player.want_jump:
		pressed_jump = clock
	along = minf(along + delta / lasts, 1.0)
	if along < 0.5:
		var t := along * 2.0
		player.global_position = Vector3(lerpf(path[0].x, path[1].x, t), lerpf(path[0].y, path[1].y, smoothstep(0.0, 0.75, t)), lerpf(path[0].z, path[1].z, t))
	else:
		var t := along * 2.0 - 1.0
		player.global_position = Vector3(lerpf(path[1].x, path[2].x, t), lerpf(path[1].y, path[2].y, smoothstep(0.35, 1.0, t)), lerpf(path[1].z, path[2].z, t))
	if along >= 1.0:
		player.state = "ground"
		player.velocity = leave
		player.coyote = 0.0
		vaulted = clock
		landed = clock
		landed_fast = false
		was_grounded = true
		falling = 0.0


func shown(usual: String) -> String:
	if player.state in ["hang", "vault"]:
		return player.state
	if pose_left > 0.0 and usual in ["ground", "air"]:
		return pose
	return usual
