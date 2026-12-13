class_name AgeScriptSound
extends Node
## Plays the event VM's SOUND requests (op 0x03) on one digital channel, as the original's sample driver
## (031F): `<priority digit><NAME>.SND` -> games/age/data/sounds/NAME.wav at the script's rate (the sample's own
## rate when 0), repeated `count` times; SOUND 0 stops; a sample of LOWER priority than the one playing is
## dropped (031F:0004). Effects of the music driver (sound numbers > 0x7F) have no samples: silent. A stand-in
## until the AGE sound system replaces it (the runtime's `sound_requested` signal is the only input).

var runtime: AgeLevelRuntime
var player := AudioStreamPlayer.new()
var _prio := -1
var _left := 0
var _rate_scale := 1.0
## Every file started (tests).
var played: Array = []


static func attach(rt: AgeLevelRuntime, parent: Node) -> AgeScriptSound:
	var s := AgeScriptSound.new()
	s.name = "ScriptSound"
	s.runtime = rt
	parent.add_child(s)
	rt.sound_requested.connect(s._on_sound)
	return s


func _ready() -> void:
	player.bus = "Master"
	add_child(player)
	player.finished.connect(_on_finished)


func _on_sound(snd: int, count: int, rate: int, music_fx: bool) -> void:
	if music_fx:
		return
	if snd == 0:
		player.stop()
		_prio = -1
		return
	var e := runtime.sound_entry(snd)
	if e.is_empty():
		return
	if player.playing and int(e[1]) < _prio:
		return
	var path := "res://games/age/data/sounds/%s.wav" % String(e[0])
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStreamWAV = load(path)
	player.stream = stream
	player.pitch_scale = clampf(float(rate) / float(stream.mix_rate), 0.25, 4.0) if rate > 0 and stream.mix_rate > 0 else 1.0
	_prio = int(e[1])
	_left = maxi(count, 1) - 1
	played.append(String(e[0]))
	player.play()


func _on_finished() -> void:
	if _left > 0:
		_left -= 1
		player.play()
	else:
		_prio = -1
