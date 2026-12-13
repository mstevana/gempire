class_name AgeInterludePlay
extends Node
## The M2_09 fortress interlude's timeline (EMPIRE.EXE 0357:000D), without drawing: the level loader plays it
## before the next level whenever gvar100 ([0x254F], the `SQ` switch's flag) is set, and clears it (0357:1506 ->
## 1591..15A3); only M5_00's drop at the fortress sets it (T7: "dropping you near the fortress", then EXTERN 5 ->
## M2_00). AgeInterlude (games/age/scripts/shell/) draws it in both looks; AgeTravel runs it headless.
##
## What 0357:000D does, read from the asm (reveng age/docs/gameplay_ge_age.md "0357:000D"):
##   * loads M2_09.3DW, hides object 0 (NULOS) and the camera object (the first id 1, VEHIC01; "Moi introuvable."
##     without one), sets [0x966] (the interlude mode: 1DEE:1A21 then only watches two events, nothing else of
##     the event layer runs), palette 2BIT01.CLT, the 1BIT01 picture as the backdrop (and the world's sprite
##     sheet), three behaviour ticks (2ED1:093F), then the main loop (0357:020B), one pass per frame:
##       a behaviour tick; the backdrop rows into the 3D buffer; the world drawn over it (2CAA:000D) with the view
##       pitch [0xD30] = [bp-6]; the buffer onto the screen. Stage 0: a 320 x 150 view at screen row 25, backdrop
##       rows 0..149, pitch 0x3D; after the slide a 320 x 90 view at row 31, backdrop rows 6..95, pitch 0xA9
##       (both put the projection axis on the same backdrop row: 25 + 110 = 31 + 104);
##   * behaviour op 0x17 d = 1 (event cmd 0, value 1: FLYMEC01's script, once it has driven up to the camera)
##     -> [0x18EC] = 2: the cockpit slides in (0357:02E8..036D, one step per two VGA retraces, the 3D not redrawn):
##     the 1OMPTEUR top strip from y = -80 down to 0 and the panel from y = 300 up to 121 (its last blit; the
##     remake's dashboard keeps the game's row 120), 180 steps; then the
##     dashboard's readouts (0A2D:077E: compass at heading 0, the meters), object 8 (the FLYMEC the player now
##     sits in) hidden, the 90-row view;
##   * the end of sequence 4 (event cmd 7, the ship flying off: VAISSEAU's script) -> [0x18EC] = 1: 50 more passes
##     with the view tilting down (pitch (49 - i) x 143 / 50 + 26, the backdrop rows moving up by i), then the
##     world is freed and the next level loads ("Loading..." over the last frame).
## The original never reads a key in the loop: it cannot be skipped (DOSBox 2026-10-04, Esc pressed during it).
## Pace: the loop has no 70 ms gate, a pass is one frame; DOSBox at 20000 cycles plays the whole interlude in
## about 8.3 s from its first frame to "Loading..." (~7 ms per pass; the slide 5.1 s). The remake steps a pass
## every PASS_MS and the slide at 35 Hz.

signal stage_changed(stage: int)
signal finished

enum Stage { BAND, SLIDE, COCKPIT, PAN, DONE }

const WORLD := "M2_09"
## The backdrop (1BIT01.IMS, shell sheet 2BIT01) and the palette (2BIT01.CLT).
const BACKDROP := "2BIT01"
const PALETTE := "2BIT01"
## One loop pass (remake pace: DOSBox at 20000 cycles, the interlude's own frame rate there: the 320 passes
## before the slide took 2.3 s, the 189 after it ~0.9 s).
const PASS_MS := 7.0
## The slide waits for a whole VGA retrace (276C:0213: the start, then the end of vertical retrace on port
## 0x3DA) before EACH of its two blits, so a step takes two 70 Hz frames: 35 Hz, 180 steps = 5.1 s (DOSBox
## 2026-10-04, 20000 cycles: the strips move 35.3 rows a second, the panel 197 -> 123 in 2.09 s).
const SLIDE_HZ := 35.0
const SLIDE_TOP_FROM := -80
const SLIDE_PANEL_FROM := 300
const SLIDE_PANEL_TO := 120
const PAN_FRAMES := 50
## [bp-6] -> [0xD30]: the view pitch of each layout.
const PITCH_BAND := 0x3D
const PITCH_COCKPIT := 0xA9
## The two views: [screen row, rows, first backdrop row].
const BAND_VIEW := [25, 150, 0]
const COCKPIT_VIEW := [31, 90, 6]
## Event values (1DEE:1A21 while [0x966]): behaviour op 0x17 d = 1 -> slide; sequence 4 ends -> the end.
const EVENT_SLIDE := 1
const SEQ_END := 4
## Object 8 (FLYMEC01, id 652) is hidden after the slide (0357:03A5..03B0).
const HIDE_AFTER_SLIDE := 8

