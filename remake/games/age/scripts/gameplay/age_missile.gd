class_name AgeMissile
extends RefCounted
## AGE's missile camera ("missile mode", the original's F2 key / dashboard button; README "AGE gameplay"
## "Missile camera"). Pure logic in ORIGINAL units on the level's camera object [0x1B04] (created once per level at
## load, 10C3:0559..0565, with an identity matrix); AgeGameplay ticks it every 70 ms and puts the view there.
## Read from EMPIRE.EXE:
##   * start 07B9:02F8: [0x1B02] = the selector holds a laser (item subtype 12 or 13) and it is switched on
##     ([0x813] != 0); an item switched on that is not a laser is switched off first (07B9:0000). [0xD32] = 16
##     (draw distance = the whole view range), [0x1B2] = 1, with a laser [0xD34] = 1 (the three oxygen spheres in
##     orbit, the first three objects with id 650 (116C:25BE..2620), are always drawn, 14D0:10D6). The pointer is
##     confined to the 3D view (0BC7:00FE 0, 31, 319, 120). Speed [0x1B3] = 0. The camera object goes to the
##     player's x / z at y = -15, then 50 units BACK along the player's forward axis (the player's matrix, snapped
##     by 2D24:000B when his heading is a multiple of 90, copied to [0x2620], 07B9:0404..0466); its yaw angle word
##     (+0x18, the heading readout 0A2D:0811) is copied from the player's. The camera's own matrix is NOT reset
##     here, but the first tick overwrites it with [0x2620] (below), so every flight starts along the PLAYER'S
##     heading. Then A(WORLD, 1) (the scripts: "missile launched", a laser sound, the dose cost, CALL 98 = the grey
##     "camera feed" palette, see `flat_colours`), [0x85D] = 0 (the sprite hook 1631:3D2D draws nothing: no
##     sprite is drawn during the flight), the player's own FORMEC (the id-1 object [0x2778]) is shown
##     (+8 |= 0x8000) and the pointer is put back at (160, 100).
##   * every tick 07B9:04F3..06EC (the player's routine; the FORMEC itself stays put): x += m02 x speed >> 14,
##     z += m22 x speed >> 14 with the FLIGHT matrix in [0x2620]; the maximum speed is params +0x36 with a laser,
##     else params +0x36 x 3 / 8; y moves 1 unit a tick toward -(params +0x34) (the altitude: it climbs, Y down);
##     while below the maximum the speed grows by 1 every 4th tick ([0x1B7]); then the camera's matrix is
##     REPLACED by [0x2620] (07B9:05F7, memcpy(camera +0x1C, 0x2620): last tick's roll dropped); the steering
##     word [0x80A]: the pointer's x off 160 sets it to (x - 160) / 6 (the pointer is not re-centred, so it
##     holds), the right / left arrow add +1 / -1 (and put the pointer back at x 160), with no arrow it decays by
##     1 toward 0, clamped to +-18; the camera turns about its own axis 1 (yaw) by [0x80A] / 4 degrees
##     (324A:000C, M = M x R, 3316:00B3), that matrix is copied back to [0x2620] (07B9:06B8: the next flight
##     step), and only then the camera rolls about its axis 2 by [0x80A] degrees (07B9:06D4). So the drawn view
##     banks by the CURRENT steering word (18 degrees at the clamp) and is level again when it is 0; the flight
##     itself stays level (pure yaw). DOSBox 2026-10-04: heading 180 at launch, straight at EGLISE; a held left
##     arrow banks the horizon by about 18 degrees at once and the heading goes 180 -> 120.
##   * end 14D0:05A4..0649: the right mouse button (a new press); [0x1B2] = 0, [0xD34] = 0, [0xD32] back to 12 / 8
##     (detail), the FORMEC hidden again, A(WORLD, 2), [0x85D] = 1, the pointer back at (160, 100).
##   * while it flies: the dashboard keys and buttons do nothing (07B9:13EE), only the fire button works; a shot
##     costs no combat dose (07B9:2016) and has no range limit (1A7E:23DF); a shot at the player's own FORMEC hits
##     the player (1A7E:2A41); the environment tick (heat, oxygen, screen drain) is skipped (14D0:0109) and so are
##     the Beings and the thrown items (14D0:0257); creatures, behaviour actors, clamp and compass still run; no
##     alarm / message beep (0A2D:007B, 0FA4:0C30); the radar is centred on the camera, heading = its yaw angle,
##     range 27 << 8 units (else 27 << 6) and shows only the oxygen spheres (id 650, colour 15) and the player's
##     FORMEC (object 1, colour 6) (1DEE:0116..03E5); Save is greyed in the game menu.
## The look in missile mode (1DEE:148F): the background is 327B:0000, not the sky / ground gradients
## (1DEE:1176): ONE flat sky colour (world +0x36) and ONE flat ground colour (world +0x38) split along the true
## horizon of the camera's matrix (two horizontal directions projected, so it tilts with the bank); the
## launch script's PALETTE 4..14 greys make the models grey (README "Missile camera").

