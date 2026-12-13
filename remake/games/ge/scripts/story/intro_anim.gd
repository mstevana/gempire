class_name IntroAnim
extends CanvasLayer
## The original's animated intro, played before the story crawl on a new game (`IntroAnim.play(host)`).
## It is GO.EXE's presentation (03F1:118C..1ABB), traced in ../reveng ge/docs/format_2d.md:
##   scene 1 (PRES1): fade in, two rounds of the five laser layers LAS1-5 with random pauses, the FORMEC
##     pod walking left; the brazier fire (colours 10-13) cycles, colours 1/2 flicker and 3-5 glow during shots;
##   scene 2 (PRES3, the ship): REAC2 engine hum, two rounds of TIR1, TIR2, LASER, TIR3; the engine lights
##     (colours 11-14) chase, then go dark; the SEQ jingle starts, the logo cross-fades in, and the credit
##     lines fade in and out row by row at the bottom until a key is pressed.
## Any key (or click / pad button) ends it at once, as in the original (06D8:1190 checks, then 1ABB).
## Assets are colour-index images built by data/images/intro/make_intro.py; the palette is animated in
## shaders/intro_palette.gdshader. `--intro-seek=<ms>` starts at that time (screenshots).

signal finished
signal _unwound  # the timeline coroutine has returned (after a skip)

const DIR := "res://data/images/intro/"
const VSYNC := 1000.0 / 70.0   # VGA mode 13h refresh: palette fades step once per retrace (08FD:0216)
const TICK := 100.0            # 0F5A:000F(10): 10 animation frames per second
const WALK_TICK := 62.0        # 0F5A:000F(16) during the FORMEC walk: 1000/16 ms
const DELAY_STEP := 120.0      # 03F1:08D5 / 0D7E wait in 120 ms steps, cycling the palette each step
## PRES1 (layer, frame) pairs that play BOUM1 instead of a laser (03F1:0470..04C5)
const BOOM := {0: [1, 2, 4], 1: [1, 2, 3, 4, 5, 6], 2: [1, 3], 3: [2, 3, 4], 4: [0, 1, 2, 3]}

var _man: Dictionary
var _images := {}          # file -> Image (LA8)
var _base: Image           # the scene picture (work surface 0x1618/0x161C)
var _over: Image           # current animation frame
var _over_pos := Vector2i.ZERO
var _strip: Image          # credit lines (opaque 320x20 at y=160)
var _fb := Image.create(320, 200, false, Image.FORMAT_LA8)
var _tex: ImageTexture
var _tex_b: ImageTexture
var _rect: TextureRect
var _rect_b: TextureRect   # cross-fade target (0F01:015E)
var _mat := ShaderMaterial.new()
var _dirty := true
var _pal_dirty := true
var _dac := PackedInt32Array()     # 24 colours x RGB, 6-bit (the VGA DAC)
var _table := PackedInt32Array()   # 16 x RGB: the scene palette the cycling routines read
var _c10 := 10    # DS:0285 fire rotation
var _c14 := 15    # DS:0287 engine-light rotation
var _c3 := 3      # DS:0289 laser-glow rotation

var _done := false
var _returned := false
var _t0 := 0
var _seek := 0.0
var _clock := 0.0      # timeline time (ms) the script has reached
var _last_tick := -1e9
var _rng := RandomNumberGenerator.new()
var _snd := AudioStreamPlayer.new()
var _streams := {}
var _jingle: Array = []


