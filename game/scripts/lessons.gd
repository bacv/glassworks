class_name Lessons
extends Node

const ALL := [
	["walk", "Walk with W A S D and look round with the mouse."],
	["run", "Hold Shift to run."],
	["read", "Stand before a note, graffiti or scrawl on a wall and press E to read it. It goes into the notebook."],
	["notebook", "Press Tab to open the notebook. Leads shows the five locks and the notes about each, with hints in three steps and a button that puts a lock on the compass. Suspects counts which things fit what the player makes of the clues."],
	["lock", "Open one of the five locks. Each keeps one true clue about one treasure, and the notes on the walls tell how it opens. Unread notes glint from close by."],
	["jump", "Press Space to jump."],
	["climb", "Jump at a crate, a bench or a window sill to climb onto it. There is also a ladder in the Furnace Hall."],
	["inspect", "Stand before a thing and press E. The computer then works on it with one core for about ten seconds. Without this work nobody can claim it. The work goes on while you walk away."],
	["lamp", "Press F for the hand lamp. Some corners are dark."],
	["pick", "Press Q beside a stone on the floor to pick it up. You can hold six."],
	["throw", "Click the left mouse button to throw a stone. Every window pane breaks, and all players see and hear it."],
	["zoom", "Hold the right mouse button to zoom in over the shoulder. In the menu, under Sound and mouse, a click can switch it on and off instead."],
	["parkour", "In the menu, under Controls, you can switch on Parkour mode: C vaults over ledges and slides, Space jumps off walls and out of vaults, and good timing makes you faster."],
	["bottle", "Look at a bottle and press E or Q to pick it up. Click to throw it, or press Q to put it down. A stone breaks bottles on a shelf too."],
	["wave", "Press G to wave. Other players, Lena, Sefa, MG and the explorer see it, and some wave back."],
	["sit", "Press E at a chair to sit down. Walk to stand up. You can also sit on a log or on an edge."],
	["break", "Look at a chair and click the left mouse button to break it. A thrown stone breaks it too."],
	["paint", "Take a spray can with E. Hold the left mouse button to paint on a wall, and press Q to put the can away."],
	["person", "Somebody sits by the fire at the tent in the north-west. Walk up and press E to talk."],
	["dunes", "A faint path starts at the gap in the fence behind the tent and winds north-west, deep into the forest. Follow it to the signpost at its end and press E there to walk to the dunes and the sea."],
	["tunnel", "An old tunnel runs under the factory. Its two hatches are hidden in the woods, one in the west behind the gap in the fence, one far in the south. Give hints, do not lead there at once. Press E on a hatch to climb down. F is the lamp."],
	["rod", "In the tunnel there is a workshop with glowing glass rods. Take one with E, click to swing it, and press Q to put it away."],
	["dance", "Press B to dance. There is a radio on a crate in the Furnace Hall: press E there to change the tune. Everybody near hears it."],
	["ball", "In the meadow in the east is a football pitch with two goals. Walk or run into the ball to kick it. The first side with five goals wins. You can kick it too: use 'ball'."],
	["cart", "A mine cart runs in a circle through the tunnel. Press E to climb in, W to pump, S to brake and E to get off. It takes three."],
	["talk", "Press T, type and press Enter to talk. You hear it, and so does everyone in the factory."],
	["voice", "Hold V to speak with your own voice. Only players who stand near hear it."],
	["call", "Press 1 to whistle, 2 to shout, 3 to laugh and 4 to clap. Players nearby hear it."],
	["claim", "After a thing is worked, press C on its sheet, or open the notebook with Tab and tick what to claim: some, all or none. Every claim costs gas. Only a claim shows whether it was a treasure."],
]
const STORY := """Glassworks is a treasure hunt for several people in an abandoned glass factory, with an old forest around it.

THE GOAL. Thirteen of the 217 things in the factory hide a treasure, and all thirteen count the same. Every three of the thirty-six puzzles give the clues to one treasure, and the five locks give the clues to the thirteenth. Find out which things they are, inspect them, and claim them. A solved puzzle sets itself back, so every player can solve all of them.

THE CLUES. The night shift locked away what it knew in five places: writing in milk on the west wall of the Warehouse that only shows under the hand lamp, three batch levers with a wheel in the Batch House, five singing glasses in the Cutting Shop, a stopped clock in the Canteen and a safe in the Foreman's Office. Each keeps a true clue about the thing: the room it is in, what kind of thing it is, its colour, the chalk mark on it, or in which half of the room it stands. The clues are riddles. There are 30 notes, graffiti and scrawls on the walls. About twenty tell how to open the locks, the rest are scribbles left by workers. A lock that one player opens is open for everybody, but each player has to read the paper inside. Let your teammate work the locks out; you can turn dials and strike glasses with use when they ask. Several true clues together leave only one thing. The sun rises in the east; now, late in the afternoon, it stands in the south-west.

THE WORK. Before a thing can be claimed, the player's computer must work on it: a calculation on one processor core for about ten seconds or more, started by inspecting the thing. The work does not show whether the thing is the treasure. It only makes a claim possible.

THE CLAIMS. A claim says: I think this is a treasure. The player chooses which worked things to claim: some, all or none. Every claim costs gas, the fee for writing on the blockchain. To pay it, the player needs the blockchain module running in Logos Basecamp, caught up with the network, with some money in its wallet. Someone who claims everything can lose more than they win, so the clues are worth money. Only after a claim is on the channel does the organiser's answer come: a treasure, or not. The organiser has fixed the answer before the hunt, sealed, so it cannot be changed later. Claims are public and stand in order. A claim does not name the thing. Another player can only recognise it after working on the same thing, and can then claim it too, but the earlier claim stays first. Nobody can reuse another player's claim as their own.

LOGOS. The game starts from Logos Basecamp, an app that runs small programs called modules on your own computer. Chat travels between the players through Logos messaging. Movement and shared toys go straight between players or through a small game server, because that is faster. Claims are written to a channel on the Logos blockchain, where everyone can check them. The player pays the fee for each claim from their own Logos wallet.

THE PLACE. The Furnace Hall is in the west, twelve more rooms are to the east and north, and a yard with rails and a creek is to the south. Workers left a table by the creek. Lena has put up a tent in the far north-west corner and sits by her fire; walk up to her and talk. Sefa sits by the fire place in the dunes. MG sits on the beach there in swim shorts with a towel and a pack of UNO cards, and watches two friends who try to swim across the ocean. On the upper floor of the Sheet Hall a guy with a mustache kneels and builds a Logos blockchain node; he needs the Blockchain station below him to have power. On the sofa in the Showroom sit two programmers with laptops, a bald guy who loves Rust and a guy with a tall quiff who fights with C bindings. In the belfry over the Great Hall hangs a bell: press E there, or hit it with a stone. Pigeons sit in the yard and fly up when somebody comes near. Behind the tent a path leads through a gap in the fence to the dunes and the sea. The forest beyond the fence is dark. Under the factory runs an old tunnel, from a hatch in the Boiler Room to another in the woods: it has an arcade with the Pane Game and light cycles for up to four riders, a workshop with glowing rods, a plate that beams people elsewhere, a store with furballs, a little museum, a mine cart for three that runs through a crystal cave, five crystals that play notes, and a secret that you let your teammate find alone. In the meadow in the east is a football pitch, and further south there rockets wait for a match; north of the halls a machine throws glass plates to hit with stones; on the roof of the Great Hall stands a pigeon loft where one can feed the birds; every six minutes an explorer with a long braid runs down the outside of the east fence, over the creek and west along the south bank into the forest, where a golden owl stands on a stone; in the Warehouse and elsewhere stand cardboard boxes to hide under; in the Furnace Hall stands a radio, the Boiler Room has the shift whistle, in the Foreman's Office a phone rings now and then, and in the woods to the west there are a swing, a black slab and a blue box that never stays long. Twelve small glass animals are hidden everywhere; empty places in the museum give hints. All this is for fun: nothing of the hunt is hidden in the forest, in the dunes or in the tunnel."""

