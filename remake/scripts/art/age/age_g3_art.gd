extends Node3D
## Runtime script on the root of every AGE art scene of group 3 (games/age/art/<model>.tscn, built by
## scripts/art/age/age_g3_build.gd). art/README.md "AGE art", group 3.
##
## Root = the original model: a MeshInstance3D whose mesh is the original AGE model (= collision, the classic
## look's model; the AGE host puts its VGA palette material on it), or, for a sprite / one-point model, a plain
## Node3D (no collision, as the original) whose "Classic" child is the original's SpriteBillboard, made on the
## first switch to the classic look. "Detail" holds the remake art.
##
## Look switch (F2): `set_classic_look(on)` (the AGE host calls it on the group "age_art"); a root created later
## reads SpriteBillboard.classic (kept in step by the host). Classic: the original only; remake: the art only.
## Sprite art is built for the levels' focal 200 (the billboard's world size); in M1_01 (focal 250) it is scaled
## by 200 / focal like the billboard.
##
## Door-art mode (op 28 morphs: GRILLE01 <-> GRILLE02, PASSVERT -> PASSVE01): WorldObj.set_morph_frame calls
## `set_morph(t, src, dst)`; parts with meta "morph" ({rot, move, scale at t = 1, span: Vector2}) are posed
## from their build pose; parts with meta "role" = "morph_glow" fade in with t. Root meta morph_pair = [SRC, DST],
## morph_rest = the t the scene shows before any morph (1 for the destination model's own scene).
##
## Beings and creatures (root meta "being" = humanoid | biker | jelly | spider | caged): the parts named by role
## play idle / move / attack (wind-up, then the shot's recoil) / hit / death following the gameplay
## (AgeCombat's record of the object, found through the host: hp reaching 0 = death, kept; hp dropping or a
## stun = hit; rt_fire_delay != 0 = the 10-tick wind-up AgeCombat.anim_state reports as the attack state,
## its end = the shot) and the root's own motion (move; the host draws Beings / creatures between ticks).
## `set_anim_state(name, t)` pins a state for previews / screenshots.

const Driver := preload("res://scripts/art/age/age_g3_driver.gd")

var drv


func _ready() -> void:
	drv = Driver.new(self)
	drv.ready()


func _process(delta: float) -> void:
	drv.process(delta)


func set_classic_look(on: bool) -> void:
	if drv:
		drv.set_classic_look(on)


func set_morph(t: float, src: String, dst: String) -> void:
	if drv:
		drv.set_morph(t, src, dst)


func set_anim_state(s: String, t := 0.5) -> void:
	if drv:
		drv.set_anim_state(s, t)
