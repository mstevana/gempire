class_name StallWatch
extends RefCounted
## Hang diagnostics for a headless suite: a watcher thread prints one "STALL" line when the suite's stage
## (`mark()`) has not changed for `limit_s` seconds, with the main loop's process-frame counter read twice,
## so a hang tells at once which step it is in and whether the main thread is blocked (frames frozen: a
## native deadlock / endless loop inside one frame) or still iterating (a coroutine that is never resumed).
## run_tests.sh shows the line next to HANG. Cost: one sleeping thread; nothing is printed while the suite
## makes progress.

var limit_s := 60.0
var _thread := Thread.new()
var _mutex := Mutex.new()
var _stage := "start"
var _since := 0
var _stop := false


func start(limit := 60.0) -> void:
	limit_s = limit
	_since = Time.get_ticks_msec()
	_thread.start(_run)


## The suite's current step (main thread).
func mark(stage: String) -> void:
	_mutex.lock()
	_stage = stage
	_since = Time.get_ticks_msec()
	_mutex.unlock()


## Call before quitting (joins the thread).
func stop() -> void:
	_mutex.lock()
	_stop = true
	_mutex.unlock()
	if _thread.is_started():
		_thread.wait_to_finish()


func _run() -> void:
	var told := ""
	while true:
		OS.delay_msec(500)
		_mutex.lock()
		var stop_now := _stop
		var stage := _stage
		var age := Time.get_ticks_msec() - _since
		_mutex.unlock()
		if stop_now:
			return
		if age < limit_s * 1000.0 or told == stage:
			continue
		told = stage
		var f0 := Engine.get_process_frames()
		OS.delay_msec(2000)
		var f1 := Engine.get_process_frames()
		print("STALL: no progress for %.0f s in \"%s\"; main loop %s (process frames %d -> %d in 2 s), pid %d" % [
			age / 1000.0, stage, "FROZEN (main thread blocked)" if f1 == f0 else "running (coroutine not resumed)",
			f0, f1, OS.get_process_id()])
