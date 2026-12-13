class_name AgeBlast
extends Node
## Remake look of AGE's scripted grenade blast (user rule: every GE decision carries over to AGE; explosions are
## modernised with shaders). README "AGE leftovers" Grenade blast.
##
## The original: level label 16 (grenade hits of kind 7, grenade / mine kills of creatures, NPCs and items
## 800..809, the player hit with kind 0x60, M1_00's Gremlin, M2_00's MAGNET / MUTANTE) moves the explosion kit to
## the triggering object and starts EXPLOS01 (id 603: `start_actors` NBC 610 / 611, `wait 1`, morph 915 -> 916,
## `show_self`, `block_until_done 4`, `hide_self`), plays 0EXPLO.SND and flashes the palette orange; label 17
## restores. NBC's sprite frames are blank (`../reveng age/docs/format_3d.md` "NBC / NBC2 / NBC3"), so the blast
## is EXPLOS01's eight red triangles flying out (a 14 x 8.5 x 10 m spray).
##
## Remake look: when EXPLOS01 is shown (or its morph restarts) or an NBC marker is shown / changes frame
## (`sprite_frame_changed`), GE's mine / grenade explosion (ExplosionFX: flash, fireball, flame puffs, shockwave
## ring, sparks, debris, a lingering drifting smoke column, scorch decal, camera shake) plays at that spot, sized
## from EXPLOS02 (size_of). It complements the EXPLOS01 art (group 2, age_g2_explos.gd): the art keeps its torn
## shards that follow the original morph, and its own small fireball / smoke cloud / flash light are switched off
## (`_retire_art`), the ExplosionFX parts take their place. One blast per event: a blast near a spot that already
## burst within DEDUPE_S (the grenade's own burst, the kill's blast, NBC and EXPLOS01 of the same label 16) only
## enlarges the playing one (`play`). With a lobbed grenade in flight toward the spot (the remake look draws the
## original's instant grenade hit as a 0.35 s lob), the blast and the art's retirement wait for its landing
## (`expect_lob`); without one (scripted blasts, a miss) it plays at once. Sound, palette flash, damage: unchanged (the scripts'). Classic look (F2):
## nothing (the 915 -> 916 morph, NBC invisible). Pooled and warmed with ExplosionPool (AgeGameplay._warm_up).

## Seconds within which a second blast near the same spot is the same event.
const DEDUPE_S := 0.8
## Horizontal distance (m) within which a blast counts as the same event (at least; or 1.5 x its size).
const DEDUPE_M := 4.0

var host
## Explosions this node started or enlarged (tests).
var fired := 0
## EXPLOS01 / NBC objects of the level and whether each was shown last frame (index -> bool).
var _kit: Array[WorldObj] = []
var _shown := {}
var _frame := {}
## The blast size for this level (m), from EXPLOS02.
var size := ExplosionFX.MINE_SIZE

static var _size_cache := -1.0
## Grenades in flight (remake look): {to, land (ms), s (the largest blast waiting, 0 = none), kits}.
var _lobs: Array = []
var _queue: Array = []
var _flush_queued := false
## A grenade's waiting blast plays anyway this long after its expected landing (ms).
const LOB_GRACE_MS := 300


static func attach(p_host, parent: Node) -> AgeBlast:
	var b := AgeBlast.new()
	b.name = "Blast"
	b.host = p_host
	parent.add_child(b)
	return b


func _ready() -> void:
	process_priority = 60  # after the level runtime's tick (its show / hide / morph) and AgeGameplay
	size = size_of()
	var w: WorldLoader = host.world if host else null
	if w:
		for o in w.objects:
			if o and _is_kit(o.model_name):
				_kit.append(o)
				_shown[o.index] = _visible(o)
				_frame[o.index] = o.morph_frame
	var scripts = host.get("scripts") if host else null
	var rt = scripts.runtime if scripts else null
	if rt and rt.has_signal("sprite_frame_changed"):
		rt.sprite_frame_changed.connect(_on_sprite_frame)


static func _is_kit(model: String) -> bool:
	var m := model.get_basename().to_upper()
	return m == "EXPLOS01" or m.begins_with("NBC")


static func _visible(o: WorldObj) -> bool:
	return not o.hidden and not o.in_store


## The blast's reach for ExplosionFX: half the mean horizontal half-extent of EXPLOS02 (the morph's end pose, the
## red shards' spray: 13.75 x 10.1 m -> 2.98 m, about a mine's 3.1 m), so the fireball (~2.6 x size across) fills
## the middle of the spray and the shockwave ring reaches its edge.
static func size_of() -> float:
	if _size_cache > 0.0:
		return _size_cache
	_size_cache = ExplosionFX.MINE_SIZE
	var m := Model3D.load_model("EXPLOS02.3D")
	if m and not m.vertices.is_empty():
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for v in m.vertices:
			lo = lo.min(v)
			hi = hi.max(v)
		var ext := (hi - lo) * Model3D.unit_scale
		_size_cache = clampf((ext.x + ext.z) * 0.25 * 0.5, 1.0, 6.0)
	return _size_cache


