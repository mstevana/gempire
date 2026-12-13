extends Node
## Music autoload: the song loads, loops exactly one pass, plays (also while paused) and toggles.
## Run: godot --headless --path . res://tests/test_music.tscn

var failures := 0
var checks := 0
## A script error that aborts part of the suite runs fewer checks: that fails too.
const MIN_CHECKS := 5


func _ready() -> void:
	await get_tree().process_frame
	Music.set_enabled(true)
	var s: AudioStreamWAV = Music._player.stream
	_check("song loaded (%.1f s at %d Hz)" % [s.get_length(), s.mix_rate], s != null and s.get_length() > 218.0)
	_check("loops one pass of the song (loop end %.2f s)" % (float(s.loop_end) / s.mix_rate),
		s.loop_mode == AudioStreamWAV.LOOP_FORWARD and absf(float(s.loop_end) / s.mix_rate - Music.SONG_SECONDS) < 0.01)
	_check("playing", Music.is_playing())
	get_tree().paused = true
	await get_tree().create_timer(0.3, true).timeout
	_check("keeps playing while the game is paused", Music.is_playing())
	get_tree().paused = false
	Music.set_enabled(false)
	_check("M toggle: off", not Music.is_playing())
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
