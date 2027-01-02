class_name Quality
extends Node

const NAMES := ["Automatic", "Minimal", "Low", "Medium", "High", "My own"]
const OWN := 5
const DETAILS := ["size", "edges", "shadow", "air", "plants", "far", "shine", "detail"]
const LEVELS := [
	{"size": 0.5, "edges": 0, "shadow": 0, "air": 0, "plants": 0, "far": 0, "shine": 0, "detail": 0},
	{"size": 0.65, "edges": 1, "shadow": 1, "air": 1, "plants": 1, "far": 1, "shine": 0, "detail": 1},
	{"size": 0.8, "edges": 1, "shadow": 2, "air": 2, "plants": 2, "far": 2, "shine": 1, "detail": 1},
	{"size": 1.0, "edges": 2, "shadow": 3, "air": 3, "plants": 2, "far": 2, "shine": 2, "detail": 1},
]
const CHOICES := {
	"edges": ["Off", "Simple", "Best"],
	"shadow": ["Off", "Low", "Medium", "High"],
	"air": ["Off", "Low", "Medium", "High"],
	"plants": ["Few", "Some", "All"],
	"far": ["Near", "Middle", "Far"],
	"shine": ["Off", "Some", "Full"],
	"detail": ["Simple", "Full"],
}
const RENDERERS := ["Automatic", "Full", "OpenGL"]
const LIMITS := ["None", "60", "30"]
const STEPS := [0, 7, 10, 16]
const ATLAS := [512, 1024, 2048, 4096]
const FAR := [70.0, 140.0, 260.0]
const PLAIN_LIGHT := 0.93
const SLOW := 1.0 / 27.0
const FAST := 1.0 / 52.0

var main: Node3D
var level := 1
var automatic := true
var now: Dictionary = LEVELS[1].duplicate()
var time := 0.0
var frames := 0
var settling := 2
var failed := [0, 0, 0, 0]


func _ready() -> void:
	apply(1)


func choose(index: int) -> void:
	automatic = index == 0
	time = 0.0
	frames = 0
	if index == OWN:
		own()
	else:
		apply(1 if automatic else index - 1)


func own() -> void:
	var picked := {}
	for key: String in DETAILS:
		picked[key] = main.settings.values[key]
	level = clampi(int(picked.shadow), 0, 3)
	put(picked)


func change(key: String, value: Variant) -> void:
	for each: String in DETAILS:
		main.settings.put(each, now[each])
	main.settings.put(key, value)
	main.settings.put("graphics", OWN)


func apply(to: int) -> void:
	level = to
	put(LEVELS[level])


func put(one: Dictionary) -> void:
	now = one.duplicate()
	var look: Look = main.look
	if look.air:
		look.air.set_shader_parameter("steps", maxi(1, STEPS[one.air]))
		look.haze.visible = one.air > 0
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = one.size
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if one.edges == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	view.msaa_3d = Viewport.MSAA_2X if one.edges == 2 else Viewport.MSAA_DISABLED
	look.environment.glow_enabled = one.shine > 0
	look.environment.tonemap_mode = Environment.TONE_MAPPER_REINHARDT if one.detail == 0 else Environment.TONE_MAPPER_AGX
	look.softer = PLAIN_LIGHT if one.detail == 0 else 1.0
	look.environment.tonemap_exposure = look.exposure * look.softer
	RenderingServer.global_shader_parameter_set("mirror", [0.0, 12.0, 22.0][one.shine])
	RenderingServer.directional_shadow_atlas_set_size(ATLAS[one.shadow], true)
	look.sun.shadow_enabled = one.shadow > 0
	if main.player:
		main.player.lamp.shadow_enabled = one.shadow > 1
	look.motes.visible = one.air > 0
	if main.thrift:
		main.thrift.use(one.detail == 0 or one.shine == 0, one.detail == 0)
		main.thrift.thin(one.size * (0.7 if one.detail == 0 else 1.0))
	main.show_grade()
	look.woods.thin(one.plants, FAR[one.far])
	reach()
	if main.hud:
		main.hud.show_graphics(now)


func reach() -> void:
	if main.player and main.player.camera.far != 620.0 and main.player.camera.far != 80.0:
		main.player.camera.far = FAR[now.far]


func limit(index: int) -> void:
	Engine.max_fps = [0, 60, 30][index]


func _process(delta: float) -> void:
	if not automatic:
		return
	time += delta
	frames += 1
	if time < 3.0:
		return
	var mean := time / frames
	if settling > 0:
		settling -= 1
	elif mean > SLOW and level > 0:
		failed[level] += 1
		settling = 1
		apply(level - 1)
	elif mean < FAST and level < 3 and failed[level + 1] < 2:
		settling = 1
		apply(level + 1)
	time = 0.0
	frames = 0