## Plays the intro on top of everything and returns when it ends or a key is pressed.
static func play(host: Node) -> void:
	var a := IntroAnim.new()
	host.add_child(a)
	await a.finished
	a.visible = false
	if not a._returned:  # let the timeline coroutine see the skip before the node goes
		await a._unwound
	a.queue_free()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_man = JSON.parse_string(FileAccess.get_file_as_string(DIR + "intro.json"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--intro-seek="):
			_seek = float(a.substr(13))
			_rng.seed = 1
	if _seek == 0.0:
		_rng.randomize()
	_dac.resize(72)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var box := AspectRatioContainer.new()
	box.ratio = 4.0 / 3.0   # 320x200 shown on a 4:3 monitor
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	_mat.shader = load("res://shaders/intro_palette.gdshader")
	_tex = ImageTexture.create_from_image(_fb)
	_tex_b = ImageTexture.create_from_image(_fb)
	_rect = _screen(box, _tex)
	_rect_b = _screen(box, _tex_b)
	_rect_b.visible = false
	add_child(_snd)
	_snd.finished.connect(_on_sound_finished)
	for n in ["BOUM1", "LASER3", "LASER5", "BRASIER", "REAC1", "REAC2", "SEQ1", "SEQ2", "SEQ3", "SEQ4"]:
		var path := Game.data("sounds/%s.wav" % n)
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for n in ["REAC1", "REAC2"]:  # played with repeat count 0 = 0x7FFF, i.e. looped (0B6E:00AD)
		if _streams.has(n):
			var s: AudioStreamWAV = _streams[n].duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
			_streams[n] = s
	Music.hold(true)  # GO.EXE plays no music under its intro
	_t0 = Time.get_ticks_msec()
	await _run()
	_returned = true
	_unwound.emit()


func _screen(box: Control, tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.material = _mat
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(r)
	return r


func _input(event: InputEvent) -> void:
	if _done or Time.get_ticks_msec() - _t0 < 400:
		return  # the launch key / window-activation click must not end it at once
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) \
			and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_jingle.clear()
	_snd.stop()
	Music.hold(false)
	finished.emit.call_deferred()


func _exit_tree() -> void:
	if not _done:
		Music.hold(false)


func _process(_delta: float) -> void:
	if _pal_dirty:
		_pal_dirty = false
		var p := PackedVector3Array()
		for i in 24:
			p.append(Vector3(_dac[i * 3], _dac[i * 3 + 1], _dac[i * 3 + 2]) / 63.0)
		_mat.set_shader_parameter("pal", p)
	if _dirty:
		_dirty = false
		_compose(_fb, _over)
		_tex.update(_fb)


# ------------------------------------------------------------------ timeline

func _run() -> void:
	# --- scene 1: PRES1 (03F1:1494..1666)
	_table = _palette("pres1")
	_base = _img("pres1_bg.png")
	_dirty = true
	await _fade_in()                       # 0D11:03C7: DAC stepped one unit per retrace
	if _done: return
	await _wait_fire(2000)
	for _r in 2:                        # 03F1:155F: layers 0..4, random 200..999 ms pauses
		for l in 5:
			await _pres1_layer(l)
			if _done: return
			await _wait_fire(200 + _rng.randi_range(0, 799))
			if _done: return
	await _wait_fire(2200)
	if _done: return
	await _formec_walk()                   # 03F1:0B01
	if _done: return
	# --- scene 2: PRES3, the ship (03F1:1675..1966)
	_table = _palette("pres3")             # set at once (0D11:000D), brightened x5/4 at 03F1:11B1
	for i in 16:
		_set_dac(i, _table[i * 3], _table[i * 3 + 1], _table[i * 3 + 2])
	_base = _img("pres3_bg.png")
	_over = null
	_dirty = true
	_stop()
	_play("REAC2")
	await _wait_engines(1000)
	for _r in 2:
		for step in [[1, 1500], [2, 0], [0, 2000], [3, 500]]:
			await _pres3_layer(step[0])
			if _done: return
			if step[1] > 0:
				await _wait_engines(step[1])
				if _done: return
	_stop()
	await _lights_off()                    # 03F1:17FE: colours 11-14 to black, one unit per retrace
	if _done: return
	_jingle = _man.jingle.duplicate()      # 0B6E:046E: SEQ1-4 sequence, runs on its own
	_on_sound_finished()
	await _logo_crossfade()
	if _done: return
	var n := 0
	while not _done:                       # 03F1:1A0D: credit pairs until a key
		await _credits(n)
		n = (n + 1) % _man.credits.size()


## Advances the timeline by `ms`; waits in real time unless seeking (then it returns at once).
func _wait(ms: float) -> void:
	_clock += ms
	while not _done and Time.get_ticks_msec() - _t0 + _seek < _clock:
		await get_tree().process_frame


func _seeking() -> bool:
	return _clock < _seek


## 0F5A:002A: waits until `period` ms after the previous tick; after a longer pause it returns at once
## (so the first frame of a layer is only up while the next one is drawn: one display frame here).
func _tick(period: float) -> void:
	var e := _clock - _last_tick
	if e >= 0.0 and e < period:
		await _wait(period - e)
	elif not _seeking():
		await get_tree().process_frame
	_last_tick = _clock


## 03F1:08D5: wait in 120 ms steps; the brazier crackles when nothing else plays, the fire cycles.
func _wait_fire(ms: int) -> void:
	for i in ms / int(DELAY_STEP):
		if not _snd.playing:
			_play("BRASIER")
		await _wait(DELAY_STEP)
		if _done: return
		_fire()


## 03F1:0D7E: the same for scene 2, cycling the engine lights.
func _wait_engines(ms: int) -> void:
	for i in ms / int(DELAY_STEP):
		if not _snd.playing:
			_play("BRASIER")
		await _wait(DELAY_STEP)
		if _done: return
		_engines()


func _fade_in() -> void:
	for i in 16:
		_set_dac(i, 0, 0, 0)
	for step in 63:
		for i in 48:
			_dac[i] = mini(_dac[i] + 1, _table[i])
		_pal_dirty = true
		await _wait(VSYNC)
		if _done: return


## 03F1:042C: one PRES1 laser layer at 10 fps.
func _pres1_layer(l: int) -> void:
	_table_set(3, [0, 0, 14, 0, 0, 23, 0, 0, 35])   # brighter laser glow while shooting
	_stop()
	var frames: Array = _man.pres1[l].frames
	for f in frames.size():
		var boom: bool = f in BOOM[l]
		if _snd.playing and not boom:
			_stop()
		if not _snd.playing:
			_play("BOUM1" if boom else ("LASER5" if _rng.randi_range(0, 9) >= 5 else "LASER3"))
		_show(frames[f])
		var r := _rng.randi_range(0, 29)              # colours 1/2 flicker (VGA only)
		if r < 10 or r >= 20:
			_toggle(1, [4, 8, 28], [0, 4, 14])
		if r >= 10:
			_toggle(2, [4, 22, 33], [0, 11, 22])
		_fire()
		_glow()
		await _tick(TICK)
		if _done: return
	_fire()
	_glow()
	await _tick(TICK)
	if _done: return
	_over = null
	_dirty = true
	_table_set(3, [0, 0, 8, 0, 0, 4, 0, 0, 12])
	for i in [3, 4, 5]:
		_set_dac(i, _table[i * 3], _table[i * 3 + 1], _table[i * 3 + 2])
	if _dac[3] != 0:
		_set_dac(1, 0, 4, 14)
	if _dac[6] != 0:
		_set_dac(2, 0, 11, 22)


## 03F1:0B01: the FORMEC pod walks left: 44 frames at 16 fps, shifted by the layer's deltaX after its
## 26 frames; it stays on screen.
func _formec_walk() -> void:
	var L: Dictionary = _man.pres1[5]
	_table_set(3, [0, 0, 14, 0, 0, 23, 0, 0, 35])
	for i in [3, 4, 5]:
		_set_dac(i, _table[i * 3], _table[i * 3 + 1], _table[i * 3 + 2])
	_stop()
	_play("REAC1")
	await _wait_fire(1000)
	if _done: return
	var frame := 0
	var off := Vector2i.ZERO
	var odd := false
	for i in 44:
		_show(L.frames[frame], off)
		await _tick(WALK_TICK)
		if _done: return
		if odd:
			_fire()
		odd = not odd
		frame += 1
		if frame == L.frames.size():
			frame = 0
			off += Vector2i(int(L.deltaX), int(L.deltaY))
	await _tick(WALK_TICK)


## 03F1:0920: one PRES3 shot layer; each frame fires BOUM1 (4 in 10) or LASER3, then the hum resumes.
func _pres3_layer(l: int) -> void:
	_stop()
	var frames: Array = _man.pres3[l].frames
	for f in frames.size():
		if not _snd.playing:
			_play("BOUM1" if _rng.randi_range(0, 9) >= 6 else "LASER3")
		_show(frames[f])
		_engines()
		await _tick(TICK)
		if _done: return
	_engines()
	await _tick(TICK)
	if _done: return
	_over = null
	_dirty = true
	_stop()
	_play("REAC2")


func _lights_off() -> void:
	while true:
		var zero := 0
		for i in range(33, 45):   # colours 11..14
			if _dac[i] > 0:
				_dac[i] -= 1
			else:
				zero += 1
		_pal_dirty = true
		await _wait(VSYNC)
		if _done or zero == 12:
			return


## 03F1:1967: the logo (PRES2 cut) blitted at (45,58) over the ship, shown by a 64-step cross-fade.
func _logo_crossfade() -> void:
	var logo: Dictionary = _man.logo
	var with_logo: Image = _base.duplicate()
	var li := _img(logo.file)
	with_logo.blit_rect_mask(li, li, Rect2i(Vector2i.ZERO, li.get_size()), Vector2i(int(logo.x), int(logo.y)))
	_compose(_fb, _over)  # the screen as it is, then the target with the logo
	_tex.update(_fb)
	var fb := Image.create(320, 200, false, Image.FORMAT_LA8)
	_base = with_logo
	_compose(fb, null)
	_tex_b.update(fb)
	_dirty = false
	_rect_b.modulate.a = 0.0
	_rect_b.visible = true
	for step in 64:
		_rect_b.modulate.a = (step + 1) / 64.0
		await _wait(VSYNC)
		if _done: return
	_dirty = true
	await get_tree().process_frame
	_rect_b.visible = false


## 03F1:0DC9: one credit pair in the bottom strip; the glyph rows use colours 16..23, which fade in
## from the bottom row up (each row starts when the one below reaches 16) and out the same way.
func _credits(n: int) -> void:
	_strip = _img(_man.credits[n])
	for c in range(16, 24):
		_set_dac(c, 0, 0, 0)
	_dirty = true
	var di := 7
	while true:
		for s in range(7, di - 1, -1):
			_bump(16 + s, 1)
		if _dac[(16 + di) * 3] == 16 and di != 0:
			di -= 1
		await _wait(VSYNC)
		if _done: return
		if di == 0 and _dac[48] == 63:
			break
	while true:
		for s in range(0, di + 1):
			_bump(23 - s, -1)
		if _dac[(23 - di) * 3] == 48 and di != 7:
			di += 1
		await _wait(VSYNC)
		if _done: return
		if di == 7 and _dac[48] == 0:
			break


# ------------------------------------------------------------------ palette

func _palette(key: String) -> PackedInt32Array:
	var t := PackedInt32Array()
	for c in _man.palettes[key]:
		for v in c:
			t.append(int(v))
	return t


func _table_set(first: int, rgb: Array) -> void:
	for i in rgb.size():
		_table[first * 3 + i] = rgb[i]


func _set_dac(i: int, r: int, g: int, b: int) -> void:
	_dac[i * 3] = r
	_dac[i * 3 + 1] = g
	_dac[i * 3 + 2] = b
	_pal_dirty = true


func _from_table(i: int, c: int) -> void:
	_set_dac(i, _table[c * 3], _table[c * 3 + 1], _table[c * 3 + 2])


func _toggle(i: int, bright: Array, dim: Array) -> void:
	var v: Array = bright if _dac[i * 3] == 0 else dim
	_set_dac(i, v[0], v[1], v[2])


func _bump(i: int, d: int) -> void:
	_set_dac(i, clampi(_dac[i * 3] + d, 0, 63), clampi(_dac[i * 3 + 1] + d, 0, 63), clampi(_dac[i * 3 + 2] + d, 0, 63))


## 03F1:000B: the brazier fire, colours 10..13 rotate through table entries 10..13.
func _fire() -> void:
	if not _snd.playing:
		_play("BRASIER")
	_c10 = 10 if _c10 + 1 == 14 else _c10 + 1
	var c := _c10
	for i in 4:
		_from_table(10 + i, c)
		c = 10 if c + 1 == 14 else c + 1


## 03F1:031B: the laser glow, colours 3..5 rotate.
func _glow() -> void:
	_c3 = 3 if _c3 + 1 == 6 else _c3 + 1
	var c := _c3
	for i in 3:
		_from_table(3 + i, c)
		c = 3 if c + 1 == 6 else c + 1


## 03F1:01A3: the ship's engine lights, colours 14..11 rotate backwards.
func _engines() -> void:
	_c14 = 14 if _c14 - 1 == 10 else _c14 - 1
	var c := _c14
	for i in 4:
		_from_table(14 - i, c)
		c = 14 if c - 1 == 10 else c - 1


# ------------------------------------------------------------------ pictures and sound

func _img(file: String) -> Image:
	if not _images.has(file):
		var im: Image = (load(DIR + file) as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_LA8)
		_images[file] = im
	return _images[file]


func _show(frame: Dictionary, off := Vector2i.ZERO) -> void:
	_over = _img(frame.file)
	_over_pos = Vector2i(int(frame.x), int(frame.y)) + off
	_dirty = true


func _compose(dst: Image, over: Image) -> void:
	dst.blit_rect(_base, Rect2i(0, 0, 320, 200), Vector2i.ZERO)
	if over:
		var r := Rect2i(Vector2i.ZERO, over.get_size())
		var p := _over_pos
		var clip := Rect2i(p, r.size).intersection(Rect2i(0, 0, 320, 200))
		if clip.has_area():
			dst.blit_rect_mask(over, over, Rect2i(clip.position - p, clip.size), clip.position)
	if _strip:
		dst.blit_rect(_strip, Rect2i(0, 0, 320, 20), Vector2i(0, 160))


func _play(name: String) -> void:
	if _seeking() or not _streams.has(name):
		return
	_snd.stream = _streams[name]
	_snd.play()


func _stop() -> void:
	_snd.stop()


func _on_sound_finished() -> void:
	if not _jingle.is_empty() and not _done:
		_play(_jingle.pop_front())
