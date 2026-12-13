class_name AgeSound
extends Node
## AGE's sound effects (the shell's; reveng age/docs/format_level_dat.md op 0x03, format_2d_av.md "Sound"): the
## nine in-game .SND samples as WAVs (games/age/data/sounds/NAME.wav, 8-bit mono at the original rate).
## Numbering as the SOUND op: 1..99 = the level's sound table (level JSON `sounds`, "" = none), >= 100 = the
## global table of ALL.DAT (100 CLIK1, 101 EXPLO, 102 CHOC1, 103 CHOCMOU, 104 CHOC, 105 LERT); 0 = stop;
## > 0x7F = 0x100 - n, a music-driver effect (no in-game music driver in AGE: silent). Each table name is
## "<priority digit><NAME>.SND": a sample does not interrupt one of a higher priority (031F:0004; the remake
## reads the digit as the priority, larger = more important, and equal priorities interrupt). One channel, as
## the original (and GE): a new sample stops the playing one. `rate` (Hz, 0 = the file's) sets the pitch;
## `count` = how many times it plays (0 = until cut). In 3D levels the sample sits at its object (GE's
## convention); without a position it plays flat.
## Host events (engine sounds, gameplay_ge_age.md): a dashboard click CLIK1, the stat alarm LERT (the
## temperature / oxygen alarms), see AgeShell.

const ENGINE := {"click": 100, "explosion": 101, "hit": 102, "bump_creature": 103, "bump": 104, "alarm": 105}
const DIR := "res://games/age/data/sounds/"

var host: Node
## [index, rate, count] of every sample started (tests, the room-sound hook).
var log: Array = []
var _player: Node
var _priority := -1
var _cache := {}


## The table entry of sound `index` ("<digit><NAME>.SND"), "" if none.
func entry(index: int) -> String:
	var st: Object = host.get("state") if host and "state" in host else null
	if st == null and Game.id == "age":
		st = Game.state()
	if st == null:
		return ""
	var table: Array = []
	var i := index
	if index >= 100:
		table = st.all_data.get("sounds", []) if "all_data" in st else []
		i = index - 100
	else:
		table = st.level_data.get("sounds", []) if "level_data" in st else []
	return String(table[i]) if i >= 0 and i < table.size() else ""


## "4CHOC1.SND" -> ["CHOC1", 4].
static func parse(e: String) -> Array:
	if e == "":
		return ["", 0]
	var name := e.get_basename()
	var prio := 0
	if name.length() > 1 and name.substr(0, 1).is_valid_int():
		prio = int(name.substr(0, 1))
		name = name.substr(1)
	return [name, prio]


static func path_of(name: String) -> String:
	return DIR + name + ".wav"


func stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var p := path_of(name)
		_cache[name] = load(p) if ResourceLoader.exists(p) else null
	return _cache[name]


func is_playing() -> bool:
	return _player != null and is_instance_valid(_player)


## The SOUND op / engine sounds: plays `index` (see above). `at` = a Vector3 in Godot space or a WorldObj.
func play(index: int, count := 1, rate := 0, at = null) -> bool:
	if index == 0:
		stop()
		return false
	if index > 0x7F:
		return false  # music-driver effect: AGE has no in-game music driver
	var p := parse(entry(index))
	if p[0] == "":
		return false
	return play_named(String(p[0]), int(p[1]), count, rate, at, index)


func play_named(name: String, priority := 0, count := 1, rate := 0, at = null, index := -1) -> bool:
	var s := stream(name)
	if s == null:
		return false
	if is_playing() and priority < _priority:
		return false  # 031F:0004: a lower-priority sample does not interrupt
	stop()
	log.append([index if index >= 0 else name, rate, count])
	var pos = at.root.global_position if at is WorldObj and at.root else at
	var pl: Node
	if pos is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = s
		p3.unit_size = 12.0
		add_child(p3)
		p3.global_position = pos
		pl = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = s
		add_child(p2)
		pl = p2
	if rate > 0 and s is AudioStreamWAV:
		pl.pitch_scale = clampf(float(rate) / (s as AudioStreamWAV).mix_rate, 0.25, 4.0)
	pl.set_meta("plays_left", count if count > 0 else 0x7FFF)
	pl.finished.connect(_on_finished.bind(pl))
	_player = pl
	_priority = priority
	pl.play()
	return true


func _on_finished(pl: Node) -> void:
	var left: int = int(pl.get_meta("plays_left", 1)) - 1
	pl.set_meta("plays_left", left)
	if left > 0 and pl == _player:
		pl.play()
		return
	if pl == _player:
		_player = null
		_priority = -1
	pl.queue_free()


func stop() -> void:
	if is_playing():
		_player.stop()
		_player.queue_free()
	_player = null
	_priority = -1


## An engine sound by name (ENGINE keys).
func engine(what: String, at = null) -> bool:
	return play(int(ENGINE.get(what, 0)), 1, 0, at)
