extends AudioStreamPlayer

const CLIPS := {
	"build":preload("res://assets/audio/feedback/build.wav"),
	"remove":preload("res://assets/audio/feedback/remove.wav"),
	"connect":preload("res://assets/audio/feedback/connect.wav"),
	"zone":preload("res://assets/audio/feedback/zone.wav"),
	"growth":preload("res://assets/audio/feedback/growth.wav"),
	"road":preload("res://assets/audio/feedback/road.wav"),
	"bridge":preload("res://assets/audio/feedback/bridge.wav"),
	"stop":preload("res://assets/audio/feedback/stop.wav"),
	"airport":preload("res://assets/audio/feedback/airport.wav"),
	"power":preload("res://assets/audio/feedback/power.wav"),
	"water":preload("res://assets/audio/feedback/water.wav"),
	"blocked":preload("res://assets/audio/feedback/blocked.wav"),
	"morning":preload("res://assets/audio/feedback/morning.wav"),
	"milestone":preload("res://assets/audio/feedback/milestone.wav"),
}
const PRIORITIES := {"morning": 1, "connect": 2, "growth": 2, "milestone": 3}
var active_cue := ""

func _ready() -> void:
	volume_db = -13

func play_action(kind: String) -> void:
	if playing and (active_cue == kind or PRIORITIES.get(active_cue, 0) > PRIORITIES.get(kind, 0)):
		return
	active_cue = kind
	stream = CLIPS[kind]
	play()