var world: WorldLoader
var actors: AgeActorSystem
var camera: WorldObj
var stage := Stage.BAND
## [0x18EC]: 0 running, 2 slide asked, 0x63 cockpit, 1 the end asked.
var flag := 0
## [bp-6] (the pitch the next frame uses) and [bp-8] (the backdrop row offset of the pan).
var pitch := PITCH_BAND
var back_row := 0
## The frame last drawn: {"view": [row, rows, first backdrop row], "pitch", "back_row"} (the presentation's).
var frame := {}
## The slide: the top strip's and the panel's y, the steps done.
var slide_top := SLIDE_TOP_FROM
var slide_panel := SLIDE_PANEL_FROM
var slide_steps := 0
var pan_i := 0
## Loop passes run (behaviour ticks after the three of the setup).
var passes := 0
var _acc := 0.0
## When true, _process advances the timeline in real time (the presentation); tests call advance / pass_step.
var running := false


## `p_world`: the presentation's WorldLoader (M2_09 loaded), or null for a headless AgeScriptWorld.
func setup(p_world: WorldLoader = null) -> void:
	if p_world:
		world = p_world
	else:
		var sw := AgeScriptWorld.new()
		sw.load_age(AgeData.world(WORLD).duplicate(true))
		world = sw
	camera = null
	for o in world.objects:
		if o.id == 1:
			camera = o
			break
	if camera == null:
		push_error("AgeInterludePlay: Moi introuvable. (no id-1 object in %s)" % WORLD)
		camera = world.objects[0] if not world.objects.is_empty() else WorldObj.new()
	if not world.objects.is_empty():
		_hide(world.objects[0])
	_hide(camera)
	actors = AgeActorSystem.new()
	actors.name = "InterludeActors"
	add_child(actors)
	actors.set_process(false)
	actors.bind(world)
	actors.player = camera
	actors.camera = camera
	actors.world_event.connect(_on_event)
	actors.sequence_ended.connect(_on_sequence_ended)
	# 0357:01D2..01EC: three ticks before the loop
	for i in 3:
		actors.tick()
	stage = Stage.BAND
	flag = 0
	pitch = PITCH_BAND
	back_row = 0
	frame = {"view": BAND_VIEW, "pitch": pitch, "back_row": 0}


func _hide(o: WorldObj) -> void:
	if o:
		o.hidden = true
		o.sync()


func _on_event(_o: WorldObj, d: int) -> void:
	if d == EVENT_SLIDE:
		flag = 2


func _on_sequence_ended(seq_id: int, _cut: bool) -> void:
	if seq_id == SEQ_END:
		flag = 1


## The view of the current layout: [screen row, rows, first backdrop row].
func view() -> Array:
	return COCKPIT_VIEW if flag == 0x63 or flag == 1 else BAND_VIEW


## One pass of the main loop (BAND / COCKPIT), one step of the slide, or one frame of the pan.
func pass_step() -> void:
	match stage:
		Stage.BAND, Stage.COCKPIT:
			actors.tick()
			passes += 1
			frame = {"view": view(), "pitch": pitch, "back_row": 0}
			if flag == 2:
				flag = 0x63
				slide_top = SLIDE_TOP_FROM
				slide_panel = SLIDE_PANEL_FROM
				slide_steps = 0
				_set_stage(Stage.SLIDE)
			elif flag == 1:
				pan_i = 0
				_set_stage(Stage.PAN)
		Stage.SLIDE:
			# 0357:0304..036D: draw at (top, panel), then move each toward its end; stop when both are there
			slide_steps += 1
			if slide_top != 0:
				slide_top += 1
			if slide_panel != SLIDE_PANEL_TO:
				slide_panel -= 1
			if slide_top == 0 and slide_panel == SLIDE_PANEL_TO:
				_hide(world.objects[HIDE_AFTER_SLIDE] if world.objects.size() > HIDE_AFTER_SLIDE else null)
				pitch = PITCH_COCKPIT
				_set_stage(Stage.COCKPIT if flag != 1 else Stage.PAN)
		Stage.PAN:
			# 0357:03CA..0485: tick, the frame with the previous offset / pitch, then the next ones
			actors.tick()
			passes += 1
			frame = {"view": COCKPIT_VIEW, "pitch": pitch, "back_row": back_row}
			back_row = pan_i
			pitch = (49 - pan_i) * 143 / 50 + 26
			pan_i += 1
			if pan_i >= PAN_FRAMES:
				_set_stage(Stage.DONE)
				finished.emit()


func _set_stage(s: int) -> void:
	stage = s
	stage_changed.emit(s)


## The real-time step of the current stage (s).
func step_seconds() -> float:
	return 1.0 / SLIDE_HZ if stage == Stage.SLIDE else PASS_MS / 1000.0


## Advances the timeline by `delta` seconds of real time.
func advance(delta: float) -> void:
	_acc += delta
	while stage != Stage.DONE and _acc >= step_seconds():
		_acc -= step_seconds()
		pass_step()


## Runs the whole interlude at once (headless travel, tests); returns the passes run.
func run_to_end(max_steps := 20000) -> int:
	var n := 0
	while stage != Stage.DONE and n < max_steps:
		pass_step()
		n += 1
	return passes


## Total length in seconds at the remake pace (passes x PASS_MS + slide steps / SLIDE_HZ).
func length_s() -> float:
	return passes * PASS_MS / 1000.0 + slide_steps / SLIDE_HZ


func _process(delta: float) -> void:
	if running:
		advance(delta)