var main: Node3D
var done := {}
var walked := 0.0
var last := Vector3.INF
var marker: Node3D
var beam: MeshInstance3D
var marked := {}
var left := 0.0


func did(what: String) -> void:
	if done.has(what):
		return
	done[what] = true
	if main.mate:
		main.mate.note({"text": "Your teammate did this for the first time: %s" % what})


func _process(delta: float) -> void:
	var player: Player = main.player
	if last == Vector3.INF:
		last = player.global_position
	var step := player.global_position.distance_to(last)
	last = player.global_position
	if step < 1.0:
		walked += step
		if player.grounded:
			main.feats.measure("walked", step)
	if walked > 4.0:
		did("walk")
	if player.want_run and player.velocity.length() > 3.5:
		did("run")
	if player.state == "mantle" or player.state == "ladder":
		did("climb")
	elif player.shown == "air" and player.velocity.y > 1.0:
		did("jump")
	if marker:
		left -= delta
		marker.rotate_y(delta * 1.4)
		beam.position.y = 0.35 + 0.08 * sin(left * 3.0)
		if left < 0.0 or player.target.get("id", "") == marked.get("id", "-"):
			marker.queue_free()
			marker = null


func show_to_player(thing: Dictionary) -> void:
	if marker:
		marker.queue_free()
	marked = thing
	left = 90.0
	marker = Node3D.new()
	beam = MeshInstance3D.new()
	var shape := PrismMesh.new()
	shape.size = Vector3(0.24, 0.30, 0.24)
	beam.mesh = shape
	beam.rotation.x = PI
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.5, 1.6, 1.9)
	material.no_depth_test = true
	material.render_priority = 110
	beam.material_override = material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(beam)
	var middle: Vector3 = (thing.low + thing.high) / 2.0
	marker.position = Vector3(middle.x, thing.high.y, middle.z)
	main.add_child(marker)


func report() -> String:
	var out: PackedStringArray = ["What your teammate has done and not done yet. Teach what is missing when it fits the moment, one thing at a time:"]
	for one: Array in ALL:
		out.append("[%s] %s: %s" % ["done" if done.has(one[0]) else "NOT YET", one[0], one[1]])
	return "\n".join(out)