const PLAYER_Y := -15          # 07B9:03AA: y = -15 (32-bit 0xFFFF:FFF1)
const BACK := 50               # 07B9:0428: 50 units back along the player's forward axis
const STEER_DIV := 6           # (x - 160) / 6
const STEER_MAX := 18
const POINTER_CENTRE := 160
const P_ALTITUDE := 26         # params +0x34 (word index)
const P_SPEED := 27            # params +0x36
const RADAR_SHIFT := 8         # 1DEE:0169 (the normal radar 6, 1DEE:000D)
const ORBIT_ID := 650          # OXYFLY, the oxygen spheres in orbit
const WORLD_KEY := -999
const ACT_LAUNCH := 1          # A(WORLD, 1) at the start, A(WORLD, 2) at the end (07B9:046E, 14D0:0625)
const ACT_END := 2

var active := false
## [0x1B02]: launched with a laser switched on (full speed, the orbit spheres drawn).
var laser := false
## The camera object: position (original units, Y down) and its drawn matrix (the flight's, banked by `steer`).
var pos := Vector3.ZERO
var m := Basis.IDENTITY
## [0x2620]: the flight matrix (yaw only) the next step moves along.
var move_m := Basis.IDENTITY
## [0x1B3] speed (units per tick), [0x1B7] acceleration counter, [0x80A] steering.
var speed := 0
var accel := 0
var steer := 0
## The level's params words.
var params: Array = []
## The pointer's x in the original's 320-pixel screen (the remake feeds mouse motion into it; not re-centred).
var pointer_x := POINTER_CENTRE
## The previous tick's camera (remake look: the view is drawn between the last two tick poses).
var prev_pos := Vector3.ZERO
var prev_m := Basis.IDENTITY
var ticks := 0


func _p(i: int, def := 0) -> int:
	return int(params[i]) if i >= 0 and i < params.size() else def


## 327B:0000's flat colours (palette indices) from the world header: [sky (world +0x36), ground (+0x38)]
## (M1_00 / M4_00: 3 blue, 9 grey after the launch script's PALETTE 9 6 6 6; M2_00 sky 1).
static func flat_colours(header: Dictionary) -> Array:
	return [int(header.get("colour_36", 3)), int(header.get("colour_38", 9))]


## Altitude the camera climbs to (params +0x34) and its maximum speed (params +0x36, 3 / 8 of it without a laser).
func altitude() -> int:
	return _p(P_ALTITUDE, 100)


func max_speed() -> int:
	var v := _p(P_SPEED, 30)
	return v if laser else (v * 3) / 8


## 07B9:02F8. `player_pos` / `player_m` the player's object (original units / matrix), `kind` the selector item's
## subtype (-1 none), `armed` [0x813]. Returns true when the selector's item must be switched off first (it is
## switched on and not a laser).
func start(player_pos: Vector3, player_m: Basis, kind: int, armed: int) -> bool:
	laser = kind in [12, 13] and armed != 0
	var switch_off := not laser and armed != 0
	active = true
	speed = 0
	accel = 0
	steer = 0
	pointer_x = POINTER_CENTRE
	ticks = 0
	move_m = player_m
	m = player_m   # the first tick copies [0x2620] (the player's matrix) into the camera; the remake does it at once
	var m02 := roundi(player_m.z.x * 16384.0)
	var m22 := roundi(player_m.z.z * 16384.0)
	pos = Vector3(int(player_pos.x) - ((m02 * BACK) >> 14), PLAYER_Y, int(player_pos.z) - ((m22 * BACK) >> 14))
	prev_pos = pos
	prev_m = m
	return switch_off


## 14D0:05A4: the end of the flight.
func stop() -> void:
	active = false
	laser = false
	speed = 0
	steer = 0


## C's int division (toward zero), as the original's idiv.
static func _div(a: int, b: int) -> int:
	return int(float(a) / float(b)) if b != 0 else 0


