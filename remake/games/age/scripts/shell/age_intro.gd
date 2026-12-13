class_name AgeIntro
extends Control
## AGE's intro (INTRO.EXE 05FF:0719, reveng age/docs/format_2d_av.md "INTRO.EXE"), rebuilt from the original
## files on the 320x200 indexed screen (games/age/scenes/age_intro.tscn, the definition's `systems.intro`),
## played on a new game (AgeShell.new_game, AgeMain with no level) unless `--skip-intro`:
##   1. the Tomahawk logo videos DIO, DISK, CLA, PUCE, TOM (the original IMD files decoded here: frame 0 raw,
##      then deltas; at most 30 fps, the last frame shown twice) with the EMPIRE2 song;
##   2. a fade to white with EXPLO, the 2OGTOM logo with COME and a ~5 s wait (skipped in German, 0578:06F2);
##   3. JSCROLL over 2FOND2 (the parallax planes and the ship, FUSEE looped), JVAISSO over 2FOND1 (the ship's
##      arrival, meteors, the NAVET craft), 2TITRE over 2PLANET (the A, G, E letters and the dots, 1000/14 ms)
##      with the AGE song;
##   4. the cockpit menu (05FF:2A61): 2OMODO with the dashboard strips sliding in; the line under the pointer
##      (x < 120 guided tour, x > 200 start of game, between: "your turn", not clickable) shown in the comm
##      window; guided tour = the documentation computer, then the game (the original's `DOC` argument).
## Left out, as decided for GE: the launcher questions (ALL.ASK), the 2DEMO demo / game choice and the
## DEMO.EXE attract mode, the GRILLE copy protection. The 3D ship of the JSCROLL scene (M0_00.3DW rendered
## by the engine, 15D5:000D) is not drawn; the parallax step sizes and scene lengths are approximations.
## Music (remake choice): the AdLib versions play as in the original with an AdLib card (EMPIRE2 under the
## logo, AGE under the title and menu), following the music on / off setting (M) and volume; AGE has no
## in-game music (EMPIRE.EXE has no MDY player), so the game itself stays without music.
## Any key / click / pad button skips the current part; Esc skips to the menu.

signal finished(tour: bool)

const SW := 320
const SH := 200
const STAGES := ["videos", "logo", "scroll", "vaisso", "title", "menu"]

var screen: AgeScreen
var stage := ""
var menu_line := 1
var _t := 0.0
var _step_t := 0.0
var _music: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _loop_sfx: AudioStreamPlayer
var _skip_all := false
# videos
var _videos: Array = []
var _video_i := -1
var _imd := PackedByteArray()
var _imd_pos := 0
var _imd_left := 0
var _frame := PackedByteArray()
# animations
var _anim := {}
var _anim_steps := 0
var _done := false
var _docs: AgeDocsComputer
var _tour := false


## A new game: the intro scene when the game has one (and `--skip-intro` is not given), else the start level.
static func start_new_game() -> void:
	var def := Game.get_def("age")
	var path := String(def.systems.get("intro", "")) if def else ""
	var tree := Engine.get_main_loop() as SceneTree
	if path != "" and ResourceLoader.exists(path) and not "--skip-intro" in OS.get_cmdline_user_args():
		tree.change_scene_to_file(path)
	else:
		AgeMain.enter_level(AgeState.START_LEVEL)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.id == "age":
		# the arrival flight's scenes load in the background while the intro plays (AgeRoomHost.preload_level)
		AgeRoomHost.preload_level.call_deferred(AgeState.START_LEVEL)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	screen = AgeScreen.new()
	add_child(screen)
	_music = AudioStreamPlayer.new()
	_music.volume_db = Music.volume_db if is_instance_valid(Music) else -6.0
	add_child(_music)
	_sfx = AudioStreamPlayer.new()
	add_child(_sfx)
	_loop_sfx = AudioStreamPlayer.new()
	add_child(_loop_sfx)
	_videos = AgeShellData.section("intro").get("videos", ["DIO", "DISK", "CLA", "PUCE", "TOM"])
	Music.hold(true)
	var first := "videos"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--intro-stage="):
			first = a.substr(14)
	set_stage(first)
	Screenshot.maybe_capture(self, 60)


