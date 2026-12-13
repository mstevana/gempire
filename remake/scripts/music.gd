extends Node
## Background music (autoload "Music"). The original has one song, EMPIRE.MDY (AdLib), looped forever
## in-game; `data/music/EMPIRE.wav` is its rendition (reveng ge/tools/music.py, see music/README.md).
## Loops exactly one pass of the song (218.64 s), skipping the render's 3 s release tail.
## M toggles music; the on/off state and volume are kept in user://settings.cfg.

const TRACK := "res://data/music/EMPIRE.wav"
const SONG_SECONDS := 218.64
static var SETTINGS := UserPaths.file("settings.cfg")

var enabled := true
var volume_db := -6.0
var _player := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps playing while the game is paused (menu, dialogue)
	get_tree().auto_accept_quit = false  # closing the window goes through quit() (audio released first)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		enabled = cfg.get_value("audio", "music", true)
		volume_db = cfg.get_value("audio", "music_db", -6.0)
	add_child(_player)
	_player.volume_db = volume_db
	set_track(Game.def.music if Game.def else TRACK)


## The current game's in-game track (GameDefinition.music; "" = none). Game.select changes it.
var track := ""


func set_track(path: String) -> void:
	if path == track and (_player.stream != null or path == ""):
		return
	track = path
	_player.stop()
	_player.stream = null
	if path == "":
		return
	if not ResourceLoader.exists(path):
		push_warning("Music: %s missing" % path)
		return
	var stream: AudioStreamWAV = load(path)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	if path == TRACK:  # GE: one pass of the song, without the render's release tail
		stream.loop_end = int(SONG_SECONDS * stream.mix_rate)
	else:
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_player.stream = stream
	if enabled:
		_player.play()


func is_playing() -> bool:
	return _player.playing


func set_enabled(on: bool) -> void:
	enabled = on
	if on and not _player.playing and _player.stream:
		_player.play()
	elif not on:
		_player.stop()
	_save()


## Pauses / resumes the music without changing the setting (the intro animation plays without it).
func hold(on: bool) -> void:
	_player.stream_paused = on


func set_volume_db(db: float) -> void:
	volume_db = clampf(db, -40.0, 6.0)
	_player.volume_db = volume_db
	_save()


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("audio", "music", enabled)
	cfg.set_value("audio", "music_db", volume_db)
	cfg.save(SETTINGS)


## Quits the game (pause menu, window close, test suites). Every sound is stopped first and the audio thread
## gets a moment to release the stopped playbacks: quitting with a sound playing (or just stopped) leaks its
## AudioStreamPlayback and stream at exit ("ObjectDB instances were leaked").
func quit(exit_code := 0) -> void:
	var tree := get_tree()
	for p in tree.root.find_children("*", "AudioStreamPlayer", true, false) \
			+ tree.root.find_children("*", "AudioStreamPlayer2D", true, false) \
			+ tree.root.find_children("*", "AudioStreamPlayer3D", true, false):
		p.stop()
	# wall-clock time, not a timer: the frame after a long blocking step has a large delta and would end it at once
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 100:
		await tree.process_frame
	tree.quit(exit_code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		set_enabled(not enabled)
		get_viewport().set_input_as_handled()
