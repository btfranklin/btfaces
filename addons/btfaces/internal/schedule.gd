extends RefCounted
## Evaluate the clock directly, including when seeking backwards across a blink.

var rest: Dictionary
var rotation: Vector3
var rise: float
var _blink_interval: float
var _first_blink: float
var _glance_interval: float
var _phase: float
var _breath_rate: float
var _turn_rate: float


func _init(seed_node: Seedpath.Seed) -> void:
	_blink_interval = lerpf(2.8, 5.3, _unit(seed_node, "interval"))
	_first_blink = lerpf(.6, 2.6, _unit(seed_node, "first"))
	_glance_interval = lerpf(1.3, 2.7, _unit(seed_node, "glance"))
	_phase = TAU * _unit(seed_node, "phase")
	_breath_rate = TAU / lerpf(3.1, 5.1, _unit(seed_node, "breath"))
	_turn_rate = TAU / lerpf(5.0, 8.5, _unit(seed_node, "turn"))
	rest = {
		"smile": lerpf(-.19, .24, _unit(seed_node, "corners")),
		"brow_lift": lerpf(-.17, .2, _unit(seed_node, "brow")),
		"lip_press": .17 * _unit(seed_node, "lips"),
	}


func _unit(seed_node: Seedpath.Seed, key: String) -> float:
	return seed_node.child(key).random().uint32() / 4294967296.0


func sample(seconds: float, pose: Dictionary) -> void:
	var t := fposmod(seconds - _first_blink, _blink_interval)
	var closure := smoothstep(0, .078, t) * (1 - smoothstep(.108, .244, t))
	pose.blink_left = closure
	pose.blink_right = closure
	# Dwell between glances. A short eased transition avoids teleporting the iris.
	var gaze := seconds / _glance_interval
	var step := floorf(gaze)
	var k := step + smoothstep(0, .094 / _glance_interval, gaze - step)
	pose.gaze_x = .29 * sin(_phase + 2.37 * k)
	pose.gaze_y = .16 * cos(_phase + 1.81 * k)
	var turn := _phase + seconds * _turn_rate
	var breath := sin(_phase + seconds * _breath_rate)
	rotation = Vector3(.012 * breath, .046 * sin(turn), .014 * cos(.81 * turn))
	rise = .0014 * breath