func _exit_tree() -> void:
	if is_instance_valid(Music):
		Music.hold(false)
	if not _handed_over:
		AgeRoomHost.drop_prebuilt()


## The flight's host is built ahead while the screen is still (AgeRoomHost.prebuild_tick): the menu once its strips
## slid in, the logo's long hold (French / German), not while a picture moves.
var _handed_over := false


func _still_picture() -> bool:
	if _docs and _docs.is_open():
		return false
	return (stage == "menu" and _t > 1.2) or (stage == "logo" and _t > 0.8)


func _play_music(name: String) -> void:
	var p := "res://games/age/data/music/%s.wav" % name
	if not Music.enabled or not ResourceLoader.exists(p):
		_music.stop()
		return
	if _music.stream and _music.stream.resource_path == p and _music.playing:
		return
	_music.stream = load(p)
	_music.play()


func _play_sfx(name: String, loop := false) -> void:
	var p := "res://games/age/data/sounds/intro/%s.wav" % name
	if not ResourceLoader.exists(p):
		return
	var pl := _loop_sfx if loop else _sfx
	var s: AudioStreamWAV = load(p).duplicate()
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	pl.stream = s
	pl.play()


## Starts part `s` of the intro (tests and `--intro-stage=` jump straight to one).
func set_stage(s: String) -> void:
	stage = s
	_t = 0.0
	_step_t = 0.0
	_anim_steps = 0
	_done = false
	_loop_sfx.stop()
	screen.set_whiteness(0.0)
	screen.set_brightness(1.0)
	match s:
		"videos":
			_play_music("EMPIRE2")
			_video_i = -1
			_next_video()
		"logo":
			_play_music("EMPIRE2")
			_play_sfx("EXPLO")
			screen.set_palette(AgeShellData.palette_texture("2OGTOM"))
			screen.clear(0, true)
			screen.rows(AgeShellData.sheet("2OGTOM"), 0, 199, 0)
			screen.commit()
		"scroll":
			_anim = AgeShellData.section("intro").get("anims", {}).get("JSCROLL", {})
			screen.set_palette(AgeShellData.palette_texture("2FOND2"))
			_play_sfx("FUSEE", true)
			_draw_anim()
		"vaisso":
			_anim = AgeShellData.section("intro").get("anims", {}).get("JVAISSO", {})
			screen.set_palette(AgeShellData.palette_texture("2FOND1"))
			_draw_anim()
		"title":
			_play_music("AGE")
			_anim = AgeShellData.section("intro").get("anims", {}).get("2TITRE", {})
			screen.set_palette(AgeShellData.palette_texture("2TITRE"))
			_draw_anim()
		"menu":
			_play_music("AGE")
			screen.set_palette(AgeShellData.palette_texture("2OMODO"))
			_draw_menu()
		_:
			_finish(false)


func next_stage() -> void:
	var i := STAGES.find(stage)
	if i < 0 or i + 1 >= STAGES.size():
		return
	set_stage(STAGES[i + 1])


# ------------------------------------------------------------------ IMD videos

func _next_video() -> void:
	_video_i += 1
	if _video_i >= _videos.size():
		next_stage()
		return
	var name := String(_videos[_video_i])
	var p := AgeShellData.DIR + "video/%s.IMD" % name
	_imd = FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else PackedByteArray()
	screen.set_palette(AgeShellData.texture_of6(AgeShellData.palette6(name)))
	_frame = PackedByteArray()
	_frame.resize(SW * SH)
	if _imd.size() < 4:
		_next_video.call_deferred()
		return
	var count := _imd.decode_u16(0)
	var size0 := _imd.decode_u16(2)
	_decode(4 + 0x301, 4 + size0)   # frame 0: a byte, a palette (ignored), then the picture (0578:01A0)
	_imd_pos = 4 + size0
	_imd_left = count - 1
	_show_frame()


