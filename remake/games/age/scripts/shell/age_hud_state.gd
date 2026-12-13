class_name AgeHudState
extends RefCounted
## What AGE's HUD shows (both looks), gathered from the host each frame. The gameplay systems own the values;
## the shell only reads them, through this contract (README "AGE shell"):
##   * `host.hud_state() -> Dictionary` when the host (or the AGE gameplay system it forwards to) has it: any of
##     the keys below; missing keys fall back to the stubs here;
##   * otherwise the player's seven stat words from `AgeScriptStats.of(state)` (the event VM's STAT ops already
##     keep them on AgeState): heat 1, oxygen 2, survival 3, combat dose 5, screen level 6.
## Keys: heat 0..20, oxygen 0..39, survival 0..215, combat 0..79, screen 0..19 (protection; weapon power =
## 19 - screen), selector / pre1 / pre2 (global item index, -1 none), active (0 off, 1 tool, 2 weapon armed),
## info (the info window's text: the clicked / targeted object), radar ([{x, z, colour}] in original units
## relative to the player and heading-up: x to its right, z ahead; colour = the radar class's palette entry;
## radar_fill = the box's background colour;
## the shell fills it from the level's objects when the host gives none), radar_on, heading (degrees, 0 north, clockwise),
## message / speaker (the strip; the shell's monologue hook fills them), messages_waiting (lines queued),
## clock (0..359), night (0..32), dead, missile (missile mode).

const HEAT_MAX := 20
const OXYGEN_MAX := 39
const SURVIVAL_MAX := 215
const COMBAT_MAX := 79
const SCREEN_MAX := 19
## Blink thresholds (gameplay_ge_age.md §3.1): heat outside 5..15, oxygen < 5, survival < 30, combat < 20.
const HEAT_LOW := 5
const HEAT_HIGH := 15
const OXYGEN_LOW := 5
const SURVIVAL_LOW := 30
const COMBAT_LOW := 20

var heat := 10
var oxygen := 39
var survival := 215
var combat := 39
var screen := 10
var selector := -1
var pre1 := -1
var pre2 := -1
var active := 0
var info := ""
var radar: Array = []
var radar_on := true
## The radar box's background colour: ALL.DAT radar record word 0 (1DEE:00F0; 0 = black in the data).
var radar_fill := 0
var heading := 0.0
var message := ""
var speaker := ""
var messages_waiting := 0
var clock := 90
var night := 0
var dead := false
var missile := false


## Refreshes every field from the host (see the class comment).
func read(host: Node) -> void:
	var state: Object = host.get("state") if host else null
	if state == null and Game.id == "age":
		state = Game.state()
	if state:
		var st: Object = AgeScriptStats.of(state)
		heat = st.get_stat(1)
		oxygen = st.get_stat(2)
		survival = st.get_stat(3)
		combat = st.get_stat(5)
		screen = st.get_stat(6)
		if st.get("radar_on") != null:
			radar_on = bool(st.radar_on)
		# the gameplay selector (AgeSelector on the state, games/age/scripts/gameplay/)
		var sel := AgeSelector.of(state) if state.has_meta("age_selector") else null
		if sel:
			selector = sel.selector
			pre1 = sel.pre1
			pre2 = sel.pre2
			active = sel.armed
		if "clock" in state:
			clock = int(state.clock)
		if state.has_method("night_weight"):
			night = state.night_weight()
	var player: Node3D = host.get("player") if host else null
	if player and is_instance_valid(player):
		heading = fposmod(-rad_to_deg(player.rotation.y), 360.0)
	var gp = host.get("gameplay") if host else null
	if gp and gp.has_method("target_label"):
		info = String(gp.target_label())
	if gp and gp.has_method("hud_state"):
		var g: Dictionary = gp.hud_state()
		for k in g:
			if k in self:
				set(k, g[k])
	if host and host.has_method("hud_state"):
		var d: Dictionary = host.hud_state()
		for k in d:
			if k in self:
				set(k, d[k])
	heat = clampi(heat, 0, HEAT_MAX)
	oxygen = clampi(oxygen, 0, OXYGEN_MAX)
	survival = clampi(survival, 0, SURVIVAL_MAX)
	combat = clampi(combat, 0, COMBAT_MAX)
	screen = clampi(screen, 0, SCREEN_MAX)


func power() -> int:
	return SCREEN_MAX - screen


func heat_alarm() -> bool:
	return heat < HEAT_LOW or heat > HEAT_HIGH


## Name of a global item (current language), "" for none.
static func item_name(i: int) -> String:
	if i < 0 or Game.id != "age":
		return ""
	var st: Object = Game.state()
	return st.item_name(i) if st and st.has_method("item_name") else ""


## The .3D model of a global item (ALL.DAT record +0 -> the OBJ.3DW catalogue's model; the dashboard screens'
## 3D views, AgeItemView), "" for none.
static func item_model(i: int) -> String:
	if i < 0 or Game.id != "age":
		return ""
	var st: Object = Game.state()
	return String(st.item(i).get("model", "")) if st and st.has_method("item") else ""


## The original compass text, exactly (0A2D:080A..09B1, DS:023E..0264): "%2s %03d %2s" with the side strings the
## heading's range picks (font glyphs 0x99 W, 0x9A S, 0x9B E, 0x9C N): 0 "W " / " E", 1..44 "N " / "NE", 45 "N " /
## " E", 46..89 "NE" / " E", 90 "N " / " S", 91..134 "E " / "SE", 135 "E " / " S", 136..179 "ES" / " S" (sic, the
## bytes 9B 9A), 180 "E " / " W", 181..224 "S " / "SW", 225 "S " / " W", 226..269 "SW" / " W", 270 "S " / " N",
## 271..314 "W " / "NW", 315 "W " / " N", 316..359 "NW" / " N". DOSBox 2026-10-04: "E  180  W" at x 5, y 4.
static func compass_text_original(deg: float) -> String:
	var d := posmod(int(round(deg)), 360)
	var lr: Array
	if d == 0: lr = ["W ", " E"]
	elif d < 45: lr = ["N ", "NE"]
	elif d == 45: lr = ["N ", " E"]
	elif d < 90: lr = ["NE", " E"]
	elif d == 90: lr = ["N ", " S"]
	elif d < 135: lr = ["E ", "SE"]
	elif d == 135: lr = ["E ", " S"]
	elif d < 180: lr = ["ES", " S"]
	elif d == 180: lr = ["E ", " W"]
	elif d < 225: lr = ["S ", "SW"]
	elif d == 225: lr = ["S ", " W"]
	elif d < 270: lr = ["SW", " W"]
	elif d == 270: lr = ["S ", " N"]
	elif d < 315: lr = ["W ", "NW"]
	elif d == 315: lr = ["W ", " N"]
	else: lr = ["NW", " N"]
	return "%2s %03d %2s" % [lr[0], d, lr[1]]


## The remake HUDs' compass text "%2s %03d %2s": the octant letters on either side (the classic HUD draws
## compass_text_original).
static func compass_text(deg: float) -> String:
	var d := posmod(int(round(deg)), 360)
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var lo := int(floor(d / 45.0)) % 8
	var hi := (lo + 1) % 8
	return "%2s %03d %2s" % [names[lo], d, names[hi]]