func _process(_delta: float) -> void:
	for o in _kit:
		var vis := _visible(o)
		var was: bool = _shown.get(o.index, vis)
		var f := o.morph_frame
		var restarted := vis and was and o.model_name.to_upper().begins_with("EXPLOS") 			and f < float(_frame.get(o.index, f)) and f <= 1.0
		_shown[o.index] = vis
		_frame[o.index] = f
		if vis and (not was or restarted):
			fire_at(o)
	# a grenade whose landing never came (its node freed with the level): its waiting blast plays at once
	var now := Time.get_ticks_msec()
	for l in _lobs.duplicate():
		if now > int(l.land) + LOB_GRACE_MS:
			_lobs.erase(l)
			if float(l.s) > 0.0:
				_play_now(l.to, float(l.s), l.kits)


## NBC's frame steps (op 0x2B, the one-shot after `show_self`): its first step starts the blast if the show was
## missed (a marker shown again before it was hidden).
func _on_sprite_frame(model: String, _f: int) -> void:
	if not model.get_basename().to_upper().begins_with("NBC"):
		return
	for o in _kit:
		if o.model_name.get_basename().to_upper() == model.get_basename().to_upper() and _visible(o):
			fire_at(o)


## The blast at a kit object (its position: label 16 moved it to the triggering object).
func fire_at(o: WorldObj) -> void:
	var at := WorldLoader.to_godot([o.pos.x, o.pos.y, o.pos.z])
	at.y = maxf(at.y, 0.0)
	play(at, size, o if o.model_name.to_upper().begins_with("EXPLOS") else null)


## A lobbed grenade (AgeGameplay._lob, remake look) will land at `to` in `secs`: a blast asked for near there
## before it lands (label 16's EXPLOS01 / NBC, the kill's blast: the original's timing, at the hit) waits for the
## landing, so the explosion comes with the grenade (only the remake visual; sound, flash, damage keep their time).
func expect_lob(to: Vector3, secs: float) -> void:
	_lobs.append({"to": to, "land": Time.get_ticks_msec() + int(secs * 1000.0), "s": 0.0, "kits": []})


## Asks for an explosion of reach `s` at `at` (`kit`: the EXPLOS01 object whose art's fireball / smoke it replaces;
## `landing`: the call is a lobbed grenade's landing). Resolved at the end of the frame (`_flush`), once every hook
## of the same event (EXPLOS01, NBC, the kill, the grenade's lob) has spoken: a grenade in flight toward the spot
## defers it to the landing; else it plays now, merged with one already playing there (`_play_now`). Nothing in
## the classic look.
func play(at: Vector3, s: float, kit: WorldObj = null, landing := false) -> void:
	if host == null or not host.is_inside_tree() or host.get("classic_look") == true:
		return
	_queue.append({"at": at, "s": s, "kit": kit, "landing": landing})
	if not _flush_queued:
		_flush_queued = true
		_flush.call_deferred()


func _flush() -> void:
	_flush_queued = false
	var q := _queue
	_queue = []
	# landings first: a blast asked for in the same frame as its grenade's landing plays with it
	q.sort_custom(func(a, b) -> bool: return bool(a.landing) and not bool(b.landing))
	for r in q:
		var at: Vector3 = r.at
		var s := float(r.s)
		var kits: Array = [r.kit] if r.kit else []
		var l = _lob_near(at, s)
		if bool(r.landing):
			if l != null:
				_lobs.erase(l)
				s = maxf(s, float(l.s))
				kits.append_array(l.kits)
			_play_now(at, s, kits)
		elif l != null:
			l.s = maxf(float(l.s), s)  # waits for the landing
			l.kits.append_array(kits)
		else:
			_play_now(at, s, kits)


func _lob_near(at: Vector3, s: float):
	var best = null
	for l in _lobs:
		var to: Vector3 = l.to
		if Vector2(to.x - at.x, to.z - at.z).length() < maxf(DEDUPE_M, 1.5 * s):
			if best == null or int(l.land) < int(best.land):
				best = l
	return best


## Plays an explosion of reach `s` at `at` now, or enlarges the one that burst there less than DEDUPE_S ago (one
## event, several hooks), and retires the EXPLOS01 art's own fireball / smoke of `kits`.
func _play_now(at: Vector3, s: float, kits: Array) -> ExplosionFX:
	if host == null or not host.is_inside_tree() or host.get("classic_look") == true:
		return null
	for k in kits:
		if k is WorldObj:
			_retire_art(k)
	var pool := ExplosionPool.of(host)
	for e in pool.fx:
		if e.active and not e.warm and e._t < DEDUPE_S 				and Vector2(e.global_position.x - at.x, e.global_position.z - at.z).length() < maxf(DEDUPE_M, 1.5 * maxf(s, e.size)):
			if s > e.size + 0.01:
				e.play(at, s, 0.0)
				fired += 1
			return e
	fired += 1
	return ExplosionFX.blast(host, at, s)


## The EXPLOS01 art's own fireball, smoke cloud and flash light would sit inside ExplosionFX's: switched off (its
## shards stay, posed by the original morph). Only the art's nodes under Detail / its extras: the classic look
## (the root's original mesh) is not touched.
static func _retire_art(o: WorldObj) -> void:
	var art = o.visual
	if art == null or not is_instance_valid(art) or art.has_meta("blast_retired"):
		return
	art.set_meta("blast_retired", true)
	for key in ["_core", "_smoke", "_light"]:
		if key in art:
			var n = art.get(key)
			if n is Node3D:
				(n as Node3D).visible = false
			art.set(key, null)