## One IMD picture: type 2 = 64000 raw pixels; else a pure delta: b & 0x80 -> (b & 0x7F) + 1 literal pixels,
## else skip b + 1 pixels (0422:0002).
func _decode(at: int, end: int) -> void:
	if at >= _imd.size():
		return
	var kind := _imd[at]
	var p := at + 1
	if kind == 2:
		var n := mini(SW * SH, _imd.size() - p)
		for i in n:
			_frame[i] = _imd[p + i]
		return
	var o := 0
	end = mini(end, _imd.size())
	while o < SW * SH and p < end:
		var b := _imd[p]
		p += 1
		if b & 0x80:
			var n := (b & 0x7F) + 1
			for i in n:
				if o + i < SW * SH and p + i < end:
					_frame[o + i] = _imd[p + i]
			p += n
			o += n
		else:
			o += b + 1


func _video_step() -> void:
	if _imd_left <= 0 or _imd_pos + 4 > _imd.size():
		_next_video()
		return
	var size := _imd.decode_u16(_imd_pos + 2)
	_decode(_imd_pos + 4, _imd_pos + 4 + size)
	_imd_pos += 4 + size
	_imd_left -= 1
	_show_frame()


func _show_frame() -> void:
	screen.pixels = _frame.duplicate()
	screen.mask.fill(255)
	screen.commit()


# ------------------------------------------------------------------ ANI scenes

func _sheet_of(slot: int) -> String:
	return String(_anim.get("sheets", {}).get(str(slot), ""))


func _piece(pc: Array, transparent: bool) -> void:
	var sh := _sheet_of(int(pc[0]))
	var rects := AgeShellData.rects(sh)
	if sh == "" or int(pc[1]) >= rects.size():
		return
	screen.blit(AgeShellData.sheet(sh), rects[int(pc[1])], int(pc[2]), int(pc[3]), transparent)


func _draw_anim() -> void:
	screen.clear(0, true)
	var bg := _sheet_of(0)
	if bg != "":
		screen.rows(AgeShellData.sheet(bg), 0, 199, 0)
	var layers: Array = _anim.get("layers", [])
	var all_done := true
	match stage:
		"scroll":
			# parallax: each plane's pieces scroll by the step between its two frames, wrapping round the screen
			for L in layers:
				var fr: Array = L.frames
				if fr.size() < 2 or fr[0].is_empty():
					continue
				var dx := int(fr[1][0][2]) - int(fr[0][0][2])
				var ship := String(L.name) == "VAISSO"
				var off := _anim_steps * (3 if ship else dx)
				for pc in fr[0]:
					var x := int(pc[2]) + off
					if not ship:
						x = posmod(x + 160, 640) - 160
					_piece([pc[0], pc[1], x, pc[3]], int(L.transparent) != 0)
					if not ship:
						_piece([pc[0], pc[1], x - 640, pc[3]], int(L.transparent) != 0)
			all_done = _t > 10.0
		"vaisso":
			for L in layers:
				var fr: Array = L.frames
				var i := mini(_anim_steps, fr.size() - 1)
				if _anim_steps < fr.size():
					all_done = false
				for pc in fr[i]:
					_piece(pc, int(L.transparent) != 0)
		"title":
			# the letters one after the other, each kept on its last frame, then the dots
			var at := _anim_steps
			for L in layers:
				var fr: Array = L.frames
				if fr.is_empty():
					continue
				var i := clampi(at, 0, fr.size() - 1)
				if at >= 0:
					for pc in fr[i]:
						_piece(pc, int(L.transparent) != 0)
				at -= fr.size()
			all_done = at > 40   # ~3 s on the finished title
	screen.commit()
	_done = all_done


# ------------------------------------------------------------------ cockpit menu

## The menu lines in the current language (INTRO.ST<L>).
func menu_lines() -> Array:
	return AgeShellData.data().get("intro_menu", {}).get(AgeState._letter(), ["Guided tour", "Start of game", "You play"])


