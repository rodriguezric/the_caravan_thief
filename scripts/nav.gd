extends Node
## Menu navigation with held-direction repeat (autoload "Nav").
##
## Input.is_action_just_pressed only fires once, so holding the d-pad or the
## stick on a list did nothing after the first step. Nav.pressed(dir) is true
## on the first press and then repeats while the direction stays held: after
## REPEAT_DELAY, every REPEAT_EVERY (seconds, so 120 Hz phones repeat at the
## same pace). Lists and menus use it; minigames and the field don't.

const DIRS := ["up", "down", "left", "right"]
const REPEAT_DELAY := 0.35
const REPEAT_EVERY := 0.08

var _held := {}
var _tick := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# before every screen, so this frame's answer is ready when they ask
	process_priority = -100


func _process(delta: float) -> void:
	for d in DIRS:
		_tick[d] = false
		if Input.is_action_just_pressed(d):
			_held[d] = 0.0
		elif Input.is_action_pressed(d):
			var before: float = _held.get(d, 0.0)
			var now := before + delta
			_held[d] = now
			if now >= REPEAT_DELAY:
				# one tick each time we cross the next repeat step
				var steps_before := floori(maxf(0.0, before - REPEAT_DELAY) / REPEAT_EVERY)
				var steps_now := floori((now - REPEAT_DELAY) / REPEAT_EVERY)
				_tick[d] = before < REPEAT_DELAY or steps_now > steps_before
		else:
			_held.erase(d)


func is_repeat(dir: String) -> bool:
	## This frame's step comes from holding, not a fresh press: lists stop at
	## their ends instead of wrapping round.
	return bool(_tick.get(dir, false)) and not Input.is_action_just_pressed(dir)


func pressed(dir: String) -> bool:
	## First press, or a repeat while held.
	return Input.is_action_just_pressed(dir) or bool(_tick.get(dir, false))


func step(i: int, n: int, back: String, fwd: String) -> int:
	## A list index moved by `back` / `fwd`: a fresh press wraps at the ends,
	## a held repeat stops there.
	if n <= 0:
		return i
	var d := 1 if pressed(fwd) else (-1 if pressed(back) else 0)
	if d == 0:
		return i
	var j := i + d
	if j < 0 or j >= n:
		return i if is_repeat(fwd if d > 0 else back) else posmod(j, n)
	return j
