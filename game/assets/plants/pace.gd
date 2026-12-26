extends Node

const Quality := preload("res://assets/plants/quality.gd")
const ORDER := ["low", "medium", "high"]
const TARGET := 1.0 / 58.0
const WINDOW := 3.0
const RETRY := 180.0

@export var start := "medium"
@export var automatic := true

var level := 1
var time := 0.0
var frames := 0
var settling := 2
var slow := 0
var clock := 0.0
var again := [0.0, 0.0, 0.0]
var pause := [RETRY, RETRY, RETRY]


func _ready() -> void:
	add_to_group("pace")
	apply.call_deferred(maxi(ORDER.find(start), 0))


func _exit_tree() -> void:
	var view := get_tree().root
	view.scaling_3d_scale = 1.0
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED


func choose(to: String) -> void:
	automatic = to == "automatic"
	time = 0.0
	frames = 0
	slow = 0
	if not automatic:
		apply(maxi(ORDER.find(to), 0))


func apply(to: int) -> void:
	if not is_inside_tree():
		return
	level = to
	Quality.apply(get_tree(), ORDER[level])


func _process(delta: float) -> void:
	if not automatic:
		return
	clock += delta
	time += delta
	frames += 1
	if time < WINDOW:
		return
	var mean := time / frames
	time = 0.0
	frames = 0
	if settling > 0:
		settling -= 1
	elif mean > TARGET:
		slow += 1
		if slow >= 2 and level > 0:
			again[level] = clock + pause[level]
			pause[level] *= 2.0
			slow = 0
			settling = 1
			apply(level - 1)
	else:
		slow = 0
		if level < 2 and clock >= again[level + 1]:
			settling = 1
			apply(level + 1)