func _draw_menu() -> void:
	screen.clear(0, true)
	screen.rows(AgeShellData.sheet("2OMODO"), 0, 199, 0)
	var k := clampf(_t / 1.0, 0.0, 1.0)  # the strips slide in over ~1 s
	var hud := AgeShellData.sheet("2OMPTEUR")
	var top := int(lerpf(-31.0, 0.0, k))
	var bot := int(lerpf(200.0, 120.0, k))
	screen.blit(hud, [0, 319, maxi(0, -top), 30], 0, maxi(top, 0), false)
	if bot < 200:
		screen.blit(hud, [0, 319, 32, mini(111, 32 + 199 - bot)], 0, bot, false)
	if k >= 1.0:
		var lines := menu_lines()
		var i := clampi(menu_line, 0, lines.size() - 1)
		screen.text_centred(160, 21, String(lines[i]), 15 if i < 2 else 7, -1, Rect2i(16, 19, 288, 11))
	screen.commit()


## The pointer's column picks the line (05FF:2A61: below 120 the tour, above 200 the game, else "your turn").
static func line_for_x(x: int) -> int:
	return 0 if x < 120 else (1 if x > 200 else 2)


func choose(line: int) -> void:
	if line == 0:
		_tour = true
		_docs = AgeDocsComputer.new()
		add_child(_docs)
		_docs.closed.connect(func(): _finish(true))
		var cfg := ConfigFile.new()
		cfg.load(Game.settings_path())
		_docs.open(str(cfg.get_value("display", "cockpit", "modern")) == "classic")
	elif line == 1:
		_finish(false)


func _finish(tour: bool) -> void:
	finished.emit(tour)
	get_tree().paused = false
	var st: Object = Game.state() if Game.id == "age" else null
	if st and st.has_method("new_game") and String(st.get("level")) == "":
		st.new_game()
	if get_tree().current_scene == self or get_parent() == get_tree().root:
		_handed_over = true
		AgeMain.enter_level(AgeState.START_LEVEL)


# ------------------------------------------------------------------ timing and input

func _process(delta: float) -> void:
	_t += delta
	_step_t += delta
	if Game.id == "age" and not _handed_over:
		AgeRoomHost.prebuild_tick(self, AgeState.START_LEVEL, _still_picture())
	match stage:
		"videos":
			while _step_t >= 1.0 / 30.0 and stage == "videos":
				_step_t -= 1.0 / 30.0
				_video_step()
		"logo":
			screen.set_whiteness(clampf(1.0 - _t / 0.6, 0.0, 1.0))
			if _t > 0.6 and not _sfx.playing and _t < 1.0:
				_play_sfx("COME")
			var wait := 0.6 if AgeState._letter() == "E" else 5.6
			if _t > wait:
				next_stage()
		"scroll", "vaisso", "title":
			var fps := 14.0 if stage == "title" else 12.0
			if _step_t >= 1.0 / fps:
				_step_t -= 1.0 / fps
				_anim_steps += 1
				_draw_anim()
				if _done or _t > 14.0:
					next_stage()
		"menu":
			if _t < 1.2 or int(_t * 10) != int((_t - delta) * 10):
				_draw_menu()


func _input(event: InputEvent) -> void:
	if _docs and _docs.is_open():
		return
	if stage == "menu":
		if event is InputEventMouseMotion:
			var l := line_for_x(screen.to_px(event.position).x)
			if l != menu_line:
				menu_line = l
				_draw_menu()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			choose(line_for_x(screen.to_px(event.position).x))
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_LEFT: menu_line = 0
				KEY_RIGHT: menu_line = 1
				KEY_1: choose(0)
				KEY_2: choose(1)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: choose(menu_line)
			_draw_menu()
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_DPAD_LEFT:
				menu_line = 0
			elif event.button_index == JOY_BUTTON_DPAD_RIGHT:
				menu_line = 1
			elif event.button_index == JOY_BUTTON_A:
				choose(menu_line)
			_draw_menu()
		get_viewport().set_input_as_handled()
		return
	var pressed := (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) \
		and event.is_pressed() and not event.is_echo()
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE:
		set_stage("menu")
	else:
		next_stage()