## One tick of 07B9:04F3..06EC. `arrow` = +1 right arrow, -1 left arrow, 0 none.
func tick(arrow := 0) -> void:
	if not active:
		return
	ticks += 1
	prev_pos = pos
	prev_m = m
	var m02 := roundi(move_m.z.x * 16384.0)
	var m22 := roundi(move_m.z.z * 16384.0)
	pos.x += (m02 * speed) >> 14
	pos.z += (m22 * speed) >> 14
	var top := -altitude()
	if int(pos.y) != top:
		pos.y -= 1
		if int(pos.y) < top:
			pos.y = top
	var mx := max_speed()
	if speed != mx:
		accel += 1
		if accel & 3 == 0:
			speed += 1
	else:
		accel = 0
	m = move_m   # 07B9:05F7: the camera's matrix = [0x2620] (the previous tick's bank dropped)
	if pointer_x != POINTER_CENTRE:
		steer = _div(pointer_x - POINTER_CENTRE, STEER_DIV)
	var si := 0
	if arrow > 0:
		pointer_x = POINTER_CENTRE
		si = 1
	elif arrow < 0:
		pointer_x = POINTER_CENTRE
		si = -1
	steer += si
	if si == 0:
		if steer < 0:
			steer += 1
		elif steer > 0:
			steer -= 1
	steer = clampi(steer, -STEER_MAX, STEER_MAX)
	move_m = move_m * yaw(_div(steer, 4))   # 324A:000C axis 1, then 07B9:06B8 copies it to [0x2620]
	m = move_m * roll(steer)                 # 07B9:06D4: the bank, on the drawn matrix only


## The drawn bank in degrees (the camera's roll about its forward axis): the current steering word.
func bank() -> int:
	return steer if active else 0


## 324A:000C axis 1 (the plane z / x): the engine's yaw.
static func yaw(deg: int) -> Basis:
	return WorldLoader.yaw_basis(deg)


## 324A:000C axis 2 (the plane x / y): roll about the forward axis.
static func roll(deg: int) -> Basis:
	var r := deg_to_rad(deg)
	var c := cos(r)
	var s := sin(r)
	return Basis(Vector3(c, s, 0), Vector3(-s, c, 0), Vector3(0, 0, 1))


## Adds mouse motion (window pixels over a view `view_w` pixels wide) to the original's absolute pointer x.
func move_pointer(dx_px: float, view_w: float) -> void:
	if view_w <= 0.0:
		return
	pointer_x = clampi(pointer_x + roundi(dx_px * 320.0 / view_w), 0, 319)


## The camera's yaw angle in degrees (its +0x18 word: the heading readout and the radar's heading).
func heading() -> int:
	return posmod(roundi(rad_to_deg(atan2(move_m.z.x, move_m.z.z))), 360)


## The camera between the last two ticks (`a` 0..1) as a Godot transform (WorldObj's axis change C m C).
func godot_transform(a := 1.0) -> Transform3D:
	var p := prev_pos.lerp(pos, clampf(a, 0.0, 1.0))
	var b := Basis(Quaternion(prev_m.orthonormalized()).slerp(Quaternion(m.orthonormalized()), clampf(a, 0.0, 1.0)))
	var c := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))
	return Transform3D((c * b * c).orthonormalized(), WorldLoader.to_godot([p.x, p.y, p.z]))


## The radar in missile mode (1DEE:0116..03E5): the oxygen spheres in orbit (id 650, colour 15) and the player's
## FORMEC (object 1, colour 6) within 27 << 8 units of the camera on both axes, heading-up from the camera's yaw.
## Returns [{x right, z ahead, colour}] scaled so that the missile radar's range box fills the HUD's radar
## (`hud_range` units on each axis: the shell's contract).
func radar_dots(objects: Array, player_index: int, hud_range := 260.0) -> Array:
	var out := []
	var rng := 27 << RADAR_SHIFT
	var k := hud_range / float(rng)
	var h := deg_to_rad(heading())
	var fwd := Vector2(sin(h), cos(h))
	var right := Vector2(cos(h), -sin(h))
	for wo in objects:
		var o: WorldObj = wo
		var colour := 0
		if o.index == player_index:
			colour = 6
		elif o.id == ORBIT_ID and not o.hidden and not o.in_store:
			colour = 15
		if colour == 0:
			continue
		var d := Vector2(o.pos.x - pos.x, o.pos.z - pos.z)
		if absf(d.x) > rng or absf(d.y) > rng:
			continue
		out.append({"x": d.dot(right) * k, "z": d.dot(fwd) * k, "colour": colour})
	return out

